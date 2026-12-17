"""Errors you can get past: when a model can't answer, say why in plain
words and put the way forward one click away.

Row 1 is six whole directions for the commonest case, an account out of
credits. Row 2 runs the other kinds of error (busy, sign-in, too long,
offline, a model that's gone, the unknown) through the first direction,
so the set can be judged as a family.

The window is the chat as built: look D on Coal.

    ICONS=... python3 gen/errors.py canvas
"""
import sys, os
sys.path.insert(0, os.path.dirname(__file__))
import newchat_parts as P
from newchat_parts import *
from common import logo
OUT = sys.argv[1]

PAGE, COMPOSER, BUBBLE = "#0E0E0E", "#181818", "#212121"
BODY, STRONG, MUTED, FAINT, DIM = "#B9B4AC", "#F0EDE7", "#8C8880", "#6E6A64", "#55524C"
AMBER = "#D9A55B"
SIZE, LH, MEASURE = 14.5, 22.5, 640
MONO = "ui-monospace, 'SF Mono', Menlo, monospace"

CARD = '<rect x="3" y="5.5" width="18" height="13" rx="2.5"></rect><path d="M3 10h18M7 15h3"></path>'
OUTL = '<path d="M14 4.5h5.5V10M19.5 4.5L11 13M17 13.5v4a2 2 0 01-2 2H6.5a2 2 0 01-2-2V9a2 2 0 012-2h4"></path>'
CHEVD = '<path d="M6 9l6 6 6-6"></path>'
CHEVR = '<path d="M9 6l6 6-6 6"></path>'
UNDO = '<path d="M9 14L4.5 9.5 9 5"></path><path d="M4.5 9.5H15a5 5 0 010 10h-3"></path>'
RETRY = '<path d="M19.5 12a7.5 7.5 0 11-2.2-5.3"></path><path d="M19.5 4.5v4h-4"></path>'
KEY = '<circle cx="8" cy="15" r="4"></circle><path d="M11 12l8.5-8.5M16.5 6.5l2.5 2.5M14 9l2 2"></path>'
FOLD = '<path d="M4 7h16M7 12h10M10 17h4"></path>'
WIFI = '<path d="M3.5 9.5a12 12 0 0117 0M6.5 12.8a7.5 7.5 0 0111 0M9.5 16a3 3 0 015 0"></path><path d="M3 3l18 18"></path>'
CLOCK = '<circle cx="12" cy="12" r="8.5"></circle><path d="M12 7.5V12l3 2"></path>'
SWAP = '<path d="M7 7.5h12M15 3.5l4 4-4 4M17 16.5H5M9 12.5l-4 4 4 4"></path>'
COPY = '<rect x="8.5" y="8.5" width="11" height="11" rx="2.5"></rect><path d="M15.5 8.5V6a2 2 0 00-2-2H6a2 2 0 00-2 2v7.5a2 2 0 002 2h2.5"></path>'
WARN = '<path d="M12 4.5L21 19.5H3z"></path><path d="M12 10v4M12 17v.01"></path>'
GONE = '<circle cx="12" cy="12" r="8.5"></circle><path d="M6 6l12 12"></path>'
BOLT = '<path d="M13 3L5 13.5h6L10 21l8-10.5h-6z"></path>'
GEAR = P.GEAR

P.CHATS = [("Client update for Northwind", PEN, ""), ("Comparing the vendor quotes", LIST, ""),
           ("Q3 budget, the short version", BULB, ""), ("Notes from Tuesday's planning", CHAT, ""),
           ("Agenda for the March offsite", MAP, ""), ("What the new expense policy means", BULB, ""),
           ("Reply to Priya about the deadline", PEN, "")]

ASK = "Can you turn Tuesday's meeting notes into a short update for the Northwind team? Keep it under 150 words."
EARLIER_U = "What did we agree on Tuesday about the launch date?"
EARLIER_A = ("You agreed to move the launch to <b style='font-weight:500;color:#F0EDE7'>March 14</b>, two weeks later than planned, "
             "so Priya's team can finish the data migration. Marco is telling the client on Friday.")
