$ErrorActionPreference = 'Stop'
$package = Join-Path $PSScriptRoot 'dist\SecondSonPC-integrated'
if (Get-Process SecondSonPC,SecondSonPC-dlss-test -ErrorAction SilentlyContinue) {
    throw 'Close the game before installing.'
}
$backup = Join-Path $PSScriptRoot ('validation\before-dlss-ui-'+(Get-Date -Format yyyyMMdd-HHmmss))
New-Item -ItemType Directory -Path $backup | Out-Null
foreach ($name in @('SecondSonPC.exe','play.cmd','Start-English-Launcher.cmd','launcher-data\SecondSonPC\settings.toml')) {
    Copy-Item -LiteralPath (Join-Path $package $name) -Destination $backup
}
Copy-Item -LiteralPath "$PSScriptRoot\build\bin\SecondSonPC.exe" -Destination "$package\SecondSonPC.exe"
foreach ($dir in @($package, (Join-Path $PSScriptRoot 'game'))) {
    foreach ($name in @('play.cmd','Start-English-Launcher.cmd')) {
        $path = Join-Path $dir $name
        $text = [IO.File]::ReadAllText($path)
        $text = [regex]::Replace($text, '(?m)^rem Temporary diagnostic: disable subpixel jitter[^\r\n]*\r?\n', '')
        $text = [regex]::Replace($text, '(?m)^set "?SSPC_UPSCALE_(JITTER|NATIVE_UI|LOD_BIAS|SMALL_JITTER)=[^\r\n]*\r?\n', '')
        $text = [regex]::Replace($text, '(?m)^rem Reconstruct the scene with DLSS[^\r\n]*\r?\n', '')
        $text = $text.Replace('@echo off', "@echo off`r`nrem Reconstruct the scene with DLSS before composing the UI at output resolution.`r`nset `"SSPC_UPSCALE_NATIVE_UI=1`"`r`nset `"SSPC_UPSCALE_JITTER=1`"`r`nset `"SSPC_UPSCALE_LOD_BIAS=-0.5`"`r`nset `"SSPC_UPSCALE_SMALL_JITTER=0`"")
        [IO.File]::WriteAllText($path, $text, [Text.UTF8Encoding]::new($false))
    }
}
$settingsPath = "$package\launcher-data\SecondSonPC\settings.toml"
$settings = [IO.File]::ReadAllText($settingsPath)
if ($settings -match '(?m)^upscaleSharpness\s*=') {
    $settings = [regex]::Replace($settings, '(?m)^upscaleSharpness\s*=.*$', 'upscaleSharpness = 0')
} else {
    $settings = $settings.Replace('[Graphics]', "[Graphics]`r`nupscaleSharpness = 0")
}
[IO.File]::WriteAllText($settingsPath, $settings, [Text.UTF8Encoding]::new($false))
Copy-Item "$PSScriptRoot\INTEGRATION-NOTICES.txt" "$package\INTEGRATION-NOTICES.txt"
Get-FileHash "$package\SecondSonPC.exe" -Algorithm SHA256
Write-Output "Previous executable and startup scripts: $backup"
