# RUN.bat: login state from the active account and the --menu shortcut. ASCII only.
# Typed input: "pause" eats exactly one byte of redirected stdin, hence the "x" after each one.

$stale = 'github.com|alice|success;github.com|bob|error'
$healthy = 'github.com|alice|success;github.com|carol|success'
$activeBad = 'github.com|bob|error;github.com|alice|success'
$notice = Get-Text 0xBD80,0xD130,0x0020,0x0031,0x0037
$alreadyIn = Get-Text 0xC774,0xBBF8,0x0020,0xB85C,0xADF8,0xC778

# Like Invoke-Bat, but keeps stderr apart: any cmd error message lands there, in any language.
function Invoke-Run($sb, [string]$argString, [hashtable]$envTable, [string]$stdinText) {
    $errFile = Join-Path $sb.Root 'err.txt'
    Use-Sandbox $sb $envTable {
        $bat = Join-Path $sb.Kit 'RUN.bat'
        $res = Start-SandboxCmd $sb "(call `"$bat`" $argString 2>`"$errFile`")" $stdinText
        $res | Add-Member NoteProperty err ([IO.File]::ReadAllText($errFile)) -PassThru
    }
}

# What was printed before the first main menu (item [17] appears only there).
function Get-Head($r) { ($r.out -split '\[17\]', 2)[0] }

$sb = New-Sandbox

# header state
# test_bat_lines.ps1 checks that no screen causes a cmd error; the checks below compare with this run.
$plain = Invoke-Run $sb '' @{ FAKE_ACCOUNTS=$healthy } "0`r`n"
$mainErr = $plain.err
Assert-True ($plain.out.Contains($KO.LoggedIn)) 'healthy accounts are logged in'
Assert-True (-not $plain.out.Contains($KO.StaleWarn)) 'no stale warning when healthy'

$r = Invoke-Run $sb '--classic' @{ FAKE_ACCOUNTS=$stale } "0`r`n"
Assert-True ($r.out.Contains($KO.LoggedIn)) 'stale account does not hide login'
Assert-True ($r.out.Contains($KO.StaleWarn)) 'stale warning'
Assert-Equal $r.err $mainErr 'the warning line adds no cmd error'

$r = Invoke-Run $sb '--classic' @{} "0`r`n"
Assert-True ($r.out.Contains($KO.LoggedOut)) 'no account is logged out'
Assert-True (-not $r.out.Contains($KO.StaleWarn)) 'no stale warning when logged out'

$r = Invoke-Run $sb '--classic' @{ FAKE_ACCOUNTS=$activeBad } "0`r`n"
Assert-True ($r.out.Contains($KO.LoggedOut)) 'expired active account is logged out'

$r = Invoke-Run $sb '--classic' @{ FAKE_ACCOUNTS=$stale; FAKE_OLD_GH='1' } "0`r`n"
Assert-True ($r.out.Contains($KO.LoggedOut)) 'old gh falls back to plain status'
$r = Invoke-Run $sb '--classic' @{ FAKE_ACCOUNTS=$healthy; FAKE_OLD_GH='1' } "0`r`n"
Assert-True ($r.out.Contains($KO.LoggedIn)) 'old gh with a healthy login is logged in'

# troubleshooting, saved log and easy start use the same judgement
$r = Invoke-Run $sb '--menu 16' @{ FAKE_ACCOUNTS=$stale } "y`r`nx0`r`n"
$head = Get-Head $r
Assert-True ($head.Contains($KO.StaleWarn)) 'troubleshooting explains the expired account'
Assert-True (-not $head.Contains($KO.LoggedOut)) 'troubleshooting does not say logged out'
$logFile = Join-Path $sb.Kit 'gh-help-log.txt'
$logText = if (Test-Path -LiteralPath $logFile) { [IO.File]::ReadAllText($logFile) } else { '' }
Assert-True ($logText.Contains($KO.LoggedIn)) 'saved log records the login state'
Assert-True ($logText.Contains($KO.StaleWarn)) 'saved log records the expired account'

$r = Invoke-Run $sb '--menu 17' @{ FAKE_ACCOUNTS=$stale } "3`r`nx0`r`n"
Assert-True ((Get-Head $r).Contains($alreadyIn)) 'easy start sees the login despite a stale account'

