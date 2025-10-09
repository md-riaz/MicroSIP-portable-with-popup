# Clean, single-version script
param(
    $caller,
    [switch]$ShowUI,
    [int]$DelayMs = 300
)

# DIAGNOSTICS: record environment so we can debug runs from MicroSIP vs manual runs
try {
    $diag = [ordered]@{
        Time = (Get-Date).ToString('u')
        PID = $PID
        User = ([System.Security.Principal.WindowsIdentity]::GetCurrent()).Name
        UserNameEnv = $env:USERNAME
        SessionName = $env:SESSIONNAME
        UserInteractive = [System.Environment]::UserInteractive
    }
    $proc = Get-Process -Id $PID -ErrorAction SilentlyContinue
    if ($proc) { $diag.SessionId = $proc.SessionId }
    $cim = Get-CimInstance Win32_Process -Filter "ProcessId=$PID" -ErrorAction SilentlyContinue
    if ($cim) { $diag.CommandLine = $cim.CommandLine }
    Add-Content -Path "$PSScriptRoot\incoming_log.txt" -Value ( ($diag | ConvertTo-Json -Depth 3) )
} catch {
    Add-Content -Path "$PSScriptRoot\incoming_log.txt" -Value ("DIAG ERROR: $_")
}

# Safe append that records the caller we received
try {
    $logLine = "{0:u} - Caller: {1}" -f (Get-Date), $caller
    Add-Content -Path "$PSScriptRoot\incoming_log.txt" -Value $logLine
} catch {
    Add-Content -Path "$PSScriptRoot\incoming_log.txt" -Value ("LOG ERROR: $_")
}

# Check if caller is provided
if (-not $caller) {
    Add-Content -Path "$PSScriptRoot\incoming_log.txt" -Value ("{0:u} - Error: Caller number is required." -f (Get-Date))
    Write-Host "Error: Caller number is required."
    exit 1
}

# URLs for WHMCS & Chatwoot
# URL-encode caller to avoid malformed URLs or accidental shell characters
$encodedCaller = [uri]::EscapeDataString($caller)

$whmcsURL = "https://account.alpha.net.bd/caller.php?cid=$encodedCaller"
$chatwootURL = "https://cwt.mdriaz.com.bd/app/accounts/1/contacts?search=$encodedCaller"

# If this process is not the UI process, spawn a detached UI process and exit quickly so MicroSIP isn't blocked by a modal dialog
if (-not $ShowUI) {
    try {
        # Build argument array to avoid complex quoting
        $uiArgs = @(
            '-NoProfile',
            '-NoLogo',
            '-Sta',
            '-ExecutionPolicy', 'Bypass',
            '-File', "$PSScriptRoot\find_caller.ps1",
            '-ShowUI',
            '-caller', $caller,
            '-DelayMs', $DelayMs
        )
    # Start UI host hidden (avoids a minimized console forcing the WinForms window minimized)
    Start-Process -FilePath 'powershell.exe' -ArgumentList $uiArgs -WorkingDirectory $PSScriptRoot -WindowStyle Hidden
    Add-Content -Path "$PSScriptRoot\incoming_log.txt" -Value (("{0:u} - Spawned UI process (hidden host) with args: {1}" -f (Get-Date), ($uiArgs -join ' ')))
    } catch {
        Add-Content -Path "$PSScriptRoot\incoming_log.txt" -Value (("{0:u} - Failed to spawn UI process: {1}" -f (Get-Date), $_))
        # Fallback: open WHMCS directly if spawn fails
        try { Start-Process -FilePath $whmcsURL } catch { Add-Content -Path "$PSScriptRoot\incoming_log.txt" -Value (("{0:u} - Fallback open failed: {1}" -f (Get-Date), $_)) }
    }
    exit 0
}

# Debug URLs
Write-Host "WHMCS URL: $whmcsURL"
Write-Host "Chatwoot URL: $chatwootURL"

# Import user32.dll to bring window to front
Add-Type @"
    using System;
    using System.Runtime.InteropServices;
    public class Win32 {
        [DllImport("user32.dll")]
        public static extern bool SetForegroundWindow(IntPtr hWnd);
    }
"@

# Load Windows Forms
Add-Type -AssemblyName System.Windows.Forms
Add-Type -AssemblyName System.Drawing

# Check if images exist; allow operation to continue without images (log warnings)
if (-not (Test-Path "$PSScriptRoot\whmcs.png")) {
    Add-Content -Path "$PSScriptRoot\incoming_log.txt" -Value ("{0:u} - Warning: whmcs.png not found in $PSScriptRoot." -f (Get-Date))
}
if (-not (Test-Path "$PSScriptRoot\chatwoot.png")) {
    Add-Content -Path "$PSScriptRoot\incoming_log.txt" -Value ("{0:u} - Warning: chatwoot.png not found in $PSScriptRoot." -f (Get-Date))
}

