"""Sidebar · round 3: how the sidebar meets the page, and bolder ideas.

Row 1 keeps one sidebar (round 2's unread list) and changes only the edge:
same shade with and without a hairline, a darker and a lighter sidebar, a
floating panel. Row 2 takes risks with what the sidebar is for, each with
its own edge. Still no accent colour, dots, icon chips or template parts.

Research behind it: Linear dimmed its sidebar so the work leads; Apple's
macOS 26 sidebar floats as a pane over the content; tonal edges (a few
percent apart, no line) are the common default, and in dark themes the
sidebar needs one clear step or the edge vanishes; Arc let tabs it hadn't
seen in a while tidy themselves away.

    ICONS=x python3 gen/sidebar3.py canvas
"""
import sys, os
sys.path.insert(0, os.path.dirname(__file__))
import sidebar2 as R2  # writes rounds 1 and 2 again when imported; identical output
from sidebar import ic, ibtn, page, board, esc, lights, PLUS, SEARCH, SIDEBAR, COMPOSE, GEAR, PIN, LIST, HELP, SLIDERS, PALETTE, PEOPLE
from sidebar2 import CHATS, PINNED, more, T, bar, MORE, CLOCK
OUT = sys.argv[1]

PAGE = "#0E0E0E"
HAIR = "rgba(255,255,255,.07)"
ARCH = '<rect x="3.5" y="5" width="17" height="4" rx="1.5"></rect><path d="M5.5 9v8.5a2 2 0 002 2h9a2 2 0 002-2V9M10 13h4"></path>'
RETURN = '<path d="M19 6v5a3 3 0 01-3 3H6M10 10l-4 4 4 4"></path>'
CHEVR = '<path d="M9 6l6 6-6 6"></path>'
CHEVD = '<path d="M6 9l6 6 6-6"></path>'
Q = '<path d="M20 12a8 8 0 01-11.6 7.1L4 20l1-4.2A8 8 0 1120 12z"></path>'

# ------------------------------------------------------------------ the R2·3 list, reused for the edge row
def unread_list(sel_bg="#242424", hov_bg="#1A1A1A"):
    out = ""
    for i, (t, tm, d, st) in enumerate(CHATS[:10]):
        if i == 3: out += '<div style="height:16px"></div>'
        if st == "new" or t.startswith("Compare"):
            body = T(t, "#F2EFE9", 13, 500) + f'<span style="font-size:11px;color:#A9A49C">{"Yesterday" if t.startswith("Compare") else tm}</span>'
        elif st == "run":
            body = T(t, "#C4C0B9") + '<span style="font-size:11px;color:#A9A49C">Writing</span>'
        elif st == "sel":
            body = T(t, "#F2EFE9") + f'<span style="font-size:11px;color:#77736C">{tm}</span>'
        elif st == "hover":
            body = T(t, "#C4C0B9") + more()
        else:
            body = T(t, "#9E9993") + f'<span style="font-size:11px;color:#55524D">{tm}</span>'
        out += bar(body, 30, f"background:{sel_bg};" if st == "sel" else f"background:{hov_bg};" if st == "hover" else "", 7)
    nav = lambda d, l: bar(f'<span style="display:inline-flex;color:#8A867F">{ic(d,15)}</span><span style="font-size:13.5px;color:#D8D4CD">{l}</span>', 32, "", 7)
    return (f'<div style="position:absolute;right:10px;top:14px">{ibtn(SIDEBAR,"#8A867F")}</div>'
            f'<div style="position:absolute;left:10px;right:10px;top:54px">{nav(PLUS,"New chat")}{nav(SEARCH,"Search")}</div>'
            f'<div style="position:absolute;left:10px;right:10px;top:136px">{out}'
            f'<div style="margin-top:6px">{bar(T("All chats", "#77736C", 12.5), 28, "", 7)}</div></div>'
            f'<div style="position:absolute;left:10px;right:10px;bottom:12px">{nav(GEAR,"Settings")}</div>')

