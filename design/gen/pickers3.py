import sys, os
sys.path.insert(0, os.path.dirname(__file__))
from common import *
OUT = sys.argv[1]
W, H = 1100, 780
GRID = '<rect x="4" y="4" width="7" height="7" rx="2"></rect><rect x="13" y="4" width="7" height="7" rx="2"></rect><rect x="4" y="13" width="7" height="7" rx="2"></rect><rect x="13" y="13" width="7" height="7" rx="2"></rect>'
CHEVR = '<path d="M9 6l6 6-6 6"></path>'
CTX = '<path d="M4 6h16M4 12h16M4 18h10"></path>'
GEAR = '<path d="M4 7h10M18 7h2M4 17h4M12 17h8"></path><circle cx="16" cy="7" r="2"></circle><circle cx="10" cy="17" r="2"></circle>'
CSS = """
.panel{position:absolute;background:#232220;border-radius:14px;box-shadow:inset 0 0 0 1px rgba(255,255,255,0.08),0 2px 6px rgba(0,0,0,0.35),0 20px 40px rgba(0,0,0,0.4);overflow:hidden;color:#ECE9E3}
.srch{display:flex;align-items:center;gap:9px;height:38px;padding:0 12px;border-radius:10px;background:#2A2927;font-size:13.5px;color:#807C75}
.nm{font-size:14px;color:#CFCBC4}
.nm.sel{color:#FFFFFF;font-weight:600}
.sm{font-size:12px;color:#86827A}
.seg{display:flex;padding:3px;border-radius:10px;background:#2A2927}
.seg span{flex:1;height:26px;display:inline-flex;align-items:center;justify-content:center;border-radius:7px;font-size:12px;color:#8C8880;padding:0 6px}
.seg .s{background:#3B3A37;color:#ECE9E3;font-weight:600}
.tile{display:inline-flex;align-items:center;justify-content:center;border-radius:10px;color:#ECE9E3;flex:none}
.why{position:absolute;left:36px;top:96px;width:150px;font-size:12px;line-height:1.55;color:#8C8880}
.fact{display:inline-flex;align-items:center;gap:5px;font-size:12px;color:#A19D95}
"""
def scene(panel, why):
    return f'''<div style="width:{W}px;height:{H}px;background:#141413;font-family:{FONT};color:#ECE9E3;position:relative;overflow:hidden">
  <div style="position:absolute;inset:8px;background:#1D1C1B;border-radius:14px"></div>
  <div style="position:absolute;top:8px;left:30px;height:44px;display:flex;align-items:center;font-size:14px;font-weight:600">Plan a 3-day trip to Tofino</div>
  <div style="position:absolute;left:190px;right:190px;top:76px;display:flex;flex-direction:column;gap:20px">
    <div style="align-self:flex-end;max-width:78%;padding:9px 14px;border-radius:14px 14px 5px 14px;background:#2B2A28;font-size:15px;line-height:1.5">Plan three easy days in March. Short hikes, good food, no surfing.</div>
    <p style="margin:0;font-size:15px;line-height:1.65;color:#E4E0D9">March is storm season, so plan around the weather rather than the beaches.</p>
  </div>
  <div style="position:absolute;left:170px;right:170px;bottom:22px;display:flex;align-items:center;gap:6px;padding:6px;border-radius:16px;background:#272624">
    <span style="width:32px;height:32px;display:inline-flex;align-items:center;justify-content:center;color:#A19D95">{icon(PLUS,16,1.9)}</span>
    <span style="flex:1;font-size:15px;color:#807C75">Reply</span>
    <span style="display:inline-flex;align-items:center;gap:7px;height:32px;padding:0 10px;border-radius:10px;background:rgba(255,255,255,0.08);font-size:13px;font-weight:500">{logo("anthropic",14)}Sonnet 5.5<span style="color:#807C75">{icon('<path d="M6 15l6-6 6 6"></path>',10,3)}</span></span>
    <span style="width:32px;height:32px;border-radius:10px;background:#32312E;display:inline-flex;align-items:center;justify-content:center;color:#807C75">{icon('<path d="M12 19V5M6 11l6-6 6 6"></path>',15,2.6)}</span>
  </div>
  {panel}
  <div class="why">{why}</div>
</div>'''
ANTH = [("Fable 5.2","Most intelligent","$8","$40"),("Opus 5.5","Deep reasoning and long tasks","$4","$20"),("Sonnet 5.5","Fast and capable","$2","$10"),("Haiku 5.5","Quickest replies","$0.10","$0.50")]
SON = ["Low","Medium","High","X-High","Max"]
CHK = f'<span style="color:#ECE9E3;display:inline-flex">{icon(CHECK,15,2.4)}</span>'
def seg(levels, sel): return '<div class="seg">' + "".join(f'<span class="{"s" if l==sel else ""}">{l}</span>' for l in levels) + '</div>'
def rail_icons(selected="anthropic", width=52, size=44):
    r = f'<span class="tile" style="width:{size}px;height:{size}px;color:#A19D95">{icon(GRID,17)}</span>'
    for p in ("anthropic","deepseek"):
        bg = "background:rgba(255,255,255,0.09);" if p == selected else ""
        r += f'<span class="tile" style="width:{size}px;height:{size}px;{bg}">{logo(p,20)}</span>'
    r += '<span style="width:24px;height:1px;background:rgba(255,255,255,0.07);margin:4px 0"></span>'
    for p in ("openai","google","openrouter"):
        r += f'<span class="tile" style="width:{size}px;height:{size}px;opacity:0.38">{logo(p,20)}</span>'
    return f'<div style="width:{width}px;display:flex;flex-direction:column;align-items:center;gap:4px">{r}</div>'
