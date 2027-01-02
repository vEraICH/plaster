"""Draw the morning check (steps 2 to 4) in three console families, as one tall PDF.

Markup inside a screen line: [[s:text]] where s is a style letter.
  n = new (amber, bold)   d = dim   h = selected row (reverse)
  t = title (bold)        g = live (green)   k = key (bold)
"""
import re
import sys
from reportlab.pdfgen import canvas
from reportlab.pdfbase import pdfmetrics
from reportlab.pdfbase.ttfonts import TTFont
from reportlab.lib.colors import HexColor

D = "/usr/share/fonts/truetype/dejavu/"
pdfmetrics.registerFont(TTFont("Mono", D + "DejaVuSansMono.ttf"))
pdfmetrics.registerFont(TTFont("MonoB", D + "DejaVuSansMono-Bold.ttf"))
pdfmetrics.registerFont(TTFont("Sans", D + "DejaVuSans.ttf"))
pdfmetrics.registerFont(TTFont("SansB", D + "DejaVuSans-Bold.ttf"))

COLS = 60
FS = 10.4                      # mono size
CW = FS * 0.602                # DejaVu Sans Mono advance
LH = FS * 1.22
PAGE_W = 420
MARGIN = 22
TERM_PAD = 8

BG = HexColor("#14161a")
FG = HexColor("#d6d9de")
DIM = HexColor("#7d838d")
NEW = HexColor("#f2b134")
LIVE = HexColor("#6cc57a")
SEL_BG = HexColor("#d6d9de")
SEL_FG = HexColor("#14161a")
INK = HexColor("#1b1d21")
SOFT = HexColor("#5a6069")
RED = HexColor("#dc1f3a")

TOKEN = re.compile(r"\[\[(\w):(.*?)\]\]")


def vis(s):
    return TOKEN.sub(lambda m: m.group(2), s)


def pad(s, width):
    return s + " " * max(0, width - len(vis(s)))


def box(title, lines, width, height):
    inner = width - 2
    top = "┌─ " + title + " " + "─" * (inner - len(vis(title)) - 3) + "┐"
    out = [top]
    body = list(lines) + [""] * (height - 2 - len(lines))
    for ln in body[: height - 2]:
        out.append("│" + pad(ln, inner) + "│")
    out.append("└" + "─" * inner + "┘")
    return out


def hjoin(a, b):
    return [x + y for x, y in zip(a, b)]


def sel(text, width):
    return "[[h:" + pad(text, width) + "]]"


def header(left, right):
    gap = COLS - len(vis(left)) - len(vis(right))
    return left + " " * gap + right


def segments(line):
    pos = 0
    for m in TOKEN.finditer(line):
        if m.start() > pos:
            yield "", line[pos:m.start()]
        yield m.group(1), m.group(2)
        pos = m.end()
    if pos < len(line):
        yield "", line[pos:]


# ---------------------------------------------------------------- screens

LW, RW = 22, 38
FOOT_A = "[[k:↑↓]] move  [[k:tab]] next panel  [[k:enter]] open  [[k:?]] help  [[k:q]] quit"

containers = [
    "[[n:●]] web-api     [[n:2 new]]",
    "  web-front",
    "  worker",
    "  db",
    "  cache",
    "  proxy",
]


def fam_a(step4):
    left_lines = []
    for i, c in enumerate(containers):
        if i == 0 and not step4:
            left_lines.append(sel("● web-api     2 new", LW - 2))
        else:
            left_lines.append(c)
    left = box("Containers", left_lines, LW, 17)
    new_lines = [
        "[[n:NEW]] connected to 203.0.113.40:443",
        "[[n:NEW]] wrote under /app/cache",
    ]
    if step4:
        new_lines[0] = sel("NEW connected to 203.0.113.40:443", RW - 2)
    top = box("web-api · new since last run", new_lines, RW, 5)
    if step4:
        bottom = box("This connection", [
            "connected to 203.0.113.40:443",
            "",
            "first    02:14 today",
            "last     08:37 today",
            "times    9",
            "before   never, in 14 earlier runs",
            "",
            "[[d:plaster saw the address, not a name]]",
        ], RW, 12)
        foot = "[[k:↑↓]] move  [[k:esc]] back  [[k:c]] copy line  [[k:?]] help  [[k:q]] quit"
    else:
        bottom = box("web-api · everything this run", [
            "Network   listened 0.0.0.0:8080",
            "          10.0.4.12:1521   212 times",
            "          [[n:203.0.113.40:443   9 times]]",
            "Files     read 412 files",
            "          wrote /app/logs   38 files",
            "          [[n:wrote /app/cache   5 files]]",
            "Programs  none started",
            "",
            "[[g:Watched all night, no gaps]]",
        ], RW, 12)
        foot = FOOT_A
    right = top + bottom
    rows = [header(" [[t:plastermon]]", "[[g:LIVE]]  08:41 ")]
    rows += hjoin(left, right)
    rows.append(" " + foot)
    return rows


