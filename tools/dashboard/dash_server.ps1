# The local server behind the dashboard window. ASCII only, Windows PowerShell 5.1.
# Started by open.bat with DASH_DIR (work folder), KIT_ROOT and DASH_SCREEN (home|install|uninstall).
# The token, Host, CSP and lifetime handling follow tools/dashboard/dash_server.ps1 of
# sodam-ai/Dev_One-Click_Setting_Kit (Apache-2.0), see NOTICE.
# For tests: GHKIT_BROWSER (program to use, 'none' = there is none), GHKIT_SERVER_ONLY=1 (no window;
# black windows and links are written to DASH_DIR\lastopen.txt instead of being opened).
#
# This server can start an uninstall: it listens on 127.0.0.1 only, asks every request for the
# token, and no text of a request ever reaches a command line except a checked repository name in
# the GH_REPO variable.
$ErrorActionPreference = 'Stop'
$dir = $env:DASH_DIR
if (-not $dir -or -not [IO.Directory]::Exists($dir)) { exit 1 }

$utf8 = New-Object Text.UTF8Encoding($false)
$cmd = "$env:SystemRoot\System32\cmd.exe"
$serverOnly = $env:GHKIT_SERVER_ONLY -eq '1'
$reason = 'start-failed'    # what open.bat is told when there is no window
$failed = $false
$listener = $null
$browser = $null
$jobs = New-Object Collections.ArrayList
$script:run = $null         # the cmd process of the current or last install/uninstall
$script:runSeq = 0
$script:act = $null
$script:logFile = $null
$script:before = $null      # gh version before and after that run
$script:after = $null
$script:endedAt = $null
$script:lastSeen = Get-Date
$script:byeAt = $null
$script:quit = $false
$script:loaded = $false      # true once the page has been asked for
$script:lock = $null         # held while a run of this server goes on

# Moved into place whole: open.bat reads it as soon as it exists.
function Write-Mark([string]$name, [string]$text) {
    $file = Join-Path $dir $name
    try { [IO.File]::WriteAllText("$file.tmp", $text); [IO.File]::Move("$file.tmp", $file) } catch { }
}

function Send-Reply($ctx, [int]$code, [string]$body, [string]$type = 'application/json') {
    try {
        $bytes = [Text.Encoding]::UTF8.GetBytes($body)
        $response = $ctx.Response
        $response.StatusCode = $code
        $response.ContentType = "$type; charset=utf-8"
        $response.Headers.Add('Cache-Control', 'no-store')
        $response.Headers.Add('X-Content-Type-Options', 'nosniff')
        $response.Headers.Add('Referrer-Policy', 'no-referrer')
        $response.ContentLength64 = $bytes.Length
        $response.OutputStream.Write($bytes, 0, $bytes.Length)
        $response.OutputStream.Close()
    }
    catch { try { $ctx.Response.Abort() } catch { } }    # the window went away
}

function Send-Json($ctx, [int]$code, $data) {
    Send-Reply $ctx $code (ConvertTo-Json -InputObject $data -Compress -Depth 6)
}

# ConvertTo-Json writes a function that returned nothing as {}, which a screen would take for a
# version. This gives a real null.
function Get-Version {
    $found = Get-GhVersion
    if ($found) { "$found" } else { $null }
}

# gh can take minutes when the PC is offline, so every request that runs it is answered from a
# worker thread and the loop below stays free for ping, log and quit.
$work = {
    param($ctx, [string]$route, $data, $shared, [string]$libText)
    try {
        . ([scriptblock]::Create($libText))
        if ($route -eq 'status') {
            $auth = Get-AuthState
            $shared['host'] = $auth.defaultHost
            $ping = Find-Program 'ping.exe'
            $net = $false
            if ($ping) { $net = (Invoke-Program $ping '-n 1 github.com').code -eq 0 }
            $reply = @{ ghVersion = (Get-Version); loggedIn = $auth.loggedIn; account = $auth.account
                stale = @($auth.stale); hasStale = $auth.hasStale; error = $auth.error
                net = $net; running = $data.running
            }
        }
        elseif ($route -eq 'diagnose') { $reply = @{ items = @(Get-Diagnosis) } }
        elseif ($route -eq 'savelog') { $reply = Save-HelpLog $data.path }
        elseif ($route -eq 'repos') { $reply = Get-RepoList }
        else {
            if (-not $shared.ContainsKey('host')) { $shared['host'] = (Get-AuthState).defaultHost }
            $reply = Get-RepoItems $data.tab $data.repo $shared['host']
            # Only these links may be opened later.
            foreach ($item in $reply.items) { if ($item.url) { $shared.urls[$item.url] = $true } }
        }
        Send-Json $ctx 200 $reply
    }
    catch { Send-Json $ctx 500 @{ err = 'server' } }
}