# Load images if present, otherwise set to $null
try {
    $whmcsImage = if (Test-Path "$PSScriptRoot\whmcs.png") { [System.Drawing.Image]::FromFile("$PSScriptRoot\whmcs.png") } else { $null }
} catch { Add-Content -Path "$PSScriptRoot\incoming_log.txt" -Value ("{0:u} - Error loading whmcs.png: $_" -f (Get-Date)); $whmcsImage = $null }
try {
    $chatwootImage = if (Test-Path "$PSScriptRoot\chatwoot.png") { [System.Drawing.Image]::FromFile("$PSScriptRoot\chatwoot.png") } else { $null }
} catch { Add-Content -Path "$PSScriptRoot\incoming_log.txt" -Value ("{0:u} - Error loading chatwoot.png: $_" -f (Get-Date)); $chatwootImage = $null }

# Create Form
$form = New-Object System.Windows.Forms.Form
$form.Text = "Microsip Lookup Caller: $caller"
$form.Size = New-Object System.Drawing.Size(400, 300)
$form.StartPosition = "CenterScreen"
$form.TopMost = $true  # Ensure it appears on top
$form.ShowInTaskbar = $true
$form.Opacity = 1.0

# Ensure the form is placed on the primary screen center (helps on multi-monitor / Windows 11)
# Using CenterScreen above; keep manual positioning logic out to avoid off-screen math errors

# Function to create buttons with images
function Create-Button {
    param ($text, $image, $url, $x, $y)
    
    Write-Host "Creating button for URL: $url"  # Debug statement

    $button = New-Object System.Windows.Forms.Button
    $button.Text = $text
    $button.Image = $image
    $button.TextAlign = "BottomCenter"
    $button.ImageAlign = "TopCenter"
    $button.Size = New-Object System.Drawing.Size(150, 80)
    $button.Location = New-Object System.Drawing.Point($x, $y)
    $button.AccessibleName = $text
    $button.TabIndex = $x

    # Use a script block with a closure to capture the $url variable
    $button.Add_Click({
        param ($sender, $e)
        try {
            Add-Content -Path "$PSScriptRoot\incoming_log.txt" -Value ("{0:u} - Opening URL: {1}" -f (Get-Date), $url)
            if (-not [string]::IsNullOrEmpty($url)) {
                # Use Start-Process directly to avoid shell parsing/injection
                Start-Process -FilePath $url -ErrorAction Stop
            } else {
                Add-Content -Path "$PSScriptRoot\incoming_log.txt" -Value ("{0:u} - Error: URL is empty." -f (Get-Date))
            }
        } catch {
            Add-Content -Path "$PSScriptRoot\incoming_log.txt" -Value ("{0:u} - Error opening URL {1} : {2}" -f (Get-Date), $url, $_)
        }
        $form.Close()
    }.GetNewClosure())  # Capture the $url variable

    return $button
}

# Create Buttons
$whmcsButton = Create-Button "WHMCS" $whmcsImage $whmcsURL 25 50
$chatwootButton = Create-Button "Chatwoot" $chatwootImage $chatwootURL 205 50

# Open All Button (Opens both URLs)
$openAllButton = New-Object System.Windows.Forms.Button
$openAllButton.Text = "Open All"
$openAllButton.Size = New-Object System.Drawing.Size(330, 50)
$openAllButton.Location = New-Object System.Drawing.Point(25, 150)

$openAllButton.Add_Click({
    try {
        Add-Content -Path "$PSScriptRoot\incoming_log.txt" -Value ("{0:u} - Opening both URLs" -f (Get-Date))
        Start-Process -FilePath $whmcsURL -ErrorAction SilentlyContinue
        Start-Process -FilePath $chatwootURL -ErrorAction SilentlyContinue
    } catch {
        Add-Content -Path "$PSScriptRoot\incoming_log.txt" -Value ("{0:u} - Error opening both URLs: $_" -f (Get-Date))
    }
    $form.Close()
})

# Add Buttons to Form
$form.Controls.Add($whmcsButton)
$form.Controls.Add($chatwootButton)
$form.Controls.Add($openAllButton)

