"""Draw the first run of a container, painted in line. One tall PDF. Uses sheetlib.py, which is beside it. Run it as `python3 first-run.py out.pdf`."""
import sys
from sheetlib import COLS, vis, sel, rule, status, render

HEAD7 = ["[[d:$]] plastermon",
         "[[t:plastermon]] · 7 containers · [[g:watching]]",
         ""]

ITEM = "1  reports  [[n:FIRST RUN]] so far    2 addresses · 96 files"
ITEM_PLAIN = "1  reports  FIRST RUN so far    2 addresses · 96 files"
KEYS = "[[k:enter]] open  [[k:s]] seen  [[k:/]] commands  [[k:q]] quit"

appears = HEAD7 + [
    "  Since you last looked [[d:(yesterday 15:10)]]",
    "  [[d:16:20]]  reports  started, image 9c1d77e",
    "  [[d:16:20]]  reports  [[n:FIRST RUN]] plaster has not seen it before",
    "  6 containers did nothing new [[d:web-api web-front …]]",
    "",
    "~" + rule("To review · [[n:1]]"),
    "~" + sel(ITEM_PLAIN),
    "~" + rule(),
    "~" + status(""),
    "~" + KEYS,
]

opened = ["[[d:  …]]",
          "  [[d:16:20]]  reports  [[n:FIRST RUN]] plaster has not seen it before",
          "  6 containers did nothing new [[d:web-api web-front …]]",
          "",
          "~" + rule("To review · [[n:1]]"),
          "~" + sel(ITEM_PLAIN),
          "~     Network   listened on 0.0.0.0:9000",
          "~               connected to 10.0.4.12:1521   31 times",
          "~     Files     read 88 under /app, /usr/lib, /etc/ssl",
          "~               wrote 8 under /app/out, /tmp",
          "~     Programs  started /usr/bin/wkhtmltopdf   4 times",
          "~     [[d:everything since 16:20 yesterday, and still running]]",
          "~" + rule(),
          "~" + status(""),
          "~[[k:enter]] close  [[k:s]] seen  [[k:f]] full list  [[k:q]] quit",
          ]

seen = ["[[d:  …]]",
        "  [[d:16:20]]  reports  [[n:FIRST RUN]] plaster has not seen it before",
        "  6 containers did nothing new [[d:web-api web-front …]]",
        "  [[d:08:43]]  you      marked the first run of reports as seen",
        "  [[d:                From now on, only what differs is new]]",
        "",
        "~" + rule(),
        "~" + status("[[d:nothing to review]]"),
        "~[[k:/]] commands  [[k:q]] quit",
        ]

nextday = HEAD7 + [
    "  Since you last looked [[d:(yesterday 08:43)]]",
    "  [[d:23:02]]  reports  [[n:NEW]] connected to 198.51.100.7:25",
    "  6 containers did nothing new [[d:web-api web-front …]]",
    "",
    "~" + rule("To review · [[n:1]]"),
    "~" + sel("1  reports  connected to 198.51.100.7:25         2 times"),
    "~" + rule(),
    "~" + status(""),
    "~" + KEYS,
]

firstever = ["[[d:$]] plastermon",
             "[[t:plastermon]] · 6 containers · [[g:watching]]",
             "",
             "  First time here. plaster has watched since 11 Dec.",
             "  Every container is on its first run,",
             "  so there is nothing to compare with yet.",
             "",
             "~" + rule("To review · [[n:6]]"),
             "~" + sel("1  web-api    FIRST RUN so far   3 addresses ·  458 files"),
             "~2  web-front  [[n:FIRST RUN]] so far   2 addresses ·   96 files",
             "~3  worker     [[n:FIRST RUN]] so far   1 address   · 1204 files",
             "~4  db         [[n:FIRST RUN]] so far   1 address   ·  310 files",
             "~5  cache      [[n:FIRST RUN]] so far   1 address   ·   12 files",
             "~6  proxy      [[n:FIRST RUN]] so far   4 addresses ·   40 files",
             "~" + rule(),
             "~" + status(""),
             "~" + KEYS,
             ]

for name, scr in [("appears", appears), ("opened", opened), ("seen", seen),
                  ("nextday", nextday), ("firstever", firstever)]:
    for ln in scr:
        if len(vis(ln.lstrip("~"))) > COLS:
            sys.exit(f"{name}: line too wide ({len(vis(ln.lstrip('~')))}): {vis(ln)}")

page = [
    ("title", "The first run"),
    ("sub", "plastermon in a terminal, painted in line · a sketch for the owner, not yet a design"),
    ("p", "The first time plaster watches a container, everything it does is new. "
          "Shown one by one, that is hundreds of things to review, and she would stop reading. "
          "So a first run is one thing to review, however much the container did."),
    ("legend", None),

    ("h", "1", "A new container", "the day after it was deployed"),
    ("cap", "One line in the feed, one item to review. Not 96"),
    ("term", appears),

    ("h", "2", "She opens it", "what it did, grouped"),
    ("cap", "Folders and counts, in the three groups a person asks about"),
    ("term", opened),
    ("note", "Why it fits", "grouped by folder, a whole first run is five or six lines. The full list is one key away, in the fuller view."),

    ("h", "3", "She marks it seen", "the container is now known"),
    ("cap", "The feed keeps what she did, and says what changes"),
    ("term", seen),

    ("h", "4", "The next morning", "only what differs"),
    ("cap", "From here on it behaves like every other container"),
    ("term", nextday),

    ("h", "5", "The very first time", "plastermon has never been opened"),
    ("cap", "Six containers, six items. Still one each"),
    ("term", firstever),

    ("h", "+", "The rules behind it", "five, in plain words"),
    ("note", "One item", "a first run is one thing to review, however much the container did."),
    ("note", "It folds", "until she marks it seen, everything more the container does joins that one item. It never becomes two."),
    ("note", "Then known", "once seen, the container is known. After that, only what differs is new."),
    ("note", "Never by itself", "plastermon does not mark a first run seen for her. New behaviour waits for a person."),
    ("note", "No new word", "it is called a first run, and she marks it seen, like anything else. No \u201cbaseline\u201d."),

    ("h", "?", "What is open", "four things"),
    ("note", "What differs", "is a new file in a known folder new? It should not be, or every deploy floods the list. Where the line goes needs real data."),
    ("note", "Same container", "what makes tomorrow's run the same container as today's. With the architect."),
    ("note", "Sixty at once", "a machine with sixty first runs is sixty items. Not designed."),
    ("note", "Later", "a first run she has seen is the natural start of a rule file. Not designed, and not in 0.2.0."),

    ("foot", "Made-up data, 60 columns wide to be read on a phone. Nothing here has been built or run."),
]

render(sys.argv[1], "The first run", page)
