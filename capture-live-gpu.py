"""Wait for SecondSonPC in the foreground, then capture its primary-display area via DXGI."""
import ctypes as C
from ctypes import wintypes as W
from pathlib import Path
import subprocess,time
u=C.WinDLL('user32',use_last_error=True)
k=C.WinDLL('kernel32',use_last_error=True)
u.GetForegroundWindow.restype=W.HWND
u.GetWindowThreadProcessId.argtypes=[W.HWND,C.POINTER(W.DWORD)]
u.GetClientRect.argtypes=[W.HWND,C.POINTER(W.RECT)]
u.ClientToScreen.argtypes=[W.HWND,C.POINTER(W.POINT)]
k.OpenProcess.argtypes=[W.DWORD,W.BOOL,W.DWORD];k.OpenProcess.restype=W.HANDLE
k.QueryFullProcessImageNameW.argtypes=[W.HANDLE,W.DWORD,W.LPWSTR,C.POINTER(W.DWORD)]
k.CloseHandle.argtypes=[W.HANDLE]
u.SetProcessDpiAwarenessContext.argtypes=[C.c_void_p]
u.SetProcessDpiAwarenessContext(C.c_void_p(-4))
def foreground_game():
    hwnd=u.GetForegroundWindow();pid=W.DWORD()
    u.GetWindowThreadProcessId(hwnd,C.byref(pid))
    handle=k.OpenProcess(0x1000,False,pid.value)
    if not handle:return None
    name=C.create_unicode_buffer(32768);size=W.DWORD(len(name))
    ok=k.QueryFullProcessImageNameW(handle,0,name,C.byref(size));k.CloseHandle(handle)
    if not ok or Path(name.value).name.lower() not in ('secondsonpc.exe','secondsonpc-dlss-test.exe'):return None
    r=W.RECT();o=W.POINT()
    if not u.GetClientRect(hwnd,C.byref(r)) or not u.ClientToScreen(hwnd,C.byref(o)):return None
    return pid.value,o.x,o.y,r.right,r.bottom
root=Path(__file__).parent/'validation'
print('Armed: waiting up to 120 seconds for the foreground game.',flush=True)
deadline=time.monotonic()+120
while time.monotonic()<deadline:
    target=foreground_game()
    if target and target[1]>=0 and target[2]>=0 and target[3]>100 and target[4]>100:break
    time.sleep(.2)
else:
    print('No foreground game; nothing recorded.',flush=True);raise SystemExit(0)
pid,x,y,w,h=target
if x+w>u.GetSystemMetrics(0) or y+h>u.GetSystemMetrics(1):
    raise SystemExit('Game is not wholly on the primary display; capture not started.')
out=root/time.strftime('live-overlay-gpu-%Y%m%d-%H%M%S.mkv')
args=[r'D:\ffmpeg\bin\ffmpeg.exe','-hide_banner','-loglevel','warning','-f','lavfi','-i',
      f'ddagrab=output_idx=0:framerate=60:draw_mouse=0:video_size={w}x{h}:offset_x={x}:offset_y={y}',
      '-t','15','-vf','hwdownload,format=bgra','-c:v','libx264','-preset','ultrafast','-crf','12',
      '-pix_fmt','yuv420p','-y',str(out)]
with out.with_suffix('.log').open('w') as log:
    p=subprocess.Popen(args,stdin=subprocess.PIPE,stdout=log,stderr=log,creationflags=subprocess.CREATE_NO_WINDOW)
    print(f'Capturing game PID {pid}: {out}',flush=True)
    while p.poll() is None:
        now=foreground_game()
        if now!=target:
            try:p.stdin.write(b'q\n');p.stdin.flush()
            except OSError:pass
            print('Stopped because game focus or bounds changed.',flush=True)
            try:p.wait(timeout=5)
            except subprocess.TimeoutExpired:p.terminate()
            break
        time.sleep(.05)
    print(f'Capture finished: {out}',flush=True)
