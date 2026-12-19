import sys, os, math
sys.path.insert(0, os.path.dirname(__file__))
from common import *
OUT = sys.argv[1]
W, H = 1100, 780

# Claude Code's spark, drawn as rays (a stand-in for the real mark).
def spark(size=14, color="currentColor"):
    rays = ''
    for k in range(10):
        a = math.radians(k * 36 + 9)
        r1, r2 = 3.2, 10.5 if k % 2 == 0 else 8.6
        rays += f'<line x1="{12+r1*math.cos(a):.2f}" y1="{12+r1*math.sin(a):.2f}" x2="{12+r2*math.cos(a):.2f}" y2="{12+r2*math.sin(a):.2f}"></line>'
    return f'<svg width="{size}" height="{size}" viewBox="0 0 24 24" fill="none" stroke="{color}" stroke-width="2.4" stroke-linecap="round" aria-hidden="true">{rays}</svg>'

def pi(size=15, color="currentColor"):
    return f'<i style="font-style:normal;font-family:\'New York\',Georgia,serif;font-size:{size}px;line-height:1;color:{color};width:{size}px;text-align:center;display:inline-block">π</i>'

def mark(h, size=14):
    return spark(size) if h == "cc" else pi(size + 1)

NAMES = {"pi": "Pi", "cc": "Claude Code"}
UP = '<path d="M6 15l6-6 6 6"></path>'
DOWN = CHEV
ARROW = '<path d="M12 19V5M6 11l6-6 6 6"></path>'
EDIT = '<path d="M4 20h4L19 9l-4-4L4 16v4z"></path>'
CHAT = '<path d="M5 18l-1 3 4-1.5A8.5 8.5 0 1 0 5 18z"></path>'
LAYERS = '<path d="M12 4l8 4-8 4-8-4 8-4z"></path><path d="M4 12l8 4 8-4"></path><path d="M4 16l8 4 8-4"></path>'
SLIDERS = '<path d="M4 7h10M18 7h2M4 17h4M12 17h8"></path><circle cx="16" cy="7" r="2"></circle><circle cx="10" cy="17" r="2"></circle>'

CSS = """
.panel{position:absolute;background:#232220;border-radius:14px;box-shadow:inset 0 0 0 1px rgba(255,255,255,0.08),0 2px 6px rgba(0,0,0,0.35),0 18px 36px rgba(0,0,0,0.38);overflow:hidden;color:#ECE9E3}
.menu{position:absolute;background:#262523;border-radius:12px;padding:5px;box-shadow:inset 0 0 0 1px rgba(255,255,255,0.08),0 2px 6px rgba(0,0,0,0.35),0 16px 32px rgba(0,0,0,0.36);color:#ECE9E3}
.mi{display:flex;align-items:center;gap:10px;height:34px;padding:0 10px;border-radius:8px;font-size:13.5px;color:#D6D2CB}
.mi.hi{background:rgba(255,255,255,0.07);color:#FFFFFF}
.srch{display:flex;align-items:center;gap:9px;height:36px;padding:0 12px;border-radius:10px;background:#2A2927;font-size:13.5px;color:#807C75}
.nm{font-size:14px;color:#CFCBC4}
.nm.sel{color:#FFFFFF;font-weight:600}
.sm{font-size:12px;color:#86827A}
.sec{font-size:12px;color:#86827A;display:flex;align-items:center;gap:7px;padding:12px 14px 4px}
.seg{display:flex;padding:3px;border-radius:9px;background:#2A2927}
.seg span{flex:1;height:26px;display:inline-flex;align-items:center;justify-content:center;gap:6px;border-radius:7px;font-size:12px;color:#8C8880;padding:0 8px}
.seg .s{background:#3B3A37;color:#ECE9E3;font-weight:600}
.why{position:absolute;left:250px;top:72px;width:300px;font-size:12.5px;line-height:1.6;color:#8C8880}
.lvl{font-size:13px;color:#A19D95;height:30px;display:flex;align-items:center;padding:0 10px;border-radius:7px}
.lvl.on{background:rgba(255,255,255,0.08);color:#FFFFFF;font-weight:600}
"""

CHATS = ["Q3 budget variance", "Reply to Dana about the lease", "Board deck outline", "Vendor contract review", "Notes from Monday's offsite"]

