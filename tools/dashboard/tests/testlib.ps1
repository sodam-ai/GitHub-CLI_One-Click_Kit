# Shared sandbox for the kit tests. ASCII only (Korean is built from [char] codes).
# Nothing here may reach the real gh, winget or gh settings of this PC.

$KitRoot = (Resolve-Path (Join-Path $PSScriptRoot '..\..\..')).Path
$FakeSource = Join-Path $PSScriptRoot 'fake.cs'
# Long name on purpose: PowerShell scoping would let a test's own $t hide a short one.
$TestState = @{ Pass = 0; Fail = 0; Roots = @(); FakeExe = $null; Servers = @() }

function Get-Text([int[]]$codes) { -join ($codes | ForEach-Object { [char]$_ }) }

$KO = @{
    LoggedIn    = Get-Text 0xB85C,0xADF8,0xC778,0xB428
    LoggedOut   = Get-Text 0xB85C,0xADF8,0xC778,0x0020,0xC548,0x0020,0xB428
    StaleWarn   = Get-Text 0xB85C,0xADF8,0xC778,0xC774,0x0020,0xB9CC,0xB8CC,0xB41C,0x0020,0xACC4,0xC815
    AuthMenu    = Get-Text 0xB85C,0xADF8,0xC778,0x0020,0xAD00,0xB9AC
    UninstallDone = Get-Text 0xC81C,0xAC70,0x0020,0xC644,0xB8CC
}

# Variables that must not leak from the real PC into a sandboxed run.
$CleanVars = 'GH_CONFIG_DIR','XDG_CONFIG_HOME','GH_TOKEN','GITHUB_TOKEN','GH_ENTERPRISE_TOKEN',
    'GITHUB_ENTERPRISE_TOKEN','GH_HOST','GH_REPO','FAKE_ACCOUNTS','FAKE_OLD_GH','FAKE_LOGIN','FAKE_LOGOUT_FAIL','FAKE_LOGOUT_PICKS',
    'FAKE_LOGOUT_EXIT','FAKE_ROBOCOPY_EXIT','FAKE_FINDSTR_EXIT','FAKE_NET_EXIT',
    'FAKE_WINGET_FAIL','FAKE_WINGET_SLEEP','FAKE_JSON_DIR','FAKE_FOLDER_REPO','FAKE_DOWNLOAD_FAIL',
    'FAKE_LOG_ARGS','FAKE_WINGET_EXIT','FAKE_WINGET_NO_GH','FAKE_MSIEXEC_EXIT','FAKE_GH_VERSION_EXIT','SCOOP','SCOOP_GLOBAL',
    'FAKE_POWERSHELL_EXIT','FAKE_MSI_FILE','FAKE_MSI_LINK','MSIPATH','MSIRAN','FAKE_PING_EXIT',
    'FAKE_GH_SLEEP','FAKE_GH_FLOOD','FAKE_GH_FAIL','FAKE_GH_EXIT','FAKE_NO_JSON','GH_PROMPT_DISABLED',
    # A real PC does not set this; a tool shell may, and would then hide that a bat does not.
    'NoDefaultCurrentDirectoryInExePath',
    'GHKIT_SERVER_ONLY','DASH_DIR','KIT_ROOT','DASH_SCREEN'

function Assert-True($cond, [string]$name) {
    if ($cond) { $TestState.Pass++; Write-Host "  PASS $name" }
    else { $TestState.Fail++; Write-Host "  FAIL $name" }
}

function Assert-Equal($actual, $expected, [string]$name) {
    if ($actual -eq $expected) { $TestState.Pass++; Write-Host "  PASS $name" }
    else { $TestState.Fail++; Write-Host "  FAIL $name (expected <$expected>, got <$actual>)" }
}

function New-TempRoot {
    $root = Join-Path ([IO.Path]::GetTempPath()) ('ghkit-' + [Guid]::NewGuid().ToString('N').Substring(0, 8))
    New-Item -ItemType Directory -Path $root | Out-Null
    $TestState.Roots += $root
    $root
}

