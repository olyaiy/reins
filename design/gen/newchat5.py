"""New chat · round 4: round 3 without the spotlight. The model picker is
back inside the composer. Depth is kept to the least that still reads:
a fill a step up, a hairline ring, or a barely-there shadow. What varies is
how the sidebar meets the page, how dark the whole thing sits, and where
the greeting aligns.
"""
import sys, os
sys.path.insert(0, os.path.dirname(__file__))
import newchat_parts as P
from newchat_parts import *
OUT = sys.argv[1]

P.CHATS = [("Client update for Northwind", PEN, "now"), ("Q3 budget, the short version", BULB, "1h"),
           ("Notes from Tuesday's planning", CHAT, "4h"), ("Compare the two vendor quotes", LIST, "Tue"),
           ("Agenda for the March offsite", MAP, "Tue"), ("What the new expense policy means", BULB, "Mon"),
           ("Reply to Priya about the deadline", PEN, "Mon")]
GREET = ["Good evening.", "What are we working on?"]
PH = "Ask anything, or drop in a document"

DEPTH = {
    "fill": "",
    "ring": "box-shadow:inset 0 0 0 1px rgba(255,255,255,.06);",
    "soft": "box-shadow:inset 0 0 0 1px rgba(255,255,255,.04),0 1px 2px rgba(0,0,0,.18),0 8px 20px rgba(0,0,0,.14);",
}

def scene(*, side, main, comp, depth="fill", inset=False, center_greet=False, top="44%",
          title_col="#A9A49C", nav_col="#C4C0B9", greet_cols=("#E2DED7", "#6A665F"), panel="#6E6A64"):
    sb = sidebar(side, title_col=title_col, nav_col=nav_col, icon_col="#7F7B74")
    g = greet(GREET, size=34, weight=400, cols=greet_cols, align="center" if center_greet else "left")
    box = composer(700, h=128, bg=comp, ph=PH, ph_size=16.5).replace("min-height", DEPTH[depth] + "min-height", 1)
    stack = center(f'<div style="padding:0 6px 26px">{g}</div>{box}', top=top, width=700)
    if inset:
        return sb + (f'<div style="position:absolute;left:248px;top:8px;right:8px;bottom:8px;background:{main};border-radius:14px">'
                     f'{panel_btn(panel)}{stack}</div>')
    return sb + f'<div style="position:absolute;left:248px;top:0;right:0;bottom:0;background:{main}">{panel_btn(panel)}{stack}</div>'

BOARDS = [
    ("S1", "R4·1 · One shade, the box is just a step lighter",
     scene(side="#181716", main="#181716", comp="#22211F"), "#181716"),
    ("S2", "R4·2 · One shade, a hairline ring on the box",
     scene(side="#181716", main="#181716", comp="#201F1D", depth="ring"), "#181716"),
    ("S3", "R4·3 · A small step, fill only",
     scene(side="#141312", main="#1A1918", comp="#242321", inset=True), "#141312"),
    ("S4", "R4·4 · A small step, a whisper of shadow",
     scene(side="#141312", main="#1A1918", comp="#232220", inset=True, depth="soft"), "#141312"),
    ("S5", "R4·5 · Lighter sidebar, ring on the box",
     scene(side="#1C1B19", main="#171615", comp="#201F1D", depth="ring"), "#1C1B19"),
    ("S6", "R4·6 · One shade, centred greeting",
     scene(side="#181716", main="#181716", comp="#22211F", center_greet=True, depth="soft"), "#181716"),
    ("S7", "R4·7 · Charcoal: one shade, a little lighter overall",
     scene(side="#1F1E1C", main="#1F1E1C", comp="#292826", depth="ring", greet_cols=("#E6E2DB", "#77736C"),
           title_col="#AEA9A1", panel="#77736C"), "#1F1E1C"),
    ("S8", "R4·8 · Charcoal with a small step",
     scene(side="#1A1917", main="#211F1E", comp="#2B2A27", inset=True, greet_cols=("#E6E2DB", "#77736C"), panel="#77736C"), "#1A1917"),
]
for name, title, inner, win in BOARDS:
    open(os.path.join(OUT, f"New{name}.dc.html"), "w").write(board(title, inner, win))
print("\n".join(f"New{b[0]}\t{b[1]}" for b in BOARDS))
