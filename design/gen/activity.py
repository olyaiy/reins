"""Chat · tool calls and thinking: how the agent's work shows up in a reply.

One scenario throughout: the person asks whether Nous Research offers an
account sign-in instead of API keys. The agent thinks, searches the code,
reads a file, looks things up on the web, thinks again, runs a command,
then answers. Shapes match Pi: thinking blocks, toolCall {name, arguments}
and toolResult messages.
"""
import sys, os
sys.path.insert(0, os.path.dirname(__file__))
from common import *
OUT = sys.argv[1]
W, H = 1180, 820
MONO = "'SF Mono', ui-monospace, Menlo, monospace"

# Icons
SPARK = '<path d="M12 3.5c.5 4.2 3.8 7.5 8 8-4.2.5-7.5 3.8-8 8-.5-4.2-3.8-7.5-8-8 4.2-.5 7.5-3.8 8-8z"></path>'
DOC = '<path d="M7 3.5h7l4 4V20a.5.5 0 01-.5.5h-10.5a.5.5 0 01-.5-.5V4a.5.5 0 01.5-.5z"></path><path d="M14 3.5V8h4M9 12.5h6M9 16h6"></path>'
PEN = '<path d="M4 20l1-4.5L15.5 5a2.1 2.1 0 013 3L8 18.5z"></path><path d="M13.5 7l3 3"></path>'
TERM = '<rect x="3" y="4.5" width="18" height="15" rx="2.5"></rect><path d="M7 9.5l3 2.5-3 2.5M12.5 15h4.5"></path>'
GREP = '<circle cx="10.5" cy="10.5" r="6"></circle><path d="M19.5 19.5l-4.7-4.7M8 10.5h5"></path>'
GLOBE = '<circle cx="12" cy="12" r="8.5"></circle><path d="M3.5 12h17M12 3.5c2.5 2.6 3.5 5.4 3.5 8.5s-1 5.9-3.5 8.5c-2.5-2.6-3.5-5.4-3.5-8.5s1-5.9 3.5-8.5z"></path>'
PAGE = '<rect x="3.5" y="4" width="17" height="16" rx="2.5"></rect><path d="M3.5 8.5h17"></path><circle cx="6.3" cy="6.3" r=".4"></circle>'
CHEVR = '<path d="M9 6l6 6-6 6"></path>'
CHEVD = '<path d="M6 9l6 6 6-6"></path>'
UP = '<path d="M12 19V5M6 11l6-6 6 6"></path>'
STOP = '<rect x="7" y="7" width="10" height="10" rx="2"></rect>'
XMARK = '<path d="M7 7l10 10M17 7L7 17"></path>'
PANEL = '<rect x="3.5" y="4.5" width="17" height="15" rx="2.5"></rect><path d="M14.5 4.5v15"></path>'
CLOCK = '<circle cx="12" cy="12" r="8.5"></circle><path d="M12 7.5V12l3 2"></path>'
COPY = '<rect x="8" y="8" width="12" height="12" rx="2.5"></rect><path d="M16 8V5.5A1.5 1.5 0 0014.5 4h-9A1.5 1.5 0 004 5.5v9A1.5 1.5 0 005.5 16H8"></path>'

# The steps, in order. kind, icon, verb, target, meta, seconds
STEPS = [
    ("think", SPARK, "Thought", "", "3 s", 3,
     "They want to know if Nous has an account sign-in, like ChatGPT does for Codex, instead of pasting an API key. I'll check what Reins does today, then Nous's own docs."),
    ("grep", GREP, "Searched", "“nous”", "3 files", 0.2, None),
    ("read", DOC, "Read", "NousResearch.swift", "121 lines", 0.1, None),
    ("web", GLOBE, "Searched the web", "nous portal sign in oauth", "8 results", 2.4, None),
    ("fetch", PAGE, "Opened", "portal.nousresearch.com/docs", "", 1.1, None),
    ("think", SPARK, "Thought", "", "2 s", 2,
     "The docs only describe API keys from the portal. Nothing about signing in from another app. I'll check whether an authorize endpoint exists before saying no."),
    ("bash", TERM, "Ran", "curl -sI …/oauth/authorize", "404 · 0.4 s", 0.4, None),
]
ANSWER = [
    "<b>Not today.</b> Nous Research only hands out API keys, from the Nous Portal. There's no “Sign in with Nous” that another app can use, the way ChatGPT works for Codex.",
    "So Reins keeps the key route for Nous: paste a key once and it's stored in the Keychain. With OpenRouter connected, the Hermes models also show up there without any key.",
]

CSS = f"""
.st{{display:flex;align-items:center;gap:9px;height:30px;padding:0 8px;margin:0 -8px;border-radius:8px;font-size:13px;color:#A19D95}}
.st .ic{{display:inline-flex;color:#86827A;width:16px;justify-content:center}}
.st .vb{{color:#CFCBC4;font-weight:500}}
.tg{{font-family:{MONO};font-size:12px;color:#A19D95;white-space:nowrap;overflow:hidden;text-overflow:ellipsis}}
.st .mt{{margin-left:auto;font-size:11.5px;color:#6E6B65;white-space:nowrap}}
.st.hov{{background:rgba(255,255,255,0.05)}}
.st.hov .mt{{color:#8C8880}}
.th{{font-size:13px;line-height:1.6;color:#8C8880}}
.well{{background:#161514;border-radius:10px;box-shadow:inset 0 0 0 1px rgba(255,255,255,0.05);font-family:{MONO};font-size:11.5px;line-height:1.65;color:#A19D95;padding:10px 12px;overflow:hidden}}
.ans{{font-size:15px;line-height:1.65;color:#E4E1DB}}
.ans p{{margin:0 0 12px}}
.ans b{{color:#FFFFFF;font-weight:600}}
.why{{position:absolute;left:28px;top:84px;width:150px;font-size:12px;line-height:1.55;color:#8C8880}}
.shimmer{{background:linear-gradient(90deg,#6E6B65 0%,#ECE9E3 45%,#6E6B65 90%);-webkit-background-clip:text;background-clip:text;color:transparent}}
.spin{{width:12px;height:12px;border-radius:50%;border:1.6px solid rgba(255,255,255,0.12);border-top-color:#ECE9E3;display:inline-block;box-sizing:border-box}}
.add{{color:#9BC59D;background:rgba(120,190,120,0.08)}}
.del{{color:#D99A92;background:rgba(220,110,100,0.08)}}
"""

def ic(d, size=14, sw=1.7):
    return icon(d, size, sw)

def step_row(s, hov=False, open_=False, live=False, show_meta=True):
    kind, d, verb, tgt, meta, secs, _ = s
    lead = '<span class="spin"></span>' if live else ic(d)
    chev = f'<span style="display:inline-flex;color:#6E6B65;margin-left:4px">{ic(CHEVD if open_ else CHEVR,11,2.4)}</span>' if hov or open_ else ''
    if kind == "think":
        txt = f'<span class="shimmer" style="font-weight:500">Thinking</span>' if live else f'<span style="color:#8C8880">Thought for {meta}</span>'
        return f'<div class="st{" hov" if hov else ""}"><span class="ic">{lead}</span>{txt}{chev}</div>'
    vb = f'<span class="vb{" shimmer" if live else ""}">{verb}</span>'
    mt = f'<span class="mt">{meta}</span>' if show_meta and meta and not live else ''
    return f'<div class="st{" hov" if hov else ""}"><span class="ic">{lead}</span>{vb}<span class="tg">{tgt}</span>{chev}{mt}</div>'

def thinking_text(s, live=False):
    t = s[6]
    if live:
        t = t[:118] + '<span style="display:inline-block;width:7px;height:13px;background:#8C8880;vertical-align:-2px;margin-left:1px;border-radius:1px"></span>'
    return f'<div class="th" style="padding:2px 0 8px 25px">{t}</div>'

def user_bubble(top):
    return f'''<div style="position:absolute;right:{(W-COLW)//2}px;top:{top}px;max-width:520px;padding:11px 15px;border-radius:16px;background:#2A2927;font-size:15px;line-height:1.5;color:#ECE9E3">Does Nous Research have a sign-in with a Nous or Hermes account, instead of API keys?</div>'''

