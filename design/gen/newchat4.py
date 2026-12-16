"""New chat · round 3: B·5 and the original B, set in C·1's type, with no
suggestions. Lower contrast throughout. What varies is how the sidebar and
the main area meet (one shade, a small step, a lighter sidebar, a shadow
seam), whether there's soft light, and where the model picker sits.

Sample chats are office work: Reins is for professionals who aren't developers.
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

def scene(*, side, main, inset=False, light=False, below=False, center_greet=False, top="44%",
          title_col="#A9A49C", nav_col="#C4C0B9", seam=False, comp="#232220", greet_cols=("#E2DED7", "#6A665F")):
    sb = sidebar(side, title_col=title_col, nav_col=nav_col, icon_col="#7F7B74")
    lit = ('<div style="position:absolute;inset:0;background:radial-gradient(ellipse 720px 480px at 50% 46%, '
           'rgba(255,238,215,.05), transparent 70%);pointer-events:none"></div>') if light else ""
    g = greet(GREET, size=34, weight=400, cols=greet_cols, align="center" if center_greet else "left")
    box = composer(700, h=124 if below else 128, bg=comp, ph=PH, ph_size=16.5, shadow=True, show_model=not below)
    under = (f'<div style="display:flex;align-items:center;margin-top:10px;padding:0 4px">{model("#86827A", "#5A5650", 12.5)}'
             f'<span style="flex:1"></span><span style="font-size:12px;color:#57534D">⏎ send&nbsp;&nbsp;&nbsp;⇧⏎ new line</span></div>') if below else ""
    stack = center(f'<div style="padding:0 6px 26px">{g}</div>{box}{under}', top=top, width=700)
    if inset:
        area = (f'<div style="position:absolute;left:248px;top:8px;right:8px;bottom:8px;background:{main};border-radius:14px;overflow:hidden">'
                f'{lit}{panel_btn("#77736C")}{stack}</div>')
    else:
        shadow = "box-shadow:-18px 0 40px -12px rgba(0,0,0,.45);border-radius:14px 0 0 14px;" if seam else ""
        area = (f'<div style="position:absolute;left:248px;top:0;right:0;bottom:0;background:{main};{shadow}overflow:hidden">'
                f'{lit}{panel_btn("#6E6A64")}{stack}</div>')
    return sb + area

BOARDS = [
    ("R1", "R3·1 · One shade, no light, model in the box",
     scene(side="#181716", main="#181716"), "#181716"),
    ("R2", "R3·2 · One shade, soft light, model below",
     scene(side="#181716", main="#181716", light=True, below=True), "#181716"),
    ("R3", "R3·3 · One shade, the sidebar steps back by its text",
     scene(side="#181716", main="#181716", below=True, title_col="#8B867F", nav_col="#A9A49C", top="46%"), "#181716"),
    ("R4", "R3·4 · A small step: the page sits a shade up",
     scene(side="#141312", main="#1A1918", inset=True, comp="#252422"), "#141312"),
    ("R5", "R3·5 · A small step, with light, model below",
     scene(side="#141312", main="#1A1918", inset=True, light=True, below=True, comp="#252422"), "#141312"),
    ("R6", "R3·6 · Turned around: the sidebar is the lighter one",
     scene(side="#1D1C1A", main="#161514", below=True), "#1D1C1A"),
    ("R7", "R3·7 · One shade, the page casts a soft seam",
     scene(side="#171615", main="#1A1918", seam=True, light=True), "#171615"),
    ("R8", "R3·8 · Centred, as in B·5, two-tone",
     scene(side="#181716", main="#181716", light=True, below=True, center_greet=True), "#181716"),
]
for name, title, inner, win in BOARDS:
    open(os.path.join(OUT, f"New{name}.dc.html"), "w").write(board(title, inner, win))
print("\n".join(f"New{b[0]}\t{b[1]}" for b in BOARDS))
