"""Sidebar · round 1: six whole-look directions for the chat sidebar.

Today's sidebar reads as messy (raw first-message titles, cut off mid-word,
look-alike rows, a dead gap under a nine-row list, three settings rows
always on show) and uninspired (grey text on grey, nothing that says what a
chat is or what's happening in it). Each board changes the header, how
chats are grouped, what a row carries, and where settings live, not one
property. The page beside it is the same quiet open chat on every board,
in the Coal colours the app uses today, so only the sidebar differs.

    python3 gen/sidebar.py canvas
"""
import sys, os
sys.path.insert(0, os.path.dirname(__file__))
from common import icon
OUT = sys.argv[1]
W, H = 1440, 900
SF = "-apple-system, BlinkMacSystemFont, 'SF Pro Text', sans-serif"

PAGE = "#0E0E0E"        # Coal, as set in the app today
TEXT, BODY, DIM, FAINT = "#ECE9E3", "#B9B4AC", "#8A867F", "#5E5A54"
HOVER, SEL = "rgba(255,255,255,.045)", "rgba(255,255,255,.075)"
LIVE = "#D9925F"

def ic(d, s=16, w=1.7): return icon(d, s, w)
PLUS = '<path d="M12 5v14M5 12h14"></path>'
SEARCH = '<circle cx="11" cy="11" r="6.5"></circle><path d="M20 20l-4-4"></path>'
SIDEBAR = '<rect x="3.5" y="4.5" width="17" height="15" rx="3"></rect><path d="M9.5 4.5v15"></path>'
PANEL = '<rect x="3.5" y="4.5" width="17" height="15" rx="3"></rect><path d="M14.5 4.5v15"></path>'
COMPOSE = '<path d="M11 4.5H7a2.5 2.5 0 00-2.5 2.5v10A2.5 2.5 0 007 19.5h10a2.5 2.5 0 002.5-2.5v-4"></path><path d="M17.6 3.9a1.9 1.9 0 012.7 2.7L12.5 14.4 9 15l.6-3.5z"></path>'
SLIDERS = '<path d="M4 7h9M17 7h3M4 17h3M11 17h9"></path><circle cx="15" cy="7" r="2"></circle><circle cx="9" cy="17" r="2"></circle>'
PALETTE = '<path d="M12 3.5a8.5 8.5 0 100 17c1.2 0 1.8-.8 1.8-1.7 0-1.2-1-1.6-1-2.6 0-.9.7-1.6 1.6-1.6h2.2a3.9 3.9 0 003.9-3.9c0-4-3.8-7.2-8.5-7.2z"></path><circle cx="7.8" cy="11" r="1"></circle><circle cx="10.5" cy="7.5" r="1"></circle><circle cx="14.8" cy="7.8" r="1"></circle>'
GEAR = '<circle cx="12" cy="12" r="3"></circle><path d="M12 2.8v2.4M12 18.8v2.4M21.2 12h-2.4M5.2 12H2.8M18.5 5.5l-1.7 1.7M7.2 16.8l-1.7 1.7M18.5 18.5l-1.7-1.7M7.2 7.2L5.5 5.5"></path>'
UPDOWN = '<path d="M8 9.5l4-4 4 4M8 14.5l4 4 4-4"></path>'
CHEV = '<path d="M6 9l6 6 6-6"></path>'
PIN = '<path d="M9 4h6l-1 6 3 3H7l3-3z"></path><path d="M12 13v7"></path>'
LIST = '<path d="M9 6h11M9 12h11M9 18h11"></path><circle cx="4.5" cy="6" r=".8"></circle><circle cx="4.5" cy="12" r=".8"></circle><circle cx="4.5" cy="18" r=".8"></circle>'
UP = '<path d="M12 19V5M6 11l6-6 6 6"></path>'
HELP = '<circle cx="12" cy="12" r="8.5"></circle><path d="M9.6 9.4a2.5 2.5 0 014.8.9c0 1.7-2.4 2.2-2.4 3.7M12 17h.01"></path>'
# topic glyphs, one per kind of work
PEN = '<path d="M4 20l4.2-1 10.6-10.6a2.1 2.1 0 00-3-3L5.2 16 4 20z"></path><path d="M14 7l3 3"></path>'
CHART = '<path d="M5 19.5V11M10 19.5V5M15 19.5v-6M20 19.5V9"></path>'
NOTE = '<rect x="5" y="3.5" width="14" height="17" rx="2.5"></rect><path d="M8.5 8.5h7M8.5 12h7M8.5 15.5h4"></path>'
SCALE = '<path d="M12 4v16M7 20h10M5 7h14"></path><path d="M5 7l-2.5 6a2.8 2.8 0 005 0zM19 7l-2.5 6a2.8 2.8 0 005 0z"></path>'
CAL = '<rect x="4" y="5.5" width="16" height="14.5" rx="2.5"></rect><path d="M4 10h16M8.5 3.5v4M15.5 3.5v4"></path>'
MAIL = '<rect x="3.5" y="5.5" width="17" height="13" rx="2.5"></rect><path d="M4 7l8 6 8-6"></path>'
PEOPLE = '<circle cx="9" cy="9" r="3.2"></circle><path d="M3.5 19a5.5 5.5 0 0111 0"></path><circle cx="16.5" cy="10" r="2.6"></circle><path d="M15.5 14.6a4.6 4.6 0 015 4.4"></path>'
POLICY = '<path d="M12 3.5l7 3v5.2c0 4.2-3 7.4-7 8.8-4-1.4-7-4.6-7-8.8V6.5z"></path><path d="M9 12l2.2 2.2L15.5 10"></path>'

