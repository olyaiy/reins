import sys, os, re
sys.path.insert(0, os.path.dirname(__file__))
from common import *
OUT = sys.argv[1]
W, H = 1440, 900
base = open(os.path.join(OUT, "AppEmpty.dc.html")).read()
css_base = base[base.index("<style>")+7: base.index("</style>")].replace("body{margin:0}", "")
aside = base[base.index("<aside"): base.index("</aside>")+8]
aside = aside.replace('<button class="chat" style="background: rgba(255,255,255,0.08); color: #FFFFFF"><span class="t">New chat</span></button>', '<button class="chat"><span class="t">New chat</span></button>')
aside = aside.replace('<button class="nav"><svg width="17" height="17" viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="1.7" stroke-linecap="round" aria-hidden="true"><path d="M4 7h10', '<button class="nav" style="background: rgba(255,255,255,0.08); color: #FFFFFF" aria-current="page"><svg width="17" height="17" viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="1.7" stroke-linecap="round" aria-hidden="true"><path d="M4 7h10', 1)
CSS = css_base + """
.sec{display:flex;align-items:center;gap:10px;height:36px;padding:0 10px;margin-top:18px}
.sec .h{font-size:13px;font-weight:600;color:#ECE9E3}
.sec .n{font-size:12px;color:#807C75}
.add{display:inline-flex;align-items:center;gap:6px;height:28px;padding:0 10px;border:0;border-radius:8px;background:#32312E;color:#DAD6CF;font:inherit;font-size:12.5px;cursor:pointer;margin-left:auto}
.item{display:flex;align-items:center;gap:12px;height:48px;padding:0 10px;border-radius:8px}
.item:hover{background:rgba(255,255,255,0.04)}
.tile{width:30px;height:30px;border-radius:8px;background:#272624;display:inline-flex;align-items:center;justify-content:center;color:#CFCBC4;flex:none}
.nm{font-size:13.5px;color:#ECE9E3}
.ds{font-size:12px;color:#807C75}
.src{display:inline-flex;align-items:center;height:20px;padding:0 7px;border-radius:5px;background:rgba(255,255,255,0.06);font-size:11px;color:#A19D95;margin-left:8px}
.sw{position:relative;width:34px;height:20px;border:0;border-radius:999px;background:#3B3A37;flex:none;padding:0;cursor:pointer}
.sw span{position:absolute;top:2px;left:2px;width:16px;height:16px;border-radius:50%;background:#A19D95}
.sw.on{background:#ECE9E3}.sw.on span{left:16px;background:#141413}
.chip{display:inline-flex;align-items:center;gap:7px;height:30px;padding:0 11px 0 9px;border-radius:8px;font-size:12.5px}
.mono{font-family:ui-monospace,'SF Mono',Menlo,monospace}
"""
def sw(on, label): return f'<button class="sw{" on" if on else ""}" role="switch" aria-checked="{"true" if on else "false"}" aria-label="{label}"><span></span></button>'
I_DOC = '<path d="M14 3.5H7a2 2 0 00-2 2v13a2 2 0 002 2h10a2 2 0 002-2V8.5z"></path><path d="M14 3.5v5h5"></path>'
I_TERM = '<rect x="3.5" y="4.5" width="17" height="15" rx="3"></rect><path d="M7.5 9.5l3 2.5-3 2.5M12.5 15h4"></path>'
I_PEN = '<path d="M4 20h4L19 9l-4-4L4 16z"></path>'
I_NEW = '<path d="M14 3.5H7a2 2 0 00-2 2v13a2 2 0 002 2h10a2 2 0 002-2V8.5z"></path><path d="M14 3.5v5h5M12 11v6M9 14h6"></path>'
I_CODE = '<path d="M8.5 7L3.5 12l5 5M15.5 7l5 5-5 5"></path>'
I_SKILL = STARI
I_PLUG = '<path d="M9 7V3M15 7V3M7 7h10v4a5 5 0 01-10 0zM12 16v5"></path>'
I_PUZ = '<path d="M9 4h6v4h4v6h-4v6H9v-6H5V8h4z"></path>'
I_FILES = '<path d="M4 6.5h16M4 12h16M4 17.5h10"></path>'
I_GLOBE = '<circle cx="12" cy="12" r="8.5"></circle><path d="M3.5 12h17M12 3.5c2.5 2.6 2.5 14.4 0 17M12 3.5c-2.5 2.6-2.5 14.4 0 17"></path>'
I_GIT = '<circle cx="6" cy="6" r="2.5"></circle><circle cx="6" cy="18" r="2.5"></circle><circle cx="18" cy="9" r="2.5"></circle><path d="M6 8.5v7M18 11.5c0 3-3 4-7 4H8.5"></path>'
I_DB = '<ellipse cx="12" cy="6" rx="7" ry="2.5"></ellipse><path d="M5 6v12c0 1.4 3.1 2.5 7 2.5s7-1.1 7-2.5V6M5 12c0 1.4 3.1 2.5 7 2.5s7-1.1 7-2.5"></path>'
I_FOLDER = '<path d="M3.5 7a2 2 0 012-2h4l2 2h7a2 2 0 012 2v8a2 2 0 01-2 2h-13a2 2 0 01-2-2z"></path>'
def item(ic, name, desc, src, on):
    return f'<div class="item"><span class="tile">{icon(ic,15)}</span><div style="flex:1;min-width:0"><div style="display:flex;align-items:center"><span class="nm">{name}</span><span class="src">{src}</span></div><div class="ds">{desc}</div></div>{sw(on, name)}</div>'
