"""Capture only the foreground SecondSonPC window; never inject input."""
import ctypes as C
from ctypes import wintypes as W
import csv, sys, time
from pathlib import Path
from PIL import ImageGrab

pid = int(sys.argv[1])
duration = float(sys.argv[2]) if len(sys.argv) > 2 else 60
out = Path(__file__).parent / 'validation' / time.strftime('live-subtitles-%Y%m%d-%H%M%S')
out.mkdir(parents=True)
u = C.WinDLL('user32', use_last_error=True)
u.GetForegroundWindow.restype = W.HWND
u.GetWindowThreadProcessId.argtypes = [W.HWND, C.POINTER(W.DWORD)]
u.IsWindowVisible.argtypes = [W.HWND]
u.IsIconic.argtypes = [W.HWND]
u.GetClientRect.argtypes = [W.HWND, C.POINTER(W.RECT)]
u.ClientToScreen.argtypes = [W.HWND, C.POINTER(W.POINT)]
try:
    u.SetProcessDpiAwarenessContext.argtypes = [C.c_void_p]
    u.SetProcessDpiAwarenessContext(C.c_void_p(-4))
except AttributeError:
    u.SetProcessDPIAware()
print(f'Capture directory: {out}', flush=True)
start = time.monotonic()
count = 0
last_report = start
with (out/'frames.csv').open('w', newline='') as stream:
    writer = csv.writer(stream)
    writer.writerow(['file', 'seconds', 'width', 'height'])
    while time.monotonic()-start < duration:
        tick = time.monotonic()
        hwnd = u.GetForegroundWindow()
        owner = W.DWORD()
        u.GetWindowThreadProcessId(hwnd, C.byref(owner))
        if owner.value == pid and u.IsWindowVisible(hwnd) and not u.IsIconic(hwnd):
            rect, origin = W.RECT(), W.POINT(0,0)
            if u.GetClientRect(hwnd, C.byref(rect)) and u.ClientToScreen(hwnd, C.byref(origin)):
                width, height = rect.right, rect.bottom
                if width > 100 and height > 100:
                    im = ImageGrab.grab(bbox=(origin.x, origin.y, origin.x+width, origin.y+height), all_screens=True)
                    name = f'frame_{count:05}.jpg'
                    im.save(out/name, quality=95, subsampling=0)
                    writer.writerow([name, round(tick-start, 3), width, height])
                    stream.flush()
                    count += 1
        if tick-last_report > 5:
            print(f'{tick-start:.0f}s: {count} game frames captured', flush=True)
            last_report = tick
        time.sleep(max(0.001, 0.1-(time.monotonic()-tick)))
print(f'Done: {count} frames in {out}', flush=True)
