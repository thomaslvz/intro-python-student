# =============================================================================
# Student exam session launcher
# =============================================================================
#
# Creates and manages an isolated student exam session:
#   1. Locate Firefox and load the remote network restrictions.
#   2. Create the temporary session directory.
#   3. Run the course setup script and activate the required Conda environment.
#   4. Optionally execute a Python bootstrap script.
#   5. Configure the dedicated Firefox profile with a PAC proxy and uBlock Origin.
#   6. Start JupyterLab and wait until its API is ready.
#   7. Open JupyterLab in Firefox and wait for the session to end.
#   8. Stop JupyterLab and remove temporary files when it is safe to do so.
#
# The student's regular Firefox profile is never modified.
#
# Remote repository layout:
#   setup/check-setup.ps1
#   setup/blocked-domains.txt
#
# Configuration:
#   Update $RepoBaseUrl and $EnvironmentName below before distributing.
#
# Optional parameter:
#   -bootstrap_script <URL>
#       URL of a Python script to download and execute after Conda activation,
#       immediately before configuring the temporary Firefox profile.
#       Omit the parameter to skip this step.
#
# Notes:
#   - The course setup script is dot-sourced so its working-directory changes
#     and variables remain available to the rest of this script.
#   - The temporary Firefox profile is preserved if its process cannot be
#     identified reliably. This avoids deleting files still in use.
#   - JupyterLab is bound to localhost and protected by a random session token.
# =============================================================================


$ErrorActionPreference = "Stop"


# -----------------------------------------------------------------------------
# Configuration
# -----------------------------------------------------------------------------
$repoBaseUrl = "https://raw.githubusercontent.com/thomaslvz/intro-python-student/main" # No trailing slash
$EnvironmentName = "intro-python-feg-l3"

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
        Url = "$RepoBaseUrl/setup/exam-ff-extension-1.0.0.xpi"
    },
    @{
        Id  = "Google_AI_Overviews_Blocker@zachbarnes.dev"
        Url = "https://addons.mozilla.org/firefox/downloads/file/5234636/hide_google_ai_overviews-1.7.2.xpi"
    }
    # Example:
    # @{
    #     Id  = "extension@example.com"
    #     Url = "https://example.com/extension.xpi"
    # }
)