# Hues for tinted topic marks (low chroma, close in lightness, for Coal).
HUE = {"pen": "#C99A6B", "chart": "#7FA88A", "note": "#8E9BB8", "scale": "#B59AC2", "cal": "#C78A86",
       "mail": "#7FA6B5", "people": "#B8A574", "policy": "#8FA9A0"}
GLYPH = {"pen": PEN, "chart": CHART, "note": NOTE, "scale": SCALE, "cal": CAL, "mail": MAIL, "people": PEOPLE, "policy": POLICY}

# (title, kind, when, group, preview, state)  state: sel | run | None
CHATS = [
    ("Northwind renewal update", "pen", "now", "Today", "Writing the summary paragraph…", "run"),
    ("Q3 budget, the short version", "chart", "11:20", "Today", "Marketing is 8% over; travel is the main driver.", "sel"),
    ("Notes from Tuesday's planning", "note", "9:05", "Today", "Three decisions, two owners still to confirm.", None),
    ("Compare the two vendor quotes", "scale", "Yesterday", "Yesterday", "Brightline is cheaper over three years.", None),
    ("Agenda for the March offsite", "cal", "Yesterday", "Yesterday", "Day one opens with the customer panel.", None),
    ("Reply to Priya about the deadline", "mail", "Tue", "Earlier this week", "Draft ready: asks to move it to the 14th.", None),
    ("What the new expense policy means", "policy", "Tue", "Earlier this week", "Meals over $75 now need a receipt and a reason.", None),
    ("Hiring plan for the design team", "people", "Mon", "Earlier this week", "Two seniors in Q1, a researcher in Q2.", None),
    ("Summary of the board deck", "note", "Mon", "Earlier this week", "Growth slide needs the November numbers.", None),
]
PINNED = [("Weekly status report", "note"), ("Our brand voice", "pen")]

def esc(s): return s.replace("&", "&amp;").replace("<", "&lt;").replace("'", "&#39;")

def lights(x=20, y=20):
    return (f'<div style="position:absolute;left:{x}px;top:{y}px;display:flex;gap:8px">'
            '<span style="width:12px;height:12px;border-radius:50%;background:#3A3A3A"></span>'
            '<span style="width:12px;height:12px;border-radius:50%;background:#3A3A3A"></span>'
            '<span style="width:12px;height:12px;border-radius:50%;background:#3A3A3A"></span></div>')

