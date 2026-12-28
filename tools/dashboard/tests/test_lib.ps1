# kit_lib.ps1: input check, gh queries, diagnosis, help log, uninstall facts. ASCII only.
# Every call that can start a program runs inside Use-Sandbox, against the fakes.

. (Join-Path $KitRoot 'tools\dashboard\kit_lib.ps1')

# Set-Content without a BOM, like the bytes gh prints.
function Set-FakeJson([string]$dir, [string]$name, [string]$text) {
    New-Item -ItemType Directory -Path $dir -Force | Out-Null
    [IO.File]::WriteAllText((Join-Path $dir "$name.json"), $text, (New-Object Text.UTF8Encoding($false)))
}
function Get-Lines([string]$text) { @($text -split "`r?`n" | ForEach-Object { $_.Trim() } | Where-Object { $_ }) }

# ---- ConvertTo-RepoName ----
Assert-Equal (ConvertTo-RepoName '  https://github.com/me/app.git ') 'me/app' 'url and spaces'
Assert-Equal (ConvertTo-RepoName 'https://github.com/me/app/') 'me/app' 'url with a trailing slash'
Assert-Equal (ConvertTo-RepoName 'ghe.corp.com/me/app') 'ghe.corp.com/me/app' 'host form'
Assert-Equal (ConvertTo-RepoName 'https://ghe.corp.com/me/app') 'ghe.corp.com/me/app' 'enterprise url keeps the host'
Assert-Equal (ConvertTo-RepoName 'me/.github') 'me/.github' 'a repository name may start with a dot'
Assert-Equal (ConvertTo-RepoName 'my-org/My_app.v2') 'my-org/My_app.v2' 'allowed characters'
foreach ($bad in 'me', 'me/app & calc', 'me/a"b', '../x/y/z', '') { Assert-True ($null -eq (ConvertTo-RepoName $bad)) "rejects $bad" }
foreach ($bad in 'me/..', './app', 'me/.', '../app', '-x/app', 'me/-R', '-h/me/app', 'me/app|calc', 'me/app%PATH%', 'me/app^x',
    'me/app!x', 'me/app;x', 'me/app x', 'me app/x', 'me\app', 'a/b/c/d', 'https://me/app', 'https://github.com/me',
    'https://github.com/me/app/pull/7', 'file://x/me/app', 'me//app', '/me/app', 'me/app?tab=1', 'me/app#x') {
    Assert-True ($null -eq (ConvertTo-RepoName $bad)) "rejects $bad"
}
Assert-True ($null -eq (ConvertTo-RepoName "me/app`n")) 'rejects a trailing newline'
Assert-True ($null -eq (ConvertTo-RepoName "me/app`r`n")) 'rejects a trailing CR LF'
Assert-True ($null -eq (ConvertTo-RepoName "me/app`nx/y")) 'rejects a second line'
Assert-True ($null -eq (ConvertTo-RepoName ('me/' + [char]0xD55C))) 'rejects letters GitHub does not allow'
Assert-True ($null -eq (ConvertTo-RepoName ('me/' + [char]0x212A))) 'rejects a look-alike of K'

# ---- ConvertTo-RepoItems ----
$t = '<script>x</script> "q" ' + [char]0xD55C
$json = ConvertTo-Json -Compress -InputObject @(@{number=7; title=$t; state='MERGED'; url='https://github.com/me/app/pull/7'; updatedAt='2026-01-01T00:00:00Z'})
$items = @(ConvertTo-RepoItems 'pr' $json 'me/app')
Assert-Equal $items.Count 1 'one item'
Assert-Equal $items[0].title $t 'title kept verbatim'
Assert-Equal $items[0].state 'merged' 'state mapped'
Assert-Equal $items[0].id '7' 'id'
Assert-True ($items[0].when -is [string]) 'the date stays a string'
Assert-Equal $items[0].when '2026-01-01T00:00:00Z' 'date as gh wrote it'
Assert-Equal $items[0].url 'https://github.com/me/app/pull/7' 'url from gh'

$json = '[{"number":1,"title":"a","state":"OPEN","isDraft":true,"url":"javascript:alert(1)"},{"number":2,"title":"b","state":"CLOSED","isDraft":false,"url":"http://x/"},{"number":3,"title":"c","state":"OPEN","isDraft":false,"url":"https://x/3"}]'
$items = @(ConvertTo-RepoItems 'pr' $json 'me/app')
Assert-Equal (($items | ForEach-Object { $_.state }) -join ',') 'draft,closed,open' 'pr states'
Assert-True ($null -eq $items[0].url -and $null -eq $items[1].url) 'only https links are passed on'
$items = @(ConvertTo-RepoItems 'issue' '[{"number":1,"title":"a","state":"OPEN"},{"number":2,"title":"b","state":"CLOSED"}]' 'me/app')
Assert-Equal (($items | ForEach-Object { $_.state }) -join ',') 'open,closed' 'issue states'

