# gh queries, state checks and input checks behind the dashboard window. No HTTP here.
# ASCII only, Windows PowerShell 5.1. Results are data (ids, codes, versions, paths): the
# screens own the wording. A failed gh call is returned as an error value, never thrown.
# Error value: $null, or @{ id; detail } where detail is what gh said, with any token masked.
#   id: gh_missing | timeout | unreachable | start_failed | not_logged_in | gh_failed |
#       bad_output | bad_repo | bad_tab | write_failed

# Returns owner/repo or host/owner/repo, or $null. This is the only barrier between text typed
# in the window and a gh command line, so it accepts a whole match and nothing else.
# $DefaultHost: where gh takes a bare owner/repo (defaultHost of Get-AuthState); '' or $null
# when unknown.
function ConvertTo-RepoName([string]$Text, [string]$DefaultHost = 'github.com') {
    # Spaces and tabs only: a line break anywhere must fail the match below.
    $name = $Text.Trim(' ', "`t")
    $isUrl = $name -match '\Ahttps?://'
    $name = $name -replace '\Ahttps?://', '' -replace '/\z', '' -replace '\.git\z', ''
    # \A and \z, not ^ and $ ($ also matches before a last newline). -cmatch: ignoring case
    # would let look-alike letters such as the Kelvin sign through.
    if ($name -cnotmatch '\A(?:([A-Za-z0-9][A-Za-z0-9.-]*)/)?([A-Za-z0-9_][A-Za-z0-9_-]*)/([A-Za-z0-9_.][A-Za-z0-9_.-]*)\z') { return $null }
    $hostName = [string]$Matches[1]
    $owner = $Matches[2]
    $repo = $Matches[3]
    if ($repo -eq '.' -or $repo -eq '..') { return $null }
    # An address needs all three parts: https://owner/repo would name a host, not an owner.
    if ($isUrl -and -not $hostName) { return $null }
    # A github.com address becomes owner/repo, unless gh would then take it to another host.
    if ($isUrl -and $hostName -eq 'github.com' -and $DefaultHost -eq 'github.com') { $hostName = '' }
    if ($hostName) { return "$hostName/$owner/$repo" }
    "$owner/$repo"
}