def ibtn(d, col=DIM, s=16, size=28, r=7, bg=""):
    return (f'<span style="width:{size}px;height:{size}px;border-radius:{r}px;{bg}display:inline-flex;align-items:center;'
            f'justify-content:center;color:{col}">{ic(d, s)}</span>')

def tint(kind, size=22, r=6, s=13):
    c = HUE[kind]
    return (f'<span style="flex:none;width:{size}px;height:{size}px;border-radius:{r}px;background:{c}1F;color:{c};'
            f'display:inline-flex;align-items:center;justify-content:center">{ic(GLYPH[kind], s, 1.9)}</span>')

def spinner(size=12, col=LIVE):
    return (f'<span style="flex:none;width:{size}px;height:{size}px;border-radius:50%;box-sizing:border-box;'
            f'border:1.6px solid {col}33;border-top-color:{col};border-right-color:{col}"></span>')

def avatar(size=24, letter="A"):
    return (f'<span style="flex:none;width:{size}px;height:{size}px;border-radius:50%;background:#3B3631;color:#E8D9C8;'
            f'font-size:{size*0.46:.0f}px;font-weight:600;display:inline-flex;align-items:center;justify-content:center">{letter}</span>')

def heading(t, top=14):
    return f'<div style="padding:{top}px 10px 6px;font-size:11.5px;color:{FAINT}">{t}</div>'

# ------------------------------------------------------------------ the page
def page(left, *, island=False, bg=PAGE):
    title = CHATS[1][0]
    col = 640
    para = lambda t: f'<p style="margin:0 0 14px;font-size:14.5px;line-height:22.5px;color:{BODY}">{t}</p>'
    b = lambda t: f'<b style="font-weight:500;color:#F0EDE7">{t}</b>'
    chat = (f'<div style="display:flex;justify-content:flex-end;margin-bottom:26px"><span style="max-width:460px;padding:9px 14px;'
            f'border-radius:16px;background:#212121;font-size:14.5px;line-height:22px;color:#DAD6CF">Can you give me the Q3 budget in a '
            f'few lines I can paste into the team update?</span></div>'
            + para(f"Here's the short version. {b('We spent $412k of the $430k plan')}, so the quarter closed about 4% under.")
            + para(f"{b('Marketing ran 8% over')}, almost all of it travel for the two autumn trade shows. Everything else "
                   "came in at or under plan, and hiring is behind by one role, which accounts for most of the savings.")
            + para("For the update you could say: <i>Q3 closed slightly under budget. Marketing was over on travel; "
                   "the unfilled role offsets it. No change to the Q4 plan.</i>")
            + para("Want me to add the line items for the trade shows, or keep it to this?"))
    box = (f'<div style="position:absolute;left:50%;bottom:22px;transform:translateX(-50%);width:{col+40}px;min-height:84px;border-radius:16px;'
           f'background:#181818;box-shadow:inset 0 0 0 1px rgba(255,255,255,.05);box-sizing:border-box;padding:13px 6px 6px;display:flex;flex-direction:column;justify-content:space-between">'
           f'<div style="padding:0 12px;font-size:14.5px;color:#6F6B65">Reply</div>'
           f'<div style="display:flex;align-items:center">{ibtn(PLUS, "#8A867F", 16, 32, 10)}<span style="flex:1"></span>'
           f'<span style="font-size:12.5px;color:#A39F98;padding:0 10px">Opus 5.5 <span style="color:#6A665F">Medium</span></span>'
           f'{ibtn(UP, "#8A867F", 15, 32, 10, "background:#2A2A2A;")}</div></div>')
    head = (f'<div style="position:absolute;left:20px;top:21px;font-size:13.5px;font-weight:500;color:#D8D4CD">{title}</div>'
            f'<div style="position:absolute;right:14px;top:15px">{ibtn(PANEL, "#6E6A64")}</div>')
    body = (f'<div style="position:absolute;left:50%;top:70px;transform:translateX(-50%);width:{col}px">{chat}</div>')
    if island:
        return (f'<div style="position:absolute;left:{left}px;top:0;right:0;bottom:0;background:{bg}">{head}{body}{box}</div>')
    return f'<div style="position:absolute;left:{left}px;top:0;right:0;bottom:0;background:{bg}">{head}{body}{box}</div>'