def edge(*, side, page_bg=PAGE, line=False, w=260, sel="#242424", hov="#1A1A1A"):
    border = f"box-shadow:inset -1px 0 0 {HAIR};" if line else ""
    sb = f'<div style="position:absolute;left:0;top:0;bottom:0;width:{w}px;background:{side};{border}">{lights()}{unread_list(sel, hov)}</div>'
    return sb + page(w, bg=page_bg), side

def floating(w=260):
    # A pane over the window: inset, rounded, a step lighter, a faint rim.
    sb = (f'<div style="position:absolute;left:8px;top:8px;bottom:8px;width:{w-8}px;border-radius:14px;background:#161616;'
          f'box-shadow:inset 0 0 0 1px rgba(255,255,255,.06),0 1px 0 rgba(255,255,255,.03) inset">'
          f'{lights(14,14)}<div style="position:absolute;inset:0 0 0 -2px">{unread_list("#262626", "#1D1D1D")}</div></div>')
    return sb + page(w + 8), PAGE

EDGES = [
    ("SideR3e1", "R3 edge 1 · One shade, no line (as today)", edge(side=PAGE)),
    ("SideR3e2", "R3 edge 2 · One shade, a hairline", edge(side=PAGE, line=True)),
    ("SideR3e3", "R3 edge 3 · Sidebar darker, no line", edge(side="#080808", sel="#1E1E1E", hov="#141414")),
    ("SideR3e4", "R3 edge 4 · Sidebar darker, with a hairline", edge(side="#080808", line=True, sel="#1E1E1E", hov="#141414")),
    ("SideR3e5", "R3 edge 5 · Sidebar a step lighter, no line", edge(side="#151515", sel="#262626", hov="#1C1C1C")),
    ("SideR3e6", "R3 edge 6 · A floating pane, inset and rounded", floating()),
]

# ------------------------------------------------------------------ bold 1: one line to find or start
def find_or_start():
    """Search and New chat become one line. Type, and the list below
    filters as you go; press Return and what you typed starts a new chat.
    Same shade as the page, no line: the field's caret is the only edge."""
    w = 268
    q = "budget"
    field = (f'<div style="height:40px;display:flex;align-items:center;gap:10px;padding:0 10px;border-radius:9px;background:#191919">'
             f'<span style="font-size:14px;color:#ECE9E3">{q}<span style="display:inline-block;width:1.5px;height:16px;background:#ECE9E3;vertical-align:-3px;margin-left:1px"></span></span>'
             f'<span style="flex:1"></span><span style="display:inline-flex;color:#6E6A64">{ic(RETURN,14)}</span></div>')
    start = bar(f'<span style="display:inline-flex;color:#B3AEA6">{ic(PLUS,15)}</span>'
                f'<span style="flex:1;font-size:13px;color:#D8D4CD">Start a chat: <span style="color:#F2EFE9">budget</span></span>'
                f'<span style="font-size:11px;color:#6E6A64">Return</span>', 32, "background:#1F1F1F;", 7)
    hits = [("Q3 budget, the short version", "11:20", True), ("Budget owners for 2027", "Thu", False),
            ("Marketing budget questions", "2 Dec", False), ("Travel budget for the offsite", "28 Nov", False)]
    rows = ""
    for t, tm, sel in hits:
        i = t.lower().index("budget")
        tt = esc(t[:i]) + f'<span style="color:#F2EFE9;font-weight:500">{esc(t[i:i+6])}</span>' + esc(t[i+6:])
        rows += bar(f'<span style="flex:1;min-width:0;white-space:nowrap;overflow:hidden;text-overflow:ellipsis;font-size:13px;color:#A9A49C">{tt}</span>'
                    f'<span style="font-size:11px;color:#55524D">{tm}</span>', 30, "background:#242424;" if sel else "", 7)
    sb = (f'<div style="position:absolute;left:0;top:0;bottom:0;width:{w}px;background:{PAGE}">{lights()}'
          f'<div style="position:absolute;right:10px;top:14px">{ibtn(SIDEBAR,"#8A867F")}</div>'
          f'<div style="position:absolute;left:10px;right:10px;top:52px">{field}<div style="height:8px"></div>{start}'
          f'<div style="padding:16px 10px 6px;font-size:11.5px;color:#5F5B55">4 chats mention it</div>{rows}</div>'
          f'<div style="position:absolute;left:12px;bottom:12px">{ibtn(GEAR,"#6E6A64",16,28,6)}</div></div>')
    return sb + page(w), PAGE

