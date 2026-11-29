import sys, os
sys.path.insert(0, os.path.dirname(__file__))
from common import *
OUT = sys.argv[1]
_I0 = '<rect x="4" y="4" width="7" height="7" rx="2"></rect><rect x="13" y="4" width="7" height="7" rx="2"></rect><rect x="4" y="13" width="7" height="7" rx="2"></rect><rect x="13" y="13" width="7" height="7" rx="2"></rect>'
_I1 = '<path d="M9 6l6 6-6 6"></path>'
_I2 = '<path d="M15 6l-6 6 6 6"></path>'
_I3 = '<path d="M5 12h14M13 6l6 6-6 6"></path>'
SPACER = '<span style="width:14px"></span>'
W, H = 1100, 780
CSS = """
.panel{position:absolute;background:#232220;border-radius:14px;box-shadow:inset 0 0 0 1px rgba(255,255,255,0.08),0 2px 6px rgba(0,0,0,0.35),0 20px 40px rgba(0,0,0,0.4);overflow:hidden;color:#ECE9E3}
.srch{display:flex;align-items:center;gap:9px;height:38px;padding:0 12px;border-radius:10px;background:#2A2927;font-size:13.5px;color:#807C75}
.nm{font-size:14px;font-weight:500;color:#ECE9E3}
.sm{font-size:12px;color:#8C8880}
.on{background:rgba(255,255,255,0.08)}
.chip{display:inline-flex;align-items:center;gap:5px;height:22px;padding:0 8px;border-radius:6px;background:#2E2D2B;font-size:11.5px;color:#BDB9B1}
.seg{display:flex;padding:3px;border-radius:10px;background:#2A2927}
.seg span{flex:1;height:26px;display:inline-flex;align-items:center;justify-content:center;border-radius:7px;font-size:12px;color:#8C8880}
.seg .s{background:#3B3A37;color:#ECE9E3;font-weight:600}
.kb{display:inline-flex;align-items:center;justify-content:center;min-width:18px;height:18px;padding:0 5px;border-radius:5px;background:#2E2D2B;font-size:10.5px;color:#A19D95}
.tile{display:inline-flex;align-items:center;justify-content:center;border-radius:10px;background:#2A2927;color:#ECE9E3;flex:none}
.why{position:absolute;left:36px;top:96px;width:150px;font-size:12px;line-height:1.55;color:#8C8880}
"""
def scene(panel, why, model="Sonnet 5.5", prov="anthropic"):
    return f'''<div style="width:{W}px;height:{H}px;background:#141413;font-family:{FONT};color:#ECE9E3;position:relative;overflow:hidden">
  <div style="position:absolute;inset:8px;background:#1D1C1B;border-radius:14px"></div>
  <div style="position:absolute;top:8px;left:30px;height:44px;display:flex;align-items:center;font-size:14px;font-weight:600">Plan a 3-day trip to Tofino</div>
  <div style="position:absolute;left:190px;right:190px;top:76px;display:flex;flex-direction:column;gap:20px">
    <div style="align-self:flex-end;max-width:78%;padding:9px 14px;border-radius:14px 14px 5px 14px;background:#2B2A28;font-size:15px;line-height:1.5">Plan three easy days in March. Short hikes, good food, no surfing.</div>
    <p style="margin:0;font-size:15px;line-height:1.65;color:#E4E0D9">March is storm season, so plan around the weather rather than the beaches. Day one: the Lighthouse Loop in Ucluelet, then dinner in town.</p>
  </div>
  <div style="position:absolute;left:170px;right:170px;bottom:22px;display:flex;align-items:center;gap:6px;padding:6px;border-radius:16px;background:#272624">
    <span style="width:32px;height:32px;display:inline-flex;align-items:center;justify-content:center;color:#A19D95">{icon(PLUS,16,1.9)}</span>
    <span style="flex:1;font-size:15px;color:#807C75">Reply</span>
    <span style="display:inline-flex;align-items:center;gap:7px;height:32px;padding:0 10px;border-radius:10px;background:rgba(255,255,255,0.08);font-size:13px;font-weight:500">{logo(prov,14)}{model}<span style="color:#807C75">{icon('<path d="M6 15l6-6 6 6"></path>',10,3)}</span></span>
    <span style="width:32px;height:32px;border-radius:10px;background:#32312E;display:inline-flex;align-items:center;justify-content:center;color:#807C75">{icon('<path d="M12 19V5M6 11l6-6 6 6"></path>',15,2.6)}</span>
  </div>
  {panel}
  <div class="why">{why}</div>
</div>'''
EYEI = lambda: f'<span style="color:#8C8880;display:inline-flex" title="Reads images">{icon(EYE,13)}</span>'
CHK = lambda: f'<span style="color:#ECE9E3;display:inline-flex">{icon(CHECK,14,2.4)}</span>'
ANTH = [("Fable 5.2","Most intelligent","$8","$40"),("Opus 5.5","Deep reasoning and long tasks","$4","$20"),("Sonnet 5.5","Fast and capable","$2","$10"),("Haiku 5.5","Quickest replies","$0.10","$0.50")]
def seg(levels, sel): return '<div class="seg">' + "".join(f'<span class="{"s" if l==sel else ""}">{l}</span>' for l in levels) + '</div>'
SON = ["Low","Medium","High","X-High","Max"]

