import sys, os
sys.path.insert(0, os.path.dirname(__file__))
from common import *
OUT = sys.argv[1]
W, H = 1180, 820
GRID = '<rect x="4" y="4" width="7" height="7" rx="2"></rect><rect x="13" y="4" width="7" height="7" rx="2"></rect><rect x="4" y="13" width="7" height="7" rx="2"></rect><rect x="13" y="13" width="7" height="7" rx="2"></rect>'
CHEVR = '<path d="M9 6l6 6-6 6"></path>'
UP = '<path d="M6 15l6-6 6 6"></path>'
GEAR = '<path d="M4 7h10M18 7h2M4 17h4M12 17h8"></path><circle cx="16" cy="7" r="2"></circle><circle cx="10" cy="17" r="2"></circle>'
PHOTO = '<rect x="3.5" y="5" width="17" height="14" rx="2.5"></rect><circle cx="9" cy="10" r="1.6"></circle><path d="M4 17l5-4.5 4 3.5 3-2.5 4 3.5"></path>'
CSS = """
.panel{position:absolute;background:#232220;border-radius:14px;box-shadow:inset 0 0 0 1px rgba(255,255,255,0.08),0 2px 6px rgba(0,0,0,0.35),0 20px 40px rgba(0,0,0,0.4);overflow:hidden;color:#ECE9E3}
.srch{display:flex;align-items:center;gap:9px;height:34px;padding:0 10px;border-radius:8px;background:#2A2927;font-size:13px;color:#807C75}
.why{position:absolute;left:30px;top:90px;width:170px;font-size:12px;line-height:1.55;color:#8C8880}
.lvl{display:flex;align-items:center;gap:10px;height:34px;padding:0 10px;border-radius:8px;font-size:13px;color:#CFCBC4}
.lvl.on{color:#FFFFFF;font-weight:600}
.lvl.hov{background:rgba(255,255,255,0.06)}
.sub{font-size:11.5px;color:#86827A}
"""
LEVELS = [("Low","Quick answers"),("Medium","A moment to plan"),("High","Works it through"),("X-High","Takes its time"),("Max","Slowest, uses the most tokens")]
CHK = f'<span style="color:#ECE9E3;display:inline-flex;margin-left:auto">{icon(CHECK,14,2.4)}</span>'

def rail():
    out = ''
    for key, name, state in [("fav","Favourites",""),("all","All models",""),("anthropic","Anthropic","on"),("deepseek","DeepSeek",""),("sep","",""),("openai","OpenAI","off"),("google","Gemini","off")]:
        if key == "sep":
            out += '<div style="height:1px;background:rgba(255,255,255,0.06);margin:6px 10px"></div>'; continue
        lg = icon(STARI,14) if key=="fav" else icon(GRID,14) if key=="all" else logo(key,15)
        col = "#FFFFFF" if state=="on" else ("#6E6B65" if state=="off" else "#BDB9B1")
        dot = '<span style="margin-left:auto;width:5px;height:5px;border-radius:50%;background:#ECE9E3"></span>' if state=="on" else ''
        out += f'<div style="display:flex;align-items:center;gap:10px;height:32px;padding:0 10px;color:{col};font-size:12.5px;font-weight:{600 if state=="on" else 400}">{lg}{name}{dot}</div>'
    return out
MODELS = [("Fable 5.2","$8/$40"),("Opus 5.5","$4/$20"),("Sonnet 5.5","$2/$10"),("Haiku 5.5","$0.10/$0.50")]
def rows():
    out = ''
    for n, p in MODELS:
        sel = n == "Sonnet 5.5"
        out += f'''<div style="display:flex;align-items:center;gap:10px;height:46px;padding:0 12px;border-radius:8px">
        <span style="color:{"#ECE9E3" if sel else "#A19D95"};display:inline-flex">{logo("anthropic",14)}</span>
        <div style="flex:1"><div style="font-size:13.5px;color:{"#FFFFFF" if sel else "#CFCBC4"};font-weight:{600 if sel else 400}">{n}</div>
        <div class="sub" style="display:flex;align-items:center;gap:6px">1M context · {p} · <span style="display:inline-flex;align-items:center;gap:3px">{icon(PHOTO,11)}Images</span></div></div>
        {CHK if sel else ""}</div>'''
    return out

