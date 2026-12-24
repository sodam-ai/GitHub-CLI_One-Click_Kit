# RUN.bat: PR, issue, release and workflow work on a repository the user chooses. ASCII only.
# Typed input: "pause" eats exactly one byte of redirected stdin, hence the "x" after each one.
# Spare "0" lines at the end let a wrong flow reach the exit instead of looping on end of input.

$badFormat = Get-Text 0xD615,0xC2DD,0xC774,0x0020,0xC62C,0xBC14,0xB974
$end = "0`r`n0`r`n0`r`n"

# Like Invoke-Bat, but keeps stderr apart: any cmd error message lands there.
function Invoke-Repo($sb, [string]$argString, [hashtable]$envTable, [string]$stdinText) {
    $errFile = Join-Path $sb.Root 'err.txt'
    Use-Sandbox $sb $envTable {
        $bat = Join-Path $sb.Kit 'RUN.bat'
        $res = Start-SandboxCmd $sb "(call `"$bat`" $argString 2>`"$errFile`")" ($stdinText + $end)
        $res | Add-Member NoteProperty err ([IO.File]::ReadAllText($errFile)) -PassThru
    }
}

function Get-Log($sb) { [IO.File]::ReadAllText($sb.FakeLog) }

function New-Project($sb, [string]$name) {
    $dir = Join-Path $sb.Root $name
    New-Item -ItemType Directory -Path (Join-Path $dir '.git') -Force | Out-Null
    $dir
}

# typed repository reaches gh in all four menus
foreach ($case in @(@(3, 'pr list'), @(4, 'issue list'), @(6, 'release list'), @(7, 'run list'))) {
    $menu, $cmd = $case
    $sb = New-Sandbox
    $r = Invoke-Repo $sb "--menu $menu" @{} "me/app`r`n1`r`nx0`r`n"
    Assert-True ((Get-Log $sb) -match "\[me/app\] $cmd") "menu $menu uses the typed repo"
    Assert-Equal $r.err '' "menu $menu`: no cmd error"

    $sb = New-Sandbox
    $r = Invoke-Repo $sb "--menu $menu" @{} "`r`n"
    Assert-True ((Get-Log $sb) -notmatch $cmd) "menu $menu`: blank never falls back to the kit repo"
    Assert-True ($r.out.Contains('[17]') -and -not $r.out.Contains($badFormat)) "menu $menu`: blank returns to the main menu"

    $sb = New-Sandbox
    $r = Invoke-Repo $sb "--menu $menu" @{ GH_REPO='me/app' } "1`r`nx0`r`n"
    Assert-True ((Get-Log $sb) -match "\[me/app\] $cmd") "menu $menu`: preset repo is not asked again"

    # [R] changes it
    $sb = New-Sandbox
    $r = Invoke-Repo $sb "--menu $menu" @{ GH_REPO='me/app' } "R`r`nme/two`r`n1`r`nx0`r`n"
    Assert-True ((Get-Log $sb) -match "\[me/two\] $cmd") "menu $menu`: [R] changes the repo"
    Assert-Equal $r.err '' "menu $menu [R]: no cmd error"
}

# asked once per session; the choice carries to the other menus
$sb = New-Sandbox
$r = Invoke-Repo $sb '--menu 3' @{} "me/app`r`n0`r`n4`r`n1`r`nx0`r`n"
Assert-True ((Get-Log $sb) -match '\[me/app\] issue list') 'the next menu does not ask again'

# [R] left blank: main menu, and the earlier choice stays
$sb = New-Sandbox
$r = Invoke-Repo $sb '--menu 3' @{ GH_REPO='me/app' } "r`r`n`r`n3`r`n1`r`nx0`r`n"
Assert-True ((Get-Log $sb) -match '\[me/app\] pr list') 'blank [R] keeps the earlier repo'

# accepted spellings
foreach ($good in 'ghe.example.com/me/app', 'My-Org_1/repo.name-2') {
    $sb = New-Sandbox
    $r = Invoke-Repo $sb '--menu 3' @{} "$good`r`n1`r`nx0`r`n"
    Assert-True ((Get-Log $sb).Contains("gh [$good] pr list")) "accepts $good"
}

# rejected text never reaches a command line
$sb = New-Sandbox
$bad = 'me app', 'me/app ', ' me/app', 'me', 'me/', '/app', 'a/b/c/d', 'https://github.com/me/app',
    'me/app&echo.>p1', 'me/app|echo.>p2', 'me/app"&echo.>p3', 'me/app^&echo.>p4', 'me/app>p5',
    'me/!PATH!', 'me/app!', 'me/%PATH%', 'me/ap"p', 'me/ap^p', ('me/' + (Get-Text 0xC571))
foreach ($text in $bad) {
    [IO.File]::WriteAllText($sb.FakeLog, '')
    $r = Invoke-Repo $sb '--menu 3' @{} "$text`r`n"
    $ran = (Get-Log $sb) -match '(?m)^gh (\[.*\] )?(pr|issue|echo)'
    $made = @(Get-ChildItem -LiteralPath $sb.Kit -Filter 'p?' | Where-Object { -not $_.PSIsContainer })
    Assert-True (-not $ran -and $made.Count -eq 0 -and $r.code -eq 0 -and $r.err -eq '' -and
        $r.out.Contains($badFormat)) "rejects <$text>"
}

# gh looks at the local clone of the kit folder unless --repo is given
foreach ($case in @(
        @(3, "5`r`n5", 'pr merge 5 -R me/app'),
        @(4, "2", 'issue create -R me/app'),
        @(6, "2`r`nv1", 'release create v1 -R me/app'))) {
    $menu, $typed, $expected = $case
    $sb = New-Sandbox
    $r = Invoke-Repo $sb "--menu $menu" @{ GH_REPO='me/app' } "$typed`r`nx0`r`n"
    Assert-True ((Get-Log $sb).Contains("gh [me/app] $expected`r`n")) "$expected"
    Assert-Equal $r.err '' "$expected`: no cmd error"
}