def board(title, inner, win=PAGE):
    return f'''<!doctype html>
<html lang="en">
<head>
<meta charset="utf-8">
<title>{title}</title>
<script src="./support.js"></script>
</head>
<body>
<x-dc>
<helmet>
<style>
body{{margin:0}}
</style>
</helmet>
<div style="width:{W}px;height:{H}px;background:{win};font-family:{SF};color:{TEXT};position:relative;overflow:hidden;-webkit-font-smoothing:antialiased">{inner}</div>
</x-dc>
<script type="text/x-dc" data-dc-script data-props='{{"$preview":{{"width":{W},"height":{H}}}}}'>
class Component extends DCLogic {{
  renderVals() {{
    return {{}};
  }}
}}
</script>
</body>
</html>
'''

def row(inner, *, h=30, sel=False, hover=False, r=8, pad="0 10px", gap=10, extra=""):
    bg = f"background:{SEL};" if sel else f"background:{HOVER};" if hover else ""
    return (f'<div style="height:{h}px;display:flex;align-items:center;gap:{gap}px;padding:{pad};border-radius:{r}px;{bg}{extra}">{inner}</div>')

def title_span(t, *, sel=False, size=13, col=None, w=400):
    c = col or ("#F0EDE7" if sel else "#A9A49C")
    return f'<span style="flex:1;min-width:0;white-space:nowrap;overflow:hidden;text-overflow:ellipsis;font-size:{size}px;font-weight:{w};color:{c}">{esc(t)}</span>'

# ------------------------------------------------------------------ A
def a_grouped():
    """Grouped by day, settings behind your name. Search is a real field;
    the list fills the height; one account row at the bottom opens a menu."""
    w = 260
    rows, last = "", None
    rows += heading("Pinned", 6)
    for t, k in PINNED:
        rows += row(f'<span style="color:{FAINT};display:inline-flex">{ic(GLYPH[k],14)}</span>{title_span(t)}')
    for t, k, when, g, prev, st in CHATS:
        if g != last:
            rows += heading(g); last = g
        lead = (f'<span style="width:14px;display:inline-flex;justify-content:center">{spinner(12)}</span>' if st == "run"
                else f'<span style="color:{"#CFCBC4" if st=="sel" else FAINT};display:inline-flex">{ic(GLYPH[k],14)}</span>')
        rows += row(f'{lead}{title_span(t, sel=st=="sel", col=("#E9D9C9" if st=="run" else None))}', sel=st == "sel")
    menu = (f'<div style="position:absolute;left:10px;right:10px;bottom:58px;border-radius:12px;background:#1B1B1B;'
            f'box-shadow:0 0 0 1px rgba(255,255,255,.06),0 12px 30px rgba(0,0,0,.45);padding:5px">'
            + "".join(row(f'<span style="color:{DIM};display:inline-flex">{ic(d,15)}</span><span style="flex:1;font-size:13px;color:#CFCBC4">{l}</span>'
                          f'<span style="font-size:11px;color:{FAINT}">{k}</span>', h=30, r=7, hover=i == 0)
                      for i, (d, l, k) in enumerate([(SLIDERS, "Agent config", ""), (PALETTE, "Appearance", ""), (GEAR, "Settings", "⌘,"), (HELP, "Help", "")]))
            + '</div>')
    sb = (f'<div style="position:absolute;left:0;top:0;bottom:0;width:{w}px;background:{PAGE}">{lights()}'
          f'<div style="position:absolute;right:10px;top:14px;display:flex;gap:2px">{ibtn(SIDEBAR)}{ibtn(COMPOSE)}</div>'
          f'<div style="position:absolute;left:10px;right:10px;top:54px;height:32px;border-radius:8px;background:#181818;display:flex;align-items:center;gap:9px;padding:0 10px;box-sizing:border-box">'
          f'<span style="color:{DIM};display:inline-flex">{ic(SEARCH,14)}</span><span style="flex:1;font-size:13px;color:#6F6B65">Search chats</span><span style="font-size:11px;color:{FAINT}">⌘K</span></div>'
          f'<div style="position:absolute;left:10px;right:10px;top:96px">{rows}</div>'
          f'{menu}'
          f'<div style="position:absolute;left:10px;right:10px;bottom:12px">'
          + row(f'{avatar(24)}<span style="flex:1;font-size:13px;color:#CFCBC4">Alex Olyaiy</span><span style="color:{FAINT};display:inline-flex">{ic(UPDOWN,14)}</span>', h=40, sel=True, r=10)
          + '</div></div>')
    return sb + page(w)