# One fake program; the file name it is copied to decides how it behaves.
function Get-FakeExe {
    $ErrorActionPreference = 'Stop'
    if (-not $TestState.FakeExe) {
        $exe = Join-Path (New-TempRoot) 'fake.exe'
        Add-Type -TypeDefinition ([IO.File]::ReadAllText($FakeSource)) -OutputAssembly $exe -OutputType ConsoleApplication
        $TestState.FakeExe = $exe
    }
    $TestState.FakeExe
}

# Copy the kit files (never gh-config-backup, which can hold real tokens).
function Copy-Kit([string]$dest) {
    $ErrorActionPreference = 'Stop'
    New-Item -ItemType Directory -Path $dest -Force | Out-Null
    Copy-Item -Path (Join-Path $KitRoot '*.bat') -Destination $dest
    $dash = Join-Path $KitRoot 'tools\dashboard'
    $destDash = Join-Path $dest 'tools\dashboard'
    New-Item -ItemType Directory -Path $destDash -Force | Out-Null
    Get-ChildItem -LiteralPath $dash | Where-Object { $_.Name -ne 'tests' } |
        ForEach-Object { Copy-Item -LiteralPath $_.FullName -Destination $destDash -Recurse }

    # chcp reads redirected stdin and would swallow the typed answers.
    $utf8 = New-Object Text.UTF8Encoding($false)
    foreach ($bat in Get-ChildItem -LiteralPath $dest -Filter *.bat -Recurse) {
        $text = [IO.File]::ReadAllText($bat.FullName)
        $text = $text -replace 'chcp 65001 >nul(?! <nul)', 'chcp 65001 >nul <nul'
        # INSTALL.bat opens RUN.bat and the download page by itself. In a copy, "start" only
        # leaves a mark, so that no test can ever open a window or a browser.
        if ($bat.Name -eq 'INSTALL.bat') {
            $text = [regex]::Replace($text, '(?m)^(\s*)start ""', '$1echo ##OPENED')
            if ($text -match '(?m)^(?!\s*REM\b).*\bstart ""' -or $text -match '(?m)^\s*start\s') {
                throw 'SANDBOX GUARD: INSTALL.bat can still open something'
            }
        }
        [IO.File]::WriteAllText($bat.FullName, $text, $utf8)
    }
}

function New-Sandbox {
    $ErrorActionPreference = 'Stop'
    $fake = Get-FakeExe
    $root = New-TempRoot
    # Korean, space, parentheses and & on purpose.
    $kit = Join-Path $root ((Get-Text 0xB2E4,0xC6B4,0xB85C,0xB4DC) + ' (1) & t')
    $sb = New-Object PSObject -Property @{
        Root         = $root
        Kit          = $kit
        Bin          = Join-Path $root 'bin'
        Home         = Join-Path $root 'home'
        AppData      = Join-Path $root 'home\AppData\Roaming'
        LocalAppData = Join-Path $root 'home\AppData\Local'
        FakeLog      = Join-Path $root 'fake.log'
    }
    Copy-Kit $sb.Kit
    foreach ($d in $sb.Bin, $sb.AppData, $sb.LocalAppData, (Join-Path $root 'pf'), (Join-Path $root 'pf86')) {
        New-Item -ItemType Directory -Path $d -Force | Out-Null
    }
    foreach ($n in 'gh.exe', 'winget.exe', 'git.exe') { Copy-Item -LiteralPath $fake -Destination (Join-Path $sb.Bin $n) }
    $cfg = Join-Path $sb.AppData 'GitHub CLI'
    New-Item -ItemType Directory -Path $cfg | Out-Null
    [IO.File]::WriteAllText((Join-Path $cfg 'hosts.yml'), "github.com:`n    user: alice`n")
    [IO.File]::WriteAllText((Join-Path $cfg 'config.yml'), "git_protocol: https`n")
    [IO.File]::WriteAllText($sb.FakeLog, '')
    $sb
}

