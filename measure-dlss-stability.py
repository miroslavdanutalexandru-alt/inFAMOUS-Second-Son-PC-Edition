"""Measure translation of rigid scene patches across consecutive captured frames."""
import json
import sys
from pathlib import Path
import cv2
import numpy as np

root = Path(sys.argv[1])
files = sorted((root / 'frames').glob('flip_*.png'))
if len(files) < 2:
    raise SystemExit('Need at least two captured frames')
regions = {'stone_wall': (1400, 100, 1800, 400),
           'sheriff_door': (600, 1000, 1050, 1300),
           'ground': (2600, 1600, 3000, 1900),
           'ui': (3300, 2020, 3650, 2120),
           'oil_left': (1450, 850, 1780, 1100),
           'oil_right': (2380, 940, 2750, 1100)}
if '--menu' in sys.argv:
    regions = {'menu_title': (680, 220, 1100, 400),
               'menu_items': (800, 480, 1100, 780),
               'menu_border': (620, 180, 680, 1600)}
frames = [cv2.imread(str(p), cv2.IMREAD_GRAYSCALE).astype(np.float32) / 255 for p in files]
result = {}
for name, (x0, y0, x1, y1) in regions.items():
    base = frames[0][y0:y1, x0:x1]
    shifts = []
    for frame in frames:
        corr, mat = cv2.findTransformECC(base, frame[y0:y1, x0:x1],
            np.eye(2, 3, dtype=np.float32), cv2.MOTION_TRANSLATION,
            (cv2.TERM_CRITERIA_EPS | cv2.TERM_CRITERIA_COUNT, 100, 1e-6))
        shifts.append([float(mat[0, 2]), float(mat[1, 2]), float(corr)])
    xy = np.array(shifts)[:, :2]
    result[name] = {'shifts_xy_correlation': shifts, 'range_pixels': np.ptp(xy, axis=0).tolist(),
                    'std_pixels': np.std(xy, axis=0).tolist()}
    stack = np.stack([f[y0:y1, x0:x1] for f in frames]) * 255
    result[name]['mean_temporal_std_255'] = float(stack.std(axis=0).mean())
    result[name]['p95_temporal_std_255'] = float(np.percentile(stack.std(axis=0), 95))
text = json.dumps(result, indent=2)
(root / 'stability.json').write_text(text)
print(text)
