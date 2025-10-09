param([Parameter(Mandatory)][string]$caller)

# Build URLs
$enc = [uri]::EscapeDataString($caller)
$whmcs = "https://account.alpha.net.bd/caller.php?cid=$enc"
$chat = "https://cwt.mdriaz.com.bd/app/accounts/1/contacts?search=$enc"

# Optimized UI code - removed SetForegroundWindow (slow), simplified
$code = @"
Add-Type -AssemblyName System.Windows.Forms

`$f = New-Object System.Windows.Forms.Form
`$f.Text = 'Caller: $caller'
`$f.Size = New-Object System.Drawing.Size(380,200)
`$f.StartPosition = 'CenterScreen'
`$f.TopMost = `$true
`$f.FormBorderStyle = 'FixedDialog'
`$f.MaximizeBox = `$false

`$b1 = New-Object System.Windows.Forms.Button
`$b1.Text = 'WHMCS'
`$b1.Size = New-Object System.Drawing.Size(150,50)
`$b1.Location = New-Object System.Drawing.Point(20,20)
`$b1.Font = New-Object System.Drawing.Font('Segoe UI',12,[System.Drawing.FontStyle]::Bold)
`$b1.Add_Click({ Start-Process '$whmcs'; `$f.Close() })

`$b2 = New-Object System.Windows.Forms.Button
`$b2.Text = 'Chatwoot'
`$b2.Size = New-Object System.Drawing.Size(150,50)
`$b2.Location = New-Object System.Drawing.Point(190,20)
`$b2.Font = New-Object System.Drawing.Font('Segoe UI',12,[System.Drawing.FontStyle]::Bold)
`$b2.Add_Click({ Start-Process '$chat'; `$f.Close() })

`$b3 = New-Object System.Windows.Forms.Button
`$b3.Text = 'Open Both'
`$b3.Size = New-Object System.Drawing.Size(320,50)
`$b3.Location = New-Object System.Drawing.Point(20,85)
`$b3.Font = New-Object System.Drawing.Font('Segoe UI',11,[System.Drawing.FontStyle]::Bold)
`$b3.Add_Click({ Start-Process '$whmcs'; Start-Process '$chat'; `$f.Close() })

`$f.Controls.AddRange(@(`$b1, `$b2, `$b3))

`$f.Add_Shown({ `$f.Activate() })

`$f.ShowDialog() | Out-Null
"@

$si = New-Object System.Diagnostics.ProcessStartInfo
$si.FileName = 'powershell.exe'
$si.Arguments = "-NoProfile -WindowStyle Hidden -Command `"$code`""
$si.UseShellExecute = $false
$si.CreateNoWindow = $true
$si.WindowStyle = [System.Diagnostics.ProcessWindowStyle]::Hidden
[System.Diagnostics.Process]::Start($si) | Out-Null
exit 0