# Show the Form and bring it to the front
[System.Windows.Forms.Application]::EnableVisualStyles()
# --- EXTRA DIAGNOSTICS: record form/screen/thread state before showing the UI ---
try {
    $threadApartment = [System.Threading.Thread]::CurrentThread.ApartmentState.ToString()
    $uiInfo = [ordered]@{
        Time = (Get-Date).ToString('u')
        FormHandle = if ($form -and $form.Handle) { $form.Handle.ToInt64() } else { $null }
        Visible = if ($form) { $form.Visible } else { $null }
        WindowState = if ($form) { $form.WindowState.ToString() } else { $null }
        Location = if ($form) { $form.Location.ToString() } else { $null }
        Bounds = if ($form) { $form.Bounds.ToString() } else { $null }
        TopMost = $form.TopMost
        ThreadApartment = $threadApartment
    }
    Add-Content -Path "$PSScriptRoot\incoming_log.txt" -Value ( ($uiInfo | ConvertTo-Json -Depth 3) )

    # Log all screens and virtual screen - helps identify off-screen creation
    $screens = [System.Windows.Forms.Screen]::AllScreens | ForEach-Object {
        [ordered]@{
            DeviceName = $_.DeviceName
            Bounds = $_.Bounds.ToString()
            WorkingArea = $_.WorkingArea.ToString()
            Primary = $_.Primary
        }
    }
    Add-Content -Path "$PSScriptRoot\incoming_log.txt" -Value ( ($screens | ConvertTo-Json -Depth 3) )
    Add-Content -Path "$PSScriptRoot\incoming_log.txt" -Value ("VirtualScreen: " + [System.Windows.Forms.SystemInformation]::VirtualScreen.ToString())

    # Parent process info (if available)
    try {
        $currentProc = Get-Process -Id $PID -ErrorAction SilentlyContinue
        if ($currentProc) {
            $parent = Get-CimInstance Win32_Process -Filter "ProcessId=$($currentProc.Parent.ProcessId)" -ErrorAction SilentlyContinue
            if ($parent) { Add-Content -Path "$PSScriptRoot\incoming_log.txt" -Value ("ParentProcess: " + $parent.CommandLine) }
        }
    } catch {
        Add-Content -Path "$PSScriptRoot\incoming_log.txt" -Value ("ParentProcError: $_")
    }

    # Removed pre-create/hide probe to avoid accidentally keeping the form hidden/minimized
} catch {
    Add-Content -Path "$PSScriptRoot\incoming_log.txt" -Value ("UI-DIAG ERROR: $_")
}

# Optional delay to improve reliability of focus/visibility when launched alongside other windows
if ($DelayMs -gt 0) {
    Start-Sleep -Milliseconds $DelayMs
}

try {
    $form.Add_Shown({
        try {
            Add-Content -Path "$PSScriptRoot\incoming_log.txt" -Value ("{0:u} - FormShown" -f (Get-Date))
            if ($this.WindowState -ne [System.Windows.Forms.FormWindowState]::Normal) {
                $this.WindowState = [System.Windows.Forms.FormWindowState]::Normal
            }
            $this.Show()
            $this.BringToFront()
            $this.Activate()
            [Win32]::SetForegroundWindow($this.Handle) | Out-Null
        } catch {
            Add-Content -Path "$PSScriptRoot\incoming_log.txt" -Value ("{0:u} - Warning: SetForegroundWindow failed: $_" -f (Get-Date))
        }
    })

    # Safety: if form never becomes visible, open WHMCS automatically and close
    $visTimer = New-Object System.Windows.Forms.Timer
    $visTimer.Interval = 1500
    $visTimer.Add_Tick({
        try {
            if (-not $form.Visible) {
                Add-Content -Path "$PSScriptRoot\incoming_log.txt" -Value ("{0:u} - Safety: form not visible; auto-opening WHMCS" -f (Get-Date))
                Start-Process -FilePath $whmcsURL -ErrorAction SilentlyContinue
                $visTimer.Stop()
                $form.Close()
            } else {
                $visTimer.Stop()
            }
        } catch {
            Add-Content -Path "$PSScriptRoot\incoming_log.txt" -Value ("{0:u} - SafetyTimer error: $_" -f (Get-Date))
            $visTimer.Stop()
        }
    })
    $visTimer.Start()

    # Retry visibility once more after a short delay
    $retryTimer = New-Object System.Windows.Forms.Timer
    $retryTimer.Interval = 400
    $retryTimer.Add_Tick({
        try {
            if (-not $form.Visible -or $form.WindowState -ne [System.Windows.Forms.FormWindowState]::Normal) {
                $form.WindowState = [System.Windows.Forms.FormWindowState]::Normal
                $form.Show()
                $form.BringToFront()
                $form.Activate()
                [Win32]::SetForegroundWindow($form.Handle) | Out-Null
                Add-Content -Path "$PSScriptRoot\incoming_log.txt" -Value ("{0:u} - Retry forced show/normalize" -f (Get-Date))
            }
        } catch {
            Add-Content -Path "$PSScriptRoot\incoming_log.txt" -Value ("{0:u} - RetryTimer error: $_" -f (Get-Date))
        } finally {
            $retryTimer.Stop()
        }
    })
    $retryTimer.Start()

    # Run a standard message loop with the form as the main window
    [System.Windows.Forms.Application]::Run($form)
} catch {
    Add-Content -Path "$PSScriptRoot\incoming_log.txt" -Value ("{0:u} - UI Error: $_" -f (Get-Date))
}