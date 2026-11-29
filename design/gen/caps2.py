import sys, os
sys.path.insert(0, os.path.dirname(__file__))
from common import *
from common import _inner
OUT = sys.argv[1]
src = open(os.path.join(os.path.dirname(__file__), "caps.py")).read()
# Shell, sidebar, CSS and icons from round 1 (stop before its boards).
exec(src[src.index("src = open"): src.index("# ---------- C1")].replace('src = open(os.path.join(os.path.dirname(__file__), "agent.py")).read()', 'src = open(os.path.join(os.path.dirname(__file__), "agent.py")).read()', 1))

CSS += """
.lt{display:inline-flex;align-items:center;justify-content:center;flex:none;position:relative;overflow:hidden}
.lt img{width:100%;height:100%;object-fit:cover}
.badge{position:absolute;right:-3px;bottom:-3px;width:16px;height:16px;border-radius:5px;background:#1D1C1B;display:inline-flex;align-items:center;justify-content:center;color:#CFCBC4;box-shadow:0 0 0 2px #1D1C1B}
.sq{width:20px;height:20px;border-radius:6px;display:inline-flex;align-items:center;justify-content:center;flex:none}
.sq.on{background:#3B3A37;color:#ECE9E3}
.sq.off{box-shadow:inset 0 0 0 1px rgba(255,255,255,0.12);color:#6E6B65}
.sq.hot{position:relative}
.sq.hot:after{content:"";position:absolute;top:-2px;right:-2px;width:6px;height:6px;border-radius:50%;background:#E59C8C;box-shadow:0 0 0 2px #1D1C1B}
.wt{display:inline-flex;align-items:flex-end;gap:2px;height:14px}
.wt i{width:3px;border-radius:1px;background:#3B3A37}
.wt i.f{background:#CFCBC4}
.tt{width:132px;height:72px;border-radius:10px;padding:10px;box-sizing:border-box;display:flex;flex-direction:column;justify-content:space-between;position:relative}
.tt.on{background:#2C2B28;box-shadow:inset 0 0 0 1px rgba(255,255,255,0.1);color:#ECE9E3}
.tt.off{box-shadow:inset 0 0 0 1px rgba(255,255,255,0.07);color:#6E6B65}
.tt .n{font-family:ui-monospace,'SF Mono',Menlo,monospace;font-size:11.5px;overflow:hidden;text-overflow:ellipsis;white-space:nowrap}
.tt .k{position:absolute;top:10px;right:10px}
.load{display:inline-flex;align-items:center;justify-content:center;width:26px;height:26px;border-radius:8px;color:#A19D95}
"""
ASIDE = 'aside-icon.png'
I_PIN = '<path d="M9 4h6l-1 6 3 3H7l3-3z"></path><path d="M12 13v7"></path>'
I_CLOCK = '<circle cx="12" cy="12" r="8.5"></circle><path d="M12 7.5V12l3 2"></path>'
I_OFF = '<circle cx="12" cy="12" r="8.5"></circle><path d="M6 18L18 6"></path>'
I_EYE2 = EYE
_, MCPI = _inner("mcp")
def mcp(size=11, color="currentColor"):
    return f'<svg width="{size}" height="{size}" viewBox="0 0 24 24" fill="{color}" fill-rule="evenodd" aria-hidden="true">{MCPI}</svg>'
def brand(name, size):
    rule, inner = _inner(name)
    return f'<svg width="{size}" height="{size}" viewBox="0 0 24 24" fill="currentColor" {rule}aria-hidden="true">{inner}</svg>'

