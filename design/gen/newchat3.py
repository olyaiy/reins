"""New chat · round 2 (redo): five whole-look variations each of B (one
surface) and C (start where it will live), then five mixes.

Each board changes several things at once: layout, surfaces, the composer,
what fills the empty space, colour and type. Reins is for everyday people,
so nothing here mentions folders, files or branches.
"""
import sys, os
sys.path.insert(0, os.path.dirname(__file__))
from common import icon
OUT = sys.argv[1]
W, H = 1440, 900

PLUS = '<path d="M12 5v14M5 12h14"></path>'
SEARCH = '<circle cx="11" cy="11" r="6.5"></circle><path d="M20 20l-4-4"></path>'
LIST = '<path d="M9 6h11M9 12h11M9 18h11"></path><circle cx="4.5" cy="6" r=".8"></circle><circle cx="4.5" cy="12" r=".8"></circle><circle cx="4.5" cy="18" r=".8"></circle>'
SLIDERS = '<path d="M4 7h9M17 7h3M4 17h3M11 17h9"></path><circle cx="15" cy="7" r="2"></circle><circle cx="9" cy="17" r="2"></circle>'
PALETTE = '<path d="M12 3.5a8.5 8.5 0 100 17c1.2 0 1.8-.8 1.8-1.7 0-1.2-1-1.6-1-2.6 0-.9.7-1.6 1.6-1.6h2.2a3.9 3.9 0 003.9-3.9c0-4-3.8-7.2-8.5-7.2z"></path><circle cx="7.8" cy="11" r="1"></circle><circle cx="10.5" cy="7.5" r="1"></circle><circle cx="14.8" cy="7.8" r="1"></circle>'
GEAR = '<circle cx="12" cy="12" r="3"></circle><path d="M12 2.8v2.4M12 18.8v2.4M21.2 12h-2.4M5.2 12H2.8M18.5 5.5l-1.7 1.7M7.2 16.8l-1.7 1.7M18.5 18.5l-1.7-1.7M7.2 7.2L5.5 5.5"></path>'
SIDEBAR = '<rect x="3.5" y="4.5" width="17" height="15" rx="3"></rect><path d="M9.5 4.5v15"></path>'
PANEL = '<rect x="3.5" y="4.5" width="17" height="15" rx="3"></rect><path d="M14.5 4.5v15"></path>'
UP = '<path d="M12 19V5M6 11l6-6 6 6"></path>'
CHEV = '<path d="M6 9l6 6 6-6"></path>'
CHEVR = '<path d="M9 6l6 6-6 6"></path>'
MIC = '<rect x="9" y="3.5" width="6" height="11" rx="3"></rect><path d="M5.5 11.5a6.5 6.5 0 0013 0M12 18v2.5"></path>'
CLIP = '<path d="M20 11.5l-7.8 7.8a5 5 0 01-7.1-7.1l8.3-8.3a3.3 3.3 0 014.7 4.7l-8.3 8.3a1.7 1.7 0 01-2.4-2.4l7.6-7.6"></path>'
BUBBLE = '<path d="M4.5 6.5a2 2 0 012-2h11a2 2 0 012 2v8a2 2 0 01-2 2H10l-4 3.5v-3.5h0a2 2 0 01-1.5-2z"></path>'
GLOBE = '<circle cx="12" cy="12" r="8.5"></circle><path d="M3.5 12h17M12 3.5c2.5 2.6 3.5 5.4 3.5 8.5s-1 5.9-3.5 8.5c-2.5-2.6-3.5-5.4-3.5-8.5s1-5.9 3.5-8.5z"></path>'
PEN = '<path d="M4 20l4.2-1 10.6-10.6a2.1 2.1 0 00-3-3L5.2 16 4 20z"></path><path d="M14 7l3 3"></path>'
BULB = '<path d="M9 18h6M10 21h4M12 3a6 6 0 00-3.5 10.9c.6.4 1 1.1 1 1.8V16h5v-.3c0-.7.4-1.4 1-1.8A6 6 0 0012 3z"></path>'
MAP = '<path d="M9 4.5L3.5 6.5v13L9 17.5l6 2 5.5-2v-13L15 6.5z"></path><path d="M9 4.5v13M15 6.5v13"></path>'
IMAGE = '<rect x="3.5" y="4.5" width="17" height="15" rx="2.5"></rect><circle cx="9" cy="10" r="1.6"></circle><path d="M20.5 16l-5-5-8 8.5"></path>'
CHAT = '<path d="M20 12a8 8 0 01-11.6 7.1L4 20l1-4.2A8 8 0 1120 12z"></path>'
SPARK = '<path d="M12 3.5c.5 4.2 3.8 7.5 8 8-4.2.5-7.5 3.8-8 8-.5-4.2-3.8-7.5-8-8 4.2-.5 7.5-3.8 8-8z"></path>'
ANTH = '<svg width="15" height="15" viewBox="0 0 24 24" fill="currentColor"><path d="M13.83 3.5h3.6L24 20.5h-3.6zM6.57 3.5h3.77l6.57 17h-3.67l-1.35-3.58H5.03L3.68 20.5H0zm4.13 10.28L8.45 7.81 6.2 13.78z"></path></svg>'
def ic(d, s=16, w=1.7): return icon(d, s, w)