ANSWER = ("<p style='margin:0 0 12px'>Here's a short update you can send:</p>"
          "<div style='border-radius:12px;background:#151515;box-shadow:inset 0 0 0 1px rgba(255,255,255,.05);padding:12px 14px;color:#B9B4AC'>"
          "Hi all, a quick update from Tuesday. We're moving the launch to <b style='font-weight:500;color:#F0EDE7'>March 14</b> so the data migration "
          "can finish without cutting corners. Nothing else in the plan changes. Marco will walk you through the new timeline on Friday. "
          "Thanks for your patience.</div>")

def ic2(d, s=15, w=1.8): return icon(d, s, w)
def lg(p, s=14, c="currentColor"): return logo(p, s, c)

# ------------------------------------------------------------------ parts
def bubble(text, extra=""):
    return (f'<div style="display:flex;justify-content:flex-end"><div style="max-width:78%;padding:10px 15px;border-radius:16px;background:{BUBBLE};'
            f'font-size:{SIZE}px;line-height:1.45;color:{BODY};{extra}">{text}</div></div>')

def para(html, col=BODY):
    return f'<div style="font-size:{SIZE}px;line-height:{LH}px;color:{col}">{html}</div>'

def btn(label, *, lead=None, primary=False, hover=False, trail=None, h=30, size=13):
    bg = "rgba(255,255,255,.10)" if primary else ("rgba(255,255,255,.05)" if hover else "transparent")
    col = STRONG if primary else (BODY if hover else "#A19D95")
    lead_html = f'<span style="display:inline-flex;color:{STRONG if primary else MUTED}">{lead}</span>' if lead else ""
    trail_html = f'<span style="display:inline-flex;color:{FAINT}">{trail}</span>' if trail else ""
    return (f'<span style="height:{h}px;display:inline-flex;align-items:center;gap:7px;padding:0 {11 if primary else 9}px;border-radius:8px;'
            f'background:{bg};font-size:{size}px;color:{col};white-space:nowrap">{lead_html}<span>{label}</span>{trail_html}</span>')

def notice(glyph, text, buttons, *, glyph_col=MUTED, sub=None, details=None):
    """Direction A: a calm line where the reply would be, actions under it."""
    sub_html = f'<div style="font-size:13px;line-height:20px;color:{FAINT};margin-top:2px">{sub}</div>' if sub else ""
    det = ""
    if details:
        det = (f'<div style="margin:12px 0 0 28px;padding:10px 12px;border-radius:10px;background:#151515;font-family:{MONO};font-size:11.5px;'
               f'line-height:1.55;color:{FAINT};white-space:pre-wrap;word-break:break-all">{details}</div>')
    return (f'<div><div style="display:flex;gap:12px;align-items:flex-start">'
            f'<span style="display:inline-flex;width:16px;justify-content:center;margin-top:3px;color:{glyph_col}">{glyph}</span>'
            f'<div style="flex:1"><div style="font-size:{SIZE}px;line-height:{LH}px;color:{BODY}">{text}</div>{sub_html}</div></div>'
            f'<div style="display:flex;gap:4px;margin:10px 0 0 22px">{"".join(buttons)}</div>{det}</div>')

def earlier():
    return bubble(EARLIER_U) + f'<div style="margin-top:30px">{para(EARLIER_A)}</div>'

def stack(*parts, gaps=None):
    out = ""
    for i, p in enumerate(parts):
        g = 0 if i == 0 else (gaps[i - 1] if gaps else 30)
        out += f'<div style="margin-top:{g}px">{p}</div>'
    return out

def model_chip(name="Opus 5.5", prov="anthropic", level="Medium", warn=False, col="#CFCBC4"):
    pc = "#D97757" if prov == "anthropic" else "#CFCBC4"
    dot = f'<span style="width:6px;height:6px;border-radius:50%;background:{AMBER};margin-left:-2px"></span>' if warn else ""
    return (f'<span style="height:32px;display:inline-flex;align-items:center;gap:7px;padding:0 10px;border-radius:10px;font-size:13px;color:{col}">'
            f'<span style="color:{pc};display:inline-flex">{lg(prov,14)}</span><span>{name}</span>{dot}<span style="color:{FAINT}">{level}</span>{ic(CHEV,12)}</span>')

