# Design section 12: only the essential prompts are left in the three bats. ASCII only.
# Typed input: "choice" takes one key and skips keys it does not know; "set /p" then reads the rest
# of that line. Spare "0" lines at the end let a wrong flow reach the exit instead of looping.

$hangulKey = Get-Text 0xD55C,0x002F,0xC601      # the name of the Korean/English key, in every one-key prompt
$caution = Get-Text 0xC8FC,0xC758
$fromTo = Get-Text 0x0030,0x0020,0xBD80,0xD130,0x0020,0x0031,0x0037
$yoKey = Get-Text 0x315B                        # what the Y key types in Korean input mode
$end = "0`r`n" * 6

function Get-Log($sb) { [IO.File]::ReadAllText($sb.FakeLog) }
function Get-Count($sb, [string]$pattern) { [regex]::Matches((Get-Log $sb), $pattern).Count }

# ---- UNINSTALL.bat: one key, the backup is not asked ----
$one = @{ FAKE_ACCOUNTS='github.com|alice|success' }

foreach ($key in 'Y', 'y') {
    $sb = New-Sandbox
    $r = Invoke-Bat $sb 'UNINSTALL.bat' '--classic' $one $key
    Assert-Equal $r.code 0 "uninstall '$key': exit ok"
    Assert-True (Get-ChildItem -LiteralPath "$($sb.Kit)\gh-config-backup" -Recurse -Filter 'config.yml' -ErrorAction SilentlyContinue) "uninstall '$key': backed up without asking"
    Assert-True (-not (Test-Path -LiteralPath "$($sb.Bin)\gh.exe") -and -not (Test-Path -LiteralPath "$($sb.AppData)\GitHub CLI")) "uninstall '$key': removed"
    Assert-True ($r.out.Contains($hangulKey)) "uninstall '$key': the prompt asks for English input"
}

foreach ($case in @(
        @('N', 'n'), @('nothing typed', ''), @('Enter only', "`r`n`r`n"), @('another key', 'q'),
        @('Korean input', "$yoKey`r`n"), @('Enter, then N', "`r`nn"))) {
    $name, $typed = $case
    $sb = New-Sandbox
    $r = Invoke-Bat $sb 'UNINSTALL.bat' '--classic' $one $typed
    $kept = (Test-Path -LiteralPath "$($sb.Bin)\gh.exe") -and (Test-Path -LiteralPath "$($sb.AppData)\GitHub CLI\hosts.yml") -and
        -not (Test-Path -LiteralPath "$($sb.Kit)\gh-config-backup") -and (Get-Log $sb) -notmatch 'auth logout|winget uninstall'
    Assert-True ($kept -and $r.code -eq 0) "uninstall, $name`: nothing is touched"
}

$sb = New-Sandbox
[IO.File]::WriteAllText("$($sb.Kit)\gh-config-backup", 'x')
$r = Invoke-Bat $sb 'UNINSTALL.bat' '--classic' $one 'y'
Assert-Equal $r.code 4 'uninstall, backup fails: exit 4'
Assert-True ((Test-Path -LiteralPath "$($sb.Bin)\gh.exe") -and (Get-Log $sb) -notmatch 'auth logout|winget uninstall') 'uninstall, backup fails: nothing is removed'

# ---- INSTALL.bat: no question on the way, RUN.bat opens by itself ----
function New-Installer {
    $box = New-Sandbox
    foreach ($n in 'net.exe', 'powershell.exe', 'ping.exe') {
        Copy-Item -LiteralPath (Join-Path $box.Bin 'gh.exe') -Destination (Join-Path $box.Bin $n)
    }
    $box
}
function Test-Opened($r, [string]$name) {
    Assert-Equal $r.code 0 "$name`: exit ok"
    Assert-True ($r.out -match '##OPENED "[^"\r\n]*cmd\.exe" /d /c \.\\RUN\.bat') "$name`: opens RUN.bat"
    Assert-True ($r.out -notmatch '\[y/N\]|\[Y/n\]|\[1-2\]|\. \. \.|##STEP') "$name`: nothing asked, no pause, no markers"
}

$sb = New-Installer
Remove-Item -LiteralPath "$($sb.Bin)\gh.exe"
$r = Invoke-Bat $sb 'INSTALL.bat' '--classic' @{ FAKE_NET_EXIT='2' } ''
Test-Opened $r 'new install'
Assert-True ((Get-Log $sb) -match '(?m)^winget install ') 'new install: winget install, nothing typed'
Assert-True ((Get-Log $sb) -notmatch '(?m)^(net|powershell) ') 'new install: no admin check, no restart as admin'