# logging one account out refreshes the state from what is left
$sb2 = New-Sandbox
$r = Invoke-Run $sb2 '--menu 1' @{ FAKE_ACCOUNTS=$healthy; FAKE_LOGOUT_PICKS='1' } "5`r`nx0`r`n0`r`n"
$afterLogout = ($r.out -split '\[Auth\]')[-1]
Assert-True ([IO.File]::ReadAllText($sb2.FakeLog) -match 'auth logout') 'logout was asked of the fake'
Assert-True ($afterLogout.Contains($KO.LoggedIn)) 'still logged in after one of two logs out'
Assert-True (-not $afterLogout.Contains($KO.LoggedOut)) 'not shown as logged out'

# every auth action that can change the active account refreshes the header
# Returns the last auth menu and the main menu after it.
function Invoke-AuthAction([hashtable]$envTable, [string]$stdinText) {
    $box = New-Sandbox
    $res = Invoke-Run $box '--menu 1' $envTable $stdinText
    ($res.out -split '\[Auth\]')[-1]
}
$oneAccount = 'github.com|alice|success'

$after = Invoke-AuthAction @{ FAKE_ACCOUNTS=$oneAccount } "5`r`nx0`r`n0`r`n"
Assert-True ($after.Contains($KO.LoggedOut) -and -not $after.Contains($KO.LoggedIn)) 'logging the only account out shows logged out'

$after = Invoke-AuthAction @{ FAKE_LOGIN='ghe.example.com|carol|success' } "3`r`nghe.example.com`r`nx0`r`n0`r`n"
Assert-True ($after.Contains($KO.LoggedIn) -and -not $after.Contains($KO.LoggedOut)) 'enterprise login refreshes the header'

$after = Invoke-AuthAction @{ FAKE_ACCOUNTS=$activeBad } "7`r`nx0`r`n0`r`n"
Assert-True ($after.Contains($KO.LoggedIn) -and -not $after.Contains($KO.LoggedOut)) 'token refresh refreshes the header'

$after = Invoke-AuthAction @{ FAKE_ACCOUNTS=$stale } "8`r`nx0`r`n0`r`n"
Assert-True ($after.Contains($KO.LoggedOut) -and -not $after.Contains($KO.LoggedIn)) 'switching to an expired account shows logged out'

$after = Invoke-AuthAction @{ FAKE_ACCOUNTS=$activeBad } "8`r`nx0`r`n0`r`n"
Assert-True ($after.Contains($KO.LoggedIn) -and $after.Contains($KO.StaleWarn)) 'switching away from an expired account logs in and warns'

# --menu N lands on menu N without showing the main menu first, and behaves like typing N
$labels = 'AUTH_MENU','REPO_MENU','PR_MENU','ISSUE_MENU','GIST_MENU','RELEASE_MENU','WORKFLOW_MENU',
    'SSH_MENU','EXT_MENU','CONFIG_MENU','SEARCH_MENU','CODESPACE_MENU','API_MENU','VERSION_MENU',
    'DIRECT_CMD','DIAGNOSE','WIZARD'
$source = [IO.File]::ReadAllText((Join-Path $sb.Kit 'RUN.bat'), [Text.Encoding]::UTF8)
for ($n = 1; $n -le 17; $n++) {
    $label = $labels[$n - 1]
    $found = [regex]::Match($source, "(?m)^:$label\r?\ncls\r?\necho\.\r?\necho =+\r?\necho   (.+?)\r?$")
    $stdin = switch ($n) {
        15 { "back`r`n0`r`n" }
        16 { "n`r`nx0`r`n" }
        17 { "3`r`nx0`r`n" }
        default { "0`r`n0`r`n" }
    }
    # GH_REPO: menus 3, 4, 6 and 7 would otherwise ask for a repository first
    $envTable = @{ FAKE_ACCOUNTS=$healthy; GH_REPO='me/app' }
    $r = Invoke-Run $sb "--menu $n" $envTable $stdin
    $typed = Invoke-Run $sb '' $envTable "$n`r`n$stdin"
    # typing N prints the main menu once more than jumping does, nothing else differs
    $ok = $found.Success -and (Get-Head $r).Contains($found.Groups[1].Value) -and $r.code -eq 0 -and
        ($mainErr + $r.err) -ceq $typed.err
    Assert-True $ok "--menu $n opens $label, then back and exit"
}

# unknown or missing N: the normal main menu, no notice, no extra cmd error
foreach ($bad in '--menu', '--menu 0', '--menu 18', '--menu abc', '--menu 1x', '--menu ""') {
    $r = Invoke-Run $sb $bad @{ FAKE_ACCOUNTS=$healthy } "0`r`n"
    $ok = $r.code -eq 0 -and $r.err -ceq $mainErr -and $r.out.Contains('[17]') -and
        -not $r.out.Contains($notice) -and -not (Get-Head $r).Contains('[Auth]')
    Assert-True $ok "$bad shows the main menu"
}
