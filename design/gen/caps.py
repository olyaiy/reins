import sys, os
sys.path.insert(0, os.path.dirname(__file__))
from common import *
OUT = sys.argv[1]
# Reuse the app shell, sidebar, switches and icons from the agent boards.
src = open(os.path.join(os.path.dirname(__file__), "agent.py")).read()
exec(src[src.index("W, H = 1440, 900"): src.index("# A1:")])

CSS += """
.srch{display:flex;align-items:center;gap:9px;height:34px;padding:0 10px;border-radius:8px;background:#272624;font-size:13px;color:#807C75}
.wrap{flex:1;overflow:hidden;padding:4px 28px 0 22px}
.col{max-width:760px}
.lbl{font-size:12px;font-weight:500;color:#807C75}
.srow{display:flex;align-items:center;gap:12px;min-height:58px;padding:0 10px;border-radius:10px}
.srow.open{background:rgba(255,255,255,0.035)}
.meta{display:flex;align-items:center;gap:10px;font-size:12px;color:#86827A;margin-top:2px}
.meta i{font-style:normal;display:inline-flex;align-items:center;gap:4px}
.ld{font-size:11.5px;color:#86827A;white-space:nowrap}
.ld.on{color:#CFCBC4}
.sub2{margin:0 0 6px 52px;padding-right:10px;border-left:1px solid rgba(255,255,255,0.07);padding-left:12px}
.irow{display:flex;align-items:center;gap:10px;height:34px;font-size:13px;color:#DAD6CF}
.irow .d{color:#807C75;font-size:12px}
.mini{position:relative;width:26px;height:16px;border-radius:999px;background:#3B3A37;flex:none}
.mini span{position:absolute;top:2px;left:2px;width:12px;height:12px;border-radius:50%;background:#A19D95}
.mini.on{background:#CFCBC4}.mini.on span{left:12px;background:#141413}
.risk{white-space:nowrap;display:inline-flex;align-items:center;gap:5px;height:20px;padding:0 7px;border-radius:5px;background:rgba(229,156,140,0.1);color:#E2A597;font-size:11px}
.atom{display:inline-flex;align-items:center;gap:6px;height:24px;padding:0 8px;border-radius:6px;background:rgba(255,255,255,0.05);font-size:12px;color:#CFCBC4}
.seg{display:inline-flex;padding:3px;border-radius:10px;background:#272624;gap:2px}
.seg span{display:inline-flex;align-items:center;gap:6px;height:26px;padding:0 11px;border-radius:7px;font-size:12.5px;color:#A19D95}
.seg span.on{background:#3B3A37;color:#FFFFFF}
.hd{display:flex;align-items:center;gap:10px;margin:22px 0 6px;padding:0 10px}
.hd .t{font-size:13px;font-weight:600}
.hd .n{font-size:12px;color:#807C75}
.btn{display:inline-flex;align-items:center;gap:6px;height:28px;padding:0 10px;border-radius:8px;background:#32312E;color:#DAD6CF;font-size:12.5px}
.ghost{display:inline-flex;align-items:center;gap:6px;height:28px;padding:0 10px;border-radius:8px;color:#A19D95;font-size:12.5px}
.trow{display:grid;grid-template-columns:22px 170px 1fr 150px 150px 34px;align-items:center;gap:12px;height:42px;padding:0 10px;border-radius:8px;font-size:13px}
.trow.h{height:30px;font-size:11.5px;color:#807C75}
.chipsrc{display:inline-flex;align-items:center;gap:6px;font-size:12px;color:#A19D95}
.tok{font-variant-numeric:tabular-nums;color:#86827A;font-size:12px}
"""
I_WRENCH = '<path d="M14.5 6.5a4 4 0 00-5.3 5.3L4 17l3 3 5.2-5.2a4 4 0 005.3-5.3l-2.4 2.4-2.6-.6-.6-2.6z"></path>'
I_BOOK = '<path d="M5 4.5h9a3 3 0 013 3v12H8a3 3 0 01-3-3z"></path><path d="M5 16.5a3 3 0 013-3h9"></path>'
I_HOOK = '<path d="M13 3.5L6 13h5l-1 7.5 7-9.5h-5z"></path>'
I_BOX = '<path d="M4 7.5L12 3.5l8 4v9l-8 4-8-4z"></path><path d="M4 7.5l8 4 8-4M12 11.5v9"></path>'
I_CUBE = '<path d="M12 3.5l7.5 4.2v8.6L12 20.5l-7.5-4.2V7.7z"></path><path d="M12 12l7.5-4.3M12 12v8.5M12 12L4.5 7.7"></path>'
I_MAC = '<rect x="3.5" y="4.5" width="17" height="12" rx="2"></rect><path d="M9 20h6M12 16.5V20"></path>'
I_SHIELD = '<path d="M12 3.5l7 2.5v5.5c0 4.4-3 7.8-7 9-4-1.2-7-4.6-7-9V6z"></path>'
I_LINK = '<path d="M10 14a4 4 0 005.7 0l3-3a4 4 0 00-5.7-5.7l-1 1"></path><path d="M14 10a4 4 0 00-5.7 0l-3 3a4 4 0 005.7 5.7l1-1"></path>'
I_EDIT = '<path d="M4 20h4L19 9l-4-4L4 16z"></path>'
I_DOTS = '<circle cx="6" cy="12" r="1"></circle><circle cx="12" cy="12" r="1"></circle><circle cx="18" cy="12" r="1"></circle>'

