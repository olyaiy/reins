"""New chat · why the empty screen looks off, and four ways out.

Board 0 rebuilds today's screen (from a Dec 16 screenshot) with numbered
marks. Boards A to D each take a different route; all keep the shipped
radius scale (well 14, composer 16, control 10, row 8) and the warm palette.
"""
import sys, os
sys.path.insert(0, os.path.dirname(__file__))
from common import page, icon, FONT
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
CLIP = '<path d="M20 11.5l-7.8 7.8a5 5 0 01-7.1-7.1l8.3-8.3a3.3 3.3 0 014.7 4.7l-8.3 8.3a1.7 1.7 0 01-2.4-2.4l7.6-7.6"></path>'
MIC = '<rect x="9" y="3.5" width="6" height="11" rx="3"></rect><path d="M5.5 11.5a6.5 6.5 0 0013 0M12 18v2.5"></path>'
BUBBLE = '<path d="M4.5 6.5a2 2 0 012-2h11a2 2 0 012 2v8a2 2 0 01-2 2H10l-4 3.5v-3.5h0a2 2 0 01-1.5-2z"></path>'
TERM = '<rect x="3" y="4.5" width="18" height="15" rx="2.5"></rect><path d="M7 9.5l3 2.5-3 2.5M12.5 15h4.5"></path>'
GLOBE = '<circle cx="12" cy="12" r="8.5"></circle><path d="M3.5 12h17M12 3.5c2.5 2.6 3.5 5.4 3.5 8.5s-1 5.9-3.5 8.5c-2.5-2.6-3.5-5.4-3.5-8.5s1-5.9 3.5-8.5z"></path>'
DOC = '<path d="M7 3.5h7l4 4v13H7z"></path><path d="M14 3.5v4h4M9.5 12.5h5M9.5 16h5"></path>'
ANTH = '<svg width="15" height="15" viewBox="0 0 24 24" fill="currentColor"><path d="M13.83 3.5h3.6L24 20.5h-3.6zM6.57 3.5h3.77l6.57 17h-3.67l-1.35-3.58H5.03L3.68 20.5H0zm4.13 10.28L8.45 7.81 6.2 13.78z"></path></svg>'
def ic(d, s=16, w=1.7): return icon(d, s, w)

LIGHTS = '''<div style="position:absolute;left:20px;top:20px;display:flex;gap:8px">
<span style="width:12px;height:12px;border-radius:50%;background:#FF5F57"></span>
<span style="width:12px;height:12px;border-radius:50%;background:#FEBC2E"></span>
<span style="width:12px;height:12px;border-radius:50%;background:#28C840"></span></div>'''

TODAY_CHATS = ["why dont you use ?", "hi there what can you do?", "do you have access to agent…",
               "do these until we get 100% s…", "what can you do", "whats going on? explain. let…",
               "Use bash to run: sleep 40 &&…", "Use bash to run: sleep 40 &&…", "Count from 1 to 300, one nu…"]
# Titles written from the chat, with what the agent used, newest first.
CHATS = [("Why Aside over the built-in browser", GLOBE, "now"), ("What Reins can do", BUBBLE, "2h"),
         ("Agent access to the desktop", TERM, "5h"), ("PHYS 200 homework to 100%", GLOBE, "Tue"),
         ("Explain the stalled run", TERM, "Tue"), ("Long-running shell test", TERM, "Mon"),
         ("Counting stress test", BUBBLE, "Mon")]

