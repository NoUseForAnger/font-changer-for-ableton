<#
.SYNOPSIS
    Font Changer for Ableton - by Catch22 / 1134
.DESCRIPTION
    GUI tool for replacing Ableton Live fonts with accessibility-friendly alternatives.
    Automatically replaces ALL font files - works with Live 11, 12, and future versions.
#>

Add-Type -AssemblyName System.Windows.Forms
Add-Type -AssemblyName System.Drawing

# Configuration
$script:BACKUP_DIR = "$env:USERPROFILE\.ableton-font-backup"
$script:ATKINSON_URL = "https://github.com/googlefonts/atkinson-hyperlegible/raw/main/fonts/ttf/AtkinsonHyperlegible-Regular.ttf"
$script:ATKINSON_MIN_BYTES = 50000  # Sanity check - valid font should be well over 50KB

# Color Scheme - Professional Dark with Cyan and Blue
$script:COLOR_DARK_BG = [System.Drawing.Color]::FromArgb(25, 25, 28)           # Deeper dark
$script:COLOR_PANEL_BG = [System.Drawing.Color]::FromArgb(35, 35, 38)          # Panel background
$script:COLOR_LIGHTER_BG = [System.Drawing.Color]::FromArgb(50, 50, 55)        # Input backgrounds
$script:COLOR_TEXT = [System.Drawing.Color]::FromArgb(240, 240, 245)           # Soft white
$script:COLOR_TEXT_DIM = [System.Drawing.Color]::FromArgb(160, 160, 170)       # Dimmed text
$script:COLOR_CYAN = [System.Drawing.Color]::FromArgb(0, 212, 255)             # Bright cyan (main accent)
$script:COLOR_BLUE = [System.Drawing.Color]::FromArgb(45, 140, 255)            # Blue (restore button)
$script:COLOR_SUCCESS = [System.Drawing.Color]::FromArgb(76, 175, 80)          # Green

Write-Host "========================================" -ForegroundColor Cyan
Write-Host "Font Changer for Ableton - by Catch22 / 1134" -ForegroundColor Yellow
Write-Host "========================================" -ForegroundColor Cyan
Write-Host ""
Write-Host "Replaces ALL fonts automatically - works with Live 11, 12, and future versions." -ForegroundColor Green
Write-Host ""

# Admin check - needed to write to Program Files / ProgramData
$isAdmin = ([Security.Principal.WindowsPrincipal][Security.Principal.WindowsIdentity]::GetCurrent()).IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)
if (-not $isAdmin) {
    Write-Host "WARNING: Not running as Administrator." -ForegroundColor Yellow
    Write-Host "If Ableton is installed in Program Files, this may fail." -ForegroundColor Yellow
    Write-Host "Right-click START-HERE.bat and choose 'Run as administrator' if you have issues." -ForegroundColor Yellow
    Write-Host ""
}

# Available Fonts List
$script:AvailableFonts = @(
    @{ Name = "Atkinson Hyperlegible"; File = "atkinson.ttf"; Type = "Download"; Url = $script:ATKINSON_URL; Description = "Designed for low vision" }
    @{ Name = "Comic Sans MS"; File = "comic.ttf"; Type = "System"; Description = "Great for dyslexia" }
    @{ Name = "Verdana"; File = "verdana.ttf"; Type = "System"; Description = "Screen optimized" }
    @{ Name = "Arial"; File = "arial.ttf"; Type = "System"; Description = "Clean and simple" }
    @{ Name = "Tahoma"; File = "tahoma.ttf"; Type = "System"; Description = "Clear letterforms" }
    @{ Name = "Trebuchet MS"; File = "trebuc.ttf"; Type = "System"; Description = "Good spacing" }
    @{ Name = "Segoe UI"; File = "segoeui.ttf"; Type = "System"; Description = "Modern clarity" }
)