$rel = @(ConvertTo-RepoItems 'release' '[{"tagName":"v1","name":"n","isLatest":true,"isDraft":false,"isPrerelease":false,"publishedAt":"2026-01-01T00:00:00Z"}]' 'me/app')
Assert-Equal $rel[0].url 'https://github.com/me/app/releases/tag/v1' 'release url built'
Assert-Equal $rel[0].state 'latest' 'latest release'
Assert-Equal $rel[0].title 'n' 'release name'
Assert-Equal $rel[0].id 'v1' 'release id is the tag'
$json = '[{"tagName":"v3","name":"","isDraft":true,"isLatest":false,"isPrerelease":false,"publishedAt":"0001-01-01T00:00:00Z","createdAt":"2026-02-02T00:00:00Z"},{"tagName":"rel/2 #1","name":"b","isPrerelease":true,"publishedAt":"2026-01-02T00:00:00Z"},{"tagName":"v0","name":"c","isDraft":false,"isLatest":false,"isPrerelease":false}]'
$rel = @(ConvertTo-RepoItems 'release' $json 'ghe.corp.com/me/app')
Assert-Equal (($rel | ForEach-Object { $_.state }) -join ',') 'draft,prerelease,' 'release states'
Assert-Equal $rel[0].title 'v3' 'a release without a name shows the tag'
Assert-Equal $rel[0].when '2026-02-02T00:00:00Z' 'a draft has no publish date'
Assert-Equal $rel[1].url 'https://ghe.corp.com/me/app/releases/tag/rel/2%20%231' 'host form and escaped tag'

$json = '[{"databaseId":17000000001,"displayTitle":"a","status":"in_progress","conclusion":"","createdAt":"2026-01-01T00:00:00Z","url":"https://x/1"},{"databaseId":2,"displayTitle":"b","status":"completed","conclusion":"success"},{"databaseId":3,"displayTitle":"c","status":"completed","conclusion":"failure"},{"databaseId":4,"displayTitle":"d","status":"completed","conclusion":"cancelled"},{"databaseId":5,"displayTitle":"e","status":"queued","conclusion":""},{"databaseId":6,"displayTitle":"f","status":"completed","conclusion":"startup_failure"},{"databaseId":7,"displayTitle":"g","status":"completed","conclusion":"skipped"}]'
$runs = @(ConvertTo-RepoItems 'run' $json 'me/app')
Assert-Equal (($runs | ForEach-Object { $_.state }) -join ',') 'running,success,failure,closed,running,failure,closed' 'run states'
Assert-Equal $runs[0].id '17000000001' 'large run id'
Assert-Equal $runs[0].title 'a' 'run title'
Assert-Equal @(ConvertTo-RepoItems 'issue' '[]' 'me/app').Count 0 'empty list'

# ---- everything below starts programs ----
$sb = New-Sandbox
Use-Sandbox $sb @{ FAKE_ACCOUNTS='github.com|alice|success;github.com|bob|error' } {
    if ((Find-Gh) -ne "$($sb.Bin)\gh.exe") { throw "SANDBOX GUARD: the library would run $(Find-Gh)" }
    $a = Get-AuthState
    Assert-Equal $a.account 'alice' 'active account'
    Assert-Equal ($a.stale -join ',') 'bob' 'stale account'
    Assert-True ($a.loggedIn -and $a.hasStale) 'a stale account does not hide the login'
    Assert-True ($null -eq $a.error) 'no error'
    $asked = [IO.File]::ReadAllText($sb.FakeLog)
    Assert-True ($asked.Contains('gh auth status --json hosts --jq .hosts[][]|[.host,.login,.state,.active,.error]|@tsv')) 'the fields asked from gh'
    Save-HelpLog "$($sb.Root)\help.txt" | Out-Null
    Assert-True ((Get-Content "$($sb.Root)\help.txt" -Raw) -notmatch 'Token|gho_') 'no token in log'
    Rename-Item "$($sb.Bin)\gh.exe" 'gh.exe.removed'
    Assert-True ($null -eq (Get-GhVersion)) 'gh missing is reported, not thrown'
    $a = Get-AuthState
    Assert-True ((-not $a.loggedIn) -and $a.error.id -eq 'gh_missing') 'auth state says gh is missing'
    $r = Get-RepoList
    Assert-True ($null -eq $r.repos -and $r.error.id -eq 'gh_missing') 'repo list says gh is missing'
    $r = Get-RepoItems 'pr' 'me/app'
    Assert-True ($null -eq $r.items -and $r.error.id -eq 'gh_missing') 'items say gh is missing'
    $u = Get-UninstallInfo
    Assert-True (-not $u.installed) 'gh missing is not installed'
    $d = @(Get-Diagnosis)
    Assert-True ((-not $d[0].ok) -and $d[0].detail -eq 'missing') 'diagnosis: gh missing'
    Assert-True ((-not $d[3].ok) -and $d[3].detail -eq 'gh_missing') 'diagnosis: login unknown without gh'
    $h = Save-HelpLog "$($sb.Root)\help-nogh.txt"
    Assert-True ($null -eq $h.error -and (Test-Path -LiteralPath $h.path)) 'the log is written without gh'
}

