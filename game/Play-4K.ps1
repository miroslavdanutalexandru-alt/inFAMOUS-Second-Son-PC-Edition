param([switch]$CheckOnly, [switch]$RestoreOnly)
$ErrorActionPreference = 'Stop'
$backup = Join-Path $PSScriptRoot 'desktop-mode-before-4k.bin'
Add-Type -TypeDefinition @'
using System;
using System.Runtime.InteropServices;
public static class GameDisplayMode {
    [DllImport("user32.dll", CharSet=CharSet.Unicode)]
    static extern bool EnumDisplaySettingsW(string device, int index, byte[] mode);
    [DllImport("user32.dll", CharSet=CharSet.Unicode)]
    static extern int ChangeDisplaySettingsExW(string device, byte[] mode, IntPtr hwnd, uint flags, IntPtr param);
    public static byte[] Read(int index) {
        var mode = new byte[220];
        BitConverter.GetBytes((ushort)220).CopyTo(mode, 68);
        return EnumDisplaySettingsW(null, index, mode) ? mode : null;
    }
    public static uint Field(byte[] mode, int offset) { return BitConverter.ToUInt32(mode, offset); }
    public static int Apply(byte[] mode, bool test) {
        // No CDS_UPDATEREGISTRY: this is a temporary mode, not a saved Windows preference.
        return ChangeDisplaySettingsExW(null, mode, IntPtr.Zero, test ? 2u : 0u, IntPtr.Zero);
    }
}
'@
try {
    if ($RestoreOnly) {
        if (!(Test-Path -LiteralPath $backup)) { throw 'There is no pending display-mode backup to restore.' }
        $code = [GameDisplayMode]::Apply([IO.File]::ReadAllBytes($backup), $false)
        if ($code -ne 0) { throw "Display restore failed (Windows code $code)." }
        Remove-Item -LiteralPath $backup
        exit 0
    }
    $original = [GameDisplayMode]::Read(-1)
    if (!$original) { throw 'Cannot read the primary display mode.' }
    $refresh = [GameDisplayMode]::Field($original, 184)
    $modes = @(for ($i = 0; ; $i++) {
        $mode = [GameDisplayMode]::Read($i)
        if (!$mode) { break }
        if ([GameDisplayMode]::Field($mode, 172) -eq 3840 -and
            [GameDisplayMode]::Field($mode, 176) -eq 2160 -and
            [GameDisplayMode]::Field($mode, 168) -eq 32) { ,$mode }
    })
    $selected = $modes | Sort-Object @{Expression={ [GameDisplayMode]::Field($_,184) -eq $refresh };Descending=$true}, @{Expression={ [GameDisplayMode]::Field($_,184) };Descending=$true} | Select-Object -First 1
    if (!$selected) { throw 'The primary display does not advertise a 3840 x 2160 mode.' }
    $code = [GameDisplayMode]::Apply($selected, $true)
    if ($code -ne 0) { throw "Windows rejected the 4K mode test (code $code)." }
    if ($CheckOnly) {
        Write-Output "4K supported at $([GameDisplayMode]::Field($selected,184)) Hz. Current desktop: $([GameDisplayMode]::Field($original,172)) x $([GameDisplayMode]::Field($original,176)). No mode changed."
        exit 0
    }
    if (Get-Process -Name SecondSonPC,SecondSonLauncher -ErrorAction SilentlyContinue) { throw 'Close the running game before starting the 4K shortcut.' }
    if (Test-Path -LiteralPath $backup) { throw 'A previous mode backup exists. Use the Restore Desktop Display shortcut first.' }
    $settings = Join-Path $PSScriptRoot 'launcher-data\SecondSonPC\settings.toml'
    if ((Get-Content -LiteralPath $settings -Raw) -notmatch 'fullscreenMode\s*=\s*"borderless"') {
        throw 'Select borderless fullscreen in the launcher before using this shortcut.'
    }
    [IO.File]::WriteAllBytes($backup, $original)
    try {
        $code = [GameDisplayMode]::Apply($selected, $false)
        if ($code -ne 0) { throw "Switch to 4K failed (Windows code $code)." }
        $arguments = '/d /c ""' + (Join-Path $PSScriptRoot 'play.cmd') + '""'
        $game = Start-Process -FilePath $env:ComSpec -ArgumentList $arguments -WorkingDirectory $PSScriptRoot -WindowStyle Hidden -Wait -PassThru
    } finally {
        $code = [GameDisplayMode]::Apply($original, $false)
        if ($code -eq 0) { Remove-Item -LiteralPath $backup }
        else { throw "Could not restore the display (code $code). Use Restore Desktop Display after closing the game." }
    }
} catch {
    if ($CheckOnly) { throw }
    $shell = New-Object -ComObject WScript.Shell
    [void]$shell.Popup($_.Exception.Message, 0, 'inFAMOUS 4K startup', 16)
    exit 1
}