def picker(footer, width=560, right=230):
    return f'''<div class="panel" role="dialog" aria-label="Choose model" style="right:{right}px;bottom:74px;width:{width}px">
  <div style="padding:8px 8px 0"><div class="srch">{icon(SEARCH,13,2.4)}Search all models</div></div>
  <div style="display:flex;gap:0;padding:6px 6px 4px">
    <div style="width:160px">{rail()}</div>
    <div style="width:1px;background:rgba(255,255,255,0.06);margin:2px 0"></div>
    <div style="flex:1;padding-left:4px">{rows()}</div>
  </div>
  {footer}
</div>'''

def scene(body, why, button_extra=""):
    return f'''<div style="width:{W}px;height:{H}px;background:#141413;font-family:{FONT};color:#ECE9E3;position:relative;overflow:hidden">
  <div style="position:absolute;inset:8px;background:#1D1C1B;border-radius:14px"></div>
  <div style="position:absolute;left:210px;right:210px;bottom:22px;display:flex;align-items:center;gap:6px;padding:6px;border-radius:16px;background:#272624">
    <span style="width:32px;height:32px;display:inline-flex;align-items:center;justify-content:center;color:#A19D95">{icon(PLUS,16,1.9)}</span>
    <span style="flex:1;font-size:15px;color:#807C75">Reply</span>
    {button_extra or f'<span style="display:inline-flex;align-items:center;gap:7px;height:32px;padding:0 10px;border-radius:10px;background:rgba(255,255,255,0.08);font-size:13px;font-weight:500">{logo("anthropic",14)}Sonnet 5.5<span style="color:#807C75">High</span><span style="color:#807C75">{icon(UP,10,3)}</span></span>'}
    <span style="width:32px;height:32px;border-radius:10px;background:#32312E;display:inline-flex;align-items:center;justify-content:center;color:#807C75">{icon('<path d="M12 19V5M6 11l6-6 6 6"></path>',15,2.6)}</span>
  </div>
  {body}
  <div class="why">{why}</div>
</div>'''

gear_btn = f'<span style="width:28px;height:28px;border-radius:8px;display:inline-flex;align-items:center;justify-content:center;color:#A19D95">{icon(GEAR,14)}</span>'

# 1 · Nested: one row in the footer, levels open in a submenu beside the picker
foot1 = f'''<div style="display:flex;align-items:center;gap:8px;height:44px;padding:0 8px 0 6px;margin:0 6px 6px;border-radius:8px;background:rgba(255,255,255,0.06)">
  <span style="display:inline-flex;align-items:center;gap:8px;padding-left:6px;font-size:13px;color:#ECE9E3">{icon(BRAIN,14)}Thinking</span>
  <span style="margin-left:auto;font-size:13px;color:#A19D95">High</span><span style="color:#A19D95">{icon(CHEVR,11,2.6)}</span>
</div>'''
sub1 = ''.join(f'<div class="lvl{" on" if l=="High" else ""}{" hov" if l=="X-High" else ""}"><div style="flex:1"><div>{l}</div></div>{"<span class=sub>Default</span>" if l=="Medium" else ""}{CHK if l=="High" else ""}</div>' for l, d in LEVELS)
nest1 = f'''<div class="panel" style="right:30px;bottom:74px;width:220px;padding:6px">
  <div style="padding:8px 10px 8px;font-size:12px;line-height:1.45;color:#86827A">More thinking is more thorough but slower, and uses more tokens.</div>
  {sub1}
</div>'''
b1 = scene(picker(foot1, right=262) + nest1, "Thinking folds into one row that says the current level. Point at it and the levels open in a small menu beside the picker, like a native submenu.")