SF = "-apple-system, BlinkMacSystemFont, 'SF Pro Text', sans-serif"
SFD = "-apple-system, BlinkMacSystemFont, 'SF Pro Display', sans-serif"
RND = "ui-rounded, 'SF Pro Rounded', -apple-system, sans-serif"
GEIST = "'Geist', -apple-system, sans-serif"
INSTR = "'Instrument Sans', -apple-system, sans-serif"
BRICO = "'Bricolage Grotesque', -apple-system, sans-serif"
FIG = "'Figtree', -apple-system, sans-serif"
LINKS = {GEIST: "family=Geist:wght@300..600", INSTR: "family=Instrument+Sans:wght@400..600",
         BRICO: "family=Bricolage+Grotesque:opsz,wght@12..96,300..600", FIG: "family=Figtree:wght@300..600"}

CHATS = [("Why my rent went up", CHAT, "now"), ("Birthday dinner ideas for Sam", BULB, "2h"),
         ("Fix the wording of my cover letter", PEN, "5h"), ("What's this rash on my arm?", IMAGE, "Tue"),
         ("Lisbon in three days", MAP, "Tue"), ("Explain index funds simply", BULB, "Mon"),
         ("Reply to the landlord", PEN, "Mon")]
STARTERS = [(PEN, "Help me write a tricky message"), (BULB, "Explain something like I'm new to it"),
            (MAP, "Plan a weekend away"), (IMAGE, "Look at a photo with me")]

def lights(x=20, y=20):
    return f'''<div style="position:absolute;left:{x}px;top:{y}px;display:flex;gap:8px">
<span style="width:12px;height:12px;border-radius:50%;background:#FF5F57"></span>
<span style="width:12px;height:12px;border-radius:50%;background:#FEBC2E"></span>
<span style="width:12px;height:12px;border-radius:50%;background:#28C840"></span></div>'''

def board(title, inner, win, font=SF, extra_fonts=(), color="#ECE9E3"):
    fams = [LINKS[f] for f in (font, *extra_fonts) if f in LINKS]
    link = f'<link rel="stylesheet" href="https://fonts.googleapis.com/css2?{"&".join(fams)}&display=swap">' if fams else ""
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
{link}
<style>
body{{margin:0}}
</style>
</helmet>
<div style="width:{W}px;height:{H}px;background:{win};font-family:{font};color:{color};position:relative;overflow:hidden;-webkit-font-smoothing:antialiased">{inner}</div>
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