# ------------------------------------------------------------------ B
def b_twoline():
    """Two-line rows, like Mail: each chat says where it got to. A real
    New chat button up top; settings shrink to three icons in the footer."""
    w = 296
    rows = ""
    for t, k, when, g, prev, st in CHATS[:8]:
        sel = st == "sel"
        pc = LIVE if st == "run" else ("#8A867F" if sel else "#66625C")
        lead = f'<span style="display:inline-flex;align-items:center;gap:6px">{spinner(10)}</span>' if st == "run" else ""
        rows += (f'<div style="padding:9px 12px 10px;border-radius:10px;{"background:"+SEL+";" if sel else ""}">'
                 f'<div style="display:flex;align-items:baseline;gap:8px"><span style="flex:1;min-width:0;white-space:nowrap;overflow:hidden;text-overflow:ellipsis;'
                 f'font-size:13.5px;font-weight:500;color:{"#F0EDE7" if sel else "#CFCBC4"}">{esc(t)}</span>'
                 f'<span style="font-size:11px;color:{FAINT}">{when}</span></div>'
                 f'<div style="display:flex;align-items:center;gap:6px;margin-top:3px">{lead}<span style="flex:1;min-width:0;white-space:nowrap;overflow:hidden;text-overflow:ellipsis;font-size:12.5px;color:{pc}">{esc(prev)}</span></div></div>')
        if t.startswith("Notes"): rows += '<div style="height:10px"></div>'
    sb = (f'<div style="position:absolute;left:0;top:0;bottom:0;width:{w}px;background:{PAGE}">{lights()}'
          f'<div style="position:absolute;right:12px;top:14px">{ibtn(SIDEBAR)}</div>'
          f'<div style="position:absolute;left:12px;right:12px;top:56px;display:flex;gap:6px">'
          f'<div style="flex:1;height:36px;border-radius:10px;background:#1C1C1C;box-shadow:inset 0 0 0 1px rgba(255,255,255,.05);display:flex;align-items:center;gap:9px;padding:0 12px">'
          f'<span style="color:#CFCBC4;display:inline-flex">{ic(COMPOSE,15)}</span><span style="flex:1;font-size:13.5px;font-weight:500;color:#E2DED7">New chat</span><span style="font-size:11px;color:{FAINT}">⌘N</span></div>'
          f'{ibtn(SEARCH, DIM, 16, 36, 10, "background:#161616;")}</div>'
          f'<div style="position:absolute;left:8px;right:8px;top:106px">{rows}</div>'
          f'<div style="position:absolute;left:10px;right:10px;bottom:10px;height:44px;display:flex;align-items:center;gap:2px;padding:0 4px">'
          f'{avatar(26)}<span style="flex:1;padding-left:8px;font-size:13px;color:#B3AEA6">Alex</span>{ibtn(SLIDERS,"#77736C",16,30,8)}{ibtn(PALETTE,"#77736C",16,30,8)}{ibtn(GEAR,"#77736C",16,30,8)}</div>'
          f'</div>')
    return sb + page(w)