def lt(kind, s=32, badge=True):
    r = round(s * 0.28)
    base = f'width:{s}px;height:{s}px;border-radius:{r}px;'
    b = ""
    if kind in ("aside", "asidec"):
        if badge: b = f'<span class="badge">{mcp(10) if kind == "aside" else icon(I_MAC,10,2)}</span>'
        return f'<span class="lt" style="{base}overflow:visible"><img src="{ASIDE}" alt="" style="border-radius:{r}px">{b}</span>'
    if kind == "pi":
        return f'<span class="lt" style="{base}background:#ECE9E3;color:#141413;font:600 {round(s*0.56)}px/1 ui-serif,Georgia,serif">π</span>'
    if kind == "skills":
        return f'<span class="lt" style="{base}background:#2E3A2F;color:#A9D3AE">{icon(I_BOOK,round(s*0.5))}</span>'
    if kind == "ext":
        return f'<span class="lt" style="{base}background:#3A3427;color:#E8C88A">{icon(I_HOOK,round(s*0.5))}</span>'
    if kind == "pkg":
        return f'<span class="lt" style="{base}background:#2B2F3D;color:#A9B6E8">{icon(I_BOX,round(s*0.5))}</span>'
    return f'<span class="lt" style="{base}background:#272624;color:#ECE9E3">{brand(kind, round(s*0.56))}</span>'

def sq(ic, on=True, hot=False): return f'<span class="sq {"on" if on else "off"}{" hot" if hot else ""}">{icon(ic,11)}</span>'
def weight(n, label):
    return f'<span class="wt" title="{label}">' + "".join(f'<i class="{"f" if k < n else ""}" style="height:{5+k*3}px"></i>' for k in range(4)) + '</span>'
def load(mode):
    ic, t = {"always": (I_PIN, "In every message"), "needed": (I_CLOCK, "Only when needed"), "off": (I_OFF, "Off")}[mode]
    return f'<span class="load" title="{t}" style="{"color:#ECE9E3;background:rgba(255,255,255,0.06)" if mode=="always" else ""}">{icon(ic,13)}</span>'
def tt(ic, name, on=True, hot=False):
    k = '<span class="k" style="width:6px;height:6px;border-radius:50%;background:#E59C8C"></span>' if hot else ""
    return f'<div class="tt {"on" if on else "off"}"><span>{icon(ic,16)}</span>{k}<span class="n">{name}</span></div>'

ASIDE_TOOLS = [(I_GLOBE,"repl",True,False),(SEARCH,"memory_search",True,False),(I_FILES,"browser_profiles",True,False),(I_TERM,"exec",False,True)]
COMP_TOOLS = [(I_MAC,"screenshot"),(I_MAC,"click"),(I_EDIT,"type_text"),(I_MAC,"press_key"),(I_MAC,"scroll"),(I_MAC,"drag"),(I_MAC,"open_app"),(I_FILES,"list_apps"),(I_FILES,"list_windows"),(I_FILES,"read_clipboard"),(I_EDIT,"write_clipboard"),(SEARCH,"find_element"),(SEARCH,"zoom")]
BUILTIN = [(I_DOC,"read",False,False),(I_EDIT,"edit",False,True),(I_NEW,"write",False,True),(I_TERM,"bash",False,True)]
legend = f'''<span style="display:inline-flex;align-items:center;gap:14px;font-size:12px;color:#86827A">
  <span style="display:inline-flex;align-items:center;gap:6px">{icon(I_PIN,12)}every message</span>
  <span style="display:inline-flex;align-items:center;gap:6px">{icon(I_CLOCK,12)}when needed</span>
  <span style="display:inline-flex;align-items:center;gap:6px"><span style="width:6px;height:6px;border-radius:50%;background:#E59C8C"></span>can change things</span></span>'''
ctx_pill = f'<span style="display:inline-flex;align-items:center;gap:8px;height:28px;padding:0 10px;border-radius:8px;background:#272624;font-size:12.5px;color:#CFCBC4">{weight(2,"")}<span>Context</span><span style="color:#807C75">{icon(CHEVR if False else CHEV,10,3)}</span></span>'

# ---------- V1: sources, visual ----------
def vrow(kind, name, sqs, wt, ld, on, open_=False, sub="", hot=False):
    chev = f'<span style="color:#6E6B65;transform:rotate({0 if open_ else -90}deg);display:inline-flex">{icon(CHEV,11,2.4)}</span>'
    return f'''<div class="srow{" open" if open_ else ""}" style="min-height:62px">{chev}{lt(kind,34)}
      <div style="width:190px"><div class="nm" style="font-weight:500;display:flex;align-items:center;gap:7px">{name}{'<span title="Can change things" style="width:6px;height:6px;border-radius:50%;background:#E59C8C"></span>' if hot else ""}</div>{f'<div class="ds">{sub}</div>' if sub else ""}</div>
      <div style="flex:1;display:flex;gap:5px;flex-wrap:wrap">{sqs}</div>
      {weight(wt, "")}{load(ld)}{sw(on,name)}</div>'''