# Find Ableton Installation
function Find-AbletonInstallation {
    Write-Host "Searching for Ableton installation..." -ForegroundColor Green
    Write-Host ""
    
    # Search ProgramData FIRST (Live 12), then Program Files (Live 11)
    $possiblePaths = @(
        "C:\ProgramData\Ableton",
        "C:\Program Files\Ableton",
        "C:\Program Files (x86)\Ableton"
    )
    
    foreach ($basePath in $possiblePaths) {
        Write-Host "  Checking: " -NoNewline -ForegroundColor Gray
        Write-Host $basePath -ForegroundColor White
        
        if (Test-Path $basePath) {
            $versions = Get-ChildItem -Path $basePath -Directory -ErrorAction SilentlyContinue | 
                        Where-Object { $_.Name -match "Live \d+" }
            
            foreach ($version in $versions) {
                $resourcesPath = Join-Path $version.FullName "Resources\Fonts"
                
                if (Test-Path $resourcesPath) {
                    Write-Host "  [FOUND] " -NoNewline -ForegroundColor Green
                    Write-Host $version.Name -ForegroundColor Cyan
                    Write-Host "  Font Path: " -NoNewline -ForegroundColor Gray
                    Write-Host $resourcesPath -ForegroundColor Yellow
                    Write-Host ""
                    
                    # Count and list fonts
                    $fonts = Get-ChildItem -Path $resourcesPath -Filter "*.ttf"
                    Write-Host "  Font files in this installation:" -ForegroundColor Green
                    foreach ($font in $fonts) {
                        Write-Host "    - " -NoNewline -ForegroundColor DarkGray
                        Write-Host $font.Name -ForegroundColor White
                    }
                    Write-Host ""
                    Write-Host "  Total: $($fonts.Count) font files" -ForegroundColor Green
                    Write-Host ""
                    
                    return @{
                        Version = $version.Name
                        Path = $resourcesPath
                        BasePath = $basePath
                        FontCount = $fonts.Count
                    }
                }
            }
        } else {
            Write-Host "  Not found" -ForegroundColor DarkGray
        }
    }
    
    Write-Host ""
    Write-Host "  [ERROR] Ableton Live not found!" -ForegroundColor Red
    Write-Host ""
    return $null
}

# Get Font from System
function Get-SystemFont {
    param($FontName)
    
    $fontPath = "$env:windir\Fonts\$FontName"
    if (Test-Path $fontPath) {
        Write-Host "  Using system font: $FontName" -ForegroundColor Green
        return $fontPath
    }
    
    Write-Host "  System font not found: $FontName" -ForegroundColor Yellow
    return $null
}

# Download Font
function Download-Font {
    param($Url, $Destination)
    
    try {
        Write-Host "  Downloading font..." -ForegroundColor Cyan
        [Net.ServicePointManager]::SecurityProtocol = [Net.SecurityProtocolType]::Tls12
        $webClient = New-Object System.Net.WebClient
        $webClient.DownloadFile($Url, $Destination)
        Write-Host "  Download complete!" -ForegroundColor Green
        return $true
    }
    catch {
        Write-Host "  Download failed: $_" -ForegroundColor Red
        return $false
    }
}