# ---- login state ----
$sb = New-Sandbox
Use-Sandbox $sb @{} {
    $a = Get-AuthState
    Assert-True ((-not $a.loggedIn) -and $null -eq $a.account -and $a.stale.Count -eq 0 -and $null -eq $a.error) 'no account is logged out'
}
Use-Sandbox $sb @{ FAKE_ACCOUNTS='github.com|bob|error;github.com|alice|success' } {
    $a = Get-AuthState
    Assert-True ((-not $a.loggedIn) -and $null -eq $a.account) 'expired active account is logged out'
    Assert-Equal ($a.stale -join ',') 'bob' 'and is listed as stale'
}
Use-Sandbox $sb @{ FAKE_ACCOUNTS='github.com|alice|success'; FAKE_OLD_GH='1' } {
    $a = Get-AuthState
    Assert-True ($a.loggedIn -and $null -eq $a.account -and $a.stale.Count -eq 0 -and $null -eq $a.error) 'old gh: logged in by the plain status, no account name'
}
Use-Sandbox $sb @{ FAKE_ACCOUNTS='github.com|alice|success;github.com|bob|error'; FAKE_OLD_GH='1' } {
    Assert-True (-not (Get-AuthState).loggedIn) 'old gh: the plain status decides'
}
Use-Sandbox $sb @{ FAKE_OLD_GH='1' } {
    Assert-True (-not (Get-AuthState).loggedIn) 'old gh: no account is logged out'
}
# A gh with --active but without --json, judged like RUN.bat :CHECK_AUTH.
Use-Sandbox $sb @{ FAKE_ACCOUNTS='github.com|alice|success;github.com|bob|error'; FAKE_NO_JSON='1' } {
    $a = Get-AuthState
    Assert-True ($a.loggedIn -and $a.hasStale -and $null -eq $a.account) 'no --json: --active decides and the stale warning stays'
}
Use-Sandbox $sb @{ FAKE_ACCOUNTS='github.com|bob|error;github.com|alice|success'; FAKE_NO_JSON='1' } {
    Assert-True (-not (Get-AuthState).loggedIn) 'no --json: expired active account is logged out'
}

