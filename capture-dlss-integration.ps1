param([int]$Seconds=65, [int]$Flip=1600, [string]$Jitter='0', [string]$Signs='1,1', [switch]$Candidate, [switch]$NativeUi, [int]$Frames=1, [string]$Presses='space@35,space@42', [switch]$Validate, [int]$TraceFlip=0, [switch]$FreshSave, [int]$FrameStep=1, [switch]$Serial)
$ErrorActionPreference='Stop'
$package=Join-Path $PSScriptRoot 'dist\SecondSonPC-integrated'
$run=Join-Path $PSScriptRoot ('validation\dlss-'+(Get-Date -Format yyyyMMdd-HHmmss))
New-Item -ItemType Directory -Force "$run\userdata" | Out-Null
if (!$FreshSave) { Copy-Item -LiteralPath "$package\userdata\home" -Destination "$run\userdata" -Recurse }
foreach($line in Get-Content "$package\play.cmd") {
    if($line.StartsWith('if defined SSPC_PLAY_EXPERIMENTAL')) { break }
    if($line -match '^set (SSPC_[A-Z0-9_]+)=(.*)$') { [Environment]::SetEnvironmentVariable($Matches[1],$Matches[2]) }
}
if ($Serial) {
    foreach ($name in @('SSPC_CITY_PERFORMANCE','SSPC_REA_MERGE_RUNS','SSPC_CP_ROUND_NODRAIN','SSPC_P411_ASYNC_ACQUIRE','SSPC_P53_FRONTEND_THREAD','SSPC_CP_ASYNC_WRITES','SSPC_CP_ASYNC_FLIP','SSPC_VK_EMIT_THREAD','SSPC_VK_EMIT_BATCH')) {
        [Environment]::SetEnvironmentVariable($name,'0')
    }
}
$env:SSPC_UPSCALER='dlss'
$env:SSPC_UPSCALE_JITTER=$Jitter
$env:SSPC_UPSCALE_JITTER_SIGN=$Signs
$env:SSPC_UPSCALE_DUMP=[string]$Flip
$env:SSPC_UPSCALE_TRACE=[string]$Flip
if($TraceFlip -gt 0){ $env:SSPC_UPSCALE_TRACE=[string]$TraceFlip; $env:SSPC_UPSCALE_DUMP=[string]$TraceFlip }
$env:SSPC_P53_NATIVE_DESCRIBE='1'
$env:SSPC_UPSCALE_NATIVE_UI=if($NativeUi){'1'}else{'0'}
$env:SSPC_DIAG_CAPTURE_FRAMES=([string]($Flip+2))+':'+$Frames+':'+$FrameStep+':1'
$config=Get-Content "$package\launcher-data\SecondSonPC\settings.toml" -Raw
[IO.File]::WriteAllText("$run\settings.toml",$config,[Text.UTF8Encoding]::new($false))
$argsText='--no-launcher --settings "'+$run+'\settings.toml" --user-data "'+$run+'\userdata" --no-shader-prepare --press "'+$Presses+'"'
if($Validate){ $argsText += ' --gpu-native-validate' }
$exe=if($Candidate){'SecondSonPC-dlss-test.exe'}else{'SecondSonPC.exe'}
$p=Start-Process "$package\$exe" -ArgumentList $argsText -WorkingDirectory $package -WindowStyle Hidden -PassThru
Write-Output "Capture directory: $run"
$early=$p.WaitForExit($Seconds*1000)
$forced=$false
if(!$early) { [void]$p.CloseMainWindow(); if(!$p.WaitForExit(15000)) { $forced=$true; $p.Kill(); $p.WaitForExit() } }
[pscustomobject]@{early_exit=$early;forced_stop=$forced;exit_code=$p.ExitCode;jitter=$Jitter;signs=$Signs;flip=$Flip;native_ui=[bool]$NativeUi;exe=$exe;presses=$Presses;fresh_save=[bool]$FreshSave;frame_step=$FrameStep;material_lod_only=$env:SSPC_UPSCALE_MATERIAL_LOD_ONLY;no_manual_interpolation=$env:SSPC_DIAG_NO_MANUAL_INTERP;skipped_draws=$env:SSPC_DIAG_SKIP_DRAWS} | ConvertTo-Json | Set-Content "$run\result.json"
Get-Content "$run\result.json"
Copy-Item "$package\logs\SecondSonPC.log" "$run\SecondSonPC.log"
if(Test-Path "$package\logs\upscale") { Copy-Item "$package\logs\upscale" "$run\upscale" -Recurse }
if(Test-Path "$package\logs\p45\frames") {
    New-Item -ItemType Directory -Force "$run\frames" | Out-Null
    Get-ChildItem "$package\logs\p45\frames" -Filter '*.png' |
        Where-Object LastWriteTime -ge $p.StartTime | Copy-Item -Destination "$run\frames"
}