# Install Font Function
function Install-SelectedFont {
    param(
        $FontInfo,
        $StatusLabel,
        $ProgressBar,
        $CustomPath = $null
    )
    
    try {
        $ProgressBar.Visible = $true
        $ProgressBar.Style = "Marquee"
        
        Write-Host ""
        Write-Host "========================================" -ForegroundColor Cyan
        Write-Host "INSTALLING: $($FontInfo.Name)" -ForegroundColor Yellow
        Write-Host "========================================" -ForegroundColor Cyan
        Write-Host ""
        
        # Update status
        $StatusLabel.Text = "Finding Ableton installation..."
        $StatusLabel.ForeColor = $script:COLOR_CYAN
        [System.Windows.Forms.Application]::DoEvents()
        
        # Find Ableton
        $abletonInfo = Find-AbletonInstallation
        if (-not $abletonInfo) {
            [System.Windows.Forms.MessageBox]::Show(
                "Ableton Live installation not found. Please install Ableton Live first.",
                "Error",
                [System.Windows.Forms.MessageBoxButtons]::OK,
                [System.Windows.Forms.MessageBoxIcon]::Error
            )
            return $false
        }
        
        # Get font file
        $fontFilePath = $null
        
        if ($CustomPath) {
            Write-Host "Using custom font: $CustomPath" -ForegroundColor Cyan
            $fontFilePath = $CustomPath
        }
        elseif ($FontInfo.Type -eq "System") {
            $fontFilePath = Get-SystemFont $FontInfo.File
        }
        elseif ($FontInfo.Type -eq "Download") {
            $StatusLabel.Text = "Downloading $($FontInfo.Name)..."
            [System.Windows.Forms.Application]::DoEvents()
            
            $tempFont = Join-Path $env:TEMP $FontInfo.File
            if (-not (Download-Font -Url $FontInfo.Url -Destination $tempFont)) {
                throw "Failed to download font"
            }
            # Sanity check - make sure what we downloaded is actually a font-sized file
            $downloadedSize = (Get-Item $tempFont).Length
            if ($downloadedSize -lt $script:ATKINSON_MIN_BYTES) {
                Remove-Item $tempFont -Force -ErrorAction SilentlyContinue
                throw "Downloaded file appears invalid (too small: $downloadedSize bytes). Please check your internet connection and try again."
            }
            $fontFilePath = $tempFont
        }
        
        if (-not $fontFilePath -or -not (Test-Path $fontFilePath)) {
            throw "Font file not found: $fontFilePath"
        }
        
        Write-Host "Font source ready: $fontFilePath" -ForegroundColor Green
        Write-Host ""
        
        # Create backup
        $StatusLabel.Text = "Creating backup of original fonts..."
        [System.Windows.Forms.Application]::DoEvents()
        
        Write-Host "Creating backup..." -ForegroundColor Yellow
        
        if (-not (Test-Path $script:BACKUP_DIR)) {
            New-Item -ItemType Directory -Path $script:BACKUP_DIR -Force | Out-Null
        }
        
        $timestamp = Get-Date -Format "yyyyMMdd_HHmmss"
        $backupPath = Join-Path $script:BACKUP_DIR $timestamp
        New-Item -ItemType Directory -Path $backupPath -Force | Out-Null
        
        # Back up ALL .ttf files
        $fontFiles = Get-ChildItem -Path $abletonInfo.Path -Filter "*.ttf"
        $backupCount = 0
        foreach ($file in $fontFiles) {
            Copy-Item -Path $file.FullName -Destination $backupPath -Force
            Write-Host "  Backed up: " -NoNewline -ForegroundColor DarkGray
            Write-Host $file.Name -ForegroundColor Gray
            $backupCount++
        }
        
        Write-Host ""
        Write-Host "  Successfully backed up $backupCount fonts!" -ForegroundColor Green
        Write-Host "  Backup location: " -NoNewline -ForegroundColor Gray
        Write-Host $backupPath -ForegroundColor Yellow
        Write-Host ""
        
        # Replace fonts - SMART VERSION: Replace ALL .ttf files!
        $StatusLabel.Text = "Replacing ALL font files with $($FontInfo.Name)..."
        [System.Windows.Forms.Application]::DoEvents()
        
        Write-Host "Replacing font files..." -ForegroundColor Yellow
        Write-Host "(Replacing ALL .ttf files to ensure compatibility)" -ForegroundColor Cyan
        Write-Host ""
        
        $replacedCount = 0
        foreach ($file in $fontFiles) {
            $targetPath = $file.FullName
            Copy-Item -Path $fontFilePath -Destination $targetPath -Force
            Write-Host "  Replaced: " -NoNewline -ForegroundColor DarkGray
            Write-Host $file.Name -ForegroundColor Green
            $replacedCount++
        }
        
        Write-Host ""
        Write-Host "  Successfully replaced $replacedCount font files!" -ForegroundColor Green
        Write-Host ""
        
        # Cleanup temp file if downloaded
        if ($FontInfo.Type -eq "Download" -and (Test-Path $fontFilePath)) {
            Remove-Item $fontFilePath -Force -ErrorAction SilentlyContinue
        }
        
        $StatusLabel.Text = "[SUCCESS] $($FontInfo.Name) installed! Restart Ableton Live."
        $StatusLabel.ForeColor = $script:COLOR_SUCCESS
        
        Write-Host "========================================" -ForegroundColor Green
        Write-Host "INSTALLATION COMPLETE!" -ForegroundColor Green
        Write-Host "========================================" -ForegroundColor Green
        Write-Host ""
        Write-Host "Font: $($FontInfo.Name)" -ForegroundColor Cyan
        Write-Host "Files replaced: $replacedCount" -ForegroundColor Cyan
        Write-Host ""
        Write-Host "NEXT STEP: Fully quit and restart Ableton Live" -ForegroundColor Yellow
        Write-Host "(Alt+F4 or File -> Quit, then reopen)" -ForegroundColor Yellow
        Write-Host ""
        
        # Play NFP Completion sound (pleasant Windows notification)
        $soundPath = "$env:windir\Media\Windows NFP Completion.wav"
        if (Test-Path $soundPath) {
            $player = New-Object System.Media.SoundPlayer($soundPath)
            $player.Play()
        } else {
            [System.Media.SystemSounds]::Question.Play()
        }
        
        [System.Windows.Forms.MessageBox]::Show(
            "SUCCESS - FONT INSTALLED!`n`n" +
            "Font: $($FontInfo.Name)`n" +
            "Replaced: $replacedCount files`n`n" +
            "IMPORTANT: Close Ableton Live COMPLETELY and restart it.`n" +
            "(Use Alt+F4 or File -> Quit)`n`n" +
            "Backup location:`n$backupPath",
            "Installation Complete",
            [System.Windows.Forms.MessageBoxButtons]::OK,
            [System.Windows.Forms.MessageBoxIcon]::Information
        )
        
        return $true
    }
    catch {
        $StatusLabel.Text = "[ERROR] Installation failed"
        $StatusLabel.ForeColor = [System.Drawing.Color]::Red
        
        Write-Host ""
        Write-Host "========================================" -ForegroundColor Red
        Write-Host "ERROR: $($_.Exception.Message)" -ForegroundColor Red
        Write-Host "========================================" -ForegroundColor Red
        Write-Host ""
        
        [System.Windows.Forms.MessageBox]::Show(
            "Installation failed: $($_.Exception.Message)",
            "Error",
            [System.Windows.Forms.MessageBoxButtons]::OK,
            [System.Windows.Forms.MessageBoxIcon]::Error
        )
        return $false
    }
    finally {
        $ProgressBar.Visible = $false
    }
}

