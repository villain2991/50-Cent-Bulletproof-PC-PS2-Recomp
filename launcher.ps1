# 50 Cent: Bulletproof - PC launcher (Windows PowerShell 5.1 + WinForms). Keep this file plain ASCII.
$ErrorActionPreference = 'Stop'
Add-Type -AssemblyName System.Windows.Forms, System.Drawing
[Windows.Forms.Application]::EnableVisualStyles()
# The console is hidden, so without this a startup error would look like nothing happening.
trap {
    $text = "$_`r`n$($_.InvocationInfo.PositionMessage)"
    $text | Set-Content -LiteralPath (Join-Path $PSScriptRoot 'launcher-error.log')
    [void][Windows.Forms.MessageBox]::Show($text, 'Launcher error')
    exit 1
}
. (Join-Path $PSScriptRoot 'disc.ps1')

$Version    = '0.9.2'
$PatchVer   = '0.9.2'   # changes only when the game's own code changes (that is what forces a new Build)
$Engine     = Join-Path $PSScriptRoot 'engine'
$ConfigFile = Join-Path $PSScriptRoot 'config.json'
$OutLog     = Join-Path $PSScriptRoot 'build.log'
$ErrLog     = Join-Path $PSScriptRoot 'build-errors.log'

$State = @{ PatchVer = ''; Iso = $null; Serial = $null; Built = @{}; Binds = @{}; Fps = 60; Wide = $false; Full = $false; Gpu = 'Auto'; Build = $null; Game = $null }

if (Test-Path -LiteralPath $ConfigFile) {
    try {
        $saved = Get-Content -LiteralPath $ConfigFile -Raw | ConvertFrom-Json
        $State.Iso = $saved.Iso
        if ($saved.PSObject.Properties['PatchVer']) { $State.PatchVer = [string]$saved.PatchVer }
        if ($saved.Built) { foreach ($p in $saved.Built.PSObject.Properties) { $State.Built[$p.Name] = $p.Value } }
        if ($saved.PSObject.Properties['Binds']) { foreach ($p in $saved.Binds.PSObject.Properties) { $State.Binds[$p.Name] = $p.Value } }
        if ($saved.PSObject.Properties['Fps']) { $State.Fps = [int]$saved.Fps }
        if ($saved.PSObject.Properties['Wide']) { $State.Wide = [bool]$saved.Wide }
        if ($saved.PSObject.Properties['Full']) { $State.Full = [bool]$saved.Full }
        if ($saved.PSObject.Properties['Gpu']) { $State.Gpu = [string]$saved.Gpu }
        # v0.1 and v0.2 stored builds by disc ID.
        if ($State.Built['SLUS-21315']) { $State.Built['bulletproof-us'] = $true }
        if ($State.Built['SLES-53734']) { $State.Built['bulletproof-eu'] = $true }
        if ($State.Built['SLES-53994']) { $State.Built['bulletproof-eu2'] = $true }
    } catch { }
}
# v0.5 to v0.9.2 change the game's own code, so every earlier build has to be made again once.
if ($State.PatchVer -ne $PatchVer) { $State.Built = @{}; $State.PatchVer = $PatchVer }
function Save-Config {
    @{ PatchVer = $State.PatchVer; Iso = $State.Iso; Built = $State.Built; Binds = $State.Binds; Fps = $State.Fps; Wide = $State.Wide; Full = $State.Full; Gpu = $State.Gpu } | ConvertTo-Json | Set-Content -LiteralPath $ConfigFile -Encoding UTF8
}

# Frame rate and widescreen are built into the game, so each combination of the US disc is its own build.
function Get-BaseName { $KnownDiscs[$State.Serial].Name }
function Get-GameName {
    $n = Get-BaseName
    if ($State.Serial -eq 'SLUS-21315') {
        if ($State.Fps -eq 30) { $n += '-30' }
        if ($State.Wide) { $n += '-wide' }
    }
    $n
}
function Get-Runner { Join-Path $Engine "build\native-$(Get-GameName)\ps2run.exe" }
function Test-Built { $State.Serial -and $State.Built[(Get-GameName)] -and (Test-Path -LiteralPath (Get-Runner)) }