def mini(on): return f'<span class="mini{" on" if on else ""}" role="switch" aria-checked="{str(on).lower()}"><span></span></span>'
def tile(ic, live=False): return f'<span class="tile" style="width:32px;height:32px">{icon(ic,15)}</span>'
def counts(*parts):
    g = {"tool": I_WRENCH, "skill": I_BOOK, "hook": I_HOOK, "server": I_PLUG}
    return "".join(f'<i>{icon(g[k],11)}{n} {k if n == 1 else k + "s"}</i>' for k, n in parts)
def srow(ic, name, kind, cnt, load, on, open_=False, extra=""):
    lo = f'<span class="ld{" on" if load.startswith("Always") else ""}">{load}</span>' if load else ""
    chev = f'<span style="color:#807C75;transform:rotate({0 if open_ else -90}deg);display:inline-flex">{icon(CHEV,11,2.4)}</span>'
    return f'''<div class="srow{" open" if open_ else ""}">{chev}{tile(ic)}<div style="flex:1;min-width:0">
      <div style="display:flex;align-items:center;gap:8px"><span class="nm" style="font-weight:500">{name}</span>{extra}</div>
      <div class="meta"><span>{kind}</span>{cnt}</div></div>{lo}{sw(on, name)}</div>'''
def irow(ic, name, desc, on, tag=""):
    return f'<div class="irow"><span style="color:#807C75;display:inline-flex">{icon(ic,13)}</span><span class="mono" style="font-size:12.5px">{name}</span><span class="d">{desc}</span>{tag}<span style="flex:1"></span>{mini(on)}</div>'
def risk(t): return f'<span class="risk">{icon(I_TERM,10)}{t}</span>'
instructions = f'''<div class="hd" style="margin-top:6px"><span class="t">Instructions</span></div>
  <div class="srow" style="min-height:46px"><span style="color:#A19D95;display:inline-flex;width:11px"></span>{tile(I_DOC)}<div style="flex:1"><div class="lbl" style="font-weight:400">System prompt</div><div style="font-size:13.5px">You are a useful assistant.</div></div><span class="ghost">{icon(I_EDIT,12)}Edit</span></div>
  <div class="srow" style="min-height:46px"><span style="width:11px"></span>{tile(I_FILES)}<div style="flex:1"><div class="lbl" style="font-weight:400">Project files</div><div style="font-size:13.5px;color:#A19D95">AGENTS.md and CLAUDE.md in the working folder</div></div>{sw(False,"Project files")}</div>'''