v1 = f'''<div class="wrap"><div class="col" style="max-width:860px">
  <div class="hd" style="margin-top:6px"><span class="t">Capabilities</span><span style="flex:1"></span>{legend}<span style="width:14px"></span>{add_btn}</div>
  {vrow("pi","Pi","".join(sq(i,o) for i,_,o,h in BUILTIN),0,"off",False,sub="Built in")}
  {vrow("aside","Aside","".join(sq(i,o) for i,_,o,h in ASIDE_TOOLS) + sq(I_BOOK),3,"always",True,True,"Your browser")}
  <div style="display:flex;gap:10px;flex-wrap:wrap;margin:4px 0 14px 102px">{"".join(tt(i,n,o,h) for i,n,o,h in ASIDE_TOOLS)}{tt(I_BOOK,"aside-web")}</div>
  {vrow("asidec","Aside Computer","".join(sq(i) for i,_ in COMP_TOOLS),0,"needed",True,sub="Your Mac's apps",hot=True)}
  {vrow("skills","Skills","".join(sq(I_BOOK) for _ in range(2)),1,"always",True,sub="~/.pi/agent")}
  {vrow("ext","Extensions",sq(I_SHIELD)+sq(I_HOOK),0,"always",True,sub="~/.pi/agent")}
</div></div>'''
b1 = shell("Agent config", v1, ctx_pill)

# ---------- V2: shelf of logos, contents below ----------
def shelf(kind, name, on, sel=False, dim=False):
    ring = "box-shadow:0 0 0 2px #1D1C1B,0 0 0 4px #ECE9E3;" if sel else ""
    dot = f'<span style="position:absolute;top:-3px;right:-3px;width:10px;height:10px;border-radius:50%;background:{"#8FCB9B" if on else "#3B3A37"};box-shadow:0 0 0 3px #1D1C1B"></span>'
    return f'''<div style="display:flex;flex-direction:column;align-items:center;gap:9px;width:96px;opacity:{0.45 if dim else 1}">
      <span style="position:relative;border-radius:16px;{ring}">{lt(kind,58,False)}{dot}</span>
      <span style="font-size:12.5px;{"font-weight:600" if sel else "color:#A19D95"}">{name}</span></div>'''
v2 = f'''<div class="wrap"><div style="max-width:1000px">
  <div style="display:flex;align-items:flex-start;gap:12px;margin:10px 0 0 6px">
    {shelf("pi","Pi",False)}{shelf("aside","Aside",True,True)}{shelf("asidec","Computer",True)}{shelf("skills","Skills",True)}{shelf("ext","Extensions",True)}
    <div style="display:flex;flex-direction:column;align-items:center;gap:9px;width:96px"><span style="width:58px;height:58px;border-radius:16px;box-shadow:inset 0 0 0 1.5px rgba(255,255,255,0.14);display:inline-flex;align-items:center;justify-content:center;color:#A19D95">{icon(PLUS,20,1.8)}</span><span style="font-size:12.5px;color:#807C75">Add</span></div>
  </div>
  <div style="margin-top:26px;padding:22px 24px;border-radius:14px;background:rgba(255,255,255,0.03)">
    <div style="display:flex;align-items:center;gap:14px">{lt("aside",40)}<div style="flex:1"><div style="font-size:16px;font-weight:600">Aside</div><div class="ds">Works in your signed-in browser</div></div>
      <div class="seg"><span class="on">{icon(I_PIN,12)}Every message</span><span>{icon(I_CLOCK,12)}When needed</span></div>{sw(True,"Aside")}</div>
    <div style="display:flex;gap:10px;flex-wrap:wrap;margin-top:22px">{"".join(tt(i,n,o,h) for i,n,o,h in ASIDE_TOOLS)}{tt(I_BOOK,"aside-web")}</div>
    <div style="display:flex;align-items:center;gap:22px;margin-top:22px;font-size:12px;color:#86827A">
      <span style="display:inline-flex;align-items:center;gap:7px">{mcp(12)}MCP server</span>
      <span style="display:inline-flex;align-items:center;gap:7px">{icon(I_TERM,12)}<span class="mono">aside mcp</span></span>
      <span style="display:inline-flex;align-items:center;gap:7px"><span style="width:6px;height:6px;border-radius:50%;background:#8FCB9B"></span>Connected</span>
      <span style="display:inline-flex;align-items:center;gap:7px">{weight(3,"")}About 1,900 tokens per message</span></div>
  </div>
</div></div>'''
b2 = shell("Agent config", v2, ctx_pill)