# ---- keys.ini ----
$KeyDefaults = [ordered]@{
    # The layout follows the game's manual: Fire R1, Crouch L1, Jump Cross, Hostage/Execute Circle, Action/Reload Square,
    # Evade/Dive Triangle, Heal L2, Weapon inventory R2 (hold; the mouse wheel cycles it), L3 + R3 together centers the camera.
    cross = 'Space, Enter, Keypad Enter'; circle = 'F'; square = 'E, R'; triangle = 'Left Shift, Mouse X2'
    l1 = 'Left Ctrl, C, Mouse X1'; r1 = 'Left Mouse'; l2 = 'H'; r2 = 'Q, Middle Mouse'; l3 = 'none'; r3 = 'none'
    start = 'Esc, P'; select = 'Tab'
    left_up = 'W'; left_down = 'S'; left_left = 'A'; left_right = 'D'
    dpad_up = 'Up'; dpad_down = 'Down'; dpad_left = 'Left'; dpad_right = 'Right'
    mouse_stick = 'right'; mouse_speed = '1.5'; mouse_deadzone = '20'; mouse_invert = 'off'; mouse_camera = 'on'
    pc_text = 'on'; weapon_wheel = 'on'; wheel_open = '320'; wheel_push = '120'; wheel_gap = '150'; wheel_close = '450'
    roll = 'none'; rage = 'V'   # roll is the recompiler's God of War shortcut; rage = L3 + R3 together = center the camera
}
# the keys that make up the layout; v0.7 puts these in once (the mouse settings stay as they are)
$LayoutKeys = @('cross','circle','square','triangle','l1','r1','l2','r2','l3','r3','start','select','left_up','left_down','left_left','left_right','dpad_up','dpad_down','dpad_left','dpad_right','roll','rage')
$Invariant = [Globalization.CultureInfo]::InvariantCulture

function Get-KeyFile { Join-Path $Engine "games\$(Get-BaseName)\keys.ini" }

function Read-Keys {
    $values = @{}
    foreach ($k in $KeyDefaults.Keys) { $values[$k] = if ($State.Binds[$k]) { $State.Binds[$k] } else { $KeyDefaults[$k] } }
    if ($State.Serial -and (Test-Path -LiteralPath (Get-KeyFile))) {
        foreach ($line in Get-Content -LiteralPath (Get-KeyFile)) {
            if ($line -match '^\s*([A-Za-z0-9_]+)\s*=\s*(.+?)\s*$' -and $values.ContainsKey($Matches[1])) { $values[$Matches[1]] = $Matches[2] }
        }
    }
    $values
}

# Replaces the given "name = value" lines and keeps everything else. With -OnlyMissing, existing lines win.
function Write-Keys([string]$path, $values, [switch]$OnlyMissing) {
    [void](New-Item -ItemType Directory -Force -Path (Split-Path -Parent $path))
    $lines = @()
    if (Test-Path -LiteralPath $path) { $lines = @(Get-Content -LiteralPath $path) }
    foreach ($k in $KeyDefaults.Keys) {
        $pattern = '^\s*' + $k + '\s*='
        $found = @($lines | Where-Object { $_ -match $pattern }).Count -gt 0
        if (-not $found) { $lines += "$k = $($values[$k])" }
        elseif (-not $OnlyMissing) { $lines = @($lines | ForEach-Object { if ($_ -match $pattern) { "$k = $($values[$k])" } else { $_ } }) }
    }
    Set-Content -LiteralPath $path -Encoding Ascii -Value $lines
}