budget = lambda t: f'<span style="display:inline-flex;align-items:center;gap:8px;font-size:12.5px;color:#A19D95">{icon(BRAIN,13)}Always in context <b style="color:#ECE9E3;font-weight:600" class="tok">{t}</b></span>'
add_btn = f'<span class="btn">{icon(PLUS,12,2.2)}Add</span>'

# ---------- C1: one list of sources ----------
aside_items = (irow(I_GLOBE,"repl","Run scripts in your browser",True)
  + irow(I_SEARCH if False else I_FILES,"memory_search","Search your browsing memory",True)
  + irow(I_FILES,"browser_profiles","List browser profiles",True)
  + irow(I_TERM,"exec","Run a shell command",False, risk("Runs commands")))
c1 = f'''<div class="wrap"><div class="col">{instructions}
  <div class="hd"><span class="t">Capabilities</span><span class="n">5 sources · 21 tools · 2 skills</span><span style="flex:1"></span>{add_btn}</div>
  {srow(I_CUBE,"Built-in tools","Comes with Pi",counts(("tool",4)),"",False)}
  {srow(I_GLOBE,"Aside","MCP server",counts(("tool",4)),"Always loaded · 1.9k",True,True)}
  <div class="sub2">{aside_items}</div>
  {srow(I_MAC,"Aside Computer","MCP server",counts(("tool",13)),"Loaded when needed",True,extra=f'<span class="atom" style="height:20px;font-size:11px">{icon(I_SHIELD,10)}Asks first</span>')}
  {srow(I_FOLDER,"Your skills","~/.pi/agent/skills",counts(("skill",2)),"Descriptions only · 120",True)}
  {srow(I_FOLDER,"Your extensions","~/.pi/agent/extensions",counts(("hook",2)),"",True)}
</div></div>'''
b1 = shell("Agent config", c1, budget("2.0k"))

# ---------- C2: bundles that hold mixed things ----------
def bundle(ic, name, kind, atoms, load, on, note="", open_=False, inner=""):
    at = "".join(f'<span class="atom">{icon(a,11)}{t}</span>' for a, t in atoms)
    lo = f'<span class="ld{" on" if load.startswith("Always") else ""}">{load}</span>' if load else ""
    return f'''<div class="srow{" open" if open_ else ""}" style="align-items:flex-start;padding-top:12px;padding-bottom:12px">{tile(ic)}
      <div style="flex:1;min-width:0"><div style="display:flex;align-items:center;gap:8px"><span class="nm" style="font-weight:500">{name}</span><span class="ds">{kind}</span></div>
      <div style="display:flex;flex-wrap:wrap;gap:6px;margin-top:8px">{at}</div>{note}{inner}</div>
      <div style="display:flex;align-items:center;gap:12px;padding-top:4px">{lo}{sw(on,name)}</div></div>'''
suggest = f'''<div style="display:flex;align-items:center;gap:12px;margin:14px 10px 4px;padding:12px 14px;border-radius:10px;box-shadow:inset 0 0 0 1px rgba(255,255,255,0.08)">
  <span style="color:#A19D95">{icon(I_LINK,15)}</span><div style="flex:1;font-size:13px">The <b style="font-weight:600">aside-web</b> skill and the <b style="font-weight:600">aside-computer-gate</b> hook both work with Aside.<div class="ds">Group them so they turn on and off together.</div></div>
  <span class="ghost">Not now</span><span class="btn" style="background:#ECE9E3;color:#141413">Group into Aside</span></div>'''
