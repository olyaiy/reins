"""Sidebar · round 2: five directions with the slop taken out.

Round 1 leaned on defaults: tinted icon chips, an orange accent, spinners
and glowing dots, an avatar account row, a ⌘K pill, a "Working now" card.
Each board here starts from one idea a person would choose and lets type,
brightness and space do the work. No accent colour, no status dots, no
icon on every chat. State appears only where it is real, in words.

    ICONS=x python3 gen/sidebar2.py canvas
"""
import sys, os
sys.path.insert(0, os.path.dirname(__file__))
import sidebar as S  # writes round 1 again when imported; identical output
from sidebar import (ic, ibtn, page, board, esc, lights, PLUS, SEARCH, SIDEBAR, COMPOSE, GEAR, PIN, LIST, PAGE)
OUT = sys.argv[1]

CLOCK = '<circle cx="12" cy="12" r="8.5"></circle><path d="M12 7.5V12l3 2"></path>'
MORE = '<circle cx="6" cy="12" r="1.2" fill="currentColor"></circle><circle cx="12" cy="12" r="1.2" fill="currentColor"></circle><circle cx="18" cy="12" r="1.2" fill="currentColor"></circle>'

# (title, time, day, state)  state: sel | run | new | hover | None
CHATS = [
    ("Northwind renewal update", "now", "today", "run"),
    ("Q3 budget, the short version", "11:20", "today", "sel"),
    ("Notes from Tuesday's planning", "9:05", "today", "new"),
    ("Compare the two vendor quotes", "16:40", "yest", None),
    ("Agenda for the March offsite", "10:12", "yest", "hover"),
    ("Reply to Priya about the deadline", "Tue", "week", None),
    ("What the new expense policy means", "Tue", "week", None),
    ("Hiring plan for the design team", "Mon", "week", None),
    ("Summary of the board deck", "Mon", "week", None),
    ("Onboarding checklist for Sam", "12 Dec", "older", None),
    ("Rewrite the returns policy", "11 Dec", "older", None),
    ("Pricing page feedback", "9 Dec", "older", None),
]
PINNED = ["Weekly status report", "Our brand voice"]

def more(col="#8A867F"):
    return f'<span style="display:inline-flex;color:{col}">{ic(MORE,15,1)}</span>'

def T(t, col, size=13, w=400):
    return (f'<span style="flex:1;min-width:0;white-space:nowrap;overflow:hidden;text-overflow:ellipsis;'
            f'font-size:{size}px;font-weight:{w};color:{col}">{esc(t)}</span>')

def bar(inner, h, bg="", r=6, pad="0 10px", gap=10):
    return f'<div style="height:{h}px;display:flex;align-items:center;gap:{gap}px;padding:{pad};border-radius:{r}px;{bg}">{inner}</div>'

SELBG = "background:#242424;"
HOVBG = "background:#1A1A1A;"

# ------------------------------------------------------------------ 1
def native():
    """A Mac source list. Tools live in the title bar, sections get the
    system's small bold headers, rows are plain titles. Settings stay where
    a Mac keeps them (the app menu, ⌘,), with one gear for anyone looking."""
    w = 252
    out = ""
    def head(t, top=14): return f'<div style="padding:{top}px 10px 5px;font-size:11px;font-weight:600;color:#67635D">{t}</div>'
    out += head("Pinned", 2)
    for t in PINNED: out += bar(T(t, "#D2CEC7"), 28)
    out += head("Today")
    for t, tm, d, st in CHATS[:3]:
        tail = '<span style="font-size:11.5px;color:#8A867F">Working</span>' if st == "run" else ""
        out += bar(T(t, "#F0EDE7" if st == "sel" else "#D2CEC7") + tail, 28, SELBG if st == "sel" else "")
    out += head("Earlier")
    for t, tm, d, st in CHATS[3:11]:
        out += bar(T(t, "#D2CEC7") + (more() if st == "hover" else ""), 28, HOVBG if st == "hover" else "")
    sb = (f'<div style="position:absolute;left:0;top:0;bottom:0;width:{w}px;background:{PAGE}">{lights()}'
          f'<div style="position:absolute;right:10px;top:14px;display:flex;gap:2px">{ibtn(SEARCH,"#8A867F")}{ibtn(COMPOSE,"#8A867F")}{ibtn(SIDEBAR,"#8A867F")}</div>'
          f'<div style="position:absolute;left:10px;right:10px;top:56px">{out}</div>'
          f'<div style="position:absolute;left:12px;bottom:12px">{ibtn(GEAR,"#6E6A64",16,28,6)}</div></div>')
    return sb + page(w)