# ---------- V3: list and detail, tool tiles ----------
def lrow2(kind, name, sqs, on, sel=False):
    return f'''<div style="display:flex;align-items:center;gap:11px;height:54px;padding:0 10px;border-radius:10px;{"background:rgba(255,255,255,0.07);" if sel else ""}">
      {lt(kind,30)}<div style="flex:1;min-width:0"><div style="font-size:13px;{"font-weight:600" if sel else ""}">{name}</div><div style="display:flex;gap:3px;margin-top:4px">{sqs}</div></div>
      <span style="width:7px;height:7px;border-radius:50%;background:{"#ECE9E3" if on else "transparent"};box-shadow:{"none" if on else "inset 0 0 0 1px #5E5B55"}"></span></div>'''
mini_sq = lambda n, c="#5E5B55": "".join(f'<i style="width:6px;height:6px;border-radius:2px;background:{c}"></i>' for _ in range(n))
reach = lambda ic, t, on: f'<div style="display:flex;flex-direction:column;align-items:center;gap:7px;width:84px;opacity:{1 if on else 0.35}"><span style="width:40px;height:40px;border-radius:12px;display:inline-flex;align-items:center;justify-content:center;background:{"rgba(229,156,140,0.12)" if on else "#272624"};color:{"#E2A597" if on else "#A19D95"}">{icon(ic,17)}</span><span style="font-size:11.5px;color:#A19D95;text-align:center">{t}</span></div>'
v3 = f'''<div style="flex:1;display:flex;overflow:hidden">
  <div style="width:272px;flex:none;padding:6px 10px;border-right:1px solid rgba(255,255,255,0.06)">
    <div class="srch" style="margin-bottom:10px">{icon(SEARCH,13,2.4)}Find</div>
    {lrow2("pi","Pi",mini_sq(4),False)}
    {lrow2("aside","Aside",mini_sq(3,"#CFCBC4")+mini_sq(1),True)}
    {lrow2("asidec","Aside Computer",mini_sq(13,"#CFCBC4"),True,True)}
    {lrow2("skills","Skills",mini_sq(2,"#A9D3AE"),True)}
    {lrow2("ext","Extensions",mini_sq(2,"#E8C88A"),True)}
    <div style="display:flex;align-items:center;gap:11px;height:48px;padding:0 10px;color:#A19D95;font-size:13px"><span style="width:30px;height:30px;border-radius:8px;box-shadow:inset 0 0 0 1px rgba(255,255,255,0.14);display:inline-flex;align-items:center;justify-content:center">{icon(PLUS,13,2)}</span>Add</div>
  </div>
  <div style="flex:1;overflow:hidden;padding:22px 34px">
    <div style="display:flex;align-items:center;gap:16px">{lt("asidec",56)}<div style="flex:1"><div style="font-size:18px;font-weight:600">Aside Computer</div><div class="ds">Last resort for native Mac apps</div></div>
      <div class="seg"><span>{icon(I_PIN,12)}Every message</span><span class="on">{icon(I_CLOCK,12)}When needed</span></div>{sw(True,"Aside Computer")}</div>
    <div style="display:flex;gap:6px;margin-top:26px">{reach(I_FILES,"Reads",True)}{reach(I_MAC,"Controls apps",True)}{reach(I_EDIT,"Types",True)}{reach(I_GLOBE,"Web",False)}{reach(I_TERM,"Commands",False)}
      <div style="width:1px;background:rgba(255,255,255,0.07);margin:0 14px"></div>
      <div style="display:flex;flex-direction:column;align-items:center;gap:7px;width:110px"><span style="width:40px;height:40px;border-radius:12px;display:inline-flex;align-items:center;justify-content:center;background:#272624;color:#E8C88A">{icon(I_SHIELD,17)}</span><span style="font-size:11.5px;color:#A19D95;text-align:center">Asks first</span></div></div>
    <div style="display:flex;gap:10px;flex-wrap:wrap;margin-top:26px">{"".join(tt(i,n,True) for i,n in COMP_TOOLS[:12])}<div class="tt off" style="justify-content:center;align-items:center;color:#A19D95;font-size:12.5px">+1</div></div>
  </div></div>'''