def composer_box(chip, *, ph="Reply", tray=None, width=MEASURE + 56, send_on=False):
    send_bg, send_fg = ("#ECE9E3", "#111") if send_on else ("#2A2A2A", "#77736C")
    box = (f'<div style="height:88px;border-radius:16px;background:{COMPOSER};box-shadow:0 0 0 1px rgba(255,255,255,.04);box-sizing:border-box;padding:14px 6px 6px;'
           f'display:flex;flex-direction:column;justify-content:space-between">'
           f'<div style="padding:0 12px;font-size:15px;color:#77736C">{ph}</div>'
           f'<div style="display:flex;align-items:center;gap:2px">{iconbtn(PLUS,"#8C8880")}<span style="flex:1"></span>{chip}{send(send_bg, send_fg)}</div></div>')
    if tray:
        # The tray tucks behind the composer: its corners follow the composer's.
        return (f'<div style="width:{width}px"><div style="margin:0 10px -14px;padding:9px 12px 23px;border-radius:14px 14px 0 0;background:#141414;'
                f'box-shadow:0 0 0 1px rgba(255,255,255,.04)">{tray}</div>{box}</div>')
    return f'<div style="width:{width}px">{box}</div>'

def window(title, convo, comp, *, overlay="", sel=0):
    sb = sidebar(PAGE, title_col="#A19D95", nav_col="#C4C0B9", icon_col="#7F7B74", sel=sel)
    head = (f'<div style="position:absolute;left:22px;top:15px;font-size:13.5px;font-weight:500;color:#A19D95">{title}</div>{panel_btn()}')
    body = (f'<div style="position:absolute;left:0;right:0;top:52px;bottom:150px;overflow:hidden;-webkit-mask-image:linear-gradient(to bottom,transparent 0,black 40px)">'
            f'<div style="position:absolute;left:50%;transform:translateX(-50%);bottom:24px;width:{MEASURE}px">{convo}</div></div>')
    c = f'<div style="position:absolute;left:50%;transform:translateX(-50%);bottom:20px">{comp}</div>'
    return sb + f'<div style="position:absolute;left:248px;top:0;right:0;bottom:0;background:{PAGE}">{head}{body}{c}{overlay}</div>'

def save(name, title, inner):
    open(os.path.join(OUT, f"{name}.dc.html"), "w").write(board(title, inner, PAGE, SF))

T = "Client update for Northwind"

# ------------------------------------------------------------------ row 1: out of credits, six ways
# A · In the reply's place
a = notice(ic2(CARD, 15), f"Anthropic is out of credits, so <span style='color:{STRONG}'>Opus 5.5</span> couldn't answer.",
           [btn("Send with DeepSeek V4.1 Flash", lead=lg("deepseek", 14), primary=True),
            btn("Add credits", lead=ic2(OUTL, 13)), btn("Details", trail=ic(CHEVD, 11))],
           glyph_col=AMBER, sub="Your message is kept. Switching sends it again as is.")
save("Err1Inline", "A · In the reply's place: one line, the way forward under it",
     window(T, stack(earlier(), bubble(ASK), a, gaps=[34, 22]), composer_box(model_chip(warn=True))))

# B · On the composer
b_tray = (f'<div style="display:flex;align-items:center;gap:10px;font-size:13px;color:{BODY}">'
          f'<span style="display:inline-flex;color:{AMBER}">{ic2(CARD,14)}</span><span style="flex:1">Anthropic is out of credits.</span>'
          f'{btn("Switch to DeepSeek V4.1 Flash", lead=lg("deepseek",13), primary=True, h=28, size=12.5)}{btn("Add credits", lead=ic2(OUTL,12), h=28, size=12.5)}</div>')
b_sent = (bubble(ASK, "opacity:.62") +
          f'<div style="display:flex;justify-content:flex-end;gap:6px;align-items:center;margin-top:7px;font-size:12px;color:{FAINT}">'
          f'<span style="width:6px;height:6px;border-radius:50%;background:{AMBER}"></span>Not sent</div>')
save("Err2Composer", "B · On the composer: the message waits, the fix sits where you'd act",
     window(T, stack(earlier(), b_sent, gaps=[34]), composer_box(model_chip(warn=True), tray=b_tray)))