def sidebar(new_menu=False):
    rows = ''.join(f'<div style="height:30px;display:flex;align-items:center;padding:0 10px;border-radius:8px;font-size:13px;color:{"#FFFFFF" if i==0 else "#A9A59D"};{"background:rgba(255,255,255,0.07);" if i==0 else ""}">{c}</div>' for i, c in enumerate(CHATS))
    nb = "background:rgba(255,255,255,0.07);" if new_menu else ""
    return f'''<div style="position:absolute;left:0;top:0;bottom:0;width:228px;background:#191817;box-shadow:inset -1px 0 0 rgba(255,255,255,0.05)">
  <div style="position:absolute;top:16px;left:18px;display:flex;gap:8px">{''.join('<span style="width:12px;height:12px;border-radius:50%;background:#3A3936"></span>' for _ in range(3))}</div>
  <div style="position:absolute;top:52px;left:10px;right:10px;display:flex;flex-direction:column;gap:2px">
    <div style="height:32px;display:flex;align-items:center;gap:10px;padding:0 10px;border-radius:8px;font-size:13.5px;color:#ECE9E3;{nb}">{icon(EDIT,15)}New chat<span style="margin-left:auto;color:#6E6B65">{icon(DOWN,11,2.4)}</span></div>
    <div style="height:32px;display:flex;align-items:center;gap:10px;padding:0 10px;font-size:13.5px;color:#A9A59D">{icon(SEARCH,15)}Search</div>
    <div style="font-size:12px;color:#6E6B65;padding:14px 10px 6px">Chats</div>{rows}
  </div>
</div>'''

def model_button(label="Opus 5.5", level="Medium", harness="cc", open_=False, sentence=True):
    bg = "background:rgba(255,255,255,0.08);" if open_ else ""
    tail = f'<span style="color:#807C75">in {NAMES[harness]}</span>' if sentence else ''
    return f'<span style="display:inline-flex;align-items:center;gap:7px;height:32px;padding:0 10px;border-radius:10px;{bg}font-size:13px;font-weight:500;color:#ECE9E3">{logo("anthropic",13)}{label}<span style="color:#A19D95;font-weight:400">{level}</span>{tail}<span style="color:#807C75">{icon(UP if open_ else DOWN,10,3)}</span></span>'

def composer(inner_right, left="", placeholder="Reply", big=False, top=None):
    pos = f"top:{top}px" if top else "bottom:22px"
    h = "padding:14px 10px 8px" if big else "padding:6px"
    field = f'<div style="font-size:16px;color:#807C75;padding:4px 8px 22px">{placeholder}</div>' if big else ''
    row = f'''<div style="display:flex;align-items:center;gap:6px">
      <span style="width:32px;height:32px;display:inline-flex;align-items:center;justify-content:center;color:#A19D95">{icon(PLUS,16,1.9)}</span>
      {left}{'' if big else f'<span style="flex:1;font-size:15px;color:#807C75">{placeholder}</span>'}{'<span style="flex:1"></span>' if big else ''}
      {inner_right}
      <span style="width:32px;height:32px;border-radius:10px;background:#32312E;display:inline-flex;align-items:center;justify-content:center;color:#807C75">{icon(ARROW,15,2.6)}</span>
    </div>'''
    return f'<div style="position:absolute;left:300px;right:72px;{pos};{h};border-radius:18px;background:#211F1E;box-shadow:inset 0 0 0 1px rgba(255,255,255,0.07)">{field}{row}</div>'

def conversation(title="Q3 budget variance"):
    return f'''<div style="position:absolute;top:8px;left:248px;height:40px;display:flex;align-items:center;font-size:14px;font-weight:600">{title}</div>
  <div style="position:absolute;left:330px;right:110px;top:70px;display:flex;flex-direction:column;gap:18px">
    <div style="align-self:flex-end;max-width:76%;padding:9px 14px;border-radius:14px;background:#2B2A28;font-size:14.5px;line-height:1.5">Summarize where we landed against the Q3 budget, for the board. Plain language, one page.</div>
    <p style="margin:0;font-size:14.5px;line-height:1.6;color:#B9B4AC">Spend came in 4% under plan overall. Two lines drove most of the gap: travel, which ran well below forecast, and the delayed hire in finance.</p>
  </div>'''

LAST_WHY = []
def scene(body, why, sidebar_open=False, convo=True):
    LAST_WHY.append(why)
    return f'''<div style="width:{W}px;height:{H}px;background:#141413;font-family:{FONT};color:#ECE9E3;position:relative;overflow:hidden">
  <div style="position:absolute;inset:0;background:#1A1918"></div>
  {sidebar(sidebar_open)}
  {conversation() if convo else ''}
  {body}
</div>'''

CHK = f'<span style="color:#ECE9E3;display:inline-flex;margin-left:auto">{icon(CHECK,15,2.4)}</span>'
LEVELS = ["Low", "Medium", "High", "Max"]

def row(name, desc, sel=False, logo_p="anthropic", extra=""):
    return f'<div style="padding:9px 14px"><div style="display:flex;align-items:center;gap:10px"><span style="color:{"#ECE9E3" if sel else "#A19D95"}">{logo(logo_p,15)}</span><div style="flex:1"><div class="nm{" sel" if sel else ""}">{name}</div><div class="sm" style="margin-top:2px">{desc}</div></div>{CHK if sel else ""}</div>{extra}</div>'