# ---- a call that times out is an error, not "logged out" ----
# Get-AuthState has no time limit to set, so Invoke-Gh is wrapped: the named command reports
# the timeout that the real Invoke-Gh reports (checked further down), the others run the fake.
$realInvoke = ${function:Invoke-Gh}
function Get-StateWithHang([string]$hang) {
    function Invoke-Gh([string]$Arguments, [int]$TimeoutMs = 60000) {
        if ($Arguments -ceq $hang) { return @{ code = -1; out = ''; err = 'timeout' } }
        & $realInvoke $Arguments $TimeoutMs
    }
    Get-AuthState
}
$two = 'github.com|alice|success;github.com|bob|error'
Use-Sandbox $sb @{ FAKE_ACCOUNTS=$two; FAKE_NO_JSON='1' } {
    $a = Get-StateWithHang 'auth status --active'
    Assert-True ((-not $a.loggedIn) -and $a.error.id -eq 'timeout') 'no --json: a timeout on --active is an error'
    $a = Get-StateWithHang 'auth status'
    Assert-True ($a.loggedIn -and (-not $a.hasStale) -and $a.error.id -eq 'timeout') 'no --json: a timeout on the plain status is not a stale account'
}
Use-Sandbox $sb @{ FAKE_ACCOUNTS='github.com|bob|error'; FAKE_NO_JSON='1' } {
    $a = Get-StateWithHang 'auth status --help'
    Assert-True ((-not $a.loggedIn) -and $a.error.id -eq 'timeout') 'a timeout on --help is an error'
}
Use-Sandbox $sb @{ FAKE_ACCOUNTS=$two; FAKE_OLD_GH='1' } {
    $a = Get-StateWithHang 'auth status'
    Assert-True ((-not $a.loggedIn) -and (-not $a.hasStale) -and $a.error.id -eq 'timeout') 'old gh: a timeout on the plain status is an error'
}
Use-Sandbox $sb @{ FAKE_ACCOUNTS='github.com|alice|timeout' } {
    $a = Get-AuthState
    Assert-True ((-not $a.loggedIn) -and $a.error.id -eq 'timeout') 'a login gh could not check is a timeout, not logged out'
    Assert-True ($a.stale.Count -eq 0 -and -not $a.hasStale) 'and is not called expired'
}
Use-Sandbox $sb @{ FAKE_ACCOUNTS='github.com|alice|success;github.com|bob|timeout' } {
    $a = Get-AuthState
    Assert-True ($a.loggedIn -and $null -eq $a.error) 'a timeout of an account not in use changes nothing'
}

# ---- gh says 'error' too when GitHub never answered: that is no expired login ----
# The texts are what gh 2.108 reports for a proxy that refuses, an outage and a rate limit.
foreach ($said in 'Get "https://api.github.com/": proxyconnect tcp: dial tcp 127.0.0.1:9: connectex: refused',
    'Post "https://api.github.com/graphql": dial tcp: lookup api.github.com: no such host',
    'HTTP 503: Service Unavailable (https://api.github.com/)',
    'HTTP 403: API rate limit exceeded (https://api.github.com/)') {
    Use-Sandbox $sb @{ FAKE_ACCOUNTS="github.com|alice|error|$said;github.com|bob|error|$said" } {
        $a = Get-AuthState
        Assert-True ((-not $a.loggedIn) -and $a.error.id -eq 'unreachable') "not reached is an error, not logged out: $said"
        Assert-True ($a.stale.Count -eq 0 -and -not $a.hasStale) "and nobody is called expired: $said"
    }
    Use-Sandbox $sb @{ FAKE_ACCOUNTS="github.com|alice|success;github.com|bob|error|$said" } {
        $a = Get-AuthState
        Assert-True ($a.loggedIn -and $null -eq $a.error -and -not $a.hasStale) "an account not in use that was not reached changes nothing: $said"
    }
}
# What GitHub itself refuses stays expired.
foreach ($said in 'HTTP 401: Bad credentials (https://api.github.com/)',
    'HTTP 403: Sorry. Your account was suspended (https://api.github.com/)',
    'non-200 OK status code: 401 Unauthorized body: "x"', '') {
    Use-Sandbox $sb @{ FAKE_ACCOUNTS="github.com|alice|success;github.com|bob|error|$said" } {
        $a = Get-AuthState
        Assert-True ($a.loggedIn -and ($a.stale -join ',') -eq 'bob' -and $null -eq $a.error) "refused stays expired: $said"
    }
}

# ---- gh's default host: GH_HOST, else the only logged in host, else github.com ----
Assert-Equal (ConvertTo-RepoName 'https://github.com/me/app' 'ghe.corp.com') 'github.com/me/app' 'a github.com url stays on github.com when another host is the default'
Assert-Equal (ConvertTo-RepoName 'https://github.com/me/app' 'github.com') 'me/app' 'and is shortened when github.com is the default'
Assert-Equal (ConvertTo-RepoName 'https://github.com/me/app' $null) 'github.com/me/app' 'and is kept whole when the default is unknown'
Assert-Equal (ConvertTo-RepoName 'me/app' 'ghe.corp.com') 'me/app' 'owner/repo stays for gh to place'
$rel = @(ConvertTo-RepoItems 'release' '[{"tagName":"v1"}]' 'me/app' 'ghe.corp.com')
Assert-Equal $rel[0].url 'https://ghe.corp.com/me/app/releases/tag/v1' 'release url on the default host'
$rel = @(ConvertTo-RepoItems 'release' '[{"tagName":"v1"}]' 'me/app' $null)
Assert-True ($null -eq $rel[0].url) 'no release url when the default host is unknown'

