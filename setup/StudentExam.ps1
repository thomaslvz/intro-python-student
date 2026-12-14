# =============================================================================
# Student exam session launcher
# =============================================================================
#
# Creates and manages an isolated student exam session:
#   1. Locate Firefox and prepare a temporary session directory.
#   2. Optionally download and execute a remote bootstrap script.
#   3. Configure a dedicated Firefox profile and install extensions.
#   4. Start JupyterLab using the configured Python interpreter.
#   5. Open JupyterLab in Firefox and wait for the session to end.
#   6. Stop JupyterLab and remove temporary files when it is safe to do so.
#
# The student's regular Firefox profile is never modified.
#
# Parameters:
#   -BootstrapUrl <URL>
#       Optional URL of a PowerShell bootstrap script.
#       The script is downloaded and dot-sourced before Firefox configuration.
#       It can configure Python/Conda, change the working directory and
#       prepare the course environment.
#
#       If omitted, the launcher uses the current working directory and
#       the Python interpreter available in PATH.
#
#   -KeepWebBrowsers
#       Optional : if used, will keep existing web browsers opened. Else, all processes are killed.
#
# Configuration:
#   Update $RepoBaseUrl and $FirefoxExtensions below before distributing.
#
# Usage:
#   Open Anaconda PowerShell Prompt and execute command below.
#   /!\ replace public URLs first /!\
#   - To use with bootstrap script:
#       Set-ExecutionPolicy -Scope Process -ExecutionPolicy Bypass -Force; $ScriptPath = Join-Path $env:TEMP "script.ps1"; Invoke-WebRequest -Uri 'REPLACE W/ STUDENTEXAM SCRIPT PUBLIC URL' -OutFile $ScriptPath; & $ScriptPath -BootstrapUrl "REPLACE W/ BOOTSTRAP SCRIPT PUBLIC URL"
#   - To use without bootstrap script:
#       Set-ExecutionPolicy -Scope Process -ExecutionPolicy Bypass -Force; $ScriptPath = Join-Path $env:TEMP "script.ps1"; Invoke-WebRequest -Uri 'REPLACE W/ STUDENTEXAM SCRIPT PUBLIC URL' -OutFile $ScriptPath; & $ScriptPath
#
# Notes:
#   - The bootstrap script runs in the launcher's scope, so its variables
#     and working-directory changes remain available.
#   - Python must provide JupyterLab if no bootstrap script is supplied.
#   - The temporary Firefox profile is preserved if its process cannot be
#     identified reliably.
#   - JupyterLab is bound to localhost and protected by a random session token.
# =============================================================================

param(
    [string]$BootstrapUrl,
    [switch]$KeepWebBrowsers
)

$ErrorActionPreference = "Stop"


# -----------------------------------------------------------------------------
# Configuration
# -----------------------------------------------------------------------------
$repoBaseUrl = "https://github.com/thomaslvz/intro-python-student/raw/refs/heads/main" # No trailing slash
$RepoBaseUrl = $RepoBaseUrl.TrimEnd("/")

$JupyterStartupTimeout = 90
$FirefoxStartupTimeout = 30

# Firefox extensions
# Each extension must provide its Firefox add-on ID and the URL of its
# signed XPI package.
$FirefoxExtensions = @(
    @{
        Id  = "uBlock0@raymondhill.net"
        Url = "https://addons.mozilla.org/firefox/downloads/latest/ublock-origin/latest.xpi"
    },
    @{
        Id  = "student-session@example.org"
        Url = "https://github.com/thomaslvz/intro-python-student/raw/refs/heads/main/setup/StudentExamSession-2.2.0.xpi"
    }
    # Example:
    # @{
    #     Id  = "extension@example.com"
    #     Url = "https://example.com/extension.xpi"
    # }
)

# HTML page displayed when Firefox starts (leave empty if not needed)
$StartupUrl = "https://thomaslvz.github.io/intro-python-student/exam_welcome"

# Additional URLs to open in Firefox
# replace with $CustomUrls = @() if no additionnal URLs
$CustomUrls = @(
    "https://github.com/thomaslvz/intro-python-student/blob/main/readme.md"
)