function Show-Controls {
    $values = Read-Keys
    $dlg = New-Object Windows.Forms.Form
    $dlg.Text = 'Controls'
    $dlg.ClientSize = New-Object Drawing.Size(600, 500)
    $dlg.StartPosition = 'CenterParent'
    $dlg.FormBorderStyle = 'FixedDialog'
    $dlg.MaximizeBox = $false; $dlg.MinimizeBox = $false
    $dlg.BackColor = $form.BackColor; $dlg.ForeColor = $form.ForeColor; $dlg.Font = $form.Font

    $choices = @('none', 'Left Mouse', 'Right Mouse', 'Middle Mouse', 'Mouse X1', 'Mouse X2', 'Wheel Up', 'Wheel Down',
        'Space', 'Enter', 'Esc', 'Tab', 'Backspace', 'Left Shift', 'Left Ctrl', 'Left Alt', 'Up', 'Down', 'Left', 'Right') +
        @([char[]](65..90) | ForEach-Object { "$_" }) + @(0..9 | ForEach-Object { "$_" })
    $rows = [ordered]@{
        r1 = 'Fire'; cross = 'Jump'; l1 = 'Crouch'; circle = 'Hostage'; square = 'Action'; triangle = 'Evade'; l2 = 'Heal'; r2 = 'Weapon menu'
        rage = 'Center cam'; start = 'Pause'; select = 'Music title'; dpad_left = 'Music back'; dpad_right = 'Music next'
        left_up = 'Walk up'; left_down = 'Walk down'; left_left = 'Walk left'; left_right = 'Walk right'; dpad_up = 'Menu up'; dpad_down = 'Menu down'
    }
    $boxes = @{}
    $i = 0
    foreach ($k in $rows.Keys) {
        $x = 16 + 292 * [Math]::Floor($i / 10); $y = 16 + 34 * ($i % 10)
        [void](New-Control Label $x ($y + 3) 90 24 $rows[$k] $dlg)
        $box = New-Control ComboBox ($x + 94) $y 180 26 $null $dlg
        $box.Items.AddRange([object[]]$choices)
        $box.Text = $values[$k]
        $boxes[$k] = $box
        $i++
    }

    $speed = 1.0; [void][double]::TryParse($values.mouse_speed, 'Float', $Invariant, [ref]$speed)
    $dead = 20.0; [void][double]::TryParse($values.mouse_deadzone, 'Float', $Invariant, [ref]$dead)
    [void](New-Control Label 16 368 120 24 'Mouse speed' $dlg)
    $speedBox = New-Control NumericUpDown 140 366 80 26 $null $dlg
    $speedBox.DecimalPlaces = 1; $speedBox.Increment = [decimal]0.1; $speedBox.Minimum = [decimal]0.1; $speedBox.Maximum = 10
    $speedBox.Value = [decimal][Math]::Min(10, [Math]::Max(0.1, $speed))
    [void](New-Control Label 308 368 120 24 'Dead zone %' $dlg)
    $deadBox = New-Control NumericUpDown 432 366 80 26 $null $dlg
    $deadBox.Maximum = 90
    $deadBox.Value = [decimal][Math]::Min(90, [Math]::Max(0, $dead))
    $invX = New-Control CheckBox 16 402 200 26 'Invert mouse left/right' $dlg
    $invY = New-Control CheckBox 308 402 200 26 'Invert mouse up/down' $dlg
    $invX.Checked = $values.mouse_invert -in 'x', 'both'
    $invY.Checked = $values.mouse_invert -in 'y', 'both'

    $reset = New-Control Button 16 448 140 36 'Defaults' $dlg
    $ok = New-Control Button 340 448 120 36 'Save' $dlg
    $cancel = New-Control Button 464 448 120 36 'Cancel' $dlg
    $ok.DialogResult = 'OK'; $cancel.DialogResult = 'Cancel'
    $dlg.AcceptButton = $ok; $dlg.CancelButton = $cancel
    $reset.Add_Click({
        foreach ($k in @($boxes.Keys)) { $boxes[$k].Text = $KeyDefaults[$k] }
        $speedBox.Value = 1; $deadBox.Value = 20; $invX.Checked = $false; $invY.Checked = $false
    })

    if ($dlg.ShowDialog($form) -eq 'OK') {
        foreach ($k in @($boxes.Keys)) { $values[$k] = if ($boxes[$k].Text.Trim()) { $boxes[$k].Text.Trim() } else { 'none' } }
        $values.mouse_speed = ([double]$speedBox.Value).ToString($Invariant)
        $values.mouse_deadzone = ([double]$deadBox.Value).ToString($Invariant)
        $values.mouse_invert = if ($invX.Checked -and $invY.Checked) { 'both' } elseif ($invX.Checked) { 'x' } elseif ($invY.Checked) { 'y' } else { 'off' }
        foreach ($k in $KeyDefaults.Keys) { $State.Binds[$k] = $values[$k] }
        Save-Config
        # Apply to every game folder there is (30 and 60 FPS builds).
        foreach ($dir in @(Get-ChildItem -LiteralPath (Join-Path $Engine 'games') -Directory -ErrorAction SilentlyContinue)) {
            Write-Keys (Join-Path $dir.FullName 'keys.ini') $values
        }
        $status.Text = 'Controls saved.'
    }
    $dlg.Dispose()
}

# ---- settings that are not key bindings: the same ones as in the game's F1 menu (the game reads them when it starts) ----
function Get-IniValue([string]$file, [string]$key, [string]$fallback) {
    $found = $fallback
    if (Test-Path -LiteralPath $file) {
        foreach ($line in Get-Content -LiteralPath $file) {
            if ($line -match '^\s*([A-Za-z0-9_]+)\s*=\s*(.+?)\s*$' -and $Matches[1] -eq $key) { $found = $Matches[2] }
        }
    }
    $found
}

function Set-IniValue([string]$file, [string]$key, [string]$value) {
    [void](New-Item -ItemType Directory -Force -Path (Split-Path -Parent $file))
    $lines = @()
    if (Test-Path -LiteralPath $file) { $lines = @(Get-Content -LiteralPath $file) }
    $pattern = '^\s*' + $key + '\s*='
    if (@($lines | Where-Object { $_ -match $pattern }).Count -gt 0) {
        $lines = @($lines | ForEach-Object { if ($_ -match $pattern) { "$key = $value" } else { $_ } })
    } else {
        $lines += "$key = $value"
    }
    Set-Content -LiteralPath $file -Encoding Ascii -Value $lines
}

function Get-WordIndex($words, [string]$value, [int]$fallback) {
    $i = [Array]::IndexOf([string[]]$words, $value.Trim().ToLower())
    if ($i -lt 0) { $fallback } else { $i }
}