def composer(live=False):
    stop = '<svg width="12" height="12" viewBox="0 0 12 12" aria-hidden="true"><rect x="1" y="1" width="10" height="10" rx="2.5" fill="currentColor"></rect></svg>'
    btn = (f'<span style="width:32px;height:32px;border-radius:10px;background:#ECE9E3;display:inline-flex;align-items:center;justify-content:center;color:#1D1C1B">{stop}</span>' if live
           else f'<span style="width:32px;height:32px;border-radius:10px;background:#32312E;display:inline-flex;align-items:center;justify-content:center;color:#807C75">{icon(UP,15,2.6)}</span>')
    ph = "Queue a message, or ⌘↩ to steer" if live else "Reply"
    return f'''<div style="position:absolute;left:{(W-COLW)//2-10}px;width:{COLW+20}px;bottom:22px;display:flex;align-items:center;gap:6px;padding:6px;border-radius:16px;background:#272624;box-sizing:border-box">
    <span style="width:32px;height:32px;display:inline-flex;align-items:center;justify-content:center;color:#A19D95">{icon(PLUS,16,1.9)}</span>
    <span style="flex:1;font-size:15px;color:#807C75">{ph}</span>
    <span style="display:inline-flex;align-items:center;gap:7px;height:32px;padding:0 10px;font-size:13px;font-weight:500;color:#A19D95">{logo("deepseek",14)}DeepSeek V4.1 Flash<span style="color:#6E6B65">High</span></span>
    {btn}</div>'''

COLW = 640
def scene(body, why, title="Nous sign-in", extra=""):
    return f'''<div style="width:{W}px;height:{H}px;background:#141413;font-family:{FONT};color:#ECE9E3;position:relative;overflow:hidden">
  <div style="position:absolute;inset:8px;background:#1D1C1B;border-radius:14px"></div>
  <div style="position:absolute;left:24px;top:22px;font-size:13px;font-weight:600;color:#CFCBC4">{title}</div>
  {body}
  {extra}
  <div class="why">{why}</div>
</div>'''

def col(top, inner, left=None, width=COLW):
    left = (W - width) // 2 if left is None else left
    return f'<div style="position:absolute;left:{left}px;top:{top}px;width:{width}px">{inner}</div>'

def answer(n=2):
    return '<div class="ans">' + ''.join(f'<p>{p}</p>' for p in ANSWER[:n]) + '</div>'

def stack_icons(steps, size=13):
    return ''.join(f'<span style="display:inline-flex;color:#86827A">{ic(s[1],size)}</span>' for s in steps)

def summary_row(open_=False, hov=False, label="Worked for 9 s"):
    chev = ic(CHEVD if open_ else CHEVR, 11, 2.4)
    return f'''<div class="st{" hov" if hov else ""}"><span style="color:#CFCBC4;font-weight:500">{label}</span>
      <span style="display:inline-flex;gap:7px;margin-left:4px">{stack_icons(STEPS)}</span>
      <span style="display:inline-flex;color:#6E6B65">{chev}</span>
      <span class="mt">2 thoughts · 5 tools</span></div>'''

# ───────────────────────── Proposal ─────────────────────────

# A1 · Live
a1 = (step_row(STEPS[0]) + ''.join(step_row(s) for s in STEPS[1:5])
      + step_row(STEPS[5], live=True) + thinking_text(STEPS[5], live=True))
A1 = scene(user_bubble(70) + col(168, a1) + composer(live=True),
           "While it works, every step gets one quiet line: an icon for the kind of step, a verb, and what it touched. The step under way shimmers; thinking streams in grey right beneath it.")

# A2 · Finished: folded into one line, answer below
a2 = f'<div style="margin-bottom:14px">{summary_row(hov=True)}</div>' + answer()
A2 = scene(user_bubble(70) + col(168, a2) + composer(),
           "When the reply finishes, the steps fold into one line: how long it took, and a strip of icons, one per step. The answer reads clean. Click the line to see the steps again.")

# A3 · Opened: steps shown, two opened for detail
read_well = f'''<div class="well" style="margin:2px 0 8px 25px"><div style="display:flex;color:#6E6B65;margin-bottom:4px;font-family:{FONT};font-size:11.5px"><span>Sources/ReinsCore/NousResearch.swift</span><span style="margin-left:auto">lines 11–18</span></div>
<span style="color:#6E6B65">11</span>&nbsp;&nbsp;enum NousResearch {{<br><span style="color:#6E6B65">12</span>&nbsp;&nbsp;&nbsp;&nbsp;&nbsp;&nbsp;static let provider = "nous"<br><span style="color:#6E6B65">13</span>&nbsp;&nbsp;&nbsp;&nbsp;&nbsp;&nbsp;static let baseURL = URL(string: "https://inference-api…<br><span style="color:#6E6B65">14</span>&nbsp;&nbsp;&nbsp;&nbsp;&nbsp;&nbsp;<span style="color:#6E6B65">// With a Nous Portal key, a `nous` provider points at…</span></div>'''
bash_well = f'''<div class="well" style="margin:2px 0 8px 25px"><span style="color:#6E6B65">$</span> curl -sI https://portal.nousresearch.com/oauth/authorize<br><span style="color:#D99A92">HTTP/2 404</span><br>content-type: text/html; charset=utf-8<br><span style="color:#6E6B65">exit 0 · 0.4 s</span></div>'''
a3 = (f'<div style="margin-bottom:6px">{summary_row(open_=True)}</div>'
      f'<div style="padding-left:0">'
      + step_row(STEPS[0], open_=True) + thinking_text(STEPS[0])
      + step_row(STEPS[1]) + step_row(STEPS[2], open_=True) + read_well
      + step_row(STEPS[3]) + step_row(STEPS[4]) + step_row(STEPS[5])
      + step_row(STEPS[6], open_=True, hov=True) + bash_well + '</div>'
      + f'<div style="margin-top:12px">{answer(1)}</div>')
A3 = scene(user_bubble(44) + col(132, a3) + composer(),
           "Opened up. Any line opens in place: thinking shows its words, a read shows the lines it saw, a command shows its output. Wells are darker so they sit below the reply, not on top of it.")

# ───────────────────────── Variations ─────────────────────────

# V1 · Timeline: a thread with a node per step
def node(s, live=False, last=False):
    kind, d, verb, tgt, meta, secs, txt = s
    dot = ('<span class="spin" style="width:14px;height:14px"></span>' if live else
           f'<span style="display:inline-flex;color:{"#8C8880" if kind=="think" else "#CFCBC4"}">{ic(d,13)}</span>')
    nodec = f'<span style="position:absolute;left:0;top:3px;width:26px;height:26px;border-radius:9px;background:{"transparent" if kind=="think" else "#272624"};{"box-shadow:inset 0 0 0 1px rgba(255,255,255,0.10);" if kind=="think" else ""}display:inline-flex;align-items:center;justify-content:center">{dot}</span>'
    if kind == "think":
        body = f'<div style="font-size:13px;color:#8C8880;line-height:1.55;padding-top:6px"><span class="{"shimmer" if live else ""}" style="color:#A19D95;font-weight:500">{"Thinking" if live else "Thought for " + meta}</span><div style="margin-top:2px">{txt if not live else txt[:90] + "…"}</div></div>'
    else:
        body = f'<div style="display:flex;align-items:center;gap:8px;height:32px;font-size:13px"><span style="color:#CFCBC4;font-weight:500">{verb}</span><span style="font-family:{MONO};font-size:12px;color:#A19D95">{tgt}</span><span style="margin-left:auto;font-size:11.5px;color:#6E6B65">{meta}</span></div>'
    line = '' if last else '<span style="position:absolute;left:12.5px;top:31px;bottom:-3px;width:1px;background:rgba(255,255,255,0.09)"></span>'
    return f'<div style="position:relative;padding:0 0 6px 40px;min-height:32px">{line}{nodec}{body}</div>'
v1 = ''.join(node(s, last=False) for s in STEPS[:5]) + node(STEPS[5], live=True, last=True)
V1 = scene(user_bubble(70) + col(168, v1) + composer(live=True),
           "A thread down the left joins every step. Tools sit in filled squares, thinking in hollow ones, so you can see the rhythm of think, act, think at a glance.")