# ------------------------------------------------------------------ parts --
def sidebar(bg, *, icons=False, times=False, groups=False, w=248, title_col="#B3AEA6", nav_col="#CFCBC4",
            meta_col="#5F5B55", icon_col="#8C8880", sel=None, light=False):
    def nav(d, label, k=""):
        return (f'<div style="height:32px;display:flex;align-items:center;gap:11px;padding:0 10px;border-radius:8px;font-size:13.5px;color:{nav_col}">'
                f'<span style="color:{icon_col};display:inline-flex">{ic(d,16)}</span><span style="flex:1">{label}</span><span style="font-size:11px;color:{meta_col}">{k}</span></div>')
    rows = ""
    for i, (label, d, when) in enumerate(CHATS):
        if groups and i == 3: rows += '<div style="height:14px"></div>'
        lead = f'<span style="color:{meta_col};display:inline-flex">{ic(d,14)}</span>' if icons else ""
        tail = f'<span style="font-size:11px;color:{meta_col}">{when}</span>' if times else ""
        hl = f"background:{'rgba(0,0,0,.06)' if light else 'rgba(255,255,255,.06)'};" if sel == i else ""
        rows += (f'<div style="height:30px;display:flex;align-items:center;gap:10px;padding:0 10px;border-radius:8px;{hl}font-size:13px;color:{title_col}">'
                 f'{lead}<span style="flex:1;white-space:nowrap;overflow:hidden;text-overflow:ellipsis">{label}</span>{tail}</div>')
    return f'''<div style="position:absolute;left:0;top:0;bottom:0;width:{w}px;background:{bg}">
{lights()}
<div style="position:absolute;right:12px;top:14px;width:28px;height:24px;display:flex;align-items:center;justify-content:center;color:{icon_col}">{ic(SIDEBAR,16)}</div>
<div style="position:absolute;left:10px;right:10px;top:58px">{nav(PLUS,"New chat","⌘N")}{nav(SEARCH,"Search","⌘K")}</div>
<div style="position:absolute;left:10px;right:10px;top:142px">{rows}<div style="margin-top:6px">{nav(LIST,"All chats","37")}</div></div>
<div style="position:absolute;left:10px;right:10px;bottom:12px">{nav(SLIDERS,"Agent config")}{nav(PALETTE,"Appearance")}{nav(GEAR,"Settings","⌘,")}</div>
</div>'''

def rail(bg, icon_col="#8C8880"):
    b = lambda d, top, active=False: (f'<div style="position:absolute;left:14px;top:{top}px;width:36px;height:36px;border-radius:10px;'
                                      f'{"background:rgba(255,255,255,.07);color:#ECE9E3;" if active else f"color:{icon_col};"}display:flex;align-items:center;justify-content:center">{ic(d,18)}</div>')
    return (f'<div style="position:absolute;left:0;top:0;bottom:0;width:64px;background:{bg}">'
            f'<div style="position:absolute;left:9px;top:20px;display:flex;gap:6px">'
            '<span style="width:11px;height:11px;border-radius:50%;background:#FF5F57"></span><span style="width:11px;height:11px;border-radius:50%;background:#FEBC2E"></span><span style="width:11px;height:11px;border-radius:50%;background:#28C840"></span></div>'
            f'{b(PLUS,92,True)}{b(SEARCH,136)}{b(LIST,180)}{b(SLIDERS,H-136)}{b(GEAR,H-92)}{b(SIDEBAR,H-48)}</div>')

def model(color="#CFCBC4", sub="#6E6A64", size=13):
    return (f'<span style="height:32px;display:inline-flex;align-items:center;gap:7px;padding:0 10px;border-radius:10px;font-size:{size}px;color:{color}">'
            f'<span style="color:#D97757;display:inline-flex">{ANTH}</span><span>Opus 5.5</span><span style="color:{sub}">Medium</span>{ic(CHEV,12)}</span>')

def tool(d, label, color="#A19D95"):
    return (f'<span style="height:32px;display:inline-flex;align-items:center;gap:7px;padding:0 10px;border-radius:10px;font-size:13px;color:{color}">'
            f'{ic(d,15)}<span>{label}</span></span>')

def iconbtn(d, color="#A19D95", s=17):
    return f'<span style="width:32px;height:32px;border-radius:10px;display:inline-flex;align-items:center;justify-content:center;color:{color}">{ic(d,s,1.9)}</span>'

def send(bg="#3A3835", fg="#8C8880"):
    return f'<span style="width:32px;height:32px;border-radius:10px;background:{bg};display:inline-flex;align-items:center;justify-content:center;color:{fg}">{ic(UP,15,2.4)}</span>'