c2 = f'''<div class="wrap"><div class="col">
  <div class="hd" style="margin-top:6px"><span class="t">Capabilities</span><span class="n">Each one is something you installed or connected</span><span style="flex:1"></span>{add_btn}</div>
  {suggest}
  {bundle(I_CUBE,"Pi","Built in",[(I_DOC,"read"),(I_TERM,"bash"),(I_EDIT,"edit"),(I_NEW,"write")],"",False)}
  {bundle(I_GLOBE,"Aside","2 MCP servers from one app",[(I_PLUG,"aside · 4 tools"),(I_PLUG,"aside-computer · 13 tools")],"Always loaded · 1.9k",True,
     note='<div class="ds" style="margin-top:8px">Browse with your signed-in browser and, after asking, control Mac apps.</div>')}
  {bundle(I_BOX,"plan-mode","Package · npm · update available",[(I_HOOK,"/plan command"),(I_BOOK,"planning")],"",False)}
  {bundle(I_FOLDER,"Loose files","~/.pi/agent",[(I_BOOK,"aside-web"),(I_HOOK,"aside-computer-gate"),(I_BOOK,"agent-desktop"),(I_HOOK,"one-line tool rows")],"Descriptions only · 120",True)}
</div></div>'''
b2 = shell("Agent config", c2, budget("2.0k"))

# ---------- C3: list and detail ----------
def lrow(ic, name, sub, on, sel=False):
    dot = f'<span style="width:6px;height:6px;border-radius:50%;background:{"#ECE9E3" if on else "transparent"};box-shadow:{"none" if on else "inset 0 0 0 1px #5E5B55"}"></span>'
    return f'<div style="display:flex;align-items:center;gap:10px;height:46px;padding:0 10px;border-radius:8px;{"background:rgba(255,255,255,0.07);" if sel else ""}"><span style="color:{"#ECE9E3" if sel else "#A19D95"}">{icon(ic,15)}</span><div style="flex:1;min-width:0"><div style="font-size:13px;{"font-weight:600" if sel else ""}">{name}</div><div style="font-size:11.5px;color:#807C75">{sub}</div></div>{dot}</div>'
tools13 = ["screenshot","click","type_text","press_key","scroll","drag","open_app","list_apps","list_windows","read_clipboard","write_clipboard","find_element","zoom"]
trows = "".join(irow(I_MAC if t not in ("read_clipboard","write_clipboard") else I_FILES, t, "", True) for t in tools13[:8])
c3 = f'''<div style="flex:1;display:flex;overflow:hidden">
  <div style="width:268px;flex:none;padding:6px 10px;border-right:1px solid rgba(255,255,255,0.06)">
    <div class="srch" style="margin-bottom:10px">{icon(SEARCH,13,2.4)}Find a tool or skill</div>
    {lrow(I_DOC,"Instructions","System prompt, project files",True)}
    <div style="height:1px;background:rgba(255,255,255,0.06);margin:8px 10px"></div>
    {lrow(I_CUBE,"Built-in tools","4 tools",False)}
    {lrow(I_GLOBE,"Aside","MCP · 4 tools",True)}
    {lrow(I_MAC,"Aside Computer","MCP · 13 tools",True,True)}
    {lrow(I_FOLDER,"Your skills","2 skills",True)}
    {lrow(I_FOLDER,"Your extensions","2 hooks",True)}
    <div style="display:flex;align-items:center;gap:8px;height:40px;padding:0 10px;color:#A19D95;font-size:13px">{icon(PLUS,13,2)}Add a source</div>
  </div>
  <div style="flex:1;overflow:hidden;padding:18px 34px">
    <div style="display:flex;align-items:center;gap:14px"><span class="tile" style="width:44px;height:44px;border-radius:11px">{icon(I_MAC,20)}</span>
      <div style="flex:1"><div style="font-size:17px;font-weight:600">Aside Computer</div><div class="ds">Controls native Mac apps. Use only when nothing else works.</div></div>{sw(True,"Aside Computer")}</div>
    <div style="display:flex;gap:28px;margin-top:20px;font-size:12.5px">
      <div><div class="lbl">Runs</div><div class="mono" style="margin-top:4px;font-size:12px">aside mcp --computer-use</div></div>
      <div><div class="lbl">Status</div><div style="margin-top:4px;display:flex;align-items:center;gap:6px"><span style="width:6px;height:6px;border-radius:50%;background:#8FCB9B"></span>Connected</div></div>
      <div><div class="lbl">Loading</div><div class="seg" style="margin-top:4px"><span>Always</span><span class="on">When needed</span></div></div>
    </div>
    <div style="display:flex;align-items:center;gap:10px;margin-top:22px;padding:11px 14px;border-radius:10px;background:rgba(255,255,255,0.035);font-size:13px">{icon(I_SHIELD,14)}<span style="flex:1">Guarded by <b style="font-weight:600">aside-computer-gate</b>: Pi asks before the first call in each chat.</span><span class="ghost" style="height:24px">Open</span></div>
    <div class="hd" style="padding:0;margin-top:22px"><span class="t">Tools</span><span class="n">13 on</span><span style="flex:1"></span><span class="ghost" style="height:24px">Turn all off</span></div>
    {trows}<div class="irow" style="color:#807C75">and 5 more</div>
    <div style="display:flex;gap:8px;margin-top:16px"><span class="btn">{icon('<path d="M4 12a8 8 0 0114-5.3M20 12a8 8 0 01-14 5.3M18 3v4h-4M6 21v-4h4"></path>',12)}Restart</span><span class="ghost" style="color:#E2A597">Remove</span></div>
  </div></div>'''