# C · Answered anyway
c_line = (f'<div style="display:flex;align-items:center;gap:8px;margin-bottom:12px;font-size:12.5px;color:{FAINT}">'
          f'<span style="display:inline-flex;color:#A19D95">{lg("deepseek",13)}</span>'
          f'<span>Opus 5.5 is out of credits, so <span style="color:#A19D95">DeepSeek V4.1 Flash</span> answered</span>'
          f'<span style="flex:1"></span>{btn("Undo", lead=ic2(UNDO,12), h=24, size=12)}{btn("Add credits", lead=ic2(OUTL,12), h=24, size=12)}</div>')
save("Err3Fallback", "C · Answered anyway: a stand-in replies, and says so in one quiet line",
     window(T, stack(earlier(), bubble(ASK), c_line + para(ANSWER), gaps=[34, 26]),
            composer_box(model_chip("DeepSeek V4.1 Flash", "deepseek", "On"))))

# D · Pick who answers
def pick_row(prov, name, note, key, hl=False, star=False):
    bg = "background:rgba(255,255,255,.05);" if hl else ""
    st = f'<span style="color:#E0B45A;font-size:11px">★</span>' if star else ""
    arrow = f'<span style="display:inline-flex;color:{FAINT}">{ic(CHEVR,12)}</span>' if hl else f'<span style="font-size:11px;color:{DIM}">{key}</span>'
    return (f'<div style="height:36px;display:flex;align-items:center;gap:11px;padding:0 10px;border-radius:8px;{bg}font-size:13.5px;color:{STRONG if hl else BODY}">'
            f'<span style="display:inline-flex;color:{"#CFCBC4" if hl else MUTED}">{lg(prov,15)}</span><span>{name}</span>{st}'
            f'<span style="color:{FAINT};font-size:12.5px">{note}</span><span style="flex:1"></span>{arrow}</div>')
d = (f'<div style="display:flex;gap:12px;align-items:flex-start;margin-bottom:10px"><span style="display:inline-flex;width:16px;justify-content:center;margin-top:3px;color:{AMBER}">{ic2(CARD,15)}</span>'
     f'<div style="font-size:{SIZE}px;line-height:{LH}px;color:{BODY}">Opus 5.5 can\u2019t answer: Anthropic is out of credits. Who should answer instead?</div></div>'
     f'<div style="margin-left:18px">'
     + pick_row("deepseek", "DeepSeek V4.1 Flash (US)", "Fast, sees images", "⌘1", hl=True, star=True)
     + pick_row("openai", "GPT-6.2 Sol", "Careful writing", "⌘2")
     + pick_row("deepseek", "DeepSeek V4 Pro", "Long documents", "⌘3")
     + f'<div style="height:8px"></div>'
     + f'<div style="height:34px;display:flex;align-items:center;gap:11px;padding:0 10px;border-radius:8px;font-size:13px;color:#A19D95">'
       f'<span style="display:inline-flex;color:{MUTED}">{ic2(OUTL,14)}</span>Add Anthropic credits, then try Opus again</div></div>')
save("Err4Choose", "D · Pick who answers: a short list of models that can, from your favourites",
     window(T, stack(earlier(), bubble(ASK), d, gaps=[34, 22]), composer_box(model_chip(warn=True))))

# E · Under your message, with a menu
menu_row = lambda lead, label, key="", hl=False: (
    f'<div style="height:30px;display:flex;align-items:center;gap:10px;padding:0 9px;border-radius:7px;{"background:rgba(255,255,255,.07);" if hl else ""}'
    f'font-size:13px;color:{STRONG if hl else BODY}"><span style="display:inline-flex;width:15px;justify-content:center;color:{"#CFCBC4" if hl else MUTED}">{lead}</span>'
    f'<span style="flex:1">{label}</span><span style="font-size:11px;color:{DIM}">{key}</span></div>')
