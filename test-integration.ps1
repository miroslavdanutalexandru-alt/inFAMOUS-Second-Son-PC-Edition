$ErrorActionPreference = 'Stop'
$root = $PSScriptRoot
$vswhere = Join-Path ${env:ProgramFiles(x86)} 'Microsoft Visual Studio\Installer\vswhere.exe'
$vs = & $vswhere -latest -products '*' -requires Microsoft.VisualStudio.Component.VC.Tools.x86.x64 -property installationPath
$vcvars = Join-Path $vs 'VC\Auxiliary\Build\vcvars64.bat'
foreach ($line in (cmd /c "`"$vcvars`" >nul && set")) {
    if ($line -match '^([^=]+)=(.*)$') { [Environment]::SetEnvironmentVariable($Matches[1], $Matches[2]) }
}
New-Item -ItemType Directory -Force "$root\build" | Out-Null
& 'C:\Program Files\LLVM\bin\clang-cl.exe' /nologo /std:c++20 /EHsc /W4 /WX "/I$root\src" "/Fo$root\build\integration_tests.obj" "/Fe$root\build\integration_tests.exe" "$root\tests\integration_fixes.cpp"
if ($LASTEXITCODE -ne 0) { exit $LASTEXITCODE }
& "$root\build\integration_tests.exe"
if ($LASTEXITCODE -ne 0) { exit $LASTEXITCODE }
& 'C:\Program Files\LLVM\bin\clang-cl.exe' /nologo /std:c++20 /EHsc /W4 /WX "/I$root\src" "/Fo$root\build\\" "/Fe$root\build\spray_motion_tests.exe" "$root\tests\spray_motion.cpp" "$root\src\input\motion.cpp"
if ($LASTEXITCODE -ne 0) { exit $LASTEXITCODE }
& "$root\build\spray_motion_tests.exe"
exit $LASTEXITCODE