def facts(i, o):
    return f'<span class="fact">{icon(CTX,12)}1M</span><span class="fact">{icon(EYE,12)}Images</span><span class="fact">{i} in, {o} out</span>'
def header(): return f'<div style="display:flex;align-items:center;gap:8px;padding:6px 14px 12px">{logo("anthropic",16)}<span style="font-size:15px;font-weight:600">Anthropic</span></div>'
def older(): return f'<div style="display:flex;align-items:center;gap:8px;padding:12px 14px;font-size:13px;color:#8C8880">13 older versions<span style="margin-left:auto">{icon(CHEV,11,2.6)}</span></div>'
def think_row(): return f'<div style="display:flex;align-items:center;gap:12px;padding:12px 14px 14px;margin-top:4px;border-top:1px solid rgba(255,255,255,0.06)"><span style="font-size:13px;color:#A19D95;width:70px">Thinking</span><div style="flex:1">{seg(SON,"Medium")}</div></div>'
SEARCH_ROW = f'<div style="padding:10px 10px 0"><div class="srch">{icon(SEARCH,14,2.4)}Search models</div></div>'

# A · Plain rows: no fills at all; selection = check + bright name; details as one quiet line of icons
rowsA = ''
for n, d, i, o in ANTH:
    sel = n == "Sonnet 5.5"
    sub = f'<div style="display:flex;gap:14px;margin-top:5px">{facts(i,o)}</div>' if sel else f'<div class="sm" style="margin-top:2px">{d}</div>'
    rowsA += f'<div style="display:flex;align-items:center;gap:10px;padding:10px 14px"><div style="flex:1"><div class="nm{" sel" if sel else ""}">{n}</div>{sub}</div>{CHK if sel else ""}</div>'
pA = f'''<div class="panel" role="dialog" aria-label="Choose model" style="right:214px;bottom:74px;width:560px">{SEARCH_ROW}
  <div style="display:flex;gap:4px;padding:10px 10px 0">{rail_icons()}<div style="flex:1">{header()}{rowsA}{older()}</div></div>{think_row()}</div>'''
whyA = "No boxes anywhere. The chosen model is just brighter, with a check, and its description turns into the facts that matter: context, images, price."