def composer(width, *, h=120, bg="#262523", ph="Ask anything", ph_size=16, ph_font=None, ph_col="#807C75",
             shadow=False, glow=None, tools=(), mic=False, show_model=True, caret=False, single=False,
             icon_col="#A19D95", send_bg="#3A3835", send_fg="#8C8880", model_cols=("#CFCBC4", "#6E6A64"), radius=16, flat=False):
    sh = ""
    if shadow: sh += "box-shadow:0 0 0 1px rgba(255,255,255,.045),0 22px 60px rgba(0,0,0,.38);"
    if glow: sh = f"box-shadow:0 0 0 1px rgba(255,255,255,.05),0 0 80px 10px {glow},0 22px 60px rgba(0,0,0,.35);"
    pf = f"font-family:{ph_font};" if ph_font else ""
    cr = '<span style="display:inline-block;width:2px;height:1.1em;background:#D97757;vertical-align:-0.18em;margin-right:2px;border-radius:1px"></span>' if caret else ""
    left = "".join(tool(d, l, icon_col) for d, l in tools) if tools else iconbtn(PLUS, icon_col)
    right = (iconbtn(MIC, icon_col, 16) if mic else "") + (model(*model_cols) if show_model else "") + send(send_bg, send_fg)
    if single:
        return f'''<div style="width:{width}px;height:{h}px;border-radius:{radius}px;background:{bg};{sh}box-sizing:border-box;padding:0 8px;display:flex;align-items:center;gap:4px">
  {iconbtn(PLUS, icon_col)}<span style="flex:1;padding-left:4px;{pf}font-size:{ph_size}px;color:{ph_col}">{cr}{ph}</span>{right}</div>'''
    rad = f"border-radius:{radius}px;" if not flat else "border-radius:0 0 14px 14px;"
    return f'''<div style="width:{width}px;min-height:{h}px;{rad}background:{bg};{sh}box-sizing:border-box;padding:16px 6px 6px;display:flex;flex-direction:column;justify-content:space-between">
  <div style="padding:0 12px;{pf}font-size:{ph_size}px;color:{ph_col};letter-spacing:{'-.012em' if ph_size > 18 else '0'}">{cr}{ph}</div>
  <div style="display:flex;align-items:center;gap:2px">{left}<span style="flex:1"></span>{right}</div></div>'''

def greet(lines, *, font=SFD, size=34, weight=400, track="-.025em", cols=("#ECE9E3", "#6E6A64"), lh=1.15, align="left"):
    out = "".join(f'<div style="color:{cols[min(i, len(cols)-1)]}">{l}</div>' for i, l in enumerate(lines))
    return f'<div style="font-family:{font};font-size:{size}px;font-weight:{weight};letter-spacing:{track};line-height:{lh};text-align:{align}">{out}</div>'

def starters(*, color="#B3AEA6", icon_col="#6E6A64", size=14, hl=0, hl_bg="rgba(255,255,255,.05)", chev=False, items=STARTERS):
    out = ""
    for i, (d, t) in enumerate(items):
        bg = f"background:{hl_bg};color:#ECE9E3;" if i == hl else ""
        arrow = f'<span style="color:{icon_col};display:inline-flex">{ic(CHEVR,13)}</span>' if chev and i == hl else ""
        out += (f'<div style="height:38px;display:flex;align-items:center;gap:12px;padding:0 12px;border-radius:8px;{bg}font-size:{size}px;color:{color if i != hl else "#ECE9E3"}">'
                f'<span style="color:{icon_col};display:inline-flex">{ic(d,16)}</span><span style="flex:1">{t}</span>{arrow}</div>')
    return out

def panel_btn(c="#6E6A64", right=16, top=14):
    return f'<div style="position:absolute;right:{right}px;top:{top}px;color:{c}">{ic(PANEL,16)}</div>'

def center(inner, *, top="42%", width=700, ty="-50%"):
    return f'<div style="position:absolute;left:50%;top:{top};transform:translate(-50%,{ty});width:{width}px">{inner}</div>'

def bottom_col(inner, *, bottom, width):
    return f'<div style="position:absolute;left:50%;transform:translateX(-50%);bottom:{bottom}px;width:{width}px">{inner}</div>'

BOARDS = []
def add(name, title, inner, win, font=SF, extra=(), color="#ECE9E3"):
    BOARDS.append((name, title, inner, win, font, extra, color))

# =============================================================== B row =====
# B·1 Warm halo: the composer glows faintly, mic beside the model, icons on chats.
win = "#171513"
add("B1", "B·1 · Warm halo, voice beside send",
    sidebar(win, icons=True) + f'''<div style="position:absolute;left:248px;top:0;right:0;bottom:0">{panel_btn()}
    {center(composer(680, h=150, bg="#24221F", ph="What's on your mind?", ph_size=19, ph_font=SFD, glow="rgba(217,119,87,.07)", mic=True))}</div>''', win)