menu = (f'<div style="position:absolute;right:0;top:30px;width:280px;padding:5px;border-radius:12px;background:#1C1C1C;'
        f'box-shadow:0 0 0 1px rgba(255,255,255,.07),0 18px 40px rgba(0,0,0,.5);z-index:2">'
        f'<div style="padding:6px 9px 4px;font-size:11.5px;color:{FAINT}">Send again with</div>'
        + menu_row(lg("deepseek",14), "DeepSeek V4.1 Flash (US)", "⌘1", hl=True)
        + menu_row(lg("openai",14), "GPT-6.2 Sol", "⌘2")
        + menu_row(lg("deepseek",14), "DeepSeek V4 Pro", "⌘3")
        + '<div style="height:1px;margin:5px 9px;background:rgba(255,255,255,.06)"></div>'
        + menu_row(ic2(OUTL,13), "Add Anthropic credits")
        + menu_row(ic2(COPY,13), "Copy error details") + '</div>')
e_status = (f'<div style="position:relative;display:flex;justify-content:flex-end;align-items:center;gap:8px;margin-top:8px;font-size:12.5px;color:{FAINT}">'
            f'<span style="display:inline-flex;color:{AMBER}">{ic2(CARD,13)}</span><span>Not sent, Anthropic is out of credits</span>'
            f'{btn("Send again with", lead=ic2(RETRY,12), trail=ic(CHEVD,10), hover=True, h=26, size=12.5)}{menu}</div>')
save("Err5Menu", "E · Under your message: the error belongs to what you sent, the menu picks who answers",
     window(T, stack(earlier(), bubble(ASK) + e_status, gaps=[34]) + '<div style="height:250px"></div>', composer_box(model_chip(warn=True))))

# F · Before you send
def prow(prov, name, tag=None, sel=False, star=False):
    dim = "opacity:.42;" if tag else ""
    t = (f'<span style="height:20px;display:inline-flex;align-items:center;padding:0 7px;border-radius:6px;background:rgba(217,165,91,.12);'
         f'font-size:11px;color:{AMBER}">{tag}</span>') if tag else ""
    s = f'<span style="color:#E0B45A;font-size:11px">★</span>' if star else ""
    return (f'<div style="height:32px;display:flex;align-items:center;gap:10px;padding:0 10px;border-radius:8px;{"background:rgba(255,255,255,.05);" if sel else ""}font-size:13px;color:{BODY}">'
            f'<span style="display:inline-flex;gap:10px;align-items:center;{dim}"><span style="display:inline-flex;color:{MUTED}">{lg(prov,14)}</span><span>{name}</span>{s}</span>'
            f'<span style="flex:1"></span>{t}</div>')
picker = (f'<div style="position:absolute;right:calc(50% - 348px);bottom:150px;width:380px;padding:6px;border-radius:14px;background:#1A1A1A;'
          f'box-shadow:0 0 0 1px rgba(255,255,255,.07),0 22px 50px rgba(0,0,0,.55)">'
          f'<div style="display:flex;align-items:center;gap:9px;margin-bottom:4px;padding:8px 10px;border-radius:9px;background:rgba(217,165,91,.07);font-size:12.5px;color:{BODY}">'
          f'<span style="display:inline-flex;color:{AMBER}">{ic2(CARD,14)}</span><span style="flex:1">Anthropic is out of credits</span>'
          f'<span style="display:inline-flex;align-items:center;gap:5px;color:{STRONG}">Add credits{ic2(OUTL,12)}</span></div>'
          + prow("anthropic", "Opus 5.5", "No credits", star=True)
          + prow("deepseek", "DeepSeek V4.1 Flash (US)", sel=True, star=True)
          + prow("deepseek", "DeepSeek V4.1 Flash 1017", star=True)
          + f'<div style="padding:8px 10px 4px;font-size:11.5px;color:{FAINT}">Recent</div>'
          + prow("anthropic", "Sonnet 5.5", "No credits")
          + prow("openai", "GPT-6.2 Sol")
          + prow("deepseek", "DeepSeek V4 Pro")
          + prow("anthropic", "Haiku 5.5", "No credits") + '</div>')
f_hint = (f'<div style="display:flex;justify-content:flex-end;padding:0 18px 8px;font-size:12px;color:{FAINT};gap:6px;align-items:center">'
          f'<span style="width:6px;height:6px;border-radius:50%;background:{AMBER}"></span>Opus 5.5 has no credits left, pick another before you send</div>')