$entBox = New-Sandbox
$entData = Join-Path $entBox.Root 'json'
Set-FakeJson $entData 'release' '[{"tagName":"v1"}]'
Set-FakeJson $entData 'pr' '[]'
$sb = $entBox
$only = 'ghe.corp.com|alice|success'
Use-Sandbox $sb @{ FAKE_ACCOUNTS=$only; FAKE_JSON_DIR=$entData } {
    $a = Get-AuthState
    Assert-True ($a.loggedIn -and $a.account -eq 'alice') 'Enterprise only: logged in'
    Assert-Equal $a.defaultHost 'ghe.corp.com' 'Enterprise only: the default host'
    $r = Get-RepoItems 'release' 'me/app'
    Assert-Equal $r.items[0].url 'https://ghe.corp.com/me/app/releases/tag/v1' 'Enterprise only: release link'
    [IO.File]::WriteAllText($sb.FakeLog, '')
    Get-RepoItems 'pr' 'https://github.com/me/app' | Out-Null
    Assert-True ([IO.File]::ReadAllText($sb.FakeLog).Contains('gh pr list --repo github.com/me/app ')) 'Enterprise only: a github.com address is asked on github.com'
    [IO.File]::WriteAllText($sb.FakeLog, '')
    Get-RepoItems 'pr' 'me/app' | Out-Null
    Assert-True (-not [IO.File]::ReadAllText($sb.FakeLog).Contains('auth status')) 'owner/repo needs no login query for a PR list'
    [IO.File]::WriteAllText($sb.FakeLog, '')
    $r = Get-RepoItems 'release' 'me/app' 'other.corp.com'
    Assert-Equal $r.items[0].url 'https://other.corp.com/me/app/releases/tag/v1' 'the host that was passed in is used'
    Assert-True (-not [IO.File]::ReadAllText($sb.FakeLog).Contains('auth status')) 'and gh is not asked for it'
}
Use-Sandbox $sb @{ FAKE_ACCOUNTS=$only; FAKE_NO_JSON='1' } {
    Assert-Equal (Get-AuthState).defaultHost 'ghe.corp.com' 'Enterprise only, no --json: host from the plain status'
}
Use-Sandbox $sb @{ FAKE_ACCOUNTS=$only; FAKE_OLD_GH='1' } {
    Assert-Equal (Get-AuthState).defaultHost 'ghe.corp.com' 'Enterprise only, old gh: host from the plain status'
}
Use-Sandbox $sb @{ FAKE_ACCOUNTS='ghe.corp.com|alice|success;ghe.corp.com|bob|error' } {
    Assert-Equal (Get-AuthState).defaultHost 'ghe.corp.com' 'two accounts on one host are one host'
}
Use-Sandbox $sb @{ FAKE_ACCOUNTS='ghe.corp.com|alice|success;github.com|carol|success' } {
    Assert-Equal (Get-AuthState).defaultHost 'github.com' 'two hosts: github.com'
}
Use-Sandbox $sb @{} {
    Assert-Equal (Get-AuthState).defaultHost 'github.com' 'no login: github.com'
}
Use-Sandbox $sb @{ FAKE_ACCOUNTS=$only; GH_HOST='env.corp.com'; FAKE_JSON_DIR=$entData } {
    Assert-Equal (Get-AuthState).defaultHost 'env.corp.com' 'GH_HOST wins'
    Assert-Equal (Get-RepoItems 'release' 'me/app').items[0].url 'https://env.corp.com/me/app/releases/tag/v1' 'also for release links'
    Assert-Equal (ConvertTo-RepoName 'https://github.com/me/app') 'me/app' 'ConvertTo-RepoName reads no environment variable'
}
Use-Sandbox $sb @{ FAKE_ACCOUNTS=$only; FAKE_JSON_DIR=$entData } {
    function Invoke-Gh([string]$Arguments, [int]$TimeoutMs = 60000) {
        if ($Arguments.StartsWith('auth ')) { return @{ code = -1; out = ''; err = 'timeout' } }
        & $realInvoke $Arguments $TimeoutMs
    }
    Assert-True ($null -eq (Get-AuthState).defaultHost) 'the host is unknown when gh cannot be asked'
    Assert-True ($null -eq (Get-RepoItems 'release' 'me/app').items[0].url) 'and no link is guessed'
}
$sb = New-Sandbox
Copy-Item -LiteralPath "$($sb.Bin)\gh.exe" -Destination "$($sb.Bin)\ping.exe"
Use-Sandbox $sb @{ FAKE_ACCOUNTS=$two; FAKE_NO_JSON='1' } {
    function Invoke-Gh([string]$Arguments, [int]$TimeoutMs = 60000) {
        if ($Arguments -ceq 'auth status') { return @{ code = -1; out = ''; err = 'timeout' } }
        & $realInvoke $Arguments $TimeoutMs
    }
    $d = @(Get-Diagnosis)
    Assert-True ($d[3].ok -and $null -eq $d[3].detail) 'diagnosis: an error id never stands in for a working login'
}