# -----------------------------------------------------------------------------
# Helper functions
# -----------------------------------------------------------------------------

function Find-FirefoxExecutable {
    # Check standard installation locations first, then fall back to PATH.
    $candidates = @(
        "$env:ProgramFiles\Mozilla Firefox\firefox.exe",
        "${env:ProgramFiles(x86)}\Mozilla Firefox\firefox.exe",
        "$env:LOCALAPPDATA\Mozilla Firefox\firefox.exe"
    )

    $executable = $candidates |
        Where-Object { $_ -and (Test-Path -LiteralPath $_) } |
        Select-Object -First 1

    if (-not $executable) {
        $command = Get-Command firefox.exe -ErrorAction SilentlyContinue
        if ($command) {
            $executable = $command.Source
        }
    }

    if (-not $executable) {
        throw "Firefox executable not found."
    }

    return $executable
}


function Get-SessionFirefoxProcesses {
    param(
        [Parameter(Mandatory = $true)]
        [string]$ProfilePath
    )

    # Firefox may spawn several processes. Match the profile path in each
    # command line instead of relying only on the PID returned by Start-Process.
    $processes = Get-CimInstance -ClassName Win32_Process `
        -Filter "Name = 'firefox.exe'"

    return @(
        $processes | Where-Object {
            $_.CommandLine -and
            $_.CommandLine.IndexOf(
                $ProfilePath,
                [System.StringComparison]::OrdinalIgnoreCase
            ) -ge 0
        }
    )
}


function Get-AvailableTcpPort {
    # Ask Windows to assign an available ephemeral loopback port.
    $listener = [System.Net.Sockets.TcpListener]::new(
        [System.Net.IPAddress]::Loopback,
        0
    )

    $listener.Start()
    $port = ([System.Net.IPEndPoint]$listener.LocalEndpoint).Port
    $listener.Stop()

    return $port
}


function New-SessionToken {
    # Generate a 256-bit URL-safe token for the JupyterLab session.
    $randomBytes = New-Object byte[] 32
    $rng = [System.Security.Cryptography.RandomNumberGenerator]::Create()

    try {
        $rng.GetBytes($randomBytes)
    }
    finally {
        $rng.Dispose()
    }

    return [Convert]::ToBase64String($randomBytes).
        TrimEnd("=").
        Replace("+", "-").
        Replace("/", "_")
}


function Wait-ForJupyterLab {
    param(
        [Parameter(Mandatory = $true)]
        [int]$ProcessId,

        [Parameter(Mandatory = $true)]
        [int]$Port,

        [Parameter(Mandatory = $true)]
        [string]$Token,

        [Parameter(Mandatory = $true)]
        [string]$LogPath,

        [int]$TimeoutSeconds = 90
    )

    $ready = $false
    $timer = [System.Diagnostics.Stopwatch]::StartNew()

    while ($timer.Elapsed.TotalSeconds -lt $TimeoutSeconds) {
        $process = Get-Process -Id $ProcessId -ErrorAction SilentlyContinue

        if (-not $process) {
            break
        }

        try {
            $response = Invoke-WebRequest `
                -Uri "http://127.0.0.1:$Port/api?token=$Token" `
                -UseBasicParsing `
                -TimeoutSec 2

            if ($response.StatusCode -eq 200) {
                $ready = $true
                break
            }
        }
        catch {
            # The server is not ready yet; continue polling until timeout.
        }

        $elapsedSeconds = [int]$timer.Elapsed.TotalSeconds

        Write-Progress `
            -Activity "Starting JupyterLab" `
            -Status "Initializing workspace... ($elapsedSeconds / $TimeoutSeconds seconds)" `
            -PercentComplete ([Math]::Min(99, ($elapsedSeconds / $TimeoutSeconds) * 100))

        Start-Sleep -Seconds 1
    }

    $timer.Stop()
    Write-Progress -Activity "Starting JupyterLab" -Completed

    if (-not $ready) {
        Write-Host ""
        Write-Host "JupyterLab startup failed." -ForegroundColor Red

        if (Test-Path -LiteralPath $LogPath) {
            Write-Host "JupyterLab output:"
            Get-Content $LogPath -Tail 30
        }

        if (Get-Process -Id $ProcessId -ErrorAction SilentlyContinue) {
            & taskkill.exe /PID $ProcessId /T /F | Out-Null
        }

        throw "JupyterLab did not become ready within $TimeoutSeconds seconds."
    }
}


function Stop-JupyterLab {
    param(
        [int]$ProcessId
    )

    if (-not $ProcessId) {
        return
    }

    Write-Host "Stopping JupyterLab..."

    $process = Get-Process -Id $ProcessId -ErrorAction SilentlyContinue
    if ($process) {
        & taskkill.exe /PID $ProcessId /T /F | Out-Null
    }

    Write-Host "JupyterLab stopped."
}


function Remove-SessionDirectory {
    param(
        [Parameter(Mandatory = $true)]
        [string]$SessionPath
    )

    # Retry because Firefox or Windows may briefly keep profile files locked.
    $deleted = $false

    for ($attempt = 1; $attempt -le 10; $attempt++) {
        try {
            if (Test-Path -LiteralPath $SessionPath) {
                Remove-Item `
                    -LiteralPath $SessionPath `
                    -Recurse `
                    -Force `
                    -ErrorAction Stop
            }

            $deleted = $true
            break
        }
        catch {
            Write-Host "Cleanup attempt $attempt failed. Retrying..."
            Start-Sleep -Seconds 1
        }
    }

    if ($deleted) {
        Write-Host "Temporary profile deleted."
    }
    else {
        Write-Warning "Unable to delete the temporary profile: $SessionPath"
    }
}

function Close-WebBrowsers {
    $browserProcessNames = @(
        "firefox",
        "chrome",
        "msedge",
        "brave",
        "opera",
        "vivaldi",
        "iexplore"
    )

    Write-Host "Closing running web browsers..."

    $processes = @(
        Get-Process -Name $browserProcessNames -ErrorAction SilentlyContinue
    )

    foreach ($process in $processes) {
        try {
            Stop-Process -Id $process.Id -Force -ErrorAction Stop
            Write-Host "Closed: $($process.ProcessName) (PID: $($process.Id))"
        }
        catch {
            Write-Warning "Unable to close $($process.ProcessName): $_"
        }
    }

    Start-Sleep -Seconds 2

    $remainingProcesses = @(
        Get-Process -Name $browserProcessNames -ErrorAction SilentlyContinue
    )

    if ($remainingProcesses.Count -gt 0) {
        $names = ($remainingProcesses.ProcessName | Sort-Object -Unique) -join ", "
        throw "Some browser processes are still running: $names"
    }

    Write-Host "All detected web browsers have been closed."
}

# -----------------------------------------------------------------------------
# Locate Firefox and load remote configuration
# -----------------------------------------------------------------------------

$firefoxPath = Find-FirefoxExecutable

$checkSetupUrl = "$RepoBaseUrl/setup/check-setup.ps1"


# -----------------------------------------------------------------------------
# Create the isolated session directory
# -----------------------------------------------------------------------------

$sessionId = [guid]::NewGuid().ToString("N")
$sessionPath = Join-Path $env:TEMP "StudentSession_$sessionId"
$profilePath = Join-Path $sessionPath "FirefoxProfile"
$jupyterLogPath = Join-Path $sessionPath "jupyter.log"

$jupyterProcessId = $null
$firefoxLaunched = $false
$safeToDelete = $false

New-Item -ItemType Directory -Path $profilePath -Force | Out-Null

Write-Host "Session created: $sessionId"


try {
    # -------------------------------------------------------------------------
    # Initialize the working environment
    # -------------------------------------------------------------------------

    $workingDirectory = (Get-Location).Path

    if ($BootstrapUrl) {

        Write-Host ""
        Write-Host "Preparing the exam environment..."

        try {
            # Accepting local or url based bootstrap script
            $isTemporaryFile = $false
            if (Test-Path -LiteralPath $BootstrapUrl -PathType Leaf) {
                # Local file
#                $BootstrapUrl = (Resolve-Path -LiteralPath $BootstrapUrl).Path
                $bootstrapPath = Join-Path $sessionPath "bootstrap.ps1"
                Copy-Item -LiteralPath $BootstrapUrl -Destination $bootstrapPath -Force
                Write-Host "Using local bootstrap: $bootstrapPath"
            }
            else {
                # Remote URL
                $bootstrapPath = Join-Path $sessionPath "bootstrap.ps1"
                $isTemporaryFile = $true

                Write-Host "Downloading bootstrap from: $BootstrapUrl"
                Invoke-WebRequest -Uri $BootstrapUrl -OutFile $bootstrapPath -ErrorAction Stop
            }

            Write-Host "Executing bootstrap script..."

            # Dot-sourcing preserves variables and directory changes.
            . $bootstrapPath

            Write-Host "Bootstrap completed."
        }
        finally {
            Remove-Item $bootstrapPath -Force -ErrorAction SilentlyContinue
        }

        $workingDirectory = (Get-Location).Path
    }

    # Use the Python interpreter configured by the bootstrap script,
    # or fall back to the interpreter available in PATH.
    if (-not $pythonPath) {
        $pythonCommand = Get-Command python -ErrorAction Stop
        $pythonPath = $pythonCommand.Source
    }

    if (-not (Test-Path -LiteralPath $pythonPath)) {
        throw "Python interpreter not found: $pythonPath"
    }

    Write-Host ""
    Write-Host "Working directory: $workingDirectory"
    Write-Host "Python interpreter: $pythonPath"

    # -------------------------------------------------------------------------
    # Configure the dedicated Firefox profile
    # -------------------------------------------------------------------------

    Write-Host ""
    Write-Host "Configuring Firefox profile..."

    $userJsContent = @"
user_pref("browser.translations.automaticallyPopup", false);
user_pref("browser.translations.panelShown", true);

user_pref("browser.aboutwelcome.enabled", false);
user_pref("trailhead.firstrun.branches", "nofirstrun-empty");

user_pref("extensions.autoDisableScopes", 0);
"@

    Set-Content `
        -Path (Join-Path $profilePath "user.js") `
        -Value $userJsContent `
        -Encoding UTF8

    # Install signed Firefox extensions in the temporary profile.
    $extensionsPath = Join-Path $profilePath "extensions"

    New-Item -ItemType Directory -Path $extensionsPath -Force | Out-Null

    foreach ($extension in $FirefoxExtensions) {

        $addonId = $extension.Id
        $addonUrl = $extension.Url
        $addonPath = Join-Path $extensionsPath "$addonId.xpi"

        Write-Host "Downloading Firefox extension: $addonId..."

        Invoke-WebRequest `
            -Uri $addonUrl `
            -OutFile $addonPath `
            -ErrorAction Stop

        if (-not (Test-Path $addonPath) -or (Get-Item $addonPath).Length -eq 0) {
            throw "Extension download failed: $addonId"
        }

        Write-Host "Extension installed: $addonId"
    }


    # -------------------------------------------------------------------------
    # Start JupyterLab
    # -------------------------------------------------------------------------

    Write-Host ""
    Write-Host "Starting JupyterLab..."

    $port = Get-AvailableTcpPort
    $token = New-SessionToken

    $jupyterArguments = @(
        "-m",
        "jupyterlab",
        "--no-browser",
        "--ip=127.0.0.1",
        "--port=$port",
        "--port_retries=0",
        "--ServerApp.token=$token",
        "--ServerApp.root_dir=`"$workingDirectory`""
    )

    $jupyterProcess = Start-Process `
        -FilePath $pythonPath `
        -ArgumentList $jupyterArguments `
        -PassThru `
        -WindowStyle Hidden `
        -RedirectStandardOutput $jupyterLogPath `
        -RedirectStandardError "$jupyterLogPath.stderr"

    $jupyterProcessId = $jupyterProcess.Id
    $jupyterUrl = "http://127.0.0.1:$port/lab?token=$token"

    Write-Host "JupyterLab process started (PID: $jupyterProcessId)."

    Write-Host "Checking JupyterLab..."

    Wait-ForJupyterLab `
        -ProcessId $jupyterProcessId `
        -Port $port `
        -Token $token `
        -LogPath $jupyterLogPath `
        -TimeoutSeconds $JupyterStartupTimeout

    Write-Host ""
    Write-Host "Exam environment is active." -ForegroundColor Green
    Write-Host "JupyterLab PID: $jupyterProcessId"
    Write-Host "JupyterLab URL: $jupyterUrl"


    # -------------------------------------------------------------------------
    # Launch Firefox with the temporary profile
    # -------------------------------------------------------------------------

    # Closing existing web browers
    if (-not $KeepWebBrowsers) {
        Close-WebBrowsers
    }
    else {
        Write-Host "Keeping existing web browsers open."
    }


    # Starting Firefox
    Write-Host ""
    Write-Host "Starting Firefox..."
    Write-Host "Opening: $jupyterUrl"

    $firefoxArguments = @(
        "-no-remote"
        "-profile"
        $profilePath
        "-new-window"
        $jupyterUrl
    )

    foreach ($url in $CustomUrls) {
        if (-not [string]::IsNullOrWhiteSpace($url)) {
            $firefoxArguments += @("-new-tab", $url)
        }
    }

    # Open the startup page last so that Firefox normally selects it.
    if (-not [string]::IsNullOrWhiteSpace($StartupUrl)) {
        $firefoxArguments += @("-new-tab", $StartupUrl)
    }

    $firefoxProcess = Start-Process `
        -FilePath $firefoxPath `
        -ArgumentList $firefoxArguments `
        -PassThru

    $firefoxLaunched = $true

    Write-Host "Initial Firefox PID: $($firefoxProcess.Id)"

    # Wait until Firefox registers the temporary profile. The initial process
    # may not be the process that ultimately owns the profile.
    $elapsed = 0
    $sessionProcesses = @()

    while ($elapsed -lt $FirefoxStartupTimeout) {
        $sessionProcesses = @(Get-SessionFirefoxProcesses -ProfilePath $profilePath)

        if ($sessionProcesses.Count -gt 0) {
            break
        }

        Start-Sleep -Seconds 1
        $elapsed++
    }

    if ($sessionProcesses.Count -eq 0) {
        Write-Warning "Unable to identify the Firefox process using the temporary profile."

        Get-CimInstance Win32_Process -Filter "Name = 'firefox.exe'" |
            Select-Object ProcessId, CommandLine |
            Format-List

        throw "Firefox session process not detected. Profile will be preserved for safety."
    }

    # From this point, the script has verified that it can identify processes
    # using the temporary profile and can safely wait for them to exit.
    $safeToDelete = $true

    Write-Host ""
    Write-Host "Student session is running." -ForegroundColor Green
    Write-Host "Close Firefox to end your session."

    # Firefox can use multiple processes for one profile. Wait until none of
    # them references this profile before allowing the cleanup to proceed.
    while ($true) {
        $sessionProcesses = @(Get-SessionFirefoxProcesses -ProfilePath $profilePath)

        if ($sessionProcesses.Count -eq 0) {
            break
        }

        Start-Sleep -Seconds 1
    }

    Write-Host "Firefox session has closed."
}
finally {
    # -------------------------------------------------------------------------
    # Stop JupyterLab and clean up the temporary session
    # -------------------------------------------------------------------------

    Stop-JupyterLab -ProcessId $jupyterProcessId

    Write-Host "Cleaning temporary profile..."

    if ($safeToDelete -or -not $firefoxLaunched) {
        Remove-SessionDirectory -SessionPath $sessionPath
    }
    else {
        Write-Warning "Profile preserved because Firefox termination could not be verified."
    }

    Write-Host "Session ended." -ForegroundColor Green
}
