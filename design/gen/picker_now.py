import sys, os
sys.path.insert(0, os.path.dirname(__file__))
from common import *
from common import _inner
OUT = sys.argv[1]
W, H = 1400, 868

# The model picker as it is in Reins today (Dec 19 2026), traced from the
# app at window size, with the harness shown as a glyph left of the model.

def L(name, size=15, color="currentColor"):
    rule, inner = _inner(name)
    return f'<svg width="{size}" height="{size}" viewBox="0 0 24 24" fill="{color}" {rule}aria-hidden="true">{inner}</svg>'

STARF = '<path d="M12 3.5l2.6 5.3 5.9.9-4.3 4.1 1 5.8L12 16.9l-5.2 2.7 1-5.8-4.3-4.1 5.9-.9z" fill="currentColor"></path>'
CLOCK = '<circle cx="12" cy="12" r="8.5"></circle><path d="M12 7.5V12l3 2"></path>'
LINES = '<path d="M5 7h14M5 12h14M5 17h9"></path>'
COIN = '<circle cx="12" cy="12" r="8.5"></circle><path d="M14.5 9.2c-.5-.8-1.4-1.2-2.5-1.2-1.5 0-2.5.8-2.5 1.9 0 2.6 5.2 1.4 5.2 4.2 0 1.1-1.1 1.9-2.7 1.9-1.2 0-2.2-.5-2.7-1.3M12 6.5v1.5M12 16v1.5"></path>'
COMPACT = '<path d="M12 3v6M9 6l3 3 3-3M12 21v-6M9 18l3-3 3 3M5 12h14"></path>'
RETRY = '<path d="M19 12a7 7 0 1 1-2.1-5M19 4.5V8h-3.5"></path>'
SPARK = '<path d="M10 4l1.6 4.4L16 10l-4.4 1.6L10 16l-1.6-4.4L4 10l4.4-1.6z"></path><path d="M18 3l.7 1.8 1.8.7-1.8.7L18 8l-.7-1.8-1.8-.7 1.8-.7z"></path>'

def bars(n, on):
    out = ''
    for k in range(4):
        h = 4 + k * 3
        lit = k < n
        out += f'<span style="width:2.5px;height:{h}px;border-radius:1px;background:{("#ECECEC" if on else "#8A8A8A") if lit else "#3A3A3A"}"></span>'
    return f'<span style="display:inline-flex;align-items:flex-end;gap:2px;height:14px;width:16px">{out}</span>'

def kbd(t):
    return f'<span style="font-size:11px;color:#8A8A8A;background:#2A2A2A;border-radius:5px;padding:2px 5px;font-family:-apple-system,sans-serif">{t}</span>'

def mrow(logo_name, name, key, y, sel=False, star=False):
    bg = "background:#2A2A2A;" if sel else ""
    check = '<span style="color:#BDBDBD;margin-left:8px">' + icon(CHECK, 13, 2.2) + '</span>' if sel else ''
    st = f'<span style="color:#E8C547;display:inline-flex;margin-right:12px"><svg width="13" height="13" viewBox="0 0 24 24">{STARF}</svg></span>' if star else ''
    return f'''<div style="position:absolute;left:577px;width:344px;top:{y-16}px;height:32px;border-radius:8px;{bg}display:flex;align-items:center;padding:0 9px 0 10px;box-sizing:border-box">
  <span style="color:{"#F2F2F2" if sel else "#BDBDBD"};display:inline-flex;width:18px">{L(logo_name, 15)}</span>
  <span style="margin-left:9px;font-size:13px;color:{"#FFFFFF" if sel else "#D4D4D4"};font-weight:{600 if sel else 400}">{name}</span>{check}
  <span style="flex:1"></span>{st}{kbd(key)}
</div>'''

def level(name, n, y, on=False):
    chk = f'<span style="margin-left:auto;color:#ECECEC">{icon(CHECK,14,2.2)}</span>' if on else ''
    return f'<div style="position:absolute;left:940px;width:172px;top:{y-12}px;height:24px;display:flex;align-items:center;gap:12px;font-size:13px;color:{"#FFFFFF" if on else "#BDBDBD"};font-weight:{600 if on else 400}">{bars(n,on)}{name}{chk}</div>'

def fact(svg, text, y):
    return f'<div style="position:absolute;left:940px;top:{y-9}px;display:flex;align-items:center;gap:8px;font-size:11.5px;color:#8A8A8A"><span style="display:inline-flex">{icon(svg,13,1.6)}</span>{text}</div>'

rail = ''
for y, name in [(114, "anthropic"), (155, "deepseek"), (195, "openai"), (236, "openrouter"), (275, "vercel-ai-gateway")]:
    rail += f'<span style="position:absolute;left:533px;top:{y-12}px;width:24px;height:24px;display:inline-flex;align-items:center;justify-content:center;color:#BDBDBD">{L(name,17)}</span>'