$sb = New-Installer
Remove-Item -LiteralPath "$($sb.Bin)\gh.exe"
[IO.File]::WriteAllText("$($sb.Bin)\scoop.cmd", ">>`"%FAKE_LOG%`" echo scoop %*`r`n")
$r = Invoke-Bat $sb 'INSTALL.bat' '' @{} ''
Test-Opened $r 'winget and scoop'
Assert-True ((Get-Log $sb) -match '(?m)^winget install ' -and (Get-Log $sb) -notmatch '(?m)^scoop ') 'winget and scoop: winget, without asking'

$sb = New-Installer
Remove-Item -LiteralPath "$($sb.Bin)\gh.exe"
$r = Invoke-Bat $sb 'INSTALL.bat' '' @{ FAKE_PING_EXIT='1' } ''
Test-Opened $r 'no ping'
Assert-True ($r.out.Contains($caution) -and (Get-Log $sb) -match '(?m)^winget install ') 'no ping: warns and goes on'

foreach ($case in @(@('nothing typed', ''), @('N', 'n'), @('Enter only', "`r`n"), @('another key', 'y'))) {
    $name, $typed = $case
    $sb = New-Installer
    $r = Invoke-Bat $sb 'INSTALL.bat' '' @{} $typed
    Test-Opened $r "installed, $name"
    Assert-True ((Get-Log $sb) -notmatch 'winget (install|upgrade)') "installed, $name`: no update"
    Assert-True ($r.out.Contains($hangulKey) -and $r.out.Contains('gh version 2.99.0')) "installed, $name`: shows the version and the U key"
}

foreach ($key in 'u', 'U') {
    $sb = New-Installer
    $r = Invoke-Bat $sb 'INSTALL.bat' '' @{} $key
    Test-Opened $r "installed, $key"
    Assert-Equal (Get-Count $sb '(?m)^winget upgrade ') 1 "installed, $key`: updates"
}

# a gh that scoop installed is updated by scoop, so that no second gh appears
$sb = New-Installer
$own = $sb.PSObject.Copy()
$own.Bin = Join-Path $sb.Root 'tools\shims'
New-Item -ItemType Directory -Path $own.Bin -Force | Out-Null
foreach ($n in 'gh.exe', 'winget.exe', 'net.exe', 'powershell.exe', 'ping.exe') { Copy-Item -LiteralPath "$($sb.Bin)\$n" -Destination $own.Bin }
[IO.File]::WriteAllText("$($own.Bin)\scoop.cmd", "@echo off`r`n>>`"%FAKE_LOG%`" echo scoop %*`r`n")
$r = Invoke-Bat $own 'INSTALL.bat' '' @{ SCOOP="$($sb.Root)\tools"; TEMP=$sb.Root; TMP=$sb.Root } 'u'
Test-Opened $r 'scoop gh, U'
Assert-True ((Get-Log $sb) -match '(?m)^scoop update gh' -and (Get-Log $sb) -notmatch 'winget (install|upgrade)') 'scoop gh, U: scoop update, not winget'

# something to read: the window stays, RUN.bat does not open over it
$sb = New-Installer
$r = Invoke-Bat $sb 'INSTALL.bat' '' @{ FAKE_WINGET_FAIL='1' } 'ux'
Assert-True ($r.code -eq 3 -and -not $r.out.Contains('##OPENED') -and $r.out -match '\. \. \.') 'update fails: exit 3, waits, opens nothing'
$sb = New-Installer
Remove-Item -LiteralPath "$($sb.Bin)\gh.exe"
$r = Invoke-Bat $sb 'INSTALL.bat' '' @{ FAKE_WINGET_NO_GH='1' } 'x'
Assert-True ($r.code -eq 3 -and -not $r.out.Contains('##OPENED') -and $r.out -match '\. \. \.') 'gh not found after install: exit 3, waits, opens nothing'

# ---- RUN.bat: back to the menu without a key press, results stay on screen ----
$repo = @{ GH_REPO='me/app' }
function Invoke-Menu($sb, [int]$menu, [hashtable]$envTable, [string]$typed) {
    Invoke-Bat $sb 'RUN.bat' "--menu $menu" $envTable ($typed + $end)
}

foreach ($case in @(
        @(1, '4', 'auth status'), @(2, '3', 'repo list'), @(3, '1', 'pr list'), @(4, '1', 'issue list'),
        @(4, "3`r`n5", 'issue view 5'), @(5, '1', 'gist list'), @(6, '1', 'release list'), @(7, '1', 'run list'),
        @(8, '1', 'ssh-key list'), @(9, '1', 'extension list'), @(10, '1', 'config list'),
        @(11, "1`r`nabc", 'search repos abc'), @(12, '1', 'codespace list'), @(13, '3', 'api /user'))) {
    $menu, $typed, $expected = $case
    $sb = New-Sandbox
    $r = Invoke-Menu $sb $menu $repo "$typed`r`n0`r`n"
    $once = Get-Count $sb '(?m)^gh '
    Assert-True ((Get-Log $sb) -match [regex]::Escape($expected)) "menu $menu`: $expected runs"
    Assert-True ($r.out -notmatch '\. \. \.' -and $r.code -eq 0) "menu $menu`: $expected, no key press to go on"

    $sb = New-Sandbox
    $r = Invoke-Menu $sb $menu $repo "$typed`r`n`r`n`r`n0`r`n"
    Assert-Equal (Get-Count $sb '(?m)^gh ') $once "menu $menu`: Enter after $expected runs nothing again"
}