# ---------------------------------------------------------------- today -----
def today():
    bg, side, well, comp = "#0C0C0C", "#171717", "#0B0B0B", "#1E1E1E"
    rows = "".join(f'<div style="height:40px;display:flex;align-items:center;padding:0 16px;font-size:15px;color:#E6E6E6">{t}</div>' for t in TODAY_CHATS)
    def nav(d, t, k="", top=0):
        return f'<div style="position:absolute;left:8px;right:8px;top:{top}px;height:42px;display:flex;align-items:center;gap:14px;padding:0 16px;font-size:16px;color:#E6E6E6">{ic(d,18)}<span style="flex:1">{t}</span><span style="font-size:12px;color:#8A8A8A">{k}</span></div>'
    mark = lambda n, x, y: f'<div style="position:absolute;left:{x}px;top:{y}px;width:26px;height:26px;border-radius:50%;background:#E8C547;color:#1A1708;font:700 13px/26px {FONT};text-align:center;box-shadow:0 0 0 4px rgba(232,197,71,.18)">{n}</div>'
    return f'''<div style="width:{W}px;height:{H}px;background:{side};font-family:{FONT};color:#F2F2F2;position:relative;overflow:hidden">
{LIGHTS}
<div style="position:absolute;left:258px;top:20px;width:32px;height:28px;border-radius:8px;background:#242424;display:flex;align-items:center;justify-content:center;color:#9A9A9A">{ic(SIDEBAR,17)}</div>
<div style="position:absolute;left:8px;right:1142px;top:76px;height:42px;border-radius:10px;background:#262626"></div>
{nav(PLUS,"New chat","⌘N",76)}{nav(SEARCH,"Search","⌘K",120)}
<div style="position:absolute;left:24px;top:182px;font-size:14px;color:#8A8A8A">Chats ⌄</div>
<div style="position:absolute;left:8px;top:206px;width:282px">{rows}</div>
{nav(LIST,"All chats","37",572)}
{nav(SLIDERS,"Agent config","",772)}{nav(PALETTE,"Appearance","",808)}{nav(GEAR,"Settings","⌘,",844)}
<div style="position:absolute;left:300px;top:8px;right:8px;bottom:8px;background:{well};border-radius:14px">
  <div style="position:absolute;left:28px;top:20px;font-size:16px;font-weight:600">New chat</div>
  <div style="position:absolute;right:22px;top:20px;color:#9A9A9A">{ic(PANEL,18)}</div>
  <div style="position:absolute;left:0;right:0;top:322px;text-align:center;font-size:38px;font-weight:700;letter-spacing:-.6px;color:#F4F4F4">What are we making today?</div>
  <div style="position:absolute;left:66px;right:66px;top:400px;height:142px;border-radius:24px;background:{comp};border:1px solid #2C2C2C">
    <div style="position:absolute;left:24px;top:24px;font-size:18px;color:#7A7A7A">Message</div>
    <div style="position:absolute;left:24px;bottom:22px;color:#AFAFAF">{ic(PLUS,20)}</div>
    <div style="position:absolute;right:68px;bottom:24px;display:flex;align-items:center;gap:10px;font-size:16px;color:#BDBDBD">{ANTH}<span>Opus 5.5</span><span style="color:#8A8A8A">Medium</span>{ic(CHEV,13)}</div>
    <div style="position:absolute;right:12px;bottom:12px;width:42px;height:42px;border-radius:12px;background:#2C2C2C;display:flex;align-items:center;justify-content:center;color:#9A9A9A">{ic(UP,18,2.2)}</div>
  </div>
</div>
{mark(1,420,26)}{mark(2,560,300)}{mark(3,1020,300)}{mark(4,390,560)}{mark(5,250,190)}{mark(6,250,560)}{mark(7,250,690)}{mark(8,1350,560)}{mark(9,214,84)}
</div>'''

