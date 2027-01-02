"""Draw the morning check painted in line: the feed scrolls, the inbox sticks. One tall PDF.

Markup inside a screen line: [[s:text]] where s is a style letter.
  n = new (amber, bold)   d = dim   h = selected row (reverse)
  t = title (bold)        g = live (green)   k = key (bold)
  w = not watched (red, bold)
A line that starts with ~ belongs to the live area, which is repainted.
Every other line is printed once and stays in the terminal's history.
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
FS = 10.4
CW = FS * 0.602
LH = FS * 1.22
PAGE_W = 420
MARGIN = 22
TERM_PAD = 8

BG = HexColor("#14161a")
LIVE_BG = HexColor("#232832")
FG = HexColor("#d6d9de")
DIM = HexColor("#7d838d")
NEW = HexColor("#f2b134")
LIVE = HexColor("#6cc57a")
WARN = HexColor("#ff6b7d")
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


def sel(text):
    return "[[h:" + pad(text, COLS) + "]]"


def rule(label=""):
    if not label:
        return "[[d:" + "─" * COLS + "]]"
    head = "─ " + label + " "
    return "[[d:─ ]]" + label + " [[d:" + "─" * (COLS - len(vis(head))) + "]]"


def status(left):
    right = "[[g:LIVE]] 08:41"
    return left + " " * (COLS - len(vis(left)) - len(vis(right))) + right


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

HEAD = ["[[d:$]] plastermon",
        "[[t:plastermon]] · 6 containers · [[g:watching]]",
        ""]

FEED = [
    "  Since you last looked [[d:(yesterday 17:52)]]",
    "  [[d:22:05]]  web-api  started, image 4f2a91c",
    "  [[d:02:14]]  web-api  [[n:NEW]] connected to 203.0.113.40:443",
    "  [[d:02:14]]  web-api  [[n:NEW]] wrote under /app/cache",
    "  [[d:03:30]]  worker   [[w:NOT WATCHED]] for 4 minutes",
    "  4 containers did nothing new [[d:web-front db cache proxy]]",
    "",
]

ITEM1 = "1  web-api  connected to 203.0.113.40:443       9 times"
ITEM2 = "2  web-api  wrote under /app/cache              5 files"
ITEM3 = "3  web-api  connected to 203.0.113.41:443       1 time"
KEYS = "[[k:enter]] open  [[k:s]] seen  [[k:/]] commands  [[k:q]] quit"

quiet = HEAD + [
    "  [[g:Nothing new]] since you last looked [[d:(yesterday 17:52)]]",
    "  [[d:6 containers watched all night, no gaps]]",
    "",
    "~" + rule(),
    "~" + status("[[d:nothing to review]]"),
    "~[[k:/]] commands  [[k:q]] quit",
]

arrive = HEAD + FEED + [
    "~" + rule("To review · [[n:2]]"),
    "~" + sel(ITEM1),
    "~" + ITEM2,
    "~" + rule(),
    "~" + status(""),
    "~" + KEYS,
]

closer = ["[[d:  …]]"] + FEED[3:] + [
    "~" + rule("To review · [[n:2]]"),
    "~" + sel(ITEM1),
    "~     first 02:14 today · last 08:37 today",
    "~     never before, in 14 earlier runs",
    "~     [[d:plaster saw the address, not a name]]",
    "~" + ITEM2,
    "~" + rule(),
    "~" + status(""),
    "~[[k:enter]] close  [[k:s]] seen  [[k:/]] commands  [[k:q]] quit",
]

news = ["[[d:  …]]"] + FEED[4:6] + [
    "  [[d:08:42]]  web-api  [[n:NEW]] connected to 203.0.113.41:443",
    "",
    "~" + rule("To review · [[n:3]]"),
    "~" + sel(ITEM1),
    "~" + ITEM2,
    "~[[n:" + ITEM3 + "]]",
    "~" + rule(),
    "~" + status(""),
    "~" + KEYS,
]

leave = HEAD + FEED[:6] + [
    "  [[d:08:42]]  web-api  [[n:NEW]] connected to 203.0.113.41:443",
    "  [[d:08:44]]  you      marked 3 as seen · nothing left to review",
    "[[d:$]] ▮",
]

for name, scr in [("quiet", quiet), ("arrive", arrive), ("closer", closer), ("news", news), ("leave", leave)]:
    for ln in scr:
        if len(vis(ln.lstrip("~"))) > COLS:
            sys.exit(f"{name}: line too wide ({len(vis(ln))}): {vis(ln)}")

# ---------------------------------------------------------------- the page

page = [
    ("title", "The morning check, in line"),
    ("sub", "plastermon in a terminal · D, E and F as one · a sketch to compare, not a design"),
    ("p", "The Claude Code way: plastermon paints in her terminal's own flow and takes no separate screen. "
          "Three ideas share it. What happened is a feed that scrolls up into history. "
          "What nobody has looked at yet is an inbox that stays at the bottom. Both are plain text she can copy."),
    ("legend", None),

    ("h", "1", "A quiet day", "step 3, when the answer is no"),
    ("cap", "She types one word and can stop reading after one line"),
    ("term", quiet),

    ("h", "2", "She arrives", "steps 1, 2, 3 and 5"),
    ("cap", "The night is printed once, in order. What needs her stays below it"),
    ("term", arrive),
    ("note", "Keys to the answer", "0"),
    ("note", "Step 5, trust", "the gap in watching is a line in the feed, in words, at the time it happened."),

    ("h", "3", "She looks closer", "step 4"),
    ("cap", "Enter opens the item where it is. Nothing else moves"),
    ("term", closer),

    ("h", "4", "News arrives", "while she is looking"),
    ("cap", "One new line joins the feed, and the inbox grows by one"),
    ("term", news),

    ("h", "5", "She leaves", "step 6"),
    ("cap", "The live area is gone. The night is still in her terminal, to copy or scroll back to"),
    ("term", leave),

    ("h", "+", "How it weighs up", "against A, B and C"),
    ("note", "Good at", "the two-minute visit. The answer is text in her own terminal, and it is still there after she quits."),
    ("note", "Also good at", "honesty. A gap, or a plaster that went away, is one more line in the feed, at its own time."),
    ("note", "Strains when", "there is a lot to show. A first run makes everything new, and one container's whole story is hundreds of rows. It needs a second view for that, and A or B could be it."),
    ("note", "Needs", "somewhere to keep \u201cseen\u201d, and a Blood that can paint in line. Neither is known yet."),

    ("foot", "Made-up data, 60 columns wide to be read on a phone. Not drawn: typed commands, a plaster that is not live, "
             "and the first run of a container."),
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
NOTE_X = 112


def height_of(item):
    k = item[0]
    if k == "title":
        return 34
    if k == "sub":
        return len(wrap(item[1], "Sans", 8.5, TEXT_W)) * 12 + 10
    if k == "p":
        return len(wrap(item[1], "Sans", 10.5, TEXT_W)) * 15 + 8
    if k == "legend":
        return 44
    if k == "h":
        return 58
    if k == "cap":
        return len(wrap(item[1], "SansB", 9.5, TEXT_W)) * 13 + 6
    if k == "term":
        return len(item[1]) * LH + 2 * TERM_PAD + 14
    if k == "note":
        return len(wrap(item[2], "Sans", 10, TEXT_W - NOTE_X)) * 14 + 4
    if k == "foot":
        return len(wrap(item[1], "Sans", 8.5, TEXT_W)) * 12 + 24
    return 0


PAGE_H = sum(height_of(i) for i in page) + 2 * MARGIN
c = canvas.Canvas(sys.argv[1], pagesize=(PAGE_W, PAGE_H))
c.setTitle("The morning check, in line")
c.setFillColor(HexColor("#fbfaf8"))
c.rect(0, 0, PAGE_W, PAGE_H, stroke=0, fill=1)
y = PAGE_H - MARGIN


def draw_term(rows, top):
    h = len(rows) * LH + 2 * TERM_PAD
    c.setFillColor(BG)
    c.roundRect(TERM_X, top - h, TERM_W, h, 5, stroke=0, fill=1)
    ty = top - TERM_PAD - FS
    for ln in rows:
        if ln.startswith("~"):
            ln = ln[1:]
            c.setFillColor(LIVE_BG)
            c.rect(TERM_X, ty - FS * 0.28, TERM_W, LH + 0.3, stroke=0, fill=1)
        x = TERM_X + TERM_PAD
        for style, text in segments(ln):
            w = len(text) * CW
            font, colour = "Mono", FG
            if style == "n":
                font, colour = "MonoB", NEW
            elif style == "w":
                font, colour = "MonoB", WARN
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
            for i, ch in enumerate(text):
                if ch != " ":
                    c.drawString(x + i * CW, ty, ch)
            x += w
        ty -= LH


def swatch(x, yy, colour, label, band=False):
    c.setFillColor(LIVE_BG if band else BG)
    c.roundRect(x, yy - 3, 12, 12, 2, stroke=0, fill=1)
    if colour is not None:
        c.setFillColor(colour)
        c.rect(x + 3, yy, 6, 6, stroke=0, fill=1)
    c.setFillColor(SOFT)
    c.setFont("Sans", 8.5)
    c.drawString(x + 16, yy, label)
    return x + 16 + pdfmetrics.stringWidth(label, "Sans", 8.5) + 14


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
        x = swatch(MARGIN, y - 13, None, "printed once, stays in history")
        swatch(x, y - 13, None, "the live area, repainted", band=True)
        x = swatch(MARGIN, y - 31, NEW, "new")
        x = swatch(x, y - 31, WARN, "not watched")
        x = swatch(x, y - 31, SEL_BG, "her cursor")
        swatch(x, y - 31, LIVE, "plaster is watching")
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
        for i, ln in enumerate(wrap(item[2], "Sans", 10, TEXT_W - NOTE_X)):
            c.drawString(MARGIN + NOTE_X, y - 11 - i * 14, ln)
    elif k == "foot":
        c.setFillColor(SOFT)
        c.setFont("Sans", 8.5)
        for i, ln in enumerate(wrap(item[1], "Sans", 8.5, TEXT_W)):
            c.drawString(MARGIN, y - 24 - i * 12, ln)
    y -= h

c.save()
print("page", PAGE_W, "x", round(PAGE_H))