# A wrong number on the main menu: no key press, and the notice is under the list, next to the
# prompt of the menu shown again. The "x" lets a "pause" eat one byte instead of the last zeros.
$sb = New-Sandbox
$r = Invoke-Bat $sb 'RUN.bat' '' @{ FAKE_ACCOUNTS='github.com|alice|success' } "99`r`nx`r`n$end"
Assert-True (($r.out -split '\[17\]')[2].Contains($fromTo) -and $r.out -notmatch '\. \. \.') 'main menu: wrong number is explained at the prompt'

# ---- repository delete keeps the typed YES ----
$sb = New-Sandbox
$r = Invoke-Menu $sb 2 @{} "7`r`nme/app`r`nYES`r`n"
Assert-Equal (Get-Count $sb '(?m)^gh repo delete me/app --yes') 1 'repo delete: YES deletes'
foreach ($answer in 'y', 'Y', 'ye', '') {
    $sb = New-Sandbox
    $r = Invoke-Menu $sb 2 @{} "7`r`nme/app`r`n$answer`r`n"
    Assert-Equal (Get-Count $sb 'repo delete') 0 "repo delete: <$answer> deletes nothing"
}
$sb = New-Sandbox
$r = Invoke-Menu $sb 2 @{} "7`r`nme/app`r`nYES`r`n7`r`n`r`n`r`n`r`n"
Assert-Equal (Get-Count $sb 'repo delete') 1 'repo delete: Enter never repeats the last one'
$sb = New-Sandbox
$r = Invoke-Menu $sb 2 @{} "7`r`nme/app`r`nYES`r`n7`r`nme/other`r`n`r`n"
Assert-True ((Get-Count $sb 'repo delete') -eq 1 -and (Get-Log $sb) -notmatch 'delete me/other') 'repo delete: Enter does not reuse the last YES'

# ---- the other deletes: one key ----
# name, menu, typed up to the key, the same without the item name, what gh must be asked
foreach ($case in @(
        @('label', 4, "11`r`nc`r`nbug`r`n", "11`r`nc`r`n`r`n", 'label delete bug --yes'),
        @('gist', 5, "6`r`nabc123`r`n", "6`r`n`r`n", 'gist delete abc123 --yes'),
        @('release', 6, "6`r`nv1`r`n", "6`r`n`r`n", 'release delete v1 --yes'),
        @('SSH key', 8, "3`r`n42`r`n", "3`r`n`r`n", 'ssh-key delete 42 --yes'),
        @('GPG key', 8, "6`r`nABCD`r`n", "6`r`n`r`n", 'gpg-key delete ABCD --yes'))) {
    $name, $menu, $typed, $blank, $expected = $case
    foreach ($key in 'y', 'Y') {
        $sb = New-Sandbox
        $r = Invoke-Menu $sb $menu $repo "$typed$key"
        Assert-Equal (Get-Count $sb ([regex]::Escape($expected))) 1 "$name delete: <$key> deletes"
        Assert-True ($r.out.Contains($hangulKey)) "$name delete: the prompt asks for English input"
    }
    foreach ($case2 in @(@('n', 'n'), @('Enter, then n', "`r`nn"), @('Korean input, then n', "$yoKey`r`nn"))) {
        $label, $keys = $case2
        $sb = New-Sandbox
        $r = Invoke-Menu $sb $menu $repo "$typed$keys"
        Assert-Equal (Get-Count $sb ' delete ') 0 "$name delete: <$label> deletes nothing"
    }
    $sb = New-Sandbox
    $r = Invoke-Menu $sb $menu $repo "${typed}y`r`n$blank"
    Assert-Equal (Get-Count $sb ' delete ') 1 "$name delete: a blank name never repeats the last one"
}