# ---- repository list and items ----
$sb = New-Sandbox
$data = Join-Path $sb.Root 'json'
Set-FakeJson $data 'repo' '[{"nameWithOwner":"me/app"},{"nameWithOwner":"me/.github"}]'
$title = '<img src=x onerror=1> "q" ''s'' & ' + [char]0xD55C + [char]0xAE00 + ' ' + [char]::ConvertFromUtf32(0x1F600)
Set-FakeJson $data 'pr' (ConvertTo-Json -Compress -InputObject @(@{number=7; title=$title; state='OPEN'; isDraft=$false; url='https://github.com/me/app/pull/7'; updatedAt='2026-01-01T00:00:00Z'}))
Set-FakeJson $data 'issue' '[]'
Set-FakeJson $data 'release' 'oops, not json'
Set-FakeJson $data 'run' '{"message":"an object is not a list"}'
Use-Sandbox $sb @{ FAKE_JSON_DIR=$data } {
    $r = Get-RepoList
    Assert-Equal (@($r.repos) -join ',') 'me/app,me/.github' 'repo names'
    Assert-True ($null -eq $r.error) 'repo list without error'
    $r = Get-RepoItems 'pr' ' https://github.com/me/app '
    Assert-True ($null -eq $r.error) 'pr without error'
    Assert-Equal $r.items[0].title $title 'title from gh bytes is kept verbatim'
    Assert-True ((ConvertTo-Json -Compress -Depth 4 -InputObject $r).Contains('"items":[{')) 'one item stays a JSON list'
    $r = Get-RepoItems 'issue' 'me/app'
    Assert-True ($null -eq $r.error -and $null -ne $r.items -and $r.items.Count -eq 0) 'no issues is an empty list'
    Assert-True ((ConvertTo-Json -Compress -Depth 4 -InputObject $r).Contains('"items":[]')) 'empty stays a JSON list'
    $r = Get-RepoItems 'release' 'me/app'
    Assert-True ($null -eq $r.items -and $r.error.id -eq 'bad_output') 'unreadable output is an error, not an empty list'
    $r = Get-RepoItems 'run' 'me/app'
    Assert-True ($null -eq $r.items -and $r.error.id -eq 'bad_output') 'a JSON object is an error'
    $asked = [IO.File]::ReadAllText($sb.FakeLog)
    Assert-True ($asked.Contains('gh repo list --limit 100 --json nameWithOwner')) 'repo list command'
    Assert-True ($asked.Contains('gh pr list --repo me/app --state all --limit 30 --json ')) 'pr command'
    Assert-True ($asked.Contains('gh issue list --repo me/app --state all --limit 30 --json ')) 'issue command'
    Assert-True ($asked.Contains('gh release list --repo me/app --limit 30 --json ')) 'release command'
    Assert-True ($asked.Contains('gh run list --repo me/app --limit 30 --json ')) 'run command'

    [IO.File]::WriteAllText($sb.FakeLog, '')
    foreach ($bad in 'me/app & calc', '', "me/app`n") {
        $r = Get-RepoItems 'pr' $bad
        Assert-True ($null -eq $r.items -and $r.error.id -eq 'bad_repo') "refuses the repository $bad"
    }
    $r = Get-RepoItems 'gist' 'me/app'
    Assert-True ($null -eq $r.items -and $r.error.id -eq 'bad_tab') 'refuses an unknown tab'
    Assert-Equal ([IO.File]::ReadAllText($sb.FakeLog)) '' 'nothing was run for refused input'
}
Use-Sandbox $sb @{} {
    $r = Get-RepoList
    Assert-True ($null -eq $r.repos -and $r.error.id -eq 'bad_output') 'no output at all is not an empty repo list'
}
Use-Sandbox $sb @{ FAKE_GH_FAIL='HTTP 502: bad gateway' } {
    $r = Get-RepoList
    Assert-True ($null -eq $r.repos -and $r.error.id -eq 'gh_failed') 'gh failure on the repo list'
    Assert-True ($r.error.detail.Contains('HTTP 502: bad gateway')) 'with what gh said'
    $r = Get-RepoItems 'pr' 'me/app'
    Assert-True ($null -eq $r.items -and $r.error.id -eq 'gh_failed') 'gh failure on items'
}
Use-Sandbox $sb @{ FAKE_GH_FAIL='populate the GH_TOKEN variable, not gho_abc123'; FAKE_GH_EXIT='4' } {
    $r = Get-RepoList
    Assert-Equal $r.error.id 'not_logged_in' 'exit code 4 of gh means log in first'
    Assert-Equal $r.error.detail 'populate the GH_TOKEN variable, not ***' 'a token in an error text is masked, the text stays'
}

