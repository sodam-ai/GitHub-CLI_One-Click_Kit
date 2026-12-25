# UNINSTALL.bat: what it backs up, what it deletes and what it reports. ASCII only.

$two = 'github.com|alice|success;github.com|bob|error'

function Get-Log($sb) { [IO.File]::ReadAllText($sb.FakeLog) }
function Get-Backup($sb, $filter) { Get-ChildItem -LiteralPath "$($sb.Kit)\gh-config-backup" -Recurse -Filter $filter -ErrorAction SilentlyContinue }
function Get-Steps($r) { @($r.out -split "`r?`n" | Where-Object { $_ -like '##STEP:*' } | ForEach-Object { $_.Substring(7).Trim() }) -join ' ' }
function Add-File($path, $text) {
    New-Item -ItemType Directory -Path (Split-Path $path) -Force | Out-Null
    [IO.File]::WriteAllText($path, $text)
}

# the sandbox guard stops a bat before it runs (probe.bat only writes a marker)
$sb = New-Sandbox
[IO.File]::WriteAllText((Join-Path $sb.Kit 'probe.bat'), "@echo off`r`necho x>ran.txt`r`n")
$decoy = Join-Path $sb.Root 'decoy'
Add-File "$decoy\gh.exe" 'decoy'
$unsafe = @(
    @{ PATH = "$decoy;$($sb.Bin);$env:SystemRoot\System32" },
    @{ APPDATA = $env:APPDATA },
    @{ USERPROFILE = $env:USERPROFILE },
    @{ ProgramW6432 = $env:ProgramW6432 },
    @{ 'ProgramFiles(x86)' = ${env:ProgramFiles(x86)} }
)
foreach ($envTable in $unsafe) {
    $blocked = $false
    try { Invoke-Bat $sb 'probe.bat' '' $envTable '' | Out-Null } catch { $blocked = "$_" -like '*SANDBOX GUARD*' }
    Assert-True ($blocked -and -not (Test-Path -LiteralPath "$($sb.Kit)\ran.txt")) "guard blocks unsafe $($envTable.Keys)"
}

# backup finds the real Windows location and removal is gated
$sb = New-Sandbox
$cfg = Join-Path $sb.AppData 'GitHub CLI'
$r = Invoke-Bat $sb 'UNINSTALL.bat' '--gui YES backup' @{ FAKE_ACCOUNTS=$two } ''
Assert-Equal $r.code 0 'exit ok'
Assert-True (Get-Backup $sb 'config.yml') 'settings backed up'
Assert-True (-not (Get-Backup $sb 'hosts.yml')) 'hosts.yml is not backed up'
Assert-True (-not (Test-Path -LiteralPath $cfg)) 'config deleted'
$log = Get-Log $sb
Assert-True ($log -match 'auth logout -h github.com -u alice') 'logout alice'
Assert-True ($log -match 'auth logout -h github.com -u bob') 'logout bob'
Assert-Equal (Get-Steps $r) 'backup:ok logout:ok remove:ok delete:ok' 'step markers'
Assert-True ($r.out.Contains($KO.UninstallDone)) 'says done'
Assert-True (-not $r.out.Contains('. . .')) 'gui never pauses'
Assert-True (-not $r.out.Contains('gho_fake')) 'gui prints no token line'

# removal fails -> settings stay
$sb = New-Sandbox
$r = Invoke-Bat $sb 'UNINSTALL.bat' '--gui YES backup' @{ FAKE_WINGET_FAIL='1' } ''
Assert-Equal $r.code 5 'gh still present'
Assert-True (Test-Path -LiteralPath (Join-Path $sb.AppData 'GitHub CLI')) 'config kept'
Assert-Equal (Get-Steps $r) 'backup:ok logout:skip remove:fail delete:skip' 'steps when removal fails'
Assert-True (-not $r.out.Contains($KO.UninstallDone)) 'never says done while gh remains'

