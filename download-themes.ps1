# PowerShell script to download Hugo themes from GitHub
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

# Function to download a single theme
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
        
        # Download as ZIP
        $zipFile = "$ThemeName.zip"
        $downloadUrl = if ($Url.EndsWith('.git')) {
            $Url -replace '\.git$', '/archive/refs/heads/main.zip'
        } else {
            $Url + '/archive/refs/heads/main.zip'
        }
        
        # Try main branch first, then master if main fails
        try {
            Invoke-WebRequest -Uri $downloadUrl -OutFile $zipFile -TimeoutSec 30
        } catch {
            $downloadUrl = $Url + '/archive/refs/heads/master.zip'
            Invoke-WebRequest -Uri $downloadUrl -OutFile $zipFile -TimeoutSec 30
        }
        
        # Extract ZIP
        $tempDir = "temp_$ThemeName"
        New-Item -ItemType Directory -Name $tempDir -Force | Out-Null
        Expand-Archive -Path $zipFile -DestinationPath $tempDir -Force
        
        # Find the extracted folder and move it to themes directory
        $extractedFolder = Get-ChildItem $tempDir -Directory | Select-Object -First 1
        if ($extractedFolder) {
            Move-Item $extractedFolder.FullName $themeDir
        }
        
        # Cleanup
        Remove-Item $zipFile -Force -ErrorAction SilentlyContinue
        Remove-Item $tempDir -Recurse -Force -ErrorAction SilentlyContinue
        
        Update-Tracker -Status "success" -ThemeName $ThemeName
        Write-Host "Successfully downloaded: $ThemeName" -ForegroundColor Green
        return $true
        
    } catch {
        $errorMsg = $_.Exception.Message
        Write-Host "Failed to download $ThemeName : $errorMsg" -ForegroundColor Red
        Update-Tracker -Status "failed" -ThemeName $ThemeName -Error $errorMsg
        return $false
    }
}

# Main execution
Write-Host "Starting theme download process..." -ForegroundColor Cyan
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
    Write-Host "Processing $processed of $($EndLine - $StartLine + 1): $themeName" -ForegroundColor Yellow
    
    if (Download-Theme -Url $url -ThemeName $themeName) {
        $successful++
    } else {
        $failed++
    }
    
    # Add a small delay to be respectful to GitHub
    Start-Sleep -Milliseconds 500
}

Write-Host "`nDownload Summary:" -ForegroundColor Cyan
Write-Host "Processed: $processed" -ForegroundColor White
Write-Host "Successful: $successful" -ForegroundColor Green
Write-Host "Failed: $failed" -ForegroundColor Red
Write-Host "`nCheck download-tracker.json for detailed results." -ForegroundColor Yellow