# V2 · Chips that flow like a sentence
def chip(s, live=False):
    kind, d, verb, tgt, meta, *_ = s
    lead = '<span class="spin" style="width:11px;height:11px"></span>' if live else ic(d, 12)
    label = tgt if kind != "think" else ("Thinking" if live else meta)
    return f'<span style="display:inline-flex;align-items:center;gap:6px;height:26px;padding:0 9px;border-radius:7px;background:rgba(255,255,255,0.055);font-size:12px;color:#BDB9B1;margin:0 4px 6px 0;font-family:{MONO if kind!="think" else FONT}">{lead}<span class="{"shimmer" if live else ""}">{label}</span></span>'
v2 = (f'<div class="th" style="margin-bottom:8px">{STEPS[0][6]}</div>'
      + '<div>' + ''.join(chip(s) for s in STEPS[1:5]) + '</div>'
      + f'<div class="th" style="margin:6px 0 8px">{STEPS[5][6]}</div>'
      + '<div>' + chip(STEPS[6]) + '</div>'
      + f'<div style="margin-top:18px">{answer()}</div>')
V2 = scene(user_bubble(70) + col(168, v2) + composer(),
           "Thinking stays as plain grey prose, and tool calls are small tags between the thoughts, so the reply reads like a story of what it did. Click a tag for its details.")

# V3 · Side panel: one line in the chat, the steps beside it
v3chat = f'<div style="margin-bottom:14px"><div class="st hov" style="background:rgba(255,255,255,0.08)"><span class="ic">{ic(CLOCK)}</span><span class="vb">7 steps · 9 s</span><span style="display:inline-flex;gap:7px;margin-left:6px">{stack_icons(STEPS,12)}</span><span class="mt" style="color:#CFCBC4;display:inline-flex;align-items:center;gap:5px">{ic(PANEL,13)}Open</span></div></div>' + answer()
panel_rows = ''
for i, s in enumerate(STEPS):
    t = sum(x[5] for x in STEPS[:i])
    panel_rows += f'<div style="display:flex;align-items:flex-start;gap:10px;padding:8px 10px;border-radius:8px;{"background:rgba(255,255,255,0.06);" if i==6 else ""}"><span style="display:inline-flex;color:#86827A;margin-top:1px">{ic(s[1],14)}</span><div style="flex:1;min-width:0"><div style="font-size:12.5px;color:#CFCBC4;font-weight:500">{s[2] if s[0]!="think" else "Thought for " + s[4]}</div><div style="font-size:11.5px;color:#86827A;{"font-family:" + MONO + ";" if s[0]!="think" else ""}white-space:nowrap;overflow:hidden;text-overflow:ellipsis">{s[3] if s[0]!="think" else s[6][:44] + "…"}</div></div><span style="font-size:11px;color:#6E6B65;font-variant-numeric:tabular-nums">{t:.1f}s</span></div>'
panel = f'''<div style="position:absolute;right:16px;top:16px;bottom:16px;width:330px;background:#191817;border-radius:12px;box-shadow:inset 0 0 0 1px rgba(255,255,255,0.06);padding:12px 8px;box-sizing:border-box">
  <div style="display:flex;align-items:center;gap:8px;padding:0 10px 10px;font-size:13px;font-weight:600;color:#ECE9E3">{ic(CLOCK)}Activity<span style="margin-left:auto;color:#6E6B65">{ic(XMARK,13,2)}</span></div>
  {panel_rows}
  <div class="well" style="margin:6px 10px 0"><span style="color:#6E6B65">$</span> curl -sI …/oauth/authorize<br><span style="color:#D99A92">HTTP/2 404</span><br><span style="color:#6E6B65">0.4 s</span></div>
</div>'''
V3 = scene(f'<div style="position:absolute;left:220px;top:70px;width:560px">' +
           f'<div style="display:flex;justify-content:flex-end;margin-bottom:22px"><div style="max-width:420px;padding:11px 15px;border-radius:16px;background:#2A2927;font-size:15px;line-height:1.5">Does Nous Research have a sign-in with a Nous or Hermes account, instead of API keys?</div></div>' + v3chat + '</div>' + panel
           + f'<div style="position:absolute;left:210px;width:580px;bottom:22px;display:flex;align-items:center;gap:6px;padding:6px;border-radius:16px;background:#272624;box-sizing:border-box"><span style="width:32px;height:32px;display:inline-flex;align-items:center;justify-content:center;color:#A19D95">{icon(PLUS,16,1.9)}</span><span style="flex:1;font-size:15px;color:#807C75">Reply</span><span style="display:inline-flex;align-items:center;gap:7px;height:32px;padding:0 10px;font-size:13px;font-weight:500;color:#A19D95">{logo("deepseek",14)}DeepSeek V4.1 Flash</span><span style="width:32px;height:32px;border-radius:10px;background:#32312E;display:inline-flex;align-items:center;justify-content:center;color:#807C75">{icon(UP,15,2.6)}</span></div>',
           "The chat keeps one line per reply. Open it and the steps move into the side panel, with a timeline and the selected step's output, while the conversation stays readable.")

# V4 · Narrated: steps told as a sentence, nouns are links
lk = lambda t, m=False: f'<span style="color:#CFCBC4;border-bottom:1px dashed rgba(255,255,255,0.22);{"font-family:" + MONO + ";font-size:12.5px;" if m else ""}">{t}</span>'
v4 = f'''<div style="font-size:13.5px;line-height:1.75;color:#8C8880;margin-bottom:16px;padding-left:12px;box-shadow:inset 2px 0 0 rgba(255,255,255,0.08)">
<span style="display:inline-flex;vertical-align:-2px;margin-right:6px">{ic(SPARK,13)}</span>Thought about what “sign-in” would mean here, then searched the code for {lk("“nous”", True)}, read {lk("NousResearch.swift", True)}, searched the web and opened {lk("Nous's API docs")}. Thought again, and checked {lk("the authorize address", False)} with curl: <span style="color:#D99A92">404</span>.
<div style="font-size:11.5px;color:#6E6B65;margin-top:4px">9 seconds · 2 thoughts · 5 tools</div></div>''' + answer()
V4 = scene(user_bubble(70) + col(168, v4) + composer(),
           "The steps are told as one short paragraph, the way a person would report back. Each underlined thing opens what was seen there. The least visual, the most readable.")

# V5 · Console: dense, monospaced, timed
v5rows = ''
for i, s in enumerate(STEPS):
    t = sum(x[5] for x in STEPS[:i])
    if s[0] == "think":
        line = f'<span style="color:#6E6B65">thinking</span>  <span style="color:#8C8880;font-family:{FONT};font-size:12px">{s[6][:70]}…</span>'
    else:
        line = f'<span style="color:#CFCBC4">{s[0]:<8}</span>  {s[3]}  <span style="color:#6E6B65">{s[4]}</span>'
    ok = f'<span style="color:{"#9BC59D" if s[0]!="bash" else "#D99A92"}">{"●" if s[0]!="think" else "○"}</span>'
    v5rows += f'<div style="display:flex;gap:12px;white-space:pre;{"background:rgba(255,255,255,0.04);margin:0 -12px;padding:0 12px;" if i==6 else ""}"><span style="color:#5E5B55;width:38px;text-align:right">{t:4.1f}s</span>{ok}<span style="overflow:hidden;text-overflow:ellipsis">{line}</span></div>'
v5 = f'<div class="well" style="font-size:12px;line-height:2;padding:8px 12px;margin-bottom:16px">{v5rows}</div>' + answer()
V5 = scene(user_bubble(70) + col(168, v5) + composer(),
           "For people who want to see everything. A compact log with times since the start, one line per step, green or red dots for how it went. Dense, but it never hides anything.")

# V6 · Deck: while working, only the latest step, earlier ones stacked behind
def deckcard(off, op):
    return f'<div style="position:absolute;left:{off*10}px;right:{off*10}px;top:{-off*7}px;height:44px;border-radius:12px;background:#262523;opacity:{op};box-shadow:inset 0 0 0 1px rgba(255,255,255,0.05)"></div>'
