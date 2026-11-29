import sys, os
sys.path.insert(0, os.path.dirname(__file__))
_c2 = open(os.path.join(os.path.dirname(__file__), "caps2.py")).read()
exec(_c2.split("# ---------- V1")[0])

CSS += """
.pane{width:540px;flex:none;margin:0 8px 8px 0;border-radius:12px;background:#232220;display:flex;flex-direction:column;overflow:hidden}
.ph{display:flex;align-items:center;gap:14px;padding:18px 18px 0 20px}
.pb{flex:1;overflow:hidden;padding:0 20px}
.fact{display:flex;flex-direction:column;gap:5px;font-size:12.5px}
.fact .lbl{display:flex;align-items:center;gap:5px}
.prow{display:flex;align-items:center;gap:11px;height:40px;font-size:13px}
.prow .d{color:#86827A;font-size:12px;overflow:hidden;white-space:nowrap;text-overflow:ellipsis}
.x{width:28px;height:28px;border-radius:8px;display:inline-flex;align-items:center;justify-content:center;color:#A19D95}
.tri{display:inline-flex;padding:2px;border-radius:8px;background:#2C2B28;gap:1px}
.tri span{width:30px;height:24px;border-radius:6px;display:inline-flex;align-items:center;justify-content:center;color:#807C75}
.tri span.on{background:#45433F;color:#FFFFFF}
.tab{display:inline-flex;align-items:center;gap:6px;height:30px;padding:0 2px;margin-right:18px;font-size:13px;color:#86827A;box-shadow:inset 0 -2px 0 transparent}
.tab.on{color:#ECE9E3;box-shadow:inset 0 -2px 0 #ECE9E3}
.foot{display:flex;align-items:center;gap:8px;padding:14px 20px;border-top:1px solid rgba(255,255,255,0.05)}
"""
GEAR = '<path d="M4 7h10M18 7h2M4 17h4M12 17h8"></path><circle cx="16" cy="7" r="2"></circle><circle cx="10" cy="17" r="2"></circle>'
I_X = '<path d="M6 6l12 12M18 6L6 18"></path>'
I_RESTART = '<path d="M4 12a8 8 0 0114-5.3M20 12a8 8 0 01-14 5.3M18 3v4h-4M6 21v-4h4"></path>'
I_EXT = '<path d="M14 4h6v6M20 4l-9 9M18 14v4a2 2 0 01-2 2H6a2 2 0 01-2-2V8a2 2 0 012-2h4"></path>'

SOURCES = [
 ("pi", "Pi", "Built in", 4, "tool", 0, "off", False, False),
 ("aside", "Aside", "MCP server", 4, "tool", 3, "always", True, False),
 ("asidec", "Aside Computer", "MCP server", 13, "tool", 0, "needed", True, True),
 ("skills", "Skills", "~/.pi/agent/skills", 2, "skill", 1, "always", True, False),
 ("ext", "Extensions", "~/.pi/agent/extensions", 2, "hook", 0, "always", True, False),
]
GLY = {"tool": I_WRENCH, "skill": I_BOOK, "hook": I_HOOK}
def lrow3(s, sel):
    kind, name, sub, n, unit, wt, ld, on, hot = s
    unit_s = unit if n == 1 else unit + "s"
    kind_ic = mcp(10) if "MCP" in sub else (icon(I_FOLDER,10) if sub.startswith("~") else icon(I_CUBE,10))
    dot = '<span title="Can change things" style="width:6px;height:6px;border-radius:50%;background:#E59C8C"></span>' if hot else ""
    return f'''<div class="srow{" open" if sel else ""}" style="min-height:60px;{"background:rgba(255,255,255,0.06)" if sel else ""}">{lt(kind,32)}
      <div style="flex:1;min-width:0"><div style="display:flex;align-items:center;gap:7px"><span class="nm" style="font-weight:500">{name}</span>{dot}</div>
      <div class="meta"><i>{kind_ic}{sub}</i><i>{icon(GLY[unit],11)}{n} {unit_s}</i></div></div>
      {weight(wt,"")}{load(ld)}{sw(on,name)}</div>'''