function Start-Work($ctx, [string]$route, $data) {
    $shell = [PowerShell]::Create()
    $shell.RunspacePool = $pool
    [void]$shell.AddScript($work.ToString()).AddArgument($ctx).AddArgument($route).AddArgument($data).AddArgument($shared).AddArgument($libText)
    [void]$jobs.Add(@{ shell = $shell; handle = $shell.BeginInvoke() })
}

function Remove-DoneJobs {
    foreach ($job in @($jobs)) {
        if (-not $job.handle.IsCompleted) { continue }
        try { [void]$job.shell.EndInvoke($job.handle) } catch { }
        $job.shell.Dispose()
        $jobs.Remove($job)
    }
}

# What an installer added to PATH since this server started. The PATH it was started with stays
# in front.
function Update-Path {
    if ($env:GHKIT_NO_PATH_REFRESH -eq '1') { return }
    $parts = New-Object Collections.ArrayList
    foreach ($source in $env:PATH, [Environment]::GetEnvironmentVariable('Path', 'Machine'), [Environment]::GetEnvironmentVariable('Path', 'User')) {
        foreach ($part in ([Environment]::ExpandEnvironmentVariables([string]$source) -split ';')) {
            if ($part -and -not $parts.Contains($part)) { [void]$parts.Add($part) }
        }
    }
    $env:PATH = $parts -join ';'
}

function Test-Running { $null -ne $script:run -and $null -eq $script:endedAt }

function Update-Run {
    if (-not (Test-Running) -or -not $script:run.HasExited) { return }
    Update-Path
    $script:after = Get-Version
    $shared.Remove('host')    # logins may be gone now
    $script:endedAt = Get-Date
    Unlock-Run
}

# One run at a time for this user, whichever window asks. The file is in the temp folder, beside the
# work folders. Windows closes it if this server dies, and the bat does not inherit it.
function Lock-Run {
    try {
        $script:lock = [IO.File]::Open("$(Split-Path -Parent $dir)\ghkit-run.lock", 'OpenOrCreate', 'ReadWrite', 'None')
        $true
    }
    catch [IO.IOException] { $false }
}
function Unlock-Run {
    if ($script:lock) { $script:lock.Dispose(); $script:lock = $null }
}

# $arguments are constants of this file.
function Start-Run([string]$act, [string]$bat, [string]$arguments) {
    Update-Path
    $script:runSeq++
    $script:act = $act
    $script:before = Get-Version
    $script:after = $null
    $script:logFile = Join-Path $dir "run-$($script:runSeq).log"
    $start = New-Object Diagnostics.ProcessStartInfo
    $start.FileName = $cmd
    # "call exit", or an "exit /b N" inside a block of the bat would end as 0. The bat itself is not
    # "call"ed: call reads the path twice and breaks a folder name with ^ or %.
    $start.Arguments = "/d /s /c `"`"$kit\$bat`" $arguments >`"$($script:logFile)`" 2>&1 & call exit %^errorlevel%`""
    $start.WorkingDirectory = [Environment]::SystemDirectory
    $start.UseShellExecute = $false
    $start.CreateNoWindow = $true
    $start.RedirectStandardInput = $true
    try { $process = [Diagnostics.Process]::Start($start) }
    catch { Unlock-Run; throw }
    $process.StandardInput.Close()
    $script:run = $process
    $script:endedAt = $null
}

