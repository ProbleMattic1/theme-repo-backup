# Simple PowerShell script to download Hugo themes using git clone
param(
    [Parameter(Mandatory=$true)]
    [string]$LinksFile,
    
    [Parameter(Mandatory=$true)]
    [int]$StartLine,
    
    [Parameter(Mandatory=$true)]
    [int]$EndLine
)

# Function to extract theme name from GitHub URL
function Get-ThemeName {
    param($Url)
    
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
        Write-Host "Cloning: $ThemeName from $Url" -ForegroundColor Green
        
        # Create theme directory
        $themeDir = Join-Path $PWD "themes" $ThemeName
        if (Test-Path $themeDir) {
            Write-Host "Theme $ThemeName already exists, skipping..." -ForegroundColor Yellow
            return $true
        }
        
        # Clone the repository
        $result = & git clone --depth 1 $Url $themeDir 2>&1
        if ($LASTEXITCODE -ne 0) {
            throw "Git clone failed: $result"
        }
        
        if (Test-Path $themeDir) {
            Write-Host "Successfully cloned: $ThemeName" -ForegroundColor Green
            return $true
        } else {
            Write-Host "Failed to clone: $ThemeName" -ForegroundColor Red
            return $false
        }
        
    } catch {
        Write-Host "Failed to clone $ThemeName : $($_.Exception.Message)" -ForegroundColor Red
        return $false
    }
}

# Main execution
Write-Host "Starting theme download process using git clone..." -ForegroundColor Cyan
Write-Host "Processing lines $StartLine to $EndLine from $LinksFile" -ForegroundColor Cyan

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
    Write-Host "Processing $processed : $themeName" -ForegroundColor Yellow
    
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