def listcol(sel, narrow=True):
    rows = "".join(lrow3(s, s[1] == sel) for s in SOURCES)
    return f'''<div style="flex:1;min-width:0;overflow:hidden;padding:4px 18px 0 22px">
      <div class="hd" style="margin-top:6px"><span class="t">Instructions</span></div>
      <div class="srow" style="min-height:48px"><span class="tile" style="width:32px;height:32px">{icon(I_DOC,15)}</span><div style="flex:1;min-width:0"><div class="lbl" style="font-weight:400">System prompt</div><div style="font-size:13.5px">You are a useful assistant.</div></div><span class="ghost">{icon(I_EDIT,12)}Edit</span></div>
      <div class="hd"><span class="t">Capabilities</span><span style="flex:1"></span>{add_btn}</div>
      {rows}</div>'''
def pane_head(kind, name, desc, on=True):
    return f'''<div class="ph">{lt(kind,44)}<div style="flex:1;min-width:0"><div style="font-size:16px;font-weight:600">{name}</div><div class="ds">{desc}</div></div>{sw(on,name)}<span class="x">{icon(I_X,13,2)}</span></div>'''
def facts(items):
    return '<div style="display:flex;flex-direction:column;margin:16px 0 4px">' + "".join(f'<div style="display:flex;align-items:center;min-height:36px;font-size:12.5px"><span class="lbl" style="display:flex;align-items:center;gap:7px;width:120px;flex:none">{l}</span><span style="flex:1;min-width:0">{v}</span></div>' for l, v in items) + '</div>'
seg_load = lambda sel: f'<div class="seg" style="padding:2px"><span class="{"on" if sel=="always" else ""}" style="height:24px">{icon(I_PIN,11)}Always</span><span class="{"on" if sel=="needed" else ""}" style="height:24px">{icon(I_CLOCK,11)}When needed</span></div>'
def prow(ic, name, desc, reach_ic, on, hot=False):
    r = f'<span style="color:{"#E2A597" if hot else "#807C75"};display:inline-flex" title="what it can touch">{icon(reach_ic,12)}</span>' if reach_ic else '<span style="width:12px"></span>'
    return f'<div class="prow"><span style="color:#807C75;display:inline-flex">{icon(ic,13)}</span><span class="mono" style="font-size:12.5px;width:132px;flex:none;color:{"#ECE9E3" if on else "#86827A"}">{name}</span><span class="d" style="flex:1">{desc}</span>{r}{mini(on)}</div>'
def section(title, right=""):
    return f'<div style="display:flex;align-items:center;gap:10px;margin:20px 0 4px"><span style="font-size:13px;font-weight:600">{title}</span><span style="flex:1"></span>{right}</div>'
def foot(*btns): return '<div class="foot">' + "".join(btns) + '</div>'
restart = f'<span class="btn">{icon(I_RESTART,12)}Restart</span>'
remove = '<span class="ghost" style="color:#E2A597">Remove</span>'
def board(sel, pane):
    return shell("Agent config", f'<div style="flex:1;display:flex;overflow:hidden">{listcol(sel)}<div class="pane">{pane}</div></div>', ctx_pill)

COMP = [(I_MAC,"screenshot","See a window",I_FILES),(I_MAC,"click","Click a button or control",I_MAC),(I_EDIT,"type_text","Type into the focused field",I_MAC),(I_MAC,"press_key","Press a key or shortcut",I_MAC),(I_MAC,"scroll","Scroll inside a window",I_MAC),(I_MAC,"drag","Drag from one point to another",I_MAC),(I_MAC,"open_app","Open or bring an app forward",I_MAC),(I_FILES,"list_apps","See which apps are running",I_FILES),(I_FILES,"list_windows","See an app's windows",I_FILES)]