# ---- Invoke-Gh itself ----
Use-Sandbox $sb @{} {
    $r = Invoke-Gh '--env-probe'
    Assert-Equal $r.out.Trim() 'prompt=1 stdin=0' 'prompts are off and stdin is closed'
    Assert-True ([string]::IsNullOrEmpty($env:GH_PROMPT_DISABLED)) 'the setting does not stay in this process'
    Assert-Equal (Get-GhVersion) '2.99.0' 'version'
}
Use-Sandbox $sb @{ FAKE_GH_FLOOD='1024' } {
    $r = Invoke-Gh 'flood'
    Assert-True ($r.code -eq 0 -and $r.out.Length -ge 1048576 -and $r.err.Length -ge 1048576) 'large output on both streams does not block'
}
Use-Sandbox $sb @{ FAKE_GH_SLEEP='30' } {
    $clock = [Diagnostics.Stopwatch]::StartNew()
    $r = Invoke-Gh '--version' 2000
    Assert-True ($r.code -eq -1 -and $r.err -eq 'timeout') 'timeout is reported'
    Assert-True ($clock.Elapsed.TotalSeconds -lt 15) 'without waiting for gh'
    Start-Sleep -Milliseconds 500
    $left = @(Get-Process -Name gh -ErrorAction SilentlyContinue | Where-Object { $_.Path -and $_.Path.StartsWith($sb.Bin) })
    Assert-Equal $left.Count 0 'the timed out gh is ended'
}
# gh is never taken from the current folder, and the three install places are the fallback.
Use-Sandbox $sb @{} {
    $here = Join-Path $sb.Root 'here'
    New-Item -ItemType Directory -Path $here | Out-Null
    Copy-Item -LiteralPath "$($sb.Bin)\gh.exe" -Destination $here
    Rename-Item "$($sb.Bin)\gh.exe" 'gh.exe.removed'
    $env:PATH = ".;;\nowhere;C:relative;$env:PATH"
    $was = [Environment]::CurrentDirectory
    Push-Location -LiteralPath $here
    [Environment]::CurrentDirectory = $here
    try { Assert-True ($null -eq (Find-Gh)) 'gh in the current folder is ignored' }
    finally { [Environment]::CurrentDirectory = $was; Pop-Location }
    foreach ($place in "$($sb.Home)\scoop\apps\gh\current\bin", "$($sb.Root)\pf86\GitHub CLI", "$($sb.Root)\pf\GitHub CLI") {
        New-Item -ItemType Directory -Path $place -Force | Out-Null
        Copy-Item -LiteralPath "$here\gh.exe" -Destination $place
        Assert-Equal (Find-Gh) "$place\gh.exe" "finds gh in $($place.Substring($sb.Root.Length))"
    }
}

# ---- diagnosis ----
$sb = New-Sandbox
Copy-Item -LiteralPath "$($sb.Bin)\gh.exe" -Destination "$($sb.Bin)\ping.exe"
Use-Sandbox $sb @{ FAKE_ACCOUNTS='github.com|alice|success;github.com|bob|error' } {
    $d = @(Get-Diagnosis)
    Assert-Equal (($d | ForEach-Object { $_.id }) -join ',') 'gh,git,net,auth' 'diagnosis ids'
    Assert-True (@($d | Where-Object { -not $_.ok }).Count -eq 0) 'all good'
    Assert-Equal $d[0].detail '2.99.0' 'gh version'
    Assert-Equal $d[1].detail '2.50.0' 'git version'
    Assert-Equal $d[3].detail 'alice' 'login name'
    Assert-Equal ($d[3].stale -join ',') 'bob' 'stale accounts in the diagnosis'
    Assert-True ([IO.File]::ReadAllText($sb.FakeLog).Contains('ping -n 1 github.com')) 'the same ping as RUN.bat'
}
Use-Sandbox $sb @{ FAKE_PING_EXIT='1'; FAKE_GH_VERSION_EXIT='1' } {
    Rename-Item "$($sb.Bin)\git.exe" 'git.exe.removed'
    $d = @(Get-Diagnosis)
    Assert-True ((-not $d[0].ok) -and $d[0].detail -eq 'broken') 'gh that does not run'
    Assert-True ((-not $d[1].ok) -and $d[1].detail -eq 'missing') 'git missing'
    Assert-True (-not $d[2].ok) 'no internet'
    Assert-True (-not $d[3].ok) 'logged out'
}