b3 = shell("Agent config", c3, budget("2.0k"))

# ---------- F1: flat list, filtered by type ----------
def trow(ic, name, desc, srcic, srcname, effect, load, on):
    return f'<div class="trow"><span style="color:#807C75">{icon(ic,14)}</span><span class="mono" style="font-size:12.5px">{name}</span><span style="color:#A19D95;font-size:12.5px;overflow:hidden;white-space:nowrap;text-overflow:ellipsis">{desc}</span><span class="chipsrc">{icon(srcic,12)}{srcname}</span><span>{effect}</span>{mini(on)}</div>'
EFF = lambda t, hot=False: f'<span class="risk" style="{"" if hot else "background:rgba(255,255,255,0.05);color:#A19D95"}">{t}</span>'
flat = (trow(I_DOC,"read","Open files in the working folder",I_CUBE,"Built in",EFF("Reads"),"",False)
  + trow(I_EDIT,"edit","Change files in place",I_CUBE,"Built in",EFF("Writes files",True),"",False)
  + trow(I_NEW,"write","Create new files",I_CUBE,"Built in",EFF("Writes files",True),"",False)
  + trow(I_TERM,"bash","Run shell commands",I_CUBE,"Built in",EFF("Runs commands",True),"",False)
  + trow(I_GLOBE,"repl","Run scripts in your browser",I_GLOBE,"Aside",EFF("Uses the web"),"",True)
  + trow(I_FILES,"memory_search","Search your browsing memory",I_GLOBE,"Aside",EFF("Reads"),"",True)
  + trow(I_FILES,"browser_profiles","List browser profiles",I_GLOBE,"Aside",EFF("Reads"),"",True)
  + trow(I_TERM,"exec","Run a shell command",I_GLOBE,"Aside",EFF("Runs commands",True),"",False)
  + trow(I_MAC,"screenshot","Capture a window",I_MAC,"Aside Computer",EFF("Controls your Mac",True),"",True)
  + trow(I_MAC,"click","Click in an app",I_MAC,"Aside Computer",EFF("Controls your Mac",True),"",True)
  + trow(I_MAC,"type_text","Type into an app",I_MAC,"Aside Computer",EFF("Controls your Mac",True),"",True))
