# PowerShell script to download Hugo themes from GitHub using git clone
param(
    [Parameter(Mandatory=$true)]
    [string]$LinksFile,
    
    [Parameter(Mandatory=$true)]
    [int]$StartLine,
    
    [Parameter(Mandatory=$true)]
    [int]$EndLine,
    
    [Parameter(Mandatory=$false)]
    [string]$TrackerFile = "download-tracker.json"
)

# Function to update tracker
function Update-Tracker {
    param($Status, $ThemeName, $Error = $null)
    
    $tracker = Get-Content $TrackerFile | ConvertFrom-Json
    
    if ($Status -eq "success") {
        $tracker.downloaded++
        $tracker.completed_downloads += $ThemeName
    } elseif ($Status -eq "failed") {
        $tracker.failed++
        $tracker.failed_downloads += @{
            theme = $ThemeName
            error = $Error
            timestamp = Get-Date -Format "yyyy-MM-dd HH:mm:ss"
        }
    }
    
    $tracker | ConvertTo-Json -Depth 10 | Set-Content $TrackerFile
}

# Function to extract theme name from GitHub URL
function Get-ThemeName {
    param($Url)
    
    # Remove trailing slashes and extract the last part
    $cleanUrl = $Url.TrimEnd('/')
    $parts = $cleanUrl -split '/'
    $themeName = $parts[-1]
    
    # Handle special cases with version tags
    if ($themeName -match '^v\d+$') {
        $themeName = $parts[-2] + "-" + $themeName
    }
    
    # Clean up theme name for filesystem
    $themeName = $themeName -replace '[<>:"/\\|?*]', '-'
    $themeName = $themeName -replace '\.git$', ''
    
    return $themeName
}

# Function to download a single theme using git clone
function Download-Theme {
    param($Url, $ThemeName)
    
    try {
        Write-Host "Downloading: $ThemeName from $Url" -ForegroundColor Green
        
        # Create theme directory
        $themeDir = Join-Path $PWD "themes" $ThemeName
        if (Test-Path $themeDir) {
            Write-Host "Theme $ThemeName already exists, skipping..." -ForegroundColor Yellow
            Update-Tracker -Status "success" -ThemeName $ThemeName
            return $true
        }
        
        # Prepare git URL
        $gitUrl = if ($Url.EndsWith('.git')) {
            $Url
        } else {
            $Url + '.git'
        }
        
        # Clone the repository
        $cloneResult = git clone --depth 1 $gitUrl $themeDir 2>&1
        
        if ($LASTEXITCODE -eq 0) {
            Update-Tracker -Status "success" -ThemeName $ThemeName
            Write-Host "Successfully downloaded: $ThemeName" -ForegroundColor Green
            return $true
        } else {
            throw "Git clone failed: $cloneResult"
        }
        
    } catch {
        $errorMsg = $_.Exception.Message
        Write-Host "Failed to download $ThemeName : $errorMsg" -ForegroundColor Red
        
        # Clean up failed directory
        if (Test-Path $themeDir) {
            Remove-Item $themeDir -Recurse -Force -ErrorAction SilentlyContinue
        }
        
        Update-Tracker -Status "failed" -ThemeName $ThemeName -Error $errorMsg
        return $false
    }
}

# Main execution
Write-Host "Starting theme download process using git clone..." -ForegroundColor Cyan
Write-Host "Processing lines $StartLine to $EndLine from $LinksFile" -ForegroundColor Cyan

# Check if git is available
try {
    git --version | Out-Null
} catch {
    Write-Host "Error: Git is not installed or not in PATH. Please install Git first." -ForegroundColor Red
    exit 1
}

# Create themes directory if it doesn't exist
if (!(Test-Path "themes")) {
    New-Item -ItemType Directory -Name "themes" | Out-Null
}

# Read the links file and process the specified range
$lines = Get-Content $LinksFile
$processed = 0
$successful = 0
$failed = 0

for ($i = $StartLine - 1; $i -lt $EndLine -and $i -lt $lines.Count; $i++) {
    $line = $lines[$i].Trim()
    
    # Skip empty lines and non-URL lines
    if ($line -eq "" -or !$line.StartsWith("* https://github.com/")) {
        continue
    }
    
    # Extract URL
    $url = $line -replace '^\* ', ''
    $themeName = Get-ThemeName -Url $url
    
    $processed++
    Write-Host "Processing $processed of $($EndLine - $StartLine + 1): $themeName" -ForegroundColor Yellow
    
    if (Download-Theme -Url $url -ThemeName $themeName) {
        $successful++
    } else {
        $failed++
    }
    
    # Add a small delay to be respectful to GitHub
    Start-Sleep -Milliseconds 1000
}

Write-Host "`nDownload Summary:" -ForegroundColor Cyan
Write-Host "Processed: $processed" -ForegroundColor White
Write-Host "Successful: $successful" -ForegroundColor Green
Write-Host "Failed: $failed" -ForegroundColor Red
Write-Host "`nCheck download-tracker.json for detailed results." -ForegroundColor Yellow
