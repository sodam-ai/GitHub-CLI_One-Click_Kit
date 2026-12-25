# Run test_*.ps1 (or only test_<Only>.ps1). Exit code 1 when anything fails.
param([string]$Only = '*')

. (Join-Path $PSScriptRoot 'testlib.ps1')

$testFiles = @(Get-ChildItem -LiteralPath $PSScriptRoot -Filter "test_$Only.ps1" | Sort-Object Name)
if ($testFiles.Count -eq 0) {
    Write-Host "no test file matches test_$Only.ps1"
    exit 1
}

try {
    foreach ($testFile in $testFiles) {
        Write-Host "== $($testFile.Name)"
        # An error that does not stop the script (a failed Copy-Item, say) must fail the run too:
        # the checks after it can pass while they prove nothing. An error a test silences or
        # catches never reaches the error stream.
        try {
            & { . $args[0] } $testFile.FullName 2>&1 | ForEach-Object {
                if ($_ -is [Management.Automation.ErrorRecord]) {
                    Assert-True $false "$($testFile.Name) line $($_.InvocationInfo.ScriptLineNumber): $_"
                }
                else { $_ }
            }
        }
        catch { Assert-True $false "$($testFile.Name) stopped: $_" }
    }
}
finally {
    Remove-Sandboxes
}

Write-Host "passed=$($TestState.Pass) failed=$($TestState.Fail)"
if ($TestState.Fail -gt 0 -or $TestState.Pass -eq 0) { exit 1 }
exit 0