# New lines of the run log from byte $from: whole lines while it runs, at most 256 KB a time.
function Read-Log([long]$from) {
    Update-Run
    $running = Test-Running
    $text = ''
    $off = 0
    if ($script:logFile -and [IO.File]::Exists($script:logFile)) {
        $stream = New-Object IO.FileStream($script:logFile, 'Open', 'Read', 'ReadWrite')
        try {
            $off = [Math]::Min([Math]::Max([long]0, $from), $stream.Length)
            $count = [int][Math]::Min([long]262144, $stream.Length - $off)
            if ($count -gt 0) {
                $stream.Position = $off
                $bytes = New-Object byte[] $count
                $read = $stream.Read($bytes, 0, $count)
                $end = [Array]::LastIndexOf($bytes, [byte]10, $read - 1) + 1
                if ((-not $running -and $off + $read -eq $stream.Length) -or ($end -eq 0 -and $read -eq 262144)) { $end = $read }
                $text = $utf8.GetString($bytes, 0, $end)
                $off += $end
            }
        }
        finally { $stream.Dispose() }
    }
    $rc = $null
    if ($script:run -and -not $running) { $rc = $script:run.ExitCode }
    @{ off = $off; text = $text; running = $running; rc = $rc; act = $script:act; before = $script:before; after = $script:after }
}

# A black window on RUN.bat menu $number. $repo has passed ConvertTo-RepoName, or is ''.
function Open-Menu([int]$number, [string]$repo) {
    # GH_PROMPT_DISABLED is set here for a moment whenever gh is asked: the window must not get it,
    # or gh would refuse to ask its questions.
    # No "call" (see Start-Run).
    $arguments = "/d /s /c `"set `"GH_PROMPT_DISABLED=`"& `"$kit\RUN.bat`" --menu $number`""
    $old = $env:GH_REPO
    try {
        if ($repo) { $env:GH_REPO = $repo }
        if ($serverOnly) {
            [IO.File]::WriteAllText("$dir\lastopen.txt", "menu $number $env:GH_REPO`r`ncmd $arguments`r`n", $utf8)
            return
        }
        $start = New-Object Diagnostics.ProcessStartInfo
        $start.FileName = $cmd
        $start.Arguments = $arguments
        $start.WorkingDirectory = [Environment]::SystemDirectory
        $start.UseShellExecute = $true    # a window of its own, not the hidden console of this server
        [void][Diagnostics.Process]::Start($start)
    }
    finally { $env:GH_REPO = $old }
}

# $url is one that a list of this server has shown.
function Open-Link([string]$url) {
    if ($serverOnly) {
        [IO.File]::WriteAllText("$dir\lastopen.txt", "url $url`r`n", $utf8)
        return
    }
    $start = New-Object Diagnostics.ProcessStartInfo
    $start.FileName = $url
    $start.UseShellExecute = $true
    [void][Diagnostics.Process]::Start($start)
}

function Find-Browser {
    if ($env:GHKIT_BROWSER) {
        if ($env:GHKIT_BROWSER -ne 'none' -and [IO.File]::Exists($env:GHKIT_BROWSER)) { $env:GHKIT_BROWSER }
        return
    }
    foreach ($program in 'Microsoft\Edge\Application\msedge.exe', 'Google\Chrome\Application\chrome.exe') {
        foreach ($root in $env:ProgramFiles, ${env:ProgramFiles(x86)}, $env:LOCALAPPDATA) {
            if ($root -and [IO.File]::Exists("$root\$program")) { return "$root\$program" }
        }
    }
}

function Get-RandomHex([int]$count) {
    $bytes = New-Object byte[] $count
    $random = [Security.Cryptography.RandomNumberGenerator]::Create()
    $random.GetBytes($bytes)
    $random.Dispose()
    -join ($bytes | ForEach-Object { $_.ToString('x2') })
}

# Ordinal: -ceq would call 'YES' plus an invisible character equal to 'YES'.
function Test-Exact($value, [string]$expected) {
    $value -is [string] -and [string]::Equals($value, $expected, [StringComparison]::Ordinal)
}

