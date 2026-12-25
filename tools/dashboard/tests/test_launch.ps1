# The three bats open the dashboard window, and fall back to the black window when they cannot.
# GHKIT_BROWSER=none (set by the sandbox) or GHKIT_SERVER_ONLY=1: no window is ever opened.
# ASCII only.

$utf8 = New-Object Text.UTF8Encoding($false)
$one = 'github.com|alice|success'
# "black window way" (in the one-line reason), and the reasons themselves.
$KoClassic = Get-Text 0xAC80,0xC740,0x0020,0xCC3D,0x0020,0xBC29,0xC2DD
$KoNoFiles = Get-Text 0xD30C,0xC77C,0xC774,0x0020,0xC5C6,0xC5B4
$KoNoBrowser = Get-Text 0xCC3E,0xC9C0,0x0020,0xBABB,0xD574
$KoTimeout = '30' + (Get-Text 0xCD08)
$KoNoWindow = Get-Text 0xCC3D,0xC744,0x0020,0xC5F4,0xC9C0,0x0020,0xBABB,0xD574
$KoPanel = Get-Text 0xC81C,0xC5B4,0xD310
$bats = @(@('INSTALL.bat', 'install'), @('RUN.bat', 'home'), @('UNINSTALL.bat', 'uninstall'))

function Get-Reasons([string]$out) { @($out -split "`r?`n" | Where-Object { $_.Contains($KoClassic) }) }

# Servers of this sandbox that are still alive (only they name its folder).
function Get-Left($sb) {
    @(Get-CimInstance Win32_Process -Filter "Name='powershell.exe'" |
            Where-Object { $_.CommandLine -and $_.CommandLine.Contains($sb.Root) })
}

function Test-NothingLeft($sb, [string]$name) {
    $until = (Get-Date).AddSeconds(10)
    while (@(Get-Left $sb).Count -gt 0 -and (Get-Date) -lt $until) { Start-Sleep -Milliseconds 200 }
    Assert-Equal @(Get-Left $sb).Count 0 "$name`: no server stays behind"
}

# ---- no browser: the classic flow in the same console ------------------------------------
$sb = New-Sandbox
$temp = (New-Item -ItemType Directory -Path "$($sb.Root)\tmp").FullName
$vars = @{ FAKE_ACCOUNTS=$one; TEMP=$temp; TMP=$temp }
foreach ($case in @(@('RUN.bat', "0`r`n"), @('INSTALL.bat', ''), @('UNINSTALL.bat', 'nx'))) {
    $name, $typed = $case
    if ($name -eq 'INSTALL.bat') { $typed = 'n0' + "`r`n" }
    $r = Invoke-Bat $sb $name '' $vars $typed
    $reason = @(Get-Reasons $r.out)
    Assert-True ($reason.Count -eq 1 -and $reason[0].Contains($KoNoBrowser)) "$name without a browser: one line says why"
    Assert-Equal $r.code 0 "$name without a browser: exit code"
}
$r = Invoke-Bat $sb 'RUN.bat' '' $vars "0`r`n"
Assert-True ($r.out.Contains($KoPanel) -and $r.out.Contains('[17]')) 'falls back to the classic menu, typed input intact'
Test-NothingLeft $sb 'no browser'
Assert-Equal @(Get-ChildItem -LiteralPath $temp -Filter 'ghkit-dash-*').Count 0 'no work folder stays behind'

# arguments mean: no window at all
$r = Invoke-Bat $sb 'RUN.bat' '--classic' $vars "0`r`n"
Assert-True ($r.out.Contains($KoPanel) -and @(Get-Reasons $r.out).Count -eq 0) '--classic: the menu, no window tried'
$r = Invoke-Bat $sb 'RUN.bat' '--menu 14' $vars "0`r`n0`r`n"
Assert-True (@(Get-Reasons $r.out).Count -eq 0) '--menu: no window tried'
foreach ($name in 'INSTALL.bat', 'UNINSTALL.bat') {
    $r = Invoke-Bat $sb $name '--classic' $vars 'n0'
    Assert-True (@(Get-Reasons $r.out).Count -eq 0) "$name --classic: no window tried"
}