# ------------------------------------------------------------ shared new ----
def sidebar(bg, *, titles=True, icons=False, times=False, accent="#ECE9E3", w=248, pad=10):
    def nav(d, t, k="", active=False):
        a = f"background:rgba(255,255,255,.07);" if active else ""
        return f'<div style="height:32px;display:flex;align-items:center;gap:11px;padding:0 10px;border-radius:8px;{a}font-size:13.5px;color:#CFCBC4">{ic(d,16)}<span style="flex:1">{t}</span><span style="font-size:11.5px;color:#6E6A64">{k}</span></div>'
    rows = ""
    for i, (t, d, when) in enumerate(CHATS):
        sel = "background:rgba(255,255,255,.07);color:#ECE9E3;" if False else ""
        lead = f'<span style="color:#6E6A64;display:inline-flex">{ic(d,14)}</span>' if icons else ""
        tail = f'<span style="font-size:11.5px;color:#5F5B55">{when}</span>' if times else ""
        rows += f'<div style="height:30px;display:flex;align-items:center;gap:10px;padding:0 10px;border-radius:8px;{sel}font-size:13px;color:{"#B9B5AE" if i else "#CFCBC4"}">{lead}<span style="flex:1;white-space:nowrap;overflow:hidden;text-overflow:ellipsis">{t}</span>{tail}</div>'
    return f'''<div style="position:absolute;left:0;top:0;bottom:0;width:{w}px;background:{bg}">
{LIGHTS}
<div style="position:absolute;right:12px;top:14px;width:28px;height:24px;border-radius:7px;display:flex;align-items:center;justify-content:center;color:#807C75">{ic(SIDEBAR,16)}</div>
<div style="position:absolute;left:{pad}px;right:{pad}px;top:58px">{nav(PLUS,"New chat","⌘N")}{nav(SEARCH,"Search","⌘K")}</div>
<div style="position:absolute;left:{pad}px;right:{pad}px;top:142px">{rows}<div style="margin-top:6px">{nav(LIST,"All chats","37")}</div></div>
<div style="position:absolute;left:{pad}px;right:{pad}px;bottom:12px">{nav(SLIDERS,"Agent config")}{nav(PALETTE,"Appearance")}{nav(GEAR,"Settings","⌘,")}</div>
</div>'''

def chip(d, t, extra="", color="#A19D95"):
    return f'<span style="height:32px;display:inline-flex;align-items:center;gap:7px;padding:0 10px;border-radius:10px;font-size:13px;color:{color}">{d}<span>{t}</span>{extra}</span>'

def composer(width, *, bg="#272624", h=120, ph="Ask anything, or drop a file", chips=True, border=""):
    left = (chip(ic(FOLDER,15), "~/Reins") + chip(ic(BOT,15), "Default agent")) if chips else ""
    return f'''<div style="width:{width}px;min-height:{h}px;border-radius:16px;background:{bg};{border}box-sizing:border-box;padding:16px 6px 6px;display:flex;flex-direction:column;justify-content:space-between">
  <div style="padding:0 12px;font-size:16px;color:#807C75">{ph}</div>
  <div style="display:flex;align-items:center;gap:2px">
    <span style="width:32px;height:32px;border-radius:10px;display:inline-flex;align-items:center;justify-content:center;color:#A19D95">{ic(PLUS,17,1.9)}</span>
    {left}<span style="flex:1"></span>
    {chip(f'<span style="color:#D97757;display:inline-flex">{ANTH}</span>', "Opus 5.5", f'<span style="color:#6E6A64">Medium</span>{ic(CHEV,12)}', "#CFCBC4")}
    <span style="width:32px;height:32px;border-radius:10px;background:#ECE9E3;opacity:.22;display:inline-flex;align-items:center;justify-content:center;color:#141413">{ic(UP,15,2.6)}</span>
  </div></div>'''

def frame(win, body, side):
    return f'<div style="width:{W}px;height:{H}px;background:{win};font-family:{FONT};color:#ECE9E3;position:relative;overflow:hidden">{side}{body}</div>'

# A · Lift the well: reverse the tonal order, soften everything.
def lift():
    win, well = "#121110", "#1C1B19"
    body = f'''<div style="position:absolute;left:248px;top:8px;right:8px;bottom:8px;background:{well};border-radius:14px">
  <div style="position:absolute;right:16px;top:12px;width:28px;height:24px;display:flex;align-items:center;justify-content:center;color:#807C75">{ic(PANEL,16)}</div>
  <div style="position:absolute;left:50%;top:38%;transform:translate(-50%,-100%);width:680px">
    <div style="text-align:center;font-size:27px;font-weight:500;letter-spacing:-.3px;color:#DCD8D1;margin-bottom:26px">What are we making today?</div>
    {composer(680, bg="#262522")}
  </div>
</div>'''
    return frame(win, body, sidebar(win))

