# RUN.bat: what the user types reaches gh unchanged. ASCII only.

function Invoke-Typed($menu, [string[]]$lines, [hashtable]$envTable) {
    $sb = New-Sandbox
    $vars = @{ FAKE_LOG_ARGS = '1'; GH_REPO = 'me/app' }
    if ($envTable) { foreach ($k in $envTable.Keys) { $vars[$k] = $envTable[$k] } }
    $text = ($lines -join "`r`n") + "`r`nback`r`n0`r`n0`r`n0`r`n"
    $null = Invoke-Bat $sb 'RUN.bat' "--menu $menu" $vars $text
    [IO.File]::ReadAllText($sb.FakeLog)
}
function Test-Args($log, [string]$expected, [string]$name) {
    Assert-True ($log.Contains("ARGS$expected`r`n")) "$name (log: $(($log -split "`r`n" | Where-Object { $_ -like 'ARGS*' }) -join ' '))"
}

$body = 'progress 50% done, total 100% %NAME% x^2 "quoted" a&b|c'
Test-Args (Invoke-Typed 4 @('7', '12', $body) @{ NAME = 'leaked' }) "<issue><comment><12><--body><$body>" 'comment text'

$path = '/search/repositories?q=a%20b%20c'
Test-Args (Invoke-Typed 13 @('1', $path) $null) "<api><$path>" 'API path with %20'

$query = 'query { repository(owner:"a", name:"b") { id } }'
Test-Args (Invoke-Typed 13 @('5', $query) $null) "<api><graphql><-f><query=$query>" 'GraphQL with quotes'

# a file dropped on the window arrives in quotes
$file = 'C:\x\my files\a&b.txt'
Test-Args (Invoke-Typed 5 @('2', "`"$file`"") $null) "<gist><create><$file>" 'quoted file path'
Test-Args (Invoke-Typed 5 @('3', $file) $null) "<gist><create><$file><--public>" 'file path without quotes'

$alias = 'issue list --label="good first issue"'
Test-Args (Invoke-Typed 10 @('5', 'bugs', $alias) $null) "<alias><set><bugs><$alias>" 'alias with quotes'
$editor = '"C:\Program Files\x.exe" -n'
Test-Args (Invoke-Typed 10 @('3', 'editor', $editor) $null) "<config><set><editor><$editor>" 'config value with quotes'

Test-Args (Invoke-Typed 15 @('api /search?q=a%20b&x=1') $null) '<api></search?q=a%20b&x=1>' 'direct command with % and &'
Test-Args (Invoke-Typed 15 @('issue list --search "a b"') $null) '<issue><list><--search><a b>' 'direct command with quotes'
