import sys, os
sys.path.insert(0, os.path.dirname(__file__))
from common import *
OUT = sys.argv[1]
W, H = 1100, 760
CSS = """
.ib{display:inline-flex;align-items:center;justify-content:center;border:0;background:none;color:#A19D95;cursor:pointer}
.panel{position:absolute;background:#232220;border-radius:14px;box-shadow:inset 0 0 0 1px rgba(255,255,255,0.08),0 2px 6px rgba(0,0,0,0.35),0 18px 34px rgba(0,0,0,0.38);overflow:hidden;color:#ECE9E3}
.srch{display:flex;align-items:center;gap:8px;height:34px;padding:0 10px;border-radius:8px;background:#272624;font-size:13px;color:#807C75}
.cap{font-size:11px;font-weight:500;color:#807C75}
.t3{font-size:13.5px;font-weight:500;color:#ECE9E3}
.sub{font-size:11.5px;color:#807C75}
.on{background:rgba(255,255,255,0.08)}
.dim{opacity:0.45}
.pill{display:inline-flex;align-items:center;gap:6px;height:28px;padding:0 10px;border-radius:8px;font-size:12.5px;color:#A19D95}
.price{font-size:11.5px;color:#807C75;font-variant-numeric:tabular-nums}
.foot{display:flex;align-items:center;gap:8px;height:44px;padding:0 12px;background:rgba(255,255,255,0.025);font-size:12.5px;color:#A19D95}
.seg{display:flex;padding:2px;border-radius:8px;background:#272624;margin-left:auto}
.seg span{height:22px;padding:0 8px;display:inline-flex;align-items:center;border-radius:6px;font-size:11.5px;color:#807C75}
.seg .s{background:#3B3A37;color:#ECE9E3;font-weight:600}
.kb{display:inline-flex;align-items:center;justify-content:center;min-width:18px;height:18px;padding:0 4px;border-radius:5px;background:#272624;font-size:10.5px;color:#A19D95}
"""
def caps(vision=True, think=True):
    out = ''
    if vision: out += f'<span title="Reads images" style="color:#807C75">{icon(EYE,13)}</span>'
    if think: out += f'<span title="Can think" style="color:#807C75">{icon(BRAIN,13)}</span>'
    return f'<span style="display:inline-flex;gap:6px">{out}</span>'

def scene(panel, button_open=True, title="Rewrite my cover letter intro"):
    btn_bg = "rgba(255,255,255,0.08)" if button_open else "transparent"
    return f'''<div style="width:{W}px;height:{H}px;background:#141413;font-family:{FONT};color:#ECE9E3;padding:8px;box-sizing:border-box;position:relative;overflow:hidden">
  <div style="position:absolute;inset:8px;background:#1D1C1B;border-radius:14px"></div>
  <div style="position:absolute;top:8px;left:30px;right:30px;height:44px;display:flex;align-items:center;font-size:14px;font-weight:600">{title}</div>
  <div style="position:absolute;left:190px;right:190px;top:80px;display:flex;flex-direction:column;gap:22px">
    <div style="align-self:flex-end;max-width:78%;padding:9px 14px;border-radius:14px 14px 5px 14px;background:#2B2A28;font-size:15px;line-height:1.5">Make this opening less stiff: “I am writing to express my interest in the product designer role.”</div>
    <p style="margin:0;font-size:15px;line-height:1.65;color:#E4E0D9">Lead with the work instead of the letter: “I've spent four years designing tools people use every day, and your team's offline sync work is exactly the problem I want next.”</p>
  </div>
  <div style="position:absolute;left:170px;right:170px;bottom:22px;display:flex;align-items:center;gap:6px;padding:6px;border-radius:16px;background:#272624">
    <span class="ib" style="width:32px;height:32px">{icon(PLUS,16,1.9)}</span>
    <span style="flex:1;font-size:15px;color:#807C75">Reply</span>
    <span style="display:inline-flex;align-items:center;gap:7px;height:32px;padding:0 10px;border-radius:10px;background:{btn_bg};font-size:13px;font-weight:500">{logo("anthropic",14)}Opus 5.5<span style="color:#807C75">{icon(CHEV,10,3)}</span></span>
    <span style="width:32px;height:32px;border-radius:10px;background:#32312E;display:inline-flex;align-items:center;justify-content:center;color:#807C75">{icon('<path d="M12 19V5M6 11l6-6 6 6"></path>',15,2.6)}</span>
  </div>
  {panel}
</div>'''