# Restore Original Fonts
function Restore-OriginalFonts {
    param($StatusLabel, $ProgressBar)
    
    try {
        if (-not (Test-Path $script:BACKUP_DIR)) {
            [System.Windows.Forms.MessageBox]::Show(
                "No backups found.",
                "No Backups",
                [System.Windows.Forms.MessageBoxButtons]::OK,
                [System.Windows.Forms.MessageBoxIcon]::Warning
            )
            return $false
        }
        
        $backups = Get-ChildItem -Path $script:BACKUP_DIR -Directory | Sort-Object Name -Descending
        
        if ($backups.Count -eq 0) {
            [System.Windows.Forms.MessageBox]::Show(
                "No backups available.",
                "No Backups",
                [System.Windows.Forms.MessageBoxButtons]::OK,
                [System.Windows.Forms.MessageBoxIcon]::Warning
            )
            return $false
        }
        
        $result = [System.Windows.Forms.MessageBox]::Show(
            "Restore your original Ableton fonts?",
            "Confirm Restore",
            [System.Windows.Forms.MessageBoxButtons]::YesNo,
            [System.Windows.Forms.MessageBoxIcon]::Question
        )
        
        if ($result -ne "Yes") { return $false }
        
        $ProgressBar.Visible = $true
        $ProgressBar.Style = "Marquee"
        
        Write-Host ""
        Write-Host "========================================" -ForegroundColor Cyan
        Write-Host "RESTORING ORIGINAL FONTS" -ForegroundColor Yellow
        Write-Host "========================================" -ForegroundColor Cyan
        Write-Host ""
        
        $StatusLabel.Text = "Restoring original fonts..."
        $StatusLabel.ForeColor = $script:COLOR_CYAN
        [System.Windows.Forms.Application]::DoEvents()
        
        $abletonInfo = Find-AbletonInstallation
        if (-not $abletonInfo) {
            throw "Ableton Live installation not found"
        }
        
        $selectedBackup = $backups[0]
        $backupFonts = Get-ChildItem -Path $selectedBackup.FullName -Filter "*.ttf"
        
        Write-Host "Restoring from backup: $($selectedBackup.Name)" -ForegroundColor Yellow
        Write-Host ""
        
        $restoredCount = 0
        foreach ($font in $backupFonts) {
            $destPath = Join-Path $abletonInfo.Path $font.Name
            Copy-Item -Path $font.FullName -Destination $destPath -Force
            Write-Host "  Restored: " -NoNewline -ForegroundColor DarkGray
            Write-Host $font.Name -ForegroundColor Green
            $restoredCount++
        }
        
        Write-Host ""
        Write-Host "  Successfully restored $restoredCount font files!" -ForegroundColor Green
        Write-Host ""
        
        $StatusLabel.Text = "[SUCCESS] Original fonts restored! Restart Ableton Live."
        $StatusLabel.ForeColor = $script:COLOR_BLUE
        
        Write-Host "========================================" -ForegroundColor Green
        Write-Host "RESTORE COMPLETE!" -ForegroundColor Green
        Write-Host "========================================" -ForegroundColor Green
        Write-Host ""
        Write-Host "NEXT STEP: Fully quit and restart Ableton Live" -ForegroundColor Yellow
        Write-Host ""
        
        # Play NFP Completion sound (pleasant Windows notification)
        $soundPath = "$env:windir\Media\Windows NFP Completion.wav"
        if (Test-Path $soundPath) {
            $player = New-Object System.Media.SoundPlayer($soundPath)
            $player.Play()
        } else {
            [System.Media.SystemSounds]::Question.Play()
        }
        
        [System.Windows.Forms.MessageBox]::Show(
            "SUCCESS - ORIGINAL FONTS RESTORED!`n`n" +
            "Restored: $restoredCount files`n`n" +
            "IMPORTANT: Close Ableton Live COMPLETELY and restart it.",
            "Restore Complete",
            [System.Windows.Forms.MessageBoxButtons]::OK,
            [System.Windows.Forms.MessageBoxIcon]::Information
        )
        
        return $true
    }
    catch {
        $StatusLabel.Text = "[ERROR] Restore failed"
        $StatusLabel.ForeColor = [System.Drawing.Color]::Red
        
        Write-Host ""
        Write-Host "========================================" -ForegroundColor Red
        Write-Host "ERROR: $($_.Exception.Message)" -ForegroundColor Red
        Write-Host "========================================" -ForegroundColor Red
        Write-Host ""
        
        [System.Windows.Forms.MessageBox]::Show(
            "Restore failed: $($_.Exception.Message)",
            "Error",
            [System.Windows.Forms.MessageBoxButtons]::OK,
            [System.Windows.Forms.MessageBoxIcon]::Error
        )
        return $false
    }
    finally {
        $ProgressBar.Visible = $false
    }
}