# ------------------------------------------------------------------ bold 2: the list tidies itself
def tidy():
    """Arc's idea, for chats. Today's chats are the working set; anything
    untouched for a day folds into Earlier on its own, so the list never
    grows past a screen. Kept chats never fold. A hairline on the right."""
    w = 264
    def head(t, n="", top=18):
        return (f'<div style="display:flex;align-items:baseline;padding:{top}px 10px 6px"><span style="flex:1;font-size:11.5px;font-weight:600;color:#6E6A64">{t}</span>'
                f'<span style="font-size:11px;color:#4F4C47">{n}</span></div>')
    kept = "".join(bar(T(t, "#CFCBC4"), 30, "", 7) for t in PINNED)
    today = ""
    for t, tm, d, st in CHATS[:3] + [("Draft the all-hands notes", "8:30", "today", None)]:
        tail = '<span style="font-size:11px;color:#A9A49C">Writing</span>' if st == "run" else ""
        today += bar(T(t, "#F2EFE9" if st == "sel" else "#DAD6CF") + tail, 30, "background:#242424;" if st == "sel" else "", 7)
    earlier = bar(f'<span style="display:inline-flex;color:#6E6A64">{ic(CHEVR,12)}</span>{T("Earlier", "#8A867F")}'
                  f'<span style="font-size:11px;color:#55524D">35</span>', 30, "background:#171717;", 7)
    note = (f'<div style="padding:10px 10px 0;font-size:11.5px;line-height:17px;color:#55524D">'
            f'Chats you haven\'t opened since yesterday move to Earlier. Keep one to hold it here.</div>')
    sb = (f'<div style="position:absolute;left:0;top:0;bottom:0;width:{w}px;background:{PAGE};box-shadow:inset -1px 0 0 {HAIR}">{lights()}'
          f'<div style="position:absolute;right:10px;top:14px;display:flex;gap:2px">{ibtn(SEARCH,"#8A867F")}{ibtn(COMPOSE,"#8A867F")}</div>'
          f'<div style="position:absolute;left:10px;right:10px;top:46px">{head("Kept")}{kept}{head("Today","4")}{today}<div style="height:14px"></div>{earlier}</div>'
          f'<div style="position:absolute;left:12px;bottom:12px">{ibtn(GEAR,"#6E6A64",16,28,6)}</div></div>')
    return sb + page(w), PAGE

# ------------------------------------------------------------------ bold 3: a journal index
def journal():
    """The sidebar as the index of a work journal. Days are set as large,
    quiet headings; chats sit under them, indented. It reads like a
    notebook's contents page. The sidebar is a step darker than the page."""
    w = 276
    side = "#080808"
    days = [("Today", "Wednesday 17", CHATS[:3]), ("Yesterday", "Tuesday 16", CHATS[3:5]), ("Earlier", "this week", CHATS[5:9])]
    out = ""
    for big, small, items in days:
        out += (f'<div style="display:flex;align-items:baseline;gap:8px;padding:18px 10px 8px">'
                f'<span style="font-family:-apple-system,\'SF Pro Display\',sans-serif;font-size:21px;font-weight:600;letter-spacing:-.02em;color:#3E3C38">{big}</span>'
                f'<span style="font-size:11.5px;color:#4A4743">{small}</span></div>')
        for t, tm, d, st in items:
            tail = '<span style="font-size:11px;color:#A9A49C">Writing</span>' if st == "run" else more() if st == "hover" else ""
            c = "#F2EFE9" if st == "sel" else "#C4C0B9"
            out += bar(T(t, c) + tail, 29, "background:#1C1C1C;" if st == "sel" else "background:#121212;" if st == "hover" else "", 7, "0 10px 0 10px")
    sb = (f'<div style="position:absolute;left:0;top:0;bottom:0;width:{w}px;background:{side}">{lights()}'
          f'<div style="position:absolute;right:10px;top:14px;display:flex;gap:2px">{ibtn(SEARCH,"#7A766F")}{ibtn(COMPOSE,"#7A766F")}{ibtn(SIDEBAR,"#7A766F")}</div>'
          f'<div style="position:absolute;left:10px;right:10px;top:34px">{out}</div>'
          f'<div style="position:absolute;left:12px;bottom:12px">{ibtn(GEAR,"#5F5B55",16,28,6)}</div></div>')
    return sb + page(w, bg="#111111"), side