# Apply the sandbox environment to this process, run the block, put everything back.
# The guard runs first, so a block is never entered when it could reach the real PC.
function Use-Sandbox($sb, [hashtable]$envTable, [scriptblock]$body) {
    $vars = @{
        'PATH'                    = "$($sb.Bin);$env:SystemRoot\System32;$env:SystemRoot\System32\WindowsPowerShell\v1.0"
        'USERPROFILE'             = $sb.Home
        'APPDATA'                 = $sb.AppData
        'LOCALAPPDATA'            = $sb.LocalAppData
        'ProgramFiles'            = Join-Path $sb.Root 'pf'
        'ProgramFiles(x86)'       = Join-Path $sb.Root 'pf86'
        # A 64-bit child takes ProgramFiles from ProgramW6432, not from the line above.
        'ProgramW6432'            = Join-Path $sb.Root 'pf'
        'GHKIT_NO_PATH_REFRESH'   = '1'
        'GHKIT_BROWSER'           = 'none'
        'FAKE_LOG'                = $sb.FakeLog
    }
    foreach ($n in $CleanVars) { $vars[$n] = $null }
    if ($envTable) { foreach ($k in $envTable.Keys) { $vars[$k] = $envTable[$k] } }

    $old = @{}
    foreach ($k in @($vars.Keys)) { $old[$k] = [Environment]::GetEnvironmentVariable($k) }
    try {
        foreach ($k in @($vars.Keys)) { [Environment]::SetEnvironmentVariable($k, $vars[$k]) }
        Assert-SandboxGuard $sb
        & $body
    }
    finally {
        foreach ($k in @($old.Keys)) { [Environment]::SetEnvironmentVariable($k, $old[$k]) }
    }
}

# Run one cmd command line with file stdin/stdout. Waits for cmd only: a pipe would stay
# open as long as anything the bat started (a server) is alive.
function Start-SandboxCmd($sb, [string]$command, [string]$stdinText, [string]$prefix = '') {
    $ErrorActionPreference = 'Stop'
    $id = [Guid]::NewGuid().ToString('N').Substring(0, 8)
    $in = Join-Path $sb.Root "in-$id.txt"
    $out = Join-Path $sb.Root "out-$id.txt"
    [IO.File]::WriteAllText($in, $stdinText, (New-Object Text.UTF8Encoding($false)))

    $psi = New-Object Diagnostics.ProcessStartInfo
    $psi.FileName = $env:ComSpec
    $psi.Arguments = "/d /s /c `"$prefix$command <`"$in`" >`"$out`" 2>&1`""
    $psi.WorkingDirectory = $sb.Kit
    $psi.UseShellExecute = $false
    $psi.CreateNoWindow = $true
    $p = [Diagnostics.Process]::Start($psi)
    if (-not $p.WaitForExit(60000)) {
        & "$env:SystemRoot\System32\taskkill.exe" /T /F /PID $p.Id | Out-Null
        throw "timeout after 60s: $command"
    }

    New-Object PSObject -Property @{ code = $p.ExitCode; out = (Read-Shared $out) }
}

# A bat run without arguments starts the dashboard server, which inherits the redirected files and
# can outlive the bat for a moment (ReadAllText would then fail).
function Read-Shared([string]$path) {
    $stream = New-Object IO.FileStream($path, 'Open', 'Read', 'ReadWrite')
    $reader = New-Object IO.StreamReader($stream, [Text.Encoding]::UTF8)
    try { $reader.ReadToEnd() } finally { $reader.Dispose() }
}

# A new name for each run: the file of the run before can still be held open.
function New-ErrorFile($sb) { Join-Path $sb.Root ('err-' + [Guid]::NewGuid().ToString('N').Substring(0, 8) + '.txt') }

