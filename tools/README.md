# tools

## Overview
An asset generator for the Sola Tracker app icon. `make_icon.py` draws the 1024 px icon with Pillow. The design is a set of white tally lines on the app's brand color, with the crossing stroke curling into a fiddlehead spiral at its end. The same image is written for the iPhone app and the Watch app.

## Interface
- `make_icon.py` (Python CLI): `python3 tools/make_icon.py` (from the module docstring). It accepts no arguments: there is no `argparse` or `sys.argv` use. There is no explicit exit code. The `__main__` block calls `render(motif, BRAND, out)` once for each path in `OUTS`.
- `make_icon.py:Pen`: collects polylines in `self.lines`.
  - `move(x, y)`: starts a new polyline.
  - `line(*pts)`: appends straight points given as flat `x, y` pairs.
  - `curve(x1, y1, x2, y2, x, y, steps=40)`: appends a cubic Bézier.
  - `quad(cx, cy, x, y, steps=20)`: appends a quadratic Bézier.
  - `close()`: returns the current polyline to its start point.
  - `spiral(x, y, heading, r, turns=3, left=False, steps=60)`: adds a fiddlehead spiral as its own polyline. `heading` is in degrees, where 0 points up and angles increase clockwise.
  - All `Pen` methods return `self`, so calls can be chained.
- `make_icon.py:heading(dx, dy)`: converts a direction vector to a heading in the convention that `Pen.spiral` uses.
- `make_icon.py:render(motif, background, out, size=1024)`: draws `motif` on a solid `background`, then saves a PNG to `out`.
- `make_icon.py:motif(p)`: the icon design. It draws four vertical strokes, one diagonal stroke and a spiral.
- Constants:
  - `make_icon.py:ROOT`: the repository root.
  - `make_icon.py:OUTS`: the two output paths.
  - `make_icon.py:BRAND`: the brand color, `'#D2621A'`.
  - `make_icon.py:SS`: the supersampling factor, `4`.
  - `make_icon.py:SW`: the stroke width on the 1024 canvas, `30`.
  - `make_icon.py:INK`: the line color, `'#FFFFFF'`.

## Invariants
- The output must have no alpha channel. `render` creates the image with `Image.new('RGB', ...)`, and a code comment says iOS rounds the corners itself and does not allow alpha.
- `motif` coordinates are in a 1024×1024 design space. `render` scales them by `k = size * SS / 1024`, draws at `SS`× resolution, then downsamples to `size` with `Image.LANCZOS`.
- Each segment is drawn separately with `d.line`, and every point gets a filled circle (`d.ellipse`) to round the joints. A code comment says `joint='curve'` frays on thick lines.
- `Pen.line`, `Pen.curve`, `Pen.quad` and `Pen.close` extend `self.lines[-1]`, so a polyline must be started with `move` or `spiral` first. `spiral` appends a new polyline of its own.
- The iPhone and Watch icons are identical: both `OUTS` entries are rendered with the same `motif` and `BRAND`.
- Requires Pillow (`from PIL import Image, ImageDraw`; the docstring also says Pillow is needed).

## Side Effects
- Overwrites two files, given by `make_icon.py:OUTS`:
  - `SolaTracker/Assets.xcassets/AppIcon.appiconset/AppIcon.png`
  - `SolaTrackerWatch/Assets.xcassets/AppIcon.appiconset/AppIcon.png`

  `render` saves them with `optimize=True`.
- Prints `Icon geschrieben nach <path>` to stdout for each file written (`render`).

## Verification
There is no test runner. From the repository root, regenerate the icons, then compare the two `AppIcon.png` files visually. The command overwrites the tracked PNGs.
- Run: `python3 tools/make_icon.py`