# The request body as text, $null when it is longer than any request of the screen.
function Read-Body($request) {
    $limit = 4096
    if ($request.ContentLength64 -gt $limit) { return $null }
    $buffer = New-Object byte[] ($limit + 1)
    $total = 0
    while ($total -le $limit) {
        $count = $request.InputStream.Read($buffer, $total, $buffer.Length - $total)
        if ($count -le 0) { break }
        $total += $count
    }
    if ($total -gt $limit) { return $null }
    $utf8.GetString($buffer, 0, $total)
}

function Invoke-Post($ctx, [string]$path) {
    $text = Read-Body $ctx.Request
    if ($null -eq $text) { Send-Json $ctx 413 @{ err = 'body' }; return }
    $body = $null
    if ($text) {
        try {
            if ($text -notmatch '\A\s*\{') { throw 'not an object' }
            $body = ConvertFrom-Json -InputObject $text
        }
        catch { Send-Json $ctx 400 @{ err = 'body' }; return }
    }

    if ($path -ceq '/api/run') {
        if (Test-Exact $body.act 'install') { $bat = 'INSTALL.bat'; $arguments = '--gui' }
        elseif (Test-Exact $body.act 'uninstall') {
            if (-not (Test-Exact $body.confirm 'YES')) { Send-Json $ctx 400 @{ err = 'confirm' }; return }
            $bat = 'UNINSTALL.bat'
            $arguments = '--gui YES backup'    # the backup always happens
        }
        else { Send-Json $ctx 400 @{ err = 'act' }; return }
        Update-Run
        if ((Test-Running) -or -not (Lock-Run)) { Send-Json $ctx 409 @{ err = 'busy' }; return }
        Start-Run ([string]$body.act) $bat $arguments
        Send-Json $ctx 200 @{ ok = $true }
    }
    elseif ($path -ceq '/api/menu') {
        $menu = [string]$body.menu
        if ($menu -cnotmatch '\A([1-9]|1[0-3]|15|17)\z') { Send-Json $ctx 400 @{ err = 'menu' }; return }
        $repo = ''
        if ($null -ne $body.repo -and -not (Test-Exact $body.repo '')) {
            if ($body.repo -is [string]) { $repo = ConvertTo-RepoName $body.repo $shared['host'] }
            if (-not $repo) { Send-Json $ctx 400 @{ err = 'repo' }; return }
        }
        Open-Menu ([int]$menu) $repo
        Send-Json $ctx 200 @{ ok = $true }
    }
    elseif ($path -ceq '/api/open') {
        if ($body.url -isnot [string] -or -not $shared.urls.ContainsKey($body.url)) { Send-Json $ctx 400 @{ err = 'url' }; return }
        Open-Link $body.url
        Send-Json $ctx 200 @{ ok = $true }
    }
    elseif ($path -ceq '/api/savelog') { Start-Work $ctx 'savelog' @{ path = "$kit\gh-help-log.txt" } }
    else {
        $script:quit = $true    # a run in progress is finished first
        Send-Json $ctx 200 @{ ok = $true }
    }
}