# 1 · Roomy rail: bigger targets, details only on the chosen row, thinking gets its own row
rail = f'<span class="tile" style="width:44px;height:44px;background:transparent;color:#A19D95">{icon(_I0,17)}</span>'
rail += f'<span class="tile on" style="width:44px;height:44px;background:rgba(255,255,255,0.09)">{logo("anthropic",20)}</span>'
rail += f'<span class="tile" style="width:44px;height:44px;background:transparent">{logo("deepseek",20)}</span>'
rail += '<span style="width:24px;height:1px;background:rgba(255,255,255,0.07);margin:4px 0"></span>'
for p in ("openai","google","openrouter"):
    rail += f'<span class="tile" style="width:44px;height:44px;background:transparent;opacity:0.38;position:relative">{logo(p,20)}</span>'
rows = ''
for n, d, i, o in ANTH:
    sel = n == "Sonnet 5.5"
    extra = f'<div style="display:flex;gap:6px;margin-top:8px"><span class="chip">1M context</span><span class="chip">{icon(EYE,11)}Images</span><span class="chip">{i} in · {o} out per 1M</span></div>' if sel else ''
    rows += f'<div class="{"on" if sel else ""}" style="padding:{"12px" if sel else "10px"} 14px;border-radius:10px"><div style="display:flex;align-items:center;gap:10px"><div style="flex:1"><div class="nm">{n}</div><div class="sm" style="margin-top:2px">{d}</div></div>{CHK() if sel else ""}</div>{extra}</div>'
p1 = f'''<div class="panel" role="dialog" aria-label="Choose model" style="right:214px;bottom:74px;width:560px">
  <div style="padding:10px 10px 0"><div class="srch">{icon(SEARCH,14,2.4)}Search models</div></div>
  <div style="display:flex;gap:4px;padding:10px 10px 0">
    <div style="width:52px;display:flex;flex-direction:column;align-items:center;gap:4px">{rail}</div>
    <div style="flex:1;display:flex;flex-direction:column;gap:2px">
      <div style="display:flex;align-items:center;gap:8px;padding:6px 14px 10px">{logo("anthropic",16)}<span style="font-size:15px;font-weight:600">Anthropic</span></div>
      {rows}
      <div style="display:flex;align-items:center;gap:8px;padding:10px 14px;font-size:13px;color:#A19D95">13 older versions<span style="margin-left:auto">{icon(CHEV,11,2.6)}</span></div>
    </div>
  </div>
  <div style="display:flex;align-items:center;gap:12px;padding:12px 14px 14px;margin-top:6px;background:rgba(255,255,255,0.025)"><span style="font-size:13px;color:#A19D95;width:70px">Thinking</span><div style="flex:1">{seg(SON,"Medium")}</div></div>
</div>'''
why1 = "Same rail, more air. Bigger targets, one detail line only on the chosen model, and thinking gets a full-width row instead of a squeezed corner."

# 2 · Providers along the top
tiles = ''
for key, label, state in [("all","All","dim0"),("anthropic","Anthropic","on"),("deepseek","DeepSeek",""),("openai","OpenAI","off"),("google","Gemini","off"),("openrouter","OpenRouter","off")]:
    lg = icon('<rect x="4" y="4" width="7" height="7" rx="2"></rect><rect x="13" y="4" width="7" height="7" rx="2"></rect><rect x="4" y="13" width="7" height="7" rx="2"></rect><rect x="13" y="13" width="7" height="7" rx="2"></rect>',18) if key=="all" else logo(key,20)
    op = "0.38" if state=="off" else "1"
    bg = "rgba(255,255,255,0.09)" if state=="on" else "transparent"
    col = "#ECE9E3" if state=="on" else "#A19D95"
    tiles += f'<div style="width:78px;display:flex;flex-direction:column;align-items:center;gap:6px;padding:10px 0 8px;border-radius:10px;background:{bg};opacity:{op};color:{col}">{lg}<span style="font-size:11.5px">{label}</span></div>'
