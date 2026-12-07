$ErrorActionPreference = 'Stop'
$root = $PSScriptRoot
$dest = Join-Path $root 'dist\SecondSonPC-integrated'
if (!(Test-Path -LiteralPath "$root\build\bin\SecondSonPC.exe")) { throw 'Build the runtime first.' }
New-Item -ItemType Directory -Force $dest,"$dest\licenses" | Out-Null
Copy-Item -LiteralPath "$root\build\bin\SecondSonPC.exe" -Destination $dest
Get-ChildItem -LiteralPath "$root\build\bin" -File -Filter '*.dll' | Copy-Item -Destination $dest
Copy-Item -LiteralPath "$root\build\bin\own_translator_generation.txt" -Destination $dest
Copy-Item -LiteralPath "$root\build\bin\fonts" -Destination $dest -Recurse -Force
Get-ChildItem -LiteralPath "$root\game" | Copy-Item -Destination $dest -Recurse -Force
$config = Get-Content -LiteralPath "$dest\SecondSonPC.toml" -Raw
$config = $config.Replace('path = "."', 'path = "D:/Games/InFamous Second Son v1.07 - Extracted/CUSA00004"')
[IO.File]::WriteAllText("$dest\SecondSonPC.toml", $config, [Text.UTF8Encoding]::new($false))
foreach ($name in 'integration-audit.json','integration-sources.json','INTEGRATION-NOTICES.txt') {
    Copy-Item -LiteralPath "$root\$name" -Destination $dest
}
Copy-Item -LiteralPath "$root\third_party\shadPS4\LICENSE" -Destination "$dest\licenses\shadPS4-GPL.txt"
Copy-Item -LiteralPath "$root\third_party\LibAtrac9\LICENSE" -Destination "$dest\licenses\LibAtrac9.txt"
Copy-Item -LiteralPath "$root\third_party\upscalers\ngx\LICENSE.txt" -Destination "$dest\licenses\NVIDIA-DLSS.txt"
Copy-Item -LiteralPath "$root\third_party\upscalers\streamline\license.txt" -Destination "$dest\licenses\NVIDIA-Streamline.txt"
Copy-Item -LiteralPath "$root\third_party\upscalers\ffx-api\LICENSE.txt" -Destination "$dest\licenses\AMD-FidelityFX.txt"
$start = '@echo off' + "`r`n" + 'start "" "%~dp0SecondSonPC.exe" --launcher --settings "%~dp0settings.toml"' + "`r`n"
[IO.File]::WriteAllText("$dest\Start-Integrated.cmd", $start, [Text.UTF8Encoding]::new($false))
Get-FileHash -LiteralPath "$dest\SecondSonPC.exe" -Algorithm SHA256 | Format-List
Write-Output "Packaged: $dest"
