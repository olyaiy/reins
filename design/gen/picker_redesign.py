import sys, os, json
sys.path.insert(0, os.path.dirname(__file__))
from common import *
from common import _inner
OUT = sys.argv[1]
W, H = 760, 540

# The model picker on its own: today's panel trimmed (no footer buttons, no
# Reasoning header), then four redesigns. Colours are the app's, traced.

def L(name, size=15, color="currentColor"):
    rule, inner = _inner(name)
    return f'<svg width="{size}" height="{size}" viewBox="0 0 24 24" fill="{color}" {rule}aria-hidden="true">{inner}</svg>'

STARF = '<path d="M12 3.5l2.6 5.3 5.9.9-4.3 4.1 1 5.8L12 16.9l-5.2 2.7 1-5.8-4.3-4.1 5.9-.9z" fill="currentColor"></path>'
STARO = '<path d="M12 3.5l2.6 5.3 5.9.9-4.3 4.1 1 5.8L12 16.9l-5.2 2.7 1-5.8-4.3-4.1 5.9-.9z"></path>'
CLOCK = '<circle cx="12" cy="12" r="8.5"></circle><path d="M12 7.5V12l3 2"></path>'
LINES = '<path d="M5 7h14M5 12h14M5 17h9"></path>'
COIN = '<circle cx="12" cy="12" r="8.5"></circle><path d="M14.5 9.2c-.5-.8-1.4-1.2-2.5-1.2-1.5 0-2.5.8-2.5 1.9 0 2.6 5.2 1.4 5.2 4.2 0 1.1-1.1 1.9-2.7 1.9-1.2 0-2.2-.5-2.7-1.3M12 6.5v1.5M12 16v1.5"></path>'
SPARK = '<path d="M10 4l1.6 4.4L16 10l-4.4 1.6L10 16l-1.6-4.4L4 10l4.4-1.6z"></path><path d="M18 3l.7 1.8 1.8.7-1.8.7L18 8l-.7-1.8-1.8-.7 1.8-.7z"></path>'
UP = '<path d="M6 15l6-6 6 6"></path>'
RIGHT = '<path d="M9 6l6 6-6 6"></path>'

PANEL = "border-radius:13px;background:#1C1C1C;box-shadow:inset 0 0 0 1px rgba(255,255,255,0.08),0 12px 32px rgba(0,0,0,0.45);overflow:hidden;position:relative"
HAIR = "rgba(255,255,255,0.07)"
LEVELS = [("Off", 0), ("Minimal", 1), ("Low", 2), ("Medium", 3), ("High", 4)]

def bars(n, on, h=14):
    out = ''
    for k in range(4):
        lit = k < n
        out += f'<span style="width:2.5px;height:{4 + k * 3}px;border-radius:1px;background:{("#ECECEC" if on else "#8A8A8A") if lit else "#3A3A3A"}"></span>'
    return f'<span style="display:inline-flex;align-items:flex-end;gap:2px;height:{h}px;width:16px">{out}</span>'

def kbd(t):
    return f'<span style="font-size:11px;color:#8A8A8A;background:#2A2A2A;border-radius:5px;padding:2px 5px">{t}</span>'

def chk(size=13):
    return f'<span style="color:#ECECEC;display:inline-flex">{icon(CHECK, size, 2.2)}</span>'

def star(on=True, size=13):
    return f'<span style="color:{"#E8C547" if on else "#6E6E6E"};display:inline-flex"><svg width="{size}" height="{size}" viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="1.8">{STARF if on else STARO}</svg></span>'

def fact(svg, text):
    return f'<div style="display:flex;align-items:center;gap:8px;font-size:11.5px;color:#8A8A8A;height:20px"><span style="display:inline-flex">{icon(svg,13,1.6)}</span>{text}</div>'

def facts():
    return fact(LINES, "1M context") + fact(EYE, "Sees images") + fact(COIN, "$4 in · $20 out")

def button(open_=True):
    bg = "background:#2A2A2A;" if open_ else ""
    return f'''<div style="display:inline-flex;align-items:center;gap:9px;height:30px;padding:0 10px 0 11px;border-radius:8px;{bg}font-size:13px">
  <i style="font-style:normal;font-family:'New York',Georgia,serif;font-size:15px;color:#8A8A8A">π</i>
  <span style="width:1px;height:14px;background:rgba(255,255,255,0.16)"></span>
  <span style="color:#ECECEC;display:inline-flex">{icon(SPARK,14,1.6)}</span>
  <span style="color:#F2F2F2;font-weight:500">Opus 5.5</span><span style="color:#8A8A8A">Medium</span>
  <span style="color:#8A8A8A;display:inline-flex">{icon(UP,10,2.6)}</span></div>'''