Write-Host "Creating GUI..." -ForegroundColor Cyan
Write-Host ""

# Create Main Form
$form = New-Object System.Windows.Forms.Form
$form.Text = "Font Changer for Ableton"
$form.Size = New-Object System.Drawing.Size(720, 650)
$form.StartPosition = "CenterScreen"
$form.FormBorderStyle = "FixedDialog"
$form.MaximizeBox = $false
$form.BackColor = $script:COLOR_DARK_BG
$form.ForeColor = $script:COLOR_TEXT

# Header Panel
$headerPanel = New-Object System.Windows.Forms.Panel
$headerPanel.Location = New-Object System.Drawing.Point(0, 0)
$headerPanel.Size = New-Object System.Drawing.Size(720, 80)
$headerPanel.BackColor = $script:COLOR_PANEL_BG
$form.Controls.Add($headerPanel)

# Title Label
$titleLabel = New-Object System.Windows.Forms.Label
$titleLabel.Location = New-Object System.Drawing.Point(20, 20)
$titleLabel.Size = New-Object System.Drawing.Size(680, 40)
$titleLabel.Text = "Font Changer for Ableton"
$titleLabel.Font = New-Object System.Drawing.Font("Segoe UI", 22, [System.Drawing.FontStyle]::Bold)
$titleLabel.ForeColor = $script:COLOR_CYAN
$titleLabel.TextAlign = "MiddleCenter"
$headerPanel.Controls.Add($titleLabel)