b3 = shell("Agent config", v3, ctx_pill)

# ---------- V4: grouped table, icons for reach ----------
RE = {"read": I_FILES, "web": I_GLOBE, "write": I_EDIT, "cmd": I_TERM, "mac": I_MAC}
def gt_row(ic, name, desc, reach_keys, on):
    rc = "".join(f'<span title="{k}" style="color:{"#E2A597" if k in ("write","cmd","mac") else "#A19D95"};display:inline-flex">{icon(RE[k],13)}</span>' for k in reach_keys)
    return f'<div style="display:grid;grid-template-columns:22px 180px 1fr 90px 34px;align-items:center;gap:12px;height:38px;padding:0 10px 0 56px;font-size:13px"><span style="color:#807C75">{icon(ic,13)}</span><span class="mono" style="font-size:12.5px;color:{"#ECE9E3" if on else "#86827A"}">{name}</span><span style="color:#86827A;font-size:12.5px">{desc}</span><span style="display:flex;gap:8px">{rc}</span>{mini(on)}</div>'
def gt_head(kind, name, summary, ld, on, open_=True):
    chev = f'<span style="color:#6E6B65;transform:rotate({0 if open_ else -90}deg);display:inline-flex">{icon(CHEV,11,2.4)}</span>'
    return f'<div style="display:flex;align-items:center;gap:12px;height:52px;padding:0 10px;margin-top:10px">{chev}{lt(kind,28)}<span style="font-size:14px;font-weight:600">{name}</span><span class="ds">{summary}</span><span style="flex:1"></span>{load(ld)}{sw(on,name)}</div>'
v4 = f'''<div class="wrap"><div style="max-width:960px">
  <div style="display:flex;align-items:center;gap:12px;margin:6px 0 4px">
    <div class="seg"><span class="on">All</span><span>{icon(I_WRENCH,12)}Tools</span><span>{icon(I_BOOK,12)}Skills</span><span>{icon(I_HOOK,12)}Hooks</span></div>
    <div class="srch" style="width:240px">{icon(SEARCH,13,2.4)}Filter</div><span style="flex:1"></span>
    <span style="display:inline-flex;gap:12px;color:#86827A">{"".join(f'<span title="{t}">{icon(RE[k],13)}</span>' for k,t in [("read","Reads"),("web","Web"),("write","Writes"),("cmd","Commands"),("mac","Your Mac")])}</span></div>
  {gt_head("aside","Aside","4 tools · 1 skill","always",True)}
  {gt_row(I_GLOBE,"repl","Run scripts in your browser",["web"],True)}
  {gt_row(SEARCH,"memory_search","Search your browsing memory",["read"],True)}
  {gt_row(I_FILES,"browser_profiles","List browser profiles",["read"],True)}
  {gt_row(I_TERM,"exec","Run a shell command",["cmd"],False)}
  {gt_row(I_BOOK,"aside-web","How to search and browse",[],True)}
  {gt_head("asidec","Aside Computer","13 tools, all on","needed",True,False)}
  {gt_head("pi","Pi","4 tools, all off","off",False,False)}
  {gt_head("skills","Skills","agent-desktop","always",True,False)}
  {gt_head("ext","Extensions","asks before computer use · one-line tool rows","always",True,False)}
</div></div>'''
b4 = shell("Agent config", v4, ctx_pill)

