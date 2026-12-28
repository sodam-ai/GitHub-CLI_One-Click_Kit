# The screen file, checked as text: what the server's CSP allows, which buttons exist and what the
# page is able to send. Nothing is run here. ASCII only.

$h = [IO.File]::ReadAllText("$KitRoot\tools\dashboard\dashboard.html", [Text.Encoding]::UTF8)

# ---- what the server's CSP and the plan forbid ---------------------------------------------
Assert-True ($h -notmatch 'innerHTML|outerHTML|insertAdjacentHTML|document\.write') 'no raw html injection'
Assert-True ($h -notmatch '\son[a-z]+="') 'no inline handlers (blocked by CSP)'
Assert-True ($h -notmatch '(src|href)="https?://') 'no external resources'
Assert-True ($h -notmatch '@import|url\(|<iframe|<img') 'no other file is loaded'
Assert-True ($h -notmatch '\beval\(|new Function|window\.open|location\.href\s*=') 'links only through the server'
$scripts = @([regex]::Matches($h, '<script[^>]*>'))
Assert-True ($scripts.Count -gt 0 -and @($scripts | Where-Object { $_.Value -cne '<script nonce="__KIT_NONCE__">' }).Count -eq 0) 'every script has the nonce'
# Without this the browser asks for /favicon.ico, which the CSP refuses with a console error.
Assert-True ($h.Contains('<link rel="icon" href="data:,">')) 'no favicon request'

# ---- what the server fills in --------------------------------------------------------------
Assert-True ($h.Contains("'__KIT_TOKEN__'")) 'token placeholder'
Assert-True ($h.Contains('data-start="__KIT_SCREEN__"')) 'start screen placeholder'

# ---- screens and the old menus -------------------------------------------------------------
foreach ($m in '1','2','3','4','5','6','7','8','9','10','11','12','13','15','17') { Assert-True ($h.Contains("data-menu=`"$m`"")) "menu $m reachable" }
foreach ($s in 'home','repo','install','diagnose','uninstall') { Assert-True ($h.Contains("data-screen=`"$s`"")) "screen $s" }
# The server refuses any other number, so such a button would be dead.
$refused = @([regex]::Matches($h, 'data-menu="([^"]*)"') | ForEach-Object { $_.Groups[1].Value } |
        Where-Object { $_ -cnotmatch '\A([1-9]|1[0-3]|15|17)\z' })
Assert-Equal $refused.Count 0 'no button for a menu the server refuses'
foreach ($t in 'pr','issue','release','run') { Assert-True ($h.Contains("data-tab=`"$t`"")) "tab $t" }

# ---- what the page talks to ----------------------------------------------------------------
$known = 'ping','bye','status','diagnose','savelog','repos','items','uninstall-info','run','log','menu','open'
$asked = @([regex]::Matches($h, '/api/([a-z-]+)') | ForEach-Object { $_.Groups[1].Value } | Sort-Object -Unique)
Assert-Equal (@($asked | Where-Object { $known -notcontains $_ }) -join ',') '' 'only api paths the server has'
foreach ($path in $known) { Assert-True ($asked -contains $path) "uses /api/$path" }
Assert-True ($h -match "setInterval\(ping, 5000\)") 'ping every 5 seconds'
Assert-True ($h.Contains("sendBeacon('/api/bye?k=")) 'bye when the window closes'

# ---- uninstall: one button, nothing to type, the backup always -----------------------------
Assert-Equal @([regex]::Matches($h, '<input\b')).Count 1 'the only input is the repository box'
Assert-True ($h -notmatch 'checkbox|<textarea') 'no backup choice'
Assert-True ($h.Contains("{ act: 'uninstall', confirm: 'YES', backup: true }")) 'uninstall sends YES and backup'
Assert-True ($h.Contains('hosts.yml')) 'the backup notice names the login file'
# the second click of a double-click on a home card lands on the new screen; it must not start a run
foreach ($run in 'install','uninstall') { Assert-True ($h.Contains("`$('${run}Btn').addEventListener('click', function (event) { if (event.detail < 2) { startRun('$run'); } });")) "a double-click cannot start $run by accident" }

# narrow windows and keyboard use (found by the headless browser check)
Assert-True ($h.Contains('.item .body{flex:1 1 12em')) 'list titles keep a readable width in a narrow window'
Assert-True ($h.Contains('#saveMsg{overflow-wrap:anywhere}')) 'a long log path wraps'
Assert-True ($h.Contains('maxlength="200"')) 'the repository box has a length limit'
Assert-True ($h.Contains("p.id !== 'gh_missing' &&")) 'no login note when gh is not installed'
Assert-True ($h.Contains("unreachable: '")) 'words for a GitHub that cannot be reached'
Assert-True ($h.Contains('!s.loggedIn && !s.error')) 'no "please log in" note while the login could not be checked'
Assert-True ($h.Contains("event.repeat && event.key === 'Enter'")) 'a held Enter does not repeat a button'
Assert-True ($h.Contains('.msg .btn{flex:none;white-space:nowrap}')) 'the close button of the message bar stays on one line'