# 2 · Signal bars: a compact five-bar control, label beside it
bars = ''.join(f'<span style="width:7px;height:{6+i*4}px;border-radius:2px;background:{"#ECE9E3" if i<=2 else "#3F3E3B"}"></span>' for i in range(5))
foot2 = f'''<div style="display:flex;align-items:center;gap:10px;height:46px;padding:0 14px;border-top:1px solid rgba(255,255,255,0.06)">
  <span style="font-size:13px;color:#A19D95">Thinking</span>
  <span style="display:inline-flex;align-items:flex-end;gap:3px;height:22px;padding:0 4px">{bars}</span>
  <span style="font-size:13px;font-weight:600">High</span>
  <span style="margin-left:auto">{gear_btn}</span>
</div>'''
b2 = scene(picker(foot2), "Five bars, like signal strength. Click a bar to set the level; the name sits right beside it. Takes a third of the width the slider did.")

# 3 · Its own chip on the composer, separate from the model
chip = f'''<span style="display:inline-flex;align-items:center;gap:7px;height:32px;padding:0 10px;border-radius:10px;font-size:13px;font-weight:500;color:#A19D95">{logo("anthropic",14)}Sonnet 5.5</span>
<span style="display:inline-flex;align-items:center;gap:6px;height:32px;padding:0 10px;border-radius:10px;background:rgba(255,255,255,0.08);font-size:13px;font-weight:500">{icon(BRAIN,13)}High<span style="color:#807C75">{icon(UP,10,3)}</span></span>'''
pop3 = ''.join(f'<div class="lvl{" on" if l=="High" else ""}"><div style="flex:1"><div>{l}</div><div class="sub" style="font-weight:400">{d}</div></div>{CHK if l=="High" else ""}</div>' for l, d in LEVELS)
pop3 = pop3.replace('height:34px', 'height:46px') if False else pop3
menu3 = f'''<div class="panel" style="right:258px;bottom:74px;width:250px;padding:6px">{''.join(f'<div style="display:flex;align-items:center;gap:10px;height:46px;padding:0 10px;border-radius:8px;{"background:rgba(255,255,255,0.06);" if l=="High" else ""}"><div style="flex:1"><div style="font-size:13px;color:{"#FFFFFF" if l=="High" else "#CFCBC4"};font-weight:{600 if l=="High" else 400}">{l}</div><div class="sub">{d}</div></div>{CHK if l=="High" else ""}</div>' for l, d in LEVELS)}</div>'''
b3 = scene(menu3, "Thinking gets its own chip next to the model. It opens a short list with one line on what each level does. The model picker loses its footer entirely.", button_extra=chip)

# 4 · Short slider, labels only where needed
ticks = ''.join(f'<span style="position:absolute;left:{i*25}%;top:50%;width:4px;height:4px;margin:-2px 0 0 -2px;border-radius:50%;background:{"#ECE9E3" if i<=2 else "#5E5B55"}"></span>' for i in range(5))
foot4 = f'''<div style="display:flex;align-items:center;gap:14px;height:48px;padding:0 14px;border-top:1px solid rgba(255,255,255,0.06)">
  <span style="display:inline-flex;align-items:center;gap:8px;font-size:13px;color:#A19D95">{icon(BRAIN,14)}Thinking</span>
  <div style="position:relative;width:170px;height:16px">
    <div style="position:absolute;left:0;right:0;top:7px;height:2px;border-radius:2px;background:#3B3A37"></div>
    <div style="position:absolute;left:0;width:50%;top:7px;height:2px;border-radius:2px;background:#A19D95"></div>
    {ticks}
    <span style="position:absolute;left:50%;top:50%;width:14px;height:14px;margin:-7px 0 0 -7px;border-radius:50%;background:#FFFFFF;box-shadow:0 1px 3px rgba(0,0,0,0.4)"></span>
  </div>
  <span style="font-size:13px;font-weight:600;width:56px">High</span>
  <span style="margin-left:auto">{gear_btn}</span>
</div>'''
b4 = scene(picker(foot4), "The slider shrinks to a short track with small ticks, and only the chosen level is named. Drag or click; the name updates beside it.")