# Must be called inside Use-Sandbox. Throws unless the environment cannot reach the real PC.
function Assert-SandboxGuard($sb) {
    $inside = $sb.Root.TrimEnd('\') + '\'
    foreach ($n in 'USERPROFILE', 'APPDATA', 'LOCALAPPDATA', 'GH_CONFIG_DIR', 'XDG_CONFIG_HOME') {
        $v = [Environment]::GetEnvironmentVariable($n)
        if ($v -and -not $v.StartsWith($inside, [StringComparison]::OrdinalIgnoreCase)) {
            throw "SANDBOX GUARD: $n is outside the sandbox: $v"
        }
    }

    # Ask cmd itself: that is what the bat will see.
    # Full paths and $PATH: keep this probe clear of the look-alikes tests plant in the current folder;
    # only PATH could reach a real gh.
    $r = Start-SandboxCmd $sb '(set ProgramFiles & echo ----& %SystemRoot%\System32\where.exe $PATH:gh)' '' '%SystemRoot%\System32\chcp.com 65001 >nul <nul & '
    $parts = $r.out -split '----', 2
    if ($parts.Count -ne 2) { throw "SANDBOX GUARD: unreadable probe output: $($r.out)" }
    foreach ($name in 'ProgramFiles', 'ProgramFiles(x86)') {
        $line = @($parts[0] -split "`r?`n" | Where-Object { $_.StartsWith("$name=", [StringComparison]::OrdinalIgnoreCase) })
        if ($line.Count -ne 1) { throw "SANDBOX GUARD: $name is not set" }
        $v = $line[0].Substring($name.Length + 1)
        if (-not $v.StartsWith($inside, [StringComparison]::OrdinalIgnoreCase)) {
            throw "SANDBOX GUARD: $name is outside the sandbox: $v"
        }
    }

    $found = @($parts[1] -split "`r?`n" | Where-Object { $_ -match '^([A-Za-z]:|\\\\)\\?' })
    if ($found.Count -gt 0) {
        if (-not $found[0].StartsWith($sb.Bin + '\', [StringComparison]::OrdinalIgnoreCase)) {
            throw "SANDBOX GUARD: gh resolves outside the sandbox: $($found[0])"
        }
    }
    elseif (Test-Path -LiteralPath (Join-Path $sb.Bin 'gh.exe')) {
        throw "SANDBOX GUARD: where gh found nothing although the fake exists: $($parts[1])"
    }
}

function Invoke-Bat($sb, [string]$batName, [string]$argString, [hashtable]$envTable, [string]$stdinText) {
    Use-Sandbox $sb $envTable {
        $bat = Join-Path $sb.Kit $batName
        Start-SandboxCmd $sb "call `"$bat`" $argString" $stdinText
    }
}

function Remove-Sandboxes {
    foreach ($server in $TestState.Servers) { Stop-TestServer $server }
    $TestState.Servers = @()
    $prefix = Join-Path ([IO.Path]::GetTempPath()) 'ghkit-'
    foreach ($root in $TestState.Roots) {
        if ($root.StartsWith($prefix) -and (Test-Path -LiteralPath $root)) {
            Remove-Item -LiteralPath $root -Recurse -Force -ErrorAction SilentlyContinue
        }
    }
    $TestState.Roots = @()
    $TestState.FakeExe = $null
}

# --- the dashboard server ---------------------------------------------------------------

# Status, text and headers of one local request. A 4xx or 5xx answer is a result, not an error.
function Invoke-Http([string]$method, [string]$url, [string]$body, [hashtable]$headers) {
    [Net.ServicePointManager]::Expect100Continue = $false
    $request = [Net.HttpWebRequest]::Create($url)
    $request.Method = $method
    $request.Proxy = $null
    $request.KeepAlive = $false
    $request.Timeout = 30000
    if ($headers) {
        foreach ($k in $headers.Keys) {
            if ($k -eq 'Host') { $request.Host = $headers[$k] } else { $request.Headers.Add($k, $headers[$k]) }
        }
    }
    if ($method -eq 'POST') {
        $bytes = [Text.Encoding]::UTF8.GetBytes($body)
        $request.ContentLength = $bytes.Length
        $stream = $request.GetRequestStream()
        $stream.Write($bytes, 0, $bytes.Length)
        $stream.Close()
    }
    try { $response = $request.GetResponse() }
    catch {
        $problem = $_.Exception
        while ($problem -and -not ($problem -is [Net.WebException])) { $problem = $problem.InnerException }
        if (-not $problem -or -not $problem.Response) { throw }
        $response = $problem.Response
    }
    $reader = New-Object IO.StreamReader($response.GetResponseStream(), [Text.Encoding]::UTF8)
    $text = $reader.ReadToEnd()
    $reader.Close()
    $result = New-Object PSObject -Property @{ code = [int]$response.StatusCode; text = $text; headers = $response.Headers; body = $null }
    $response.Close()
    if ($text.StartsWith('{')) { $result.body = ConvertFrom-Json -InputObject $text }
    $result
}

function Get-Code([string]$url, [hashtable]$headers) { (Invoke-Http 'GET' $url '' $headers).code }
function Get-Api($s, [string]$path) { Invoke-Http 'GET' "$($s.base)$path" '' @{ 'X-Kit-Token' = $s.token } }
function Post($s, [string]$path, $body) {
    if ($body -isnot [string]) { $body = ConvertTo-Json -InputObject $body -Compress }
    Invoke-Http 'POST' "$($s.base)$path" $body @{ 'X-Kit-Token' = $s.token }
}

# "<port> <token>" of a ready file.
function ConvertFrom-Ready([string]$dir) {
    $port, $token = [IO.File]::ReadAllText((Join-Path $dir 'ready')).Trim() -split ' '
    New-Object PSObject -Property @{ base = "http://127.0.0.1:$port"; port = $port; token = $token; dir = $dir; proc = $null }
}

# The server of the sandbox kit, started the way open.bat starts it but without any window.
# -NoWait: the real window path, where "ready" comes only after the page has been loaded.
function Start-TestServer($sb, [string]$screen, [hashtable]$envTable, [switch]$NoWait) {
    # status and diagnose ping github.com: the fake answers instead of the network.
    Copy-Item -LiteralPath (Join-Path $sb.Bin 'gh.exe') -Destination (Join-Path $sb.Bin 'ping.exe') -ErrorAction SilentlyContinue
    $dir = Join-Path $sb.Root ('ghkit-dash-' + [Guid]::NewGuid().ToString('N').Substring(0, 8))
    New-Item -ItemType Directory -Path $dir | Out-Null
    $vars = @{ DASH_DIR = $dir; KIT_ROOT = $sb.Kit; DASH_SCREEN = $screen; GHKIT_SERVER_ONLY = '1' }
    if ($envTable) { foreach ($k in $envTable.Keys) { $vars[$k] = $envTable[$k] } }

    $proc = Use-Sandbox $sb $vars {
        $start = New-Object Diagnostics.ProcessStartInfo
        $start.FileName = "$env:SystemRoot\System32\WindowsPowerShell\v1.0\powershell.exe"
        $start.Arguments = "-NoProfile -ExecutionPolicy Bypass -File `"$($sb.Kit)\tools\dashboard\dash_server.ps1`""
        $start.UseShellExecute = $false
        $start.CreateNoWindow = $true
        $start.RedirectStandardInput = $true
        [Diagnostics.Process]::Start($start)
    }
    $proc.StandardInput.Close()
    $started = New-Object PSObject -Property @{ base = ''; port = ''; token = ''; dir = $dir; proc = $proc }
    $TestState.Servers += $started
    if ($NoWait) { return $started }
    $until = (Get-Date).AddSeconds(30)
    while (-not (Test-Path -LiteralPath (Join-Path $dir 'ready'))) {
        if ($proc.HasExited -or (Get-Date) -gt $until -or (Test-Path -LiteralPath (Join-Path $dir 'fail'))) {
            throw 'the test server did not become ready'
        }
        Start-Sleep -Milliseconds 100
    }
    $ready = ConvertFrom-Ready $dir
    foreach ($n in 'base', 'port', 'token') { $started.$n = $ready.$n }
    $started
}

# Ask it to quit; kill the tree this test started only when it does not.
function Stop-TestServer($s) {
    if (-not $s.proc -or $s.proc.HasExited) { return }
    if ($s.token) { try { Post $s '/api/quit' @{} | Out-Null } catch { } }
    if (-not $s.proc.WaitForExit(20000)) { & "$env:SystemRoot\System32\taskkill.exe" /T /F /PID $s.proc.Id | Out-Null }
}

# $true when the run log shows $needle within 30 seconds.
function Wait-Log($s, [string]$needle) {
    $until = (Get-Date).AddSeconds(30)
    while ((Get-Date) -lt $until) {
        try { $log = Get-Api $s '/api/log?from=0' } catch { return $false }
        if ($log.body.text -and $log.body.text.Contains($needle)) { return $true }
        Start-Sleep -Milliseconds 200
    }
    $false
}
