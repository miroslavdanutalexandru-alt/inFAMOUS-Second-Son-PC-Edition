"""Inspect the user-marked region without changing the annotated source image."""
import sys, json
from pathlib import Path
import cv2
import numpy as np
from PIL import Image, ImageDraw

box = (2100, 520, 2470, 690)
root = Path('validation')
rows = []
report = {}
for name in sys.argv[1:]:
    paths = sorted((root / name / 'frames').glob('*.png'))
    # The user annotated 120959's first frame; never use that frame in measurements.
    if name == 'dlss-20261103-120959': paths = paths[1:]
    if len(paths) < 2: continue
    crops = [np.array(Image.open(p).convert('RGB').crop(box)) for p in paths]
    grays = np.stack([cv2.cvtColor(a, cv2.COLOR_RGB2GRAY) for a in crops]).astype(np.float32)
    reference = grays[0]
    edges = np.stack([cv2.Laplacian(a, cv2.CV_32F, ksize=3) for a in grays])
    report[name] = dict(mean_temporal_std=float(grays.std(axis=0).mean()),
                       edge_temporal_std=float(edges.std(axis=0).mean()))
    row = Image.new('RGB', (4*370, 200), '#202020')
    ImageDraw.Draw(row).text((5, 5), name, fill='white')
    for i, n in enumerate(np.linspace(0, len(crops)-1, 4).astype(int)):
        row.paste(Image.fromarray(crops[n]), (i*370, 28))
    rows.append(row)
canvas = Image.new('RGB', (1480, 200*len(rows)))
for i, row in enumerate(rows): canvas.paste(row, (0,i*200))
canvas.save(root/'highlighted-edge-comparison.png')
(root/'highlighted-edge-comparison.json').write_text(json.dumps(report,indent=2))
print(json.dumps(report,indent=2))