v6 = f'''<div style="position:relative;height:150px;margin-top:22px">
  {deckcard(2,0.45)}{deckcard(1,0.8)}
  <div style="position:relative;border-radius:12px;background:#2A2927;box-shadow:inset 0 0 0 1px rgba(255,255,255,0.07),0 8px 24px rgba(0,0,0,0.3);padding:12px 14px">
    <div style="display:flex;align-items:center;gap:9px;font-size:13px"><span class="spin"></span><span class="shimmer" style="font-weight:600">Thinking</span><span style="margin-left:auto;font-size:11.5px;color:#6E6B65">step 6 · 7 s</span></div>
    <div class="th" style="margin-top:6px">{STEPS[5][6][:118]}…</div>
  </div>
  <div style="display:flex;align-items:center;gap:8px;margin-top:12px;font-size:12px;color:#6E6B65">{stack_icons(STEPS[:5],12)}<span style="margin-left:4px">5 earlier steps</span></div>
</div>'''
V6 = scene(user_bubble(70) + col(168, v6) + composer(live=True),
           "While it works, only what's happening now is shown, on top of a small stack of what came before. Calm to watch on long runs. When it finishes, it folds to one line like the main design.")

files = {
    "Work1Live.dc.html": ("Steps · while it works", A1),
    "Work2Done.dc.html": ("Steps · folded when done", A2),
    "Work3Open.dc.html": ("Steps · opened for detail", A3),
    "Work4Thread.dc.html": ("Steps · thread", V1),
    "Work5Tags.dc.html": ("Steps · tags between thoughts", V2),
    "Work6Panel.dc.html": ("Steps · side panel", V3),
    "Work7Told.dc.html": ("Steps · told as a sentence", V4),
    "Work8Log.dc.html": ("Steps · log", V5),
    "Work9Deck.dc.html": ("Steps · deck", V6),
}
for n, (t, b) in files.items():
    open(os.path.join(OUT, n), "w").write(page(t, W, H, CSS, b))
print("ok", list(files))

# ───────────────────────── Round 2 ─────────────────────────
# Threads done better, folding with no box, and a live state that reads as live.
AMBER = "#E8C547"
BG = "#1D1C1B"

def live_header(secs="7 s", now="Thinking"):
    return f'''<div style="display:flex;align-items:center;gap:9px;height:28px;margin-bottom:6px;font-size:13px">
      <span style="position:relative;width:16px;display:inline-flex;justify-content:center"><span style="width:7px;height:7px;border-radius:50%;background:{AMBER};box-shadow:0 0 0 4px rgba(232,197,71,0.16)"></span></span>
      <span style="color:#ECE9E3;font-weight:600">Working</span><span style="color:#6E6B65;font-variant-numeric:tabular-nums">{secs}</span>
      <span style="color:#6E6B65">·</span><span style="color:#A19D95">{now}</span>
      <span class="mt" style="margin-left:auto;font-size:11.5px;color:#6E6B65">step 6</span></div>'''

def amber_spin(size=12):
    return f'<span style="width:{size}px;height:{size}px;border-radius:50%;border:1.6px solid rgba(232,197,71,0.22);border-top-color:{AMBER};display:inline-block;box-sizing:border-box"></span>'

# R1 · Hairline thread, icons sit on the line
def hair(steps, live_last=False, open_think=None):
    out = ''
    n = len(steps)
    for i, s in enumerate(steps):
        kind, d, verb, tgt, meta, secs, txt = s
        live = live_last and i == n - 1
        last = i == n - 1
        mark = amber_spin(12) if live else f'<span style="display:inline-flex;color:{"#8C8880" if kind=="think" else "#BDB9B1"}">{ic(d,13)}</span>'
        seg_col = f'linear-gradient({AMBER}00, {AMBER}99)' if (live_last and i == n - 2) else 'rgba(255,255,255,0.14)'
        line = '' if last else f'<span style="position:absolute;left:8px;top:21px;bottom:-4px;width:1px;background:{seg_col}"></span>'
        if kind == "think":
            head = f'<span class="{"shimmer" if live else ""}" style="color:{"#ECE9E3" if live else "#8C8880"};{"font-weight:600" if live else ""}">{"Thinking" if live else "Thought for " + meta}</span>'
            body = f'<div class="th" style="margin-top:1px">{txt[:118] + "…" if live else (txt if open_think == i else "")}</div>' if (live or open_think == i) else ''
        else:
            head = f'<span style="color:#CFCBC4;font-weight:500">{verb}</span> <span class="tg" style="margin-left:6px">{tgt}</span><span class="mt" style="margin-left:auto;font-size:11.5px;color:#6E6B65">{meta}</span>'
            body = ''
        out += f'''<div style="position:relative;padding:0 0 8px 28px">{line}
          <span style="position:absolute;left:0;top:3px;width:17px;height:17px;display:inline-flex;align-items:center;justify-content:center;background:{BG}">{mark}</span>
          <div style="display:flex;align-items:center;min-height:22px;font-size:13px">{head}</div>{body}</div>'''
    return out
R1 = scene(user_bubble(70) + col(168, live_header() + hair(STEPS[:6], live_last=True)) + composer(live=True),
           "The thread is a hairline and the icons sit right on it, no boxes. The stretch leading to the step under way warms to amber, so your eye lands on what's happening now.")

# R2 · Thoughts own the steps: each thought branches into the tools it led to
def branch(thought, tools, live=False, live_tool=None, end=False):
    kind, d, verb, tgt, meta, secs, txt = thought
    mark = amber_spin(12) if live else f'<span style="display:inline-flex;color:#A19D95">{ic(SPARK,13)}</span>'
    head = (f'<span class="shimmer" style="font-weight:600">Thinking</span>' if live else f'<span style="color:#A19D95;font-weight:500">Thought for {meta}</span>')
    rows = ''
    for j, t in enumerate(tools):
        lt = live_tool == j
        tm = amber_spin(11) if lt else f'<span style="display:inline-flex;color:#BDB9B1">{ic(t[1],12)}</span>'
        rows += f'''<div style="position:relative;display:flex;align-items:center;gap:8px;height:26px;padding-left:22px;font-size:13px">
          <span style="position:absolute;left:2px;top:-6px;width:12px;height:19px;border-left:1px solid rgba(255,255,255,0.10);border-bottom:1px solid rgba(255,255,255,0.10);border-bottom-left-radius:7px"></span>
          {tm}<span style="color:#CFCBC4;font-weight:500">{t[2]}</span><span class="tg">{t[3]}</span><span class="mt" style="margin-left:auto;font-size:11.5px;color:#6E6B65">{t[4]}</span></div>'''
    body = f'<div class="th" style="margin:1px 0 4px;{"" if live else "white-space:nowrap;overflow:hidden;text-overflow:ellipsis"}">{txt[:120] + "…" if live else txt}</div>'
    trunk = '' if end else '<span style="position:absolute;left:8px;top:22px;bottom:-4px;width:1px;background:rgba(255,255,255,0.10)"></span>'
    return f'''<div style="position:relative;padding:0 0 10px 28px">{trunk}
      <span style="position:absolute;left:0;top:3px;width:17px;height:17px;display:inline-flex;align-items:center;justify-content:center;background:{BG}">{mark}</span>
      <div style="display:flex;align-items:center;min-height:22px;font-size:13px">{head}</div>{body}
      <div style="margin-top:4px">{rows}</div></div>'''
r2 = live_header("8 s", "Running curl") + branch(STEPS[0], STEPS[1:5]) + branch(STEPS[5], STEPS[6:7], live_tool=0, end=True)
R2 = scene(user_bubble(70) + col(168, r2) + composer(live=True),
           "Multi-step reasoning as a tree: each thought sits on the main thread and the tools it led to branch off beneath it. You see why each tool ran, not just that it ran.")

# R3 · The thread in the margin: step text lines up with the answer
r3 = hair(STEPS, open_think=0)
R3 = scene(user_bubble(56) + f'<div style="position:absolute;left:{(W-COLW)//2 - 28}px;top:140px;width:{COLW + 28}px">' + r3 + f'<div style="padding-left:28px;margin-top:10px">{answer()}</div></div>' + composer(),
           "The thread moves into the margin, so step text starts exactly where the answer starts. Opened after the reply: the first thought is shown, everything else stays one line.")

# R4 · Folded, no box at all
def folded(label="Worked for 9 s", hov=False, steps=None):
    steps = steps or STEPS
    c = "#ECE9E3" if hov else "#A19D95"
    return f'''<div style="display:flex;align-items:center;gap:10px;height:26px;font-size:13px">
      <span style="color:{c};font-weight:500">{label}</span>
      <span style="display:inline-flex;gap:8px;{"opacity:1" if hov else "opacity:.75"}">{stack_icons(steps,12)}</span>
      <span style="display:inline-flex;color:{c}">{ic(CHEVR,11,2.4)}</span></div>'''
