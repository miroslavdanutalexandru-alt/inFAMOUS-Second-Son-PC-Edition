param([switch]$ConfigureOnly, [int]$Jobs = 8)
$ErrorActionPreference = 'Stop'
$root = $PSScriptRoot
$vswhere = Join-Path ${env:ProgramFiles(x86)} 'Microsoft Visual Studio\Installer\vswhere.exe'
$vs = & $vswhere -latest -products '*' -requires Microsoft.VisualStudio.Component.VC.Tools.x86.x64 -property installationPath
if (!$vs) { throw 'Visual Studio C++ Build Tools are required.' }
$vcvars = Join-Path $vs 'VC\Auxiliary\Build\vcvars64.bat'
foreach ($line in (cmd /c "`"$vcvars`" >nul && set")) {
    if ($line -match '^([^=]+)=(.*)$') { [Environment]::SetEnvironmentVariable($Matches[1], $Matches[2]) }
}
$cmakeRoot = Join-Path $vs 'Common7\IDE\CommonExtensions\Microsoft\CMake'
$env:PATH = "C:\Program Files\LLVM\bin;$cmakeRoot\CMake\bin;$cmakeRoot\Ninja;$env:PATH"
# Dependency checkouts downloaded with approval can be owned by the elevated account.
# Trust only this build's source directory, for this process and its children.
$repos = @($root) + @(Get-ChildItem -LiteralPath "$root\third_party" -Recurse -Force -Filter .git | ForEach-Object { Split-Path $_.FullName })
$env:GIT_CONFIG_COUNT = [string]$repos.Count
for ($i = 0; $i -lt $repos.Count; $i++) {
    [Environment]::SetEnvironmentVariable("GIT_CONFIG_KEY_$i", 'safe.directory')
    [Environment]::SetEnvironmentVariable("GIT_CONFIG_VALUE_$i", $repos[$i].Replace('\','/'))
}
& cmake -S $root -B "$root\build" -G Ninja '-DCMAKE_BUILD_TYPE=RelWithDebInfo' '-DCMAKE_C_COMPILER=clang-cl' '-DCMAKE_CXX_COMPILER=clang-cl' '-DCMAKE_LINKER_TYPE=LLD' '-DCMAKE_RC_COMPILER=rc.exe' '-DCMAKE_MT=mt.exe'
if ($LASTEXITCODE -ne 0) { exit $LASTEXITCODE }
if (!$ConfigureOnly) {
    & cmake --build "$root\build" --target shadps4 --parallel $Jobs
    exit $LASTEXITCODE
}