chats = ["Q3 budget variance", "Reply to Dana about the lease", "Board deck outline", "Vendor contract review",
         "Notes from Monday's offsite", "Draft the hiring plan", "Summarize the audit memo", "Travel policy questions"]
side_rows = ''.join(f'<div style="position:absolute;left:19px;top:{184 + i*30 - 9}px;font-size:12.5px;color:#C8C8C8;white-space:nowrap">{c}</div>' for i, c in enumerate(chats))

panel = f'''
<div style="position:absolute;left:519px;top:37px;width:605px;height:349px;border-radius:13px;background:#1C1C1C;box-shadow:inset 0 0 0 1px rgba(255,255,255,0.08),0 12px 32px rgba(0,0,0,0.45)"></div>
<div style="position:absolute;left:528px;top:45px;width:35px;height:35px;border-radius:9px;background:#2E2E2E;display:flex;align-items:center;justify-content:center;color:#FFFFFF"><svg width="16" height="16" viewBox="0 0 24 24">{STARF}</svg></div>
<div style="position:absolute;left:568px;top:52px;width:2.5px;height:20px;border-radius:2px;background:#ECECEC"></div>
<div style="position:absolute;left:530px;top:88px;width:30px;height:1px;background:rgba(255,255,255,0.08)"></div>
{rail}
<span style="position:absolute;left:536px;top:304px;color:#9A9A9A">{icon(PLUS,17,1.7)}</span>
<div style="position:absolute;left:571px;top:37px;width:1px;height:301px;background:rgba(255,255,255,0.06)"></div>
<div style="position:absolute;left:584px;top:49px;display:flex;align-items:center;gap:8px;font-size:13px;color:#8A8A8A">{icon(SEARCH,13,2.2)}Search models</div>
<div style="position:absolute;left:578px;top:78px;width:341px;height:1px;background:rgba(255,255,255,0.08)"></div>
{mrow("anthropic","Opus 5.5","⌘1",101,sel=True,star=True)}
{mrow("nous","DeepSeek V4.1 Flash 1017","⌘2",136,star=True)}
<div style="position:absolute;left:587px;top:164px;display:flex;align-items:center;gap:8px;font-size:11.5px;color:#8A8A8A">{icon(CLOCK,12,1.8)}Recent</div>
{mrow("deepseek","DeepSeek V4.1 Flash","⌘3",201)}
{mrow("anthropic","Haiku 5.5","⌘4",236)}
{mrow("anthropic","Sonnet 5.5","⌘5",271)}
{mrow("openai","GPT-6.2 Sol","⌘6",306)}
<div style="position:absolute;left:577px;top:326px;width:344px;height:12px;overflow:hidden;opacity:0.5">{mrow("nous","DeepSeek V4.1 Flash (US)","⌘7",-2)}</div>
<div style="position:absolute;left:927px;top:37px;width:1px;height:301px;background:rgba(255,255,255,0.06)"></div>
<div style="position:absolute;left:941px;top:40px;font-size:13px;color:#BDBDBD">Reasoning</div>
<div style="position:absolute;right:290px;top:41px;font-size:11.5px;color:#7A7A7A">Opus 5.5</div>
<div style="position:absolute;left:936px;top:68px;width:180px;height:1px;background:rgba(255,255,255,0.08)"></div>
{level("Off",0,90)}{level("Minimal",1,125)}{level("Low",2,160)}{level("Medium",3,195,True)}{level("High",4,230)}
<div style="position:absolute;left:940px;top:257px;display:flex;align-items:center;gap:7px;font-size:12.5px;font-weight:600;color:#F2F2F2">{L("anthropic",13)}Opus 5.5</div>
{fact(LINES,"1M context",289)}{fact(EYE,"Sees images",309)}{fact(COIN,"$4 in · $20 out",329)}
<div style="position:absolute;left:520px;top:338px;width:603px;height:1px;background:rgba(255,255,255,0.08)"></div>
<div style="position:absolute;left:529px;top:348px;height:30px;padding:0 11px;border-radius:8px;background:#2A2A2A;display:flex;align-items:center;gap:7px;font-size:12.5px;color:#D4D4D4">{icon(COMPACT,13,1.8)}Compact long chats</div>
<div style="position:absolute;left:694px;top:348px;height:30px;padding:0 11px;border-radius:8px;background:#2A2A2A;display:flex;align-items:center;gap:7px;font-size:12.5px;color:#D4D4D4">{icon(RETRY,13,1.9)}Retry when busy</div>
'''