def lvls(sel):
    return "".join('<div class="lvl' + (' on' if l == sel else '') + '">' + l + '</div>' for l in LEVELS)

def segs(sel):
    return "".join('<span class="' + ('s' if l == sel else '') + '">' + l + '</span>' for l in LEVELS)

def levels_col(sel="Medium"):
    return f'<div style="width:150px;padding:10px;box-shadow:inset 1px 0 0 rgba(255,255,255,0.06)"><div class="sm" style="padding:4px 10px 8px">Reasoning</div>{lvls(sel)}</div>'

SEARCH_ROW = f'<div style="padding:10px 10px 0"><div class="srch">{icon(SEARCH,14,2.4)}Search models</div></div>'

boards = []

# H1 · Harness chosen where chats start
menu1 = f'''<div class="menu" style="left:16px;top:88px;width:250px">
  <div class="mi">{pi(16)}New chat<span style="margin-left:auto;color:#6E6B65;font-size:12px">Pi</span></div>
  <div class="mi hi">{spark(14)}New chat in Claude Code</div>
  <div style="height:1px;background:rgba(255,255,255,0.06);margin:5px 8px"></div>
  <div class="mi">{icon(SLIDERS,15)}Default for new chats…</div>
</div>'''
b1 = scene(menu1 + composer(model_button()),
    "The harness is part of starting a chat, not of every message. New chat opens on your default; its menu starts one in another harness. The composer only reports it: Opus 5.5, Medium, in Claude Code. The model panel stays two things, models and reasoning.",
    sidebar_open=True)
boards.append(("HarnessStart.dc.html", "1 · Chosen where chats start: New chat's menu", b1))

# H2 · Empty chat: say where it runs, once
menu2 = f'''<div class="menu" style="left:300px;top:356px;width:300px">
  <div class="mi" style="height:auto;padding:8px 10px;align-items:flex-start">{pi(16)}<div><div>Pi</div><div class="sm" style="margin-top:2px">Your Reins agent setup</div></div></div>
  <div class="mi hi" style="height:auto;padding:8px 10px;align-items:flex-start">{spark(14)}<div><div>Claude Code</div><div class="sm" style="margin-top:2px;color:#A19D95">Your Claude Code skills and tools</div></div>{CHK}</div>
</div>'''
greet = '<div style="position:absolute;left:300px;right:72px;top:190px;font-size:30px;font-family:-apple-system,\'SF Pro Display\',sans-serif;color:#ECE9E3">What are we working on<span style="color:#807C75">, Alex?</span></div>'
where = f'<span style="display:inline-flex;align-items:center;gap:6px;height:32px;padding:0 10px;border-radius:10px;background:rgba(255,255,255,0.08);font-size:13px;color:#ECE9E3">{spark(13)}Claude Code<span style="color:#807C75">{icon(DOWN,10,3)}</span></span>'
b2 = scene(greet + composer(model_button(sentence=False), left=where, placeholder="Ask anything, or drop in a document", big=True, top=250) + menu2,
    "Only a new chat asks. Where it runs sits on the left of the box, apart from the model on the right, so the two never read as one control. Send the first message and it settles into plain text in the chat's header.",
    convo=False)
boards.append(("HarnessEmpty.dc.html", "2 · Asked once, in the empty chat", b2))

# H3 · Panel: provider sections, harness footer
rows3 = (f'<div class="sec">{logo("anthropic",12)}Anthropic</div>' + row("Opus 5.5", "Deep reasoning and long tasks", True)
         + row("Sonnet 5.5", "Fast and capable") + row("Haiku 5.5", "Quickest replies")
         + f'<div class="sec">{logo("deepseek",12)}DeepSeek</div>' + row("DeepSeek V4.1 Flash", "Fast and cheap", logo_p="deepseek"))
foot3 = f'<div style="display:flex;align-items:center;gap:6px;padding:8px 10px;box-shadow:inset 0 1px 0 rgba(255,255,255,0.06);font-size:13px"><span style="color:#807C75;padding:0 6px">in</span><div class="seg" style="width:260px"><span>{pi(14)}Pi</span><span class="s">{spark(12)}Claude Code</span></div></div>'
p3 = f'<div class="panel" role="dialog" aria-label="Choose model" style="right:72px;bottom:72px;width:520px">{SEARCH_ROW}<div style="display:flex"><div style="flex:1;padding-bottom:6px">{rows3}</div>{levels_col()}</div>{foot3}</div>'
b3 = scene(p3 + composer(model_button(open_=True)),
    "Providers stop being a column you click through: they're labels in one list. The panel reads like the button: the model, its reasoning, then where it runs, at the foot, where it's out of the way.")
boards.append(("HarnessFooter.dc.html", "3 · One list, harness at the foot", b3))