def fam_b(level):
    if level == 1:
        rows = [header(" [[t:plastermon]]  containers", "[[g:LIVE]]  08:41 ")]
        body = [
            "[[d:NAME        WATCHED   NEW   NETWORK   FILES   STARTED]]",
            sel("web-api     live      2     3         458     22:05", COLS - 2),
            "web-front   live      -     2         96      19 Dec",
            "worker      live      -     1         1204    19 Dec",
            "db          live      -     1         310     11 Dec",
            "cache       live      -     1         12      11 Dec",
            "proxy       live      -     4         40      11 Dec",
        ]
        rows += box("Containers · 6 · [[n:1 with something new]]", body, COLS, 13)
        rows.append(" [[k:↑↓]] move  [[k:enter]] open  [[k:/]] filter  [[k:?]] help  [[k:q]] quit")
    elif level == 2:
        rows = [header(" [[t:plastermon]]  containers [[d:›]] web-api", "[[g:LIVE]]  08:41 ")]
        body = [
            "[[n:NEW SINCE LAST RUN]]",
            sel("  connected to 203.0.113.40:443            9 times", COLS - 2),
            "  [[n:wrote under /app/cache                   5 files]]",
            "",
            "[[d:NETWORK]]",
            "  listened on 0.0.0.0:8080",
            "  connected to 10.0.4.12:1521            212 times",
            "[[d:FILES]]",
            "  read 412 files under /app, /usr/lib, /etc/ssl",
            "  wrote /app/logs                         38 files",
            "  wrote /tmp                               3 files",
            "[[d:PROGRAMS]]",
            "  none started",
        ]
        rows += box("web-api · run of 22:05 · [[g:watched, no gaps]]", body, COLS, 16)
        rows.append(" [[k:↑↓]] move  [[k:enter]] open  [[k:esc]] back  [[k:?]] help  [[k:q]] quit")
    else:
        rows = [header(" [[t:plastermon]]  [[d:… ›]] web-api [[d:›]] connection", "[[g:LIVE]]  08:41 ")]
        body = [
            "[[n:NEW]]  connected to 203.0.113.40:443",
            "",
            "first    02:14 today",
            "last     08:37 today",
            "times    9",
            "before   never, in 14 earlier runs",
            "",
            "[[d:plaster saw the address, not a name]]",
        ]
        rows += box("One thing web-api did", body, COLS, 11)
        rows.append(" [[k:esc]] back  [[k:c]] copy line  [[k:?]] help  [[k:q]] quit")
    return rows


def fam_c(step4):
    rows = [header(" [[t:plastermon]]", "[[g:LIVE]]  08:41 ")]
    rows.append(" 6 containers   6 watched   [[n:2 new things]]   0 gaps")
    rows.append("")
    body = [
        "[[d:     CONTAINER   DID        WHAT                  COUNT]]",
        sel("NEW  web-api     connected  203.0.113.40:443          9", COLS - 2),
        "[[n:NEW  web-api     wrote      /app/cache                5]]",
    ]
    if step4:
        body += [
            "[[d:     │ first 02:14 today · last 08:37 today]]",
            "[[d:     │ never before, in 14 earlier runs]]",
        ]
        body = [body[0], body[1], body[3], body[4], body[2]]
    body += [
        "     worker      read       /srv/jobs              1204",
        "     web-api     read       /app, /usr/lib          412",
        "     db          read       /var/lib/postgresql     310",
        "     web-api     connected  10.0.4.12:1521          212",
        "     web-front   read       /usr/share/nginx         96",
        "     web-api     wrote      /app/logs                38",
        "     proxy       listened   0.0.0.0:443               1",
        "[[d:     … 14 more rows]]",
    ]
    rows += box("Everything, new first", body, COLS, 16)
    if step4:
        rows.append(" [[k:↑↓]] move  [[k:enter]] close  [[k:n]] new only  [[k:/]] filter  [[k:q]] quit")
    else:
        rows.append(" [[k:↑↓]] move  [[k:enter]] detail  [[k:n]] new only  [[k:/]] filter  [[k:q]] quit")
    return rows