# B·2 Notepad: a tall sheet you write into, labelled tools, quieter sidebar, Instrument Sans.
win = "#151413"
add("B2", "B·2 · A tall notepad with labelled tools",
    sidebar(win, title_col="#9E9A93", groups=True) + f'''<div style="position:absolute;left:248px;top:0;right:0;bottom:0">{panel_btn()}
    {center(composer(740, h=280, bg="#201F1D", ph="Start typing. A rough thought is fine.", ph_size=22, ph_col="#6E6A64", caret=True,
                     shadow=True, tools=((CLIP, "Attach"), (GLOBE, "Search the web"))), top="45%")}</div>''', win, INSTR)

# B·3 Compact bar with starters: one-line composer, a hello, four things to try as rows. Geist.
win = "#161514"
add("B3", "B·3 · One-line bar, four things to try",
    sidebar(win, icons=True, times=True) + f'''<div style="position:absolute;left:248px;top:0;right:0;bottom:0">{panel_btn()}
    {center(greet(["Hi Alex."], font=GEIST, size=26, weight=500, track="-.03em", cols=("#DCD8D1",)) +
            '<div style="height:18px"></div>' + composer(640, h=60, bg="#23211F", ph="Ask anything", single=True, shadow=True, mic=True, show_model=False) +
            '<div style="height:18px"></div>' + starters(hl=-1, size=14), top="44%", width=640)}
    <div style="position:absolute;left:50%;transform:translateX(-50%);bottom:24px">{model("#8C8880", "#5F5B55", 12.5)}</div></div>''', win, GEIST)

# B·4 Icon rail: the sidebar shrinks to a rail, the page is all composer. One "keep going" row. SF Rounded.
win = "#161514"
add("B4", "B·4 · Icon rail, everything to the composer",
    rail(win) + f'''<div style="position:absolute;left:64px;top:0;right:0;bottom:0">{panel_btn()}
    {center(composer(780, h=168, bg="#23211F", ph="What are we doing today?", ph_size=24, ph_font=RND, shadow=True, mic=True) +
            f'<div style="margin-top:14px;display:flex;align-items:center;gap:10px;padding:0 14px;height:36px;border-radius:8px;font-size:13.5px;color:#8C8880">'
            f'<span style="display:inline-flex">{ic(CHAT,15)}</span><span>Keep going with</span><span style="color:#CFCBC4">Why my rent went up</span><span style="flex:1"></span><span style="color:#5F5B55">now</span></div>',
            top="44%", width=780)}</div>''', win, RND)

# B·5 Lit surface: a soft light falls on the middle, greeting above, model and hints below the box. Bricolage head.
win = "#141312"
add("B5", "B·5 · Soft light, settings below the box",
    sidebar("transparent", title_col="#A9A49C") + f'''<div style="position:absolute;inset:0;background:radial-gradient(ellipse 700px 460px at 58% 44%, rgba(255,240,220,.055), transparent 70%);pointer-events:none"></div>
    <div style="position:absolute;left:248px;top:0;right:0;bottom:0">{panel_btn()}
    {center(greet(["Evening, Alex."], font=BRICO, size=44, weight=350, track="-.035em", cols=("#DAD5CD",), align="center") +
            '<div style="height:28px"></div>' + composer(700, h=130, bg="#211F1D", ph="Ask, write, plan, or drop in a photo", ph_size=17, shadow=True, show_model=False) +
            f'<div style="display:flex;align-items:center;margin-top:10px;padding:0 4px">{model("#8C8880", "#5F5B55", 12.5)}<span style="flex:1"></span>'
            f'<span style="font-size:12px;color:#5F5B55">⏎ send&nbsp;&nbsp;&nbsp;⇧⏎ new line</span></div>', top="44%")}</div>''', win, SF, (BRICO,))

# =============================================================== C row =====
WELL_WIN, WELL = "#121110", "#1B1A18"
def well(inner, *, left=248, bg=WELL):
    return f'<div style="position:absolute;left:{left}px;top:8px;right:8px;bottom:8px;background:{bg};border-radius:14px;overflow:hidden">{panel_btn("#807C75")}{inner}</div>'