def stage(panel, panel_w):
    # The panel sits above the composer's bottom row, right-aligned with the button.
    return f'''<div style="width:{W}px;height:{H}px;position:relative;overflow:hidden;background:#0E0E0E;font-family:{FONT};color:#ECECEC">
  <div style="position:absolute;right:40px;top:28px;width:{panel_w}px">{panel}</div>
  <div style="position:absolute;left:40px;right:40px;bottom:28px;height:46px;border-radius:14px;background:#161616;box-shadow:inset 0 0 0 1px rgba(255,255,255,0.08);display:flex;align-items:center;gap:8px;padding:0 8px 0 14px;box-sizing:border-box">
    <span style="color:#BDBDBD;display:inline-flex">{icon(PLUS,16,1.8)}</span><span style="flex:1;font-size:14px;color:#6E6E6E">Reply</span>
    {button()}
    <span style="width:31px;height:30px;border-radius:8px;background:#2A2A2A;display:inline-flex;align-items:center;justify-content:center;color:#BDBDBD">{icon('<path d="M12 19V5M6 11l6-6 6 6"></path>',14,2.2)}</span>
  </div>
</div>'''

FAV = [("anthropic", "Opus 5.5", True), ("nous", "DeepSeek V4.1 Flash 1017", True)]
RECENT = [("deepseek", "DeepSeek V4.1 Flash"), ("anthropic", "Haiku 5.5"), ("anthropic", "Sonnet 5.5"), ("openai", "GPT-6.2 Sol")]
RAIL = ["anthropic", "deepseek", "openai", "openrouter", "vercel-ai-gateway"]
PROVIDERS = [("anthropic", "Anthropic", 7), ("deepseek", "DeepSeek", 4), ("openai", "OpenAI", 9), ("openrouter", "OpenRouter", 212), ("vercel-ai-gateway", "Vercel AI Gateway", 64)]

boards = []

# ── 0 · Original, trimmed ────────────────────────────────────────────────
def orow(lg, name, key, sel=False, starred=False):
    bg = "background:#2A2A2A;" if sel else ""
    return f'''<div style="height:32px;margin:0 4px;border-radius:8px;{bg}display:flex;align-items:center;padding:0 9px 0 10px">
  <span style="color:{"#F2F2F2" if sel else "#BDBDBD"};display:inline-flex;width:18px">{L(lg,15)}</span>
  <span style="margin-left:9px;font-size:13px;color:{"#FFFFFF" if sel else "#D4D4D4"};font-weight:{600 if sel else 400}">{name}</span>
  {('<span style="margin-left:8px">' + chk() + '</span>') if sel else ''}<span style="flex:1"></span>
  {('<span style="margin-right:12px">' + star() + '</span>') if starred else ''}{kbd(key)}</div>'''

rail0 = ''.join(f'<span style="width:35px;height:35px;display:flex;align-items:center;justify-content:center;color:#BDBDBD">{L(n,17)}</span>' for n in RAIL)
list0 = (orow("anthropic", "Opus 5.5", "⌘1", True, True) + '<div style="height:3px"></div>' + orow("nous", "DeepSeek V4.1 Flash 1017", "⌘2", starred=True)
         + f'<div style="display:flex;align-items:center;gap:8px;font-size:11.5px;color:#8A8A8A;padding:10px 14px 4px">{icon(CLOCK,12,1.8)}Recent</div>'
         + ''.join(orow(lg, n, f"⌘{i+3}") for i, (lg, n) in enumerate(RECENT)))