# B · One surface: no well edge, the composer is the only raised thing.
def one():
    win = "#161514"
    body = f'''<div style="position:absolute;left:248px;top:0;right:0;bottom:0">
  <div style="position:absolute;right:16px;top:14px;color:#6E6A64">{ic(PANEL,16)}</div>
  <div style="position:absolute;left:50%;top:41%;transform:translate(-50%,-50%);width:700px">
    {composer(700, bg="#22211F", h=148, ph="What are we making?", border="box-shadow:0 0 0 1px rgba(255,255,255,.05),0 18px 50px rgba(0,0,0,.35);")}
  </div>
</div>'''
    return frame(win, body, sidebar(win, icons=True))

# C · Where it will live: the composer starts at the bottom, so sending doesn't jump it.
def bottom():
    win, well = "#121110", "#1B1A18"
    col = 656
    body = f'''<div style="position:absolute;left:248px;top:8px;right:8px;bottom:8px;background:{well};border-radius:14px">
  <div style="position:absolute;right:16px;top:12px;color:#807C75">{ic(PANEL,16)}</div>
  <div style="position:absolute;left:50%;transform:translateX(-50%);bottom:190px;width:{col}px">
    <div style="font-size:34px;font-weight:400;letter-spacing:-.6px;line-height:1.2;color:#ECE9E3">Good evening.</div>
    <div style="font-size:34px;font-weight:400;letter-spacing:-.6px;line-height:1.2;color:#6E6A64">Bring me a messy idea.</div>
  </div>
  <div style="position:absolute;left:50%;transform:translateX(-50%);bottom:22px;width:{col+20}px">{composer(col+20, bg="#272624", h=112)}</div>
</div>'''
    return frame(win, body, sidebar(win, times=True))

# D · Sidebar hidden: the empty state carries recent chats itself.
def resume():
    win, well = "#121110", "#1C1B19"
    rows = ""
    for t, d, when in CHATS[:4]:
        rows += f'<div style="height:36px;display:flex;align-items:center;gap:12px;padding:0 12px;border-radius:8px;font-size:14px;color:#B9B5AE"><span style="color:#6E6A64;display:inline-flex">{ic(d,15)}</span><span style="flex:1">{t}</span><span style="font-size:12px;color:#5F5B55">{when}</span></div>'
    rows = rows.replace("border-radius:8px;font-size:14px;color:#B9B5AE", "border-radius:8px;background:rgba(255,255,255,.05);font-size:14px;color:#ECE9E3", 1)
    body = f'''<div style="position:absolute;left:8px;top:8px;right:8px;bottom:8px;background:{well};border-radius:14px">
  {LIGHTS.replace("left:20px;top:20px","left:12px;top:12px")}
  <div style="position:absolute;left:84px;top:8px;width:28px;height:28px;display:flex;align-items:center;justify-content:center;color:#807C75">{ic(SIDEBAR,16)}</div>
  <div style="position:absolute;left:116px;top:8px;width:28px;height:28px;display:flex;align-items:center;justify-content:center;color:#807C75">{ic(PLUS,16)}</div>
  <div style="position:absolute;left:50%;top:27%;transform:translateX(-50%);width:640px">
    <div style="text-align:center;font-size:26px;font-weight:500;letter-spacing:-.3px;color:#DCD8D1;margin-bottom:24px">Where should we start?</div>
    {composer(640, bg="#272624")}
    <div style="margin-top:30px;padding:0 0">{rows}</div>
  </div>
</div>'''
    return frame(win, body, "")

BOARDS = [
    ("NewToday", "0 · Today, marked up", today),
    ("NewLift", "A · Lift the well (smallest change)", lift),
    ("NewOne", "B · One surface, one raised thing", one),
    ("NewBottom", "C · Start where it will live", bottom),
    ("NewResume", "D · Sidebar hidden, recents come along", resume),
]
for name, title, fn in BOARDS:
    open(os.path.join(OUT, name + ".dc.html"), "w").write(page(title, W, H, "", fn()))
print("wrote", len(BOARDS))
