# Release and run downloads bring files from strangers into the kit folder. Nothing lying there
# may run, and downloads go into their own subfolder. ASCII only.

$folderWord = Get-Text 0xD3F4,0xB354
$downloaded = "downloads $folderWord"

function Get-Planted($kit) {
    $f = Join-Path $kit 'planted.txt'
    if (Test-Path -LiteralPath $f) { ([IO.File]::ReadAllText($f)).Trim() -replace '\s+', ' ' } else { '' }
}

# Fakes for everything a bat could reach, then look-alikes in the kit folder itself.
function New-PlantedSandbox([string[]]$names) {
    $box = New-Sandbox
    foreach ($n in 'net.exe', 'powershell.exe', 'ping.exe') {
        Copy-Item -LiteralPath (Join-Path $box.Bin 'gh.exe') -Destination (Join-Path $box.Bin $n)
    }
    foreach ($n in $names) {
        [IO.File]::WriteAllText("$($box.Kit)\$n.bat", "@echo $n>>`"%~dp0planted.txt`"`r`n")
    }
    $box
}

$healthy = @{ FAKE_ACCOUNTS='github.com|alice|success' }
# bat, arguments, typed input, and what the fakes must have been asked: a bat that a look-alike
# cut short would leave no marker either.
$runs = @(
    @('RUN.bat', '', "0`r`n", 'gh --version'),
    @('RUN.bat', '--menu 14', "0`r`n0`r`n", 'winget list'),
    @('RUN.bat', '--menu 16', "n`r`n0`r`n", 'ping -n 1'),
    @('RUN.bat', '--menu 3', "me/app`r`n1`r`n0`r`n0`r`n", 'gh [me/app] pr list'),
    @('INSTALL.bat', '', 'u', 'winget upgrade'),
    @('INSTALL.bat', '--gui', '', 'winget upgrade'),
    @('UNINSTALL.bat', '', 'yx', 'winget uninstall'))
# chcp is run without "call", so a look-alike would take the whole bat over: it gets its own round.
foreach ($names in @(@('gh', 'git', 'winget', 'findstr', 'ping', 'net', 'powershell', 'robocopy', 'where', 'msiexec', 'choice'), @('chcp'))) {
    foreach ($run in $runs) {
        $bat, $argString, $typed, $expected = $run
        $sb = New-PlantedSandbox $names
        $r = Invoke-Bat $sb $bat $argString $healthy $typed
        $title = "$bat $argString ($($names.Count) planted)"
        Assert-Equal (Get-Planted $sb.Kit) '' "$title`: no look-alike runs"
        Assert-True ([IO.File]::ReadAllText($sb.FakeLog).Contains($expected)) "$title`: does its job"
    }
}

foreach ($bat in 'INSTALL.bat', 'RUN.bat', 'UNINSTALL.bat') {
    $lines = [IO.File]::ReadAllLines((Join-Path $KitRoot $bat), [Text.Encoding]::UTF8)
    Assert-True ($lines[0] -ceq '@echo off' -and $lines[1] -ceq 'set "NoDefaultCurrentDirectoryInExePath=1"') "$bat`: set before anything is looked up"
}

# INSTALL still opens RUN.bat. testlib turns its "start" into a mark; here the mark becomes a
# "call", so that RUN.bat runs without a new window.
$sb = New-PlantedSandbox @()
$installer = Join-Path $sb.Kit 'INSTALL.bat'
$utf8 = New-Object Text.UTF8Encoding($false)
$text = [IO.File]::ReadAllText($installer)
$shipped = [IO.File]::ReadAllText((Join-Path $KitRoot 'INSTALL.bat'))
Assert-Equal @([regex]::Matches($shipped, '(?m)^start "" "%ComSpec%" /d /c \.\\RUN\.bat\r?$')).Count 1 'INSTALL opens .\RUN.bat with the real cmd'
$stand = $shipped.IndexOf('cd /d "%~dp0" && set "IN_KIT=1"')
Assert-True ($stand -ge 0 -and $stand -lt $shipped.IndexOf('setlocal EnableDelayedExpansion')) 'INSTALL stands in the kit folder before a ! could be lost'
$opening = 'echo ##OPENED "%ComSpec%" /d /c .\RUN.bat'
Assert-True ($text.Contains($opening)) 'the copy only marks it'
[IO.File]::WriteAllText($installer, $text.Replace($opening, '"%ComSpec%" /d /c .\RUN.bat'), $utf8)
$r = Invoke-Bat $sb 'INSTALL.bat' '' $healthy "n0`r`n"
Assert-True ($r.out.Contains('[17]') -and $r.code -eq 0) 'the RUN.bat that INSTALL opens shows its menu'

# downloads go to <kit>\downloads, also when started from elsewhere and with ! in the kit path
foreach ($case in @(
        @(6, "4`r`nv1", 'release download v1 --dir downloads'),
        @(7, "8`r`n123", 'run download 123 --dir downloads'))) {
    $menu, $typed, $expected = $case
    foreach ($fail in $null, '1') {
        $sb = New-Sandbox
        $kit = Join-Path $sb.Root 'dl ! & (kit)'
        Copy-Item -LiteralPath $sb.Kit -Destination $kit -Recurse
        $r = Use-Sandbox $sb @{ GH_REPO='me/app'; FAKE_DOWNLOAD_FAIL=$fail } {
            Start-SandboxCmd $sb "(cd /d `"$($sb.Root)`" & call `"$kit\RUN.bat`" --menu $menu)" "$typed`r`n0`r`n0`r`n"
        }
        $log = [IO.File]::ReadAllText($sb.FakeLog)
        if (-not $fail) {
            Assert-True ($log.Contains("gh [me/app] $expected`r`n")) "$expected"
            Assert-True ($log.Contains("cwd $kit`r`n")) "menu $menu`: relative to the kit folder"
            Assert-True ($r.out.Contains($downloaded)) "menu $menu`: says where the files went"
        }
        else {
            Assert-True (-not $r.out.Contains($downloaded)) "menu $menu`: a failed download claims nothing"
        }
    }
    $sb = New-Sandbox
    $r = Invoke-Bat $sb 'RUN.bat' "--menu $menu" @{ GH_REPO='me/app' } "$($typed.Substring(0, 1))`r`n`r`n0`r`n0`r`n"
    Assert-True (([IO.File]::ReadAllText($sb.FakeLog) -notmatch 'download') -and -not $r.out.Contains($downloaded)) "menu $menu`: blank downloads nothing"
}

Assert-True ([IO.File]::ReadAllText((Join-Path $KitRoot '.gitignore')) -match '(?m)^downloads/\r?$') 'downloads/ is ignored by git'