function Invoke-Request($ctx) {
    $request = $ctx.Request
    $key = $request.QueryString['k']
    if (-not $key) { $key = $request.Headers['X-Kit-Token'] }
    if (-not [Net.IPAddress]::IsLoopback($request.RemoteEndPoint.Address) -or
        -not (Test-Exact $request.Headers['Host'] "127.0.0.1:$port") -or
        -not (Test-Exact $key $token)) {
        Send-Json $ctx 403 @{ err = 'auth' }
        return
    }
    $script:lastSeen = Get-Date
    $path = $request.Url.AbsolutePath
    $get = $request.HttpMethod -ceq 'GET'

    if ($path -ceq '/') {
        if (-not $get) { Send-Json $ctx 405 @{ err = 'method' }; return }
        $script:byeAt = $null    # a reload
        $nonce = Get-RandomHex 16
        $html = $page.Replace('__KIT_TOKEN__', $token).Replace('__KIT_NONCE__', $nonce).Replace('__KIT_SCREEN__', $screen)
        $ctx.Response.Headers.Add('Content-Security-Policy', "default-src 'none'; script-src 'nonce-$nonce'; style-src 'unsafe-inline'; img-src data:; connect-src 'self'; base-uri 'none'; form-action 'none'; frame-ancestors 'none'")
        Send-Reply $ctx 200 $html 'text/html'
        if (-not $script:loaded) { Set-Ready }
        return
    }
    # Any method: a closing page can only send a beacon, which is a POST.
    if ($path -ceq '/api/ping') { $script:byeAt = $null; Send-Json $ctx 200 @{ ok = $true }; return }
    if ($path -ceq '/api/bye') { $script:byeAt = Get-Date; Send-Json $ctx 200 @{ ok = $true }; return }

    if (@('/api/run', '/api/menu', '/api/open', '/api/savelog', '/api/quit') -ccontains $path) {
        if ($request.HttpMethod -cne 'POST') { Send-Json $ctx 405 @{ err = 'method' }; return }
        Invoke-Post $ctx $path
        return
    }
    if (@('/api/status', '/api/diagnose', '/api/repos', '/api/items', '/api/uninstall-info', '/api/log') -cnotcontains $path) {
        Send-Json $ctx 404 @{ err = 'route' }
        return
    }
    if (-not $get) { Send-Json $ctx 405 @{ err = 'method' }; return }
    if ($path -ceq '/api/status') { Update-Run; Start-Work $ctx 'status' @{ running = (Test-Running) } }
    elseif ($path -ceq '/api/diagnose') { Start-Work $ctx 'diagnose' $null }
    elseif ($path -ceq '/api/repos') { Start-Work $ctx 'repos' $null }
    elseif ($path -ceq '/api/items') {
        Start-Work $ctx 'items' @{ repo = [string]$request.QueryString['repo']; tab = [string]$request.QueryString['tab'] }
    }
    elseif ($path -ceq '/api/uninstall-info') { Send-Json $ctx 200 (Get-UninstallInfo) }
    else {
        $from = [long]0
        [void][long]::TryParse([string]$request.QueryString['from'], [ref]$from)
        Send-Json $ctx 200 (Read-Log $from)
    }
}

# open.bat stops waiting and leaves the bat here: only once there is a window to leave it to.
function Set-Ready {
    $script:loaded = $true
    Write-Mark 'ready' "$port $token"
}

# The window this server opened, with its own profile.
function Stop-Browser {
    if (-not $browser -or $browser.HasExited) { return }
    try { & "$env:SystemRoot\System32\taskkill.exe" /PID $browser.Id /T /F | Out-Null } catch { }
    Start-Sleep -Milliseconds 500
}

function Test-Exit {
    # A run is always finished, whatever the window does.
    if (Test-Running) { return $false }
    if ([IO.File]::Exists("$dir\abort")) { return $true }    # open.bat gave up
    $now = Get-Date
    # Time for the window to read the end of the run log.
    if ($script:endedAt -and ($now - $script:endedAt).TotalSeconds -lt 3) { return $false }
    if ($script:quit) { return $true }
    if ($script:byeAt -and ($now - $script:byeAt).TotalSeconds -gt 6) { return $true }
    $idle = ($now - $script:lastSeen).TotalSeconds
    if ($script:loaded -and $browser -and $browser.HasExited -and $idle -gt 15) { return $true }
    $idle -gt 300
}