f1 = f'''<div class="wrap"><div style="max-width:980px">
  <div style="display:flex;align-items:center;gap:12px;margin:6px 0 14px">
    <div class="seg"><span>All</span><span class="on">{icon(I_WRENCH,12)}Tools <b style="font-weight:500;color:#A19D95">21</b></span><span>{icon(I_BOOK,12)}Skills <b style="font-weight:500;color:#807C75">2</b></span><span>{icon(I_HOOK,12)}Hooks <b style="font-weight:500;color:#807C75">2</b></span></div>
    <div class="seg"><span class="on">Flat</span><span>By source</span></div>
    <div class="srch" style="flex:1;max-width:300px;margin-left:auto">{icon(SEARCH,13,2.4)}Filter 21 tools</div>
  </div>
  <div class="trow h"><span></span><span>Tool</span><span>What it does</span><span>From</span><span>Can</span><span></span></div>
  {flat}
  <div class="trow" style="color:#807C75;font-size:12.5px"><span></span><span style="grid-column:2/5">and 10 more from Aside Computer</span></div>
</div></div>'''
b4 = shell("Agent config", f1, budget("2.0k"))

# ---------- F2: grouped by what it can touch ----------
def tchip(name, on, sub=""):
    return f'<span style="display:inline-flex;align-items:center;gap:8px;height:30px;padding:0 6px 0 11px;border-radius:8px;background:{"#2E2D2A" if on else "transparent"};box-shadow:inset 0 0 0 1px {"rgba(255,255,255,0.1)" if on else "rgba(255,255,255,0.07)"};font-size:12.5px;color:{"#ECE9E3" if on else "#86827A"}"><span class="mono">{name}</span>{f"<span style=color:#807C75>{sub}</span>" if sub else ""}{mini(on)}</span>'
def tier(ic, title, line, chips, hot=False):
    return f'''<div style="display:flex;gap:16px;padding:16px 10px;border-top:1px solid rgba(255,255,255,0.06)">
      <span style="width:32px;height:32px;border-radius:8px;display:inline-flex;align-items:center;justify-content:center;flex:none;background:{"rgba(229,156,140,0.1)" if hot else "#272624"};color:{"#E2A597" if hot else "#CFCBC4"}">{icon(ic,15)}</span>
      <div style="flex:1"><div style="display:flex;align-items:baseline;gap:10px"><span style="font-size:13.5px;font-weight:600">{title}</span><span class="ds">{line}</span></div>
      <div style="display:flex;flex-wrap:wrap;gap:8px;margin-top:10px">{chips}</div></div></div>'''
f2 = f'''<div class="wrap"><div class="col" style="max-width:820px">
  <div style="display:flex;align-items:center;gap:12px;margin:6px 0 14px"><div class="seg"><span>By source</span><span class="on">By what it can touch</span><span>Flat</span></div><span style="flex:1"></span>{add_btn}</div>
  {tier(I_BOOK,"Knows how to","Text it reads when a task calls for it. Can't act on its own.", tchip("aside-web",True)+tchip("agent-desktop",True))}
  {tier(I_FILES,"Reads","Looks, doesn't change anything.", tchip("read",False,"Pi")+tchip("memory_search",True,"Aside")+tchip("browser_profiles",True,"Aside"))}
  {tier(I_GLOBE,"Uses the web","Visits pages in your signed-in browser.", tchip("repl",True,"Aside"))}
  {tier(I_EDIT,"Changes files","Edits and creates files in the working folder.", tchip("edit",False,"Pi")+tchip("write",False,"Pi"),True)}
  {tier(I_TERM,"Runs commands","Anything your user account can do.", tchip("bash",False,"Pi")+tchip("exec",False,"Aside"),True)}
  {tier(I_MAC,"Controls your Mac","Clicks and types in other apps. Asks first.", tchip("13 tools",True,"Aside Computer"),True)}
  {tier(I_HOOK,"Changes how Pi works","Hooks that run on every turn.", tchip("asks before computer use",True)+tchip("one-line tool rows",True))}
</div></div>'''
b5 = shell("Agent config", f2, budget("2.0k"))