r4 = (f'<div style="margin-bottom:16px">{folded(hov=True)}</div>' + answer()
      + f'<div style="margin-top:34px;display:flex;justify-content:flex-end"><div style="max-width:420px;padding:11px 15px;border-radius:16px;background:#2A2927;font-size:15px;line-height:1.5">Could the Hermes models still come through OpenRouter?</div></div>'
      + f'<div style="margin-top:22px;margin-bottom:14px">{folded("Worked for 3 s", steps=[STEPS[0], STEPS[3]])}</div>'
      + '<div class="ans"><p>Yes. With OpenRouter connected they appear under OpenRouter in the picker, priced per token, no Nous key needed.</p></div>')
R4 = scene(user_bubble(70) + col(168, r4) + composer(),
           "Done replies keep one plain line: time, a string of step icons, a chevron. No box, no fill, not even on hover; pointing at it just brightens the text. Two replies show how quiet it stays down a long chat.")

# R5 · The thread folds into beads
def beads(label="9 s"):
    b = ''
    for i, s in enumerate(STEPS):
        b += f'<span style="display:inline-flex;align-items:center;justify-content:center;width:18px;height:18px;background:{BG};color:{"#8C8880" if s[0]=="think" else "#BDB9B1"};position:relative;z-index:1">{ic(s[1],12)}</span>'
        if i < len(STEPS) - 1:
            b += '<span style="width:14px;height:1px;background:rgba(255,255,255,0.14)"></span>'
    return f'''<div style="display:flex;align-items:center;gap:0;height:26px">{b}
      <span style="margin-left:12px;font-size:12px;color:#8C8880">{label}</span><span style="display:inline-flex;color:#6E6B65;margin-left:6px">{ic(CHEVR,11,2.4)}</span></div>'''
r5 = f'<div style="margin-bottom:16px">{beads()}</div>' + answer()
R5 = scene(user_bubble(70) + col(168, r5) + composer(),
           "When the reply is done, the thread pulls tight into one short strand with every step strung on it, in order. Click the strand and it drops back down into the full thread.")

# R6 · Clearly working: the main design with a live header
r6 = (live_header() + step_row(STEPS[0]) + ''.join(step_row(s) for s in STEPS[1:5])
      + f'<div class="st"><span class="ic">{amber_spin(12)}</span><span class="shimmer" style="font-weight:600">Thinking</span></div>'
      + thinking_text(STEPS[5], live=True))
R6 = scene(user_bubble(70) + col(168, r6) + composer(live=True),
           "The main design, made unmistakably live: a Working line on top with an amber dot, a running clock and what it's doing right now. The step under way spins in amber; finished steps stay grey.")

files2 = {
    "Work10Hairline.dc.html": ("Thread · hairline", R1),
    "Work11Tree.dc.html": ("Thread · thoughts own the steps", R2),
    "Work12Margin.dc.html": ("Thread · in the margin", R3),
    "Work13Folded.dc.html": ("Folded · no box", R4),
    "Work14Beads.dc.html": ("Folded · strand of beads", R5),
    "Work15Live.dc.html": ("Live · clearly working", R6),
}
for n, (t, b) in files2.items():
    open(os.path.join(OUT, n), "w").write(page(t, W, H, CSS, b))
print("ok", list(files2))

# ───────────────────────── Round 3 ─────────────────────────
# Thoughts own their tools, with less on screen. Folded lines drop the icons.
GROUPS = [(STEPS[0], STEPS[1:5]), (STEPS[5], STEPS[6:7])]
def gist(t):
    return t.split(". ")[0].rstrip(".") + "."
GUIDE = "rgba(255,255,255,0.08)"

def tool_line(t, live=False, meta=False, dim=False):
    lead = amber_spin(11) if live else f'<span style="display:inline-flex;color:#86827A">{ic(t[1],12)}</span>'
    m = f'<span style="margin-left:auto;font-size:11.5px;color:#6E6B65">{t[4]}</span>' if meta else ''
    return f'''<div style="display:flex;align-items:center;gap:8px;height:24px;font-size:12.5px;color:{"#8C8880" if dim else "#A19D95"}">
      {lead}<span style="color:{"#ECE9E3" if live else ("#A19D95" if dim else "#BDB9B1")}">{"Running" if live and t[2]=="Ran" else t[2]}</span><span class="tg" style="font-size:11.5px;color:#86827A">{t[3]}</span>{m}</div>'''

# C1 · The thought's own words lead; tools hang off one faint guide
def c1_group(th, tools, live_tool=None, last=False):
    rows = ''.join(tool_line(t, live=(live_tool == j)) for j, t in enumerate(tools))
    return f'''<div style="margin-bottom:{0 if last else 18}px">
      <div style="display:flex;align-items:baseline;gap:10px;font-size:13px;line-height:1.5">
        <span style="display:inline-flex;color:#8C8880;transform:translateY(2px)">{ic(SPARK,13)}</span>
        <span style="color:#A19D95">{gist(th[6])}</span><span style="margin-left:auto;font-size:11.5px;color:#6E6B65;white-space:nowrap">{th[4]}</span></div>
      <div style="margin:6px 0 0 6px;padding-left:16px;box-shadow:inset 1px 0 0 {GUIDE}">{rows}</div></div>'''
c1 = live_header("8 s", "Running curl") + c1_group(*GROUPS[0]) + c1_group(*GROUPS[1], live_tool=0, last=True)
C1 = scene(user_bubble(70) + col(168, c1) + composer(live=True),
           "Each thought is named by its own first sentence instead of “Thought for 3 s”. Its tools hang below on one faint guide: no elbows, no counts, smaller text. Reads like an outline.")

# C2 · Earlier thoughts fold to one line; only the current one is open
def c2_closed(th, tools):
    return f'''<div style="display:flex;align-items:center;gap:10px;height:28px;font-size:13px;color:#8C8880">
      <span style="display:inline-flex">{ic(SPARK,13)}</span><span style="color:#A19D95;white-space:nowrap;overflow:hidden;text-overflow:ellipsis;max-width:430px">{gist(th[6])}</span>
      <span style="color:#6E6B65;white-space:nowrap">then {len(tools)} tool{"s" if len(tools)!=1 else ""}</span><span style="display:inline-flex;color:#6E6B65">{ic(CHEVR,11,2.4)}</span></div>'''
c2 = (live_header("8 s", "Running curl") + c2_closed(*GROUPS[0])
      + f'<div style="height:10px"></div>' + c1_group(*GROUPS[1], live_tool=0, last=True))
C2 = scene(user_bubble(70) + col(168, c2) + composer(live=True),
           "Only the thought being worked on stays open. Earlier ones shrink to a single line, “… then 4 tools”, so a long run never grows into a wall. Click any line to open it.")

# C3 · Tools as one sentence under the thought
def c3_group(th, tools, live=False, last=False):
    parts = []
    for t in tools:
        parts.append(f'<span style="white-space:nowrap"><span style="display:inline-flex;vertical-align:-2px;color:#86827A;margin-right:5px">{amber_spin(11) if live and t is tools[-1] else ic(t[1],12)}</span><span style="color:#BDB9B1">{("running" if parts else "Running") if live and t is tools[-1] and t[2]=="Ran" else (t[2].lower() if parts else t[2])}</span> <span class="tg" style="font-size:11.5px;color:#86827A">{t[3]}</span></span>')
    line = '<span style="color:#5E5B55;margin:0 8px">·</span>'.join(parts)
    return f'''<div style="margin-bottom:{0 if last else 20}px">
      <div style="display:flex;align-items:baseline;gap:10px;font-size:13px;line-height:1.5"><span style="display:inline-flex;color:#8C8880;transform:translateY(2px)">{ic(SPARK,13)}</span><span style="color:#A19D95">{gist(th[6])}</span></div>
      <div style="margin:4px 0 0 23px;font-size:12.5px;line-height:1.9">{line}</div></div>'''
c3 = live_header("8 s", "Running curl") + c3_group(*GROUPS[0]) + c3_group(*GROUPS[1], live=True, last=True)
C3 = scene(user_bubble(70) + col(168, c3) + composer(live=True),
           "The least crowded: a thought, and under it one wrapped line of what it led to, separated by dots. No rows, no guides, nothing on the right edge.")

