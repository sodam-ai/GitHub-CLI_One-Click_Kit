# The local server behind the dashboard window: who may ask, what may be asked, runs and exit.
# Everything runs in the sandbox with fakes; no window and no browser is ever opened. ASCII only.

$utf8 = New-Object Text.UTF8Encoding($false)
$one = 'github.com|alice|success'
$korean = Get-Text 0xD55C,0xAE00

function Read-Fake($sb) { [IO.File]::ReadAllText($sb.FakeLog) }

# ---- who may ask -------------------------------------------------------------------------
$sb = New-Sandbox
$s = Start-TestServer $sb 'home' @{ FAKE_ACCOUNTS=$one }
Assert-Equal (Get-Code "$($s.base)/api/status") 403 'no token'
Assert-Equal (Get-Code "$($s.base)/api/status?k=wrong") 403 'wrong token'
Assert-Equal (Get-Code "$($s.base)/api/status?k=$($s.token.ToUpperInvariant())") 403 'the token is case sensitive'
Assert-Equal (Get-Code "$($s.base)/api/status?k=$($s.token)" @{Host='evil.example'}) 403 'wrong host'
Assert-Equal (Get-Code "$($s.base)/api/status?k=$($s.token)" @{Host="localhost:$($s.port)"}) 403 'localhost is not the host'
Assert-Equal (Get-Code "$($s.base)/") 403 'the screen needs the token too'
Assert-Equal (Get-Code "$($s.base)/api/ping?k=$($s.token)") 200 'token in the address'
Assert-Equal (Get-Api $s '/api/ping').body.ok $true 'token in the header'
Assert-True ($s.token -cmatch '\A[0-9a-f]{64}\z') 'the token is 32 random bytes'

# Another address of this PC, with the right token and Host, is still not this PC's own window.
$other = @([Net.NetworkInformation.NetworkInterface]::GetAllNetworkInterfaces() |
        Where-Object { $_.OperationalStatus -eq 'Up' -and $_.NetworkInterfaceType -ne 'Loopback' } |
        ForEach-Object { $_.GetIPProperties().UnicastAddresses } |
        Where-Object { $_.Address.AddressFamily -eq 'InterNetwork' } | ForEach-Object { $_.Address.ToString() })
if ($other.Count -gt 0) {
    $code = 0
    try { $code = Get-Code "http://$($other[0]):$($s.port)/api/ping?k=$($s.token)" @{Host="127.0.0.1:$($s.port)"} } catch { }
    Assert-True ($code -ne 200) 'not served on another address'
}