# ------------------------------------------------------------------ 2
def ledger():
    """A ledger. Every chat keeps its time in a narrow column of tabular
    figures; a new day is just a wider gap. No headings, no icons on chats.
    A pin takes the place of the time for pinned chats."""
    w = 268
    col = 46
    def line(when, t, st=None, when_col="#5F5B55", t_col="#C4C0B9"):
        if st == "sel": t_col, bg = "#F0EDE7", SELBG
        elif st == "hover": bg = HOVBG
        else: bg = ""
        if st == "run": when_col, t_col = "#CFCBC4", "#E6E2DB"
        tail = more() if st == "hover" else ""
        return bar(f'<span style="width:{col}px;flex:none;text-align:right;font-size:11.5px;font-variant-numeric:tabular-nums;color:{when_col}">{when}</span>'
                   + T(t, t_col) + tail, 29, bg, 6, "0 10px 0 0", 14)
    out = ""
    for t in PINNED:
        out += line(f'<span style="display:inline-flex;color:#6E6A64;transform:rotate(35deg)">{ic(PIN,12)}</span>', t)
    last = "pin"
    for t, tm, d, st in CHATS:
        if d != last: out += '<div style="height:14px"></div>'; last = d
        out += line(tm, t, st)
    nav = lambda d, l: bar(f'<span style="width:{col}px;flex:none;display:flex;justify-content:flex-end;color:#8A867F">{ic(d,15)}</span>'
                           f'<span style="font-size:13.5px;color:#D8D4CD">{l}</span>', 32, "", 6, "0 10px 0 0", 14)
    sb = (f'<div style="position:absolute;left:0;top:0;bottom:0;width:{w}px;background:{PAGE}">{lights()}'
          f'<div style="position:absolute;right:10px;top:14px">{ibtn(SIDEBAR,"#8A867F")}</div>'
          f'<div style="position:absolute;left:8px;right:10px;top:54px">{nav(PLUS,"New chat")}{nav(SEARCH,"Search")}</div>'
          f'<div style="position:absolute;left:8px;right:10px;top:132px">{out}</div>'
          f'<div style="position:absolute;left:8px;right:10px;bottom:12px">{nav(GEAR,"Settings")}</div></div>')
    return sb + page(w)

# ------------------------------------------------------------------ 3
def unread():
    """Mail's rule: a chat that finished while you were elsewhere is set in
    medium weight until you open it. Everything else is one quiet weight.
    The running chat says what it's doing where the time would be."""
    w = 260
    out = ""
    for i, (t, tm, d, st) in enumerate(CHATS[:10]):
        if i == 3: out += '<div style="height:16px"></div>'
        if st == "new":
            body = T(t, "#F2EFE9", 13, 500) + f'<span style="font-size:11px;color:#A9A49C">{tm}</span>'
        elif st == "run":
            body = T(t, "#C4C0B9") + '<span style="font-size:11px;color:#A9A49C">Writing</span>'
        elif st == "sel":
            body = T(t, "#F2EFE9") + f'<span style="font-size:11px;color:#77736C">{tm}</span>'
        elif st == "hover":
            body = T(t, "#C4C0B9") + more()
        else:
            body = T(t, "#9E9993") + f'<span style="font-size:11px;color:#55524D">{tm}</span>'
        if t == "Compare the two vendor quotes":  # a second unread one, older
            body = T(t, "#F2EFE9", 13, 500) + f'<span style="font-size:11px;color:#A9A49C">Yesterday</span>'
        out += bar(body, 30, SELBG if st == "sel" else HOVBG if st == "hover" else "", 7)
    nav = lambda d, l: bar(f'<span style="display:inline-flex;color:#8A867F">{ic(d,15)}</span><span style="font-size:13.5px;color:#D8D4CD">{l}</span>', 32, "", 7)
    sb = (f'<div style="position:absolute;left:0;top:0;bottom:0;width:{w}px;background:{PAGE}">{lights()}'
          f'<div style="position:absolute;right:10px;top:14px">{ibtn(SIDEBAR,"#8A867F")}</div>'
          f'<div style="position:absolute;left:10px;right:10px;top:54px">{nav(PLUS,"New chat")}{nav(SEARCH,"Search")}</div>'
          f'<div style="position:absolute;left:10px;right:10px;top:136px">{out}'
          f'<div style="margin-top:6px">{bar(T("All chats", "#77736C", 12.5), 28, "", 7)}</div></div>'
          f'<div style="position:absolute;left:10px;right:10px;bottom:12px">{nav(GEAR,"Settings")}</div></div>')
    return sb + page(w)