def section(ic, title, count, add_label, items):
    return f'<div class="sec"><span style="color:#A19D95">{icon(ic,15)}</span><span class="h">{title}</span><span class="n">{count}</span><button class="add">{icon(PLUS,12,2.2)}{add_label}</button></div>' + "".join(items)
def shell(title, inner, right_header=""):
    return f'''<div style="width:{W}px;height:{H}px;display:flex;background:#141413;font-family:{FONT};color:#ECE9E3;overflow:hidden;position:relative">
  {aside}
  <div style="flex:1;min-width:0;padding:8px 8px 8px 0;display:flex">
    <section aria-label="{title}" style="flex:1;display:flex;flex-direction:column;background:#1D1C1B;border-radius:14px;overflow:hidden">
      <div style="height:44px;flex:none;display:flex;align-items:center;gap:10px;padding:0 14px 0 22px"><h1 style="margin:0;font-size:14px;font-weight:600">{title}</h1><span style="flex:1"></span>{right_header}</div>
      {inner}
    </section>
  </div>
</div>'''

# A1: capability library with sources, add per section, live token bar
prof_btn = f'<span style="display:inline-flex;align-items:center;gap:8px;height:30px;padding:0 10px;border-radius:8px;background:#272624;font-size:12.5px">{icon(I_CODE,13)}Profile: Minimal<span style="color:#807C75">{icon(CHEV,10,3)}</span></span>'
left = section(I_TERM, "Tools", "0 of 5 on", "Add tool", [
    item(I_DOC,"read","Open files in the working folder","Built in",False),
    item(I_TERM,"bash","Run shell commands with your permissions","Built in",False),
    item(I_PEN,"edit","Change files in place","Built in",False),
    item(I_NEW,"write","Create new files","Built in",False),
    item(I_CODE,"codemode","Write and run small scripts that call tools","Built in",False)]) + \
  section(I_PLUG, "MCP servers", "2 configured", "Add server", [
    item(I_GLOBE,"aside","Browser and web tools","mcp.json",False),
    item(I_PLUG,"aside-computer","Desktop control","mcp.json",False)]) + \
  section(I_SKILL, "Skills", "2 installed", "Add skill", [
    item(I_SKILL,"agent-desktop","Operate desktop apps through accessibility","~/.pi/agent/skills",False),
    item(I_GLOBE,"aside-web","Search and browse with your signed-in browser","~/.pi/agent/skills",False)])