for name, scr in [("a1", fam_a(False)), ("a2", fam_a(True)), ("b1", fam_b(1)),
                  ("b2", fam_b(2)), ("b3", fam_b(3)), ("c1", fam_c(False)), ("c2", fam_c(True))]:
    for ln in scr:
        if len(vis(ln)) > COLS:
            sys.exit(f"{name}: line too wide ({len(vis(ln))}): {vis(ln)}")

# ---------------------------------------------------------------- the page

page = [
    ("title", "The morning check, three ways"),
    ("sub", "plastermon in a terminal · steps 2 to 4 of the journey · a sketch to compare, not a design"),
    ("p", "She opens plastermon to learn one thing: did web-api do anything it never did before? "
          "The same night, the same data, drawn in three families."),
    ("legend", None),

    ("h", "A", "Fixed panels", "the lazygit way"),
    ("cap", "Steps 2 and 3 · she arrives, and the answer is already on screen"),
    ("term", fam_a(False)),
    ("cap", "Step 4 · tab to the new things, the lower panel becomes the detail"),
    ("term", fam_a(True)),
    ("note", "Keys to the answer", "0"),
    ("note", "Good at", "everything in view at once. The list of containers never leaves, so she always knows where she is."),
    ("note", "Strains when", "the terminal is narrow, or a path is long: each panel is small."),

    ("h", "B", "Drill-down", "the k9s way"),
    ("cap", "Step 2 · one table, one row says it has something new"),
    ("term", fam_b(1)),
    ("cap", "Step 3 · enter opens the container, new things first"),
    ("term", fam_b(2)),
    ("cap", "Step 4 · enter again opens the one thing"),
    ("term", fam_b(3)),
    ("note", "Keys to the answer", "1"),
    ("note", "Good at", "room. Every screen has the full width, and it works the same for 6 containers or 60."),
    ("note", "Strains when", "she wants to compare: each step hides the one before it."),

    ("h", "C", "Summary with one list", "the htop way"),
    ("cap", "Steps 2 and 3 · totals on top, every container's doings in one list"),
    ("term", fam_c(False)),
    ("cap", "Step 4 · enter opens the row in place"),
    ("term", fam_c(True)),
    ("note", "Keys to the answer", "0"),
    ("note", "Good at", "\u201cwhat is new anywhere?\u201d One glance covers the whole machine."),
    ("note", "Strains when", "she wants one container's whole story: its rows are mixed in with the others."),

    ("foot", "Made-up data. Not drawn: step 5, what plaster did not see, and a plaster that is not live. "
             "Drawn at 60 columns to be read on a phone; a real terminal is 80 or wider."),
]


def wrap(text, font, size, width):
    words, lines, cur = text.split(), [], ""
    for w in words:
        t = (cur + " " + w).strip()
        if pdfmetrics.stringWidth(t, font, size) <= width:
            cur = t
        else:
            lines.append(cur)
            cur = w
    if cur:
        lines.append(cur)
    return lines


TEXT_W = PAGE_W - 2 * MARGIN
TERM_W = COLS * CW + 2 * TERM_PAD
TERM_X = (PAGE_W - TERM_W) / 2


def height_of(item):
    k = item[0]
    if k == "title":
        return 34
    if k == "sub":
        return len(wrap(item[1], "Sans", 8.5, TEXT_W)) * 12 + 10
    if k == "p":
        return len(wrap(item[1], "Sans", 10.5, TEXT_W)) * 15 + 8
    if k == "legend":
        return 26
    if k == "h":
        return 58
    if k == "cap":
        return len(wrap(item[1], "SansB", 9.5, TEXT_W)) * 13 + 6
    if k == "term":
        return len(item[1]) * LH + 2 * TERM_PAD + 14
    if k == "note":
        return len(wrap(item[2], "Sans", 10, TEXT_W - 110)) * 14 + 4
    if k == "foot":
        return len(wrap(item[1], "Sans", 8.5, TEXT_W)) * 12 + 24
    return 0


PAGE_H = sum(height_of(i) for i in page) + 2 * MARGIN
c = canvas.Canvas(sys.argv[1], pagesize=(PAGE_W, PAGE_H))
c.setTitle("The morning check, three ways")
c.setFillColor(HexColor("#fbfaf8"))
c.rect(0, 0, PAGE_W, PAGE_H, stroke=0, fill=1)
y = PAGE_H - MARGIN


