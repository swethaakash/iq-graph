"""
Generates a synthetic P&ID drawing (PNG) for IQ-Graph testing.

This is not a real project P&ID -- it's a purpose-built synthetic drawing with
known-correct tags, deliberately including a few realistic data quality defects
(a non-conformant tag, an orphaned tag, and a tag missing from the line list)
so the IQ engine has something real to catch. Layout: feed pump P-101 pushes
through control valve XV-220 into vessel V-101, instrumented with PT-100 and
LI-101, discharging via pump P-102 through line L-101.
"""
from PIL import Image, ImageDraw, ImageFont
import os

W, H = 1600, 1000
img = Image.new("RGB", (W, H), "white")
d = ImageDraw.Draw(img)

try:
    font = ImageFont.truetype("/usr/share/fonts/truetype/dejavu/DejaVuSans-Bold.ttf", 22)
    font_small = ImageFont.truetype("/usr/share/fonts/truetype/dejavu/DejaVuSans.ttf", 16)
    font_title = ImageFont.truetype("/usr/share/fonts/truetype/dejavu/DejaVuSans-Bold.ttf", 28)
except Exception:
    font = ImageFont.load_default()
    font_small = font
    font_title = font

d.rectangle([0, 0, W - 1, H - 1], outline="black", width=3)
d.text((30, 20), "P&ID-1001-A  |  NOURYAN PROJECT (SYNTHETIC TEST DRAWING)  |  REV A", font=font_title, fill="black")

def pump(cx, cy, tag, r=45):
    d.ellipse([cx - r, cy - r, cx + r, cy + r], outline="black", width=3)
    d.polygon([(cx - 15, cy - 20), (cx - 15, cy + 20), (cx + 20, cy)], fill="black")
    d.text((cx - 30, cy + r + 10), tag, font=font, fill="black")

def vessel(cx, cy, tag, w=90, h=220):
    d.rounded_rectangle([cx - w/2, cy - h/2, cx + w/2, cy + h/2], radius=40, outline="black", width=3)
    d.text((cx - 25, cy - h/2 - 30), tag, font=font, fill="black")

def valve(cx, cy, tag):
    s = 22
    d.polygon([(cx - s, cy - s), (cx + s, cy - s), (cx - s, cy + s), (cx + s, cy + s)], outline="black", width=2)
    d.line([(cx - s, cy - s), (cx + s, cy + s)], fill="black", width=2)
    d.line([(cx + s, cy - s), (cx - s, cy + s)], fill="black", width=2)
    d.text((cx - 25, cy - 55), tag, font=font_small, fill="black")

def instrument(cx, cy, tag):
    r = 26
    d.ellipse([cx - r, cy - r, cx + r, cy + r], outline="black", width=2)
    d.text((cx - r + 3, cy - 8), tag.split("-")[0], font=font_small, fill="black")
    d.text((cx - r, cy + r + 5), tag, font=font_small, fill="black")

def line(x1, y1, x2, y2, tag=None, tagpos=None):
    d.line([(x1, y1), (x2, y2)], fill="black", width=3)
    if tag:
        tx, ty = tagpos if tagpos else ((x1 + x2) / 2, (y1 + y2) / 2 - 25)
        d.text((tx, ty), tag, font=font_small, fill="black")

# Equipment layout
pump(180, 500, "P-101")
line(225, 500, 420, 500, "L-101-6\"-CS", (260, 470))
valve(420, 500, "XV-220")
line(442, 500, 650, 500)
vessel(750, 620, "V-101")
instrument(870, 330, "PT-100")
instrument(870, 220, "LI-101")
d.line([(790, 420), (870, 356)], fill="black", width=1)
d.line([(870, 306), (870, 246)], fill="black", width=1)

line(795, 500, 1000, 500, "L-102-4\"-CS", (830, 470))
pump(1080, 500, "P-102")
line(1125, 500, 1300, 500, "L-103-4\"-CS", (1150, 470))

# Discharge instrument -- deliberately NOT in the line list (orphan tag defect)
instrument(1300, 380, "FT-999")
d.line([(1300, 480), (1300, 406)], fill="black", width=1)

# A tag that violates the naming convention on purpose (lowercase, no hyphen) -- conformance defect
valve(1080, 650, "xv221")

d.text((30, H - 40), "Tags shown: P-101, P-102, V-101, XV-220, PT-100, LI-101, FT-999, xv221", font=font_small, fill="black")

out_dir = os.path.dirname(os.path.abspath(__file__))
out_path = os.path.join(out_dir, "sample_pid_1001.png")
img.save(out_path)
print("Saved", out_path)
