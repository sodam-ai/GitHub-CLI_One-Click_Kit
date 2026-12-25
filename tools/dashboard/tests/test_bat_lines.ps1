# Every screen of the kit bats prints its lines whole and causes no cmd error. ASCII only.
#
# cmd takes its table of double-byte lead bytes from the console code page at the moment cmd
# starts; "chcp 65001" inside the bat does not renew it. On a Korean console (949) the last byte
# of a UTF-8 line can then pass for a lead byte, cmd loses the line end and resumes in the middle
# of the next line. Hence every run here starts a new cmd on a 949 console, and on a 65001 one.

$healthy = 'github.com|alice|success;github.com|carol|success'
$utf8 = New-Object Text.UTF8Encoding($false)

# Like Invoke-Bat, but in a cmd started on code page $cp and with stderr kept apart.
function Invoke-At($sb, [int]$cp, [string]$batName, [string]$argString, [hashtable]$envTable, [string]$stdinText) {
    $errFile = New-ErrorFile $sb
    Use-Sandbox $sb $envTable {
        $bat = Join-Path $sb.Kit $batName
        $res = Start-SandboxCmd $sb "(cmd /d /c call `"$bat`" $argString 2>`"$errFile`")" $stdinText "chcp $cp >nul <nul & "
        $res | Add-Member NoteProperty err (Read-Shared $errFile) -PassThru
    }
}

# Fakes for everything the installer could touch: no admin prompt, no network.
function New-BatSandbox {
    $box = New-Sandbox
    foreach ($n in 'net.exe', 'powershell.exe', 'ping.exe') {
        Copy-Item -LiteralPath (Join-Path $box.Bin 'gh.exe') -Destination (Join-Path $box.Bin $n)
    }
    $box
}

# The pattern of the output line an "echo text" source line must give; a variable matches anything.
function Get-LinePattern([string]$line) {
    $text = $line.Substring(5).Replace('^^!', [string][char]1)
    $parts = [regex]::Split($text, '![A-Za-z_]+!|%[A-Za-z_]+%') | ForEach-Object {
        [regex]::Escape(($_ -replace '\^(.)', '$1').Replace([char]1, [char]'!'))
    }
    '^' + ($parts -join '.*') + '$'
}

# Line numbers between $from and the next $to whose unconditional echo text is not in the output.
function Get-Missing([string]$batName, [string]$from, [string]$to, [string]$out) {
    $lines = [IO.File]::ReadAllLines((Join-Path $KitRoot $batName), [Text.Encoding]::UTF8)
    $shown = $out -split "`r?`n"
    $on = $false
    $count = 0
    $missing = @()
    for ($i = 0; $i -lt $lines.Count; $i++) {
        if (-not $on) { $on = $lines[$i] -match $from; continue }
        if ($lines[$i] -match $to) { break }
        if ($lines[$i] -notmatch '^echo ' -or $lines[$i] -match '[^\^]>') { continue }
        $count++
        if (-not ($shown -match (Get-LinePattern $lines[$i]))) { $missing += "line $($i + 1)" }
    }
    if ($count -eq 0) { return "no echo line between $from and $to" }
    $missing -join ', '
}

# $ranges: from, to, from, to, ...
function Test-Screen($r, [string]$batName, [string]$name, [string[]]$ranges) {
    Assert-Equal $r.err '' "$name`: no cmd error"
    $missing = for ($k = 0; $k -lt $ranges.Count; $k += 2) { Get-Missing $batName $ranges[$k] $ranges[$k + 1] $r.out }
    Assert-Equal (@($missing | Where-Object { $_ }) -join '; ') '' "$name`: every line is shown"
}

# the name of the Korean/English key, printed by every one-key prompt
$hangulKey = -join ([char]0xD55C, [char]0x002F, [char]0xC601)

$labels = 'AUTH_MENU','REPO_MENU','PR_MENU','ISSUE_MENU','GIST_MENU','RELEASE_MENU','WORKFLOW_MENU',
    'SSH_MENU','EXT_MENU','CONFIG_MENU','SEARCH_MENU','CODESPACE_MENU','API_MENU','VERSION_MENU',
    'DIRECT_CMD'