levels0 = ''.join(f'<div style="height:35px;display:flex;align-items:center;gap:12px;font-size:13px;color:{"#FFFFFF" if n==3 else "#BDBDBD"};font-weight:{600 if n==3 else 400}">{bars(n, n==3)}{name}{"<span style=&quot;margin-left:auto&quot;>" + chk(14) + "</span>" if n==3 else ""}</div>'.replace("&quot;", '"') for name, n in LEVELS)
p0 = f'''<div style="{PANEL};height:300px;display:flex">
  <div style="width:52px;box-shadow:inset -1px 0 0 {HAIR};display:flex;flex-direction:column;align-items:center;padding-top:8px;gap:5px">
    <span style="width:35px;height:35px;border-radius:9px;background:#2E2E2E;display:flex;align-items:center;justify-content:center;color:#FFF;position:relative"><svg width="16" height="16" viewBox="0 0 24 24">{STARF}</svg><span style="position:absolute;right:-8px;top:8px;width:2.5px;height:20px;border-radius:2px;background:#ECECEC"></span></span>
    <span style="width:30px;height:1px;background:{HAIR};margin:3px 0"></span>{rail0}
    <span style="color:#9A9A9A;margin-top:4px">{icon(PLUS,17,1.7)}</span></div>
  <div style="width:350px;box-shadow:inset -1px 0 0 {HAIR}">
    <div style="display:flex;align-items:center;gap:8px;font-size:13px;color:#8A8A8A;height:40px;margin:0 6px;padding:0 8px;box-shadow:inset 0 -1px 0 {HAIR}">{icon(SEARCH,13,2.2)}Search models</div>
    <div style="padding-top:6px">{list0}</div></div>
  <div style="flex:1;padding:6px 12px">{levels0}
    <div style="display:flex;align-items:center;gap:7px;font-size:12.5px;font-weight:600;color:#F2F2F2;margin:12px 0 4px">{L("anthropic",13)}Opus 5.5</div>{facts()}</div>
</div>'''
boards.append(("PickOrig.dc.html", "Original · trimmed: no footer buttons, no Reasoning header", stage(p0, 605),
    "Today's picker with the two footer buttons and the Reasoning header gone. Nothing else changed."))

# ── A · One column: the chosen model opens in place ─────────────────────
def arow(lg, name, sub=""):
    return f'<div style="height:36px;display:flex;align-items:center;gap:11px;padding:0 14px;font-size:13.5px;color:#D4D4D4"><span style="color:#A8A8A8;display:inline-flex">{L(lg,15)}</span>{name}<span style="margin-left:auto;font-size:12px;color:#6E6E6E">{sub}</span></div>'
seg = ''.join(f'<span style="flex:1;height:26px;display:flex;align-items:center;justify-content:center;border-radius:6px;font-size:12px;{"background:#3A3A3A;color:#FFF;font-weight:600;" if n==3 else "color:#8A8A8A;"}">{name}</span>' for name, n in LEVELS)
chosenA = f'''<div style="margin:4px 6px;padding:10px 10px 12px;border-radius:10px;background:#262626">
  <div style="display:flex;align-items:center;gap:11px;font-size:13.5px;font-weight:600;color:#FFF;padding:0 4px">{L("anthropic",15)}Opus 5.5<span style="margin-left:auto">{star()}</span></div>
  <div style="display:flex;gap:16px;padding:6px 4px 10px 30px;font-size:11.5px;color:#8A8A8A"><span>1M context</span><span>Sees images</span><span>$4 in · $20 out</span></div>
  <div style="display:flex;gap:2px;padding:3px;border-radius:8px;background:#1C1C1C;margin-left:26px">{seg}</div></div>'''
chips = ''.join(f'<span style="display:inline-flex;align-items:center;gap:6px;height:26px;padding:0 9px;border-radius:7px;font-size:12px;{"background:#2E2E2E;color:#F2F2F2;" if i==0 else "color:#9A9A9A;"}">{(icon(STARO,12,1.8) if i==0 else L(lg,12))}{nm}</span>' for i, (lg, nm) in enumerate([("", "Favourites"), ("anthropic", "Anthropic"), ("deepseek", "DeepSeek"), ("openai", "OpenAI")]))
pA = f'''<div style="{PANEL};padding-bottom:6px">
  <div style="display:flex;align-items:center;gap:8px;font-size:13.5px;color:#8A8A8A;height:44px;padding:0 16px">{icon(SEARCH,14,2.2)}Search models</div>
  <div style="display:flex;gap:4px;padding:0 10px 8px">{chips}</div>
  <div style="height:1px;background:{HAIR};margin:0 0 4px"></div>
  {chosenA}{arow("nous","DeepSeek V4.1 Flash 1017","Nous")}
  <div style="font-size:11.5px;color:#6E6E6E;padding:10px 16px 2px">Recent</div>
  {arow("deepseek","DeepSeek V4.1 Flash")}{arow("anthropic","Haiku 5.5")}{arow("anthropic","Sonnet 5.5")}
</div>'''
boards.append(("PickOneColumn.dc.html", "A · One column: the chosen model opens in place", stage(pA, 440),
    "One column instead of three. Providers become filters under the search. The model you're on opens up in place: its facts on one line, reasoning as a strip under it. No shortcut badges, no rail."))