# ---- help log: the same lines RUN.bat menu [16] writes, without the token lines ----
foreach ($accounts in 'github.com|alice|success;github.com|bob|error', 'github.com|bob|error') {
    $sb = New-Sandbox
    Copy-Item -LiteralPath "$($sb.Bin)\gh.exe" -Destination "$($sb.Bin)\ping.exe"
    Invoke-Bat $sb 'RUN.bat' '--menu 16' @{ FAKE_ACCOUNTS=$accounts } "y`r`n0`r`n" | Out-Null
    $fromBat = Get-Lines ([IO.File]::ReadAllText((Join-Path $sb.Kit 'gh-help-log.txt'))) | Where-Object { $_ -notmatch 'token' }
    Use-Sandbox $sb @{ FAKE_ACCOUNTS=$accounts } {
        $h = Save-HelpLog "$($sb.Root)\help.txt"
        Assert-Equal $h.path "$($sb.Root)\help.txt" 'the log path is returned'
        $bytes = [IO.File]::ReadAllBytes($h.path)
        Assert-True ($bytes[0] -ne 0xEF) 'no BOM, like the bat'
        $mine = Get-Lines ([Text.Encoding]::UTF8.GetString($bytes))
        Assert-Equal ($mine -join "`n") ($fromBat -join "`n") "same lines as RUN.bat for $accounts"
    }
}
Use-Sandbox $sb @{} {
    $h = Save-HelpLog $sb.Root
    Assert-True ($null -eq $h.path -and $h.error.id -eq 'write_failed') 'a log that cannot be written is reported, not thrown'
}

# ---- uninstall facts ----
$sb = New-Sandbox
Use-Sandbox $sb @{} {
    $u = Get-UninstallInfo
    Assert-True $u.installed 'installed'
    Assert-Equal (@($u.dirs) -join ';') "$($sb.AppData)\GitHub CLI" 'only existing folders'
    Assert-Equal @($u.extraDirs).Count 0 'no extra folder'
    foreach ($p in "$($sb.Home)\.config\gh", "$($sb.LocalAppData)\GitHub CLI", "$($sb.Home)\.local\share\gh", "$($sb.Home)\.local\state\gh") {
        New-Item -ItemType Directory -Path $p -Force | Out-Null
    }
    Assert-Equal @((Get-UninstallInfo).dirs).Count 5 'the five folders of UNINSTALL.bat'
}
$own = Join-Path $sb.Root 'own cfg'
$xdg = Join-Path $sb.Root 'xdg'
New-Item -ItemType Directory -Path $own, "$xdg\gh" -Force | Out-Null
Use-Sandbox $sb @{ GH_CONFIG_DIR=$own; XDG_CONFIG_HOME=$xdg } {
    Assert-Equal (@((Get-UninstallInfo).extraDirs) -join ';') "$own;$xdg\gh" 'folders the user chose are listed apart'
}
Use-Sandbox $sb @{ GH_CONFIG_DIR="$($sb.AppData)\GitHub CLI\"; XDG_CONFIG_HOME="$($sb.Home)\.config" } {
    Assert-Equal @((Get-UninstallInfo).extraDirs).Count 0 'a chosen folder that is one of the five is not listed twice'
}
Use-Sandbox $sb @{} {
    # Set here: the sandbox guard rightly refuses a quoted value before the block.
    $env:GH_CONFIG_DIR = "`"$own`""
    Assert-Equal @((Get-UninstallInfo).extraDirs).Count 0 'a quoted value is no folder and writes no error'
}
Use-Sandbox $sb @{ GH_CONFIG_DIR="$($sb.Root)\not there" } {
    Assert-Equal @((Get-UninstallInfo).extraDirs).Count 0 'a folder that does not exist is not listed'
}