# ---------- P1: the tools, as a list ----------
p1 = pane_head("asidec","Aside Computer","Native Mac apps, when nothing else works") + f'''<div class="pb">
  {facts([(f'{icon(I_TERM,11)}Runs', '<span class="mono" style="font-size:12px">aside mcp --computer-use</span>'), (f'{icon(I_LINK,11)}Status', '<span style="display:inline-flex;align-items:center;gap:6px"><span style="width:6px;height:6px;border-radius:50%;background:#8FCB9B"></span>Connected</span>'), (f'{icon(BRAIN,11)}Loading', seg_load("needed"))])}
  <div style="display:flex;align-items:center;gap:10px;margin-top:16px;padding:10px 12px;border-radius:10px;background:rgba(255,255,255,0.035);font-size:12.5px">{lt("ext",22)}<span style="flex:1">Pi asks you before its first use in each chat</span><span class="ghost" style="height:24px">Edit</span></div>
  {section("Tools", '<span class="ds">13 on</span><span class="ghost" style="height:24px">Turn all off</span>')}
  {"".join(prow(i,n,d,r,True,r==I_MAC) for i,n,d,r in COMP)}
  <div class="prow" style="color:#807C75;font-size:12.5px">and 4 more</div></div>''' + foot(restart, remove)
b1 = board("Aside Computer", p1)

# ---------- P2: Pi's tools with Off / Ask / Allow ----------
def tri(sel):
    opts = [(I_OFF,"off"),(I_SHIELD,"ask"),(CHECK,"allow")]
    return '<span class="tri">' + "".join(f'<span class="{"on" if k==sel else ""}" title="{k}">{icon(ic,12)}</span>' for ic,k in opts) + '</span>'
HOTDOT = '<span style="width:6px;height:6px;border-radius:50%;background:#E59C8C;margin-right:6px"></span>'
def prow_tri(ic, name, desc, sel, hot):
    return f'<div class="prow" style="height:48px"><span style="color:#807C75;display:inline-flex">{icon(ic,14)}</span><div style="flex:1;min-width:0"><div class="mono" style="font-size:12.5px">{name}</div><div class="d">{desc}</div></div>{HOTDOT if hot else ""}{tri(sel)}</div>'
p2 = pane_head("pi","Pi","The tools that come with Pi", False) + f'''<div class="pb">
  <div style="display:flex;align-items:center;gap:14px;margin-top:18px;font-size:12px;color:#86827A">
    <span style="display:inline-flex;align-items:center;gap:6px">{icon(I_OFF,12)}Off</span><span style="display:inline-flex;align-items:center;gap:6px">{icon(I_SHIELD,12)}Ask each time</span><span style="display:inline-flex;align-items:center;gap:6px">{icon(CHECK,12)}Allow</span></div>
  {section("Tools")}
  {prow_tri(I_DOC,"read","Open files in the working folder","allow",False)}
  {prow_tri(I_EDIT,"edit","Change files in place","ask",True)}
  {prow_tri(I_NEW,"write","Create new files","ask",True)}
  {prow_tri(I_TERM,"bash","Run shell commands as you","off",True)}
  {section("Working folder")}
  <div style="display:flex;align-items:center;gap:10px;height:40px;font-size:13px">{icon(I_FOLDER,14)}<span class="mono" style="font-size:12.5px">~/Projects</span><span style="flex:1"></span><span class="ghost" style="height:24px">Change</span></div></div>''' + foot('<span class="ds">Pi always shows a diff before an edit lands.</span>')
b2 = board("Pi", p2)

# ---------- P3: a tool opened in place ----------
exec_open = f'''<div style="margin:2px -10px 6px;padding:12px 10px 14px;border-radius:10px;background:rgba(255,255,255,0.04)">
  {prow(I_TERM,"exec","Run a shell command",I_TERM,False,True)}
  <div style="font-size:12.5px;line-height:1.55;color:#CFCBC4;margin:4px 0 12px 24px">Runs a command in your login shell and returns its output. Anything your user account can do, it can do.</div>
  <div style="margin-left:24px;display:flex;flex-direction:column;gap:6px">
    <div class="lbl">Takes</div>
    <div class="mono" style="font-size:12px;color:#CFCBC4"><span style="color:#ECE9E3">command</span> <span style="color:#807C75">text</span></div>
    <div class="mono" style="font-size:12px;color:#CFCBC4"><span style="color:#ECE9E3">timeout</span> <span style="color:#807C75">seconds, optional</span></div>
  </div>
  <div style="display:flex;align-items:center;gap:18px;margin:14px 0 0 24px;font-size:12px;color:#A19D95">
    <span style="display:inline-flex;align-items:center;gap:7px">{weight(2,"")}Medium cost</span>
    <span style="display:inline-flex;align-items:center;gap:8px">{mini(True)}Ask before each use</span></div>
</div>'''
p3 = pane_head("aside","Aside","Works in your signed-in browser") + f'''<div class="pb">
  {facts([(f'{icon(I_TERM,11)}Runs','<span class="mono" style="font-size:12px">aside mcp</span>'),(f'{icon(I_LINK,11)}Status','<span style="display:inline-flex;align-items:center;gap:6px"><span style="width:6px;height:6px;border-radius:50%;background:#8FCB9B"></span>Connected</span>'),(f'{icon(BRAIN,11)}Loading',seg_load("always"))])}
  {section("Tools", '<span class="ds">3 of 4 on</span>')}
  {prow(I_GLOBE,"repl","Run scripts in your browser",I_GLOBE,True)}
  {prow(SEARCH,"memory_search","Search your browsing memory",I_FILES,True)}
  {prow(I_FILES,"browser_profiles","List browser profiles",I_FILES,True)}
  {exec_open}
  {section("Comes with")}
  <div class="prow">{lt("skills",22)}<span class="mono" style="font-size:12.5px">aside-web</span><span class="d" style="flex:1">How to search and browse with Aside</span>{mini(True)}</div></div>''' + foot(restart, remove)