foreach ($cp in 949, 65001) {
    # RUN.bat: main menu, the 17 menus, exit
    $sb = New-BatSandbox
    $r = Invoke-At $sb $cp 'RUN.bat' '' @{ FAKE_ACCOUNTS=$healthy } "0`r`n"
    Test-Screen $r 'RUN.bat' "$cp main menu" '^:MAIN_MENU$', '^set /p', '^:EXIT_APP$', '^exit'
    Assert-Equal $r.code 0 "$cp main menu: exit code"

    for ($n = 1; $n -le $labels.Count; $n++) {
        $stdin = if ($n -eq 15) { "back`r`n0`r`n" } else { "0`r`n0`r`n" }
        $r = Invoke-At $sb $cp 'RUN.bat' "--menu $n" @{ FAKE_ACCOUNTS=$healthy; GH_REPO='me/app' } $stdin
        Test-Screen $r 'RUN.bat' "$cp --menu $n" "^:$($labels[$n - 1])`$", '^set /p'
    }
    # the repository question, and the project folder of PR create with a different repository
    $r = Invoke-At $sb $cp 'RUN.bat' '--menu 3' @{ FAKE_ACCOUNTS=$healthy } "me/app`r`n0`r`n0`r`n"
    Test-Screen $r 'RUN.bat' "$cp repository question" '^:ASK_REPO$', '^set /p'
    New-Item -ItemType Directory -Path "$($sb.Root)\proj\.git" -Force | Out-Null
    $r = Invoke-At $sb $cp 'RUN.bat' '--menu 3' @{ GH_REPO='me/app'; FAKE_FOLDER_REPO='me/other' } "2`r`n$($sb.Root)\proj`r`nn`r`n0`r`n0`r`n"
    Test-Screen $r 'RUN.bat' "$cp project folder" '^:PR_FOLDER$', '^:PR_FOLDER_CANCEL$'
    $r = Invoke-At $sb $cp 'RUN.bat' '--menu 16' @{ FAKE_ACCOUNTS=$healthy } "n`r`n0`r`n"
    Test-Screen $r 'RUN.bat' "$cp --menu 16" '^:DIAGNOSE$', '^set /p'
    $r = Invoke-At $sb $cp 'RUN.bat' '--menu 17' @{ FAKE_ACCOUNTS=$healthy } "3`r`n0`r`n"
    Test-Screen $r 'RUN.bat' "$cp --menu 17" '^:WIZ_LOGGEDIN$', '^:WIZ_CLONE$', '^:WIZ_DONE$', '^goto :MAIN_MENU'
    $r = Invoke-At $sb $cp 'RUN.bat' '--menu 17' @{} "2`r`n0`r`n"
    Test-Screen $r 'RUN.bat' "$cp --menu 17, logged out" '^:WIZARD$', '^:WIZ_LOGGEDIN$', '^:WIZ_STEP2$', '^:WIZ_CLONE$', '^:WIZ_CREATE$', '^goto :MAIN_MENU'

    # a one-key prompt of RUN.bat comes out whole on this code page too
    $r = Invoke-At $sb $cp 'RUN.bat' '--menu 5' @{ FAKE_ACCOUNTS=$healthy } "6`r`nabc`r`nn0`r`n0`r`n"
    Assert-True ($r.err -eq '' -and $r.out.Contains($hangulKey)) "$cp delete prompt is shown"

    # INSTALL.bat: already installed, nothing typed
    $sb = New-BatSandbox
    $r = Invoke-At $sb $cp 'INSTALL.bat' '' @{} ''
    Assert-True ($r.err -eq '' -and $r.code -eq 0 -and $r.out.Contains($hangulKey)) "$cp installed: the update prompt is shown"

    # INSTALL.bat: gh missing and no admin rights, so all five steps run (with the fake winget)
    $sb = New-BatSandbox
    Rename-Item -LiteralPath "$($sb.Bin)\gh.exe" -NewName 'gh.exe.removed'
    $r = Invoke-At $sb $cp 'INSTALL.bat' '' @{ FAKE_NET_EXIT='2' } ''
    Test-Screen $r 'INSTALL.bat' "$cp install" '^cd /d', '^if errorlevel 1 goto', '^:NOT_INSTALLED$', '^if "!HAS_WINGET!"', '^:PM_FOUND$', '^:OPEN_RUN$', '^:OPEN_RUN$', '^exit'
    Assert-Equal $r.code 0 "$cp install: exit code"
    $log = [IO.File]::ReadAllText($sb.FakeLog)
    Assert-True ($log -match '(?m)^winget install' -and $log -notmatch '(?m)^powershell') "$cp install: fake winget only"
    $r = Invoke-At $sb $cp 'INSTALL.bat' '--gui' @{} ''
    Test-Screen $r 'INSTALL.bat' "$cp --gui" '^:GUI_INSTALL$', '^:GUI_CHECK_TOOLS$', '^:GUI_VERIFY$', '^exit'
    Assert-Equal $r.code 0 "$cp --gui: exit code"

    # UNINSTALL.bat: done, cancelled, removal failed, backup failed
    $sb = New-BatSandbox
    Remove-Item -LiteralPath "$($sb.Bin)\powershell.exe"
    $r = Invoke-At $sb $cp 'UNINSTALL.bat' '' @{ FAKE_ACCOUNTS=$healthy } 'nx'
    Test-Screen $r 'UNINSTALL.bat' "$cp uninstall cancelled" '^:ARGS_DONE$', '^:CONFIRMED$'
    Assert-True ($r.out.Contains($hangulKey)) "$cp uninstall prompt is shown"
    $r = Invoke-At $sb $cp 'UNINSTALL.bat' '' @{ FAKE_ACCOUNTS=$healthy; FAKE_WINGET_FAIL='1' } 'yx'
    Test-Screen $r 'UNINSTALL.bat' "$cp uninstall failed" '^:CONFIRMED$', '^:REMOVED$'
    Assert-Equal $r.code 5 "$cp uninstall failed: exit code"
    $r = Invoke-At $sb $cp 'UNINSTALL.bat' '' @{} 'yx'
    Test-Screen $r 'UNINSTALL.bat' "$cp uninstall done" '^:CONFIRMED$', '^:CHECK_REMOVED$', '^:REMOVED$', '^:BACKUP_FAILED$'
    $sb = New-Sandbox
    [IO.File]::WriteAllText("$($sb.Kit)\gh-config-backup", 'x')
    $r = Invoke-At $sb $cp 'UNINSTALL.bat' '' @{} 'yx'
    Test-Screen $r 'UNINSTALL.bat' "$cp backup failed" '^:BACKUP_FAILED$', '^exit'
}