bar_seg = lambda w,c,l: f'<span title="{l}" style="width:{w}%;height:100%;background:{c}"></span>'
right = f'''<aside style="width:360px;flex:none;padding:18px 0 0 6px">
  <div style="font-size:12px;font-weight:500;color:#807C75;margin-bottom:10px">What a new chat sends</div>
  <div style="display:flex;height:10px;border-radius:5px;overflow:hidden;background:#272624">{bar_seg(37,"#ECE9E3","prompt")}{bar_seg(63,"#807C75","added by Pi")}</div>
  <div style="display:flex;flex-direction:column;gap:8px;margin-top:14px;font-size:12.5px">
    <div style="display:flex;align-items:center;gap:8px"><span style="width:8px;height:8px;border-radius:2px;background:#ECE9E3"></span>System prompt<span style="margin-left:auto;color:#807C75">7 tokens</span></div>
    <div style="display:flex;align-items:center;gap:8px"><span style="width:8px;height:8px;border-radius:2px;background:#807C75"></span>Working folder, added by Pi<span style="margin-left:auto;color:#807C75">12 tokens</span></div>
    <div style="display:flex;align-items:center;gap:8px;color:#807C75"><span style="width:8px;height:8px;border-radius:2px;box-shadow:inset 0 0 0 1px #5E5B55"></span>Tools, skills, MCP<span style="margin-left:auto">none</span></div>
  </div>
  <div style="font-size:12px;font-weight:500;color:#807C75;margin:26px 0 8px">System prompt</div>
  <div style="padding:12px 14px;border-radius:10px;background:#272624;font-size:13.5px;line-height:1.5">You are a useful assistant.</div>
  <div style="font-size:12px;font-weight:500;color:#807C75;margin:26px 0 8px">Context files</div>
  <div style="display:flex;align-items:center;gap:10px;font-size:13px">{icon(I_FILES,14)}AGENTS.md, CLAUDE.md<span style="margin-left:auto">{sw(False,"Context files")}</span></div>
</aside>'''
a1 = shell("Agent config", f'<div style="flex:1;display:flex;gap:40px;padding:0 28px 20px 12px;overflow:hidden"><div style="flex:1;max-width:640px">{left}</div>{right}</div>', prof_btn)

# A2: add sheet over A1
sugg = [(I_FOLDER,"Filesystem","Read and write files in folders you choose","npx -y @modelcontextprotocol/server-filesystem"),(I_GIT,"GitHub","Issues, pull requests and code search","Needs a GitHub token"),(I_DB,"Postgres","Query a database, read only","Needs a connection string"),(I_GLOBE,"Fetch","Fetch web pages as text","uvx mcp-server-fetch")]
srows = "".join(f'<div class="item"><span class="tile">{icon(i,15)}</span><div style="flex:1"><div class="nm">{n}</div><div class="ds">{d}</div></div><span class="mono" style="font-size:11px;color:#807C75;max-width:220px;text-align:right">{c}</span><button class="add" style="margin-left:12px;background:#ECE9E3;color:#141413">Add</button></div>' for i,n,d,c in sugg)
sheet = f'''<div style="position:absolute;inset:0;background:rgba(10,10,9,0.55)"></div>
<div role="dialog" aria-label="Add to agent" style="position:absolute;left:470px;top:110px;width:640px;background:#232220;border-radius:14px;box-shadow:inset 0 0 0 1px rgba(255,255,255,0.08),0 24px 50px rgba(0,0,0,0.45);overflow:hidden">
  <div style="display:flex;gap:2px;padding:10px 10px 0">
    <span class="chip" style="background:rgba(255,255,255,0.08)">{icon(I_PLUG,14)}MCP server</span><span class="chip" style="color:#A19D95">{icon(I_SKILL,14)}Skill</span><span class="chip" style="color:#A19D95">{icon(I_TERM,14)}Tool</span><span class="chip" style="color:#A19D95">{icon(I_PUZ,14)}Extension</span>
  </div>
  <div style="padding:16px 16px 6px">
    <div style="font-size:12px;font-weight:500;color:#807C75;margin-bottom:8px">Paste a command or a URL</div>
    <div class="mono" style="display:flex;align-items:center;height:38px;padding:0 12px;border-radius:10px;background:#272624;font-size:12.5px;color:#ECE9E3">npx -y @modelcontextprotocol/server-filesystem ~/Documents<span style="width:1px;height:16px;background:#ECE9E3;margin-left:2px"></span></div>
    <div style="font-size:11.5px;color:#807C75;margin-top:6px">Saved to Pi's mcp.json. It connects when a new chat starts.</div>
  </div>
  <div style="font-size:12px;font-weight:500;color:#807C75;padding:14px 26px 4px">Suggested</div>
  <div style="padding:0 6px 10px">{srows}</div>
</div>'''
a2 = a1.replace("</section>\n  </div>\n</div>", "</section>\n  </div>\n" + sheet + "\n</div>")