# B · Labelled rail: providers read like the sidebar
railB = ''
for key, name, state in [("all","All models",""),("anthropic","Anthropic","on"),("deepseek","DeepSeek",""),("sep","",""),("openai","OpenAI","off"),("google","Gemini","off"),("openrouter","OpenRouter","off")]:
    if key == "sep":
        railB += '<div style="height:1px;background:rgba(255,255,255,0.06);margin:6px 10px"></div>'; continue
    lg = icon(GRID,15) if key=="all" else logo(key,16)
    col = "#FFFFFF" if state=="on" else ("#6E6B65" if state=="off" else "#BDB9B1")
    w = "600" if state=="on" else "400"
    railB += f'<div style="display:flex;align-items:center;gap:10px;height:36px;padding:0 12px;color:{col};font-size:13px;font-weight:{w};{"opacity:0.6;" if state=="off" else ""}">{lg}{name}{"<span style=&quot;margin-left:auto;width:5px;height:5px;border-radius:50%;background:#ECE9E3&quot;></span>" if state=="on" else ""}</div>'
railB = railB.replace("&quot;", '"')
rowsB = ''.join(f'<div style="display:flex;align-items:center;gap:10px;padding:10px 14px"><div style="flex:1"><div class="nm{" sel" if n=="Sonnet 5.5" else ""}">{n}</div><div class="sm" style="margin-top:2px">{d}</div></div>{CHK if n=="Sonnet 5.5" else ""}</div>' for n,d,i,o in ANTH)
pB = f'''<div class="panel" role="dialog" aria-label="Choose model" style="right:214px;bottom:74px;width:600px">{SEARCH_ROW}
  <div style="display:flex;gap:6px;padding:10px 10px 0"><div style="width:168px;padding-top:2px">{railB}</div><div style="width:1px;background:rgba(255,255,255,0.06)"></div><div style="flex:1">{rowsB}{older()}</div></div>{think_row()}</div>'''
whyB = "The rail grows names, so it reads like the sidebar you already know. A dot marks the provider you're in; unconnected ones sit quietly below a hairline."

# C · Thinking lives under the chosen model, footer gone
rowsC = ''
for n, d, i, o in ANTH:
    sel = n == "Sonnet 5.5"
    extra = f'<div style="margin-top:10px">{seg(SON,"Medium")}</div><div style="display:flex;gap:14px;margin-top:9px">{facts(i,o)}</div>' if sel else ''
    rowsC += f'<div style="padding:10px 14px {"14px" if sel else "10px"}"><div style="display:flex;align-items:center;gap:10px"><div style="flex:1"><div class="nm{" sel" if sel else ""}">{n}</div><div class="sm" style="margin-top:2px">{d}</div></div>{CHK if sel else ""}</div>{extra}</div>'
pC = f'''<div class="panel" role="dialog" aria-label="Choose model" style="right:214px;bottom:74px;width:560px">{SEARCH_ROW}
  <div style="display:flex;gap:4px;padding:10px 10px 6px">{rail_icons()}<div style="flex:1">{header()}{rowsC}{older()}</div></div></div>'''
whyC = "Thinking moves under the model it belongs to. Pick Sonnet and its five levels open right there; Haiku would show its own. No footer to explain."

# D · A thinking meter on each row
def meter(level, active):
    dots = ''.join(f'<span style="width:7px;height:7px;border-radius:50%;background:{("#ECE9E3" if active else "#6E6B65") if k<=level else "#3B3A37"}"></span>' for k in range(5))
    return f'<span style="display:inline-flex;gap:4px;align-items:center" title="Thinking">{dots}</span>'
rowsD = ''
for (n, d, i, o), lvl in zip(ANTH, [3,2,1,0]):
    sel = n == "Sonnet 5.5"
    rowsD += f'<div style="display:flex;align-items:center;gap:14px;padding:10px 14px"><div style="flex:1"><div class="nm{" sel" if sel else ""}">{n}</div><div class="sm" style="margin-top:2px">{d}</div></div>{meter(lvl, sel)}<span style="width:15px">{CHK if sel else ""}</span></div>'
pD = f'''<div class="panel" role="dialog" aria-label="Choose model" style="right:214px;bottom:74px;width:560px">
  <div style="display:flex;gap:8px;padding:10px 10px 0"><div class="srch" style="flex:1">{icon(SEARCH,14,2.4)}Search models</div><span class="tile" style="width:38px;height:38px;background:#2A2927;color:#A19D95">{icon(GEAR,15)}</span></div>
  <div style="display:flex;gap:4px;padding:10px 10px 8px">{rail_icons()}<div style="flex:1">{header()}{rowsD}{older()}
    <div style="display:flex;align-items:center;gap:10px;padding:2px 14px 6px;font-size:12px;color:#86827A">{meter(1,True)}Medium thinking. Click the dots to change it.</div></div></div></div>'''