grid = ''.join(f'<div class="{"on" if n=="Sonnet 5.5" else ""}" style="display:flex;align-items:center;gap:10px;padding:12px 14px;border-radius:10px"><div style="flex:1"><div class="nm">{n}</div><div class="sm" style="margin-top:2px">{d}</div></div>{CHK() if n=="Sonnet 5.5" else ""}</div>' for n,d,i,o in ANTH)
dots = ''.join(f'<div style="flex:1;display:flex;flex-direction:column;align-items:center;gap:8px"><span style="width:14px;height:14px;border-radius:50%;background:{"#ECE9E3" if l=="Medium" else ("#5E5B55" if SON.index(l)<1 else "#3B3A37")};box-shadow:{"0 0 0 4px rgba(236,233,227,0.12)" if l=="Medium" else "none"}"></span><span style="font-size:11.5px;color:{"#ECE9E3" if l=="Medium" else "#8C8880"}">{l}</span></div>' for l in SON)
p2 = f'''<div class="panel" role="dialog" aria-label="Choose model" style="right:214px;bottom:74px;width:520px">
  <div style="display:flex;gap:2px;padding:8px 8px 0">{tiles}</div>
  <div style="height:1px;background:rgba(255,255,255,0.06);margin:8px 0 0"></div>
  <div style="display:grid;grid-template-columns:repeat(2,minmax(0,1fr));gap:2px;padding:8px">{grid}</div>
  <div style="padding:14px 20px 16px;background:rgba(255,255,255,0.025)">
    <div style="position:relative;display:flex">
      <div style="position:absolute;left:10%;right:10%;top:6px;height:2px;background:#3B3A37"></div>
      {dots}
    </div>
  </div>
</div>'''
why2 = "Providers become a strip of labelled logos you can read at a glance. Models sit in two columns, and thinking is a track you slide along."

# 3 · List and detail: per-model settings live with the model
lst = ''
for prov, items in [("anthropic", [("Fable 5.2",False),("Opus 5.5",False),("Sonnet 5.5",True),("Haiku 5.5",False)]),("deepseek",[("DeepSeek V4.1 Flash",False),("DeepSeek V4 Pro",False)])]:
    lst += f'<div style="display:flex;align-items:center;gap:8px;padding:12px 12px 6px;font-size:12.5px;font-weight:600;color:#DAD6CF">{logo(prov,13)}{"Anthropic" if prov=="anthropic" else "DeepSeek"}</div>'
    for n, sel in items:
        lst += f'<div class="{"on" if sel else ""}" style="display:flex;align-items:center;height:34px;padding:0 12px;border-radius:8px;font-size:13.5px">{n}<span style="margin-left:auto">{CHK() if sel else ""}</span></div>'
def fact(k, v): return f'<div><div class="sm">{k}</div><div style="font-size:14px;font-weight:500;margin-top:3px">{v}</div></div>'
p3 = f'''<div class="panel" role="dialog" aria-label="Choose model" style="right:214px;bottom:74px;width:680px">
  <div style="display:flex">
    <div style="width:260px;flex:none;padding:10px 8px 10px 10px;border-right:1px solid rgba(255,255,255,0.06)">
      <div class="srch">{icon(SEARCH,14,2.4)}Search</div>
      {lst}
      <div style="display:flex;align-items:center;gap:8px;height:34px;padding:0 12px;margin-top:6px;font-size:13px;color:#8C8880">{icon(PLUS,13,2)}Add a provider</div>
    </div>
    <div style="flex:1;padding:22px 24px;display:flex;flex-direction:column;gap:18px">
      <div style="display:flex;align-items:center;gap:14px"><span class="tile" style="width:46px;height:46px;border-radius:12px">{logo("anthropic",24)}</span><div><div style="font-size:19px;font-weight:600">Sonnet 5.5</div><div class="sm" style="font-size:13px">Fast and capable</div></div></div>
      <div style="display:grid;grid-template-columns:repeat(3,minmax(0,1fr));gap:12px">{fact("Context","1M tokens")}{fact("Reads","Text, images")}{fact("Per 1M tokens","$2 in, $10 out")}</div>
      <div><div style="font-size:13px;color:#A19D95;margin-bottom:8px">Thinking</div>{seg(SON,"Medium")}</div>
      <div style="display:flex;gap:8px;margin-top:auto"><span style="display:inline-flex;align-items:center;gap:8px;height:34px;padding:0 14px;border-radius:10px;background:#ECE9E3;color:#141413;font-size:13px;font-weight:600">Use Sonnet 5.5 <span style="opacity:0.55">↵</span></span><span style="display:inline-flex;align-items:center;height:34px;padding:0 14px;border-radius:10px;background:#32312E;font-size:13px">Make default</span></div>
    </div>
  </div>
</div>'''
why3 = "List on the left, the highlighted model on the right. Thinking and facts belong to that model, so a model with more levels simply shows more."