function Show-Settings {
    if (-not $State.Serial) { $status.Text = 'Load your .iso first.'; return }
    $file = Get-KeyFile
    $lookWords = @('sharp_edges', 'sharp', 'crisp', 'crisp_edges', 'soft', 'soft_edges')
    $lookNames = @('Sharp, smooth edges', 'Sharp', 'Crisp', 'Crisp, smooth edges', 'Soft', 'Soft, smooth edges')
    $scaleNames = @('1x (console size)', '2x', '3x', '4x')
    $textWords = @('soft', 'sharp', 'sharpest')
    $textNames = @('Soft', 'Sharp', 'Sharpest')
    $cursorWords = @('auto', 'show', 'hide')
    $cursorNames = @('Auto (shown in a window)', 'Always shown', 'Always hidden')
    $wheelWords = @('on', 'reverse', 'off')
    $wheelNames = @('On', 'Reversed', 'Off')

    $dlg = New-Object Windows.Forms.Form
    $dlg.Text = 'Settings'
    $dlg.ClientSize = New-Object Drawing.Size(460, 400)
    $dlg.StartPosition = 'CenterParent'
    $dlg.FormBorderStyle = 'FixedDialog'
    $dlg.MaximizeBox = $false; $dlg.MinimizeBox = $false
    $dlg.BackColor = $form.BackColor; $dlg.ForeColor = $form.ForeColor; $dlg.Font = $form.Font

    [void](New-Control Label 16 22 170 24 'Picture look' $dlg)
    $lookBox = New-Control ComboBox 190 18 250 26 $null $dlg
    $lookBox.DropDownStyle = 'DropDownList'
    $lookBox.Items.AddRange([object[]]$lookNames)
    $lookBox.SelectedIndex = Get-WordIndex $lookWords (Get-IniValue $file 'look' 'sharp_edges') 0

    [void](New-Control Label 16 62 170 24 'Resolution' $dlg)
    $scaleBox = New-Control ComboBox 190 58 250 26 $null $dlg
    $scaleBox.DropDownStyle = 'DropDownList'
    $scaleBox.Items.AddRange([object[]]$scaleNames)
    $scaleBox.SelectedIndex = Get-WordIndex @('1', '2', '3', '4') (Get-IniValue $file 'scale' '1') 0

    [void](New-Control Label 16 102 170 24 'Text and menus' $dlg)
    $textBox = New-Control ComboBox 190 98 250 26 $null $dlg
    $textBox.DropDownStyle = 'DropDownList'
    $textBox.Items.AddRange([object[]]$textNames)
    $textBox.SelectedIndex = Get-WordIndex $textWords (Get-IniValue $file 'sharp_2d' 'sharp') 1

    [void](New-Control Label 16 142 170 24 'Mouse pointer' $dlg)
    $cursorBox = New-Control ComboBox 190 138 250 26 $null $dlg
    $cursorBox.DropDownStyle = 'DropDownList'
    $cursorBox.Items.AddRange([object[]]$cursorNames)
    $cursorBox.SelectedIndex = Get-WordIndex $cursorWords (Get-IniValue $file 'cursor' 'auto') 0

    [void](New-Control Label 16 182 170 24 'Weapon wheel' $dlg)
    $wheelBox = New-Control ComboBox 190 178 250 26 $null $dlg
    $wheelBox.DropDownStyle = 'DropDownList'
    $wheelBox.Items.AddRange([object[]]$wheelNames)
    $wheelBox.SelectedIndex = Get-WordIndex $wheelWords (Get-IniValue $file 'weapon_wheel' 'on') 0

    $camBox = New-Control CheckBox 16 222 420 26 'Mouse turns the camera directly' $dlg
    $camBox.Checked = (Get-IniValue $file 'mouse_camera' 'on').ToLower() -in 'on', 'yes', 'true', '1'
    $pcBox = New-Control CheckBox 16 256 420 26 'Save messages talk about save data and the PC' $dlg
    $pcBox.Checked = (Get-IniValue $file 'pc_text' 'on').ToLower() -in 'on', 'yes', 'true', '1'

    $note = New-Control Label 16 296 428 50 'The game reads these when it starts; in the game, F1 changes most of them while you play. Mouse speed, dead zone and invert are under Controls.' $dlg
    $note.ForeColor = [Drawing.Color]::Silver

    $reset = New-Control Button 16 352 120 34 'Defaults' $dlg
    $ok = New-Control Button 200 352 120 34 'Save' $dlg
    $cancel = New-Control Button 324 352 120 34 'Cancel' $dlg
    $ok.DialogResult = 'OK'; $cancel.DialogResult = 'Cancel'
    $dlg.AcceptButton = $ok; $dlg.CancelButton = $cancel
    $reset.Add_Click({
        $lookBox.SelectedIndex = 0; $scaleBox.SelectedIndex = 0; $textBox.SelectedIndex = 1
        $cursorBox.SelectedIndex = 0; $wheelBox.SelectedIndex = 0; $camBox.Checked = $true; $pcBox.Checked = $true
    })

    if ($dlg.ShowDialog($form) -eq 'OK') {
        $camValue = if ($camBox.Checked) { 'on' } else { 'off' }
        $pcValue = if ($pcBox.Checked) { 'on' } else { 'off' }
        $new = [ordered]@{
            look = $lookWords[$lookBox.SelectedIndex]
            scale = [string]($scaleBox.SelectedIndex + 1)
            sharp_2d = $textWords[$textBox.SelectedIndex]
            cursor = $cursorWords[$cursorBox.SelectedIndex]
            weapon_wheel = $wheelWords[$wheelBox.SelectedIndex]
            mouse_camera = $camValue
            pc_text = $pcValue
        }
        $targets = @($file)
        foreach ($dir in @(Get-ChildItem -LiteralPath (Join-Path $Engine 'games') -Directory -ErrorAction SilentlyContinue | Where-Object { $_.Name -match '^bulletproof-(us|eu|eu2)$' })) {
            $targets += (Join-Path $dir.FullName 'keys.ini')
        }
        foreach ($target in @($targets | Select-Object -Unique)) {
            foreach ($k in $new.Keys) { Set-IniValue $target $k $new[$k] }
        }
        $status.Text = 'Settings saved.'
    }
    $dlg.Dispose()
}