# ── B · Sidebar-like: providers by name, reasoning a quiet edge ─────────
railB = ''
for i, (lg, nm, cnt) in enumerate([("", "Favourites", 2)] + PROVIDERS):
    on = i == 0
    ic = icon(STARO, 14, 1.8) if i == 0 else L(lg, 14)
    railB += f'<div style="height:32px;display:flex;align-items:center;gap:10px;padding:0 10px;margin:0 6px;border-radius:8px;font-size:13px;{"background:#2A2A2A;color:#FFF;font-weight:500;" if on else "color:#BDBDBD;"}"><span style="display:inline-flex;color:{"#FFF" if on else "#9A9A9A"}">{ic}</span>{nm}<span style="margin-left:auto;font-size:11.5px;color:#6E6E6E">{cnt}</span></div>'
def brow(lg, name, desc, sel=False):
    return f'<div style="padding:8px 14px;display:flex;gap:11px;align-items:flex-start"><span style="color:{"#FFF" if sel else "#A8A8A8"};display:inline-flex;margin-top:1px">{L(lg,15)}</span><div style="flex:1"><div style="font-size:13.5px;color:{"#FFF" if sel else "#D4D4D4"};font-weight:{600 if sel else 400}">{name}</div><div style="font-size:12px;color:#7A7A7A;margin-top:2px">{desc}</div></div>{chk() if sel else ""}</div>'
think = ''.join(f'<div style="height:22px;display:flex;align-items:center;justify-content:center"><span style="width:{8 + n*4}px;height:4px;border-radius:2px;background:{"#ECECEC" if n <= 3 else "#3A3A3A"}"></span></div>' for _, n in reversed(LEVELS))
pB = f'''<div style="{PANEL};display:flex;height:322px">
  <div style="width:196px;padding-top:8px;box-shadow:inset -1px 0 0 {HAIR}">{railB}<div style="display:flex;align-items:center;gap:10px;padding:0 16px;height:32px;font-size:13px;color:#7A7A7A">{icon(PLUS,14,1.8)}Add a provider</div></div>
  <div style="flex:1">
    <div style="display:flex;align-items:center;gap:8px;font-size:13.5px;color:#8A8A8A;height:44px;padding:0 16px;box-shadow:inset 0 -1px 0 {HAIR}">{icon(SEARCH,14,2.2)}Search models</div>
    {brow("anthropic","Opus 5.5","Deep reasoning and long tasks · 1M context",True)}
    {brow("nous","DeepSeek V4.1 Flash 1017","Fast and cheap · via Nous Research")}
    <div style="font-size:11.5px;color:#6E6E6E;padding:10px 16px 2px">Recent</div>
    {brow("deepseek","DeepSeek V4.1 Flash","Fast and cheap")}
    {brow("anthropic","Sonnet 5.5","Fast and capable")}
  </div>
  <div style="width:58px;box-shadow:inset 1px 0 0 {HAIR};display:flex;flex-direction:column;align-items:center;padding-top:14px">
    <div style="font-size:11px;color:#7A7A7A;margin-bottom:8px">Think</div>{think}
    <div style="font-size:11.5px;color:#ECECEC;font-weight:600;margin-top:8px">Med</div></div>
</div>'''
boards.append(("PickSidebar.dc.html", "B · Providers by name, like the sidebar; reasoning on the edge", stage(pB, 600),
    "The rail grows names and counts, so it reads like the app's own sidebar. Models get a one-line description instead of a shortcut. Reasoning shrinks to a narrow ladder on the right edge: drag or click a rung."))

# ── C · What you're on, first ────────────────────────────────────────────
ladder = ''.join(f'<div style="flex:1;display:flex;flex-direction:column;align-items:center;gap:6px"><span style="width:100%;height:5px;border-radius:3px;background:{"#ECECEC" if n <= 3 else "#333"}"></span><span style="font-size:11.5px;color:{"#FFF" if n==3 else "#7A7A7A"};font-weight:{600 if n==3 else 400}">{name}</span></div>' for name, n in LEVELS)
def crow(lg, name, sub):
    return f'<div style="height:34px;display:flex;align-items:center;gap:11px;padding:0 16px;font-size:13px;color:#D4D4D4"><span style="color:#A8A8A8;display:inline-flex">{L(lg,14)}</span>{name}<span style="margin-left:auto;font-size:11.5px;color:#6E6E6E">{sub}</span></div>'