# First $Name in an absolute PATH folder. Relative entries are skipped: they mean the current
# folder, where a downloaded file could pose as the program.
function Find-Program([string]$Name) {
    foreach ($entry in ([string]$env:PATH -split ';')) {
        $dir = $entry.Trim().Trim('"')
        if ($dir -notmatch '\A([A-Za-z]:[\\/]|\\\\)') { continue }
        $file = $dir.TrimEnd('\') + '\' + $Name
        if ([IO.File]::Exists($file)) { return $file }
    }
}

# Full path of gh.exe or $null: PATH first, then the places RUN.bat and UNINSTALL.bat look.
function Find-Gh {
    $found = Find-Program 'gh.exe'
    if ($found) { return $found }
    foreach ($place in @(
            @($env:ProgramFiles, 'GitHub CLI\gh.exe'),
            @(${env:ProgramFiles(x86)}, 'GitHub CLI\gh.exe'),
            @($env:USERPROFILE, 'scoop\apps\gh\current\bin\gh.exe'))) {
        if (-not $place[0]) { continue }
        $file = $place[0].TrimEnd('\') + '\' + $place[1]
        if ([IO.File]::Exists($file)) { return $file }
    }
}

# Run a program with stdin closed. Both outputs are read while it runs, so a full pipe cannot
# block it. code -1 with err 'timeout' or 'start_failed' when there is no exit code.
function Invoke-Program([string]$File, [string]$Arguments, [int]$TimeoutMs = 60000) {
    $utf8 = New-Object Text.UTF8Encoding($false)
    $start = New-Object Diagnostics.ProcessStartInfo
    $start.FileName = $File
    $start.Arguments = $Arguments
    # Not the kit folder: gh must not pick a repository from the folder it happens to be in.
    $start.WorkingDirectory = [Environment]::SystemDirectory
    $start.UseShellExecute = $false
    $start.CreateNoWindow = $true
    $start.RedirectStandardInput = $true
    $start.RedirectStandardOutput = $true
    $start.RedirectStandardError = $true
    $start.StandardOutputEncoding = $utf8
    $start.StandardErrorEncoding = $utf8

    $process = $null
    try {
        # Only for the child: a black window opened later must still be able to ask questions.
        $before = $env:GH_PROMPT_DISABLED
        try {
            $env:GH_PROMPT_DISABLED = '1'
            $process = [Diagnostics.Process]::Start($start)
        }
        finally { $env:GH_PROMPT_DISABLED = $before }
        $process.StandardInput.Close()
        $out = $process.StandardOutput.ReadToEndAsync()
        $err = $process.StandardError.ReadToEndAsync()
        $clock = [Diagnostics.Stopwatch]::StartNew()
        $done = $process.WaitForExit($TimeoutMs)
        if ($done) {
            # A grandchild can keep the pipes open after the program has ended.
            $left = [int][Math]::Max(1000, $TimeoutMs - $clock.ElapsedMilliseconds)
            $done = [Threading.Tasks.Task]::WaitAll([Threading.Tasks.Task[]]@($out, $err), $left)
        }
        if (-not $done) { return @{ code = -1; out = ''; err = 'timeout' } }
        @{ code = $process.ExitCode; out = $out.Result; err = $err.Result }
    }
    catch { @{ code = -1; out = ''; err = 'start_failed' } }
    finally {
        if ($process) {
            try { if (-not $process.HasExited) { $process.Kill() } } catch { }
            $process.Dispose()
        }
    }
}

# $Arguments goes to the command line as it is: put nothing in it from outside that has not
# passed ConvertTo-RepoName.
function Invoke-Gh([string]$Arguments, [int]$TimeoutMs = 60000) {
    $gh = Find-Gh
    if (-not $gh) { return @{ code = -1; out = ''; err = 'gh_missing' } }
    Invoke-Program $gh $Arguments $TimeoutMs
}

function Remove-TokenLines([string]$Text) {
    (@($Text -split "`r?`n" | Where-Object { $_ -notmatch 'token|gh[a-z]_[A-Za-z0-9]|github_pat_' }) -join "`n").Trim()
}

# The error value for a finished Invoke-Gh result, $null when it succeeded.
function Get-GhError($Result) {
    if ($Result.code -eq 0) { return $null }
    $id = 'gh_failed'
    if ($Result.code -eq -1 -and $Result.err -cmatch '\A(gh_missing|timeout|start_failed)\z') { $id = $Result.err }
    # gh exits with 4 when a command needs a login.
    elseif ($Result.code -eq 4) { $id = 'not_logged_in' }
    # Only the token itself is masked: gh error texts that merely say "token" must stay readable.
    @{ id = $id; detail = ($Result.err -replace '(gh[a-z]_|github_pat_)[A-Za-z0-9_]+', '***').Trim() }
}

# The items of a JSON list; throws for anything else, so that it is never taken for "no items".
function ConvertFrom-JsonList([string]$Json) {
    if ($Json -notmatch '\A\s*\[') { throw 'not a JSON list' }
    $data = ConvertFrom-Json -InputObject $Json
    foreach ($item in $data) { $item }
}

# "2.62.0", or $null when gh is missing or does not run.
function Get-GhVersion {
    $result = Invoke-Gh '--version'
    if ($result.code -eq 0 -and $result.out -match 'gh version (\S+)') { $Matches[1] }
}

# gh's own default host: GH_HOST, else the only host it has a login for, else github.com.
function Select-DefaultHost($Hosts) {
    if ($env:GH_HOST) { return $env:GH_HOST }
    $known = @($Hosts | Sort-Object -Unique)
    if ($known.Count -eq 1) { return $known[0] }
    'github.com'
}

# @{ loggedIn; account; stale = @(logins); hasStale; defaultHost; error }
# defaultHost is $null when gh could not be asked and GH_HOST is not set.
# loggedIn follows the active account, like RUN.bat :CHECK_AUTH. Without --json (older gh)
# account is $null and stale is empty; hasStale still says that some stored login has failed.
function Get-AuthState {
    $state = @{ loggedIn = $false; account = $null; stale = @(); hasStale = $false; defaultHost = $env:GH_HOST; error = $null }
    $result = Invoke-Gh 'auth status --json hosts --jq ".hosts[][]|[.host,.login,.state,.active,.error]|@tsv"'
    if ($result.code -eq -1) {
        $state.error = Get-GhError $result
        return $state
    }
    if ($result.code -eq 0) {
        $rows = @(foreach ($line in ($result.out -split "`r?`n")) {
                $f = $line -split "`t"
                if ($f.Count -ne 5) { continue }
                # gh also says 'error' when GitHub never answered (proxy, firewall, outage, rate
                # limit). Only a login that GitHub itself refused is an expired one.
                $said = $f[2]
                if ($said -eq 'error' -and $f[4] -match '\A(Get|Post) "https?://|(\AHTTP |status code: )(407|429|5\d\d)\b|rate limit') { $said = 'unreachable' }
                @{ host = $f[0]; login = $f[1]; state = $said; active = ($f[3] -eq 'true') }
            })
        $state.defaultHost = Select-DefaultHost @($rows | ForEach-Object { $_.host })
        $active = @($rows | Where-Object { $_.active })
        if ($active.Count -gt 0 -and @($active | Where-Object { $_.state -ne 'success' }).Count -eq 0) {
            $main = @(@($active | Where-Object { $_.host -eq $state.defaultHost }) + $active)[0]
            $state.loggedIn = $true
            $state.account = $main.login
        }
        # 'timeout' and 'unreachable' are logins that could not be checked, not expired ones.
        $state.stale = @($rows | Where-Object { $_.state -eq 'error' } | ForEach-Object { $_.login })
        $state.hasStale = $state.stale.Count -gt 0
        foreach ($id in 'unreachable', 'timeout') {
            if (@($active | Where-Object { $_.state -eq $id }).Count -gt 0) { $state.error = @{ id = $id; detail = '' } }
        }
        return $state
    }
    # The same order as RUN.bat: --active decides; only a gh without it is judged by plain status.
    # A call without an exit code (timed out, not started) is an error, not "logged out".
    $active = Invoke-Gh 'auth status --active'
    if ($active.code -eq -1) {
        $state.error = Get-GhError $active
        return $state
    }
    $plain = Invoke-Gh 'auth status'
    if ($plain.code -eq -1) {
        $state.loggedIn = $active.code -eq 0
        $state.error = Get-GhError $plain
        return $state
    }
    # The plain status names each host on a line of its own.
    $state.defaultHost = Select-DefaultHost @(($plain.out + "`n" + $plain.err) -split "`r?`n" |
            Where-Object { $_ -match '\A[A-Za-z0-9][A-Za-z0-9.-]*\s*\z' } | ForEach-Object { $_.Trim() })
    if ($active.code -eq 0) {
        $state.loggedIn = $true
        $state.hasStale = $plain.code -ne 0
        return $state
    }
    $help = Invoke-Gh 'auth status --help'
    if ($help.code -eq -1) {
        $state.error = Get-GhError $help
        return $state
    }
    if (-not ($help.out + $help.err).Contains('--active')) { $state.loggedIn = $plain.code -eq 0 }
    $state
}

# @{ repos = @('owner/name', ...); error }. repos is $null when there is an error.
function Get-RepoList {
    $result = Invoke-Gh 'repo list --limit 100 --json nameWithOwner'
    $problem = Get-GhError $result
    if ($problem) { return @{ repos = $null; error = $problem } }
    try {
        $names = @(ConvertFrom-JsonList $result.out | ForEach-Object { [string]$_.nameWithOwner } | Where-Object { $_ })
        @{ repos = $names; error = $null }
    }
    catch { @{ repos = $null; error = @{ id = 'bad_output'; detail = '' } } }
}

# gh JSON of one tab -> @{ id; title; state; when; url } for each item. Throws on bad JSON.
# Titles are passed on as they are: the screen must show them as text, never as HTML.
# state: open|merged|closed|draft|latest|prerelease|success|failure|running, or '' for an
# ordinary release. url is https or $null.
function ConvertTo-RepoItems([string]$Tab, [string]$Json, [string]$Repo, [string]$DefaultHost = 'github.com') {
    # No release link rather than one to a guessed host.
    $releaseBase = $null
    $name = ConvertTo-RepoName $Repo $DefaultHost
    if ($name) {
        $parts = @($name -split '/')
        if ($parts.Count -eq 2) { $parts = @($DefaultHost) + $parts }
        if ($parts[0] -cmatch '\A[A-Za-z0-9][A-Za-z0-9.-]*\z') { $releaseBase = 'https://' + ($parts -join '/') + '/releases/tag/' }
    }
    foreach ($item in (ConvertFrom-JsonList $Json)) {
        $state = ''
        $url = [string]$item.url
        if ($Tab -eq 'pr' -or $Tab -eq 'issue') {
            $id = [string]$item.number
            $title = [string]$item.title
            $when = [string]$item.updatedAt
            $state = ([string]$item.state).ToLowerInvariant()
            if ($state -eq 'open' -and $item.isDraft) { $state = 'draft' }
        }
        elseif ($Tab -eq 'release') {
            $id = [string]$item.tagName
            $title = if ($item.name) { [string]$item.name } else { $id }
            # A draft has not been published: its publishedAt is empty or year 1.
            $when = [string]$item.publishedAt
            if ($item.isDraft -or -not $when) { $when = [string]$item.createdAt }
            if ($item.isDraft) { $state = 'draft' }
            elseif ($item.isPrerelease) { $state = 'prerelease' }
            elseif ($item.isLatest) { $state = 'latest' }
            $url = ''
            if ($releaseBase -and $id) { $url = $releaseBase + [Uri]::EscapeDataString($id).Replace('%2F', '/') }
        }
        else {
            $id = [string]$item.databaseId
            $title = [string]$item.displayTitle
            $when = [string]$item.createdAt
            if ($item.status -ne 'completed') { $state = 'running' }
            elseif ($item.conclusion -eq 'success') { $state = 'success' }
            elseif (@('failure', 'timed_out', 'startup_failure') -contains $item.conclusion) { $state = 'failure' }
            else { $state = 'closed' }
        }
        if ($url -notmatch '\Ahttps://') { $url = $null }
        @{ id = $id; title = $title; state = $state; when = $when; url = $url }
    }
}

# @{ items; error }. Tab: pr|issue|release|run. items is $null when there is an error.
# Pass $DefaultHost (defaultHost of Get-AuthState); without it gh is asked when it matters.
function Get-RepoItems([string]$Tab, [string]$Repo, [string]$DefaultHost) {
    $name = ConvertTo-RepoName $Repo $DefaultHost
    if (-not $name) { return @{ items = $null; error = @{ id = 'bad_repo'; detail = '' } } }
    $query = @{
        pr      = 'pr list --repo {0} --state all --limit 30 --json number,title,state,isDraft,url,updatedAt'
        issue   = 'issue list --repo {0} --state all --limit 30 --json number,title,state,url,updatedAt'
        release = 'release list --repo {0} --limit 30 --json tagName,name,isLatest,isDraft,isPrerelease,publishedAt,createdAt'
        run     = 'run list --repo {0} --limit 30 --json databaseId,displayTitle,status,conclusion,createdAt,url'
    }
    if (-not $query.ContainsKey($Tab)) { return @{ items = $null; error = @{ id = 'bad_tab'; detail = '' } } }
    # The host only matters to a release link and to a github.com address.
    if (-not $PSBoundParameters.ContainsKey('DefaultHost')) {
        $DefaultHost = 'github.com'
        if ($Tab -eq 'release' -or $Repo -match '://github\.com/') { $DefaultHost = (Get-AuthState).defaultHost }
    }
    $name = ConvertTo-RepoName $Repo $DefaultHost
    $result = Invoke-Gh ($query[$Tab] -f $name)
    $problem = Get-GhError $result
    if ($problem) { return @{ items = $null; error = $problem } }
    try { @{ items = @(ConvertTo-RepoItems $Tab $result.out $name $DefaultHost); error = $null } }
    catch { @{ items = $null; error = @{ id = 'bad_output'; detail = '' } } }
}

# Four entries @{ id = gh|git|net|auth; ok; detail }. detail: the version for gh and git
# ('missing' or 'broken' otherwise), the host pinged for net, the account name for auth
# ('gh_missing', 'timeout', ... when it could not be asked). auth also has stale and hasStale.
function Get-Diagnosis {
    $version = Get-GhVersion
    $detail = $version
    if (-not $version) { $detail = if (Find-Gh) { 'broken' } else { 'missing' } }
    @{ id = 'gh'; ok = [bool]$version; detail = $detail }

    $git = Find-Program 'git.exe'
    $ok = $false
    $detail = 'missing'
    if ($git) {
        $result = Invoke-Program $git '--version'
        $ok = $result.code -eq 0 -and $result.out -match 'git version (\S+)'
        $detail = if ($ok) { $Matches[1] } else { 'broken' }
    }
    @{ id = 'git'; ok = $ok; detail = $detail }

    # The same check as RUN.bat.
    $ping = Find-Program 'ping.exe'
    $ok = $false
    if ($ping) { $ok = (Invoke-Program $ping '-n 1 github.com').code -eq 0 }
    @{ id = 'net'; ok = $ok; detail = 'github.com' }

    $auth = Get-AuthState
    $detail = $auth.account
    if ($auth.error -and -not $auth.loggedIn) { $detail = $auth.error.id }
    @{ id = 'auth'; ok = $auth.loggedIn; detail = $detail; stale = $auth.stale; hasStale = $auth.hasStale }
}

# The file RUN.bat menu [16] writes, without any line that mentions a token.
# @{ path; error }. $Path is chosen by the caller, never taken from the window.
function Save-HelpLog([string]$Path) {
    # The Korean lines of RUN.bat, as character codes because this file is ASCII.
    $say = { -join [char[]]$args[0] }
    $head = 'GitHub CLI ' + (& $say 0xBB38,0xC81C) + ' ' + (& $say 0xD574,0xACB0) + ' ' + (& $say 0xC810,0xAC80) + ' ' + (& $say 0xACB0,0xACFC)
    $label = (& $say 0xB85C,0xADF8,0xC778) + ' ' + (& $say 0xC0C1,0xD0DC) + ': '
    $loggedIn = & $say 0xB85C,0xADF8,0xC778,0xB428
    $loggedOut = (& $say 0xB85C,0xADF8,0xC778) + ' ' + (& $say 0xC548) + ' ' + (& $say 0xB428)
    # "An account with an expired login exists."
    $staleLine = (& $say 0xB85C,0xADF8,0xC778,0xC774) + ' ' + (& $say 0xB9CC,0xB8CC,0xB41C) + ' ' + (& $say 0xACC4,0xC815,0xC774) + ' ' + (& $say 0xC788,0xC2B5,0xB2C8,0xB2E4) + '.'

    $auth = Get-AuthState
    $version = Invoke-Gh '--version'
    $status = Invoke-Gh 'auth status'
    $lines = @($head)
    if ($version.code -ne -1) { $lines += $version.out + $version.err } else { $lines += $version.err }
    $lines += ''
    $lines += $label + $(if ($auth.loggedIn) { $loggedIn } else { $loggedOut })
    # RUN.bat warns only next to a working login.
    if ($auth.loggedIn -and $auth.hasStale) { $lines += $staleLine }
    $lines += '[auth status]'
    if ($status.code -ne -1) { $lines += $status.out + $status.err } else { $lines += $status.err }

    $text = (Remove-TokenLines ($lines -join "`n")) -replace "`n", "`r`n"
    try {
        [IO.File]::WriteAllText($Path, $text + "`r`n", (New-Object Text.UTF8Encoding($false)))
        @{ path = $Path; error = $null }
    }
    catch { @{ path = $null; error = @{ id = 'write_failed'; detail = $_.Exception.Message } } }
}

# @{ installed; dirs = @(); extraDirs = @() }, by the rules of UNINSTALL.bat: dirs are the
# folders it deletes; extraDirs are folders the user chose outside them, which it only keeps.
function Get-UninstallInfo {
    $dirs = @()
    foreach ($place in @(
            @($env:APPDATA, 'GitHub CLI'),
            @($env:USERPROFILE, '.config\gh'),
            @($env:LOCALAPPDATA, 'GitHub CLI'),
            @($env:USERPROFILE, '.local\share\gh'),
            @($env:USERPROFILE, '.local\state\gh'))) {
        if (-not $place[0]) { continue }
        $dir = $place[0].TrimEnd('\') + '\' + $place[1]
        if (Test-Path -LiteralPath $dir) { $dirs += $dir }
    }

    $chosen = @()
    if ($env:GH_CONFIG_DIR) { $chosen += $env:GH_CONFIG_DIR }
    if ($env:XDG_CONFIG_HOME) { $chosen += $env:XDG_CONFIG_HOME.TrimEnd('\') + '\gh' }
    $extra = @()
    foreach ($dir in $chosen) {
        # Not Test-Path: a value typed with quotes would make it write an error.
        if (-not [IO.Directory]::Exists($dir)) { continue }
        $full = [IO.Path]::GetFullPath($dir).TrimEnd('\') + '\'
        $deleted = @($dirs | Where-Object { $full.StartsWith($_ + '\', [StringComparison]::OrdinalIgnoreCase) })
        if ($deleted.Count -eq 0) { $extra += $dir }
    }
    @{ installed = [bool](Find-Gh); dirs = $dirs; extraDirs = $extra }
}