# P1: provider rail (T3-style), balanced providers and models
rail_items = [("fav", None), ("anthropic", True), ("deepseek", True), ("openai", False), ("google", False), ("openrouter", False)]
rail = ''
for key, connected in rail_items:
    if key == "fav":
        rail += f'<span class="ib on" style="width:38px;height:38px;border-radius:10px;color:#ECE9E3" title="Favourites">{icon(STARI,17)}</span><span style="width:20px;height:1px;background:rgba(255,255,255,0.08);margin:4px 0"></span>'
    else:
        sel = ' on' if key == "anthropic" else ''
        dim = '' if connected else ' dim'
        dot = '' if connected else '<span style="position:absolute;right:5px;bottom:5px;width:7px;height:7px;border-radius:50%;background:#232220;box-shadow:inset 0 0 0 1.5px #807C75"></span>'
        rail += f'<span class="ib{sel}{dim}" style="position:relative;width:38px;height:38px;border-radius:10px;color:#ECE9E3">{logo(key,18)}{dot}</span>'
rail += f'<span class="ib" style="width:38px;height:38px;border-radius:10px;margin-top:auto">{icon(PLUS,16,1.9)}</span>'
models = [("Opus 5.5","Deep reasoning and long tasks","$4 / $20",True,True),("Fable 5.2","Most intelligent","$8 / $40",False,True),("Sonnet 5.5","Fast and capable","$2 / $10",False,True),("Haiku 5.5","Quickest replies","$0.10 / $0.50",False,False)]
rows=''
for name,desc,price,sel,fav in models:
    starc = "#E8C547" if fav else "#5E5B55"
    rows += f'''<div class="{'on' if sel else ''}" style="display:flex;align-items:center;gap:12px;height:58px;padding:0 12px;border-radius:8px">
      <div style="flex:1;min-width:0"><div style="display:flex;align-items:center;gap:8px"><span class="t3">{name}</span>{caps()}</div><div class="sub" style="margin-top:2px">{desc}</div></div>
      <span class="price">{price}</span>
      <span style="color:{starc}">{icon(STARI,15)}</span>
      <span style="width:14px;color:#ECE9E3">{icon(CHECK,14,2.4) if sel else ''}</span></div>'''
p1 = f'''<div class="panel" role="dialog" aria-label="Choose model" style="right:214px;bottom:72px;width:560px">
  <div style="display:flex;gap:8px;padding:8px 8px 0"><div class="srch" style="flex:1">{icon(SEARCH,12,3)}Search all models</div><span class="ib" style="width:34px;height:34px;border-radius:8px;background:#272624">{icon('<path d="M4 6h16M7 12h10M10 18h4"></path>',15)}</span></div>
  <div style="display:flex;height:330px;margin-top:8px">
    <div style="width:56px;flex:none;display:flex;flex-direction:column;align-items:center;gap:4px;padding:4px 0 8px;background:rgba(255,255,255,0.02)">{rail}</div>
    <div style="flex:1;padding:4px 6px 6px;display:flex;flex-direction:column;gap:2px">
      <div style="display:flex;align-items:center;gap:8px;padding:6px 12px 8px">{logo("anthropic",14)}<span style="font-size:12.5px;font-weight:600">Anthropic</span><span class="sub">· price per million tokens, in / out</span></div>
      {rows}
      <div style="display:flex;align-items:center;gap:8px;height:34px;padding:0 12px;margin-top:auto;font-size:12.5px;color:#A19D95">{icon('<rect x="3.5" y="4.5" width="17" height="5" rx="1.5"></rect><path d="M5 9.5v8a2 2 0 002 2h10a2 2 0 002-2v-8M10 13.5h4"></path>',14)}13 older Claude models<span style="margin-left:auto;color:#807C75">{icon(CHEV,10,3)}</span></div>
    </div>
  </div>
  <div class="foot">{icon(BRAIN,13)}Thinking<div class="seg"><span>Off</span><span>Low</span><span>Medium</span><span class="s">High</span><span>Max</span></div></div>
</div>
<div style="position:absolute;left:40px;top:120px;width:150px;font-size:12px;line-height:1.55;color:#807C75">Providers on a rail, models for the selected one on the right. Dimmed logos aren't connected yet; picking one offers to connect.</div>'''

# P2: favourites first, grouped, compact
def crow(p, name, price, sel=False, small=False):
    return f'''<div class="{'on' if sel else ''}" style="display:flex;align-items:center;gap:10px;height:34px;padding:0 10px;border-radius:8px"><span style="color:#ECE9E3;display:inline-flex">{logo(p,15)}</span><span style="font-size:13px;flex:1">{name}</span><span class="price">{price}</span><span style="width:14px;color:#ECE9E3">{icon(CHECK,13,2.4) if sel else ''}</span></div>'''
