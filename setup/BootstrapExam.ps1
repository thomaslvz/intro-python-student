
# =============================================================================
# Intro Python exam bootstrap
# =============================================================================
#
# Prepares the Python environment for the exam.
#
# This script is dot-sourced by StudentExam.ps1.
# Variables such as $RepoBaseUrl, $sessionPath and $workingDirectory
# are available in the caller's scope.
#
# Responsibilities:
#   1. Run the course setup script.
#   2. Activate the required Conda environment.
#   3. Download course materials.
#   4. Prepare the exam workspace.
# =============================================================================

$EnvironmentName = "intro-python-feg-l3"

function Download-File {
    param(
        [Parameter(Mandatory)]
        [string]$Url,

        [Parameter(Mandatory)]
        [string]$Destination
    )

    if ([string]::IsNullOrWhiteSpace($Url)) {
        throw "Download URL is empty."
    }

    curl.exe `
        --location `
        --fail `
        --silent `
        --show-error `
        --output "$Destination" `
        --url "$Url"

    if ($LASTEXITCODE -ne 0) {
        throw "Download failed: $Url (exit code: $LASTEXITCODE)"
    }
}

# -----------------------------------------------------------------------------
# Run course setup
# -----------------------------------------------------------------------------

$checkSetupUrl = "$RepoBaseUrl/setup/check-setup.ps1"
$checkSetupPath = Join-Path $sessionPath "check-setup.ps1"

Write-Host "Downloading and executing check-setup script..."

try {
    Invoke-WebRequest -Uri $checkSetupUrl -OutFile $checkSetupPath -ErrorAction Stop
    . $checkSetupPath
}
finally {
    Remove-Item $checkSetupPath -Force -ErrorAction SilentlyContinue
}

$workingDirectory = (Get-Location).Path

# -----------------------------------------------------------------------------
# Activate Conda environment
# -----------------------------------------------------------------------------

Write-Host "Activating Conda environment: $EnvironmentName"

$condaHook = (& conda shell.powershell hook | Out-String)

if ($LASTEXITCODE -ne 0 -or -not $condaHook.Trim()) {
    throw "Unable to initialize the Conda PowerShell hook."
}

Invoke-Expression $condaHook

conda activate $EnvironmentName

if (-not $env:CONDA_PREFIX) {
    throw "Conda environment activation failed."
}

$pythonPath = (Get-Command python -ErrorAction Stop).Source

Write-Host "Active Conda environment: $env:CONDA_DEFAULT_ENV"
Write-Host "Python interpreter: $pythonPath"

# -----------------------------------------------------------------------------
# Download course materials
# -----------------------------------------------------------------------------


Write-Host ""
Write-Host "Downloading course content..."

$scriptPath = Join-Path $workingDirectory "bootstrap.py"

try {
    Download-File `
        -Url "$RepoBaseUrl/setup/bootstrap.py" `
        -Destination $scriptPath

    & $pythonPath $scriptPath td-01 td-02 td-03 td-04 td-05 td-06 td-07 td-08 td-09 --force-keep

    if ($LASTEXITCODE -ne 0) {
        throw "Course materials download failed (exit code: $LASTEXITCODE)."
    }
}
finally {
    Remove-Item $scriptPath -Force -ErrorAction SilentlyContinue
}

# -----------------------------------------------------------------------------
# Download solutions
# -----------------------------------------------------------------------------


Write-Host ""
Write-Host "Downloading TDs solutions..."

$archiveUrl = "https://cloud.univ-grenoble-alpes.fr/s/5Je6FSpiALSimYd/download"
$archiveName = "td_solutions"
$archivePath = Join-Path $workingDirectory "$archiveName.zip"
$extractPath = Join-Path $workingDirectory $archiveName

try {
    Download-File `
        -Url $archiveUrl `
        -Destination $archivePath

    if ($LASTEXITCODE -ne 0) {
        throw "Download failed with exit code $LASTEXITCODE"
    }

    Expand-Archive `
        -Path $archivePath `
        -DestinationPath $extractPath `
        -Force
}
finally {
    Remove-Item $archivePath -Force -ErrorAction SilentlyContinue
}

# -----------------------------------------------------------------------------
# Download exam files
# -----------------------------------------------------------------------------

Write-Host ""
Write-Host "Downloading exam files..."

$ResourcesDirectory = Join-Path (Get-Location).Path "exam"
$Resources = @(
    [PSCustomObject]@{
        Url      = "https://cloud.univ-grenoble-alpes.fr/s/b3rd22QAQdS4kyc/download"
        FileName = "data_prenoms_clean.zip"
    }
    [PSCustomObject]@{
        Url      =  "https://cloud.univ-grenoble-alpes.fr/s/xtQZ6WHDP4FPbZn/download"
        FileName = "data_insee.zip"
    }
)

try {
    # Create destination directory if it does not exist
    if (-not (Test-Path -LiteralPath $ResourcesDirectory)) {
        New-Item -ItemType Directory -Path $ResourcesDirectory -ErrorAction Stop | Out-Null
    }
}
catch {
    Write-Warning "Unable to create resources directory: $_"
    return
}

foreach ($resource in $Resources) {

    $url = $resource.Url
    $fileName = $resource.FileName

    $temporaryPath = Join-Path $env:TEMP (
        "resource-" + [guid]::NewGuid().ToString() + ".tmp"
    )

    $destinationPath = Join-Path $ResourcesDirectory $fileName

    try {
        # Skip existing resources before downloading
        if (Test-Path -LiteralPath $destinationPath) {
            Write-Host "Already exists, skipping: $fileName"
            continue
        }

        Write-Host "Downloading: $url"

        Download-File `
            -Url $url `
            -Destination $temporaryPath

        # Move downloaded file
        Move-Item `
            -LiteralPath $temporaryPath `
            -Destination $destinationPath `
            -Force `
            -ErrorAction Stop

        Write-Host "Downloaded successfully: $fileName"
    }
    catch {
        Write-Warning "Failed to download $url : $_"
    }
    finally {
        if (Test-Path -LiteralPath $temporaryPath) {
            Remove-Item -LiteralPath $temporaryPath -Force
        }
    }
}


Write-Host "Exam environment ready."