# 4 · Drill in: providers first, then models (two states side by side)
provs = ''
for key, name, sub, conn in [("anthropic","Anthropic","18 models",True),("deepseek","DeepSeek","2 models",True),("openai","OpenAI","Not connected",False),("google","Google Gemini","Not connected",False),("openrouter","OpenRouter","Not connected",False)]:
    right = f'<span style="color:#8C8880">{icon(_I1,12,2.4)}</span>' if conn else '<span style="font-size:12px;color:#ECE9E3;font-weight:500">Connect</span>'
    provs += f'<div class="{"on" if key=="anthropic" else ""}" style="display:flex;align-items:center;gap:12px;height:52px;padding:0 12px;border-radius:10px"><span class="tile" style="width:32px;height:32px;opacity:{1 if conn else 0.45}">{logo(key,17)}</span><div style="flex:1"><div class="nm" style="font-size:13.5px">{name}</div><div class="sm">{sub}</div></div>{right}</div>'
s1 = f'''<div class="panel" style="left:150px;bottom:74px;width:340px">
  <div style="padding:10px 10px 4px"><div class="srch">{icon(SEARCH,14,2.4)}Search models</div></div>
  <div style="padding:4px 6px 8px">{provs}</div>
</div>'''
mrows = ''.join(f'<div class="{"on" if n=="Sonnet 5.5" else ""}" style="display:flex;align-items:center;gap:10px;padding:10px 12px;border-radius:10px"><div style="flex:1"><div class="nm" style="font-size:13.5px">{n}</div><div class="sm">{d}</div></div><span class="sm" style="font-variant-numeric:tabular-nums">{i} / {o}</span>{CHK() if n=="Sonnet 5.5" else SPACER}</div>' for n,d,i,o in ANTH)
s2 = f'''<div class="panel" role="dialog" aria-label="Choose model" style="right:214px;bottom:74px;width:380px">
  <div style="display:flex;align-items:center;gap:10px;height:50px;padding:0 12px"><span style="color:#A19D95">{icon(_I2,14,2.4)}</span>{logo("anthropic",15)}<span style="font-size:14px;font-weight:600">Anthropic</span></div>
  <div style="padding:0 6px 6px">{mrows}<div style="display:flex;align-items:center;gap:8px;padding:10px 12px;font-size:13px;color:#A19D95">13 older versions<span style="margin-left:auto">{icon(CHEV,11,2.6)}</span></div></div>
  <div style="display:flex;align-items:center;gap:12px;padding:12px 14px 14px;background:rgba(255,255,255,0.025)"><span style="font-size:13px;color:#A19D95">Thinking</span><div style="flex:1">{seg(SON,"Medium")}</div></div>
</div>
<div style="position:absolute;left:500px;bottom:260px;color:#5E5B55">{icon(_I3,22,2)}</div>'''
why4 = "Two steps, like Settings on a phone: pick the provider, then the model. Each screen stays short, and unconnected providers are just one more row."