# gh left in a fallback folder also counts as still installed
$sb = New-Sandbox
New-Item -ItemType Directory "$($sb.Root)\pf\GitHub CLI" | Out-Null
Copy-Item -LiteralPath "$($sb.Bin)\gh.exe" -Destination "$($sb.Root)\pf\GitHub CLI"
$r = Invoke-Bat $sb 'UNINSTALL.bat' '--gui YES backup' @{} ''
Assert-Equal $r.code 5 'fallback gh still present'
Assert-True (Test-Path -LiteralPath (Join-Path $sb.AppData 'GitHub CLI')) 'config kept (fallback gh)'

# winget fails, scoop removes it
$sb = New-Sandbox
[IO.File]::WriteAllText("$($sb.Bin)\scoop.cmd", "@ren `"%~dp0gh.exe`" gh.exe.removed`r`n")
$r = Invoke-Bat $sb 'UNINSTALL.bat' '--gui YES backup' @{ FAKE_WINGET_FAIL='1' } ''
Assert-Equal $r.code 0 'scoop fallback removes gh'

# backup fails -> nothing removed (a FILE blocks the backup folder)
$sb = New-Sandbox
Set-Content -LiteralPath "$($sb.Kit)\gh-config-backup" 'x'
$r = Invoke-Bat $sb 'UNINSTALL.bat' '--gui YES backup' @{ FAKE_ACCOUNTS=$two } ''
Assert-Equal $r.code 4 'backup failed'
Assert-True (Test-Path -LiteralPath "$($sb.Bin)\gh.exe") 'gh not removed'
Assert-True (Test-Path -LiteralPath (Join-Path $sb.AppData 'GitHub CLI')) 'config kept when backup fails'
Assert-True (-not ((Get-Log $sb) -match 'auth logout')) 'no logout when backup fails'
Assert-Equal (Get-Steps $r) 'backup:fail' 'steps when backup fails'

# robocopy itself fails: 8 and up, or a negative code from a crash -> nothing is removed
foreach ($code in '16', '8', '-1073741502') {
    $sb = New-Sandbox
    Copy-Item -LiteralPath "$($sb.Bin)\gh.exe" -Destination "$($sb.Bin)\robocopy.exe"
    $r = Invoke-Bat $sb 'UNINSTALL.bat' '--gui YES backup' @{ FAKE_ACCOUNTS=$two; FAKE_ROBOCOPY_EXIT=$code } ''
    Assert-True ((Get-Log $sb) -match '(?m)^robocopy ') "robocopy $code`: the failing copy ran"
    Assert-Equal $r.code 4 "robocopy $code`: exit 4"
    Assert-Equal (Get-Steps $r) 'backup:fail' "robocopy $code`: backup:fail only"
    Assert-True (-not ((Get-Log $sb) -match 'auth logout|winget uninstall')) "robocopy $code`: no logout, no removal"
    Assert-True ((Test-Path -LiteralPath "$($sb.Bin)\gh.exe") -and (Test-Path -LiteralPath "$($sb.AppData)\GitHub CLI\hosts.yml")) "robocopy $code`: nothing deleted"
}

# wrong confirm -> nothing happens
$sb = New-Sandbox
$r = Invoke-Bat $sb 'UNINSTALL.bat' '--gui NO backup' @{ FAKE_ACCOUNTS=$two } ''
Assert-Equal $r.code 2 'not confirmed'
Assert-True (Test-Path -LiteralPath "$($sb.Bin)\gh.exe") 'gh kept when not confirmed'
Assert-True (Test-Path -LiteralPath (Join-Path $sb.AppData 'GitHub CLI')) 'config kept when not confirmed'
Assert-True (-not ((Get-Log $sb) -match 'auth logout|winget uninstall')) 'nothing called when not confirmed'
Assert-True (-not (Test-Path -LiteralPath "$($sb.Kit)\gh-config-backup")) 'no backup when not confirmed'

# gh not installed
$sb = New-Sandbox
Remove-Item -LiteralPath "$($sb.Bin)\gh.exe"
$r = Invoke-Bat $sb 'UNINSTALL.bat' '--gui YES backup' @{} ''
Assert-Equal $r.code 3 'gh not installed'
Assert-True (Test-Path -LiteralPath (Join-Path $sb.AppData 'GitHub CLI')) 'config kept when gh missing'