# ---- window ----
function New-Control($type, $x, $y, $w, $h, $text, $parent = $form) {
    $c = New-Object "Windows.Forms.$type"
    $c.SetBounds($x, $y, $w, $h)
    if ($null -ne $text) { $c.Text = $text }
    $parent.Controls.Add($c)
    $c
}
$form = New-Object Windows.Forms.Form
$form.Text = "Bulletproof PC v$Version"
$form.ClientSize = New-Object Drawing.Size(560, 534)
$form.StartPosition = 'CenterScreen'
$form.FormBorderStyle = 'FixedSingle'
$form.MaximizeBox = $false
$form.AllowDrop = $true
$form.BackColor = [Drawing.Color]::FromArgb(24, 24, 28)
$form.ForeColor = [Drawing.Color]::White
$form.Font = New-Object Drawing.Font('Segoe UI', 10)

$logoBox = New-Control PictureBox 20 8 190 80 $null
$logoBox.SizeMode = 'Zoom'
$title = New-Control Label 220 30 330 36 '50 Cent: Bulletproof PC'
$title.Font = New-Object Drawing.Font('Segoe UI', 16, [Drawing.FontStyle]::Bold)
$moveIso = New-Control Button 440 96 100 28 'Move .iso...'
$moveIso.Visible = $false
$info = New-Control Label 22 92 410 50 'Load your US or Europe .iso (or drop it on this window).'
$load  = New-Control Button 20 148 170 44 'Load .iso'
$build = New-Control Button 195 148 170 44 'Build'
$play  = New-Control Button 370 148 170 44 'Play'
[void](New-Control Label 22 203 90 24 'Frame rate')
$fps = New-Control ComboBox 114 200 110 26 $null
$fps.DropDownStyle = 'DropDownList'
$fps.Items.AddRange([object[]]@('60 FPS', '30 FPS'))
$fps.SelectedIndex = if ($State.Fps -eq 30) { 1 } else { 0 }
$controls = New-Control Button 240 196 94 34 'Controls...'
$settings = New-Control Button 343 196 94 34 'Settings...'
$optimize = New-Control Button 446 196 94 34 'Optimize'
$wide = New-Control CheckBox 22 240 110 24 'Widescreen'
$wide.Checked = $State.Wide
$full = New-Control CheckBox 138 240 100 24 'Full screen'
$full.Checked = $State.Full
[void](New-Control Label 246 243 66 24 'Graphics')
$gpu = New-Control ComboBox 314 240 110 26 $null
$gpu.DropDownStyle = 'DropDownList'
$gpu.Items.AddRange([object[]]@('Auto', 'Direct3D 12', 'Vulkan'))
$gpu.SelectedItem = $State.Gpu
if ($gpu.SelectedIndex -lt 0) { $gpu.SelectedIndex = 0 }
$openLogs = New-Control Button 434 236 106 32 'Logs'
foreach ($b in $load, $build, $play, $controls, $settings, $optimize, $openLogs, $moveIso) {
    $b.FlatStyle = 'Flat'
    $b.BackColor = [Drawing.Color]::FromArgb(52, 52, 60)
}
$status = New-Control Label 22 274 520 24 ''
$bar = New-Control ProgressBar 20 300 520 12 $null
$bar.MarqueeAnimationSpeed = 30
$log = New-Control TextBox 20 322 520 194 ''
$log.Multiline = $true
$log.ReadOnly = $true
$log.ScrollBars = 'Vertical'
$log.BackColor = [Drawing.Color]::FromArgb(14, 14, 16)
$log.ForeColor = [Drawing.Color]::Gainsboro
$log.Font = New-Object Drawing.Font('Consolas', 8.5)