# C4 · Open after the reply: calm tree with the answer below
c4 = (f'<div style="margin-bottom:14px;display:flex;align-items:center;gap:10px;height:26px;font-size:13px"><span style="color:#ECE9E3;font-weight:500">Worked for 9 s</span><span style="display:inline-flex;color:#A19D95">{ic(CHEVD,11,2.4)}</span></div>'
      + c1_group(*GROUPS[0]) + c1_group(*GROUPS[1], last=True)
      + f'<div style="margin-top:22px">{answer(1)}</div>')
C4 = scene(user_bubble(56) + col(140, c4) + composer(),
           "The outline version opened after the reply. Two thoughts, the tools under each, then the answer. Nothing has a box; the guide lines are the only structure.")

# ── Folded, without an icon per tool ──
def fold_a(label, sub, hov=False):
    return f'''<div style="display:flex;align-items:center;gap:8px;height:26px;font-size:13px">
      <span style="color:{"#ECE9E3" if hov else "#A19D95"};font-weight:500">{label}</span>
      <span style="color:#6E6B65">{sub}</span><span style="display:inline-flex;color:{"#A19D95" if hov else "#6E6B65"}">{ic(CHEVR,11,2.4)}</span></div>'''
def chat2(fold1, fold2):
    return (f'<div style="margin-bottom:14px">{fold1}</div>' + answer()
      + f'<div style="margin-top:34px;display:flex;justify-content:flex-end"><div style="max-width:420px;padding:11px 15px;border-radius:16px;background:#2A2927;font-size:15px;line-height:1.5">Could the Hermes models still come through OpenRouter?</div></div>'
      + f'<div style="margin-top:22px;margin-bottom:14px">{fold2}</div>'
      + '<div class="ans"><p>Yes. With OpenRouter connected they appear under OpenRouter in the picker, priced per token, no Nous key needed.</p></div>')
C5 = scene(user_bubble(70) + col(168, chat2(fold_a("Worked for 9 s", "· 2 thoughts, 5 tools", hov=True), fold_a("Worked for 3 s", "· 1 thought, 1 tool"))) + composer(),
           "Folded to words only: how long, then how many thoughts and tools. No icons at all. The line brightens on hover and opens into the outline.")

def fold_b(text, secs):
    return f'''<div style="display:flex;align-items:center;gap:9px;height:26px;font-size:13px">
      <span style="display:inline-flex;color:#86827A">{ic(SPARK,13)}</span><span style="color:#A19D95">{text}</span>
      <span style="color:#6E6B65">{secs}</span><span style="display:inline-flex;color:#6E6B65">{ic(CHEVR,11,2.4)}</span></div>'''
C6 = scene(user_bubble(70) + col(168, chat2(fold_b("Checked the code and Nous's docs", "9 s"), fold_b("Looked at the model list", "3 s"))) + composer(),
           "Folded to what it was about: one short line written from the steps, one spark icon, the time. Says more than a count, still one line, still no box.")

files3 = {
    "Work16Outline.dc.html": ("C · Thoughts lead, tools on a guide", C1),
    "Work17Focus.dc.html": ("C · Only the current thought open", C2),
    "Work18Sentence.dc.html": ("C · Tools as one line under the thought", C3),
    "Work19Opened.dc.html": ("C · Outline, opened after the reply", C4),
    "Work20FoldCount.dc.html": ("C · Folded: time and counts", C5),
    "Work21FoldGist.dc.html": ("C · Folded: what it was about", C6),
}
for n, (t, b) in files3.items():
    open(os.path.join(OUT, n), "w").write(page(t, W, H, CSS, b))
print("ok", list(files3))

# ───────────────────────── Round 4 ─────────────────────────
# C's calm outline with B's useful bits: one-line thoughts, results on the right.
def d_tool(t, live=False, elbow=False):
    lead = amber_spin(11) if live else f'<span style="display:inline-flex;color:#86827A">{ic(t[1],12)}</span>'
    verb = "Running" if live and t[2] == "Ran" else t[2]
    el = '<span style="position:absolute;left:-17px;top:-6px;width:11px;height:18px;border-left:1px solid rgba(255,255,255,0.08);border-bottom:1px solid rgba(255,255,255,0.08);border-bottom-left-radius:6px"></span>' if elbow else ''
    meta = '' if live else f'<span style="margin-left:auto;font-size:11.5px;color:#5E5B55">{t[4]}</span>'
    return f'''<div style="position:relative;display:flex;align-items:center;gap:8px;height:24px;font-size:12.5px">{el}
      {lead}<span style="color:{"#ECE9E3" if live else "#BDB9B1"}">{verb}</span><span class="tg" style="font-size:11.5px;color:#86827A">{t[3]}</span>{meta}</div>'''

def d_group(th, tools, live_tool=None, last=False, elbow=False, open_text=False):
    rows = ''.join(d_tool(t, live=(live_tool == j), elbow=elbow) for j, t in enumerate(tools))
    guide = '' if elbow else f'box-shadow:inset 1px 0 0 {GUIDE};'
    text = (f'<span style="color:#A19D95;{"" if open_text else "white-space:nowrap;overflow:hidden;text-overflow:ellipsis;"}min-width:0">{th[6] if open_text else gist(th[6])}</span>')
    return f'''<div style="margin-bottom:{0 if last else 16}px">
      <div style="display:flex;align-items:{"baseline" if open_text else "center"};gap:10px;font-size:13px;line-height:1.5">
        <span style="display:inline-flex;color:#8C8880;flex:none{";transform:translateY(2px)" if open_text else ""}">{ic(SPARK,13)}</span>{text}
        <span style="margin-left:auto;font-size:11.5px;color:#5E5B55;white-space:nowrap;flex:none;padding-left:12px">{th[4]}</span></div>
      <div style="margin:5px 0 0 6px;padding-left:{17 if elbow else 16}px;{guide}">{rows}</div></div>'''

D1 = scene(user_bubble(70) + col(168, live_header("8 s", "Running curl") + d_group(*GROUPS[0]) + d_group(*GROUPS[1], live_tool=0, last=True)) + composer(live=True),
           "C's calm with B's information. Thoughts stay one line, named by their first sentence; tools hang on one faint guide; what each tool found sits quietly on the right.")
D2 = scene(user_bubble(56) + col(140,
           f'<div style="margin-bottom:14px;display:flex;align-items:center;gap:10px;height:26px;font-size:13px"><span style="color:#ECE9E3;font-weight:500">Worked for 9 s</span><span style="display:inline-flex;color:#A19D95">{ic(CHEVD,11,2.4)}</span></div>'
           + d_group(*GROUPS[0]) + d_group(*GROUPS[1], last=True) + f'<div style="margin-top:22px">{answer(1)}</div>') + composer(),
           "The same, opened after the reply. Compact enough to leave open: two one-line thoughts, five tools, results on the right, then the answer.")
D3 = scene(user_bubble(70) + col(168, live_header("8 s", "Running curl") + d_group(*GROUPS[0], elbow=True, open_text=True) + d_group(*GROUPS[1], live_tool=0, last=True, elbow=True)) + composer(live=True),
           "Closer to B: the little elbows come back, but fainter, and the thought you're on can show its full words. Earlier thoughts still read as one calm line each.")

files4 = {
    "Work22Blend.dc.html": ("D · Blend: calm outline with results", D1),
    "Work23BlendOpen.dc.html": ("D · Blend, opened after the reply", D2),
    "Work24BlendElbows.dc.html": ("D · Blend with faint elbows", D3),
}
for n, (t, b) in files4.items():
    open(os.path.join(OUT, n), "w").write(page(t, W, H, CSS, b))
print("ok", list(files4))