# ---------- F3: the context it costs ----------
segs = [("System prompt",7,"#ECE9E3"),("Aside tools",1900,"#A19D95"),("Skill descriptions",120,"#6E6B65"),("Hooks",0,"#5E5B55")]
total = sum(s[1] for s in segs)
bar = "".join(f'<span style="width:{max(0.8, s[1]/total*100):.1f}%;background:{s[2]};height:100%"></span>' for s in segs if s[1])
def crow(ic, name, src, tokens, on, mode):
    w = min(100, tokens / 19)
    return f'''<div style="display:grid;grid-template-columns:22px 200px 140px 1fr 70px 120px 34px;align-items:center;gap:12px;height:42px;padding:0 10px;font-size:13px">
      <span style="color:#807C75">{icon(ic,14)}</span><span class="mono" style="font-size:12.5px">{name}</span><span class="chipsrc">{src}</span>
      <span style="height:6px;border-radius:3px;background:#272624;overflow:hidden"><span style="display:block;height:100%;width:{w}%;background:{"#A19D95" if on else "#3B3A37"}"></span></span>
      <span class="tok" style="text-align:right">{tokens if tokens else "0"}</span><span class="ld">{mode}</span>{mini(on)}</div>'''
f3 = f'''<div class="wrap"><div style="max-width:980px">
  <div style="margin:6px 10px 0"><div style="display:flex;align-items:baseline;gap:10px"><span style="font-size:26px;font-weight:600" class="tok">2,027</span><span class="ds">tokens go into every message before you type</span></div>
  <div style="display:flex;height:12px;border-radius:6px;overflow:hidden;background:#272624;margin-top:12px;gap:2px">{bar}</div>
  <div style="display:flex;gap:18px;margin-top:10px;font-size:12px;color:#A19D95">{"".join(f'<span style="display:inline-flex;align-items:center;gap:6px"><span style="width:8px;height:8px;border-radius:2px;background:{c}"></span>{n} <span class=tok>{t}</span></span>' for n,t,c in segs)}</div></div>
  <div class="hd" style="margin-top:28px"><span class="t">Heaviest first</span><span class="n">Switch something to "when needed" to take it out of every message</span></div>
  {crow(I_GLOBE,"repl","Aside",820,True,"Always")}
  {crow(I_TERM,"exec","Aside",540,True,"Always")}
  {crow(I_FILES,"memory_search","Aside",360,True,"Always")}
  {crow(I_FILES,"browser_profiles","Aside",180,True,"Always")}
  {crow(I_BOOK,"aside-web","Your skills",70,True,"Description")}
  {crow(I_BOOK,"agent-desktop","Your skills",50,True,"Description")}
  {crow(I_MAC,"13 tools","Aside Computer",0,True,"When needed")}
  {crow(I_TERM,"bash","Built in",0,False,"Off")}
</div></div>'''
b6 = shell("Agent config", f3, budget("2.0k"))

files = {
 "Caps1Sources.dc.html": page("Capabilities · one list of sources", W, H, CSS, b1),
 "Caps2Bundles.dc.html": page("Capabilities · bundles", W, H, CSS, b2),
 "Caps3Detail.dc.html": page("Capabilities · list and detail", W, H, CSS, b3),
 "Caps4Flat.dc.html": page("Capabilities · flat, by type", W, H, CSS, b4),
 "Caps5Reach.dc.html": page("Capabilities · by what it can touch", W, H, CSS, b5),
 "Caps6Budget.dc.html": page("Capabilities · context cost", W, H, CSS, b6),
}
for n, s in files.items():
    open(os.path.join(OUT, n), "w").write(s)
print("ok", list(files))