# Custom PowerShell commands
# Executed after Conda activation and before Firefox profile configuration.
$CustomBootstrap = {
    # Example: install additional Python packages
    # & $pythonPath -m pip install pandas numpy

    # Example: execute a Python script with arguments
    # & $pythonPath "C:\scripts\bootstrap.py" --mode exam --verbose

    # Example: set an environment variable
    # $env:MY_VARIABLE = "my_value"


    #Download TDs
    $scriptPath = Join-Path $workingDirectory "bootstrap.py"
    try {
        Invoke-WebRequest `
            -Uri "$RepoBaseUrl/setup/bootstrap.py" `
            -OutFile $scriptPath `
            -ErrorAction Stop

        & $pythonPath $scriptPath td-01 td-02 td-03 td-04 td-05 td-06 td-07 td-08 td-09 --force-keep

        if ($LASTEXITCODE -ne 0) {
            throw "Bootstrap script failed (exit code: $LASTEXITCODE)."
        }
    }
    finally {
        Remove-Item $scriptPath -Force -ErrorAction SilentlyContinue
    }

    #Create exam directory
    $examPath = Join-Path $workingDirectory "exam"

    New-Item -ItemType Directory -Path $examPath -Force | Out-Null

    #Download Solutions
    try {
        #change public link below
        $archiveUrl = "https://cloud.univ-grenoble-alpes.fr/s/5Je6FSpiALSimYd/download"

        $archiveName = [System.IO.Path]::GetFileName(([uri]$archiveUrl).AbsolutePath)
        $archivePath = Join-Path $workingDirectory $archiveName
        $destinationPath = Join-Path $workingDirectory ([System.IO.Path]::GetFileNameWithoutExtension($archiveName))

        Invoke-WebRequest `
            -Uri $archiveUrl `
            -OutFile $archivePath `
            -ErrorAction Stop

        Expand-Archive `
            -Path $archivePath `
            -DestinationPath $destinationPath `
            -Force
    }
    finally {
        Remove-Item $archivePath -Force
    }

}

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


# -----------------------------------------------------------------------------
# Locate Firefox and load remote configuration
# -----------------------------------------------------------------------------

$firefox = Find-FirefoxExecutable

$RepoBaseUrl = $RepoBaseUrl.TrimEnd("/")
$checkSetupUrl = "$RepoBaseUrl/setup/check-setup.ps1"
$blockedDomainsUrl = "$RepoBaseUrl/setup/blocked-domains.txt"

Write-Host "Loading blocked domains..."

$blockedDomains = @(
    (Invoke-RestMethod -Uri $blockedDomainsUrl -ErrorAction Stop) -split "`r?`n" |
        ForEach-Object { $_.Trim().ToLowerInvariant() } |
        Where-Object {
            $_ -and
            -not $_.StartsWith("#") -and
            $_ -match '^(?=.{1,253}$)(?:[a-z0-9](?:[a-z0-9-]{0,61}[a-z0-9])?)(?:\.(?:[a-z0-9](?:[a-z0-9-]{0,61}[a-z0-9])?))*$'
        }
)

if ($blockedDomains.Count -eq 0) {
    throw "The remote blocked-domains list is empty or unavailable."
}

Write-Host "Loaded $($blockedDomains.Count) blocked domains."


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
    # Run course setup and initialize Conda
    # -------------------------------------------------------------------------

    Write-Host ""
    Write-Host "Preparing the exam environment..."

    $checkSetupPath = Join-Path $sessionPath "check-setup.ps1"

    Write-Host "Downloading check-setup script..."

    Invoke-WebRequest `
        -Uri $checkSetupUrl `
        -OutFile $checkSetupPath `
        -ErrorAction Stop

    Write-Host "Executing check-setup script..."

    # Keep dot-sourcing at script scope: the setup script may change the
    # current directory and define variables needed by the exam environment.
    $null = . $checkSetupPath

    $workingDirectory = (Get-Location).Path
    Write-Host "Working directory: $workingDirectory"

    Write-Host "Activating Conda environment: $EnvironmentName"

    $condaHook = (& conda shell.powershell hook | Out-String)

    if ($LASTEXITCODE -ne 0 -or -not $condaHook.Trim()) {
        throw "Unable to initialize the Conda PowerShell hook."
    }

    Invoke-Expression $condaHook

    $null = conda activate $EnvironmentName

    if (-not $env:CONDA_PREFIX) {
        throw "Conda environment activation failed."
    }

    Write-Host "Active Conda environment: $env:CONDA_DEFAULT_ENV"

    $pythonPath = (Get-Command python -ErrorAction Stop).Source


    # -------------------------------------------------------------------------
    # Run custom PowerShell commands
    # -------------------------------------------------------------------------

    if ($CustomBootstrap) {

        Write-Host ""
        Write-Host "Executing custom bootstrap commands..."

        # Dot-sourcing executes the script block in the current scope.
        # Variables created or modified by these commands remain available
        # to the rest of the launcher.
        . $CustomBootstrap

        Write-Host "Custom bootstrap commands completed."
    }


    # -------------------------------------------------------------------------
    # Configure the dedicated Firefox profile
    # -------------------------------------------------------------------------

    Write-Host ""
    Write-Host "Configuring Firefox profile..."

    # Create a PAC file that routes blocked domains to a non-routable local
    # proxy endpoint. All other destinations continue to use a direct
    # connection.
    $pacPath = Join-Path $profilePath "proxy.pac"
    $domainsJson = ConvertTo-Json -InputObject @($blockedDomains) -Compress

    $pacContent = @"
var blockedDomains = $domainsJson;

function FindProxyForURL(url, host) {
    host = host.toLowerCase();

    for (var i = 0; i < blockedDomains.length; i++) {
        var domain = blockedDomains[i];

        if (host === domain || dnsDomainIs(host, "." + domain)) {
            return "PROXY 127.0.0.1:9";
        }
    }

    return "DIRECT";
}
"@

    Set-Content -Path $pacPath -Value $pacContent -Encoding UTF8

    $pacUri = ([System.Uri]::new($pacPath)).AbsoluteUri

    # Apply the PAC configuration and allow the profile's extension to load.
    $userJsContent = @"
user_pref("network.proxy.type", 2);
user_pref("network.proxy.autoconfig_url", "$pacUri");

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

    Write-Host ""
    Write-Host "Preparing your workspace..." -ForegroundColor Cyan

    Wait-ForJupyterLab `
        -ProcessId $jupyterProcessId `
        -Port $port `
        -Token $token `
        -LogPath $jupyterLogPath `
        -TimeoutSeconds $JupyterStartupTimeout

    Write-Host ""
    Write-Host "Workspace ready!" -ForegroundColor Green
    Write-Host "Exam environment is active."
    Write-Host "JupyterLab PID: $jupyterProcessId"
    Write-Host "JupyterLab URL: $jupyterUrl"


    # -------------------------------------------------------------------------
    # Launch Firefox with the temporary profile
    # -------------------------------------------------------------------------

    Write-Host ""
    Write-Host "Starting Firefox..."
    Write-Host "Opening: $jupyterUrl"

    $firefoxArguments = @(
        "-no-remote",
        "-profile",
        "`"$profilePath`"",
        "-new-window",
        "`"$jupyterUrl`""
    )

    $firefoxProcess = Start-Process `
        -FilePath $firefox `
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
    Write-Host "Student session is running."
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

    Write-Host "Session ended."
}