# 5 · Wide tray along the composer: three columns
pcol = ''.join(f'<div class="{"on" if k=="anthropic" else ""}" style="display:flex;align-items:center;gap:10px;height:36px;padding:0 10px;border-radius:8px;opacity:{1 if c else 0.42};font-size:13px">{logo(k,15)}{n}</div>' for k,n,c in [("anthropic","Anthropic",True),("deepseek","DeepSeek",True),("openai","OpenAI",False),("google","Gemini",False),("openrouter","OpenRouter",False)])
mcol = ''.join(f'<div class="{"on" if n=="Sonnet 5.5" else ""}" style="display:flex;align-items:center;gap:10px;padding:8px 12px;border-radius:8px"><div style="flex:1"><div class="nm" style="font-size:13.5px">{n}</div><div class="sm">{d}</div></div>{CHK() if n=="Sonnet 5.5" else ""}</div>' for n,d,i,o in ANTH)
lv = [("Low","Quick answers"),("Medium","A moment to plan"),("High","Works it through"),("X-High","Takes its time"),("Max","Slowest, most thorough")]
tcol = ''.join(f'<div style="display:flex;align-items:center;gap:10px;height:32px;padding:0 10px;border-radius:8px;{"background:rgba(255,255,255,0.08);" if l=="Medium" else ""}"><span style="width:14px;height:14px;border-radius:50%;box-shadow:inset 0 0 0 {"4.5px #ECE9E3" if l=="Medium" else "1.5px #5E5B55"}"></span><span style="font-size:13px;width:54px">{l}</span><span class="sm">{d}</span></div>' for l,d in lv)
p5 = f'''<div class="panel" role="dialog" aria-label="Choose model" style="left:170px;right:170px;bottom:74px">
  <div style="display:flex;align-items:center;gap:10px;padding:10px 12px 0"><div class="srch" style="flex:1;height:34px">{icon(SEARCH,13,2.4)}Search models</div><span class="kb">esc</span></div>
  <div style="display:flex;gap:6px;padding:10px">
    <div style="width:160px;display:flex;flex-direction:column;gap:2px">{pcol}</div>
    <div style="width:1px;background:rgba(255,255,255,0.06)"></div>
    <div style="flex:1;display:flex;flex-direction:column;gap:2px">{mcol}</div>
    <div style="width:1px;background:rgba(255,255,255,0.06)"></div>
    <div style="width:250px;display:flex;flex-direction:column;gap:2px"><div style="display:flex;align-items:center;gap:8px;height:30px;padding:0 10px;font-size:13px;font-weight:600">{icon(BRAIN,13)}Thinking</div>{tcol}</div>
  </div>
</div>'''
why5 = "The picker opens as a tray the width of the composer: provider, model and thinking side by side, each with room to explain itself."

# 6 · Favourites bar above the composer, full picker one step away
fav = ''
for k, n, sel in [("anthropic","Sonnet 5.5",True),("anthropic","Opus 5.5",False),("deepseek","Flash",False),("anthropic","Haiku 5.5",False)]:
    fav += f'<span style="display:inline-flex;align-items:center;gap:7px;height:30px;padding:0 12px 0 10px;border-radius:10px;background:{"#ECE9E3" if sel else "#272624"};color:{"#141413" if sel else "#DAD6CF"};font-size:12.5px;font-weight:{600 if sel else 500}">{logo(k,13,"#141413" if sel else "currentColor")}{n}</span>'
fav += f'<span style="display:inline-flex;align-items:center;gap:6px;height:30px;padding:0 12px;border-radius:10px;color:#A19D95;font-size:12.5px">All models<span class="kb">⌘M</span></span>'
fav += f'<span style="margin-left:auto;display:inline-flex;align-items:center;gap:8px;height:30px;padding:0 4px;color:#A19D95;font-size:12.5px">{icon(BRAIN,13)}<span style="display:inline-flex;gap:3px">' + ''.join(f'<span style="width:8px;height:8px;border-radius:50%;background:{"#ECE9E3" if i<2 else "#3B3A37"}"></span>' for i in range(5)) + '</span>Medium</span>'
p6 = f'''<div style="position:absolute;left:170px;right:170px;bottom:76px;display:flex;align-items:center;gap:6px">{fav}</div>'''
why6 = "Most switching is between a few favourites, so they sit as chips right above the composer. Thinking is a five-dot meter you click. The full picker is ⌘M."

files = {
 "Pick2Rail.dc.html": page("Picker · roomy rail", W, H, CSS, scene(p1, why1)),
 "Pick2Strip.dc.html": page("Picker · providers along the top", W, H, CSS, scene(p2, why2)),
 "Pick2Detail.dc.html": page("Picker · list and detail", W, H, CSS, scene(p3, why3)),
 "Pick2Drill.dc.html": page("Picker · providers, then models", W, H, CSS, scene(s1 + s2, why4)),
 "Pick2Tray.dc.html": page("Picker · wide tray", W, H, CSS, scene(p5, why5)),
 "Pick2Chips.dc.html": page("Picker · favourites above the composer", W, H, CSS, scene(p6, why6)),
}
for n, s in files.items():
    open(os.path.join(OUT, n), "w").write(s)
print("ok", list(files))