# PR create runs in the project folder; a different repo needs confirmation
$sb = New-Sandbox
$proj = New-Project $sb 'proj x'
$r = Invoke-Repo $sb '--menu 3' @{ GH_REPO='me/app'; FAKE_FOLDER_REPO='me/other' } "2`r`n$proj`r`nn`r`nx0`r`n"
Assert-True ((Get-Log $sb) -notmatch 'pr create') 'mismatch declined'
Assert-True ($r.out.Contains('me/other')) 'the folder repo is shown'
Assert-Equal $r.err '' 'mismatch declined: no cmd error'

# Enter means no; the chosen repo is restored afterwards
$sb = New-Sandbox
$proj = New-Project $sb 'proj x'
$r = Invoke-Repo $sb '--menu 3' @{ GH_REPO='me/app'; FAKE_FOLDER_REPO='me/other' } "2`r`n$proj`r`n`r`nx1`r`nx0`r`n"
Assert-True ((Get-Log $sb) -notmatch 'pr create') 'Enter declines'
Assert-True ((Get-Log $sb) -match '\[me/app\] pr list') 'repo restored after declining'

# accepted mismatch: gh follows the folder, not the chosen repo
$sb = New-Sandbox
$proj = New-Project $sb ((Get-Text 0xB0B4,0x0020) + '(1) & p!')
$r = Invoke-Repo $sb '--menu 3' @{ GH_REPO='me/app'; FAKE_FOLDER_REPO='me/other' } "2`r`n`"$proj`"`r`ny`r`nx1`r`nx0`r`n"
$log = Get-Log $sb
Assert-True ($log -match '(?m)^gh pr create\r?$') 'mismatch accepted runs without GH_REPO'
Assert-True ($log.Contains("cwd $proj`r`n")) 'runs in the quoted folder with Korean, (), & and !'
Assert-True ($log -match '\[me/app\] pr list') 'repo restored after create'
Assert-Equal $r.err '' 'mismatch accepted: no cmd error'

# same repo (any letter case, with or without github.com): no question
foreach ($picked in 'Me/App', 'github.com/me/app') {
    $sb = New-Sandbox
    $proj = New-Project $sb 'proj x'
    $r = Invoke-Repo $sb '--menu 3' @{ GH_REPO=$picked; FAKE_FOLDER_REPO='me/app' } "2`r`n$proj\`r`nx0`r`n"
    Assert-True ((Get-Log $sb) -match '(?m)^gh pr create\r?$') "$picked matches the folder repo me/app"
}

# checkout: same folder rules, the number is asked afterwards
$sb = New-Sandbox
$proj = New-Project $sb 'proj x'
$r = Invoke-Repo $sb '--menu 3' @{ GH_REPO='me/app'; FAKE_FOLDER_REPO='me/app' } "4`r`n$proj`r`n7`r`nx1`r`nx0`r`n"
$log = Get-Log $sb
Assert-True ($log -match '(?m)^gh pr checkout 7\r?$' -and $log.Contains("cwd $proj`r`n")) 'checkout runs in the folder'
Assert-True ($log -match '\[me/app\] pr list') 'repo restored after checkout'
Assert-Equal $r.err '' 'checkout: no cmd error'

# an empty folder answer never reuses the previous one
$sb = New-Sandbox
$proj = New-Project $sb 'proj x'
$r = Invoke-Repo $sb '--menu 3' @{ GH_REPO='me/app'; FAKE_FOLDER_REPO='me/app' } "2`r`n$proj`r`nx2`r`n`r`nx0`r`n"
Assert-Equal ([regex]::Matches((Get-Log $sb), '(?m)^gh pr create').Count) 1 'blank folder does not reuse the last one'

# folders that must not be used
$sb = New-Sandbox
$plain = Join-Path $sb.Root 'plain'
New-Item -ItemType Directory -Path $plain | Out-Null
$noRepo = New-Project $sb 'no remote'
foreach ($case in @(
        @('missing folder', (Join-Path $sb.Root 'nowhere'), 'me/app'),
        @('not a git folder', $plain, 'me/app'),
        @('only quotes', '""', 'me/app'),
        @('folder repo unknown', $noRepo, $null))) {
    $name, $dir, $folderRepo = $case
    [IO.File]::WriteAllText($sb.FakeLog, '')
    $r = Invoke-Repo $sb '--menu 3' @{ GH_REPO='me/app'; FAKE_FOLDER_REPO=$folderRepo } "2`r`n$dir`r`nx1`r`nx0`r`n"
    $log = Get-Log $sb
    Assert-True ($log -notmatch 'pr create' -and $log -match '\[me/app\] pr list' -and $r.err -eq '') "$name`: nothing runs, repo kept"
}

# programs lying in the project folder are not run in place of gh and git
$sb = New-Sandbox
$proj = New-Project $sb 'proj x'
foreach ($n in 'gh.cmd', 'git.cmd') {
    [IO.File]::WriteAllText("$proj\$n", "@echo planted>>`"%~dp0planted.txt`"`r`n")
}
$envTable = @{ GH_REPO='me/app'; FAKE_FOLDER_REPO='me/app' }
$r = Invoke-Repo $sb '--menu 3' $envTable "2`r`n$proj`r`nx0`r`n"
Assert-True (-not (Test-Path -LiteralPath "$proj\planted.txt")) 'gh/git from the project folder are not run'
Assert-True ((Get-Log $sb) -match '(?m)^gh pr create') 'the real gh runs'