b3 = board("Aside", p3)

# ---------- P4: skills ----------
def skill(name, desc, triggers, src, on=True):
    tr = "".join(f'<span style="display:inline-flex;align-items:center;height:22px;padding:0 8px;border-radius:6px;background:rgba(255,255,255,0.05);font-size:11.5px;color:#A19D95">{t}</span>' for t in triggers)
    return f'''<div style="display:flex;gap:12px;padding:14px 0;border-top:1px solid rgba(255,255,255,0.05)">
      <span style="color:#A9D3AE;margin-top:2px">{icon(I_BOOK,15)}</span>
      <div style="flex:1;min-width:0"><div style="display:flex;align-items:center;gap:8px"><span class="mono" style="font-size:13px">{name}</span>{src}</div>
      <div style="font-size:12.5px;color:#A19D95;margin-top:4px;line-height:1.5">{desc}</div>
      <div style="display:flex;gap:6px;flex-wrap:wrap;margin-top:9px">{tr}</div></div>
      <div style="display:flex;flex-direction:column;align-items:flex-end;gap:10px">{mini(on)}<span class="x" style="width:22px;height:22px">{icon(I_EXT,12)}</span></div></div>'''
works = lambda k, t: f'<span style="display:inline-flex;align-items:center;gap:5px;font-size:11.5px;color:#86827A">{lt(k,14,False)}{t}</span>'
p4 = pane_head("skills","Skills","Instructions Pi reads when a task calls for one") + f'''<div class="pb">
  {facts([(f'{icon(I_FOLDER,11)}Folder','<span class="mono" style="font-size:12px">~/.pi/agent/skills</span>'),(f'{icon(BRAIN,11)}In every message','<span>Name and one line each</span>')])}
  <div style="height:14px"></div>
  {skill("aside-web","Web search, browsing and browser automation through your signed-in browser.",["search the web","look up","check this URL","browse"],works("aside","needs Aside"))}
  {skill("agent-desktop","Operate desktop apps through the accessibility tree.",["click in an app","fill a form","desktop"],"")}
  <div style="display:flex;align-items:center;gap:8px;height:44px;color:#A19D95;font-size:13px;border-top:1px solid rgba(255,255,255,0.05)">{icon(PLUS,13,2)}Add a skill folder</div></div>''' + foot('<span class="btn">' + icon(I_FOLDER,12) + 'Show in Finder</span>')
b4 = board("Skills", p4)

# ---------- P5: tabs with recent activity ----------
def act(time, tool, chat, ms, ok=True):
    return f'''<div class="prow" style="height:42px"><span class="tok" style="width:46px;flex:none">{time}</span>
      <span style="width:8px;height:8px;border-radius:50%;background:{"#8FCB9B" if ok else "#E59C8C"};flex:none"></span>
      <span class="mono" style="font-size:12.5px;width:120px;flex:none">{tool}</span><span class="d" style="flex:1">{chat}</span><span class="tok">{ms}</span></div>'''