model_button = f'''<div style="position:absolute;right:278px;top:465px;height:30px;border-radius:8px;background:#2A2A2A;display:flex;align-items:center;gap:9px;padding:0 10px 0 11px;font-size:13px">
  <i style="font-style:normal;font-family:'New York',Georgia,serif;font-size:15px;color:#8A8A8A">π</i>
  <span style="width:1px;height:14px;background:rgba(255,255,255,0.16)"></span>
  <span style="color:#ECECEC;display:inline-flex">{icon(SPARK,14,1.6)}</span>
  <span style="color:#F2F2F2;font-weight:500">Opus 5.5</span>
  <span style="color:#8A8A8A">Medium</span>
  <span style="color:#8A8A8A;display:inline-flex">{icon('<path d="M6 15l6-6 6 6"></path>',10,2.6)}</span>
</div>'''

body = f'''<div style="width:{W}px;height:{H}px;position:relative;overflow:hidden;background:#3C3C3C;font-family:{FONT};color:#ECECEC">
  <div style="position:absolute;top:22px;left:17px;display:flex;gap:8px">{''.join('<span style="width:12px;height:12px;border-radius:50%;background:#5A5A5A"></span>' for _ in range(3))}</div>
  <div style="position:absolute;left:21px;top:70px;display:flex;align-items:center;gap:12px;font-size:13px;color:#E6E6E6">{icon(PLUS,14,1.7)}New chat</div>
  <div style="position:absolute;left:21px;top:102px;display:flex;align-items:center;gap:12px;font-size:13px;color:#E6E6E6">{icon(SEARCH,14,1.7)}Search</div>
  <div style="position:absolute;left:19px;top:146px;font-size:11.5px;color:#9A9A9A">Chats</div>
  {side_rows}
  <div style="position:absolute;left:21px;top:448px;display:flex;align-items:center;gap:12px;font-size:13px;color:#E6E6E6">{icon(LINES,14,1.7)}All chats</div>
  <div style="position:absolute;left:21px;top:767px;font-size:13px;color:#E6E6E6;display:flex;align-items:center;gap:12px">{icon('<path d="M4 7h10M18 7h2M4 17h4M12 17h8"></path><circle cx="16" cy="7" r="2"></circle><circle cx="10" cy="17" r="2"></circle>',14,1.6)}Agent config</div>
  <div style="position:absolute;left:21px;top:799px;font-size:13px;color:#E6E6E6;display:flex;align-items:center;gap:12px">{icon('<path d="M12 3.5a8.5 8.5 0 1 0 0 17c1.2 0 1.8-.9 1.4-1.9-.4-1 .3-2.1 1.4-2.1H17a3.5 3.5 0 0 0 3.5-3.5c0-5.2-3.8-9.5-8.5-9.5z"></path><circle cx="8" cy="11" r="1"></circle><circle cx="12" cy="8" r="1"></circle><circle cx="16" cy="11" r="1"></circle>',14,1.6)}Appearance</div>
  <div style="position:absolute;left:21px;top:831px;font-size:13px;color:#E6E6E6;display:flex;align-items:center;gap:12px">{icon('<circle cx="12" cy="12" r="3"></circle><path d="M12 3v2.5M12 18.5V21M3 12h2.5M18.5 12H21M5.6 5.6l1.8 1.8M16.6 16.6l1.8 1.8M5.6 18.4l1.8-1.8M16.6 7.4l1.8-1.8"></path>',14,1.6)}Settings</div>
  <div style="position:absolute;left:235px;top:8px;right:8px;bottom:8px;border-radius:12px;background:#0E0E0E"></div>
  <div style="position:absolute;left:460px;top:292px;font-size:30px;letter-spacing:-0.3px;color:#E6E6E6;font-family:-apple-system,'SF Pro Display',sans-serif">Good afternoon.</div>
  <div style="position:absolute;left:460px;top:332px;font-size:30px;letter-spacing:-0.3px;color:#6E6E6E;font-family:-apple-system,'SF Pro Display',sans-serif">What are we working on?</div>
  <div style="position:absolute;left:460px;top:394px;width:708px;height:110px;border-radius:14px;background:#161616;box-shadow:inset 0 0 0 1px rgba(255,255,255,0.08)"></div>
  <div style="position:absolute;left:477px;top:414px;font-size:14.5px;color:#7A7A7A">Ask anything, or drop in a document</div>
  <span style="position:absolute;left:476px;top:471px;color:#BDBDBD">{icon(PLUS,16,1.8)}</span>
  {model_button}
  <div style="position:absolute;left:1128px;top:465px;width:31px;height:30px;border-radius:8px;background:#2A2A2A;display:flex;align-items:center;justify-content:center;color:#BDBDBD">{icon('<path d="M12 19V5M6 11l6-6 6 6"></path>',14,2.2)}</div>
  {panel}
</div>'''

open(os.path.join(OUT, "PickerNow.dc.html"), "w").write(page("The model picker as it is", W, H, "", body))
print("PickerNow.dc.html")
