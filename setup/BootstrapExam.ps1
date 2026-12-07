# =============================================================================
# Exam session bootstrap
# =============================================================================
#
# This script is called by the main script responsible for starting an exam
# session.
#
# Responsibilities:
#   1. Download and execute the course setup script.
#   2. Activate the required Conda environment.
#   3. Find an available local TCP port.
#   4. Generate a unique authentication token for the session.
#   5. Start JupyterLab in the course directory, without opening a terminal.
#   6. Wait until the JupyterLab server is ready.
#   7. Return session information to the main script.
#
# Output:
#   A PSCustomObject containing:
#     - Url       : JupyterLab URL, including its authentication token.
#     - ProcessId : JupyterLab process ID.
#     - Port      : Local TCP port used by JupyterLab.
#     - LogPath   : Path to the JupyterLab standard output log.
#
# =============================================================================


# -----------------------------------------------------------------------------
# Parameters
# -----------------------------------------------------------------------------
#
# SessionPath:
#   Local directory used to store session-related files, including setup
#   scripts and JupyterLab logs.
#
# RepoBaseUrl:
#   Base URL of the remote repository containing the setup scripts.
#
# EnvironmentName:
#   Name of the Conda environment required for the exam session.
#


param(
    [Parameter(Mandatory = $true)]
    [string]$SessionPath,

    [Parameter(Mandatory = $true)]
    [string]$RepoBaseUrl,

    [Parameter(Mandatory = $true)]
    [string]$EnvironmentName
)

$ErrorActionPreference = "Stop"

# ----------------------------------------------------------------------------
# Configuration
# ----------------------------------------------------------------------------

$RepoBaseUrl = $RepoBaseUrl.TrimEnd("/")

$configScriptUrl = "$RepoBaseUrl/setup/check-setup.ps1"
$configScriptPath = Join-Path $SessionPath "check-setup.ps1"

$jupyterLogPath = Join-Path $SessionPath "jupyter.log"

# ----------------------------------------------------------------------------
# Download and execute check-setup script
# ----------------------------------------------------------------------------

Write-Host "Downloading check-setup script..."

Invoke-WebRequest `
    -Uri $configScriptUrl `
    -OutFile $configScriptPath `
    -ErrorAction Stop

Write-Host "Executing check-setup script..."

# Dot-sourcing preserves the working directory and variables
# established by the setup script.
$null = . $configScriptPath

$workingDirectory = (Get-Location).Path

Write-Host "Working directory: $workingDirectory"

# ----------------------------------------------------------------------------
# Activate Conda environment
# ----------------------------------------------------------------------------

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

# ----------------------------------------------------------------------------
# Find an available local port
# ----------------------------------------------------------------------------

$listener = [System.Net.Sockets.TcpListener]::new(
    [System.Net.IPAddress]::Loopback,
    0
)

$listener.Start()

$port = ([System.Net.IPEndPoint]$listener.LocalEndpoint).Port

$listener.Stop()

# ----------------------------------------------------------------------------
# Generate a session token
# ----------------------------------------------------------------------------

$randomBytes = New-Object byte[] 32

$rng = [System.Security.Cryptography.RandomNumberGenerator]::Create()
$rng.GetBytes($randomBytes)
$rng.Dispose()

$token = [Convert]::ToBase64String($randomBytes).
    TrimEnd("=").
    Replace("+", "-").
    Replace("/", "_")

# ----------------------------------------------------------------------------
# Start JupyterLab
# ----------------------------------------------------------------------------

Write-Host "Starting JupyterLab on port $port..."

$pythonPath = (Get-Command python -ErrorAction Stop).Source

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

Write-Host "JupyterLab process started (PID: $($jupyterProcess.Id))."

$jupyterUrl = "http://127.0.0.1:$port/lab?token=$token"

# ----------------------------------------------------------------------------
# Wait for JupyterLab readiness
# ----------------------------------------------------------------------------

Write-Host ""
Write-Host "Preparing your workspace..." -ForegroundColor Cyan

$ready = $false
$timeout = 90
$timer = [System.Diagnostics.Stopwatch]::StartNew()

while ($timer.Elapsed.TotalSeconds -lt $timeout) {

    $process = Get-Process `
        -Id $jupyterProcess.Id `
        -ErrorAction SilentlyContinue

    if (-not $process) {
        break
    }

    try {
        $response = Invoke-WebRequest `
            -Uri "http://127.0.0.1:$port/api?token=$token" `
            -UseBasicParsing `
            -TimeoutSec 2

        if ($response.StatusCode -eq 200) {
            $ready = $true
            break
        }
    }
    catch {
        # JupyterLab is still starting.
    }

    $elapsedSeconds = [int]$timer.Elapsed.TotalSeconds

    Write-Progress `
        -Activity "Starting JupyterLab" `
        -Status "Initializing workspace... ($elapsedSeconds / $timeout seconds)" `
        -PercentComplete ([Math]::Min(99, ($elapsedSeconds / $timeout) * 100))

    Start-Sleep -Seconds 1
}

$timer.Stop()

Write-Progress -Activity "Starting JupyterLab" -Completed

if (-not $ready) {
    Write-Host ""
    Write-Host "JupyterLab startup failed." -ForegroundColor Red

    if (Test-Path $jupyterLogPath) {
        Write-Host "JupyterLab output:"
        Get-Content $jupyterLogPath -Tail 30
    }

    if (Get-Process -Id $jupyterProcess.Id -ErrorAction SilentlyContinue) {
        & taskkill.exe /PID $jupyterProcess.Id /T /F | Out-Null
    }

    throw "JupyterLab did not become ready within $timeout seconds."
}

Write-Host ""
Write-Host "Workspace ready!" -ForegroundColor Green


# ----------------------------------------------------------------------------
# Return session information to the main script
# ----------------------------------------------------------------------------

[PSCustomObject]@{
    Url       = $jupyterUrl
    ProcessId = $jupyterProcess.Id
    Port      = $port
    LogPath   = $jupyterLogPath
}