# Main content
$contentY = 100

# Detected Ableton
$detectedLabel = New-Object System.Windows.Forms.Label
$detectedLabel.Location = New-Object System.Drawing.Point(30, $contentY)
$detectedLabel.Size = New-Object System.Drawing.Size(200, 25)
$detectedLabel.Text = "Detected Ableton:"
$detectedLabel.Font = New-Object System.Drawing.Font("Segoe UI", 11, [System.Drawing.FontStyle]::Bold)
$detectedLabel.ForeColor = $script:COLOR_TEXT
$form.Controls.Add($detectedLabel)

$versionDisplay = New-Object System.Windows.Forms.Label
$versionDisplay.Location = New-Object System.Drawing.Point(240, $contentY)
$versionDisplay.Size = New-Object System.Drawing.Size(450, 25)
$versionDisplay.Font = New-Object System.Drawing.Font("Segoe UI", 11)
$versionDisplay.ForeColor = $script:COLOR_CYAN
$form.Controls.Add($versionDisplay)

$contentY += 40

# Font Selection
$fontSelectLabel = New-Object System.Windows.Forms.Label
$fontSelectLabel.Location = New-Object System.Drawing.Point(30, $contentY)
$fontSelectLabel.Size = New-Object System.Drawing.Size(660, 25)
$fontSelectLabel.Text = "Select Font:"
$fontSelectLabel.Font = New-Object System.Drawing.Font("Segoe UI", 12, [System.Drawing.FontStyle]::Bold)
$fontSelectLabel.ForeColor = $script:COLOR_TEXT
$form.Controls.Add($fontSelectLabel)

$contentY += 35

# Font Dropdown
$fontComboBox = New-Object System.Windows.Forms.ComboBox
$fontComboBox.Location = New-Object System.Drawing.Point(30, $contentY)
$fontComboBox.Size = New-Object System.Drawing.Size(660, 35)
$fontComboBox.DropDownStyle = "DropDownList"
$fontComboBox.Font = New-Object System.Drawing.Font("Segoe UI", 12)
$fontComboBox.BackColor = $script:COLOR_LIGHTER_BG
$fontComboBox.ForeColor = $script:COLOR_TEXT
$fontComboBox.FlatStyle = "Flat"

foreach ($font in $script:AvailableFonts) {
    $displayText = "$($font.Name) - $($font.Description)"
    $fontComboBox.Items.Add($displayText) | Out-Null
}
$fontComboBox.SelectedIndex = 0

$form.Controls.Add($fontComboBox)

$contentY += 50

# Preview Panel
$previewPanel = New-Object System.Windows.Forms.Panel
$previewPanel.Location = New-Object System.Drawing.Point(30, $contentY)
$previewPanel.Size = New-Object System.Drawing.Size(660, 150)
$previewPanel.BackColor = $script:COLOR_PANEL_BG
$previewPanel.BorderStyle = "FixedSingle"
$form.Controls.Add($previewPanel)

# Preview Title
$previewTitle = New-Object System.Windows.Forms.Label
$previewTitle.Location = New-Object System.Drawing.Point(10, 10)
$previewTitle.Size = New-Object System.Drawing.Size(640, 25)
$previewTitle.Text = "Font Preview:"
$previewTitle.Font = New-Object System.Drawing.Font("Segoe UI", 10, [System.Drawing.FontStyle]::Bold)
$previewTitle.ForeColor = $script:COLOR_CYAN
$previewPanel.Controls.Add($previewTitle)