# ---- browser login: no host or protocol question, no "log in now?" ----
$web = 'gh auth login -h github.com -p https -w'
$added = @{ FAKE_LOGIN='github.com|carol|success' }
foreach ($case in @(@('easy start', 17, "3`r`n"), @('login menu', 1, "1`r`n0`r`n"))) {
    $name, $menu, $typed = $case
    $sb = New-Sandbox
    $r = Invoke-Menu $sb $menu $added $typed
    Assert-Equal (Get-Count $sb "(?m)^$web --clipboard\r?`$") 1 "$name`: browser login, code copied"
    Assert-True ($r.out -notmatch '\[Y/n\]' -and $r.out.Contains($KO.LoggedIn)) "$name`: not asked first, header refreshed"

    $sb = New-Sandbox
    $r = Invoke-Menu $sb $menu @{ FAKE_OLD_GH='1'; FAKE_LOGIN=$added.FAKE_LOGIN } $typed
    Assert-Equal (Get-Count $sb "(?m)^$web\r?`$") 1 "$name`: a gh without --clipboard still logs in"
}
$sb = New-Sandbox
$r = Invoke-Menu $sb 1 @{} "2`r`n0`r`n"
Assert-Equal (Get-Count $sb '(?m)^gh auth login\r?$') 1 'the full-option login is unchanged'

# ---- a secret on screen is the exception: one key, then the screen is cleared ----
$clearing = Get-Text 0xD654,0xBA74,0xC744,0x0020,0xC9C0,0xC6C1,0xB2C8,0xB2E4   # "clears the screen"
$formFeed = [string][char]12                                                    # what cls writes to a file
$sb = New-Sandbox
$r = Invoke-Menu $sb 1 @{} "6`r`nk0`r`n"
$shown = $r.out.IndexOf('FAKE-SECRET-TOKEN')
$cleared = $r.out.IndexOf($formFeed)
Assert-True ($shown -ge 0 -and $cleared -gt $shown) 'show token: the screen is cleared after it'
Assert-True ($shown -ge 0 -and $cleared -gt $shown -and $r.out.Substring($shown, $cleared - $shown).Contains($clearing)) 'show token: says that a key clears it'
$authHeader = '(?m)^\s*' + [regex]::Escape($KO.AuthMenu) + ' \[Auth\]\s*$'
Assert-Equal ([regex]::Matches($r.out, $authHeader)).Count 2 'show token: one key, then back to the login menu'

# ---- what is left in the sources ----
function Read-Code([string]$batName) {
    [IO.File]::ReadAllLines((Join-Path $KitRoot $batName), [Text.Encoding]::UTF8) |
        Where-Object { $_.Trim() -and $_ -notmatch '^\s*(REM\b|echo\b)' }
}
foreach ($bat in 'INSTALL.bat', 'RUN.bat', 'UNINSTALL.bat') {
    $code = @(Read-Code $bat)
    $uncleared = @()
    for ($i = 0; $i -lt $code.Count; $i++) {
        $m = [regex]::Match($code[$i], 'set /p "([A-Za-z0-9_]+)=')
        if ($m.Success -and $code[$i - 1].Trim() -ne "set `"$($m.Groups[1].Value)=`"") { $uncleared += $code[$i].Trim() }
    }
    Assert-Equal ($uncleared -join '; ') '' "$bat`: every set /p clears its variable first"
}
foreach ($bat in 'INSTALL.bat', 'UNINSTALL.bat') {
    Assert-Equal @(Read-Code $bat | Where-Object { $_ -match 'set /p' }).Count 0 "$bat`: nothing is typed"
}
$code = @(Read-Code 'RUN.bat')
# Two pauses and one cls are left: the window that closes, and the token on screen.
$clears = @(for ($i = 0; $i -lt $code.Count; $i++) { if ($code[$i] -match '(^|&|\()\s*cls\b') { $i } })
$pauses = @(for ($i = 0; $i -lt $code.Count; $i++) { if ($code[$i] -match '(^|&|\()\s*pause\b') { $i } })
$closing = @($pauses | Where-Object { $code[$_].Trim() -eq 'pause' -and $code[$_ + 1].Trim() -eq 'endlocal' -and $code[$_ + 2].Trim() -like 'exit /b*' })
$secret = @($pauses | Where-Object {
        $code[$_ - 1].Trim() -eq 'gh auth token' -and $code[$_].Trim() -eq 'pause >nul' -and
        $code[$_ + 1].Trim() -eq 'cls' -and $code[$_ + 2].Trim() -eq 'goto :AUTH_MENU' })
Assert-True ($pauses.Count -eq 2 -and $closing.Count -eq 1 -and $secret.Count -eq 1) "RUN.bat: pauses only to close the window and to clear the token (found $($pauses.Count))"
Assert-True ($clears.Count -eq 1 -and $secret.Count -eq 1 -and $clears[0] -eq $secret[0] + 1) "RUN.bat: the screen is cleared only after the token (found $($clears.Count))"