save("Err6Before", "F · Before you send: the picker remembers which accounts are empty",
     window(T, stack(earlier(), gaps=[]), f_hint + composer_box(model_chip(warn=True), ph="Turn Tuesday's notes into a short update for Northwind", send_on=True), overlay=picker))

# ------------------------------------------------------------------ row 2: the other kinds, in A's way
ring = (f'<svg width="15" height="15" viewBox="0 0 24 24" fill="none" stroke-width="2.4" stroke-linecap="round">'
        f'<circle cx="12" cy="12" r="8.5" stroke="rgba(255,255,255,.12)"></circle>'
        f'<path d="M12 3.5a8.5 8.5 0 018.5 8.5" stroke="#CFCBC4"></path></svg>')
KINDS = [
    ("Err7Busy", "Busy: it tries again by itself, and shows when",
     notice(ring, "Anthropic is busy right now. Trying again in <span style='color:#F0EDE7;font-variant-numeric:tabular-nums'>8s</span>.",
            [btn("Try now", lead=ic2(RETRY, 13), primary=True), btn("Use DeepSeek V4.1 Flash", lead=lg("deepseek", 13)), btn("Stop")],
            glyph_col="#CFCBC4", sub="Third try. Busy spells usually pass within a minute."),
     model_chip()),
    ("Err8SignIn", "Sign-in: straight to the one setting that fixes it",
     notice(ic2(KEY, 15), "Reins can't sign in to OpenAI, so GPT-6.2 Sol couldn't answer.",
            [btn("Sign in again", lead=ic2(GEAR, 13), primary=True), btn("Use Opus 5.5", lead=lg("anthropic", 13))],
            glyph_col=AMBER, sub="The saved key was turned down. It may have expired or been replaced."),
     model_chip("GPT-6.2 Sol", "openai", "High", warn=True)),
    ("Err9TooLong", "Too long: shorten the chat and carry on",
     notice(ic2(FOLD, 15), "This chat has grown too long for GPT-6.2 Sol to read in one go.",
            [btn("Compact and send", lead=ic2(FOLD, 13), primary=True), btn("Use DeepSeek V4.1 Flash, reads 1M", lead=lg("deepseek", 13))],
            glyph_col="#CFCBC4", sub="Compacting keeps a summary of the older messages and your last few in full."),
     model_chip("GPT-6.2 Sol", "openai", "High")),
    ("Err10Offline", "Offline: nothing to do, it sends when you're back",
     notice(ic2(WIFI, 15), "You're offline. Reins will send this as soon as you're back.",
            [btn("Cancel sending")], glyph_col=MUTED, sub="You can keep writing; new messages wait in line."),
     model_chip()),
    ("Err11Gone", "Gone: the model was retired, offer its successor",
     notice(ic2(GONE, 15), "GPT-5 Turbo isn't offered by OpenAI anymore.",
            [btn("Use GPT-6.2 Sol instead", lead=lg("openai", 13), primary=True), btn("Choose another", trail=ic(CHEVD, 11))],
            glyph_col=MUTED, sub="GPT-6.2 Sol replaced it. Reins will use it in this chat from now on."),
     model_chip("GPT-5 Turbo", "openai", "Medium", warn=True)),
    ("Err12Unknown", "Unknown: say so plainly, keep the raw text one click away",
     notice(ic2(WARN, 15), "Something went wrong with Anthropic, and it didn't say what.",
            [btn("Try again", lead=ic2(RETRY, 13), primary=True), btn("Use DeepSeek V4.1 Flash", lead=lg("deepseek", 13)),
             btn("Copy details", lead=ic2(COPY, 13))],
            glyph_col=MUTED, details='500 {"type":"error","error":{"type":"api_error","message":"Internal server error"},"request_id":"req_…"}'),
     model_chip()),
]
for name, title, n, chip in KINDS:
    save(name, title, window(T, stack(earlier(), bubble(ASK), n, gaps=[34, 22]), composer_box(chip)))

ROW1 = ["Err1Inline", "Err2Composer", "Err3Fallback", "Err4Choose", "Err5Menu", "Err6Before"]
print("\n".join(ROW1 + [k[0] for k in KINDS]))