p2 = f'''<div class="panel" role="dialog" aria-label="Choose model" style="right:214px;bottom:72px;width:340px">
  <div style="padding:6px 6px 0"><div class="srch">{icon(SEARCH,12,3)}Search models<span style="margin-left:auto" class="kb">⌘M</span></div></div>
  <div style="padding:6px">
    <div class="cap" style="padding:8px 10px 4px">Favourites</div>
    {crow("anthropic","Opus 5.5","$4 · $20",True)}{crow("anthropic","Sonnet 5.5","$2 · $10")}{crow("deepseek","DeepSeek V4.1 Flash","$0.30 · $1.20")}
    <div style="height:1px;background:rgba(255,255,255,0.06);margin:6px 4px"></div>
    <div style="display:flex;align-items:center;gap:10px;height:32px;padding:0 10px;font-size:12.5px;color:#DAD6CF">{logo("anthropic",14)}Anthropic<span class="sub" style="margin-left:auto">18</span><span style="color:#807C75">{icon('<path d="M9 6l6 6-6 6"></path>',11,2.6)}</span></div>
    <div style="display:flex;align-items:center;gap:10px;height:32px;padding:0 10px;font-size:12.5px;color:#DAD6CF">{logo("deepseek",14)}DeepSeek<span class="sub" style="margin-left:auto">2</span><span style="color:#807C75">{icon('<path d="M9 6l6 6-6 6"></path>',11,2.6)}</span></div>
    <div style="display:flex;align-items:center;gap:10px;height:32px;padding:0 10px;font-size:12.5px;color:#807C75">{icon(PLUS,14,1.9)}Connect a provider</div>
  </div>
  <div class="foot">{icon(BRAIN,13)}Thinking<div class="seg"><span>Off</span><span>Low</span><span class="s">High</span><span>Max</span></div></div>
</div>
<div style="position:absolute;left:40px;top:120px;width:150px;font-size:12px;line-height:1.55;color:#807C75">Your favourites are one click away; every provider folds into a single row until you open it.</div>'''

# P4: provider tabs and thinking dial
tabs = ''.join(f'<span class="pill{" on" if k=="anthropic" else ""}" style="color:{"#ECE9E3" if k=="anthropic" else "#A19D95"}">{logo(k,14) if k not in ("all",) else ""}{lbl}</span>' for k,lbl in [("all","All"),("anthropic","Anthropic"),("deepseek","DeepSeek")])
tabs += f'<span class="pill" style="color:#807C75">{icon(PLUS,13,2)}Connect</span>'
grid = ''
for name, desc, price, sel in [("Fable 5.2","Most intelligent","$8 / $40",False),("Opus 5.5","Deep reasoning","$4 / $20",True),("Sonnet 5.5","Fast and capable","$2 / $10",False),("Haiku 5.5","Quickest replies","$0.10 / $0.50",False)]:
    grid += f'''<div class="{'on' if sel else ''}" style="display:flex;flex-direction:column;gap:3px;padding:12px;border-radius:10px;{'box-shadow:inset 0 0 0 1.5px rgba(236,233,227,0.5);' if sel else ''}"><div style="display:flex;align-items:center;gap:8px"><span style="color:#ECE9E3;display:inline-flex">{logo("anthropic",14)}</span><span class="t3" style="font-size:13px">{name}</span></div><span class="sub">{desc}</span><span class="price" style="margin-top:4px">{price}</span></div>'''
dial = ''.join(f'<div style="flex:1;display:flex;flex-direction:column;align-items:center;gap:6px"><span style="width:{8+i*3}px;height:{8+i*3}px;border-radius:50%;background:{"#E8C547" if i==3 else ("rgba(232,197,71,0.35)" if i<3 else "#3B3A37")}"></span><span style="font-size:11px;color:{"#ECE9E3" if i==3 else "#807C75"}">{l}</span></div>' for i,l in enumerate(["Off","Low","Medium","High","Max"]))
p4 = f'''<div class="panel" role="dialog" aria-label="Choose model" style="right:214px;bottom:72px;width:430px">
  <div style="display:flex;gap:2px;padding:8px 8px 4px;flex-wrap:wrap">{tabs}</div>
  <div style="display:grid;grid-template-columns:repeat(2,minmax(0,1fr));gap:4px;padding:4px 8px 8px">{grid}</div>
  <div style="padding:12px 16px 14px;background:rgba(255,255,255,0.025)">
    <div style="display:flex;align-items:center;gap:8px;font-size:12.5px;color:#A19D95;margin-bottom:12px">{icon(BRAIN,13)}How hard it thinks<span class="sub" style="margin-left:auto">more is slower</span></div>
    <div style="display:flex;align-items:flex-end">{dial}</div>
  </div>
</div>
<div style="position:absolute;left:40px;top:120px;width:150px;font-size:12px;line-height:1.55;color:#807C75">Provider tabs on top, four newest models as a grid, and thinking as a visible dial instead of words.</div>'''

