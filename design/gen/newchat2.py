"""New chat · round 2: five variations each of B (one surface) and C (start
where it will live), then mixes of the two.

The colour stays warm (round 1's palette). Typography is what moves: each
board names its type pairing, and the whole board (sidebar, greeting,
composer, meta) is set in it, because the current look's problem is the
type as a system, not one heading.

System faces (SF Pro, SF Rounded, SF Mono) ship with macOS. The others are
OFL Google fonts the app could bundle.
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
FOLDER = '<path d="M3.5 7.5a2 2 0 012-2h3.8l2 2.2h7.2a2 2 0 012 2v7.8a2 2 0 01-2 2h-13a2 2 0 01-2-2z"></path>'
BOT = '<rect x="5" y="8" width="14" height="11" rx="3"></rect><path d="M12 4.5V8M9.5 13h.01M14.5 13h.01"></path>'
BUBBLE = '<path d="M4.5 6.5a2 2 0 012-2h11a2 2 0 012 2v8a2 2 0 01-2 2H10l-4 3.5v-3.5h0a2 2 0 01-1.5-2z"></path>'
TERM = '<rect x="3" y="4.5" width="18" height="15" rx="2.5"></rect><path d="M7 9.5l3 2.5-3 2.5M12.5 15h4.5"></path>'
GLOBE = '<circle cx="12" cy="12" r="8.5"></circle><path d="M3.5 12h17M12 3.5c2.5 2.6 3.5 5.4 3.5 8.5s-1 5.9-3.5 8.5c-2.5-2.6-3.5-5.4-3.5-8.5s1-5.9 3.5-8.5z"></path>'
BRANCH = '<circle cx="6.5" cy="5.5" r="2"></circle><circle cx="6.5" cy="18.5" r="2"></circle><circle cx="17.5" cy="7.5" r="2"></circle><path d="M6.5 7.5v9M17.5 9.5c0 4-5 3.5-9.5 7"></path>'
ANTH = '<svg width="15" height="15" viewBox="0 0 24 24" fill="currentColor"><path d="M13.83 3.5h3.6L24 20.5h-3.6zM6.57 3.5h3.77l6.57 17h-3.67l-1.35-3.58H5.03L3.68 20.5H0zm4.13 10.28L8.45 7.81 6.2 13.78z"></path></svg>'
def ic(d, s=16, w=1.7): return icon(d, s, w)

LIGHTS = '''<div style="position:absolute;left:20px;top:20px;display:flex;gap:8px">
<span style="width:12px;height:12px;border-radius:50%;background:#FF5F57"></span>
<span style="width:12px;height:12px;border-radius:50%;background:#FEBC2E"></span>
<span style="width:12px;height:12px;border-radius:50%;background:#28C840"></span></div>'''

CHATS = [("Why Aside over the built-in browser", GLOBE, "now"), ("What Reins can do", BUBBLE, "2h"),
         ("Agent access to the desktop", TERM, "5h"), ("PHYS 200 homework to 100%", GLOBE, "Tue"),
         ("Explain the stalled run", TERM, "Tue"), ("Long-running shell test", TERM, "Mon"),
         ("Counting stress test", BUBBLE, "Mon")]

SF = "-apple-system, BlinkMacSystemFont, 'SF Pro Text', sans-serif"
SFD = "-apple-system, BlinkMacSystemFont, 'SF Pro Display', sans-serif"
RND = "ui-rounded, 'SF Pro Rounded', -apple-system, sans-serif"
MONO = "ui-monospace, 'SF Mono', Menlo, monospace"

# A type pairing: ui = everything, head = greeting, meta = times/shortcuts/chips.
# gw/gs/gt = greeting weight, size, tracking. ui_w = sidebar weight.
TYPES = {
    "sf":     dict(name="SF Pro, set properly", ui=SF, head=SFD, meta=SF, gw=400, gs=34, gt="-.025em", ui_w=400, link=""),
    "round":  dict(name="SF Rounded", ui=RND, head=RND, meta=RND, gw=500, gs=32, gt="-.015em", ui_w=450, link=""),
    "geist":  dict(name="Geist with Geist Mono for meta", ui="'Geist', sans-serif", head="'Geist', sans-serif", meta="'Geist Mono', monospace",
                   gw=400, gs=34, gt="-.035em", ui_w=400, link="family=Geist:wght@300..600&family=Geist+Mono:wght@400"),
    "instr":  dict(name="Instrument Sans", ui="'Instrument Sans', sans-serif", head="'Instrument Sans', sans-serif", meta="'Instrument Sans', sans-serif",
                   gw=450, gs=34, gt="-.02em", ui_w=400, link="family=Instrument+Sans:wght@400..600"),
    "brico":  dict(name="Bricolage Grotesque head, SF body", ui=SF, head="'Bricolage Grotesque', sans-serif", meta=SF,
                   gw=400, gs=38, gt="-.03em", ui_w=400, link="family=Bricolage+Grotesque:opsz,wght@12..96,300..600"),
    "fig":    dict(name="Figtree", ui="'Figtree', sans-serif", head="'Figtree', sans-serif", meta="'Figtree', sans-serif",
                   gw=400, gs=34, gt="-.02em", ui_w=400, link="family=Figtree:wght@300..600"),
    "sflight":dict(name="SF Pro Display Light, large", ui=SF, head=SFD, meta=SF, gw=300, gs=46, gt="-.03em", ui_w=400, link=""),
    "mono":   dict(name="SF Pro with SF Mono for everything small", ui=SF, head=SFD, meta=MONO, gw=400, gs=34, gt="-.025em", ui_w=400, link=""),
}

def board(title, t, inner, win):
    link = f'<link rel="stylesheet" href="https://fonts.googleapis.com/css2?{t["link"]}&display=swap">' if t["link"] else ""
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
<div style="width:{W}px;height:{H}px;background:{win};font-family:{t["ui"]};color:#ECE9E3;position:relative;overflow:hidden;-webkit-font-smoothing:antialiased">{inner}</div>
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

# --------------------------------------------------------------- parts -----
def sidebar(t, bg, *, icons=False, times=False, w=248, title_col="#B3AEA6", nav_col="#CFCBC4"):
    meta = f"font-family:{t['meta']};font-size:11px;color:#5F5B55;letter-spacing:{'0' if 'mono' in t['meta'] else '.01em'}"
    def nav(d, label, k=""):
        return (f'<div style="height:32px;display:flex;align-items:center;gap:11px;padding:0 10px;border-radius:8px;font-size:13.5px;font-weight:{t["ui_w"]};color:{nav_col}">'
                f'<span style="color:#8C8880;display:inline-flex">{ic(d,16)}</span><span style="flex:1">{label}</span><span style="{meta}">{k}</span></div>')
    rows = ""
    for i, (label, d, when) in enumerate(CHATS):
        lead = f'<span style="color:#5F5B55;display:inline-flex">{ic(d,14)}</span>' if icons else ""
        tail = f'<span style="{meta}">{when}</span>' if times else ""
        rows += (f'<div style="height:30px;display:flex;align-items:center;gap:10px;padding:0 10px;border-radius:8px;font-size:13px;font-weight:{t["ui_w"]};color:{title_col}">'
                 f'{lead}<span style="flex:1;white-space:nowrap;overflow:hidden;text-overflow:ellipsis">{label}</span>{tail}</div>')
    return f'''<div style="position:absolute;left:0;top:0;bottom:0;width:{w}px;background:{bg}">
{LIGHTS}
<div style="position:absolute;right:12px;top:14px;width:28px;height:24px;display:flex;align-items:center;justify-content:center;color:#807C75">{ic(SIDEBAR,16)}</div>
<div style="position:absolute;left:10px;right:10px;top:58px">{nav(PLUS,"New chat","⌘N")}{nav(SEARCH,"Search","⌘K")}</div>
<div style="position:absolute;left:10px;right:10px;top:142px">{rows}<div style="margin-top:6px">{nav(LIST,"All chats","37")}</div></div>
<div style="position:absolute;left:10px;right:10px;bottom:12px">{nav(SLIDERS,"Agent config")}{nav(PALETTE,"Appearance")}{nav(GEAR,"Settings","⌘,")}</div>
</div>'''

def chip(t, d, label, extra="", color="#A19D95"):
    return (f'<span style="height:32px;display:inline-flex;align-items:center;gap:7px;padding:0 10px;border-radius:10px;'
            f'font-family:{t["meta"]};font-size:{12 if "mono" in t["meta"] else 13}px;color:{color}">{d}<span>{label}</span>{extra}</span>')

def composer(t, width, *, bg="#262523", h=120, ph="Ask anything, or drop a file", ph_size=16, ph_col="#807C75",
             shadow=False, chips=("folder", "agent"), ph_font=None):
    sh = "box-shadow:0 0 0 1px rgba(255,255,255,.045),0 22px 60px rgba(0,0,0,.38);" if shadow else ""
    left = ""
    if "folder" in chips: left += chip(t, ic(FOLDER,15), "~/Reins")
    if "branch" in chips: left += chip(t, ic(BRANCH,15), "main")
    if "agent" in chips: left += chip(t, ic(BOT,15), "Default agent")
    model = chip(t, f'<span style="color:#D97757;display:inline-flex">{ANTH}</span>', "Opus 5.5",
                 f'<span style="color:#6E6A64">Medium</span>{ic(CHEV,12)}', "#CFCBC4")
    pf = f"font-family:{ph_font};" if ph_font else ""
    return f'''<div style="width:{width}px;min-height:{h}px;border-radius:16px;background:{bg};{sh}box-sizing:border-box;padding:16px 6px 6px;display:flex;flex-direction:column;justify-content:space-between">
  <div style="padding:0 12px;{pf}font-size:{ph_size}px;color:{ph_col};letter-spacing:{'-.01em' if ph_size > 18 else '0'}">{ph}</div>
  <div style="display:flex;align-items:center;gap:2px">
    <span style="width:32px;height:32px;border-radius:10px;display:inline-flex;align-items:center;justify-content:center;color:#A19D95">{ic(PLUS,17,1.9)}</span>
    {left}<span style="flex:1"></span>{model}
    <span style="width:32px;height:32px;border-radius:10px;background:#3A3835;display:inline-flex;align-items:center;justify-content:center;color:#8C8880">{ic(UP,15,2.4)}</span>
  </div></div>'''

def greet(t, lines, *, size=None, align="left", cols=("#ECE9E3", "#6E6A64"), lh=1.15, weight=None):
    size = size or t["gs"]; weight = weight or t["gw"]
    out = ""
    for i, line in enumerate(lines):
        out += f'<div style="color:{cols[min(i, len(cols)-1)]}">{line}</div>'
    return f'<div style="font-family:{t["head"]};font-size:{size}px;font-weight:{weight};letter-spacing:{t["gt"]};line-height:{lh};text-align:{align}">{out}</div>'

PANEL_BTN = lambda c="#6E6A64": f'<div style="position:absolute;right:16px;top:14px;color:{c}">{ic(PANEL,16)}</div>'

# ------------------------------------------------- B · one surface ---------
def b_var(t, *, win="#161514", comp="#22211F", width=700, h=148, top="41%", ph="What are we making?",
          ph_size=None, icons=True, times=False, chips=("folder", "agent"), under=""):
    ph_size = ph_size or 18
    body = f'''<div style="position:absolute;left:248px;top:0;right:0;bottom:0">{PANEL_BTN()}
  <div style="position:absolute;left:50%;top:{top};transform:translate(-50%,-50%);width:{width}px">
    {composer(t, width, bg=comp, h=h, ph=ph, ph_size=ph_size, shadow=True, chips=chips, ph_font=t["head"])}{under}
  </div></div>'''
    return sidebar(t, win, icons=icons, times=times) + body

# ------------------------------------------------- C · bottom composer -----
def c_var(t, lines, *, win="#121110", well="#1B1A18", col=656, gap=190, cols=("#ECE9E3", "#6E6A64"),
          times=True, icons=False, size=None, chips=("folder", "agent"), above=""):
    body = f'''<div style="position:absolute;left:248px;top:8px;right:8px;bottom:8px;background:{well};border-radius:14px">{PANEL_BTN("#807C75")}
  <div style="position:absolute;left:50%;transform:translateX(-50%);bottom:{gap}px;width:{col}px">{above}{greet(t, lines, size=size, cols=cols)}</div>
  <div style="position:absolute;left:50%;transform:translateX(-50%);bottom:22px;width:{col+20}px">{composer(t, col+20, bg="#272624", h=112, chips=chips)}</div>
</div>'''
    return sidebar(t, win, times=times, icons=icons) + body

T = TYPES
BOARDS = []
def add(name, title, tkey, inner, win):
    BOARDS.append((name, title, tkey, inner, win))

# Row B
add("B1", "B·1 · SF Pro, set properly", "sf",
    b_var(T["sf"]), "#161514")
add("B2", "B·2 · SF Rounded, softer everywhere", "round",
    b_var(T["round"], ph="Bring me a messy idea", win="#171513"), "#171513")
add("B3", "B·3 · Geist, mono for the small stuff", "geist",
    b_var(T["geist"], icons=True, times=True, ph="What are we making?", chips=("folder", "branch", "agent")), "#161514")
add("B4", "B·4 · Instrument Sans, bigger ask", "instr",
    b_var(T["instr"], ph="What are we making today?", ph_size=24, h=170, width=720), "#161514")
add("B5", "B·5 · Bricolage head, lower and wider", "brico",
    b_var(T["brico"], ph="Start rough. We'll sand it down.", ph_size=22, top="46%", width=760, h=160,
          under=f'<div style="margin-top:18px;text-align:center;font-family:{SF};font-size:12.5px;color:#5F5B55">⏎ to send · ⇧⏎ for a new line · ⌘K to find a chat</div>'.replace(" · ", "&nbsp;&nbsp;&nbsp;&nbsp;")),
    "#161514")

# Row C
add("C1", "C·1 · SF Pro Display Light, large", "sflight",
    c_var(T["sflight"], ["Good evening.", "Bring me a messy idea."]), "#121110")
add("C2", "C·2 · SF Rounded, one line", "round",
    c_var(T["round"], ["Evening, Alex. What are we making?"], size=30, cols=("#DCD8D1",)), "#121110")
add("C3", "C·3 · Geist, the folder is the headline", "geist",
    c_var(T["geist"], ["~/Reins", "What are we changing?"], cols=("#6E6A64", "#ECE9E3"), chips=("branch", "agent"),
), "#121110")
add("C4", "C·4 · Instrument Sans, quieter and higher", "instr",
    c_var(T["instr"], ["Good evening.", "Half a thought is plenty."], size=28, gap=260), "#121110")
add("C5", "C·5 · Figtree, warm and roomy", "fig",
    c_var(T["fig"], ["Good evening.", "Tiny question or big plan, both welcome."], size=34), "#121110")

# Row M · mixes
def m1(t):  # B's surface, C's bottom composer and greeting
    body = f'''<div style="position:absolute;left:248px;top:0;right:0;bottom:0">{PANEL_BTN()}
  <div style="position:absolute;left:50%;transform:translateX(-50%);bottom:206px;width:656px">{greet(t, ["Good evening.", "Bring me a messy idea."])}</div>
  <div style="position:absolute;left:50%;transform:translateX(-50%);bottom:28px;width:676px">{composer(t, 676, bg="#22211F", h=120, shadow=True)}</div></div>'''
    return sidebar(t, "#161514", icons=True) + body
def m2(t):  # C's well, B's raised composer, greeting as placeholder, at the bottom
    body = f'''<div style="position:absolute;left:248px;top:8px;right:8px;bottom:8px;background:#1B1A18;border-radius:14px">{PANEL_BTN("#807C75")}
  <div style="position:absolute;left:50%;transform:translateX(-50%);bottom:22px;width:700px">{composer(t, 700, bg="#262523", h=160, ph="What are we making?", ph_size=24, shadow=True, ph_font=t["head"])}</div></div>'''
    return sidebar(t, "#121110", times=True) + body
def m3(t):  # one surface, centred composer (B), C's two-tone greeting left-aligned above it
    body = f'''<div style="position:absolute;left:248px;top:0;right:0;bottom:0">{PANEL_BTN()}
  <div style="position:absolute;left:50%;top:42%;transform:translate(-50%,-50%);width:700px">
    <div style="padding:0 4px 26px">{greet(t, ["Good evening.", "Bring me a messy idea."], size=38)}</div>
    {composer(t, 700, bg="#22211F", h=128, shadow=True)}</div></div>'''
    return sidebar(t, "#161514", icons=True, times=True) + body
def m4(t):  # one surface everywhere, bottom composer, folder as headline
    body = f'''<div style="position:absolute;left:248px;top:0;right:0;bottom:0">{PANEL_BTN()}
  <div style="position:absolute;left:50%;transform:translateX(-50%);bottom:206px;width:656px">{greet(t, ["~/Reins on main", "What are we changing?"], cols=("#6E6A64", "#ECE9E3"))}</div>
  <div style="position:absolute;left:50%;transform:translateX(-50%);bottom:28px;width:676px">{composer(t, 676, bg="#22211F", h=120, shadow=True, chips=("agent",))}</div></div>'''
    return sidebar(t, "#161514", icons=True, times=True) + body
def m5(t):  # C's well, greeting low-left, composer centred-low with B's shadow, sidebar quieter
    body = f'''<div style="position:absolute;left:248px;top:8px;right:8px;bottom:8px;background:#1B1A18;border-radius:14px">{PANEL_BTN("#807C75")}
  <div style="position:absolute;left:50%;top:58%;transform:translate(-50%,-100%);width:680px;padding-bottom:28px">{greet(t, ["Good evening.", "Bring me a messy idea."], size=44)}</div>
  <div style="position:absolute;left:50%;top:58%;transform:translateX(-50%);width:700px">{composer(t, 700, bg="#272624", h=120, shadow=True)}</div></div>'''
    return sidebar(t, "#121110", icons=True, title_col="#9E9A93") + body

add("M1", "Mix·1 · B's surface, C's layout (Geist)", "geist", m1(T["geist"]), "#161514")
add("M2", "Mix·2 · C's well, the greeting lives in B's composer (SF)", "sf", m2(T["sf"]), "#121110")
add("M3", "Mix·3 · B centred, C's two-tone greeting (SF Light)", "sflight", m3(T["sflight"]), "#161514")
add("M4", "Mix·4 · One surface, folder as headline (Instrument)", "instr", m4(T["instr"]), "#161514")
add("M5", "Mix·5 · Well, greeting sits on the composer (Bricolage)", "brico", m5(T["brico"]), "#121110")

for name, title, tkey, inner, win in BOARDS:
    open(os.path.join(OUT, f"New{name}.dc.html"), "w").write(board(title, T[tkey], inner, win))
print("\n".join(f"New{n}\t{t}\t{T[k]['name']}" for n, t, k, _, _ in BOARDS))
