# INSTALL.bat --gui: installs or updates without a question, and says what really happened.
# ASCII only. Every installer here is a fake: winget, scoop, the download and msiexec.

function Get-Log($sb) { [IO.File]::ReadAllText($sb.FakeLog) }
function Get-Steps($r) { @($r.out -split "`r?`n" | Where-Object { $_ -like '##STEP:*' } | ForEach-Object { $_.Substring(7).Trim() }) -join ' ' }
function Get-PfGh($sb) { Join-Path $sb.Root 'pf\GitHub CLI\gh.exe' }
function Get-ScoopGh($sb) { Join-Path $sb.Home 'scoop\apps\gh\current\bin\gh.exe' }
function Copy-Fake($sb, $destination) {
    New-Item -ItemType Directory -Path (Split-Path $destination) -Force | Out-Null
    Copy-Item -LiteralPath (Join-Path $sb.Bin 'winget.exe') -Destination $destination
}

# The download and the installer must resolve to the fakes before any bat may run.
function Assert-InstallersFaked($sb) {
    Use-Sandbox $sb @{} {
        foreach ($n in 'powershell', 'msiexec') {
            $r = Start-SandboxCmd $sb "%SystemRoot%\System32\where.exe `$PATH:$n" ''
            $first = @($r.out -split "`r?`n" | Where-Object { $_ })[0]
            if (-not "$first".StartsWith($sb.Bin + '\', [StringComparison]::OrdinalIgnoreCase)) {
                throw "SANDBOX GUARD: $n resolves outside the sandbox: $first"
            }
        }
    }
}

function New-InstallSandbox {
    $box = New-Sandbox
    foreach ($n in 'net.exe', 'powershell.exe', 'ping.exe', 'msiexec.exe') { Copy-Fake $box (Join-Path $box.Bin $n) }
    New-Item -ItemType Directory -Path (Join-Path $box.Root 'temp') | Out-Null
    # Nothing may open (browser, RUN.bat): every "start" in the copy only leaves a mark.
    $bat = Join-Path $box.Kit 'INSTALL.bat'
    $text = [regex]::Replace([IO.File]::ReadAllText($bat), '(?m)^(\s*)start ""', '$1echo ##OPENED')
    if ($text -match '(?m)^\s*start\s') { throw 'SANDBOX GUARD: INSTALL.bat can still open something' }
    [IO.File]::WriteAllText($bat, $text, (New-Object Text.UTF8Encoding($false)))
    Assert-InstallersFaked $box
    $box
}

function Remove-Fake($sb, [string]$name) { Remove-Item -LiteralPath (Join-Path $sb.Bin $name) }

# A scoop that only logs; "body" says what it does besides.
function Add-Scoop($sb, [string]$body = '') {
    [IO.File]::WriteAllText((Join-Path $sb.Bin 'scoop.cmd'), "@echo off`r`n>>`"%FAKE_LOG%`" echo scoop %*`r`n$body`r`n")
}
$scoopInstalls = 'mkdir "%USERPROFILE%\scoop\apps\gh\current\bin" >nul 2>&1' + "`r`n" +
    'copy "%~dp0msiexec.exe" "%USERPROFILE%\scoop\apps\gh\current\bin\gh.exe" >nul'

function Invoke-Install($sb, [hashtable]$extra = @{}, [string]$argString = '--gui', [string]$typed = '') {
    $envTable = @{ TEMP = "$($sb.Root)\temp"; TMP = "$($sb.Root)\temp" }
    foreach ($k in $extra.Keys) { $envTable[$k] = $extra[$k] }
    Invoke-Bat $sb 'INSTALL.bat' $argString $envTable $typed
}

# result: ok or fail. Exactly one step line, the matching exit code, nothing asked or opened.
function Test-Gui($r, [string]$result, [string]$name) {
    $code = if ($result -eq 'ok') { 0 } else { 3 }
    Assert-Equal $r.code $code "$name`: exit $code"
    Assert-Equal (Get-Steps $r) "install:$result" "$name`: one install:$result line"
    Assert-True (-not $r.out.Contains('##OPENED') -and $r.out -notmatch '\[y/N\]|\[Y/n\]|\[1-2\]|\. \. \.') "$name`: nothing opened or asked"
}

# new install: the new gh is not on PATH, and no admin rights are asked for
$sb = New-InstallSandbox
Remove-Fake $sb 'gh.exe'
$r = Invoke-Install $sb @{ FAKE_NET_EXIT='2' }
Test-Gui $r 'ok' 'new install'
$log = Get-Log $sb
Assert-True ($log -match '(?m)^winget install --id GitHub\.cli ') 'new install: winget install'
Assert-True ($log -notmatch 'winget upgrade') 'new install: no upgrade'
Assert-True (Test-Path -LiteralPath (Get-PfGh $sb)) 'new install: gh is in Program Files'
Assert-True ($log -notmatch '(?m)^(net|powershell|ping|msiexec) ') 'new install: no admin check, download or ping'

# already there -> upgrade
$sb = New-InstallSandbox
$r = Invoke-Install $sb
Test-Gui $r 'ok' 'present'
$log = Get-Log $sb
Assert-True ($log -match '(?m)^winget upgrade --id GitHub\.cli ') 'upgrade when present'
Assert-True ($log -notmatch 'winget install') 'present: no second install'

# there, but not on this PATH (installed after the dashboard started) -> still an upgrade
$sb = New-InstallSandbox
Copy-Fake $sb (Get-PfGh $sb)
Remove-Fake $sb 'gh.exe'
$r = Invoke-Install $sb
Test-Gui $r 'ok' 'present off PATH'
Assert-True ((Get-Log $sb) -match '(?m)^winget upgrade ') 'present off PATH: upgrade'

# winget fails
$sb = New-InstallSandbox
Remove-Fake $sb 'gh.exe'
Test-Gui (Invoke-Install $sb @{ FAKE_WINGET_FAIL='1' }) 'fail' 'winget install fails'
$sb = New-InstallSandbox
Test-Gui (Invoke-Install $sb @{ FAKE_WINGET_FAIL='1' }) 'fail' 'winget upgrade fails'

# real winget return codes: only "no applicable update" (0x8A15002B) is success
$sb = New-InstallSandbox
Test-Gui (Invoke-Install $sb @{ FAKE_WINGET_EXIT='-1978335189' }) 'ok' 'already newest'
# nothing newer, but gh is nowhere: still a failure
$sb = New-InstallSandbox
Remove-Fake $sb 'gh.exe'
Test-Gui (Invoke-Install $sb @{ FAKE_WINGET_EXIT='-1978335189' }) 'fail' 'no applicable update and no gh'
# not found by winget, another version installed, plain error, crash
foreach ($code in '-1978335212', '-1978334963', '1', '-1073741502') {
    $sb = New-InstallSandbox
    Test-Gui (Invoke-Install $sb @{ FAKE_WINGET_EXIT=$code }) 'fail' "winget $code"
}

# the installer says success but there is no gh, or gh does not run
$sb = New-InstallSandbox
Remove-Fake $sb 'gh.exe'
Test-Gui (Invoke-Install $sb @{ FAKE_WINGET_NO_GH='1' }) 'fail' 'success without gh'
$sb = New-InstallSandbox
Test-Gui (Invoke-Install $sb @{ FAKE_GH_VERSION_EXIT='1' }) 'fail' 'gh does not run'

# winget and scoop both there: winget, without asking
$sb = New-InstallSandbox
Remove-Fake $sb 'gh.exe'
Add-Scoop $sb
Test-Gui (Invoke-Install $sb) 'ok' 'both tools'
Assert-True ((Get-Log $sb) -match 'winget install' -and (Get-Log $sb) -notmatch '(?m)^scoop ') 'both tools: winget only'

# a gh that scoop installed is updated by scoop, not by winget
$sb = New-InstallSandbox
Copy-Fake $sb (Get-ScoopGh $sb)
Remove-Fake $sb 'gh.exe'
Add-Scoop $sb
Test-Gui (Invoke-Install $sb) 'ok' 'scoop gh'
Assert-True ((Get-Log $sb) -match '(?m)^scoop update gh') 'scoop gh: scoop update'
Assert-True ((Get-Log $sb) -notmatch 'winget (install|upgrade)') 'scoop gh: winget left alone'

$sb = New-InstallSandbox
Copy-Fake $sb (Get-ScoopGh $sb)
Remove-Fake $sb 'gh.exe'
Add-Scoop $sb 'exit /b 1'
Test-Gui (Invoke-Install $sb) 'fail' 'scoop update fails'

# "scoop update" can skip or fail and still exit 0: what it printed tells. A warning is not a failure.
foreach ($case in @(
        @('ERROR The following instances of gh are still running.', 'fail'),
        @('Running process detected, skip updating.', 'fail'),
        @('WARN  The latest version of gh is already installed.', 'ok'))) {
    $said, $result = $case
    $sb = New-InstallSandbox
    Copy-Fake $sb (Get-ScoopGh $sb)
    Remove-Fake $sb 'gh.exe'
    Add-Scoop $sb "echo $said"
    $r = Invoke-Install $sb
    Test-Gui $r $result "scoop says '$said'"
    Assert-True ($r.out.Contains($said)) "scoop says '$said': shown to the user"
    Assert-Equal @(Get-ChildItem -LiteralPath "$($sb.Root)\temp").Count 0 "scoop says '$said': no file left in TEMP"
}

# scoop in a folder of its own (SCOOP), found through its shims on PATH
$sb = New-InstallSandbox
$own = $sb.PSObject.Copy()
$own.Bin = Join-Path $sb.Root 'tools\shims'
foreach ($n in 'gh.exe', 'winget.exe', 'powershell.exe', 'msiexec.exe') { Copy-Fake $sb (Join-Path $own.Bin $n) }
Add-Scoop $own
$r = Invoke-Install $own @{ SCOOP="$($sb.Root)\tools" }
Test-Gui $r 'ok' 'own SCOOP folder'
Assert-True ((Get-Log $sb) -match '(?m)^scoop update gh') 'own SCOOP folder: scoop update'

# no winget -> scoop install
$sb = New-InstallSandbox
Remove-Fake $sb 'gh.exe'
Remove-Fake $sb 'winget.exe'
Add-Scoop $sb $scoopInstalls
Test-Gui (Invoke-Install $sb) 'ok' 'scoop install'
Assert-True ((Get-Log $sb) -match '(?m)^scoop install gh') 'scoop install: called'

# scoop often exits 0 after a failure: no gh means fail
foreach ($body in '', 'exit /b 1') {
    $sb = New-InstallSandbox
    Remove-Fake $sb 'gh.exe'
    Remove-Fake $sb 'winget.exe'
    Add-Scoop $sb $body
    Test-Gui (Invoke-Install $sb) 'fail' "scoop install fails ($body)"
}

# neither tool -> the official .msi (download and msiexec are fakes)
function New-MsiSandbox {
    $box = New-InstallSandbox
    Remove-Item -LiteralPath (Join-Path $box.Bin 'gh.exe'), (Join-Path $box.Bin 'winget.exe')
    $box
}
$sb = New-MsiSandbox
Test-Gui (Invoke-Install $sb) 'ok' 'msi'
Assert-True ((Get-Log $sb) -match '(?m)^msiexec /i .*gh_latest_\w+\.msi /passive /norestart') 'msi: quiet install, no restart'

$sb = New-MsiSandbox
Test-Gui (Invoke-Install $sb @{ FAKE_MSIEXEC_EXIT='3010' }) 'ok' 'msi needs a restart'
foreach ($code in '1602', '1603') {
    $sb = New-MsiSandbox
    Test-Gui (Invoke-Install $sb @{ FAKE_MSIEXEC_EXIT=$code }) 'fail' "msiexec $code"
}
$sb = New-MsiSandbox
[IO.File]::WriteAllText("$($sb.Root)\temp\gh_latest_amd64.msi", 'left from before')
Test-Gui (Invoke-Install $sb @{ FAKE_DOWNLOAD_FAIL='1' }) 'fail' 'download fails'
Assert-True ((Get-Log $sb) -notmatch '(?m)^msiexec ') 'download fails: no old installer runs'

# gh that scoop did not install, no winget: the .msi, never "scoop update"
$sb = New-InstallSandbox
Remove-Fake $sb 'winget.exe'
Add-Scoop $sb
Test-Gui (Invoke-Install $sb) 'ok' 'msi gh without winget'
Assert-True ((Get-Log $sb) -match '(?m)^msiexec ' -and (Get-Log $sb) -notmatch '(?m)^scoop ') 'msi gh without winget: msi, not scoop'

# the .msi: a fresh folder each time, gone afterwards, checked before it runs
function Get-MsiArg($sb) {
    $m = [regex]::Match((Get-Log $sb), '(?m)^msiexec /i (.+?) /passive')
    if ($m.Success) { $m.Groups[1].Value.Trim('"') } else { '' }
}
function Get-TempLeft($sb, [string]$dir = 'temp') { @(Get-ChildItem -LiteralPath (Join-Path $sb.Root $dir) -Recurse -Force).Count }

$folders = foreach ($run in 1, 2) {
    $sb = New-MsiSandbox
    Test-Gui (Invoke-Install $sb) 'ok' "msi run $run"
    $msi = Get-MsiArg $sb
    Assert-True ($msi -match '\\temp\\ghkit-msi-\d+\\gh_latest_\w+\.msi$') "msi run $run`: its own folder in TEMP"
    Assert-Equal (Get-TempLeft $sb) 0 "msi run $run`: nothing left in TEMP"
    $log = Get-Log $sb
    $check = $log.IndexOf('Get-AuthenticodeSignature')
    Assert-True ($check -ge 0 -and $check -lt $log.IndexOf("`nmsiexec ")) "msi run $run`: signature checked first"
    Split-Path (Split-Path $msi) -Leaf
}
Assert-True ($folders[0] -ne $folders[1]) 'msi: the folder name is new each run'

# rejected by the check, or the check crashed: no msiexec, the manual link, nothing left
$link = 'https://github.com/cli/cli/releases/latest'
foreach ($code in '1', '-1073741502') {
    $sb = New-MsiSandbox
    $r = Invoke-Install $sb @{ FAKE_SIGNATURE_EXIT=$code }
    Test-Gui $r 'fail' "signature check $code"
    Assert-True ((Get-Log $sb) -notmatch '(?m)^msiexec ') "signature check $code`: msiexec never runs"
    Assert-True ($r.out.Contains($link)) "signature check $code`: manual download link"
    Assert-Equal (Get-TempLeft $sb) 0 "signature check $code`: file removed"
}
$sb = New-MsiSandbox
$r = Invoke-Install $sb @{ FAKE_SIGNATURE_EXIT='1' } '--classic' "`r`nx"
Assert-Equal $r.code 2 'classic, rejected: exit 2'
Assert-True ((Get-Log $sb) -notmatch '(?m)^msiexec ') 'classic, rejected: msiexec never runs'
Assert-True ($r.out.Contains($link) -and (Get-Steps $r) -eq '') 'classic, rejected: manual link, no markers'
Assert-Equal (Get-TempLeft $sb) 0 'classic, rejected: file removed'

# the rule of the bat itself, run by Windows PowerShell on harmless files
$sb = New-MsiSandbox
$r = Invoke-Install $sb @{ FAKE_SIGNATURE='real' }
Test-Gui $r 'fail' 'unsigned file'
Assert-True ((Get-Log $sb) -notmatch '(?m)^msiexec ') 'unsigned file: msiexec never runs'
$sb = New-MsiSandbox
$r = Invoke-Install $sb @{ FAKE_SIGNATURE='real' } '--classic' "`r`nx"
Assert-True ($r.code -eq 2 -and (Get-Log $sb) -notmatch '(?m)^msiexec ') 'classic, unsigned file: not run'

# a valid signature of another publisher: a copy of a Windows program
$other = Join-Path (New-TempRoot) 'other.msi'
Copy-Item -LiteralPath "$env:SystemRoot\System32\cmd.exe" -Destination $other
$signature = Get-AuthenticodeSignature -LiteralPath $other
$subject = $signature.SignerCertificate.Subject
Assert-True ($signature.Status -eq 'Valid' -and $subject -notlike '*GitHub*') 'other publisher: the test file is validly signed'
$sb = New-MsiSandbox
$r = Invoke-Install $sb @{ FAKE_SIGNATURE='real'; FAKE_MSI_FILE=$other }
Test-Gui $r 'fail' 'other publisher'
Assert-True ((Get-Log $sb) -notmatch '(?m)^msiexec ') 'other publisher: msiexec never runs'

# control: with that publisher as the expected name the same file passes, also when a module of the
# same name on PSModulePath is broken (PowerShell 7 leaves such a path behind)
$sb = New-MsiSandbox
$bat = Join-Path $sb.Kit 'INSTALL.bat'
$text = [IO.File]::ReadAllText($bat)
$expected = [regex]::Match($text, '\$want=(.+? -f \$q);')
Assert-True $expected.Success 'control: found the expected signer in the bat'
if ($expected.Success) {
    $text = $text.Replace($expected.Groups[1].Value, "'$subject'")
    [IO.File]::WriteAllText($bat, $text, (New-Object Text.UTF8Encoding($false)))
}
$modules = Join-Path $sb.Root 'modules'
New-Item -ItemType Directory -Path "$modules\Microsoft.PowerShell.Security" | Out-Null
[IO.File]::WriteAllText("$modules\Microsoft.PowerShell.Security\Microsoft.PowerShell.Security.psm1", "function Get-AuthenticodeSignature { throw 'broken' }`r`n")
$r = Invoke-Install $sb @{ FAKE_SIGNATURE='real'; FAKE_MSI_FILE=$other; PSModulePath=$modules }
Test-Gui $r 'ok' 'control: expected signer'
Assert-True ((Get-Log $sb) -match '(?m)^msiexec ') 'control: msiexec runs'

# "!" in TEMP (from a user name) stays in the path
$sb = New-MsiSandbox
$bang = Join-Path $sb.Root 't!x!y'
New-Item -ItemType Directory -Path $bang | Out-Null
$r = Invoke-Install $sb @{ TEMP=$bang; TMP=$bang }
Test-Gui $r 'ok' "'!' in TEMP, msi"
Assert-True ((Get-MsiArg $sb).StartsWith("$bang\ghkit-msi-")) "'!' in TEMP: msiexec gets the whole path"
Assert-Equal (Get-TempLeft $sb 't!x!y') 0 "'!' in TEMP: nothing left"
$sb = New-InstallSandbox
Copy-Fake $sb (Get-ScoopGh $sb)
Remove-Fake $sb 'gh.exe'
Add-Scoop $sb 'echo gh: latest version'
$bang = Join-Path $sb.Root 't!x!y'
New-Item -ItemType Directory -Path $bang | Out-Null
$r = Invoke-Install $sb @{ TEMP=$bang; TMP=$bang }
Test-Gui $r 'ok' "'!' in TEMP, scoop"
Assert-True ($r.out.Contains('gh: latest version')) "'!' in TEMP, scoop: output shown"
Assert-Equal (Get-TempLeft $sb 't!x!y') 0 "'!' in TEMP, scoop: no file left"

# TEMP that cannot be written: scoop never ran, so this is not a success
$sb = New-InstallSandbox
Copy-Fake $sb (Get-ScoopGh $sb)
Remove-Fake $sb 'gh.exe'
Add-Scoop $sb
Test-Gui (Invoke-Install $sb @{ TEMP="$($sb.Root)\missing"; TMP="$($sb.Root)\missing" }) 'fail' 'TEMP not writable, scoop'

# the download does not crawl behind a progress bar or wait for ever
$download = @([IO.File]::ReadAllLines((Join-Path $KitRoot 'INSTALL.bat')) | Where-Object { $_ -match '-OutFile' })
Assert-Equal $download.Count 1 'one download command'
Assert-True ($download[0] -match "\`$ProgressPreference='SilentlyContinue'") 'download: no progress bar'
Assert-Equal ([regex]::Matches($download[0], '-TimeoutSec \d+').Count) 2 'download: both requests time out'

# no branch of the gui part asks, pauses or opens anything
$source = [IO.File]::ReadAllText((Join-Path $KitRoot 'INSTALL.bat'))
$from = $source.IndexOf("`r`n:GUI_INSTALL`r`n")
Assert-True ($from -ge 0 -and $source.Substring($from) -notmatch '(?m)^\s*(pause|set /p|start)\b') 'gui part has no pause, set /p or start'

# --classic is the interactive installer as before
$sb = New-InstallSandbox
$r = Invoke-Install $sb @{} '--classic' "`r`nx"
Assert-Equal $r.code 0 'classic, present: exit ok'
Assert-True ($r.out.Contains('[y/N]') -and (Get-Log $sb) -notmatch 'winget (install|upgrade)') 'classic, present: asks, default keeps gh'
Assert-Equal (Get-Steps $r) '' 'classic prints no markers'

$sb = New-MsiSandbox
$r = Invoke-Install $sb @{} '--classic' "`r`nn`r`nx"
Assert-Equal $r.code 0 'classic msi: exit ok'
Assert-True ($r.out.Contains('[Y/n]') -and (Get-Log $sb) -match '(?m)^msiexec /i .* /passive\s*$') 'classic msi: asks, then installs'

$sb = New-MsiSandbox
$r = Invoke-Install $sb @{ FAKE_DOWNLOAD_FAIL='1' } '--classic' "`r`nx"
Assert-Equal $r.code 2 'classic download fails: exit 2'
Assert-True ($r.out.Contains('##OPENED') -and (Get-Log $sb) -notmatch '(?m)^msiexec ') 'classic download fails: opens the download page'