# ------------------------------------------------------------------ C
def c_working():
    """What's running comes first. An inset sidebar a step lighter than the
    page, a "Working now" block with live steps, pinned chats as tinted
    marks, then recent chats with a quiet time on the right."""
    w, side = 268, "#151515"
    live = (f'<div style="margin:0 0 4px;padding:10px 12px;border-radius:10px;background:rgba(217,146,95,.08)">'
            f'<div style="display:flex;align-items:center;gap:9px">{spinner(12)}<span style="flex:1;font-size:13px;font-weight:500;color:#E9D9C9">Northwind renewal update</span></div>'
            f'<div style="margin:5px 0 0 21px;font-size:12px;color:#A88E78">Writing the summary paragraph</div></div>')
    pins = "".join(row(f'{tint(k)}{title_span(t, col="#CFCBC4")}', h=34) for t, k in PINNED)
    recent = ""
    for t, k, when, g, prev, st in CHATS[1:]:
        sel = st == "sel"
        recent += row(f'{title_span(t, sel=sel)}<span style="font-size:11px;color:{FAINT}">{when if when != "Yesterday" else "Yest."}</span>', sel=sel)
    all_row = row(f'<span style="color:{FAINT};display:inline-flex">{ic(LIST,14)}</span>' + title_span("All chats", col=DIM) + f'<span style="font-size:11px;color:{FAINT}">39</span>')
    sb = (f'<div style="position:absolute;left:8px;top:8px;bottom:8px;width:{w}px;border-radius:14px;background:{side}">{lights(14,14)}'
          f'<div style="position:absolute;right:8px;top:8px;display:flex;gap:2px">{ibtn(SEARCH)}{ibtn(COMPOSE)}</div>'
          f'<div style="position:absolute;left:8px;right:8px;top:50px">'
          f'{heading("Working now", 4)}{live}{heading("Pinned", 12)}{pins}{heading("Recent", 12)}{recent}'
          f'<div style="margin-top:2px">{all_row}</div></div>'
          f'<div style="position:absolute;left:8px;right:8px;bottom:8px;display:flex;align-items:center;gap:4px;padding:6px;border-radius:10px">'
          f'{avatar(24)}<span style="flex:1;padding-left:6px;font-size:12.5px;color:#A9A49C">Alex Olyaiy</span>{ibtn(SLIDERS,"#6E6A64",15,28,7)}{ibtn(GEAR,"#6E6A64",15,28,7)}</div>'
          f'</div>')
    return sb + page(w + 16)

