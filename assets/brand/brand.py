# Builds every file of plaster's logo from one drawing: a plaster, whose pad has a blood drop
# for its hole, on a round badge of wet red that drips at the rim.
# Run:  python3 assets/brand/brand.py
# Needs rsvg-convert for the PNG files, and the Inter font for the words on the share card.
import math, pathlib, subprocess
HERE = pathlib.Path(__file__).resolve().parent
(HERE / "png").mkdir(exist_ok=True)
RED, CREAM, DARK, MUTED = "#dc1f3a", "#f7ecdd", "#0e0e0e", "#a8a29a"
BOX = 'maskUnits="userSpaceOnUse" x="-400" y="-400" width="1400" height="1400"'
WET = '<filter id="wet" x="-10%" y="-10%" width="120%" height="130%" color-interpolation-filters="sRGB"><feGaussianBlur in="SourceGraphic" stdDeviation="6" result="b"/><feColorMatrix in="b" values="1 0 0 0 0  0 1 0 0 0  0 0 1 0 0  0 0 0 22 -9"/></filter>'
INK = '<filter id="ink" x="-6%" y="-6%" width="112%" height="112%" color-interpolation-filters="sRGB"><feTurbulence type="fractalNoise" baseFrequency="0.012 0.015" numOctaves="2" seed="7" result="n"/><feDisplacementMap in="SourceGraphic" in2="n" scale="5" xChannelSelector="R" yChannelSelector="G"/></filter>'
CX, CY, R = 256, 206, 198          # the badge, inside a 512 square, leaving room below for the drips

def drop(cx, cy, r, h):
    a = math.acos(r / h); sx, sy = r * math.sin(a), r * math.cos(a)
    return f"M{cx} {cy-h}L{cx+sx:.1f} {cy-sy:.1f}A{r} {r} 0 1 1 {cx-sx:.1f} {cy-sy:.1f}Z"

def rim(x): return CY + math.sqrt(R * R - (x - CX) ** 2)

def drips(runs, loose):
    out = ""
    for x, length, width in runs:
        out += f'<rect x="{x - width/2}" y="{rim(x) - 44:.0f}" width="{width}" height="{44 + length:.0f}" rx="{width/2}"/>'
        out += f'<circle cx="{x}" cy="{rim(x) + length - width*0.42:.0f}" r="{width*0.62:.0f}"/>'
    if loose: out += f'<circle cx="{loose[0]}" cy="{rim(loose[0]) + loose[1]:.0f}" r="{loose[2]}"/>'
    return out

def plaster(dots=True, line=0.09, blood=44):
    length, height, pad = 520, 190, 104
    l, h = length / 2, height / 2
    m = f'<rect x="{-l}" y="{-h}" width="{length}" height="{height}" rx="{h}" fill="#fff"/>'
    m += f'<path d="M{-pad} {-h}V{h}M{pad} {-h}V{h}" stroke="#000" stroke-width="{height*line:.1f}"/>'
    m += f'<g transform="rotate(45)"><path d="{drop(0, blood*0.32, blood, blood*2)}" fill="#000" stroke="#000" stroke-width="10" stroke-linejoin="round"/></g>'
    if dots:
        for sgn in (-1, 1):
            for k in (0.34, 0.62):
                x = sgn * (pad + (l - pad) * k)
                m += "".join(f'<circle cx="{x:.1f}" cy="{y:.1f}" r="{height*0.045:.1f}" fill="#000"/>' for y in (-h*0.42, h*0.42))
    return m

def mark(small=False):
    """The logo, drawn in a 512 square with nothing behind it. Returns (defs, shapes)."""
    scale = 0.60 if small else 0.578
    place = f"translate({CX} {CY}) rotate(-45) scale({scale})"
    strip = '<rect x="-260" y="-95" width="520" height="190" rx="95" mask="url(#p)"/>'
    if small:   # for 16 to 32 pixels: two fat drips, no dots, no filters, heavier pad lines, a bigger drop
        defs = f'<mask id="p" {BOX}>{plaster(dots=False, line=0.13, blood=52)}</mask>'
        badge = f'<g fill="{RED}"><circle cx="{CX}" cy="{CY}" r="{R}"/>{drips(((190, 66, 58), (318, 34, 50)), None)}</g>'
        return defs, f'{badge}<g fill="{CREAM}" transform="{place}">{strip}</g>'
    defs = f'{WET}{INK}<mask id="p" {BOX}>{plaster()}</mask>'
    badge = f'<g filter="url(#wet)" fill="{RED}"><circle cx="{CX}" cy="{CY}" r="{R}"/>{drips(((150, 20, 28), (200, 58, 32), (260, 24, 24), (312, 40, 28), (362, 14, 22)), (200, 58 + 32, 10))}</g>'
    return defs, f'{badge}<g filter="url(#ink)" fill="{CREAM}"><g transform="{place}">{strip}</g></g>'

def svg(name, body, defs="", size=512, note=""):
    open(HERE / name, "w").write(f'<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 {size} {size}" role="img" aria-label="plaster">\n{note}<defs>{defs}</defs>{body}</svg>\n')

d, m = mark();            svg("mark.svg", m, d)
ds, ms = mark(small=True); svg("mark-small.svg", ms, ds, note="<!-- For 16 to 32 pixels: two fat drips, no dots, no filters. -->\n")
svg("tile.svg", f'<rect width="512" height="512" rx="116" fill="{DARK}"/><g transform="translate(256 262) scale(0.80) translate(-256 -256)">{m}</g>', d)
svg("avatar.svg", f'<rect width="512" height="512" fill="{DARK}"/><g transform="translate(256 266) scale(0.66) translate(-256 -256)">{m}</g>', d, note="<!-- Square to the edge and drawn smaller: avatars are cropped to a circle. -->\n")

# The picture shown when a link to the repository is shared: 1280 by 640.
open(HERE / "social-preview.svg", "w").write(f'''<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 1280 640" role="img" aria-label="plaster">
<defs>{d}</defs><rect width="1280" height="640" fill="{DARK}"/>
<g transform="translate(64 96) scale(0.86)">{m}</g>
<g font-family="Inter, system-ui, sans-serif">
<text x="544" y="262" font-size="132" font-weight="700" fill="{CREAM}" letter-spacing="-3">plaster</text>
<text x="548" y="338" font-size="34" fill="{CREAM}" opacity=".88">A container runtime that learns what your</text>
<text x="548" y="384" font-size="34" fill="{CREAM}" opacity=".88">app needs, and asks before anything new.</text>
<text x="548" y="470" font-size="26" fill="{MUTED}">Design stage. Written in Blood. MIT.</text>
</g></svg>
''')

def png(src, out, w, h=None):
    subprocess.run(["rsvg-convert", "-w", str(w)] + (["-h", str(h)] if h else []) + [str(HERE / src), "-o", str(HERE / "png" / out)], check=True)
png("mark.svg", "mark-512.png", 512); png("tile.svg", "tile-512.png", 512); png("tile.svg", "tile-180.png", 180)
png("avatar.svg", "avatar-512.png", 512); png("mark-small.svg", "favicon-32.png", 32); png("mark-small.svg", "favicon-16.png", 16)
png("social-preview.svg", "social-preview.png", 1280, 640)
