@echo off
rem Reconstruct the scene with DLSS before composing the UI at output resolution.
set "SSPC_UPSCALE_NATIVE_UI=1"
set "SSPC_UPSCALE_JITTER=1"
set "SSPC_UPSCALE_LOD_BIAS=-0.5"
set "SSPC_UPSCALE_SMALL_JITTER=0"
setlocal
cd /d "%~dp0"
set "LOCALAPPDATA=%~dp0launcher-data"
start "" "%~dp0Launcher\Launcher.exe" --lang en --game-root "%~dp0."