# Preview Text
$previewText = New-Object System.Windows.Forms.Label
$previewText.Location = New-Object System.Drawing.Point(10, 45)
$previewText.Size = New-Object System.Drawing.Size(640, 95)
$previewText.Text = "Ableton Live"
$previewText.Font = New-Object System.Drawing.Font("Segoe UI", 24)
$previewText.ForeColor = $script:COLOR_TEXT
$previewText.TextAlign = "MiddleCenter"
$previewPanel.Controls.Add($previewText)

$contentY += 170

# Status Label
$statusLabel = New-Object System.Windows.Forms.Label
$statusLabel.Location = New-Object System.Drawing.Point(30, $contentY)
$statusLabel.Size = New-Object System.Drawing.Size(660, 30)
$statusLabel.Text = "Ready to install fonts"
$statusLabel.Font = New-Object System.Drawing.Font("Segoe UI", 10)
$statusLabel.ForeColor = $script:COLOR_CYAN
$statusLabel.TextAlign = "MiddleCenter"
$form.Controls.Add($statusLabel)

$contentY += 40

# Progress Bar
$progressBar = New-Object System.Windows.Forms.ProgressBar
$progressBar.Location = New-Object System.Drawing.Point(30, $contentY)
$progressBar.Size = New-Object System.Drawing.Size(660, 8)
$progressBar.Style = "Continuous"
$progressBar.Visible = $false
$form.Controls.Add($progressBar)

$contentY += 25

# Install Button
$installBtn = New-Object System.Windows.Forms.Button
$installBtn.Location = New-Object System.Drawing.Point(30, $contentY)
$installBtn.Size = New-Object System.Drawing.Size(660, 55)
$installBtn.Text = "INSTALL SELECTED FONT"
$installBtn.Font = New-Object System.Drawing.Font("Segoe UI", 14, [System.Drawing.FontStyle]::Bold)
$installBtn.BackColor = $script:COLOR_CYAN
$installBtn.ForeColor = $script:COLOR_DARK_BG
$installBtn.FlatStyle = "Flat"
$installBtn.FlatAppearance.BorderSize = 0
$installBtn.Cursor = [System.Windows.Forms.Cursors]::Hand
$form.Controls.Add($installBtn)

$contentY += 65

# Restore Button
$restoreBtn = New-Object System.Windows.Forms.Button
$restoreBtn.Location = New-Object System.Drawing.Point(30, $contentY)
$restoreBtn.Size = New-Object System.Drawing.Size(320, 45)
$restoreBtn.Text = "Restore Original Fonts"
$restoreBtn.Font = New-Object System.Drawing.Font("Segoe UI", 11)
$restoreBtn.BackColor = $script:COLOR_BLUE
$restoreBtn.ForeColor = $script:COLOR_TEXT
$restoreBtn.FlatStyle = "Flat"
$restoreBtn.FlatAppearance.BorderSize = 0
$restoreBtn.Cursor = [System.Windows.Forms.Cursors]::Hand
$form.Controls.Add($restoreBtn)

# Browse Button
$browseBtn = New-Object System.Windows.Forms.Button
$browseBtn.Location = New-Object System.Drawing.Point(370, $contentY)
$browseBtn.Size = New-Object System.Drawing.Size(320, 45)
$browseBtn.Text = "Browse for Custom Font..."
$browseBtn.Font = New-Object System.Drawing.Font("Segoe UI", 11)
$browseBtn.BackColor = $script:COLOR_LIGHTER_BG
$browseBtn.ForeColor = $script:COLOR_TEXT
$browseBtn.FlatStyle = "Flat"
$browseBtn.FlatAppearance.BorderSize = 0
$browseBtn.Cursor = [System.Windows.Forms.Cursors]::Hand
$form.Controls.Add($browseBtn)

# Event Handlers
$fontComboBox.Add_SelectedIndexChanged({
    $selectedIndex = $fontComboBox.SelectedIndex
    $selectedFont = $script:AvailableFonts[$selectedIndex]
    
    if ($selectedFont.Type -eq "System") {
        try {
            $fontFamily = New-Object System.Drawing.FontFamily($selectedFont.Name)
            $previewText.Font = New-Object System.Drawing.Font($fontFamily, 24)
        }
        catch {
            # Keep default
        }
    }
    else {
        $previewText.Font = New-Object System.Drawing.Font("Segoe UI", 24)
    }
})