# ------------------------------------------------------------------ D
def d_topics():
    """Every chat wears a tinted mark for the kind of work it is: writing,
    numbers, notes, scheduling. Search sits up top; day groups stay but
    shrink to quiet labels on the right of a hairline."""
    w = 272
    def daybreak(t):
        return (f'<div style="display:flex;align-items:center;gap:8px;padding:14px 10px 6px">'
                f'<span style="font-size:11px;letter-spacing:.02em;color:{FAINT}">{t}</span><span style="flex:1;height:1px;background:rgba(255,255,255,.04)"></span></div>')
    rows, last = "", None
    for t, k, when, g, prev, st in CHATS:
        if g != last:
            rows += daybreak(g); last = g
        sel = st == "sel"
        tail = f'<span style="width:6px;height:6px;border-radius:50%;background:{LIVE};box-shadow:0 0 0 3px rgba(217,146,95,.18)"></span>' if st == "run" else ""
        rows += row(f'{tint(k, 22, 6, 12.5)}{title_span(t, sel=sel, col="#C9C5BE" if not sel else None)}{tail}', h=34, sel=sel, gap=11, pad="0 8px")
    sb = (f'<div style="position:absolute;left:0;top:0;bottom:0;width:{w}px;background:#121212">{lights()}'
          f'<div style="position:absolute;right:10px;top:14px;display:flex;gap:2px">{ibtn(SIDEBAR)}{ibtn(COMPOSE,"#CFCBC4")}</div>'
          f'<div style="position:absolute;left:10px;right:10px;top:54px;height:34px;border-radius:10px;box-shadow:inset 0 0 0 1px rgba(255,255,255,.07);display:flex;align-items:center;gap:9px;padding:0 11px;box-sizing:border-box">'
          f'<span style="color:{DIM};display:inline-flex">{ic(SEARCH,14)}</span><span style="flex:1;font-size:13px;color:#6F6B65">Search</span><span style="font-size:11px;color:{FAINT}">⌘K</span></div>'
          f'<div style="position:absolute;left:10px;right:10px;top:92px">{rows}</div>'
          f'<div style="position:absolute;left:10px;right:10px;bottom:12px">'
          + row(f'{avatar(26)}<span style="flex:1;display:flex;flex-direction:column;gap:1px"><span style="font-size:13px;color:#CFCBC4">Alex Olyaiy</span>'
                f'<span style="font-size:11px;color:{FAINT}">Settings and appearance</span></span><span style="color:{FAINT};display:inline-flex">{ic(UPDOWN,14)}</span>', h=46, r=10, hover=True)
          + '</div></div>')
    return sb + page(w)

# ------------------------------------------------------------------ E
def e_timeline():
    """A day line: chats hang off a thin thread, each day a node, the time
    beside each row. The running chat is the bright bead on the thread."""
    w = 276
    x = 24  # thread x inside the list
    rows, last = "", None
    for t, k, when, g, prev, st in CHATS:
        if g != last:
            rows += (f'<div style="position:relative;height:30px;display:flex;align-items:flex-end;padding:0 0 6px {x+14}px">'
                     f'<span style="position:absolute;left:{x-4}px;bottom:9px;width:9px;height:9px;border-radius:50%;background:{PAGE};box-shadow:inset 0 0 0 1.5px #4A4743"></span>'
                     f'<span style="font-size:11.5px;font-weight:500;color:#8A867F">{g}</span></div>')
            last = g
        sel = st == "sel"
        bead = (f'<span style="position:absolute;left:{x-3}px;top:12px;width:7px;height:7px;border-radius:50%;background:{LIVE};box-shadow:0 0 0 4px rgba(217,146,95,.18)"></span>' if st == "run"
                else f'<span style="position:absolute;left:{x-2}px;top:13px;width:5px;height:5px;border-radius:50%;background:{"#ECE9E3" if sel else "#3A3835"}"></span>')
        tm = when if when not in ("Yesterday",) else ""
        rows += (f'<div style="position:relative;height:31px">{bead}'
                 f'<div style="position:absolute;left:{x+10}px;right:0;top:0;height:31px;display:flex;align-items:center;gap:8px;padding:0 10px;border-radius:8px;{"background:"+SEL+";" if sel else ""}">'
                 f'{title_span(t, sel=sel, col=("#E9D9C9" if st=="run" else None))}<span style="font-size:11px;color:{FAINT}">{tm}</span></div></div>')
    thread = f'<div style="position:absolute;left:{x}px;top:4px;bottom:0;width:1px;background:linear-gradient(#2E2C29,#2E2C29 80%,rgba(46,44,41,0))"></div>'
    nav = lambda d, l, k: row(f'<span style="color:{DIM};display:inline-flex">{ic(d,16)}</span><span style="flex:1;font-size:13.5px;color:#CFCBC4">{l}</span><span style="font-size:11px;color:{FAINT}">{k}</span>', h=32)
    sb = (f'<div style="position:absolute;left:0;top:0;bottom:0;width:{w}px;background:{PAGE}">{lights()}'
          f'<div style="position:absolute;right:10px;top:14px">{ibtn(SIDEBAR)}</div>'
          f'<div style="position:absolute;left:10px;right:10px;top:54px">{nav(PLUS,"New chat","⌘N")}{nav(SEARCH,"Search","⌘K")}</div>'
          f'<div style="position:absolute;left:0;right:10px;top:124px;bottom:64px">{thread}<div style="position:relative">{rows}</div></div>'
          f'<div style="position:absolute;left:12px;right:12px;bottom:14px;height:36px;display:flex;align-items:center;gap:4px">'
          f'{ibtn(SLIDERS,"#77736C",16,32,8)}{ibtn(PALETTE,"#77736C",16,32,8)}<span style="flex:1"></span>{ibtn(GEAR,"#77736C",16,32,8)}</div>'
          f'</div>')
    return sb + page(w)

