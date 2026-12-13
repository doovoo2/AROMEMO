# 본인 PC에서 비밀번호 관리자에 옮길 때만 직접 실행합니다.
# 비밀번호를 터미널 기록이나 클립보드에 남기지 않습니다.
$ErrorActionPreference = 'Stop'
Add-Type -AssemblyName System.Windows.Forms
$path = Join-Path $env:USERPROFILE '.aromemo-signing\password.dpapi'
$form = [Windows.Forms.Form]::new()
$form.Text = 'Aromemo / Android upload key'
$form.Width = 660
$form.Height = 165
$form.StartPosition = 'CenterScreen'
$form.FormBorderStyle = 'FixedDialog'
$form.MaximizeBox = $false
$label = [Windows.Forms.Label]::new()
$label.SetBounds(15, 20, 610, 35)
$label.Text = 'Hold the button to reveal the password. Save it in your password manager.'
$label.Font = [Drawing.Font]::new('Consolas', 11)
$button = [Windows.Forms.Button]::new()
$button.SetBounds(15, 62, 210, 34)
$button.Text = 'Hold to reveal'
$button.Add_MouseDown({
    $secure = Get-Content -LiteralPath $path | ConvertTo-SecureString
    try { $label.Text = [Net.NetworkCredential]::new('', $secure).Password }
    finally { $secure.Dispose() }
})
$hide = { $label.Text = 'Hidden' }
$button.Add_MouseUp($hide)
$button.Add_MouseLeave($hide)
$form.Add_Deactivate($hide)
$form.Controls.AddRange(@($button, $label))
try { $null = $form.ShowDialog() } finally { $form.Dispose() }