# 5 · Segmented, tight, inside the footer row
seg = ''.join(f'<span style="height:24px;padding:0 9px;display:inline-flex;align-items:center;border-radius:6px;font-size:12px;{"background:#3B3A37;color:#FFFFFF;font-weight:600" if l=="High" else "color:#8C8880"}">{l}</span>' for l, _ in LEVELS)
foot5 = f'''<div style="display:flex;align-items:center;gap:10px;height:46px;padding:0 10px 0 14px;border-top:1px solid rgba(255,255,255,0.06)">
  <span style="display:inline-flex;align-items:center;gap:8px;font-size:13px;color:#A19D95">{icon(BRAIN,14)}Thinking</span>
  <span style="display:inline-flex;padding:2px;border-radius:8px;background:#2A2927">{seg}</span>
  <span style="margin-left:auto">{gear_btn}</span>
</div>'''
b5 = scene(picker(foot5), "A tight segmented control sized to its labels, sitting right after the word Thinking instead of stretching across the panel.")

# 6 · Thinking inside the selected model's row
rows6 = ''
for n, p in MODELS:
    sel = n == "Sonnet 5.5"
    extra = ''
    if sel:
        bars6 = ''.join(f'<span style="height:22px;padding:0 8px;display:inline-flex;align-items:center;border-radius:6px;font-size:11.5px;{"background:#3B3A37;color:#FFFFFF;font-weight:600" if l=="High" else "color:#8C8880"}">{l}</span>' for l, _ in LEVELS)
        extra = f'<div style="display:flex;align-items:center;gap:8px;margin:8px 0 2px 24px"><span style="color:#86827A">{icon(BRAIN,12)}</span><span style="display:inline-flex;padding:2px;border-radius:7px;background:#2A2927">{bars6}</span></div>'
    rows6 += f'''<div style="padding:{"10px" if sel else "0"} 12px {"10px" if sel else "0"};border-radius:8px;{"" if sel else "height:46px;display:flex;align-items:center"}">
      <div style="display:flex;align-items:center;gap:10px;width:100%"><span style="color:{"#ECE9E3" if sel else "#A19D95"};display:inline-flex">{logo("anthropic",14)}</span>
      <div style="flex:1"><div style="font-size:13.5px;color:{"#FFFFFF" if sel else "#CFCBC4"};font-weight:{600 if sel else 400}">{n}</div><div class="sub">1M context · {p} · Images</div></div>{CHK if sel else ""}</div>{extra}</div>'''
p6 = f'''<div class="panel" role="dialog" aria-label="Choose model" style="right:230px;bottom:74px;width:560px">
  <div style="padding:8px 8px 0"><div class="srch">{icon(SEARCH,13,2.4)}Search all models</div></div>
  <div style="display:flex;padding:6px">
    <div style="width:160px">{rail()}</div>
    <div style="width:1px;background:rgba(255,255,255,0.06);margin:2px 0"></div>
    <div style="flex:1;padding-left:4px">{rows6}</div>
  </div>
</div>'''
b6 = scene(p6, "No footer at all. The levels appear under the model you're on, so a model with different levels simply shows different ones.")

files = {
 "Think1Nested.dc.html": page("Thinking · nested submenu", W, H, CSS, b1),
 "Think2Bars.dc.html": page("Thinking · signal bars", W, H, CSS, b2),
 "Think3Chip.dc.html": page("Thinking · its own chip", W, H, CSS, b3),
 "Think4Short.dc.html": page("Thinking · short slider", W, H, CSS, b4),
 "Think5Segments.dc.html": page("Thinking · tight segments", W, H, CSS, b5),
 "Think6InRow.dc.html": page("Thinking · inside the model row", W, H, CSS, b6),
}
for n, s in files.items():
    open(os.path.join(OUT, n), "w").write(s)
print("ok", list(files))