# ------------------------------------------------------------------ F
def f_roomy():
    """Roomier and softer: 14 pt rows, a name switcher up top that holds
    every setting, New chat and Search side by side, no footer at all.
    Pinned chats sit first behind a small pin; the rest by recency."""
    w = 284
    rows = ""
    for t, k in PINNED:
        rows += row(f'<span style="color:#77736C;display:inline-flex;transform:rotate(35deg)">{ic(PIN,13)}</span>{title_span(t, size=14, col="#CFCBC4")}', h=34, r=10)
    rows += '<div style="height:12px"></div>'
    for t, k, when, g, prev, st in CHATS:
        sel = st == "sel"
        lead = spinner(13) if st == "run" else f'<span style="width:13px"></span>'
        rows += row(f'{lead}{title_span(t, sel=sel, size=14, col=("#E9D9C9" if st=="run" else None))}', h=34, r=10, sel=sel)
    fade = f'<div style="position:absolute;left:0;right:0;bottom:0;height:90px;background:linear-gradient(rgba(14,14,14,0),{PAGE})"></div>'
    sb = (f'<div style="position:absolute;left:0;top:0;bottom:0;width:{w}px;background:{PAGE}">{lights()}'
          f'<div style="position:absolute;right:10px;top:14px">{ibtn(SIDEBAR)}</div>'
          f'<div style="position:absolute;left:12px;right:12px;top:52px">'
          + row(f'{avatar(28)}<span style="flex:1;font-size:14px;font-weight:500;color:#E2DED7">Alex Olyaiy</span><span style="color:{FAINT};display:inline-flex">{ic(CHEV,13)}</span>', h=44, r=12, pad="0 8px", hover=True)
          + f'<div style="display:flex;gap:6px;margin-top:10px">'
          f'<div style="flex:1;height:34px;border-radius:10px;background:#1E1E1E;display:flex;align-items:center;justify-content:center;gap:8px;font-size:13.5px;color:#E2DED7">{ic(PLUS,15)}New chat</div>'
          f'<div style="flex:1;height:34px;border-radius:10px;background:#161616;display:flex;align-items:center;justify-content:center;gap:8px;font-size:13.5px;color:#A9A49C">{ic(SEARCH,14)}Search</div></div>'
          f'</div>'
          f'<div style="position:absolute;left:12px;right:12px;top:162px;bottom:0;overflow:hidden">{rows}{fade}</div>'
          f'</div>')
    return sb + page(w)

BOARDS = [
    ("SideA", "Side 1 · Grouped by day, settings behind your name", a_grouped()),
    ("SideB", "Side 2 · Two-line rows that say where each chat got to", b_twoline()),
    ("SideC", "Side 3 · What's working comes first, an inset sidebar", c_working()),
    ("SideD", "Side 4 · A tinted mark for each kind of work", d_topics()),
    ("SideE", "Side 5 · A day thread with the running chat as a bead", e_timeline()),
    ("SideF", "Side 6 · Roomier, a name switcher up top, no footer", f_roomy()),
]
for name, title, inner in BOARDS:
    open(os.path.join(OUT, f"{name}.dc.html"), "w").write(board(title, inner))
print("\n".join(f"{b[0]}\t{b[1]}" for b in BOARDS))
