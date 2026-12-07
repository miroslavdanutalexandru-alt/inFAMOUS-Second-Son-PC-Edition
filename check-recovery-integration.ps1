$ErrorActionPreference = 'Stop'
$package = Join-Path $PSScriptRoot 'dist\SecondSonPC-integrated'
$reports = Join-Path $PSScriptRoot 'validation'
# Use the same non-experimental performance preset as the player's launcher.
foreach ($line in (Get-Content -LiteralPath "$PSScriptRoot\game\play.cmd")) {
    if ($line.StartsWith('if defined SSPC_PLAY_EXPERIMENTAL')) { break }
    if ($line -match '^set (SSPC_[A-Z0-9_]+)=(.*)$') { [Environment]::SetEnvironmentVariable($Matches[1], $Matches[2]) }
}
$env:SSPC_UPSCALE_JITTER = '0'
$argsText = '--no-launcher --settings "C:\Users\40799\Desktop\infamous-integrated\dist\SecondSonPC-integrated\launcher-data\SecondSonPC\settings.toml" --no-shader-prepare --frame-log --user-data "' + $reports + '\smoke-userdata"'
$process = Start-Process -FilePath "$package\SecondSonPC.exe" -WorkingDirectory $package -ArgumentList $argsText -WindowStyle Hidden -PassThru
$earlyExit = $process.WaitForExit(20000)
$forced = $false
if (!$earlyExit) {
    [void]$process.CloseMainWindow()
    if (!$process.WaitForExit(10000)) { $forced = $true; $process.Kill(); $process.WaitForExit() }
}
Copy-Item -LiteralPath "$package\logs\SecondSonPC.log" -Destination "$reports\smoke-runtime.log" -Force
if (Test-Path -LiteralPath "$package\logs\frametimes.csv") { Copy-Item -LiteralPath "$package\logs\frametimes.csv" -Destination "$reports\smoke-frames.csv" -Force }
foreach ($capture in @("$package\logs\shots\40s.png", "$package\logs\p44\native_frame.png")) {
    if (Test-Path -LiteralPath $capture) { Copy-Item -LiteralPath $capture -Destination $reports -Force }
}
[pscustomobject]@{early_exit=$earlyExit;forced_stop=$forced;exit_code=$process.ExitCode} | ConvertTo-Json | Set-Content -LiteralPath "$reports\smoke-result.json" -Encoding utf8
Get-Content -LiteralPath "$reports\smoke-result.json"