pC = f'''<div style="{PANEL}">
  <div style="padding:16px 18px 14px">
    <div style="display:flex;align-items:center;gap:10px"><span style="color:#FFF;display:inline-flex">{L("anthropic",20)}</span><span style="font-size:19px;font-weight:600;color:#FFF;letter-spacing:-0.2px">Opus 5.5</span><span style="margin-left:auto">{star()}</span></div>
    <div style="font-size:12px;color:#8A8A8A;margin:4px 0 14px 30px">Deep reasoning · 1M context · sees images · $4 in, $20 out</div>
    <div style="display:flex;gap:6px;margin-left:30px">{ladder}</div>
  </div>
  <div style="height:1px;background:{HAIR}"></div>
  <div style="display:flex;align-items:center;gap:8px;font-size:13px;color:#8A8A8A;height:40px;padding:0 16px">{icon(SEARCH,13,2.2)}Switch to another model</div>
  {crow("nous","DeepSeek V4.1 Flash 1017","Starred")}{crow("deepseek","DeepSeek V4.1 Flash","Yesterday")}{crow("anthropic","Sonnet 5.5","Last week")}
  <div style="height:34px;display:flex;align-items:center;gap:8px;padding:0 16px;font-size:12.5px;color:#8A8A8A">All 296 models<span style="display:inline-flex">{icon(RIGHT,11,2.2)}</span></div>
</div>'''
boards.append(("PickCurrentFirst.dc.html", "C · What you're on, first; switching below", stage(pC, 460),
    "Most opens are to adjust, not to switch. So the panel opens on the model you have, big, with its reasoning as a wide strip right under it. Other models wait below a search, three at a time."))

# ── D · Two small menus instead of one big panel ────────────────────────
def drow(lg, name, sel=False, starred=False):
    return f'<div style="height:32px;margin:0 5px;border-radius:7px;display:flex;align-items:center;gap:10px;padding:0 9px;font-size:13px;{"background:#2E2E2E;color:#FFF;font-weight:500;" if sel else "color:#D4D4D4;"}"><span style="display:inline-flex;color:{"#FFF" if sel else "#A8A8A8"}">{L(lg,14)}</span>{name}<span style="margin-left:auto;display:inline-flex;gap:8px;align-items:center">{star() if starred else ""}{chk() if sel else ""}</span></div>'
menuM = f'''<div style="{PANEL};width:300px;padding:5px 0">
  <div style="display:flex;align-items:center;gap:8px;font-size:13px;color:#8A8A8A;height:34px;padding:0 14px">{icon(SEARCH,13,2.2)}Search</div>
  {drow("anthropic","Opus 5.5",True,True)}{drow("nous","DeepSeek V4.1 Flash 1017",starred=True)}
  <div style="height:1px;background:{HAIR};margin:5px 12px"></div>
  {drow("deepseek","DeepSeek V4.1 Flash")}{drow("anthropic","Sonnet 5.5")}
  <div style="height:1px;background:{HAIR};margin:5px 12px"></div>
  <div style="height:32px;margin:0 5px;display:flex;align-items:center;gap:10px;padding:0 9px;font-size:13px;color:#BDBDBD">{icon(LINES,14,1.7)}All models<span style="margin-left:auto;display:inline-flex;color:#7A7A7A">{icon(RIGHT,11,2.2)}</span></div>
</div>'''
menuT = f'''<div style="{PANEL};width:170px;padding:5px 0">{"".join(f'<div style="height:32px;margin:0 5px;border-radius:7px;display:flex;align-items:center;gap:11px;padding:0 9px;font-size:13px;{"background:#2E2E2E;color:#FFF;font-weight:500;" if n==3 else "color:#D4D4D4;"}">{bars(n, n==3)}{name}<span style="margin-left:auto">{chk() if n==3 else ""}</span></div>' for name, n in LEVELS)}</div>'''
pD = f'<div style="display:flex;gap:10px;align-items:flex-end;justify-content:flex-end">{menuM}<div style="opacity:0.5">{menuT}</div></div>'
boards.append(("PickTwoMenus.dc.html", "D · Two small menus: the name opens models, the level opens reasoning", stage(pD, 480),
    "The button is really two buttons: click the name for a short model menu, click Medium for reasoning. Each list is small and native-feeling, and you never see both decisions at once. All models opens the full browser when you need it."))

for name, title, body, why in boards:
    open(os.path.join(OUT, name), "w").write(page(title, W, H, "", body))
json.dump({b[0]: [b[1], b[3]] for b in boards}, open(os.path.join(OUT, "..", "picker-why.json"), "w"))
print("\n".join(b[0] for b in boards))