# ───────────────────────── Round 5 ─────────────────────────
# Tools that come before any thought: lining them up with the rest.
# Real content from an opened "Ran 5 commands" fold.
def cmd(t, meta=""): return ("bash", TERM, "Ran", t, meta, 0.3, None)
PRE = [cmd("cat ~/.agents/skills/aside-browser/SKILL.md"), cmd("ls ~/.agents/skills/aside-browser/"), cmd("cd ~ && aside guide 2>&1 | head -200")]
TH1 = ("think", SPARK, "Thought", "", "2s", 2, "Let me check the page.")
TH2 = ("think", SPARK, "Thought", "", "", 1, "Let me open the URL and see what the assessment is.")
TH3 = ("think", SPARK, "Thought", "", "2s", 2, "This is a homework assignment (HW11) for PHYS 200 at a university — 37 points, 13 questions, worth…")
T1 = [cmd("cd ~ && aside guide repl 2>&1 | head -300")]
T2 = [cmd("aside repl \"…openTab('https://us.prairielearn.com/…')\"")]
HW = "This is PHYS 200 HW11 (homework, 37 pts, unlimited credit until Fri Dec 4). I'll work through each question with you and explain the reasoning as I go. Let me start."
Q = "Open my PHYS 200 homework and tell me what it is."

def fold_head(label="Ran 5 commands", secs="5s", icon=SPARK, guide_below=False):
    return f'''<div style="display:flex;align-items:center;gap:8px;height:26px;font-size:13px">
      <span style="display:inline-flex;color:#86827A;width:16px;justify-content:center">{ic(icon,13)}</span>
      <span style="color:#CFCBC4">{label}</span><span style="color:#6E6B65">{secs}</span>
      <span style="display:inline-flex;color:#A19D95">{ic(CHEVD,11,2.4)}</span></div>'''

def thought_row(th, label_style=False):
    col = "#CFCBC4" if label_style else "#A19D95"
    return f'''<div style="display:flex;align-items:center;gap:8px;height:26px;font-size:13px">
      <span style="display:inline-flex;color:#8C8880;width:16px;justify-content:center">{ic(SPARK,13)}</span>
      <span style="color:{col};white-space:nowrap;overflow:hidden;text-overflow:ellipsis;{"font-weight:500;" if label_style else ""}">{th[6]}</span>
      <span style="margin-left:auto;font-size:11.5px;color:#5E5B55;padding-left:12px">{th[4]}</span></div>'''

def tools_block(tools, indent=22, guide=True, dashed=False):
    rows = ''.join(d_tool(t) for t in tools)
    g = f'box-shadow:inset 1px 0 0 {GUIDE};' if guide and not dashed else ''
    dash = f'background-image:linear-gradient(rgba(255,255,255,0.10) 50%, transparent 50%);background-size:1px 4px;background-repeat:repeat-y;' if dashed else ''
    pad = indent - 6
    return f'<div style="margin:3px 0 10px {6 if indent else 0}px;padding-left:{pad if indent else 0}px;{g}{dash}">{rows}</div>'

def flat_tool(t):
    # tool whose icon sits in the 16pt sparkle column
    return f'''<div style="display:flex;align-items:center;gap:8px;height:24px;font-size:12.5px">
      <span style="display:inline-flex;color:#86827A;width:16px;justify-content:center">{ic(t[1],12)}</span>
      <span style="color:#BDB9B1">{t[2]}</span><span class="tg" style="font-size:11.5px;color:#86827A">{t[3]}</span></div>'''

def ans(): return f'<div class="ans" style="margin-top:18px"><p>{HW}</p></div>'
def bubble(top):
    return f'''<div style="position:absolute;right:{(W-COLW)//2}px;top:{top}px;max-width:520px;padding:11px 15px;border-radius:16px;background:#2A2927;font-size:15px;line-height:1.5;color:#ECE9E3">{Q}</div>'''
def board(inner, why): return scene(bubble(70), why, title="PHYS 200 homework") .replace('<div class="why">', col(150, inner) + composer() + '<div class="why">', 1)

# F1 · An implicit first row parents the opening tools
f1 = (fold_head() + f'<div style="height:6px"></div>'
      + thought_row(("think", SPARK, "", "", "", 0, "Looked around first")).replace('#A19D95', '#8C8880')
      + tools_block(PRE) + thought_row(TH1) + tools_block(T1) + thought_row(TH2) + tools_block(T2) + thought_row(TH3) + ans())
F1 = board(f1, "Tools that come before any thought get a quiet made-up parent, “Looked around first”, so every tool hangs from something and the whole outline shares one indent.")

# F2 · Always indent tools; the guide only when a thought owns them
f2 = (fold_head() + f'<div style="height:6px"></div>'
      + tools_block(PRE, guide=False) + thought_row(TH1) + tools_block(T1) + thought_row(TH2) + tools_block(T2) + thought_row(TH3) + ans())
F2 = board(f2, "Tools are always indented the same amount. Under a thought they get the guide line; the opening ones simply don't. Smallest change, everything lines up.")

# F3 · Icons share the sparkle column; thoughts read as section labels
f3 = (fold_head() + f'<div style="height:6px"></div>'
      + ''.join(flat_tool(t) for t in PRE) + '<div style="height:10px"></div>'
      + thought_row(TH1, label_style=True) + flat_tool(T1[0]) + '<div style="height:10px"></div>'
      + thought_row(TH2, label_style=True) + flat_tool(T2[0]) + '<div style="height:10px"></div>'
      + thought_row(TH3, label_style=True) + ans())
F3 = board(f3, "No indents at all. Every icon sits in the same column; thoughts are brighter and act as section labels, with a little air above each.")

# F4 · One rail for everything
def rail_row(icon, body, last=False, bright=False):
    line = '' if last else '<span style="position:absolute;left:8px;top:19px;bottom:-5px;width:1px;background:rgba(255,255,255,0.10)"></span>'
    return f'''<div style="position:relative;display:flex;align-items:center;gap:8px;min-height:24px;padding-left:24px;font-size:12.5px">{line}
      <span style="position:absolute;left:0;top:4px;width:17px;height:17px;display:inline-flex;align-items:center;justify-content:center;background:{BG};color:{"#A19D95" if bright else "#86827A"}">{ic(icon,12)}</span>{body}</div>'''
def rt(t): return f'<span style="color:#BDB9B1">{t[2]}</span><span class="tg" style="font-size:11.5px;color:#86827A">{t[3]}</span>'
def rth(th): return f'<span style="color:#CFCBC4;font-size:13px;white-space:nowrap;overflow:hidden;text-overflow:ellipsis">{th[6]}</span><span style="margin-left:auto;font-size:11.5px;color:#5E5B55;padding-left:12px">{th[4]}</span>'
rows = [(t[1], rt(t), False) for t in PRE] + [(SPARK, rth(TH1), True), (TERM, rt(T1[0]), False), (SPARK, rth(TH2), True), (TERM, rt(T2[0]), False), (SPARK, rth(TH3), True)]
f4 = fold_head() + '<div style="height:6px"></div>' + ''.join(rail_row(i, b, last=(k == len(rows)-1), bright=br) for k, (i, b, br) in enumerate(rows)) + ans()
F4 = board(f4, "One hairline runs down the left with every step on it, thought or tool. Order is the only structure; nothing needs a parent, so nothing can be misaligned.")

# F5 · The fold line itself owns the opening tools
f5 = (fold_head() + tools_block(PRE) + thought_row(TH1) + tools_block(T1) + thought_row(TH2) + tools_block(T2) + thought_row(TH3) + ans())
F5 = board(f5, "The opening tools hang from the fold line above them, exactly like tools hang from a thought. While it's live, the Working line plays the same part. No made-up rows.")

files5 = {
    "Work25Parent.dc.html": ("E · A quiet first parent", F1),
    "Work26Indent.dc.html": ("E · Always indent, guide when owned", F2),
    "Work27Column.dc.html": ("E · One icon column, thoughts as labels", F3),
    "Work28Rail.dc.html": ("E · One rail for everything", F4),
    "Work29Header.dc.html": ("E · The fold line owns the opening tools", F5),
}
for n, (t, b) in files5.items():
    open(os.path.join(OUT, n), "w").write(page(t, W, H, CSS, b))
print("ok", list(files5))

# ───────────────────────── Round 6 ─────────────────────────
# Descriptive fold lines. Real content from the PHYS 200 chat: the opening
# 5-command run, then a 24-command run that dug the figure out (1m 53s).
FOLDER = '<path d="M3.5 7.5a2 2 0 012-2h4l2 2h7a2 2 0 012 2v8a2 2 0 01-2 2h-13a2 2 0 01-2-2z"></path>'
IMAGE = '<rect x="3.5" y="4.5" width="17" height="15" rx="2.5"></rect><circle cx="9" cy="10" r="1.6"></circle><path d="M20.5 16l-5-5-8.5 8.5"></path>'
CX = 214; CW = 440; CX2 = 700
NAR_A = "This is PHYS 200 HW11 (homework, 37 pts, unlimited credit until Fri Dec 4). I'll work through each question with you and explain the reasoning as I go. Let me start."
NAR_B0 = "I need the figure. Let me screenshot it."
NAR_B = "Let me extract the exact potential levels from the SVG rather than eyeballing them."

