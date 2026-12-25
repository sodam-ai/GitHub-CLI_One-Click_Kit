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

# msiexec is a GUI program, which PowerShell does not wait for unless told to. So is its fake.
$guiFake = Join-Path (New-TempRoot) 'fake-gui.exe'
Add-Type -TypeDefinition ([IO.File]::ReadAllText($FakeSource)) -OutputAssembly $guiFake -OutputType WindowsApplication

# The harmless stand-in for the installer: validly signed, a copy of a Windows program.
$signed = Join-Path (New-TempRoot) 'signed.msi'
Copy-Item -LiteralPath "$env:SystemRoot\System32\cmd.exe" -Destination $signed
$signature = Get-AuthenticodeSignature -LiteralPath $signed
$subject = $signature.SignerCertificate.Subject

# The download and the installer must resolve to the fakes before any bat may run: for cmd, and for
# PowerShell, which is what starts msiexec.
function Assert-InstallersFaked($sb) {
    Use-Sandbox $sb @{} {
        $probes = @(
            "%SystemRoot%\System32\where.exe `$PATH:powershell",
            "%SystemRoot%\System32\where.exe `$PATH:msiexec",
            "%SystemRoot%\System32\WindowsPowerShell\v1.0\powershell.exe -NoProfile -NonInteractive -Command `"(Get-Command msiexec.exe -CommandType Application)[0].Source`"")
        foreach ($probe in $probes) {
            $r = Start-SandboxCmd $sb $probe ''
            $first = @($r.out -split "`r?`n" | Where-Object { $_ })[0]
            if (-not "$first".StartsWith($sb.Bin + '\', [StringComparison]::OrdinalIgnoreCase)) {
                throw "SANDBOX GUARD: resolves outside the sandbox: $first ($probe)"
            }
        }
    }
}

# Unless -ShippedSigner, the copy of the bat expects the publisher of the stand-in instead of GitHub,
# so that its own lock, check and install step run for real.
function New-InstallSandbox([switch]$ShippedSigner) {
    $box = New-Sandbox
    foreach ($n in 'net.exe', 'powershell.exe', 'ping.exe') { Copy-Fake $box (Join-Path $box.Bin $n) }
    Copy-Item -LiteralPath $guiFake -Destination (Join-Path $box.Bin 'msiexec.exe')
    New-Item -ItemType Directory -Path (Join-Path $box.Root 'temp') | Out-Null
    # Nothing may open (browser, RUN.bat): testlib already turned every "start" of the copy into a mark.
    $bat = Join-Path $box.Kit 'INSTALL.bat'
    $text = [IO.File]::ReadAllText($bat)
    if ($text -match '(?m)^\s*start\s') { throw 'SANDBOX GUARD: INSTALL.bat can still open something' }
    if (-not $ShippedSigner) {
        $want = [regex]::Match($text, '\$want=(.+? -f \$q);')
        if (-not $want.Success) { throw 'expected signer not found in INSTALL.bat' }
        $text = $text.Replace($want.Groups[1].Value, "'$subject'")
    }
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
    'copy "%~dp0powershell.exe" "%USERPROFILE%\scoop\apps\gh\current\bin\gh.exe" >nul'

function Invoke-Install($sb, [hashtable]$extra = @{}, [string]$argString = '--gui', [string]$typed = '') {
    # What the fake download delivers; FAKE_MSI_FILE=$null gives an unsigned dummy instead.
    $envTable = @{ TEMP = "$($sb.Root)\temp"; TMP = "$($sb.Root)\temp"; FAKE_MSI_FILE = $signed }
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

# the guards themselves. The command is harmless: were it forwarded, it would only set a string.
Assert-True ($signature.Status -eq 'Valid' -and $subject -notlike '*GitHub*') 'the stand-in is validly signed by another publisher'
$bytes = [IO.File]::ReadAllBytes($guiFake)
Assert-Equal ([BitConverter]::ToUInt16($bytes, [BitConverter]::ToInt32($bytes, 0x3C) + 92)) 2 'fake msiexec is a GUI program'
$sb = New-InstallSandbox
$ask = "`"$($sb.Bin)\powershell.exe`" -NoProfile -Command `"`$x='Get-AuthenticodeSignature & msiexec.exe '; exit 0`""
Assert-Equal (Use-Sandbox $sb @{} { Start-SandboxCmd $sb $ask '' }).code 0 'guard: forwards while msiexec is the fake'
Remove-Item -LiteralPath (Join-Path $sb.Bin 'msiexec.exe')
Assert-Equal (Use-Sandbox $sb @{} { Start-SandboxCmd $sb $ask '' }).code 97 'guard: not forwarded when PATH gives the real msiexec'
$blocked = $false
try { Assert-InstallersFaked $sb } catch { $blocked = "$_" -like '*SANDBOX GUARD*' }
Assert-True $blocked 'guard: no test runs when PATH gives the real msiexec'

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
function New-MsiSandbox([switch]$ShippedSigner) {
    $box = New-InstallSandbox -ShippedSigner:$ShippedSigner
    Remove-Item -LiteralPath (Join-Path $box.Bin 'gh.exe'), (Join-Path $box.Bin 'winget.exe')
    $box
}
function Get-MsiArg($sb) {
    $m = [regex]::Match((Get-Log $sb), '(?m)^msiexec /i (.+?) /passive')
    if ($m.Success) { $m.Groups[1].Value.Trim('"') } else { '' }
}
function Get-TempLeft($sb, [string]$dir = 'temp') { @(Get-ChildItem -LiteralPath (Join-Path $sb.Root $dir) -Recurse -Force).Count }
# What the fake msiexec could do to the package while it ran.
$locked = '(?m)^msiexec probe read=ok write=blocked rename=blocked folder=blocked delete=blocked\s*$'
$exitWord = Get-Text 0xC885,0xB8CC,0x0020,0xCF54,0xB4DC
$errorWord = Get-Text 0xC624,0xB958,0x0020,0xCF54,0xB4DC

$folders = foreach ($run in 1, 2) {
    $sb = New-MsiSandbox
    Test-Gui (Invoke-Install $sb) 'ok' "msi run $run"
    $log = Get-Log $sb
    Assert-True ($log -match '(?m)^msiexec /i .*ghkit-msi-\d+-\w+\.msi /passive /norestart') "msi run $run`: quiet install, no restart"
    Assert-True ($log -match $locked) "msi run $run`: the file cannot be changed while msiexec runs"
    Assert-True ($log -match '(?m)^msiexec done') "msi run $run`: msiexec was waited for"
    $msi = Get-MsiArg $sb
    Assert-Equal (Split-Path $msi) "$($sb.Root)\temp" "msi run $run`: downloaded into TEMP itself"
    Assert-True ((Split-Path $msi -Leaf) -match '^ghkit-msi-\d+-\w+\.msi$') "msi run $run`: a name of its own"
    Assert-True ($log -match '(?m)^msiexec ghkit folders=0\s*$') "msi run $run`: no folder of the kit in TEMP"
    Assert-Equal (Get-TempLeft $sb) 0 "msi run $run`: nothing left in TEMP"
    Split-Path $msi -Leaf
}
Assert-True ($folders[0] -ne $folders[1]) 'msi: the file name is new each run'

# the exit code of msiexec comes through
$sb = New-MsiSandbox
Test-Gui (Invoke-Install $sb @{ FAKE_MSIEXEC_EXIT='3010' }) 'ok' 'msi needs a restart'
foreach ($code in '1', '1602', '1603', '199999', '-1073741502') {
    $sb = New-MsiSandbox
    $r = Invoke-Install $sb @{ FAKE_MSIEXEC_EXIT=$code }
    Test-Gui $r 'fail' "msiexec $code"
    Assert-True ($r.out.Contains("$exitWord`: $code")) "msiexec $code`: the code is shown"
    Assert-Equal (Get-TempLeft $sb) 0 "msiexec $code`: nothing left in TEMP"
}
foreach ($code in '0', '3010', '1603') {
    $sb = New-MsiSandbox
    $r = Invoke-Install $sb @{ FAKE_MSIEXEC_EXIT=$code } '--classic' 'x'
    Assert-Equal $r.code $(if ($code -eq '1603') { 3 } else { 0 }) "classic msiexec $code`: exit code (a failed install is not done)"
    Assert-Equal $r.out.Contains($errorWord) ($code -eq '1603') "classic msiexec $code`: warns only about a failure"
    if ($code -eq '1603') { Assert-True ($r.out.Contains("$errorWord $code")) 'classic msiexec 1603: the code is shown' }
    Assert-True ((Get-Log $sb) -match $locked) "classic msiexec $code`: the file cannot be changed while it runs"
    Assert-Equal $r.out.Contains('##OPENED') ($code -ne '1603') "classic msiexec $code`: opens RUN.bat unless it failed"
}

# the installer fails but an older gh is there: the warning stays on screen, RUN.bat does not open
$sb = New-InstallSandbox
Copy-Fake $sb (Get-PfGh $sb)
Remove-Fake $sb 'gh.exe'
Remove-Fake $sb 'winget.exe'
$r = Invoke-Install $sb @{ FAKE_MSIEXEC_EXIT='1603' } '--classic' 'x'
$ghFound = '[' + (Get-Text 0xD655,0xC778,0xB428) + ']'
Assert-True ($r.out.Contains($ghFound)) 'classic msiexec 1603 over an old gh: the old gh is found'
Assert-True ($r.code -eq 0 -and $r.out.Contains("$errorWord 1603") -and $r.out -match '\. \. \.' -and -not $r.out.Contains('##OPENED')) 'classic msiexec 1603 over an old gh: waits'

$sb = New-MsiSandbox
[IO.File]::WriteAllText("$($sb.Root)\temp\gh_latest_amd64.msi", 'left from before')
Test-Gui (Invoke-Install $sb @{ FAKE_DOWNLOAD_FAIL='1' }) 'fail' 'download fails'
Assert-True ((Get-Log $sb) -notmatch '(?m)^msiexec ') 'download fails: no old installer runs'
Assert-True ((Get-TempLeft $sb) -eq 1 -and [IO.File]::ReadAllText("$($sb.Root)\temp\gh_latest_amd64.msi") -eq 'left from before') 'download fails: only the file of the kit is removed'

# the random name is taken: nothing of someone else is overwritten or removed
$link = 'https://github.com/cli/cli/releases/latest'
$arch = if ($env:PROCESSOR_ARCHITECTURE -eq 'ARM64') { 'arm64' } else { 'amd64' }
function New-FixedNameSandbox {
    $box = New-MsiSandbox
    $bat = Join-Path $box.Kit 'INSTALL.bat'
    $text = [IO.File]::ReadAllText($bat)
    if (-not $text.Contains('!RANDOM!!RANDOM!!RANDOM!')) { throw 'random name not found in INSTALL.bat' }
    [IO.File]::WriteAllText($bat, $text.Replace('!RANDOM!!RANDOM!!RANDOM!', 'fixed'), (New-Object Text.UTF8Encoding($false)))
    $box
}
$sb = New-FixedNameSandbox
Test-Gui (Invoke-Install $sb) 'ok' 'fixed name, free'
Assert-Equal (Get-MsiArg $sb) "$($sb.Root)\temp\ghkit-msi-fixed-$arch.msi" 'fixed name: the name the next cases take'
foreach ($taken in "ghkit-msi-fixed-$arch.msi", "ghkit-msi-fixed-$arch.msi.ran") {
    foreach ($mode in '--gui', '--classic') {
        $sb = New-FixedNameSandbox
        $file = "$($sb.Root)\temp\$taken"
        [IO.File]::WriteAllText($file, 'not from the kit')
        $r = Invoke-Install $sb @{} $mode $(if ($mode -eq '--gui') { '' } else { 'x' })
        Assert-Equal $r.code $(if ($mode -eq '--gui') { 3 } else { 2 }) "$mode, $taken taken: exit"
        Assert-True ((Test-Path -LiteralPath $file) -and [IO.File]::ReadAllText($file) -eq 'not from the kit') "$mode, $taken taken: left as it was"
        Assert-Equal (Get-TempLeft $sb) 1 "$mode, $taken taken: nothing added"
        Assert-True ((Get-Log $sb) -notmatch '-OutFile|(?m)^msiexec ') "$mode, $taken taken: no download, no msiexec"
    }
}

# a folder junction at the name of the download: refused, and the clean-up does not reach into it
$sb = New-MsiSandbox
$victim = Join-Path $sb.Root 'victim'
New-Item -ItemType Directory -Path $victim | Out-Null
[IO.File]::WriteAllText("$victim\keep.txt", 'keep')
$r = Invoke-Install $sb @{ FAKE_MSI_LINK=$victim }
Test-Gui $r 'fail' 'junction at the file name'
Assert-True ((Get-Log $sb) -notmatch '(?m)^msiexec ') 'junction at the file name: msiexec never runs'
Assert-True (Test-Path -LiteralPath "$victim\keep.txt") 'junction at the file name: the files behind it stay'

# a symbolic link at the name of the download, to a file that would pass the signature check
$sb = New-MsiSandbox
$real = Join-Path $sb.Root 'real.msi'
Copy-Item -LiteralPath $signed -Destination $real
cmd /c "mklink `"$($sb.Root)\probe.lnk`" `"$real`" >nul 2>&1"
if ($LASTEXITCODE -eq 0) {
    $r = Invoke-Install $sb @{ FAKE_MSI_LINK=$real }
    Test-Gui $r 'fail' 'link at the file name'
    Assert-True ((Get-Log $sb) -match 'CreateNew' -and (Get-Log $sb) -match 'Get-AuthenticodeSignature') 'link at the file name: the check step ran'
    Assert-True ((Get-Log $sb) -notmatch '(?m)^msiexec ') 'link at the file name: msiexec never runs'
    Assert-True ($r.out.Contains($link)) 'link at the file name: manual download link'
    Assert-True (Test-Path -LiteralPath $real) 'link at the file name: the target stays'
    Assert-Equal (Get-TempLeft $sb) 0 'link at the file name: the link is removed'
} else {
    Write-Host '  SKIP a symbolic link cannot be created without admin rights on this PC'
}


# gh that scoop did not install, no winget: the .msi, never "scoop update"
$sb = New-InstallSandbox
Remove-Fake $sb 'winget.exe'
Add-Scoop $sb
Test-Gui (Invoke-Install $sb) 'ok' 'msi gh without winget'
Assert-True ((Get-Log $sb) -match '(?m)^msiexec ' -and (Get-Log $sb) -notmatch '(?m)^scoop ') 'msi gh without winget: msi, not scoop'

# the shipped rule wants GitHub: a validly signed file of another publisher and an unsigned one are
# refused, msiexec never runs, and the manual link is shown
$link = 'https://github.com/cli/cli/releases/latest'
foreach ($case in @(@('other publisher', $signed), @('unsigned file', $null))) {
    $what, $file = $case
    $sb = New-MsiSandbox -ShippedSigner
    $r = Invoke-Install $sb @{ FAKE_MSI_FILE=$file }
    Test-Gui $r 'fail' $what
    Assert-True ((Get-Log $sb) -notmatch '(?m)^msiexec ') "$what`: msiexec never runs"
    Assert-True ($r.out.Contains($link)) "$what`: manual download link"
    Assert-Equal (Get-TempLeft $sb) 0 "$what`: file removed"

    $sb = New-MsiSandbox -ShippedSigner
    $r = Invoke-Install $sb @{ FAKE_MSI_FILE=$file } '--classic' 'x'
    Assert-Equal $r.code 2 "classic, $what`: exit 2"
    Assert-True ((Get-Log $sb) -notmatch '(?m)^msiexec ') "classic, $what`: msiexec never runs"
    Assert-True ($r.out.Contains($link) -and (Get-Steps $r) -eq '') "classic, $what`: manual link, no markers"
    Assert-Equal (Get-TempLeft $sb) 0 "classic, $what`: file removed"
}

# the check and install step dies before it can do anything: the same as a refused file, whatever
# the exit code looks like
foreach ($code in '1', '3010', '-1073741502') {
    $sb = New-MsiSandbox
    $r = Invoke-Install $sb @{ FAKE_POWERSHELL_EXIT=$code }
    Test-Gui $r 'fail' "PowerShell ends with $code"
    Assert-True ((Get-Log $sb) -notmatch '(?m)^msiexec ') "PowerShell ends with $code`: msiexec never runs"
    Assert-True ($r.out.Contains($link)) "PowerShell ends with $code`: manual download link"
    Assert-Equal (Get-TempLeft $sb) 0 "PowerShell ends with $code`: file removed"

    $sb = New-MsiSandbox
    $r = Invoke-Install $sb @{ FAKE_POWERSHELL_EXIT=$code } '--classic' 'x'
    Assert-Equal $r.code 2 "classic, PowerShell ends with $code`: exit 2"
    Assert-True ($r.out.Contains($link)) "classic, PowerShell ends with $code`: manual link"
}

# a broken module of the same name on PSModulePath (PowerShell 7 leaves such a path behind)
$sb = New-MsiSandbox
$modules = Join-Path $sb.Root 'modules'
New-Item -ItemType Directory -Path "$modules\Microsoft.PowerShell.Security" | Out-Null
[IO.File]::WriteAllText("$modules\Microsoft.PowerShell.Security\Microsoft.PowerShell.Security.psm1", "function Get-AuthenticodeSignature { throw 'broken' }`r`n")
Test-Gui (Invoke-Install $sb @{ PSModulePath=$modules }) 'ok' 'broken PSModulePath'

# "!" in TEMP (from a user name) stays in the path
$sb = New-MsiSandbox
$bang = Join-Path $sb.Root "t!x!y o'd (1) & z"
New-Item -ItemType Directory -Path $bang | Out-Null
$r = Invoke-Install $sb @{ TEMP=$bang; TMP=$bang }
Test-Gui $r 'ok' "'!' in TEMP, msi"
Assert-True ((Get-MsiArg $sb).StartsWith("$bang\ghkit-msi-")) "'!' in TEMP: msiexec gets the whole path"
Assert-True ((Get-Log $sb) -match $locked) "'!' in TEMP: locked too"
Assert-Equal (Get-TempLeft $sb "t!x!y o'd (1) & z") 0 "'!' in TEMP: nothing left"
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

# one line runs msiexec: the one that holds the file open from before the check, and it wants GitHub
$code = @([IO.File]::ReadAllLines((Join-Path $KitRoot 'INSTALL.bat')) | Where-Object { $_ -notmatch '^\s*REM' -and $_ -match 'msiexec' })
Assert-Equal $code.Count 1 'one line runs msiexec'
Assert-True ("$code" -match "Open\(\`$env:MSIPATH,'Open','Read','Read'\).*ReparsePoint.*Get-AuthenticodeSignature.*& msiexec\.exe .*\| Out-Null") 'msiexec runs under the read lock'
Assert-True ("$code".Contains("`$want='CN={0}GitHub, Inc.{0}, O={0}GitHub, Inc.{0}, L=San Francisco, S=California, C=US' -f `$q;")) 'the shipped signer is GitHub'

# "del" empties a folder it is given, also through a junction put there a moment ago: not used on our files
Assert-True ([IO.File]::ReadAllText((Join-Path $KitRoot 'INSTALL.bat')) -notmatch '(?m)^(?!\s*REM).*\b(del|erase|rmdir|rd)\b.*MSI(PATH|RAN|DIR)') 'clean-up: no del on the download'

# no branch of the gui part asks, pauses or opens anything
$source = [IO.File]::ReadAllText((Join-Path $KitRoot 'INSTALL.bat'))
$from = $source.IndexOf("`r`n:GUI_INSTALL`r`n")
Assert-True ($from -ge 0 -and $source.Substring($from) -notmatch '(?m)^\s*(pause|set /p|start|choice)\b') 'gui part has no pause, set /p, choice or start'

# --classic asks nothing on the way (the one-key update is in test_fewer_steps.ps1)
$sb = New-InstallSandbox
$r = Invoke-Install $sb @{} '--classic'
Assert-Equal $r.code 0 'classic, present: exit ok'
Assert-True ($r.out.Contains('##OPENED') -and (Get-Log $sb) -notmatch 'winget (install|upgrade)') 'classic, present: nothing typed keeps gh'
Assert-Equal (Get-Steps $r) '' 'classic prints no markers'

$sb = New-MsiSandbox
$r = Invoke-Install $sb @{} '--classic'
Assert-Equal $r.code 0 'classic msi: exit ok'
Assert-True ($r.out.Contains('##OPENED') -and $r.out -notmatch '\[Y/n\]' -and (Get-Log $sb) -match '(?m)^msiexec /i .* /passive\s*$') 'classic msi: installs without asking'

$sb = New-MsiSandbox
$r = Invoke-Install $sb @{ FAKE_DOWNLOAD_FAIL='1' } '--classic' 'x'
Assert-Equal $r.code 2 'classic download fails: exit 2'
Assert-True ($r.out.Contains('##OPENED') -and (Get-Log $sb) -notmatch '(?m)^msiexec ') 'classic download fails: opens the download page'

# winget installed, but its folder is missing from PATH (seen on a real PC): it is still used
$sb = New-Sandbox
$apps = Join-Path $sb.LocalAppData 'Microsoft\WindowsApps'
New-Item -ItemType Directory -Path $apps -Force | Out-Null
Move-Item -LiteralPath "$($sb.Bin)\winget.exe" -Destination $apps
$r = Invoke-Bat $sb 'INSTALL.bat' '--gui' @{} ''
Assert-True ([IO.File]::ReadAllText($sb.FakeLog) -match 'winget (install|upgrade)') 'INSTALL: winget outside PATH is found and used'

# the black window: a failed or empty install is never "done"
$doneText = Get-Text 0xC124,0xCE58,0x0020,0xC644,0xB8CC
foreach ($case in @(@{ FAKE_WINGET_EXIT='-1978335226' }, @{ FAKE_WINGET_EXIT='-2147023673' }, @{ FAKE_WINGET_NO_GH='1' })) {
    $sb = New-InstallSandbox
    Remove-Fake $sb 'gh.exe'
    $r = Invoke-Bat $sb 'INSTALL.bat' '--classic' $case "`r`n`r`n`r`n`r`n"
    $what = "classic install, $($case.Keys)=$($case.Values)"
    Assert-Equal $r.code 3 "$what`: exit code"
    Assert-True (-not $r.out.Contains($doneText)) "$what`: does not say done"
}