whyD = "Every row carries a five-dot thinking meter, remembered per model. Click the dots on the chosen one to change it. Chat options move behind the gear by search."

# E · Detail flies out beside the panel
rowsE = ''.join(f'<div style="display:flex;align-items:center;gap:10px;padding:11px 14px"><div style="flex:1"><div class="nm{" sel" if n=="Sonnet 5.5" else ""}">{n}</div><div class="sm" style="margin-top:2px">{d}</div></div>{CHK if n=="Sonnet 5.5" else ""}</div>' for n,d,i,o in ANTH)
fly = f'''<div class="panel" style="right:24px;bottom:74px;width:262px;padding:18px">
  <div style="display:flex;align-items:center;gap:10px">{logo("anthropic",18)}<span style="font-size:16px;font-weight:600">Sonnet 5.5</span></div>
  <p style="margin:10px 0 16px;font-size:12.5px;line-height:1.55;color:#A19D95">Fast and capable. Reads images and can think before it answers.</p>
  <div style="display:flex;flex-direction:column;gap:10px;font-size:13px">
    <div style="display:flex;justify-content:space-between"><span style="color:#86827A">Context</span>1M tokens</div>
    <div style="display:flex;justify-content:space-between"><span style="color:#86827A">Input</span>Text, images</div>
    <div style="display:flex;justify-content:space-between"><span style="color:#86827A">Per 1M in</span>$2</div>
    <div style="display:flex;justify-content:space-between"><span style="color:#86827A">Per 1M out</span>$10</div>
  </div>
</div>'''
pE = f'''<div class="panel" role="dialog" aria-label="Choose model" style="right:298px;bottom:74px;width:520px">{SEARCH_ROW}
  <div style="display:flex;gap:4px;padding:10px 10px 0">{rail_icons()}<div style="flex:1">{header()}{rowsE}{older()}</div></div>{think_row()}</div>{fly}'''
whyE = "The list stays clean: names and one line each. Hover or arrow onto a model and its facts float out beside the panel, then go away."

# F · Flipped: providers on the right, thinking first under search
pF_rows = ''.join(f'<div style="display:flex;align-items:center;gap:10px;padding:10px 14px"><span style="width:15px">{CHK if n=="Sonnet 5.5" else ""}</span><div style="flex:1"><div class="nm{" sel" if n=="Sonnet 5.5" else ""}">{n}</div><div class="sm" style="margin-top:2px">{d}</div></div><span class="sm" style="font-variant-numeric:tabular-nums">{i} / {o}</span></div>' for n,d,i,o in ANTH)
pF = f'''<div class="panel" role="dialog" aria-label="Choose model" style="right:214px;bottom:74px;width:560px">{SEARCH_ROW}
  <div style="display:flex;align-items:center;gap:12px;padding:12px 14px 4px"><span style="font-size:13px;color:#A19D95;width:70px">Thinking</span><div style="flex:1">{seg(SON,"Medium")}</div></div>
  <div style="display:flex;gap:4px;padding:6px 10px 8px"><div style="flex:1">{pF_rows}{older()}</div>{rail_icons()}</div></div>'''
whyF = "Flipped. Thinking sits right under search, where your eye lands first, and providers move to the edge nearest the model button. Checks lead each row."

files = {
 "Rail3Plain.dc.html": page("Rail · plain rows", W, H, CSS, scene(pA, whyA)),
 "Rail3Labelled.dc.html": page("Rail · labelled providers", W, H, CSS, scene(pB, whyB)),
 "Rail3Inline.dc.html": page("Rail · thinking under the model", W, H, CSS, scene(pC, whyC)),
 "Rail3Meter.dc.html": page("Rail · thinking meter per row", W, H, CSS, scene(pD, whyD)),
 "Rail3Flyout.dc.html": page("Rail · details fly out", W, H, CSS, scene(pE, whyE)),
 "Rail3Flipped.dc.html": page("Rail · flipped", W, H, CSS, scene(pF, whyF)),
}
for n, s in files.items():
    open(os.path.join(OUT, n), "w").write(s)
print("ok", list(files))