# ---------- V5: context page, what each message carries ----------
def block(w, h, kind, name, tokens, bg, dim=False, small=False, tools=None):
    inner = f'{lt(kind, 22 if small else 30)}' if kind else ""
    if tools:
        inner += '<div style="display:flex;gap:6px;height:170px;align-items:stretch">' + "".join(f'<div style="flex:{t};border-radius:7px;background:rgba(255,255,255,0.05);padding:8px;display:flex;flex-direction:column;justify-content:flex-end;min-width:0"><span class="mono" style="font-size:11px;color:#CFCBC4;overflow:hidden;text-overflow:ellipsis;white-space:nowrap">{n}</span><span class="tok" style="font-size:10.5px">{t}</span></div>' for t, n in tools) + '</div>'
    return f'''<div style="width:{w}px;height:{h}px;border-radius:10px;background:{bg};padding:12px;box-sizing:border-box;display:flex;flex-direction:column;justify-content:space-between;opacity:{0.4 if dim else 1};flex:none">
      {inner}<div><div style="font-size:{11.5 if small else 13}px;font-weight:600">{name}</div><div class="tok" style="font-size:11.5px">{tokens}</div></div></div>'''
ctx_page_side = lambda sel: f'''<div style="width:200px;flex:none;padding:6px 10px">{"".join(f'<div style="display:flex;align-items:center;gap:10px;height:36px;padding:0 10px;border-radius:8px;font-size:13px;{"background:rgba(255,255,255,0.07);font-weight:600" if t==sel else "color:#A19D95"}">{icon(i,14)}{t}</div>' for i,t in [(I_DOC,"Instructions"),(I_WRENCH,"Capabilities"),(BRAIN,"Context")])}</div>'''
v5 = f'''<div style="flex:1;display:flex;overflow:hidden">{ctx_page_side("Context")}
  <div style="flex:1;overflow:hidden;padding:10px 30px 0 20px">
    <div style="display:flex;align-items:baseline;gap:12px"><span class="tok" style="font-size:30px;font-weight:600;color:#ECE9E3">2,027</span><span class="ds" style="font-size:13px">tokens ride along with every message</span></div>
    <div style="display:flex;gap:8px;margin-top:18px;height:300px">
      {block(560,300,"aside","Aside","1,900","#2A2926",tools=[(820,"repl"),(540,"exec"),(360,"memory_search"),(180,"browser_profiles")])}
      <div style="display:flex;flex-direction:column;gap:8px">{block(150,146,"skills","Skills","120","#26302A",small=True)}{block(150,146,"","System prompt","7","#2E2D2A",small=True)}</div>
      <div style="width:1px;background:rgba(255,255,255,0.08);margin:0 10px"></div>
      <div style="display:flex;flex-direction:column;gap:8px"><div class="lbl" style="height:14px">Waiting until needed</div>
        {block(170,136,"asidec","Aside Computer","2,600 when used","transparent;box-shadow:inset 0 0 0 1.5px rgba(255,255,255,0.12)")}
        <div class="lbl" style="height:14px;margin-top:4px">Off</div>
        {block(170,112,"pi","Pi tools","900 if on","transparent;box-shadow:inset 0 0 0 1px rgba(255,255,255,0.07)",dim=True,small=True)}</div>
    </div>
    <div class="hd" style="padding:0;margin-top:34px"><span class="t">This chat</span><span class="n">18,400 of 1,000,000</span></div>
    <div style="display:flex;height:14px;border-radius:7px;overflow:hidden;background:#272624;gap:2px;margin-top:4px"><span style="width:0.6%;background:#ECE9E3"></span><span style="width:1.2%;background:#A19D95"></span><span style="width:0.4%;background:#6E6B65"></span></div>
    <div style="display:flex;gap:18px;margin-top:10px;font-size:12px;color:#A19D95"><span style="display:inline-flex;align-items:center;gap:6px"><span style="width:8px;height:8px;border-radius:2px;background:#ECE9E3"></span>Setup <span class="tok">2,027</span></span><span style="display:inline-flex;align-items:center;gap:6px"><span style="width:8px;height:8px;border-radius:2px;background:#A19D95"></span>Messages <span class="tok">12,100</span></span><span style="display:inline-flex;align-items:center;gap:6px"><span style="width:8px;height:8px;border-radius:2px;background:#6E6B65"></span>Images <span class="tok">4,300</span></span><span style="margin-left:auto">Compacts automatically near the limit</span></div>
  </div></div>'''