def draw_term(rows, top):
    h = len(rows) * LH + 2 * TERM_PAD
    c.setFillColor(BG)
    c.roundRect(TERM_X, top - h, TERM_W, h, 5, stroke=0, fill=1)
    ty = top - TERM_PAD - FS
    for ln in rows:
        x = TERM_X + TERM_PAD
        for style, text in segments(ln):
            w = len(text) * CW
            font, colour = "Mono", FG
            if style == "n":
                font, colour = "MonoB", NEW
            elif style == "d":
                colour = DIM
            elif style == "g":
                colour = LIVE
            elif style in ("t", "k"):
                font = "MonoB"
            elif style == "h":
                c.setFillColor(SEL_BG)
                c.rect(x, ty - FS * 0.28, w, LH, stroke=0, fill=1)
                font, colour = "MonoB", SEL_FG
            c.setFillColor(colour)
            c.setFont(font, FS)
            # one glyph per cell, so box lines and columns stay true
            for i, ch in enumerate(text):
                if ch != " ":
                    c.drawString(x + i * CW, ty, ch)
            x += w
        ty -= LH


for item in page:
    k = item[0]
    h = height_of(item)
    if k == "title":
        c.setFillColor(INK)
        c.setFont("SansB", 19)
        c.drawString(MARGIN, y - 22, item[1])
    elif k == "sub":
        c.setFillColor(SOFT)
        c.setFont("Sans", 8.5)
        for i, ln in enumerate(wrap(item[1], "Sans", 8.5, TEXT_W)):
            c.drawString(MARGIN, y - 10 - i * 12, ln)
    elif k == "p":
        c.setFillColor(INK)
        c.setFont("Sans", 10.5)
        for i, ln in enumerate(wrap(item[1], "Sans", 10.5, TEXT_W)):
            c.drawString(MARGIN, y - 12 - i * 15, ln)
    elif k == "legend":
        x = MARGIN
        c.setFont("Sans", 8.5)
        for colour, label in [(NEW, "new since the last run"), (SEL_BG, "where her cursor is"), (LIVE, "plaster is watching")]:
            c.setFillColor(BG)
            c.roundRect(x, y - 16, 12, 12, 2, stroke=0, fill=1)
            c.setFillColor(colour)
            c.rect(x + 3, y - 13, 6, 6, stroke=0, fill=1)
            c.setFillColor(SOFT)
            c.drawString(x + 16, y - 13, label)
            x += 16 + pdfmetrics.stringWidth(label, "Sans", 8.5) + 14
    elif k == "h":
        c.setStrokeColor(HexColor("#d9d6d0"))
        c.setLineWidth(0.6)
        c.line(MARGIN, y - 16, PAGE_W - MARGIN, y - 16)
        c.setFillColor(RED)
        c.circle(MARGIN + 11, y - 40, 11, stroke=0, fill=1)
        c.setFillColor(HexColor("#ffffff"))
        c.setFont("SansB", 12)
        c.drawCentredString(MARGIN + 11, y - 44.5, item[1])
        c.setFillColor(INK)
        c.setFont("SansB", 15)
        c.drawString(MARGIN + 30, y - 45, item[2])
        w = pdfmetrics.stringWidth(item[2], "SansB", 15)
        c.setFillColor(SOFT)
        c.setFont("Sans", 10)
        c.drawString(MARGIN + 30 + w + 8, y - 45, item[3])
    elif k == "cap":
        c.setFillColor(INK)
        c.setFont("SansB", 9.5)
        for i, ln in enumerate(wrap(item[1], "SansB", 9.5, TEXT_W)):
            c.drawString(MARGIN, y - 11 - i * 13, ln)
    elif k == "term":
        draw_term(item[1], y - 2)
    elif k == "note":
        c.setFillColor(SOFT)
        c.setFont("SansB", 9)
        c.drawString(MARGIN, y - 11, item[1])
        c.setFillColor(INK)
        c.setFont("Sans", 10)
        for i, ln in enumerate(wrap(item[2], "Sans", 10, TEXT_W - 110)):
            c.drawString(MARGIN + 110, y - 11 - i * 14, ln)
    elif k == "foot":
        c.setFillColor(SOFT)
        c.setFont("Sans", 8.5)
        for i, ln in enumerate(wrap(item[1], "Sans", 8.5, TEXT_W)):
            c.drawString(MARGIN, y - 24 - i * 12, ln)
    y -= h

c.save()
print("page", PAGE_W, "x", round(PAGE_H))
