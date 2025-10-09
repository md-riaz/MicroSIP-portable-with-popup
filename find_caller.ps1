# find_caller.ps1 — MicroSIP popup (detached UI, plain ASCII, no escaping, with logging)

# --- logging helper ---
$LogPath = Join-Path $PSScriptRoot 'incoming_log.txt'
function Write-Log([string]$msg) {
    try { Add-Content -Path $LogPath -Value ("{0} {1}" -f (Get-Date -Format s), $msg) } catch {}
}

# --- startup diagnostics ---
Write-Log "START script"
Write-Log "PSVersion=$($PSVersionTable.PSVersion) PID=$PID PWD=$((Get-Location).Path)"
Write-Log "ScriptPath=$PSCommandPath ScriptRoot=$PSScriptRoot"
Write-Log "ArgsRaw=[$($args -join ' | ')]"

# If not explicitly told to show UI, spawn a detached UI child and exit fast (prevents MicroSIP block)
if (-not ($args -contains '-ShowUI')) {
    Write-Log "Detaching UI child process"
    $childArgs = @(
        '-NoProfile','-ExecutionPolicy','Bypass','-Sta',
        '-File', $PSCommandPath,
        '-ShowUI'
    ) + $args
    try {
        Start-Process -FilePath 'powershell.exe' -ArgumentList $childArgs -WorkingDirectory $PSScriptRoot -WindowStyle Hidden
        Write-Log "Detached UI launched OK; exiting parent"
    } catch {
        Write-Log "Detach failed: $_"
    }
    exit
}

# Ensure STA (WinForms requires STA) — in case someone calls with -ShowUI directly without -Sta
if ([Threading.Thread]::CurrentThread.ApartmentState -ne 'STA') {
    Write-Log "Not STA, relaunching self with -Sta"
    $argsList = @('-NoProfile','-ExecutionPolicy','Bypass','-Sta','-File', $PSCommandPath) + $args
    try {
        Start-Process -FilePath 'powershell.exe' -ArgumentList $argsList -WorkingDirectory $PSScriptRoot -WindowStyle Hidden
        Write-Log "Relaunch invoked OK; exiting bootstrap"
    } catch {
        Write-Log "Relaunch failed: $_"
    }
    exit
}
Write-Log "Running in STA (UI child)"

# Extract caller exactly as provided (no escaping)
$caller = $null
# Accept first non-switch token as caller (so -ShowUI doesn't collide)
foreach ($a in $args) { if ($a -notlike '-*') { $caller = $a; break } }
Write-Log ("CallerArg=" + ($(if ($caller) { $caller } else { '<null>' })))

# Build URLs (NO ESCAPING)
$cid = if ($caller) { $caller } else { '' }
$whmcsURL    = "https://account.alpha.net.bd/caller.php?cid=$cid"
$chatwootURL = "https://cwt.mdriaz.com.bd/app/accounts/1/contacts?search=$cid"
Write-Log "WHMCS URL: $whmcsURL"
Write-Log "Chatwoot URL: $chatwootURL"

# UI
try {
    Add-Type -AssemblyName System.Windows.Forms
    Add-Type -AssemblyName System.Drawing
    Write-Log "WinForms loaded"
} catch {
    Write-Log "WinForms load failed: $_"
    try { Start-Process -FilePath $whmcsURL; Write-Log "Fallback opened WHMCS" } catch { Write-Log "Fallback failed: $_" }
    exit
}

$form = New-Object System.Windows.Forms.Form
$form.Text = if ($caller) { "Lookup - $caller" } else { "Lookup - no caller" }
$form.StartPosition = 'CenterScreen'
$form.TopMost = $true
$form.FormBorderStyle = 'FixedDialog'
$form.MaximizeBox = $false
$form.MinimizeBox = $false
$form.ClientSize = [System.Drawing.Size]::new(330,140)

function Open-Url([string]$url) {
    Write-Log "Open-Url requested: $url"
    if ([string]::IsNullOrWhiteSpace($url)) { Write-Log "Open-Url skipped: empty"; return }
    try { Start-Process -FilePath $url; Write-Log "Open-Url OK" } catch { Write-Log "Open-Url error: $_" }
}

$btn1 = New-Object System.Windows.Forms.Button
$btn1.Text = 'WHMCS'
$btn1.Size = [System.Drawing.Size]::new(150,40)
$btn1.Location = [System.Drawing.Point]::new(20,20)
$btn1.Add_Click({ Write-Log "Click WHMCS"; Open-Url $whmcsURL;  $form.Close() })

$btn2 = New-Object System.Windows.Forms.Button
$btn2.Text = 'Chatwoot'
$btn2.Size = [System.Drawing.Size]::new(150,40)
$btn2.Location = [System.Drawing.Point]::new(180,20)
$btn2.Add_Click({ Write-Log "Click Chatwoot"; Open-Url $chatwootURL; $form.Close() })

$btn3 = New-Object System.Windows.Forms.Button
$btn3.Text = 'Open All'
$btn3.Size = [System.Drawing.Size]::new(310,40)
$btn3.Location = [System.Drawing.Point]::new(20,70)
$btn3.Add_Click({
    Write-Log "Click Open All"
    Open-Url $whmcsURL
    Open-Url $chatwootURL
    $form.Close()
})

$form.KeyPreview = $true
$form.Add_KeyDown({
    if ($_.KeyCode -eq 'Enter') { Write-Log "Key Enter"; $btn3.PerformClick() }
    elseif ($_.KeyCode -eq 'Escape') { Write-Log "Key Escape"; $form.Close() }
})

# Bring to front on Shown
$form.Add_Shown({
    try {
        $this.Show()
        $this.Activate()
        $this.BringToFront()
        Write-Log "Form Shown/Activated"
    } catch {
        Write-Log "Shown handler error: $_"
    }
})

$form.Controls.AddRange(@($btn1,$btn2,$btn3))

try {
    [System.Windows.Forms.Application]::EnableVisualStyles()
    Write-Log "Show UI (Application.Run)"
    [System.Windows.Forms.Application]::Run($form)
    Write-Log "UI closed"
} catch {
    Write-Log "UI error: $_"
}