b5 = shell("Agent config", v5)

# ---------- V6: context lanes ----------
def chip(kind, name, tokens, wt):
    return f'<div style="display:flex;align-items:center;gap:11px;height:52px;padding:0 12px;border-radius:12px;background:#272624;box-shadow:0 1px 0 rgba(255,255,255,0.04) inset">{lt(kind,28)}<div style="flex:1"><div style="font-size:13px;font-weight:500">{name}</div><div class="tok" style="font-size:11.5px">{tokens}</div></div>{weight(wt,"")}<span style="color:#5E5B55">{icon(I_DOTS,14)}</span></div>'
def lane(ic, title, total, chips, ghost=""):
    return f'''<div style="flex:1;display:flex;flex-direction:column;gap:8px;padding:14px;border-radius:14px;background:rgba(255,255,255,0.025);min-height:420px">
      <div style="display:flex;align-items:center;gap:8px;height:24px;padding:0 4px"><span style="color:#A19D95">{icon(ic,14)}</span><span style="font-size:13px;font-weight:600">{title}</span><span style="flex:1"></span><span class="tok">{total}</span></div>
      {chips}{ghost}</div>'''
drop = '<div style="height:52px;border-radius:12px;box-shadow:inset 0 0 0 1.5px rgba(255,255,255,0.1);border:0;display:flex;align-items:center;justify-content:center;font-size:12px;color:#6E6B65">Drop here</div>'
v6 = f'''<div style="flex:1;display:flex;overflow:hidden">{ctx_page_side("Context")}
  <div style="flex:1;overflow:hidden;padding:10px 30px 0 20px">
    <div style="display:flex;align-items:center;gap:14px"><div style="flex:1;display:flex;height:10px;border-radius:5px;overflow:hidden;background:#272624;gap:2px"><span style="width:94%;background:#A19D95"></span><span style="width:6%;background:#A9D3AE"></span></div><span class="tok" style="font-size:13px;color:#ECE9E3">2,027 per message</span></div>
    <div style="display:flex;gap:12px;margin-top:22px">
      {lane(I_PIN,"Every message","2,027",chip("aside","Aside","1,900",3)+chip("skills","Skills","120",1)+chip("ext","Extensions","0",0))}
      {lane(I_CLOCK,"When needed","2,600 when used",chip("asidec","Aside Computer","2,600",0),drop)}
      {lane(I_OFF,"Off","",f'<div style="opacity:0.5">{chip("pi","Pi tools","900",0)}</div>')}
    </div>
    <div class="ds" style="margin:14px 4px">Drag a source between lanes. Skills always cost a line each; their full text loads only when used.</div>
  </div></div>'''
b6 = shell("Agent config", v6)

files = {
 "Caps7Visual.dc.html": page("Capabilities · sources, visual", W, H, CSS, b1),
 "Caps8Shelf.dc.html": page("Capabilities · shelf of logos", W, H, CSS, b2),
 "Caps9Tiles.dc.html": page("Capabilities · list and detail with tiles", W, H, CSS, b3),
 "Caps10Grouped.dc.html": page("Capabilities · grouped table", W, H, CSS, b4),
 "Context1Blocks.dc.html": page("Context · what each message carries", W, H, CSS, b5),
 "Context2Lanes.dc.html": page("Context · lanes", W, H, CSS, b6),
}
for n, s in files.items():
    open(os.path.join(OUT, n), "w").write(s)
print("ok", list(files))