# H4 · Setups
def setup(h, model, level, sel=False, sub=""):
    return f'<div style="display:flex;align-items:center;gap:12px;padding:10px 14px;border-radius:10px;{"background:rgba(255,255,255,0.06);" if sel else ""}"><span style="width:20px;display:inline-flex;justify-content:center;color:{"#ECE9E3" if sel else "#A19D95"}">{mark(h,15)}</span><div style="flex:1"><div class="nm{" sel" if sel else ""}">{model} <span style="color:#A19D95;font-weight:400">{level}</span></div><div class="sm" style="margin-top:2px">in {NAMES[h]}{sub}</div></div>{CHK if sel else ""}</div>'
p4 = f'''<div class="panel" role="dialog" aria-label="Choose setup" style="right:72px;bottom:72px;width:420px;padding:8px">
  {setup("cc","Opus 5.5","High",True," · your skills and tools")}
  {setup("pi","Sonnet 5.5","Medium")}
  {setup("pi","DeepSeek V4.1 Flash","Fast")}
  <div style="height:1px;background:rgba(255,255,255,0.06);margin:6px 10px"></div>
  <div class="mi" style="margin:0 2px">{icon(LAYERS,15)}Other models…</div>
  <div class="mi" style="margin:0 2px">{icon(PLUS,15)}Save this as a setup</div>
</div>'''
b4 = scene(p4 + composer(model_button(level="High", open_=True)),
    "Most people switch between two or three ways of working. A setup is all three choices in one row, picked with one click. Everything else is one step away under Other models.")
boards.append(("HarnessSetups.dc.html", "4 · Setups: harness, model and reasoning in one row", b4))

# H5 · Harness as a detail of the model
ex5 = f'<div style="display:flex;flex-direction:column;gap:8px;margin:10px 0 2px 25px"><div style="display:flex;align-items:center;gap:10px"><span class="sm" style="width:64px">Runs in</span><div class="seg" style="flex:1"><span>{pi(14)}Pi</span><span class="s">{spark(12)}Claude Code</span></div></div><div style="display:flex;align-items:center;gap:10px"><span class="sm" style="width:64px">Reasoning</span><div class="seg" style="flex:1">{segs("Medium")}</div></div></div>'
rows5 = (row("Opus 5.5", "Deep reasoning and long tasks", True, extra=ex5) + row("Sonnet 5.5", "Fast and capable")
         + row("DeepSeek V4.1 Flash", "Only in Pi", logo_p="deepseek") + row("GPT-5.5", "Only in Pi", logo_p="openai"))
p5 = f'<div class="panel" role="dialog" aria-label="Choose model" style="right:72px;bottom:72px;width:460px">{SEARCH_ROW}<div style="padding:4px 0 8px">{rows5}</div></div>'
b5 = scene(p5 + composer(model_button(open_=True)),
    "You only ever pick a model. The chosen row opens to show where it can run and how hard it thinks; a model only one harness runs just says so. One decision, with the rest tucked under it.")
boards.append(("HarnessInRow.dc.html", "5 · Harness tucked under the chosen model", b5))

# H6 · A sentence of small choices
def word(t, strong=False, open_=False):
    bg = "background:rgba(255,255,255,0.08);" if open_ else ""
    return f'<span style="display:inline-flex;align-items:center;height:28px;padding:0 6px;border-radius:7px;{bg}color:{"#ECE9E3" if strong else "#A19D95"};font-weight:{500 if strong else 400};text-decoration:{"none" if open_ else "underline"};text-decoration-color:rgba(255,255,255,0.14);text-underline-offset:5px">{t}</span>'
sent = f'<span style="display:inline-flex;align-items:center;gap:2px;font-size:13px;color:#6E6B65">{logo("anthropic",13)}&nbsp;{word("Opus 5.5",True)}{word("thinking medium")}<span style="padding:0 2px">in</span>{word(spark(12)+"&nbsp;Claude Code",True,True)}</span>'
menu6 = f'''<div class="menu" style="right:118px;bottom:74px;width:230px">
  <div class="mi">{pi(16)}Pi</div>
  <div class="mi hi">{spark(14)}Claude Code{CHK}</div>
</div>'''
b6 = scene(menu6 + composer(sent),
    "No panel of layers at all. The setting reads as a sentence, and each part is its own small menu: tap the model for models, tap Claude Code for harnesses. You only ever see one short list at a time.")
boards.append(("HarnessSentence.dc.html", "6 · A sentence, each part its own small menu", b6))

import json
WHY = {b[0]: w for b, w in zip(boards, LAST_WHY)}
for name, title, body in boards:
    open(os.path.join(OUT, name), "w").write(page(title, W, H, CSS, body))
json.dump(WHY, open(os.path.join(OUT, "..", "harness-why.json"), "w"))
print("\n".join(b[0] for b in boards))