def mono(t, c="#A19D95"): return f'<span class="tg" style="font-size:12px;color:{c}">{t}</span>'
def dim(t): return f'<span style="color:#6E6B65;white-space:nowrap">{t}</span>'
def fold6(main, meta="", open_=False, lead=SPARK, gap=8):
    ld = f'<span style="display:inline-flex;color:#86827A;width:16px;justify-content:center;flex:none">{ic(lead,13)}</span>' if lead else ''
    return f'''<div style="display:flex;align-items:center;gap:{gap}px;min-height:26px;font-size:13px;white-space:nowrap">
      {ld}<span style="color:#CFCBC4;display:flex;align-items:center;gap:6px;min-width:0;overflow:hidden;text-overflow:ellipsis">{main}</span>
      {dim(meta) if meta else ''}<span style="display:inline-flex;color:{"#A19D95" if open_ else "#6E6B65"};flex:none">{ic(CHEVD if open_ else CHEVR,11,2.4)}</span></div>'''
def nar(t, top=14): return f'<div class="ans" style="font-size:14px;margin-top:{top}px"><p style="margin:0">{t}</p></div>'
def ubub(): return f'<div style="display:flex;justify-content:flex-end;margin-bottom:22px"><div style="max-width:360px;padding:10px 14px;border-radius:16px;background:#2A2927;font-size:14px;line-height:1.5">{Q}</div></div>'
def cap(t): return f'<div style="font-size:12px;color:#6E6B65;margin-bottom:14px">{t}</div>'

def board6(fa, fb, fa_open, why, extra=""):
    left = cap("Folded") + ubub() + fa + nar(NAR_A) + nar(NAR_B0, 18) + f'<div style="margin-top:12px">{fb}</div>' + nar(NAR_B)
    right = (cap("Opened") + fa_open + tools_block(PRE) + thought_row(TH1) + tools_block(T1)
             + thought_row(TH2) + tools_block(T2) + thought_row(TH3) + nar(NAR_A, 16))
    body = (f'<div style="position:absolute;left:{CX}px;top:70px;width:{CW}px">{left}</div>'
            f'<div style="position:absolute;left:{CX2-20}px;top:70px;bottom:40px;width:1px;background:rgba(255,255,255,0.05)"></div>'
            f'<div style="position:absolute;left:{CX2}px;top:70px;width:{CW}px">{right}</div>' + extra)
    return scene(body, why, title="PHYS 200 homework")

# G1 · Lead with the thought
A1 = "Checked the page and opened the assessment"; B1 = "Read the potential diagram"
G1 = board6(fold6(A1, "5 commands · 5s"), fold6(B1, "24 commands, a file · 1m 53s"), fold6(A1, "5s", True),
    "The run's main thought becomes the label, turned into the past tense. Counts and time stay, but dimmer. Free, no model call. Weak spot: thoughts often say what it meant to do, not what it did.")

# G2 · Name what was touched
A2 = f'Read {mono("SKILL.md")}<span style="color:#86827A">·</span>used Aside to open {mono("us.prairielearn.com")}'
B2 = f'Ran sips, ffmpeg and Aside<span style="color:#86827A">·</span>read {mono("fig1.png")}'
G2 = board6(fold6(A2), fold6(B2, "1m 53s"), fold6(A2, "", True),
    "Files, sites and programs are read straight out of the commands, plumbing like cat, head and tail left out. Concrete and free. Gets long fast, and it says what it touched, not why.")

# G3 · Show the result, not the action
A3 = "Found HW11: 13 questions, 37 points"; B3 = "Got the potential diagram out as an image"
G3 = board6(fold6(A3, "5s"), fold6(B3, "1m 53s"), fold6(A3, "5s", True),
    "The outcome, taken from what it said right after the run. Reads best. But it only exists once the run ends, and it repeats the very next line of the reply almost word for word.")

# G4 · Program badges
def badge(icn, name, n=None):
    x = f'<span style="color:#6E6B65;margin-left:2px">×{n}</span>' if n else ''
    return f'<span style="display:inline-flex;align-items:center;gap:5px;margin-right:10px"><span style="display:inline-flex;color:#86827A">{ic(icn,12)}</span>{mono(name,"#BDB9B1")}{x}</span>'
A4 = badge(GLOBE, "aside", 3) + badge(DOC, "cat") + badge(FOLDER, "ls")
B4 = badge(GLOBE, "aside", 15) + badge(IMAGE, "sips") + badge(IMAGE, "ffmpeg") + '<span style="color:#6E6B65;margin-right:8px">+4</span>'
G4 = board6(fold6(A4, "5s", lead=None, gap=4), fold6(B4, "1m 53s", lead=None, gap=4), fold6(A4, "5s", True, lead=None, gap=4),
    "Small icons with counts for what ran. No backgrounds, so no chips. Scans in a glance and costs nothing, but says the least: “aside ×15” doesn't tell you it was fighting a screenshot.")

# G5 · AI-written one-line summary
A5 = "Read the Aside skill, then opened HW11 on PrairieLearn"
B5 = "Got the energy diagram out past the sandbox"
writing = (f'<div style="position:absolute;left:{CX2}px;bottom:44px;width:{CW}px">' + cap("While it's being written, about a second")
           + fold6('<span class="shimmer">Ran 24 commands and read a file</span>', "1m 53s") + '</div>')
G5 = board6(fold6(A5, "5s"), fold6(B5, "1m 53s"), fold6(A5, "5s", True),
    "A small, fast model writes one line when each run finishes. Cost: one extra call per run, about 1–2k tokens in and 20 out, a fraction of a cent, about a second late. Needs a key and the network; shows the plain count until it lands.", writing)

# G6 · 1 + 2: the thought leads, what it touched follows
A6 = f'{A1}<span style="color:#6E6B65">·</span>{mono("SKILL.md, us.prairielearn.com","#86827A")}'
B6 = f'{B1}<span style="color:#6E6B65">·</span>{mono("aside, sips, ffmpeg, fig1.png","#86827A")}'
G6 = board6(fold6(A6, "5s"), fold6(B6, "1m 53s"), fold6(A6, "5s", True),
    "The other session's pick. The thought's gist in normal text, then what it touched in dim mono, then the time. Says why and what, still free. Long runs push the targets off the end.")

# G7 · What it touched, icon-first
def obj(icn, name): return f'<span style="display:inline-flex;align-items:center;gap:6px;margin-right:12px"><span style="display:inline-flex;color:#A19D95">{ic(icn,13)}</span><span style="color:#CFCBC4">{name}</span></span>'
A7 = obj(DOC, "SKILL.md") + obj(GLOBE, "us.prairielearn.com")
B7 = obj(GLOBE, "HW11 question") + obj(IMAGE, "fig1.png") + f'<span style="color:#86827A">and 24 commands</span>'
G7 = board6(fold6(A7, "5s", lead=None, gap=4), fold6(B7, "1m 53s", lead=None, gap=4), fold6(A7, "5s", True, lead=None, gap=4),
    "My pick. The reply below already says what was found, so the fold names the things it touched, each with its own icon: the file, the page, the image. Two or three at most, the rest as a count. Free and never repeats the reply.")

files6 = {
    "Work30Thought.dc.html": ("F · Lead with the thought", G1),
    "Work31Touched.dc.html": ("F · Name what was touched", G2),
    "Work32Result.dc.html": ("F · Show the result, not the action", G3),
    "Work33Badges.dc.html": ("F · Program badges", G4),
    "Work34Written.dc.html": ("F · AI-written one-line summary", G5),
    "Work35Both.dc.html": ("F · Thought, then what it touched", G6),
    "Work36Things.dc.html": ("F · What it touched, icon-first", G7),
}
for n, (t, b) in files6.items():
    open(os.path.join(OUT, n), "w").write(page(t, W, H, CSS, b))
print("ok", list(files6))