# ------------------------------------------------------------------ bold 4: a rail and a list
def rail_list():
    """Two columns, three shades. A narrow rail holds the places (chats,
    agents, settings) on the darkest shade; the chat list sits on the next;
    the page is lightest. No lines anywhere: the shades are the edges."""
    rail_w, list_w = 76, 252
    r_bg, l_bg, p_bg = "#060606", "#0B0B0B", "#111111"
    rb = lambda d, top, on=False: (f'<div style="position:absolute;left:20px;top:{top}px;width:36px;height:36px;border-radius:10px;display:flex;align-items:center;justify-content:center;'
                                  f'{"background:#1E1E1E;color:#ECE9E3;" if on else "color:#6E6A64;"}">{ic(d,18)}</div>')
    rail = (f'<div style="position:absolute;left:0;top:0;bottom:0;width:{rail_w}px;background:{r_bg}">'
            f'{rb(Q,64,True)}{rb(PEOPLE,108)}{rb(ARCH,152)}{rb(GEAR,900-56)}</div>')
    rows = ""
    for i, (t, tm, d, st) in enumerate(CHATS[:11]):
        if i == 3: rows += '<div style="height:14px"></div>'
        tail = '<span style="font-size:11px;color:#A9A49C">Writing</span>' if st == "run" else more() if st == "hover" else f'<span style="font-size:11px;color:#4F4C47">{tm}</span>'
        rows += bar(T(t, "#F2EFE9" if st == "sel" else "#B3AEA6") + tail, 30, "background:#1C1C1C;" if st == "sel" else "background:#141414;" if st == "hover" else "", 7)
    lst = (f'<div style="position:absolute;left:{rail_w}px;top:0;bottom:0;width:{list_w}px;background:{l_bg}">'
           f'<div style="position:absolute;left:18px;top:50px;font-size:15px;font-weight:600;color:#E6E2DB">Chats</div>'
           f'<div style="position:absolute;right:8px;top:44px;display:flex;gap:2px">{ibtn(SEARCH,"#8A867F")}{ibtn(COMPOSE,"#CFCBC4")}</div>'
           f'<div style="position:absolute;left:8px;right:8px;top:88px">{rows}</div></div>')
    lights_ = lights()
    return rail + lst + lights_ + page(rail_w + list_w, bg=p_bg), r_bg