# Lines no run above reaches, and lines added later: the real top of each bat, followed by all its
# Korean text as plain echo lines (plus endings of every kind) must come out unchanged.
$sb = New-Sandbox
$endings = foreach ($code in 0xAC00..0xAC3F) { foreach ($n in 1..3) { ([string][char]$code) * $n } }
foreach ($bat in Get-ChildItem -LiteralPath $sb.Kit -Filter *.bat -Recurse) {
    $lines = [IO.File]::ReadAllLines($bat.FullName, [Text.Encoding]::UTF8)
    $korean = @($lines | Where-Object { $_ -match '[^\x00-\x7F]' })
    if ($korean.Count -eq 0) { continue }
    $first = [Array]::IndexOf($lines, $korean[0])
    $ready = [Array]::IndexOf($lines, 'set "GHKIT_UTF8="')
    Assert-True ($ready -ge 0 -and $ready -lt $first) "$($bat.Name): restarts in a UTF-8 cmd before its first Korean line"
    $top = if ($ready -ge 0) { $lines[0..$ready] } else { $lines[0..($first - 1)] }
    $texts = @($korean | ForEach-Object { ($_ -replace '[^\uAC00-\uD7A3A-Za-z0-9 .,:/\[\]-]', '').Trim() }) + $endings
    # exit inside a block: plain "cmd /c file.bat" would turn that code into 0
    $probe = @($top) + @($texts | ForEach-Object { "echo $_" }) +
        'if 1==1 (' + '    if defined GHKIT_SELF exit /b 7' + '    echo x' + ')'
    [IO.File]::WriteAllText("$($sb.Kit)\probe.bat", ($probe -join "`r`n") + "`r`n", $utf8)
    foreach ($cp in 949, 65001) {
        $r = Invoke-At $sb $cp 'probe.bat' '' @{} ''
        Assert-Equal $r.err '' "$cp $($bat.Name): no Korean line causes a cmd error"
        Assert-True ($r.out -ceq (($texts -join "`r`n") + "`r`n")) "$cp $($bat.Name): all Korean text survives"
        Assert-Equal $r.code 7 "$cp $($bat.Name): the exit code comes through"
    }
}

# the notice shown when nothing here can remove gh
foreach ($cp in '949', '65001') {
    $sb = New-BatSandbox
    Remove-Item -LiteralPath "$($sb.Bin)\winget.exe"
    $r = Invoke-At $sb $cp 'UNINSTALL.bat' '' @{} 'yx'
    Test-Screen $r 'UNINSTALL.bat' "$cp no remover" '^:NO_REMOVER$', '^exit'
    Assert-Equal $r.code 5 "$cp no remover: exit code"
}