# ------------------------------------------------------------------ 4
def open_now():
    """Fewer, bigger. The sidebar holds what you're working with this
    session, set larger; the rest of your history sits below in smaller,
    dimmer type, five deep, with the full list a click away."""
    w = 264
    big = ""
    for t, tm, d, st in CHATS[:3]:
        tail = '<span style="font-size:12px;color:#8A867F">Writing</span>' if st == "run" else ""
        big += bar(T(t, "#F2EFE9" if st == "sel" else "#DAD6CF", 14.5) + tail, 36, SELBG if st == "sel" else "", 8)
    small = ""
    for t, tm, d, st in CHATS[3:8]:
        small += bar(T(t, "#8F8B84" if st != "hover" else "#C4C0B9", 12.5) + (more() if st == "hover" else ""), 26, HOVBG if st == "hover" else "", 6)
    small += bar(f'<span style="font-size:12.5px;color:#6E6A64">Show all 39</span>', 26, "", 6)
    sb = (f'<div style="position:absolute;left:0;top:0;bottom:0;width:{w}px;background:{PAGE}">{lights()}'
          f'<div style="position:absolute;right:10px;top:14px;display:flex;gap:2px">{ibtn(SEARCH,"#8A867F")}{ibtn(SIDEBAR,"#8A867F")}</div>'
          f'<div style="position:absolute;left:10px;right:10px;top:58px">'
          + bar(f'<span style="display:inline-flex;color:#D8D4CD">{ic(PLUS,16)}</span><span style="font-size:14.5px;color:#D8D4CD">New chat</span>', 36, "", 8)
          + f'<div style="height:10px"></div>{big}<div style="height:28px"></div>'
          f'<div style="padding:0 10px 6px;font-size:12.5px;color:#5F5B55">Earlier</div>{small}</div>'
          f'<div style="position:absolute;left:12px;bottom:12px">{ibtn(GEAR,"#6E6A64",16,28,6)}</div></div>')
    return sb + page(w)

# ------------------------------------------------------------------ 5
def by_age():
    """One list, no groups. Brightness is age: today's chats are near
    white, this week's a step down, older ones quieter still. The sidebar
    sits a hair lighter than the page, with no line between."""
    w = 256
    side = "#131313"
    tone = {"today": "#E6E2DB", "yest": "#B3AEA6", "week": "#8F8B84", "older": "#6A665F"}
    out = ""
    for t in PINNED: out += bar(T(t, "#D2CEC7"), 30, "", 7)
    out += '<div style="height:18px"></div>'
    for t, tm, d, st in CHATS:
        c = "#F2EFE9" if st == "sel" else tone[d]
        tail = '<span style="font-size:11px;color:#8A867F">Writing</span>' if st == "run" else more() if st == "hover" else ""
        out += bar(T(t, c) + tail, 30, "background:#232323;" if st == "sel" else "background:#1B1B1B;" if st == "hover" else "", 7)
    sb = (f'<div style="position:absolute;left:0;top:0;bottom:0;width:{w}px;background:{side}">{lights()}'
          f'<div style="position:absolute;right:10px;top:14px">{ibtn(SIDEBAR,"#8A867F")}</div>'
          f'<div style="position:absolute;left:10px;right:10px;top:54px">'
          + bar(f'<span style="display:inline-flex;color:#E6E2DB">{ic(COMPOSE,15)}</span><span style="flex:1;font-size:13.5px;font-weight:500;color:#E6E2DB">New chat</span>'
                f'<span style="display:inline-flex;color:#77736C">{ic(SEARCH,15)}</span>', 32, "", 7)
          + f'<div style="height:12px"></div>{out}</div>'
          f'<div style="position:absolute;left:10px;right:10px;bottom:12px;display:flex;gap:2px">{ibtn(GEAR,"#6E6A64",16,28,6)}</div></div>')
    return sb + page(w)

BOARDS = [
    ("SideR2a", "R2·1 · A Mac source list: tools in the title bar, plain rows", native()),
    ("SideR2b", "R2·2 · A ledger: each chat keeps its time in a column", ledger()),
    ("SideR2c", "R2·3 · Mail's rule: unread chats in medium weight", unread()),
    ("SideR2d", "R2·4 · Fewer, bigger: this session's chats lead", open_now()),
    ("SideR2e", "R2·5 · Brightness is age, one list, no groups", by_age()),
]
for name, title, inner in BOARDS:
    open(os.path.join(OUT, f"{name}.dc.html"), "w").write(board(title, inner))
print("\n".join(f"{b[0]}\t{b[1]}" for b in BOARDS))