# ------------------------------------------------------------------ bold 5: glass over the page
def glass():
    """macOS 26's own idea: the sidebar is a pane of glass over the page,
    and the page runs underneath it. The chat column scrolls under the
    pane's edge; the pane softens what's behind it."""
    w = 264
    under = page(0).replace('left:20px;top:21px', f'left:{w+28}px;top:21px', 1)
    pane = (f'<div style="position:absolute;left:8px;top:8px;bottom:8px;width:{w}px;border-radius:16px;'
            f'background:rgba(30,30,30,.62);-webkit-backdrop-filter:blur(24px) saturate(1.2);backdrop-filter:blur(24px) saturate(1.2);'
            f'box-shadow:inset 0 0 0 1px rgba(255,255,255,.08),0 8px 24px rgba(0,0,0,.35)">'
            f'{lights(14,14)}<div style="position:absolute;inset:0 0 0 -2px">{unread_list("rgba(255,255,255,.09)", "rgba(255,255,255,.05)")}</div></div>')
    # a wide table in the chat that runs under the pane, to show the glass
    table = (f'<div style="position:absolute;left:120px;right:180px;top:560px;height:150px;border-radius:12px;background:#171717;padding:14px 18px;box-sizing:border-box;font-size:13px;color:#B9B4AC">'
             + "".join(f'<div style="display:flex;gap:40px;height:30px;align-items:center"><span style="width:300px">{a}</span><span style="width:120px">{b}</span><span>{c}</span></div>'
                       for a, b, c in [("Line item", "Plan", "Actual"), ("Marketing travel, autumn trade shows", "$38k", "$52k"), ("Hiring, one open role", "$61k", "$41k"), ("Everything else", "$331k", "$319k")])
             + '</div>')
    return under + table + pane, PAGE

# ------------------------------------------------------------------ bold 6: where you're needed
def needed():
    """The sidebar answers "where am I needed?" first. Chats waiting on
    you (a question the agent asked, a draft ready to check) sit on top
    with the ask itself in their words; the rest is a plain quiet list.
    The sidebar is a step lighter than the page."""
    w = 284
    side = "#141414"
    asks = [("Reply to Priya about the deadline", "Asks: send it as is, or soften the second line?"),
            ("Northwind renewal update", "Wants to read the contract PDF. Allow?")]
    top = ""
    for t, a in asks:
        top += (f'<div style="padding:9px 10px 10px;border-radius:8px">'
                f'<div style="font-size:13px;font-weight:500;color:#F2EFE9;white-space:nowrap;overflow:hidden;text-overflow:ellipsis">{esc(t)}</div>'
                f'<div style="margin-top:3px;font-size:12.5px;line-height:17px;color:#A9A49C">{esc(a)}</div></div>')
    rest = ""
    for t, tm, d, st in [c for c in CHATS[1:10] if not c[0].startswith("Reply")]:
        rest += bar(T(t, "#F2EFE9" if st == "sel" else "#9E9993") + (more() if st == "hover" else ""), 29,
                    "background:#262626;" if st == "sel" else "background:#1C1C1C;" if st == "hover" else "", 7)
    sb = (f'<div style="position:absolute;left:0;top:0;bottom:0;width:{w}px;background:{side}">{lights()}'
          f'<div style="position:absolute;right:10px;top:14px;display:flex;gap:2px">{ibtn(SEARCH,"#8A867F")}{ibtn(COMPOSE,"#8A867F")}</div>'
          f'<div style="position:absolute;left:10px;right:10px;top:52px">'
          f'<div style="padding:6px 10px 4px;font-size:11.5px;font-weight:600;color:#8A867F">Waiting on you</div>{top}'
          f'<div style="height:22px"></div>{rest}</div>'
          f'<div style="position:absolute;left:12px;bottom:12px">{ibtn(GEAR,"#6E6A64",16,28,6)}</div></div>')
    return sb + page(w), side

BOLD = [
    ("SideR3b1", "R3·1 · One line to find or start a chat", find_or_start()),
    ("SideR3b2", "R3·2 · The list tidies itself after a day", tidy()),
    ("SideR3b3", "R3·3 · A journal index, days as large headings", journal()),
    ("SideR3b4", "R3·4 · A rail and a list, three shades, no lines", rail_list()),
    ("SideR3b5", "R3·5 · A pane of glass over the page", glass()),
    ("SideR3b6", "R3·6 · Where you're needed comes first", needed()),
]
for name, title, (inner, win) in EDGES + BOLD:
    open(os.path.join(OUT, f"{name}.dc.html"), "w").write(board(title, inner, win))
print("\n".join(f"{n}\t{t}" for n, t, _ in EDGES + BOLD))
