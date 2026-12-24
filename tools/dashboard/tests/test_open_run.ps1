# INSTALL.bat ends by opening RUN.bat in a new window. Elsewhere testlib turns "start" into a mark;
# here the shipped line runs for real, against a RUN.bat that only writes where it ran and exits.
# ASCII only.

$utf8 = New-Object Text.UTF8Encoding($false)
$stub = "@echo off`r`n>`"%~dp0opened.txt`" cd`r`n"

# A kit in a folder of this name, with the line that opens RUN.bat back to a real "start".
function New-OpeningKit([string]$name) {
    $sb = New-Sandbox
    $box = $sb.PSObject.Copy()
    $box.Kit = Join-Path $sb.Root $name
    Copy-Kit $box.Kit
    [IO.File]::WriteAllText((Join-Path $box.Kit 'RUN.bat'), $stub, $utf8)

    $installer = Join-Path $box.Kit 'INSTALL.bat'
    $text = [IO.File]::ReadAllText($installer)
    $mark = @([regex]::Matches($text, '(?m)^echo ##OPENED (?=[^\r\n]*RUN\.bat)'))
    if ($mark.Count -ne 1) { throw 'expected one line that opens RUN.bat' }
    $text = $text.Remove($mark[0].Index, $mark[0].Length).Insert($mark[0].Index, 'start "" ')
    if (@([regex]::Matches($text, '(?m)^\s*start\s')).Count -ne 1) { throw 'SANDBOX GUARD: more than one start' }
    [IO.File]::WriteAllText($installer, $text, $utf8)
    $box
}

# A window left open stands in its folder, so the folder cannot be renamed.
function Test-Free([string]$folder) {
    foreach ($try in 1..25) {
        try {
            [IO.Directory]::Move($folder, "$folder.moved")
            [IO.Directory]::Move("$folder.moved", $folder)
            return $true
        }
        catch { Start-Sleep -Milliseconds 200 }
    }
    $false
}

foreach ($name in 'kit & zz', 'kit !zz! (1)', 'x&y! kit') {
    $box = New-OpeningKit $name
    # gh is there, so nothing is installed. Started from another folder on purpose.
    $r = Use-Sandbox $box @{} {
        Start-SandboxCmd $box "(cd /d `"$($box.Root)`" & call `"$($box.Kit)\INSTALL.bat`" --classic)" ''
    }
    $marker = Join-Path $box.Kit 'opened.txt'
    $until = (Get-Date).AddSeconds(15)
    while (-not (Test-Path -LiteralPath $marker) -and (Get-Date) -lt $until) { Start-Sleep -Milliseconds 200 }

    Assert-Equal $r.code 0 "'$name': installer exit ok"
    Assert-True (Test-Path -LiteralPath $marker) "'$name': RUN.bat runs"
    $ranIn = ''
    if (Test-Path -LiteralPath $marker) { Start-Sleep -Milliseconds 300; $ranIn = [IO.File]::ReadAllText($marker).Trim() }
    Assert-Equal $ranIn $box.Kit "'$name': in the kit folder"
    Assert-True (Test-Free $box.Kit) "'$name': no window stays behind"

    # A start that failed leaves its window open. It was opened here; its command line names this sandbox.
    Get-CimInstance Win32_Process -Filter "Name='cmd.exe'" |
        Where-Object { $_.CommandLine -and $_.CommandLine.Contains($box.Root) } |
        ForEach-Object { Stop-Process -Id $_.ProcessId -Force -ErrorAction SilentlyContinue }
}

# A folder cmd cannot stand in (a network share): .\RUN.bat would be looked for somewhere else.
$sb = New-Sandbox
$installer = Join-Path $sb.Kit 'INSTALL.bat'
$text = [IO.File]::ReadAllText($installer)
$stand = 'cd /d "%~dp0" && set "IN_KIT=1"'
Assert-True ($text.Contains($stand)) 'INSTALL notes whether it stands in the kit folder'
[IO.File]::WriteAllText($installer, $text.Replace($stand, 'cd /d "%~dp0no-such-folder" && set "IN_KIT=1"'), $utf8)
$r = Invoke-Bat $sb 'INSTALL.bat' '--classic' @{} 'x'
Assert-True ($r.code -eq 0 -and $r.out -notmatch '##OPENED' -and $r.out.Contains('RUN.bat') -and $r.out -match '\. \. \.') 'outside the kit folder: nothing opened, says to open RUN.bat'