# A3: profiles
profs = [(I_SKILL,"Minimal","Prompt only · no tools",True),(I_CODE,"Coding","read, bash, edit, write · AGENTS.md",False),(I_GLOBE,"Research","aside MCP · aside-web skill",False)]
plist = "".join(f'<div class="item" style="height:56px;{"background:rgba(255,255,255,0.08);" if on else ""}"><span class="tile">{icon(i,15)}</span><div style="flex:1;min-width:0"><div class="nm">{n}</div><div class="ds" style="white-space:nowrap;overflow:hidden;text-overflow:ellipsis">{d}</div></div></div>' for i,n,d,on in profs)
plist += f'<div class="item" style="color:#A19D95;font-size:13px">{icon(PLUS,15,1.9)}New profile</div>'
chips_on = lambda ic,l,on: f'<span class="chip" style="{"background:#ECE9E3;color:#141413" if on else "background:#272624;color:#A19D95"}">{icon(ic,13)}{l}</span>'
editor = f'''<div style="flex:1;max-width:660px;display:flex;flex-direction:column;gap:22px;padding-top:6px">
  <div style="display:flex;align-items:center;gap:14px"><span class="tile" style="width:44px;height:44px;border-radius:12px">{icon(I_CODE,20)}</span><div><div style="font-size:18px;font-weight:600">Coding</div><div class="ds">Used by 3 chats · new chats in ~/code start here</div></div><span class="add" style="background:#272624">Duplicate</span></div>
  <div><div style="font-size:12px;font-weight:500;color:#807C75;margin-bottom:8px">System prompt</div><div style="padding:12px 14px;border-radius:10px;background:#272624;font-size:13.5px;line-height:1.55">You are a careful pair programmer. Read before you edit, and keep changes small.</div></div>
  <div><div style="font-size:12px;font-weight:500;color:#807C75;margin-bottom:8px">Tools</div><div style="display:flex;flex-wrap:wrap;gap:6px">{chips_on(I_DOC,"read",True)}{chips_on(I_TERM,"bash",True)}{chips_on(I_PEN,"edit",True)}{chips_on(I_NEW,"write",True)}{chips_on(I_CODE,"codemode",False)}<span class="chip" style="color:#807C75">{icon(PLUS,13,2)}Add</span></div></div>
  <div><div style="font-size:12px;font-weight:500;color:#807C75;margin-bottom:8px">Skills and MCP</div><div style="display:flex;flex-wrap:wrap;gap:6px">{chips_on(I_SKILL,"agent-desktop",False)}{chips_on(I_GLOBE,"aside-web",False)}{chips_on(I_PLUG,"aside",False)}{chips_on(I_PLUG,"aside-computer",False)}<span class="chip" style="color:#807C75">{icon(PLUS,13,2)}Add</span></div></div>
  <div style="display:flex;gap:28px">
    <div><div style="font-size:12px;font-weight:500;color:#807C75;margin-bottom:8px">Model</div><span style="display:inline-flex;align-items:center;gap:7px;height:32px;padding:0 10px;border-radius:10px;background:#272624;font-size:13px;font-weight:500">{logo("anthropic",14)}Sonnet 5.5<span style="color:#807C75">{icon(CHEV,10,3)}</span></span></div>
    <div><div style="font-size:12px;font-weight:500;color:#807C75;margin-bottom:8px">Context files</div><div style="display:flex;align-items:center;gap:10px;height:32px;font-size:13px">AGENTS.md {sw(True,"Context files")}</div></div>
  </div>
</div>'''
a3 = shell("Agent config", f'<div style="flex:1;display:flex;gap:36px;padding:0 28px 20px 12px;overflow:hidden"><div style="width:250px;flex:none;display:flex;flex-direction:column;gap:2px"><div style="font-size:11.5px;font-weight:500;color:#807C75;padding:6px 10px">Profiles</div>{plist}</div>{editor}</div>', '<span style="font-size:12px;color:#807C75">Each chat remembers its profile</span>')

files = {"AgentLibrary.dc.html": page("Agent config · capability library", W, H, CSS, a1),
         "AgentAdd.dc.html": page("Agent config · add an MCP server", W, H, CSS, a2),
         "AgentProfiles.dc.html": page("Agent config · profiles", W, H, CSS, a3)}
for n, s in files.items():
    open(os.path.join(OUT, n), "w").write(s)
print("ok", list(files))