# ---- the screen --------------------------------------------------------------------------
$page = Invoke-Http 'GET' "$($s.base)/?k=$($s.token)" '' $null
Assert-Equal $page.code 200 'screen'
Assert-True ($page.headers['Content-Type'] -like 'text/html*utf-8') 'screen: html, UTF-8'
Assert-True (-not $page.text.Contains('__KIT_')) 'screen: every placeholder is filled in'
Assert-True ($page.text.Contains($s.token) -and $page.text.Contains('data-start="home"')) 'screen: token and screen name'
$csp = $page.headers['Content-Security-Policy']
Assert-True ($csp -cmatch "script-src 'nonce-([A-Za-z0-9+/=]+)'") 'CSP with a nonce'
$nonce = $Matches[1]
Assert-True ($page.text.Contains("nonce=`"$nonce`"")) 'the script carries that nonce'
Assert-True ($csp.StartsWith("default-src 'none';")) 'CSP denies by default'
$again = (Invoke-Http 'GET' "$($s.base)/?k=$($s.token)" '' $null).headers['Content-Security-Policy']
Assert-True ($again -ne $csp) 'a new nonce for every response'
Assert-True ($null -eq $page.headers['Access-Control-Allow-Origin']) 'no CORS header'
Assert-Equal $page.headers['Referrer-Policy'] 'no-referrer' 'the address with the token is not passed on'

# ---- what may be asked -------------------------------------------------------------------
foreach ($path in '/api/run', '/api/menu', '/api/open', '/api/savelog', '/api/quit') {
    Assert-Equal (Get-Api $s $path).code 405 "$path needs POST"
}
Assert-Equal (Get-Api $s '/api/nothing').code 404 'unknown api'
Assert-Equal (Get-Api $s '/nothing').code 404 'unknown path'
Assert-Equal (Post $s '/api/menu' ('{"menu":"3","repo":"' + ('a' * 5000) + '"}')).code 413 'body too long'
$bad = Post $s '/api/menu' 'not json {'
Assert-Equal $bad.code 400 'body that is not JSON'
Assert-True (-not $bad.text.Contains('Exception') -and -not $bad.text.Contains($sb.Root)) 'errors say nothing about the PC'
foreach ($menu in '99', '0', '14', '16', '18', '3 & calc', ('3' + "`n"), '') {
    Assert-Equal (Post $s '/api/menu' @{menu=$menu}).code 400 "menu allow-list: <$menu>"
}
foreach ($repo in 'a/b & calc', 'a/b"', 'a/b%PATH%', ('a/b' + "`n"), '../..', 'a') {
    Assert-Equal (Post $s '/api/menu' @{menu='3'; repo=$repo}).code 400 "repo injection: <$repo>"
}
Assert-True (-not (Test-Path -LiteralPath "$($s.dir)\lastopen.txt")) 'nothing refused was opened'
Assert-Equal (Post $s '/api/open' @{url='https://example.com/'}).code 400 'unknown url'
Assert-Equal (Post $s '/api/run' @{act='uninstall'; confirm='no'; backup=$true}).code 400 'server re-checks YES'
foreach ($confirm in 'yes', 'YES ', ('YES' + [char]0x00AD), $null) {
    Assert-Equal (Post $s '/api/run' @{act='uninstall'; confirm=$confirm; backup=$true}).code 400 "confirm must be exactly YES: <$confirm>"
}
Assert-Equal (Post $s '/api/run' '{"act":"uninstall","confirm":["YES"],"backup":true}').code 400 'confirm must be a string'
foreach ($act in 'x', 'install & calc', 'INSTALL', '') {
    Assert-Equal (Post $s '/api/run' @{act=$act}).code 400 "act allow-list: <$act>"
}
Assert-True ((Read-Fake $sb) -notmatch 'winget') 'no refused request reached a bat'

# ---- state and lists ---------------------------------------------------------------------
$status = (Get-Api $s '/api/status').body
Assert-Equal $status.ghVersion '2.99.0' 'status: gh version'
Assert-Equal $status.loggedIn $true 'status: logged in'
Assert-Equal $status.account 'alice' 'status: account'
Assert-Equal @($status.stale).Count 0 'status: no stale account'
Assert-Equal $status.net $true 'status: network'
Assert-Equal $status.running $false 'status: nothing running'
$diagnose = (Get-Api $s '/api/diagnose').body
Assert-Equal (($diagnose.items | ForEach-Object { $_.id }) -join ',') 'gh,git,net,auth' 'diagnose: four items'
$saved = (Post $s '/api/savelog' @{}).body
Assert-Equal $saved.path "$($sb.Kit)\gh-help-log.txt" 'savelog: in the kit folder'
Assert-True (Test-Path -LiteralPath "$($sb.Kit)\gh-help-log.txt") 'savelog: written'
$info = (Get-Api $s '/api/uninstall-info').body
Assert-Equal $info.installed $true 'uninstall-info: installed'
Assert-True (@($info.dirs) -contains "$($sb.AppData)\GitHub CLI") 'uninstall-info: folders'
Assert-Equal @($info.extraDirs).Count 0 'uninstall-info: no extra folder'
Assert-Equal (Get-Api $s '/api/log?from=0').body.running $false 'log before any run'
Stop-TestServer $s
Assert-True $s.proc.HasExited 'quit ends an idle server'
Assert-True (-not (Test-Path -LiteralPath $s.dir)) 'its work folder is deleted'

# gh is not installed: "nothing" is null, not an empty object the screen would take for a value.
$sb = New-Sandbox
$s = Start-TestServer $sb 'home' @{}
Rename-Item -LiteralPath "$($sb.Bin)\gh.exe" -NewName 'gh.exe.removed'
$status = Get-Api $s '/api/status'
Assert-True ($status.text.Contains('"ghVersion":null') -and $status.text.Contains('"account":null')) 'no gh: null version and account'
Assert-Equal $status.body.loggedIn $false 'no gh: not logged in'
Assert-Equal (Get-Api $s '/api/uninstall-info').body.installed $false 'no gh: not installed'
Assert-Equal (Get-Api $s '/api/repos').body.error.id 'gh_missing' 'no gh: the list says so'
Post $s '/api/run' @{act='install'} | Out-Null
Assert-True (Wait-Log $s '##STEP:install:ok') 'no gh: install runs'
$until = (Get-Date).AddSeconds(20)
do { Start-Sleep -Milliseconds 200; $log = Get-Api $s '/api/log?from=0' } while ($log.body.running -and (Get-Date) -lt $until)
Assert-True ($log.text.Contains('"before":null') -and $log.body.after -eq '2.99.0') 'no gh: before is null, after is the new version'
Stop-TestServer $s

# ---- lists, links and black windows ------------------------------------------------------
$sb = New-Sandbox
$json = New-Item -ItemType Directory -Path "$($sb.Root)\json"
$title = "<script>`"'$korean"
$items = '[{"number":7,"title":"<script>\"''' + $korean + '","state":"OPEN","isDraft":false,"url":"https://github.com/me/app/pull/7","updatedAt":"2026-12-25T00:00:00Z"}]'
[IO.File]::WriteAllText("$($json.FullName)\pr.json", $items, $utf8)
[IO.File]::WriteAllText("$($json.FullName)\repo.json", '[{"nameWithOwner":"me/app"}]', $utf8)
$s = Start-TestServer $sb 'uninstall' @{ FAKE_ACCOUNTS=$one; FAKE_JSON_DIR=$json.FullName }
Assert-True ((Invoke-Http 'GET' "$($s.base)/?k=$($s.token)" '' $null).text.Contains('data-start="uninstall"')) 'the asked screen'
Assert-Equal ((Get-Api $s '/api/repos').body.repos -join ',') 'me/app' 'repos'
Assert-Equal (Post $s '/api/open' @{url='https://github.com/me/app/pull/7'}).code 400 'a link no list has shown yet'
$list = (Get-Api $s '/api/items?repo=%20https%3A%2F%2Fgithub.com%2Fme%2Fapp%2F%20&tab=pr').body
Assert-Equal @($list.items).Count 1 'items'
Assert-True ((Get-Api $s '/api/items?repo=me%2Fapp&tab=pr').text.Contains('"items":[{')) 'one item is still a list'
Assert-True ((Get-Api $s '/api/repos').text.Contains('"repos":["me/app"]')) 'one repository is still a list'
Assert-Equal $list.items[0].title $title 'items: the title as it is'
Assert-True ((Read-Fake $sb).Contains('pr list --repo me/app ')) 'items: a pasted address becomes owner/repo'
Assert-Equal (Get-Api $s '/api/items?repo=a%2Fb%20%26%20calc&tab=pr').body.error.id 'bad_repo' 'items: bad repo'
Assert-Equal (Get-Api $s '/api/items?repo=me%2Fapp&tab=x').body.error.id 'bad_tab' 'items: bad tab'
Assert-Equal (Post $s '/api/open' @{url='https://github.com/me/app/pull/8'}).code 400 'another link of the same site'
Assert-Equal (Post $s '/api/open' @{url='https://github.com/me/app/PULL/7'}).code 400 'links are compared exactly'
Assert-Equal (Post $s '/api/open' @{url='https://github.com/me/app/pull/7'}).code 200 'a link the list has shown'
Assert-Equal ([IO.File]::ReadAllText("$($s.dir)\lastopen.txt").Trim()) 'url https://github.com/me/app/pull/7' 'the link is opened (recorded)'

Assert-Equal (Post $s '/api/menu' @{menu='3'; repo='https://github.com/me/app.git'}).code 200 'menu with repository'
$opened = [IO.File]::ReadAllLines("$($s.dir)\lastopen.txt")
Assert-Equal $opened[0] 'menu 3 me/app' 'GH_REPO for the black window'
Assert-Equal (Post $s '/api/menu' @{menu=17}).code 200 'menu number, no repository'
Assert-Equal ([IO.File]::ReadAllLines("$($s.dir)\lastopen.txt")[0]) 'menu 17 ' 'no repository, no GH_REPO'
foreach ($menu in 1..13 + 15) { Assert-Equal (Post $s '/api/menu' @{menu="$menu"}).code 200 "menu $menu" }
Assert-Equal (Post $s '/api/menu' @{menu='3'}).code 200 'menu 3'

# The recorded command, run hidden against a stand-in RUN.bat: the folder name (Korean, space,
# parentheses, &) survives the quoting and the prompt setting of the server does not come along.
$stub = "@echo off`r`necho args=%*`r`nif defined GH_PROMPT_DISABLED (echo prompt=set) else echo prompt=clear`r`nexit /b 0`r`n"
[IO.File]::WriteAllText("$($sb.Kit)\RUN.bat", $stub, $utf8)
$command = [IO.File]::ReadAllLines("$($s.dir)\lastopen.txt")[1]
Assert-True ($command.StartsWith('cmd /d ')) 'the command is recorded'
$ran = Use-Sandbox $sb @{ GH_PROMPT_DISABLED='1' } {
    $start = New-Object Diagnostics.ProcessStartInfo
    $start.FileName = $env:ComSpec
    $start.Arguments = $command.Substring(4)
    $start.UseShellExecute = $false
    $start.CreateNoWindow = $true
    $start.RedirectStandardOutput = $true
    $p = [Diagnostics.Process]::Start($start)
    $out = $p.StandardOutput.ReadToEnd()
    $p.WaitForExit()
    $out
}
Assert-True ($ran.Contains('args=--menu 3') -and $ran.Contains('prompt=clear')) 'RUN.bat gets --menu and no GH_PROMPT_DISABLED'
Stop-TestServer $s

# ---- a gh that takes long ----------------------------------------------------------------
$sb = New-Sandbox
$s = Start-TestServer $sb 'home' @{ FAKE_ACCOUNTS=$one; FAKE_GH_SLEEP='3' }
$request = [Net.HttpWebRequest]::Create("$($s.base)/api/status?k=$($s.token)")
$request.Proxy = $null
$slow = $request.GetResponseAsync()
Start-Sleep -Milliseconds 500
$clock = [Diagnostics.Stopwatch]::StartNew()
$ping = (Get-Api $s '/api/ping').code
$log = (Get-Api $s '/api/log?from=0').code
Assert-True ($ping -eq 200 -and $log -eq 200 -and $clock.ElapsedMilliseconds -lt 1500) 'ping and log answer while gh is slow'
Assert-True (-not $slow.IsCompleted) 'the slow call was still running then'
Assert-True ($slow.Wait(30000)) 'the slow call is answered later'
$slow.Result.Close()
$request = [Net.HttpWebRequest]::Create("$($s.base)/api/status?k=$($s.token)")
$request.Proxy = $null
$slow = $request.GetResponseAsync()
Start-Sleep -Milliseconds 500
Post $s '/api/quit' @{} | Out-Null
Assert-True ($s.proc.WaitForExit(8000)) 'quit does not wait for a hanging gh'
try { $slow.Wait(5000) | Out-Null } catch { }

# ---- install: one at a time, finished even when the window closes ------------------------
$sb = New-Sandbox
$s = Start-TestServer $sb 'home' @{ FAKE_WINGET_SLEEP='3' }
Assert-Equal (Post $s '/api/menu' @{menu='99'}).code 400 'menu allow-list'
Assert-Equal (Post $s '/api/run' @{act='install'}).code 200 'first run'
$busy = Post $s '/api/run' @{act='install'}
Assert-Equal $busy.code 409 'busy'
Assert-Equal $busy.body.err 'busy' 'busy is named'
Assert-Equal (Post $s '/api/run' @{act='uninstall'; confirm='YES'; backup=$true}).code 409 'no uninstall during an install'
$log = (Get-Api $s '/api/log?from=0').body
Assert-True ($log.running -eq $true -and $null -eq $log.rc -and $log.act -eq 'install') 'log: running'
Assert-True ($log.text -eq '' -or $log.text.EndsWith("`n")) 'log: whole lines while running'
Assert-Equal (Get-Api $s '/api/status').body.running $true 'status: running'
Post $s '/api/quit' @{} | Out-Null
Start-Sleep -Seconds 1
Assert-True (-not $s.proc.HasExited) 'still alive while the run is in progress'
Assert-True (Wait-Log $s '##STEP:install:ok') 'run finishes even after the window asks to close'
Assert-True ($s.proc.WaitForExit(30000)) 'then the server ends'
Assert-True ((Read-Fake $sb).Contains('winget done')) 'winget ran to its end'
Assert-True (-not (Test-Path -LiteralPath $s.dir)) 'the log folder is deleted'

# ---- two windows of one kit: one run at a time between them ------------------------------
$sb = New-Sandbox
$a = Start-TestServer $sb 'install' @{ FAKE_ACCOUNTS=$one; FAKE_WINGET_SLEEP='3' }
$b = Start-TestServer $sb 'uninstall' @{ FAKE_ACCOUNTS=$one; FAKE_WINGET_SLEEP='6' }
Assert-Equal (Post $a '/api/run' @{act='install'}).code 200 'two windows: the first run starts'
$r = Post $b '/api/run' @{act='uninstall'; confirm='YES'}
Assert-Equal $r.code 409 'two windows: no uninstall during the other window''s install'
Assert-Equal $r.body.err 'busy' 'two windows: busy is named'
Assert-Equal (Get-Api $b '/api/status').body.running $false 'two windows: the refused window has no run'
$until = (Get-Date).AddSeconds(30)
do { Start-Sleep -Milliseconds 200; $log = (Get-Api $a '/api/log?from=0').body } while (($log.running -or $null -eq $log.rc) -and (Get-Date) -lt $until)
Assert-True (-not (Read-Fake $sb).Contains('winget uninstall')) 'two windows: nothing was uninstalled'
Assert-Equal (Post $b '/api/run' @{act='install'}).code 200 'two windows: free once the first run has ended'
Start-Sleep -Milliseconds 500
# Only the server this test started: its run goes on, and must not keep the lock.
& "$env:SystemRoot\System32\taskkill.exe" /F /PID $b.proc.Id | Out-Null
Assert-True ($b.proc.WaitForExit(10000)) 'two windows: the second server is gone'
Assert-Equal (Post $a '/api/run' @{act='install'}).code 200 'two windows: a dead server holds no lock'
Assert-True (Wait-Log $a '##STEP:install:ok') 'two windows: the later run finishes'
Start-Sleep -Seconds 6    # the run of the killed server ends by itself
Stop-TestServer $a

# ---- the log, and an uninstall -----------------------------------------------------------
$sb = New-Sandbox
$s = Start-TestServer $sb 'uninstall' @{ FAKE_ACCOUNTS=$one; FAKE_LOGOUT_FAIL='1' }
Assert-Equal (Post $s '/api/run' @{act='uninstall'; confirm='YES'; backup=$false}).code 200 'uninstall starts'
Assert-True (Wait-Log $s '##STEP:delete:') 'uninstall reaches its last step'
$until = (Get-Date).AddSeconds(20)
do { Start-Sleep -Milliseconds 200; $log = (Get-Api $s '/api/log?from=0').body } while ($log.running -and (Get-Date) -lt $until)
Assert-True ($log.running -eq $false -and $log.rc -eq 0) 'log: finished with the exit code'
Assert-True ($log.text.Contains('##STEP:logout:fail') -and $log.text.Contains('##STEP:remove:ok')) 'exit 0 with a failed step: the log says so'
Assert-True ($log.text -match '[\uAC00-\uD7A3]') 'log: Korean is read as UTF-8'
Assert-Equal $log.before '2.99.0' 'log: gh version before'
Assert-True ($log.after -eq $null) 'log: no gh after the uninstall'
$rest = (Get-Api $s "/api/log?from=$($log.off)").body
Assert-True ($rest.text -eq '' -and $rest.off -eq $log.off) 'log: nothing new from the end'
Assert-True (Test-Path -LiteralPath "$($sb.Kit)\gh-config-backup") 'the backup is made even when the request says backup:false'
Assert-True ((Read-Fake $sb).Contains('winget uninstall')) 'the uninstall ran'
Stop-TestServer $s

# A kit folder with ! & ( ) : the run is not started through anything that would eat them.
$sb = New-Sandbox
$kit = Join-Path $sb.Root 'dl !x! & (kit)'
Copy-Item -LiteralPath $sb.Kit -Destination $kit -Recurse
$box = $sb.PSObject.Copy()
$box.Kit = $kit
$s = Start-TestServer $box 'install' @{}
Assert-Equal (Post $s '/api/run' @{act='install'}).code 200 'special folder: run starts'
Assert-True (Wait-Log $s '##STEP:install:ok') 'special folder: run finishes'
$until = (Get-Date).AddSeconds(20)
do { Start-Sleep -Milliseconds 200; $log = (Get-Api $s '/api/log?from=0').body } while ($log.running -and (Get-Date) -lt $until)
Assert-True ($log.rc -eq 0 -and $log.after -eq '2.99.0') 'install: exit code and gh version after'
Stop-TestServer $s

# A kit folder with ^ or %: "call" reads its argument twice, so the server must not put the
# folder into the command line. The run, and the recorded black-window command run for real.
foreach ($name in 'a^b', '100% kit') {
    $sb = New-Sandbox
    $kit = Join-Path $sb.Root $name
    Copy-Item -LiteralPath $sb.Kit -Destination $kit -Recurse
    $box = $sb.PSObject.Copy()
    $box.Kit = $kit
    $s = Start-TestServer $box 'install' @{}
    Assert-Equal (Post $s '/api/run' @{act='install'}).code 200 "$name`: run starts"
    Assert-True (Wait-Log $s '##STEP:install:ok') "$name`: run finishes"
    $until = (Get-Date).AddSeconds(20)
    do { Start-Sleep -Milliseconds 200; $log = (Get-Api $s '/api/log?from=0').body } while ($log.running -and (Get-Date) -lt $until)
    Assert-Equal $log.rc 0 "$name`: exit code of the run"
    Post $s '/api/menu' @{menu='1'} | Out-Null
    $recorded = [IO.File]::ReadAllLines("$($s.dir)\lastopen.txt")[1].Substring(4)
    [IO.File]::WriteAllText("$kit\RUN.bat", "@echo off`r`necho stub ran %*`r`nexit /b 0`r`n", (New-Object Text.ASCIIEncoding))
    $psi = New-Object Diagnostics.ProcessStartInfo
    $psi.FileName = $env:ComSpec
    $psi.Arguments = $recorded
    $psi.WorkingDirectory = $kit
    $psi.UseShellExecute = $false
    $psi.CreateNoWindow = $true
    $psi.RedirectStandardOutput = $true
    $p = [Diagnostics.Process]::Start($psi)
    $said = $p.StandardOutput.ReadToEnd()
    [void]$p.WaitForExit(20000)
    Assert-True ($said.Contains('stub ran --menu 1')) "$name`: the black window reaches RUN.bat"
    Stop-TestServer $s
}

# A failing bat: its exit code comes through "call".
$sb = New-Sandbox
$s = Start-TestServer $sb 'home' @{ FAKE_WINGET_FAIL='1' }
Post $s '/api/run' @{act='install'} | Out-Null
$until = (Get-Date).AddSeconds(30)
do { Start-Sleep -Milliseconds 200; $log = (Get-Api $s '/api/log?from=0').body } while (($log.running -or $null -eq $log.rc) -and (Get-Date) -lt $until)
Assert-Equal $log.rc 3 'a failed install: exit code 3'
Stop-TestServer $s

# ---- the window goes away ----------------------------------------------------------------
$sb = New-Sandbox
$s = Start-TestServer $sb 'home' @{}
Invoke-Http 'POST' "$($s.base)/api/bye?k=$($s.token)" '' $null | Out-Null
Get-Api $s '/api/ping' | Out-Null
Assert-True (-not $s.proc.WaitForExit(8000)) 'a reload (bye, then ping) keeps the server'
Get-Api $s '/api/bye' | Out-Null
Assert-True ($s.proc.WaitForExit(15000)) 'bye ends the server'

$sb = New-Sandbox
$s = Start-TestServer $sb 'home' @{}
[IO.File]::WriteAllText("$($s.dir)\abort", 'x')
Assert-True ($s.proc.WaitForExit(5000)) 'abort from open.bat ends the server'

# The real window path, with a fake program as the browser. It only notes its arguments and ends,
# as a browser does when it hands over to another process: the test loads the page in its place.
$sb = New-Sandbox
$browser = Join-Path $sb.Bin 'browser.exe'
Copy-Item -LiteralPath "$($sb.Bin)\gh.exe" -Destination $browser
$s = Start-TestServer $sb 'home' @{ GHKIT_SERVER_ONLY=$null; GHKIT_BROWSER=$browser } -NoWait
$until = (Get-Date).AddSeconds(5)
while ((Read-Fake $sb) -notmatch 'browser --app=' -and (Get-Date) -lt $until) { Start-Sleep -Milliseconds 100 }
$line = @((Read-Fake $sb) -split "`r`n" | Where-Object { $_.StartsWith('browser ') })[0]
Assert-True ([string]$line -cmatch '--app=http://127\.0\.0\.1:(\d+)/\?k=([0-9a-f]{64}) ') 'browser: app window on the local address'
$s.port = $Matches[1]
$s.token = $Matches[2]
$s.base = "http://127.0.0.1:$($s.port)"
Assert-True (([string]$line).Contains("--user-data-dir=$($s.dir)\profile ")) 'browser: its own profile in the work folder'
Assert-True (([string]$line).Contains(' --disable-features=msImplicitSignin')) 'browser: no silent Microsoft sign-in'
# Longer than the 15 idle seconds after which a gone window ends the server.
Start-Sleep -Seconds 16
Assert-True (-not $s.proc.HasExited) 'no page yet: the launcher ending does not end the server'
Assert-True (-not (Test-Path -LiteralPath "$($s.dir)\ready")) 'no page yet: not ready'
Assert-True (-not (Test-Path -LiteralPath "$($s.dir)\fail")) 'no page yet: not failed'
Assert-Equal (Get-Code "$($s.base)/?k=$($s.token)") 200 'the page loads'
$until = (Get-Date).AddSeconds(5)
while (-not (Test-Path -LiteralPath "$($s.dir)\ready") -and (Get-Date) -lt $until) { Start-Sleep -Milliseconds 100 }
Assert-True (Test-Path -LiteralPath "$($s.dir)\ready") 'ready once the page has loaded'
Assert-True ($s.proc.WaitForExit(30000)) 'a window that is gone ends the server'
Assert-True (-not (Test-Path -LiteralPath $s.dir)) 'gone window: folder deleted'