# C·1 Starters above the composer: the greeting, then four rows to try, all on the column. SF Display.
add("C1", "C·1 · Greeting, then four things to try",
    sidebar(WELL_WIN, times=True) + well(
        bottom_col(greet(["Good evening.", "Where should we start?"], size=34, weight=400) + '<div style="height:22px"></div>' +
                   starters(hl=0, chev=True), bottom=168, width=656) +
        bottom_col(composer(676, h=112, mic=True), bottom=22, width=676)), WELL_WIN)

# C·2 Pick up where you left off: the last chat's final line as a quote, one click back in. Instrument Sans.
q = "So your rent can rise 2.5% this year under the guideline, and what they asked for is 4%. You can push back, and here's a short reply you could send."
add("C2", "C·2 · Pick up where you left off",
    sidebar(WELL_WIN, sel=None, times=True) + well(
        bottom_col(greet(["Welcome back, Alex."], font=INSTR, size=32, weight=450, track="-.02em", cols=("#ECE9E3",)) +
                   f'''<div style="margin-top:26px;padding:16px 18px;border-radius:14px;background:rgba(255,255,255,.035)">
                     <div style="display:flex;align-items:center;gap:8px;font-size:13px;color:#8C8880"><span style="display:inline-flex">{ic(CHAT,14)}</span><span style="color:#CFCBC4">Why my rent went up</span><span style="flex:1"></span><span>Continue</span>{ic(CHEVR,13)}</div>
                     <div style="margin-top:10px;font-size:14.5px;line-height:1.55;color:#A19D95">{q}</div></div>''',
                   bottom=168, width=656) +
        bottom_col(composer(676, h=112, ph="Ask something new"), bottom=22, width=676)), WELL_WIN, INSTR)

# C·3 Docked: the composer is the bottom of the well itself, the greeting sits big and light in the middle.
add("C3", "C·3 · Docked composer, big light greeting",
    sidebar(WELL_WIN, icons=True) + well(
        f'<div style="position:absolute;left:96px;top:50%;transform:translateY(-60%)">{greet(["Good evening.", "Bring me a messy idea."], size=56, weight=300, track="-.035em")}</div>' +
        f'''<div style="position:absolute;left:0;right:0;bottom:0;height:150px;background:#22211F;display:flex;justify-content:center">
            <div style="width:760px;padding-top:6px">{composer(760, h=138, bg="transparent", ph="Ask anything", ph_size=17, mic=True)}</div></div>'''), WELL_WIN)

# C·4 Paper: the same layout in light mode, warm paper and ink. Figtree.
PWIN, PWELL = "#E7E2D9", "#F6F3EE"
add("C4", "C·4 · Paper, the light version",
    sidebar(PWIN, times=True, title_col="#4A4741", nav_col="#2A2926", meta_col="#9A958C", icon_col="#6B6862") +
    f'''<div style="position:absolute;left:248px;top:8px;right:8px;bottom:8px;background:{PWELL};border-radius:14px;box-shadow:0 1px 2px rgba(60,50,40,.06)">{panel_btn("#8E8A83")}
      {bottom_col(greet(["Good evening.", "Bring me a messy idea."], font=FIG, size=36, weight=450, track="-.02em", cols=("#1F1E1C", "#A19B91")), bottom=190, width=656)}
      {bottom_col(composer(676, h=112, bg="#FFFFFF", ph_col="#A19B91", icon_col="#6B6862", send_bg="#E7E2D9", send_fg="#9A958C",
                           model_cols=("#2A2926", "#9A958C"), shadow=False, mic=True).replace("min-height", "box-shadow:0 1px 2px rgba(60,50,40,.08),0 10px 30px rgba(60,50,40,.08);min-height"), bottom=22, width=676)}
    </div>''', PWIN, FIG, color="#1F1E1C")

# C·5 Bold and warm: a big confident greeting with a warm second line, recent chats grouped by spacing. Geist.
add("C5", "C·5 · Big and warm, grouped recents",
    sidebar(WELL_WIN, groups=True, times=True) + well(
        bottom_col(greet(["Hi Alex,", "what's next?"], font=GEIST, size=60, weight=500, track="-.045em", cols=("#ECE9E3", "#D9A37A"), lh=1.02), bottom=180, width=700) +
        bottom_col(composer(720, h=112, ph="Ask anything, or drop in a photo", mic=True), bottom=22, width=720)), WELL_WIN, GEIST)