# Icon and logo are optional: a missing or unreadable file just leaves the window plain.
try { $form.Icon = New-Object Drawing.Icon (Join-Path $PSScriptRoot 'assets\bulletproof.ico') } catch { }
try {
    $bytes = [IO.File]::ReadAllBytes((Join-Path $PSScriptRoot 'assets\logo.png'))
    $logoBox.Image = [Drawing.Image]::FromStream((New-Object IO.MemoryStream (, $bytes)))
} catch { }
# A shortcut with the game's icon, so the launcher can be pinned or put on the desktop like a game.
try {
    $shell = New-Object -ComObject WScript.Shell
    $lnk = $shell.CreateShortcut((Join-Path $PSScriptRoot 'Bulletproof PC.lnk'))
    $lnk.TargetPath = Join-Path $env:SystemRoot 'System32\WindowsPowerShell\v1.0\powershell.exe'
    $lnk.Arguments = '-NoProfile -STA -ExecutionPolicy Bypass -WindowStyle Hidden -File "{0}"' -f (Join-Path $PSScriptRoot 'launcher.ps1')
    $lnk.WorkingDirectory = $PSScriptRoot
    $lnk.IconLocation = (Join-Path $PSScriptRoot 'assets\bulletproof.ico') + ',0'
    $lnk.WindowStyle = 7
    $lnk.Save()
} catch { }