# ---- parts of the kit are missing --------------------------------------------------------
$sb = New-Sandbox
Remove-Item -LiteralPath "$($sb.Kit)\tools\dashboard\dashboard.html"
$r = Invoke-Bat $sb 'RUN.bat' '' @{ FAKE_ACCOUNTS=$one } "0`r`n"
Assert-True (@(Get-Reasons $r.out).Count -eq 1 -and $r.out.Contains($KoNoFiles) -and $r.out.Contains('[17]')) 'screen file missing: reason, then the menu'

$sb = New-Sandbox
Remove-Item -LiteralPath "$($sb.Kit)\tools" -Recurse -Force
foreach ($case in @(@('RUN.bat', "0`r`n"), @('INSTALL.bat', "n0`r`n"), @('UNINSTALL.bat', 'nx'))) {
    $name, $typed = $case
    $r = Invoke-Bat $sb $name '' @{ FAKE_ACCOUNTS=$one } $typed
    Assert-Equal $r.code 0 "$name works without the dashboard folder"
    Assert-True (@(Get-Reasons $r.out).Count -eq 1 -and $r.out.Contains($KoNoFiles)) "$name without the folder: one line says why"
}

# ---- the server starts: the bat ends at once ---------------------------------------------
foreach ($folder in $null, 'x!y! & (kit)', '100% kit') {
    $sb = New-Sandbox
    if ($folder) {
        $kit = Join-Path $sb.Root $folder
        Copy-Item -LiteralPath $sb.Kit -Destination $kit -Recurse
        $sb.Kit = $kit
    }
    $temp = (New-Item -ItemType Directory -Path "$($sb.Root)\tmp").FullName
    foreach ($pair in $bats) {
        $name, $screen = $pair
        $title = "$name opens$(if ($folder) { ' in ' + $folder })"
        $r = Invoke-Bat $sb $name '' @{ GHKIT_SERVER_ONLY='1'; TEMP=$temp; TMP=$temp; FAKE_ACCOUNTS=$one } "0`r`n"
        Assert-Equal $r.code 0 "$title`: the bat ends"
        Assert-True (@(Get-Reasons $r.out).Count -eq 0 -and -not $r.out.Contains($KoPanel)) "$title`: no black window flow"
        $ready = @(Get-ChildItem -Path "$temp\ghkit-dash-*\ready")
        Assert-Equal $ready.Count 1 "$title`: ready file"
        if ($ready.Count -ne 1) { continue }
        $s = ConvertFrom-Ready $ready[0].DirectoryName
        Assert-True (-not $r.out.Contains($s.token)) "$title`: the token is not shown"
        $page = Invoke-Http 'GET' "$($s.base)/?k=$($s.token)" '' $null
        Assert-True ($page.text.Contains("data-start=`"$screen`"")) "$title`: screen $screen"
        Post $s '/api/quit' @{} | Out-Null
        $until = (Get-Date).AddSeconds(15)
        while ((Test-Path -LiteralPath $s.dir) -and (Get-Date) -lt $until) { Start-Sleep -Milliseconds 200 }
        Assert-True (-not (Test-Path -LiteralPath $s.dir)) "$title`: quit removes the work folder"
        Test-NothingLeft $sb $title
    }
    Get-Left $sb | ForEach-Object { Stop-Process -Id $_.ProcessId -Force -ErrorAction SilentlyContinue }
}

# A start of PowerShell that fails, with a DASH_DIR already in the environment: not ours to delete.
$sb = New-Sandbox
$temp = (New-Item -ItemType Directory -Path "$($sb.Root)\tmp").FullName
$theirs = (New-Item -ItemType Directory -Path "$($sb.Root)\theirs").FullName
[IO.File]::WriteAllText("$theirs\keep.txt", 'x')
$open = Join-Path $sb.Kit 'tools\dashboard\open.bat'
$text = [IO.File]::ReadAllText($open)
$psLine = 'WindowsPowerShell\v1.0\powershell.exe"'
Assert-True ($text.Contains($psLine)) 'open.bat names PowerShell by its full path'
[IO.File]::WriteAllText($open, $text.Replace($psLine, 'WindowsPowerShell\v1.0\no-such.exe"'), $utf8)
$r = Invoke-Bat $sb 'RUN.bat' '' @{ DASH_DIR=$theirs; TEMP=$temp; TMP=$temp; FAKE_ACCOUNTS=$one } "0`r`n"
Assert-True (@(Get-Reasons $r.out).Count -eq 1 -and $r.out.Contains('PowerShell') -and $r.out.Contains('[17]')) 'no PowerShell: reason, then the menu'
Assert-True (Test-Path -LiteralPath "$theirs\keep.txt") 'a folder from the environment is left alone'

# ---- the browser starts but never shows the page -----------------------------------------
# Blocked by policy, crashed or closed at once: the browser ends, or stays open on another page.
# The fake only notes its arguments, and then ends or waits.
foreach ($seconds in '0', '60') {
    $sb = New-Sandbox
    $temp = (New-Item -ItemType Directory -Path "$($sb.Root)\tmp").FullName
    $browser = Join-Path $sb.Bin 'browser.exe'
    Copy-Item -LiteralPath "$($sb.Bin)\gh.exe" -Destination $browser
    $name = "no page load (browser stays $seconds s)"
    $r = Invoke-Bat $sb 'RUN.bat' '' @{ GHKIT_BROWSER=$browser; FAKE_BROWSER_SLEEP=$seconds; TEMP=$temp; TMP=$temp; FAKE_ACCOUNTS=$one } "0`r`n"
    $reason = @(Get-Reasons $r.out)
    Assert-True ($reason.Count -eq 1 -and $reason[0].Contains($KoNoWindow)) "$name`: one line says the window did not open"
    Assert-Equal $r.code 0 "$name`: the menu ran to its end"
    Assert-True ([IO.File]::ReadAllText($sb.FakeLog).Contains('browser --app=')) "$name`: the browser had been started"
    Test-NothingLeft $sb $name
    $open = @(Get-CimInstance Win32_Process -Filter "Name='browser.exe'" |
            Where-Object { $_.CommandLine -and $_.CommandLine.Contains($sb.Root) })
    Assert-Equal $open.Count 0 "$name`: no browser stays open"
    Assert-Equal @(Get-ChildItem -LiteralPath $temp -Filter 'ghkit-dash-*').Count 0 "$name`: work folder removed"
}

# ---- the server never answers ------------------------------------------------------------
$sb = New-Sandbox
$temp = (New-Item -ItemType Directory -Path "$($sb.Root)\tmp").FullName
[IO.File]::WriteAllText("$($sb.Kit)\tools\dashboard\dash_server.ps1", "exit 0`r`n", $utf8)
$clock = [Diagnostics.Stopwatch]::StartNew()
$r = Invoke-Bat $sb 'RUN.bat' '' @{ TEMP=$temp; TMP=$temp; FAKE_ACCOUNTS=$one } "0`r`n"
Assert-True ($clock.Elapsed.TotalSeconds -ge 25) 'timeout: waits about 30 seconds'
Assert-True (@(Get-Reasons $r.out).Count -eq 1 -and $r.out.Contains($KoTimeout) -and $r.out.Contains('[17]')) 'timeout: reason, then the menu'
Assert-Equal @(Get-ChildItem -Path "$temp\ghkit-dash-*\abort").Count 1 'timeout: a late server is told to stop'

# ---- the shipped files -------------------------------------------------------------------
$bytes = [IO.File]::ReadAllBytes((Join-Path $KitRoot 'tools\dashboard\open.bat'))
$text = [Text.Encoding]::UTF8.GetString($bytes)
Assert-True ($bytes[0] -eq 0x40) 'open.bat: no byte order mark'
Assert-True (-not ($text -replace "`r`n", '').Contains("`n")) 'open.bat: CRLF'
Assert-True (@([IO.File]::ReadAllBytes((Join-Path $KitRoot 'tools\dashboard\dash_server.ps1')) | Where-Object { $_ -gt 127 }).Count -eq 0) 'dash_server.ps1 is ASCII'
foreach ($pair in $bats) {
    $name = $pair[0]
    $lines = [IO.File]::ReadAllText((Join-Path $KitRoot $name))
    $launch = $lines.IndexOf('call "%%~dp0tools\dashboard\open.bat"')
    Assert-True ($launch -gt 0 -and $launch -lt $lines.IndexOf('setlocal EnableDelayedExpansion')) "$name`: opens the window while a ! in the path is still safe"
}