# nobackup, lowercase yes
$sb = New-Sandbox
$r = Invoke-Bat $sb 'UNINSTALL.bat' '--gui yes nobackup' @{} ''
Assert-Equal $r.code 0 'lowercase yes accepted'
Assert-True (-not (Test-Path -LiteralPath "$($sb.Kit)\gh-config-backup")) 'nobackup makes no backup'
Assert-Equal (Get-Steps $r) 'backup:skip logout:skip remove:ok delete:ok' 'steps without backup'

# exactly the five fixed folders go, their neighbours stay
$sb = New-Sandbox
$five = @(
    "$($sb.AppData)\GitHub CLI", "$($sb.Home)\.config\gh", "$($sb.LocalAppData)\GitHub CLI",
    "$($sb.Home)\.local\share\gh", "$($sb.Home)\.local\state\gh"
)
$keep = @(
    "$($sb.AppData)\other\a.txt", "$($sb.Home)\.config\other\a.txt", "$($sb.LocalAppData)\other\a.txt",
    "$($sb.Home)\.local\share\other\a.txt", "$($sb.Home)\.local\state\other\a.txt"
)
foreach ($d in $five) { Add-File "$d\f.txt" 'gh' }
foreach ($f in $keep) { Add-File $f 'mine' }
$r = Invoke-Bat $sb 'UNINSTALL.bat' '--gui YES backup' @{} ''
Assert-Equal @($five | Where-Object { Test-Path -LiteralPath $_ }).Count 0 'five folders deleted'
Assert-Equal @($keep | Where-Object { Test-Path -LiteralPath $_ }).Count 5 'neighbours untouched'