# P3: command palette with detail pane (full window)
W3, H3 = 1440, 900
listrows = ''
groups = [("Recent", [("anthropic","Opus 5.5",True),("deepseek","DeepSeek V4.1 Flash",False)]),("Anthropic",[("anthropic","Fable 5.2",False),("anthropic","Sonnet 5.5",False),("anthropic","Haiku 5.5",False)]),("DeepSeek",[("deepseek","DeepSeek V4 Pro",False)])]
for g, items in groups:
    listrows += f'<div class="cap" style="padding:10px 10px 4px">{g}</div>'
    for p, n, sel in items:
        listrows += f'<div class="{"on" if sel else ""}" style="display:flex;align-items:center;gap:10px;height:34px;padding:0 10px;border-radius:8px"><span style="display:inline-flex;color:#ECE9E3">{logo(p,15)}</span><span style="font-size:13px">{n}</span></div>'
def stat(label, value):
    return f'<div style="display:flex;flex-direction:column;gap:3px"><span class="sub">{label}</span><span style="font-size:14px;font-weight:500">{value}</span></div>'
p3 = f'''<div style="width:{W3}px;height:{H3}px;background:#141413;font-family:{FONT};color:#ECE9E3;position:relative;overflow:hidden">
  <div style="position:absolute;inset:8px 8px 8px 244px;background:#1D1C1B;border-radius:14px"></div>
  <div style="position:absolute;inset:0;background:rgba(10,10,9,0.55)"></div>
  <div class="panel" role="dialog" aria-label="Switch model" style="left:340px;top:150px;width:760px">
    <div style="display:flex;align-items:center;gap:10px;height:54px;padding:0 18px;border-bottom:1px solid rgba(255,255,255,0.06)"><span style="color:#807C75">{icon(SEARCH,16,2.2)}</span><span style="font-size:17px;color:#807C75;flex:1">Switch model…</span><span class="kb">esc</span></div>
    <div style="display:flex;height:400px">
      <div style="width:290px;flex:none;padding:6px;border-right:1px solid rgba(255,255,255,0.06)">{listrows}</div>
      <div style="flex:1;padding:24px 26px;display:flex;flex-direction:column;gap:18px">
        <div style="display:flex;align-items:center;gap:14px"><span style="width:46px;height:46px;border-radius:12px;background:#272624;display:inline-flex;align-items:center;justify-content:center;color:#ECE9E3">{logo("anthropic",24)}</span><div><div style="font-size:20px;font-weight:600">Claude Opus 5.5</div><div class="sub" style="font-size:12.5px">Anthropic · claude-opus-5-5</div></div></div>
        <p style="margin:0;font-size:13.5px;line-height:1.6;color:#CFCBC4">Deep reasoning and long tasks. Reads images, and can think before it answers.</p>
        <div style="display:grid;grid-template-columns:repeat(2,minmax(0,1fr));gap:16px 24px">{stat("Context","1M tokens")}{stat("Input","Text and images")}{stat("Thinking","Off to Max")}{stat("Price per million tokens","$4 in · $20 out")}</div>
        <div style="display:flex;gap:8px;margin-top:auto"><span style="display:inline-flex;align-items:center;gap:8px;height:34px;padding:0 14px;border-radius:10px;background:#ECE9E3;color:#141413;font-size:13px;font-weight:600">Use in this chat <span style="opacity:0.6">↵</span></span><span style="display:inline-flex;align-items:center;gap:8px;height:34px;padding:0 14px;border-radius:10px;background:#32312E;font-size:13px">Make default <span style="color:#807C75">⌘↵</span></span></div>
      </div>
    </div>
  </div>
  <div style="position:absolute;left:340px;top:640px;width:760px;font-size:12px;color:#807C75">A keyboard palette (⌘M) with a detail pane: everything Pi knows about the highlighted model, before you switch.</div>
</div>'''

files = {
 "PickRail.dc.html": page("Model picker · provider rail", W, H, CSS, scene(p1)),
 "PickFavourites.dc.html": page("Model picker · favourites first", W, H, CSS, scene(p2)),
 "PickPalette.dc.html": page("Model picker · palette with details", W3, H3, CSS, p3),
 "PickTabs.dc.html": page("Model picker · tabs and thinking dial", W, H, CSS, scene(p4)),
}
for n, s in files.items():
    open(os.path.join(OUT, n), "w").write(s)
print("ok", list(files))
