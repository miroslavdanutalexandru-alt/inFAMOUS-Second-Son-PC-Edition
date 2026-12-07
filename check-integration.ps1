$ErrorActionPreference = 'Stop'
$package = Join-Path $PSScriptRoot 'dist\SecondSonPC-integrated'
$exe = Join-Path $package 'SecondSonPC.exe'
$reports = Join-Path $PSScriptRoot 'validation'
New-Item -ItemType Directory -Force $reports | Out-Null
$results = @()
foreach ($check in @(
    @{ Name='settings'; Only='settings'; Args='--selftest'; Report='selftest.txt' },
    @{ Name='shader'; Only='shader'; Args='--selftest'; Report='selftest.txt' },
    @{ Name='gpu'; Only=''; Args='--gpu-probe'; Report='gpu_probe.txt' }
)) {
    $env:SSPC_SELFTEST_ONLY = $check.Only
    $argsText = '--no-launcher --no-user-settings --user-data "' + $reports + '\test-userdata" ' + $check.Args
    $process = Start-Process -FilePath $exe -WorkingDirectory $package -ArgumentList $argsText -WindowStyle Hidden -PassThru
    $completed = $process.WaitForExit(60000)
    if (!$completed) { $process.Kill(); $process.WaitForExit(); }
    $code = $process.ExitCode
    $report = Join-Path "$package\logs" $check.Report
    if (Test-Path -LiteralPath $report) { Copy-Item -LiteralPath $report -Destination "$reports\$($check.Name).txt" -Force }
    if (Test-Path -LiteralPath "$package\logs\SecondSonPC.log") {
        Copy-Item -LiteralPath "$package\logs\SecondSonPC.log" -Destination "$reports\$($check.Name)-runtime.log" -Force
    }
    $results += [pscustomobject]@{check=$check.Name;completed=$completed;exit_code=$code;report_exists=(Test-Path -LiteralPath $report)}
    $results | ConvertTo-Json | Set-Content -LiteralPath "$reports\results.json" -Encoding utf8
    Write-Output "$($check.Name): completed=$completed exit=$code"
    if (!$completed -or $code -ne 0) { break }
}
Remove-Item Env:\SSPC_SELFTEST_ONLY -ErrorAction SilentlyContinue
if ($results.Count -ne 3 -or @($results | Where-Object { !$_.completed -or $_.exit_code -ne 0 }).Count -gt 0) { exit 1 }