$installBtn.Add_Click({
    $installBtn.Enabled = $false
    $restoreBtn.Enabled = $false
    $browseBtn.Enabled = $false
    $fontComboBox.Enabled = $false
    
    $selectedIndex = $fontComboBox.SelectedIndex
    $selectedFont = $script:AvailableFonts[$selectedIndex]
    
    Install-SelectedFont -FontInfo $selectedFont -StatusLabel $statusLabel -ProgressBar $progressBar
    
    $installBtn.Enabled = $true
    $restoreBtn.Enabled = $true
    $browseBtn.Enabled = $true
    $fontComboBox.Enabled = $true
})

$restoreBtn.Add_Click({
    $installBtn.Enabled = $false
    $restoreBtn.Enabled = $false
    $browseBtn.Enabled = $false
    
    Restore-OriginalFonts -StatusLabel $statusLabel -ProgressBar $progressBar
    
    $installBtn.Enabled = $true
    $restoreBtn.Enabled = $true
    $browseBtn.Enabled = $true
})

$browseBtn.Add_Click({
    $openFileDialog = New-Object System.Windows.Forms.OpenFileDialog
    $openFileDialog.Filter = "Font Files (*.ttf;*.otf)|*.ttf;*.otf|TrueType (*.ttf)|*.ttf|OpenType (*.otf)|*.otf"
    $openFileDialog.Title = "Select Font File"
    
    # Try user fonts folder first
    $userFontsPath = "$env:LOCALAPPDATA\Microsoft\Windows\Fonts"
    $systemFontsPath = "$env:windir\Fonts"
    $downloadsPath = "$env:USERPROFILE\Downloads"
    
    if (Test-Path $userFontsPath) {
        $openFileDialog.InitialDirectory = $userFontsPath
    } elseif (Test-Path $systemFontsPath) {
        $openFileDialog.InitialDirectory = $systemFontsPath
    } else {
        $openFileDialog.InitialDirectory = $downloadsPath
    }
    
    if ($openFileDialog.ShowDialog() -eq "OK") {
        $installBtn.Enabled = $false
        $restoreBtn.Enabled = $false
        $browseBtn.Enabled = $false
        $fontComboBox.Enabled = $false
        
        $customFontInfo = @{
            Name = [System.IO.Path]::GetFileNameWithoutExtension($openFileDialog.FileName)
            Type = "Custom"
        }
        Install-SelectedFont -FontInfo $customFontInfo -StatusLabel $statusLabel -ProgressBar $progressBar -CustomPath $openFileDialog.FileName
        
        $installBtn.Enabled = $true
        $restoreBtn.Enabled = $true
        $browseBtn.Enabled = $true
        $fontComboBox.Enabled = $true
    }
})

Write-Host "Initializing..." -ForegroundColor Cyan
Write-Host ""

# Initialize
$abletonInfo = Find-AbletonInstallation
if ($abletonInfo) {
    $versionDisplay.Text = "$($abletonInfo.Version) ($($abletonInfo.FontCount) fonts)"
    $versionDisplay.ForeColor = $script:COLOR_CYAN
    Write-Host "Ready!" -ForegroundColor Green
    Write-Host ""
} else {
    $versionDisplay.Text = "Not Found - Please install Ableton Live"
    $versionDisplay.ForeColor = [System.Drawing.Color]::Red
    $statusLabel.Text = "[WARNING] Ableton Live not detected"
    $statusLabel.ForeColor = [System.Drawing.Color]::Red
    $installBtn.Enabled = $false
    Write-Host "Ableton not found" -ForegroundColor Yellow
    Write-Host ""
}

# Warn in GUI if not admin
if (-not $isAdmin) {
    $statusLabel.Text = "[WARNING] Not running as admin - right-click bat > Run as administrator if install fails"
    $statusLabel.ForeColor = [System.Drawing.Color]::Orange
}

Write-Host "Launching GUI..." -ForegroundColor Cyan
Write-Host ""

# Show form
[void]$form.ShowDialog()