bars = "".join(f'<span style="flex:1;height:{h}px;border-radius:2px;background:{"#CFCBC4" if i==13 else "#45433F"};align-self:flex-end"></span>' for i,h in enumerate([4,10,6,0,14,22,8,4,0,12,30,18,9,26]))
p5 = pane_head("aside","Aside","Works in your signed-in browser") + f'''<div class="pb">
  <div style="margin-top:16px;border-bottom:1px solid rgba(255,255,255,0.05)"><span class="tab">{icon(I_WRENCH,12)}Tools</span><span class="tab on">{icon(I_CLOCK,12)}Activity</span><span class="tab">{icon(GEAR,12)}Setup</span></div>
  <div style="display:flex;align-items:flex-end;gap:3px;height:44px;margin-top:20px">{bars}</div>
  <div style="display:flex;justify-content:space-between;font-size:11px;color:#807C75;margin-top:6px"><span>2 weeks ago</span><span>Today</span></div>
  {section("Recent calls")}
  {act("14:02","repl","Plan a 3-day trip to Tofino","1.2 s")}
  {act("14:01","memory_search","Plan a 3-day trip to Tofino","0.4 s")}
  {act("11:37","repl","Compare SQLite WAL and journal modes","2.8 s")}
  {act("11:36","repl","Compare SQLite WAL and journal modes","timed out",False)}
  {act("Yesterday","browser_profiles","Recipe ideas with leftover rice","0.1 s")}</div>''' + foot(restart, '<span class="ghost">' + icon(I_EXT,12) + 'Open logs</span>')
b5 = board("Aside", p5)

# ---------- P6: adding a source ----------
def addrow(kind, name, desc, how):
    return f'<div class="prow" style="height:52px">{lt(kind,30,False)}<div style="flex:1;min-width:0"><div style="font-size:13px;font-weight:500">{name}</div><div class="d">{desc}</div></div><span class="ds" style="font-size:11.5px">{how}</span><span class="btn" style="height:26px">Add</span></div>'
p6 = f'''<div class="ph"><span style="width:44px;height:44px;border-radius:12px;background:#2C2B28;display:inline-flex;align-items:center;justify-content:center">{icon(PLUS,18,1.8)}</span><div style="flex:1"><div style="font-size:16px;font-weight:600">Add a source</div><div class="ds">An MCP server, a Pi package, or a folder</div></div><span class="x">{icon(I_X,13,2)}</span></div>
  <div class="pb"><div class="srch" style="margin-top:18px">{icon(SEARCH,13,2.4)}Paste a URL, npm name or command</div>
  {section("Popular")}
  {addrow("github","GitHub","Issues, pull requests and code","Sign in")}
  {addrow("notion","Notion","Pages and databases","Sign in")}
  {addrow("figma","Figma","Read designs and comments","Sign in")}
  {addrow("exa","Exa","Web search built for agents","API key")}
  {addrow("firecrawl","Firecrawl","Turn any site into clean text","API key")}
  {section("From your Mac")}
  <div class="prow" style="height:44px">{lt("skills",30,False)}<span style="flex:1;font-size:13px">A folder of skills</span><span class="ghost" style="height:24px">Choose…</span></div>
  <div class="prow" style="height:44px"><span class="lt" style="width:30px;height:30px;border-radius:8px;background:#272624;color:#CFCBC4">{mcp(15)}</span><span style="flex:1;font-size:13px">A local MCP command</span><span class="ghost" style="height:24px">Set up…</span></div></div>'''
b6 = board("", p6)

files = {
 "Caps11Panel.dc.html": page("Capabilities · list and side panel", W, H, CSS, b1),
 "Caps12Permissions.dc.html": page("Capabilities · panel with permissions", W, H, CSS, b2),
 "Caps13Expand.dc.html": page("Capabilities · a tool opened in the panel", W, H, CSS, b3),
 "Caps14Skills.dc.html": page("Capabilities · skills in the panel", W, H, CSS, b4),
 "Caps15Activity.dc.html": page("Capabilities · panel with activity", W, H, CSS, b5),
 "Caps16Add.dc.html": page("Capabilities · adding a source", W, H, CSS, b6),
}
for n, s in files.items():
    open(os.path.join(OUT, n), "w").write(s)
print("ok", list(files))