# =============================================================== mixes =====
win = "#161514"
add("M1", "Mix·1 · B's one surface, C's bottom layout, things to try",
    sidebar(win, icons=True) + f'''<div style="position:absolute;left:248px;top:0;right:0;bottom:0">{panel_btn()}
    {bottom_col(greet(["Good evening.", "Where should we start?"], size=34) + '<div style="height:20px"></div>' + starters(hl=-1), bottom=176, width=656)}
    {bottom_col(composer(676, h=120, bg="#22211F", shadow=True, mic=True), bottom=28, width=676)}</div>''', win)

add("M2", "Mix·2 · C's well, B's glowing box in the middle, pick up row",
    sidebar(WELL_WIN, times=True) + well(
        center(greet(["Evening, Alex."], size=30, weight=450, cols=("#DCD8D1",), align="center") + '<div style="height:24px"></div>' +
               composer(680, h=140, bg="#272624", ph="What's on your mind?", ph_size=18, glow="rgba(217,119,87,.06)", mic=True) +
               f'<div style="margin-top:14px;display:flex;align-items:center;gap:10px;padding:0 14px;height:36px;font-size:13.5px;color:#8C8880">'
               f'<span style="display:inline-flex">{ic(CHAT,15)}</span><span>Keep going with</span><span style="color:#CFCBC4">Why my rent went up</span></div>', top="46%", width=680)), WELL_WIN)

add("M3", "Mix·3 · Icon rail, docked composer, big greeting",
    rail(WELL_WIN) + well(
        f'<div style="position:absolute;left:50%;top:44%;transform:translate(-50%,-50%);width:760px">{greet(["Good evening.", "Bring me a messy idea."], size=52, weight=300, track="-.035em")}</div>' +
        f'''<div style="position:absolute;left:0;right:0;bottom:0;height:150px;background:#22211F;display:flex;justify-content:center">
            <div style="width:760px;padding-top:6px">{composer(760, h=138, bg="transparent", ph="Ask anything", ph_size=17, mic=True)}</div></div>''', left=64), WELL_WIN)

win = "#151413"
add("M4", "Mix·4 · One surface, the notepad at the bottom, two-tone greeting",
    sidebar(win, title_col="#9E9A93", times=True) + f'''<div style="position:absolute;left:248px;top:0;right:0;bottom:0">{panel_btn()}
    {bottom_col(greet(["Good evening.", "A rough thought is fine."], font=INSTR, size=36, weight=450, track="-.02em"), bottom=300, width=700)}
    {bottom_col(composer(720, h=240, bg="#201F1D", ph="Start typing", ph_size=20, ph_col="#6E6A64", caret=True, shadow=True,
                         tools=((CLIP, "Attach"), (GLOBE, "Search the web"))), bottom=28, width=720)}</div>''', win, INSTR)

add("M5", "Mix·5 · Paper, B's centred box with things to try",
    sidebar(PWIN, icons=True, title_col="#4A4741", nav_col="#2A2926", meta_col="#9A958C", icon_col="#6B6862") +
    f'''<div style="position:absolute;left:248px;top:8px;right:8px;bottom:8px;background:{PWELL};border-radius:14px">{panel_btn("#8E8A83")}
    {center(greet(["What are we making?"], font=FIG, size=30, weight=500, track="-.02em", cols=("#1F1E1C",), align="center") + '<div style="height:22px"></div>' +
            composer(660, h=128, bg="#FFFFFF", ph="Ask anything", ph_col="#A19B91", icon_col="#6B6862", send_bg="#E7E2D9", send_fg="#9A958C",
                     model_cols=("#2A2926", "#9A958C"), mic=True).replace("min-height", "box-shadow:0 1px 2px rgba(60,50,40,.08),0 14px 40px rgba(60,50,40,.10);min-height") +
            '<div style="height:18px"></div>' + starters(color="#4A4741", icon_col="#9A958C", hl=-1), top="46%", width=660)}</div>''', PWIN, FIG, color="#1F1E1C")

for name, title, inner, win, font, extra, color in BOARDS:
    open(os.path.join(OUT, f"New{name}.dc.html"), "w").write(board(title, inner, win, font, extra, color))
print("\n".join(f"New{b[0]}\t{b[1]}" for b in BOARDS))