function Test-IsoInside { $State.Iso -and ([IO.Path]::GetFullPath($State.Iso)).StartsWith([IO.Path]::GetFullPath($PSScriptRoot) + '\', [StringComparison]::OrdinalIgnoreCase) }

function Update-Buttons {
    $moveIso.Visible = [bool]($State.Iso -and $State.Serial -and -not (Test-IsoInside))
    $moveIso.Enabled = $null -eq $State.Build -and $null -eq $State.Game
    $busy = $null -ne $State.Build
    $load.Enabled = -not $busy
    $fps.Enabled = (-not $busy) -and ($State.Serial -eq 'SLUS-21315')
    $wide.Enabled = $fps.Enabled
    $openLogs.Enabled = $null -ne $State.Serial
    $controls.Enabled = (-not $busy) -and ($null -ne $State.Serial)
    $settings.Enabled = (-not $busy) -and ($null -ne $State.Serial)
    $optimize.Enabled = (-not $busy) -and [bool](Test-Built)
    $build.Enabled = $busy -or ($null -ne $State.Serial)
    $build.Text = if ($busy) { 'Cancel' } elseif (Test-Built) { 'Rebuild' } else { 'Build' }
    $play.Enabled = (-not $busy) -and [bool](Test-Built)
}

function Set-Disc([string]$path) {
    $State.Serial = $null
    try {
        if ([IO.Path]::GetExtension($path) -ne '.iso') { throw 'Please choose a .iso file.' }
        $serial = Get-DiscSerial $path
        if (-not $KnownDiscs.ContainsKey($serial)) {
            throw "This disc is $serial. Only the US (SLUS-21315) and Europe (SLES-53734, SLES-53994) PS2 releases are supported."
        }
        $State.Iso = $path
        $State.Serial = $serial
        $info.Text = "$($KnownDiscs[$serial].Region) - $serial`r`n$([IO.Path]::GetFileName($path))"
        $status.Text = if (Test-Built) { 'Ready to play.' } else { 'Disc recognised. Press Build.' }
        Save-Config
    } catch {
        $info.Text = 'No valid disc loaded.'
        $status.Text = ''
        [void][Windows.Forms.MessageBox]::Show($_.Exception.Message, $form.Text, 'OK', 'Warning')
    }
    Update-Buttons
}

function Stop-Build {
    if ($State.Build -and -not $State.Build.HasExited) { & taskkill.exe /PID $State.Build.Id /T /F | Out-Null }
}

function Read-Tail([string]$path, [int]$lines) {
    if (-not (Test-Path -LiteralPath $path)) { return @() }
    $stream = [IO.File]::Open($path, 'Open', 'Read', 'ReadWrite')
    try {
        [void]$stream.Seek([Math]::Max(0, $stream.Length - 16384), 'Begin')
        $text = (New-Object IO.StreamReader($stream)).ReadToEnd()
    } finally { $stream.Dispose() }
    @($text -split "`r?`n" | Where-Object { $_ } | Select-Object -Last $lines)
}

$timer = New-Object Windows.Forms.Timer
$timer.Interval = 700
$timer.Add_Tick({
    if ($State.Build) {
        $tail = Read-Tail $OutLog 40
        $step = $tail | Where-Object { $_ -like '== *' } | Select-Object -Last 1
        if ($step) { $status.Text = $step.Substring(3) }
        $log.Text = $tail -join "`r`n"
        $log.SelectionStart = $log.Text.Length
        $log.ScrollToCaret()
        if ($State.Build.HasExited) {
            $ok = ($State.Build.ExitCode -eq 0) -and (Test-Path -LiteralPath (Get-Runner))
            $State.Build = $null
            $bar.Style = 'Blocks'
            if ($ok) {
                $State.Built[(Get-GameName)] = $true
                Save-Config
                $status.Text = 'Build finished. Press Play.'
            } else {
                $status.Text = 'Build failed. See build.log and build-errors.log.'
                $log.Text = (@(Read-Tail $OutLog 25) + @(Read-Tail $ErrLog 25)) -join "`r`n"
            }
            Update-Buttons
        }
    }
    if ($State.Game -and $State.Game.HasExited) {
        if ($State.Game.ExitCode -ne 0) {
            $status.Text = "The game stopped with an error. Logs: engine\games\$(Get-BaseName)\logs"
        }
        $State.Game = $null
    }
})

$load.Add_Click({
    $dialog = New-Object Windows.Forms.OpenFileDialog
    $dialog.Filter = 'PS2 disc image (*.iso)|*.iso'
    if ($dialog.ShowDialog() -eq 'OK') { Set-Disc $dialog.FileName }
})

function Start-Build([switch]$Recompile) {
    if ($PSScriptRoot.Length -gt 80 -or $PSScriptRoot -match '[;%\[\]]') {
        [void][Windows.Forms.MessageBox]::Show('Move this folder to a short, simple path such as C:\Bulletproof and start it again.', $form.Text)
        return
    }
    if (-not (Test-Path -LiteralPath $State.Iso)) { $status.Text = 'The .iso has moved. Load it again.'; return }
    if ($State.Game) { $status.Text = 'Close the game first.'; return }
    if (-not $Recompile) { $State.Built.Remove((Get-GameName)); Save-Config }
    $arguments = '-NoProfile -ExecutionPolicy Bypass -File "{0}" -Iso "{1}" -Name {2}' -f (Join-Path $PSScriptRoot 'build.ps1'), $State.Iso, (Get-GameName)
    if ($State.Serial -eq 'SLUS-21315') {
        if ($State.Fps -eq 60) { $arguments += ' -Fps60' }
        if ($State.Wide) { $arguments += ' -Wide' }
    }
    if ($Recompile) { $arguments += ' -NoExplore' }
    $State.Build = Start-Process powershell.exe -ArgumentList $arguments -WindowStyle Hidden -PassThru -RedirectStandardOutput $OutLog -RedirectStandardError $ErrLog
    [void]$State.Build.Handle   # without this ExitCode stays empty
    $bar.Style = 'Marquee'
    $status.Text = 'Starting...'
    Update-Buttons
}

$build.Add_Click({
    if ($State.Build) { Stop-Build; $status.Text = 'Cancelling...'; return }
    Start-Build
})
$optimize.Add_Click({ Start-Build -Recompile })
$controls.Add_Click({ Show-Controls })
$settings.Add_Click({ Show-Settings })
$fps.Add_SelectedIndexChanged({
    $State.Fps = if ($fps.SelectedIndex -eq 1) { 30 } else { 60 }
    Show-Choice
})

function Show-Choice {
    Save-Config
    if ($State.Serial) { $status.Text = if (Test-Built) { 'Ready to play.' } else { 'Press Build to make this version.' } }
    Update-Buttons
}
$wide.Add_CheckedChanged({ $State.Wide = $wide.Checked; Show-Choice })
$full.Add_CheckedChanged({ $State.Full = $full.Checked; Save-Config })
$gpu.Add_SelectedIndexChanged({ $State.Gpu = [string]$gpu.SelectedItem; Save-Config })
$moveIso.Add_Click({
    $source = $State.Iso
    if (-not (Test-Path -LiteralPath $source)) { $status.Text = 'The .iso has moved. Load it again.'; return }
    $folder = Join-Path $PSScriptRoot 'game'
    $target = Join-Path $folder ([IO.Path]::GetFileName($source))
    $size = (Get-Item -LiteralPath $source).Length
    $answer = [Windows.Forms.MessageBox]::Show("Move this disc image into the Bulletproof PC folder?`r`n`r`nFrom: $source`r`nTo:   $target`r`n`r`nIt is copied, checked, and only then removed from the old place.", $form.Text, 'YesNo', 'Question')
    if ($answer -ne 'Yes') { return }
    try {
        [void](New-Item -ItemType Directory -Force -Path $folder)
        $free = ([IO.DriveInfo]([IO.Path]::GetPathRoot([IO.Path]::GetFullPath($folder)))).AvailableFreeSpace
        if ($free -lt $size + 100MB) { throw 'Not enough free space on that drive.' }
        $moveIso.Enabled = $false; $load.Enabled = $false; $build.Enabled = $false; $play.Enabled = $false
        $status.Text = 'Copying the disc image, please wait...'
        [Windows.Forms.Application]::DoEvents()
        Copy-Item -LiteralPath $source -Destination $target -Force
        if ((Get-Item -LiteralPath $target).Length -ne $size) { throw 'The copy is not the same size as the original. The original was left alone.' }
        Remove-Item -LiteralPath $source -Force
        $State.Built = @{}
        Set-Disc $target
        $status.Text = 'Moved. The game needs one Build with the new location.'
    } catch {
        $status.Text = 'Move failed: ' + $_.Exception.Message
        [void][Windows.Forms.MessageBox]::Show($_.Exception.Message, $form.Text, 'OK', 'Warning')
    }
    Update-Buttons
})
$openLogs.Add_Click({
    $dir = Join-Path $Engine "games\$(Get-BaseName)\logs"
    if (Test-Path -LiteralPath $dir) { Start-Process explorer.exe -ArgumentList ('"{0}"' -f $dir) }
    else { $status.Text = 'No logs yet for this version. Play it first.' }
})

$play.Add_Click({
    if ($State.Game) { return }
    if (-not (Test-Path -LiteralPath $State.Iso)) { $status.Text = 'The .iso has moved. Load it again.'; return }
    $name = Get-GameName
    $disc = Join-Path $Engine "games\$name\disc.iso"
    if (-not (Test-Path -LiteralPath $disc)) { $disc = $State.Iso }
    $base = Get-BaseName
    [void](New-Item -ItemType Directory -Force -Path (Join-Path $Engine "games\$base"))
    # Both frame rates use the same memory card, so your saves follow you.
    $arguments = '--disc "{0}" --window --game-dir games/{1} --memcard games/{2}/{2}.ps2' -f $disc, $name, $base
    # v0.5: the game reads keys.ini from its memory card's folder (the base name). Set it up once with the current
    # defaults; after that only missing lines are added, so changes made in the F1 menu or Controls window stay.
    $marker = Join-Path $Engine "games\$base\.bpc07"
    if (-not (Test-Path -LiteralPath $marker)) {
        # v0.7: the key layout follows the game's manual. Put it in once; the mouse settings stay as they were.
        $current = Read-Keys
        foreach ($k in $LayoutKeys) { $current[$k] = $KeyDefaults[$k]; $State.Binds[$k] = $KeyDefaults[$k] }
        Write-Keys (Get-KeyFile) $current
        Save-Config
        Set-Content -LiteralPath $marker -Value $Version
    } else { Write-Keys (Get-KeyFile) (Read-Keys) -OnlyMissing }
    # v0.8: slower weapon wheel timings, put in once (the file holds the v0.7 values, which were too quick)
    $marker8 = Join-Path $Engine "games\$base\.bpc08"
    if (-not (Test-Path -LiteralPath $marker8)) {
        $current = Read-Keys
        foreach ($k in @('wheel_open', 'wheel_push', 'wheel_gap', 'wheel_close')) { $current[$k] = $KeyDefaults[$k]; $State.Binds[$k] = $KeyDefaults[$k] }
        Write-Keys (Get-KeyFile) $current
        Save-Config
        Set-Content -LiteralPath $marker8 -Value $Version
    }
    # v0.9.2: the weapon inventory stays open for a shorter time after the last notch (the game is paused meanwhile)
    $marker92 = Join-Path $Engine "games\$base\.bpc092"
    if (-not (Test-Path -LiteralPath $marker92)) {
        $current = Read-Keys
        $current['wheel_close'] = $KeyDefaults['wheel_close']; $State.Binds['wheel_close'] = $KeyDefaults['wheel_close']
        Write-Keys (Get-KeyFile) $current
        Save-Config
        Set-Content -LiteralPath $marker92 -Value $Version
    }
    $env:PS2_WINDOW_TITLE = "Bulletproof PC v$Version"
    # A patched build starts the patched program and its patch list (as port.sh's own play line does).
    $patched = Get-ChildItem -LiteralPath (Join-Path $Engine "games\$name\patched") -File -ErrorAction SilentlyContinue | Select-Object -First 1
    if ($patched) { $arguments = '"games/{0}/patched/{1}" {2} --patches games/{0}/patches.txt' -f $name, $patched.Name, $arguments }
    if ($State.Wide -and $State.Serial -eq 'SLUS-21315') { $arguments += ' --widescreen' }
    if ($State.Full) { $arguments += ' --fullscreen' }
    # The recompiler reads the graphics API from the environment; unset lets it pick.
    if ($State.Gpu -eq 'Vulkan') { $env:PS2_GPU_BACKEND = 'vulkan' }
    elseif ($State.Gpu -eq 'Direct3D 12') { $env:PS2_GPU_BACKEND = 'dx12' }
    else { $env:PS2_GPU_BACKEND = $null }
    try {
        $State.Game = Start-Process -FilePath (Get-Runner) -ArgumentList $arguments -WorkingDirectory $Engine -PassThru
        [void]$State.Game.Handle
        $status.Text = 'Game started. F1 opens the in-game menu.'
    } catch { $status.Text = "Could not start the game: $($_.Exception.Message)" }
})

$form.Add_DragEnter({ param($s, $e) if (-not $State.Build -and $e.Data.GetDataPresent('FileDrop')) { $e.Effect = 'Copy' } })
$form.Add_DragDrop({ param($s, $e) if (-not $State.Build) { Set-Disc ($e.Data.GetData('FileDrop'))[0] } })
$form.Add_FormClosing({ param($s, $e)
    if ($State.Build) {
        if ([Windows.Forms.MessageBox]::Show('A build is running. Stop it and close?', $form.Text, 'YesNo') -eq 'No') { $e.Cancel = $true }
        else { Stop-Build }
    }
})
$form.Add_Shown({
    if ($State.Iso -and (Test-Path -LiteralPath $State.Iso)) { Set-Disc $State.Iso }
    $timer.Start()
})
Update-Buttons
[void]$form.ShowDialog()