try {
    # By full path: a PSModulePath left by PowerShell 7 would offer modules that do not load here.
    $modules = [string[]]("$PSHOME\Modules\Microsoft.PowerShell.Utility", "$PSHOME\Modules\Microsoft.PowerShell.Management")
    Import-Module $modules
    $libText = [IO.File]::ReadAllText("$PSScriptRoot\kit_lib.ps1")
    . ([scriptblock]::Create($libText))
    $kit = $env:KIT_ROOT
    if (-not $kit) { $kit = [IO.Path]::GetFullPath("$PSScriptRoot\..\..") }
    $kit = $kit.TrimEnd('\')
    $screen = 'home'
    foreach ($name in 'install', 'uninstall') { if (Test-Exact $env:DASH_SCREEN $name) { $screen = $name } }

    $reason = 'page-missing'
    $page = [IO.File]::ReadAllText("$PSScriptRoot\dashboard.html", [Text.Encoding]::UTF8)
    if (-not $page.Contains('__KIT_TOKEN__')) { throw 'no page' }

    $exe = $null
    if (-not $serverOnly) {
        $reason = 'no-browser'
        $exe = Find-Browser
        if (-not $exe) { throw 'no browser' }
    }

    $reason = 'no-port'
    $token = Get-RandomHex 32
    for ($try = 0; $try -lt 40 -and -not $listener; $try++) {
        $port = Get-Random -Minimum 20000 -Maximum 60000
        $candidate = New-Object Net.HttpListener
        $candidate.Prefixes.Add("http://127.0.0.1:$port/")
        $candidate.IgnoreWriteExceptions = $true
        try { $candidate.Start(); $listener = $candidate } catch { $candidate.Close() }
    }
    if (-not $listener) { throw 'no port' }

    $reason = 'start-failed'
    Update-Path
    $shared = [Collections.Hashtable]::Synchronized(@{})
    $shared.urls = [Collections.Hashtable]::Synchronized((New-Object Collections.Hashtable([StringComparer]::Ordinal)))
    $session = [Management.Automation.Runspaces.InitialSessionState]::CreateDefault()
    $session.ImportPSModule($modules)
    foreach ($name in 'Send-Reply', 'Send-Json', 'Get-Version') {
        $session.Commands.Add((New-Object Management.Automation.Runspaces.SessionStateFunctionEntry($name, (Get-Item "function:$name").Definition)))
    }
    $pool = [Management.Automation.Runspaces.RunspaceFactory]::CreateRunspacePool(1, 4, $session, $Host)
    $pool.Open()

    if ([IO.File]::Exists("$dir\abort")) { return }
    if ($exe) {
        $start = New-Object Diagnostics.ProcessStartInfo
        $start.FileName = $exe
        $start.Arguments = "--app=http://127.0.0.1:$port/?k=$token --user-data-dir=`"$dir\profile`" --no-first-run --no-default-browser-check --disable-features=msImplicitSignin --window-size=1200,900"
        $start.UseShellExecute = $false
        $start.CreateNoWindow = $true
        $browser = [Diagnostics.Process]::Start($start)
    }
    $script:lastSeen = Get-Date
    # open.bat waits 30 s: a window that shows nothing has to be given up before that.
    $pageBy = (Get-Date).AddSeconds(20)
    if ($serverOnly) { Set-Ready }

    $next = $listener.BeginGetContext($null, $null)
    while ($true) {
        Update-Run
        Remove-DoneJobs
        if (Test-Exit) { break }
        if (-not $script:loaded -and (Get-Date) -gt $pageBy) { $reason = 'no-page'; throw 'no page load' }
        if (-not $next.AsyncWaitHandle.WaitOne(200)) { continue }
        $ctx = $null
        try {
            $ctx = $listener.EndGetContext($next)
            Invoke-Request $ctx
        }
        catch { if ($ctx) { Send-Json $ctx 500 @{ err = 'server' } } }    # no details leave the server
        $next = $listener.BeginGetContext($null, $null)
    }
}
catch {
    $failed = $true
    if (-not (Test-Running)) { Stop-Browser }
    Write-Mark 'fail' $reason
}
finally {
    Start-Sleep -Milliseconds 300    # let the last answer leave
    if ($listener) { try { $listener.Close() } catch { } }
    # A run that is still going (only after an error here) keeps its log folder.
    if (-not (Test-Running)) {
        Stop-Browser
        # After a failure open.bat reads the reason first and removes the folder itself.
        if (-not $failed -and (Split-Path -Leaf $dir) -like 'ghkit-dash-*') {
            foreach ($try in 1..5) {
                try { [IO.Directory]::Delete($dir, $true); break } catch { Start-Sleep -Milliseconds 300 }
            }
        }
    }
}
# A worker may still be waiting for gh: do not wait for it.
[Environment]::Exit(0)