# custom GH_CONFIG_DIR (trailing backslash) and XDG_CONFIG_HOME are backed up, never deleted
$sb = New-Sandbox
$custom = Join-Path $sb.Root 'mycfg'
$xdg = Join-Path $sb.Root 'xdg'
Add-File "$custom\keep.txt" 'mine'
Add-File "$xdg\gh\xdg.txt" 'mine'
$r = Invoke-Bat $sb 'UNINSTALL.bat' '--gui YES backup' @{ GH_CONFIG_DIR="$custom\"; XDG_CONFIG_HOME=$xdg } ''
Assert-Equal $r.code 0 'custom dirs: exit ok'
Assert-True (Test-Path -LiteralPath "$custom\keep.txt") 'custom dir untouched'
Assert-True (Test-Path -LiteralPath "$xdg\gh\xdg.txt") 'xdg dir untouched'
Assert-True (Get-Backup $sb 'keep.txt') 'custom dir backed up'
Assert-True (Get-Backup $sb 'xdg.txt') 'xdg dir backed up'
Assert-True ($r.out.Contains($custom)) 'custom dir location reported'

# one account cannot log out -> say so, keep going
$sb = New-Sandbox
$r = Invoke-Bat $sb 'UNINSTALL.bat' '--gui YES backup' @{ FAKE_ACCOUNTS=$two; FAKE_LOGOUT_FAIL='1' } ''
Assert-Equal $r.code 0 'logout failure does not stop removal'
Assert-Equal (Get-Steps $r) 'backup:ok logout:fail remove:ok delete:ok' 'logout failure reported'

# old gh without --json: one plain logout, judged by auth status
$sb = New-Sandbox
$r = Invoke-Bat $sb 'UNINSTALL.bat' '--gui YES backup' @{ FAKE_ACCOUNTS='github.com|alice|success'; FAKE_OLD_GH='1' } ''
Assert-Equal (Get-Steps $r) 'backup:ok logout:ok remove:ok delete:ok' 'old gh logs out'
Assert-True ((Get-Log $sb) -match '(?m)^gh auth logout\s*$') 'old gh plain logout'

$sb = New-Sandbox
$r = Invoke-Bat $sb 'UNINSTALL.bat' '--gui YES backup' @{ FAKE_ACCOUNTS='github.com|alice|success'; FAKE_OLD_GH='1'; FAKE_LOGOUT_FAIL='1' } ''
Assert-Equal (Get-Steps $r) 'backup:ok logout:fail remove:ok delete:ok' 'old gh still logged in is a failure'

# old gh cannot pick among several accounts without a prompt; an expired one must not look like success
$sb = New-Sandbox
$r = Invoke-Bat $sb 'UNINSTALL.bat' '--gui YES backup' @{ FAKE_ACCOUNTS=$two; FAKE_OLD_GH='1' } ''
Assert-Equal $r.code 0 'old gh, several accounts: removal goes on'
Assert-Equal (Get-Steps $r) 'backup:ok logout:fail remove:ok delete:ok' 'old gh, several accounts, one expired is a failure'

# old gh where the prompt logged one account out and an expired one is still stored
$sb = New-Sandbox
$r = Invoke-Bat $sb 'UNINSTALL.bat' '--gui YES backup' @{ FAKE_ACCOUNTS=$two; FAKE_OLD_GH='1'; FAKE_LOGOUT_PICKS='1' } ''
Assert-Equal (Get-Steps $r) 'backup:ok logout:fail remove:ok delete:ok' 'old gh, an expired account left behind is a failure'

# old gh with no stored account
$sb = New-Sandbox
$r = Invoke-Bat $sb 'UNINSTALL.bat' '--gui YES backup' @{ FAKE_OLD_GH='1' } ''
Assert-Equal (Get-Steps $r) 'backup:ok logout:skip remove:ok delete:ok' 'old gh, no account is skipped'

# a crashed gh (negative exit code) has not logged anyone out
$sb = New-Sandbox
$r = Invoke-Bat $sb 'UNINSTALL.bat' '--gui YES backup' @{ FAKE_ACCOUNTS=$two; FAKE_LOGOUT_EXIT='-1073741502' } ''
Assert-Equal (Get-Steps $r) 'backup:ok logout:fail remove:ok delete:ok' 'crashed logout is a failure'

$sb = New-Sandbox
$r = Invoke-Bat $sb 'UNINSTALL.bat' '--gui YES backup' @{ FAKE_ACCOUNTS='github.com|alice|success'; FAKE_OLD_GH='1'; FAKE_LOGOUT_EXIT='-1073741502' } ''
Assert-Equal (Get-Steps $r) 'backup:ok logout:fail remove:ok delete:ok' 'old gh: crashed logout is a failure'

# old gh: a crashed account check must not read as "no accounts"
$sb = New-Sandbox
Copy-Item -LiteralPath "$($sb.Bin)\gh.exe" -Destination "$($sb.Bin)\findstr.exe"
$r = Invoke-Bat $sb 'UNINSTALL.bat' '--gui YES backup' @{ FAKE_ACCOUNTS='github.com|alice|success'; FAKE_OLD_GH='1'; FAKE_FINDSTR_EXIT='-1073741502' } ''
Assert-Equal (Get-Steps $r) 'backup:ok logout:fail remove:ok delete:ok' 'old gh: crashed account check is a failure'

# "!" in the kit path must not move the token backup somewhere else
foreach ($name in 'wow! kit', 'a!b!c (1) & t') {
    $sb = New-Sandbox
    $bang = $sb.PSObject.Copy()
    $bang.Kit = Join-Path $sb.Root $name
    Copy-Kit $bang.Kit
    $r = Invoke-Bat $bang 'UNINSTALL.bat' '--gui YES backup' @{} ''
    Assert-Equal $r.code 0 "kit '$name': exit ok"
    Assert-True (Get-Backup $bang 'config.yml') "kit '$name': backup inside the kit"
    $backups = @(Get-ChildItem -LiteralPath $sb.Root -Recurse -Directory -Filter 'gh-config-backup')
    Assert-True ($backups.Count -eq 1 -and $backups[0].Parent.FullName -eq $bang.Kit) "kit '$name': no stray backup folder"
}

# "!" in the profile path: gh left in the scoop folder is still found
$sb = New-Sandbox
$userDir = Join-Path $sb.Root 'ho!me'
New-Item -ItemType Directory "$userDir\scoop\apps\gh\current\bin" | Out-Null
Copy-Item -LiteralPath "$($sb.Bin)\gh.exe" -Destination "$userDir\scoop\apps\gh\current\bin"
$r = Invoke-Bat $sb 'UNINSTALL.bat' '--gui YES backup' @{ USERPROFILE=$userDir } ''
Assert-Equal $r.code 5 "'!' in USERPROFILE: fallback gh still present"
Assert-True (Test-Path -LiteralPath (Join-Path $sb.AppData 'GitHub CLI')) "'!' in USERPROFILE: config kept"

# classic path still asks and accepts typed answers: backup y, confirm YES
$sb = New-Sandbox
$r = Invoke-Bat $sb 'UNINSTALL.bat' '--classic' @{} "y`r`nYES`r`n"
Assert-True (-not (Test-Path -LiteralPath (Join-Path $sb.AppData 'GitHub CLI'))) 'classic removes'
Assert-True (Get-Backup $sb 'config.yml') 'classic backup'
Assert-True (-not (Get-Backup $sb 'hosts.yml')) 'classic backup: no hosts.yml'
Assert-True (-not $r.out.Contains('##STEP')) 'classic prints no markers'

# classic without YES changes nothing
$sb = New-Sandbox
$r = Invoke-Bat $sb 'UNINSTALL.bat' '' @{} "n`r`nno`r`n"
Assert-Equal $r.code 0 'classic cancel exit'
Assert-True (Test-Path -LiteralPath (Join-Path $sb.AppData 'GitHub CLI')) 'classic cancel keeps config'
Assert-True (Test-Path -LiteralPath "$($sb.Bin)\gh.exe") 'classic cancel keeps gh'

# unset variables never turn into folders at a drive root.
# The kit runs from a temporary subst drive, so "the drive root" is a sandbox folder.
$sb = New-Sandbox
$drive = [char[]](90..71) | Where-Object { -not (Test-Path "$($_):\") } | Select-Object -First 1
$fakeRoot = Join-Path $sb.Root 'drive'
Copy-Kit (Join-Path $fakeRoot 'kit')
$canaries = 'GitHub CLI\c.txt', '.config\gh\c.txt', '.local\share\gh\c.txt', '.local\state\gh\c.txt'
foreach ($c in $canaries) { Add-File (Join-Path $fakeRoot $c) 'canary' }
& "$env:SystemRoot\System32\subst.exe" "$($drive):" $fakeRoot
try {
    $onDrive = $sb.PSObject.Copy()
    $onDrive.Kit = "$($drive):\kit"
    $r = Invoke-Bat $onDrive 'UNINSTALL.bat' '--gui YES nobackup' @{ APPDATA=$null; LOCALAPPDATA=$null; USERPROFILE=$null } "n`r`nYES`r`n"
    Assert-Equal $r.code 0 'unset variables: exit ok'
    Assert-Equal @($canaries | Where-Object { Test-Path -LiteralPath (Join-Path $fakeRoot $_) }).Count 4 'nothing deleted at the drive root'
}
finally {
    & "$env:SystemRoot\System32\subst.exe" "$($drive):" /d
}

# hosts.yml can hold the login token: no backed-up folder passes it on, whatever its depth or case
$noLogin = Get-Text 0xB85C,0xADF8,0xC778,0x0020,0xC815,0xBCF4,0xB294,0x0020,0xBC31,0xC5C5,0xD558,0xC9C0,0x0020,0xC54A,0xC2B5,0xB2C8,0xB2E4
$tokenWord = Get-Text 0xD1A0,0xD070
foreach ($mode in @(@('--gui YES backup', ''), @('--classic', 'y'))) {
    $argString, $typed = $mode
    $sb = New-Sandbox
    $folders = @(
        (Join-Path $sb.Root 'own'), (Join-Path $sb.Root 'xdg\gh'),
        (Join-Path $sb.AppData 'GitHub CLI'), (Join-Path $sb.Home '.config\gh'))
    foreach ($folder in $folders) {
        Add-File "$folder\hosts.yml" 'oauth_token: FAKE-SECRET-TOKEN'
        Add-File "$folder\config.yml" 'git_protocol: https'
        Add-File "$folder\deeper\HOSTS.YML" 'oauth_token: FAKE-SECRET-TOKEN'
    }
    $r = Invoke-Bat $sb 'UNINSTALL.bat' $argString @{ GH_CONFIG_DIR="$($sb.Root)\own"; XDG_CONFIG_HOME="$($sb.Root)\xdg" } $typed
    Assert-Equal $r.code 0 "$argString, four folders: exit ok"
    Assert-Equal @(Get-Backup $sb 'config.yml').Count 4 "$argString, four folders: each is backed up"
    Assert-Equal @(Get-Backup $sb 'hosts.yml').Count 0 "$argString, four folders: no hosts.yml"
    $leaked = @(Get-ChildItem -LiteralPath "$($sb.Kit)\gh-config-backup" -Recurse -File -Force | Select-String -SimpleMatch 'FAKE-SECRET-TOKEN')
    Assert-Equal $leaked.Count 0 "$argString, four folders: the token is nowhere in the backup"
    Assert-True ($r.out.Contains($noLogin) -and -not $r.out.Contains($tokenWord)) "$argString`: says the login is not backed up"
}

# nothing but hosts.yml: not a failed backup, and the removal goes on
$sb = New-Sandbox
Remove-Item -LiteralPath (Join-Path $sb.AppData 'GitHub CLI\config.yml')
$r = Invoke-Bat $sb 'UNINSTALL.bat' '--gui YES backup' @{} ''
Assert-Equal $r.code 0 'only hosts.yml: exit ok'
Assert-Equal (Get-Steps $r) 'backup:ok logout:skip remove:ok delete:ok' 'only hosts.yml: backup is not a failure'
Assert-True (-not (Get-Backup $sb 'hosts.yml')) 'only hosts.yml: not copied'

# ---- nothing here can remove gh: stop before anything is logged out or deleted ------------
# No winget and no scoop (an .msi install on such a PC), or an .msi copy with only scoop beside it.
foreach ($case in 'nothing', 'msi copy, scoop only') {
    $sb = New-Sandbox
    Remove-Item -LiteralPath "$($sb.Bin)\winget.exe"
    if ($case -ne 'nothing') {
        [IO.File]::WriteAllText("$($sb.Bin)\scoop.cmd", "@echo scoop called>>`"$($sb.FakeLog)`"`r`n")
        $pf = Join-Path $sb.Root 'pf\GitHub CLI'
        New-Item -ItemType Directory -Path $pf -Force | Out-Null
        Copy-Item -LiteralPath "$($sb.Bin)\gh.exe" -Destination $pf
    }
    $r = Invoke-Bat $sb 'UNINSTALL.bat' '--gui YES backup' @{ FAKE_ACCOUNTS=$two } ''
    Assert-Equal $r.code 5 "no remover ($case): exit 5"
    Assert-Equal (Get-Steps $r) 'remove:fail delete:skip' "no remover ($case): step markers"
    $log = if (Test-Path -LiteralPath $sb.FakeLog) { Get-Log $sb } else { '' }
    Assert-True (-not ($log -match 'auth logout|scoop called')) "no remover ($case): nothing is logged out or removed"
    Assert-True (Test-Path -LiteralPath (Join-Path $sb.AppData 'GitHub CLI')) "no remover ($case): settings kept"
}

# winget installed, but its folder is missing from PATH (seen on a real PC): it is still used
$sb = New-Sandbox
$apps = Join-Path $sb.LocalAppData 'Microsoft\WindowsApps'
New-Item -ItemType Directory -Path $apps -Force | Out-Null
Move-Item -LiteralPath "$($sb.Bin)\winget.exe" -Destination $apps
$r = Invoke-Bat $sb 'UNINSTALL.bat' '--gui YES backup' @{ FAKE_ACCOUNTS=$two } ''
Assert-True ((Get-Log $sb) -match 'winget uninstall') 'winget outside PATH is found and used'

# the black window lists the logins also when one of them is broken (gh prints that to stderr)
$sb = New-Sandbox
$r = Invoke-Bat $sb 'UNINSTALL.bat' '--classic' @{ FAKE_ACCOUNTS=$two } 'n'
Assert-True ($r.out.Contains('account alice') -and $r.out.Contains('account bob')) 'login status is shown before removing'
