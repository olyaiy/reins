"""Chat · reading, round 2: how a conversation reads in the R4·1 frame.

Same window as the chosen new-chat board (one shade, composer a step up
with the model inside). Each board is a whole look for the transcript:
typeface and size, how emphasis works, how your messages sit, how a step
shows, how a table and a draft read. The conversation is office work.
"""
import sys, os
sys.path.insert(0, os.path.dirname(__file__))
import newchat_parts as P
from newchat_parts import *
OUT = sys.argv[1]
P.H = 1180  # tall enough to show the whole conversation

P.CHATS = [("Comparing the vendor quotes", LIST, "now"), ("Client update for Northwind", PEN, "1h"),
           ("Q3 budget, the short version", BULB, "4h"), ("Notes from Tuesday's planning", CHAT, "Tue"),
           ("Agenda for the March offsite", MAP, "Tue"), ("What the new expense policy means", BULB, "Mon"),
           ("Reply to Priya about the deadline", PEN, "Mon")]

DOC = '<path d="M7 3.5h7l4 4v13H7z"></path><path d="M14 3.5v4h4M9.5 12.5h5M9.5 16h5"></path>'
CHECK = '<path d="M5 12.5l4.5 4.5L19 7.5"></path>'
COPY = '<rect x="8.5" y="8.5" width="11" height="11" rx="2.5"></rect><path d="M15.5 8.5V6a2 2 0 00-2-2H6a2 2 0 00-2 2v7.5a2 2 0 002 2h2.5"></path>'
CHEVD = '<path d="M6 9l6 6 6-6"></path>'

SERIF = "ui-serif, 'New York', Georgia, serif"
SF = P.SF
GEIST = P.GEIST
INSTR = P.INSTR

U1 = "Can you compare the two quotes Dana sent for the office move? Both are attached."
U2 = "We're moving on a Saturday. Draft a short reply to Dana going with Swift."
ROWS = [("Base price", "$8,400", "$7,250"), ("Packing materials", "Included", "$640"),
        ("Weekend move", "Included", "$520"), ("Insurance cover", "$50,000", "$25,000"),
        ("Like for like", "$8,400", "$8,410")]
DRAFT = ("Hi Dana, thanks for pulling these together. Let's go with Swift Movers. Since we're moving on a Saturday, "
         "their quote comes out the same as Northline's, and it includes packing and twice the insurance. "
         "Could you confirm the date with them this week?")

def S(**k):
    base = dict(font=SF, size=16, lh=1.62, body="#D9D5CE", strong="#ECE9E3", strong_w=600, col=640,
                user="bubble", user_bg="#262523", user_col="#E2DED7", user_font=None, user_size=None,
                step="line", table="quiet", draft="block", turn_gap=34, para_gap=14, title="Comparing the vendor quotes",
                head_font=None, track="0", answer_font=None, lead=False, gutter=170)
    base.update(k)
    return base

def b(s, text):
    return f'<b style="font-weight:{s["strong_w"]};color:{s["strong"]}">{text}</b>'

def user_msg(s, text, attachments=()):
    f = s["user_font"] or s["font"]; size = s["user_size"] or s["size"]
    chips = "".join(f'<span style="display:inline-flex;align-items:center;gap:7px;height:30px;padding:0 10px;border-radius:8px;background:rgba(255,255,255,.05);font-family:{SF};font-size:12.5px;color:#A19D95">'
                    f'<span style="display:inline-flex;color:#807C75">{ic(DOC,14)}</span>{a}</span>' for a in attachments)
    chips = f'<div style="display:flex;gap:6px;justify-content:{"flex-end" if s["user"] == "bubble" else "flex-start"};margin-bottom:8px">{chips}</div>' if chips else ""
    if s["user"] == "bubble":
        return (f'{chips}<div style="display:flex;justify-content:flex-end"><div style="max-width:78%;padding:10px 15px;border-radius:16px;background:{s["user_bg"]};'
                f'font-family:{f};font-size:{size}px;line-height:1.5;color:{s["user_col"]}">{text}</div></div>')
    if s["user"] == "heading":  # your words as the heading of the turn
        return (f'{chips}<div style="font-family:{s["head_font"] or f};font-size:{size + 5}px;font-weight:500;letter-spacing:-.015em;line-height:1.35;color:{s["user_col"]}">{text}</div>')
    if s["user"] == "named":  # an email-like thread: a name, then the words
        return (f'<div style="display:flex;gap:12px"><span style="width:26px;height:26px;border-radius:8px;background:#2E2C29;flex:none;display:flex;align-items:center;justify-content:center;font-family:{SF};font-size:12px;font-weight:600;color:#CFCBC4">A</span>'
                f'<div style="flex:1"><div style="font-family:{SF};font-size:13px;font-weight:600;color:#CFCBC4;margin-bottom:3px">You</div>{chips}'
                f'<div style="font-family:{f};font-size:{size}px;line-height:{s["lh"]};color:{s["user_col"]}">{text}</div></div></div>')
    if s["user"] == "plain":  # no bubble: your words right-aligned, a step quieter
        return (f'{chips}<div style="display:flex;justify-content:flex-end"><div style="max-width:72%;text-align:right;font-family:{f};font-size:{size}px;line-height:1.5;color:{s["user_col"]}">{text}</div></div>')
    if s["user"] == "band":  # a soft band the width of the column
        return (f'<div style="padding:12px 16px;border-radius:12px;background:{s["user_bg"]}">{chips}<div style="font-family:{f};font-size:{size}px;line-height:1.5;color:{s["user_col"]}">{text}</div></div>')
    if s["user"] == "gutter":  # set in the left gutter, beside the answer it asked for
        chip_list = "".join(f'<div style="display:flex;align-items:center;gap:6px;margin-top:6px;font-family:{SF};font-size:11.5px;color:#77736C"><span style="display:inline-flex">{ic(DOC,12)}</span>{a}</div>' for a in attachments)
        return f'<div style="font-family:{f};font-size:{size}px;line-height:1.45;color:{s["user_col"]}">{text}{chip_list}</div>'
    if s["user"] == "margin":  # quiet text with a short warm rule on the left
        return (f'{chips}<div style="padding-left:16px;box-shadow:inset 2px 0 0 #8A6A4F;font-family:{f};font-size:{size}px;line-height:1.55;color:{s["user_col"]}">{text}</div>')
    return text

def answer_wrap(s, inner):
    if s["user"] == "named":
        return (f'<div style="display:flex;gap:12px"><span style="width:26px;height:26px;border-radius:8px;background:#3A2A22;flex:none;display:flex;align-items:center;justify-content:center;color:#D97757">{ANTH}</span>'
                f'<div style="flex:1"><div style="font-family:{SF};font-size:13px;font-weight:600;color:#CFCBC4;margin-bottom:3px">Reins</div>{inner}</div></div>')
    return inner

def para(s, html):
    f = s["answer_font"] or s["font"]
    return f'<p style="margin:0 0 {s["para_gap"]}px;font-family:{f};font-size:{s["size"]}px;line-height:{s["lh"]};letter-spacing:{s["track"]};color:{s["body"]}">{html}</p>'

def lead(s, text):
    f = s["head_font"] or s["answer_font"] or s["font"]
    return f'<p style="margin:0 0 {s["para_gap"] - 2}px;font-family:{f};font-size:{s["size"] + 3}px;line-height:1.4;letter-spacing:-.012em;color:{s["strong"]}">{text}</p>'

def step(s, label, detail):
    if s["step"] == "line":
        return (f'<div style="display:flex;align-items:center;gap:8px;margin-bottom:14px;font-family:{SF};font-size:13px;color:#77736C">'
                f'<span style="display:inline-flex;color:#8FCB9B">{ic(CHECK,13,2.2)}</span><span>{label}</span><span style="color:#55524C">{detail}</span>{ic(CHEVD,11)}</div>')
    if s["step"] == "chip":
        return (f'<div style="display:inline-flex;align-items:center;gap:8px;margin-bottom:16px;height:30px;padding:0 11px;border-radius:8px;background:rgba(255,255,255,.04);font-family:{SF};font-size:12.5px;color:#8C8880">'
                f'<span style="display:inline-flex;color:#807C75">{ic(DOC,13)}</span><span>{label}</span><span style="color:#5F5B55">{detail}</span></div>')
    if s["step"] == "files":  # what it read, as the files themselves
        files = "".join(f'<span style="display:inline-flex;align-items:center;gap:6px;height:26px;padding:0 9px;border-radius:7px;background:rgba(255,255,255,.04);color:#A19D95"><span style="display:inline-flex;color:#807C75">{ic(DOC,12)}</span>{n}</span>'
                        for n in ("Swift Movers quote.pdf", "Northline quote.pdf"))
        return (f'<div style="display:flex;align-items:center;gap:6px;margin-bottom:16px;font-family:{SF};font-size:12px;color:#6E6A64">'
                f'<span style="margin-right:4px">Read</span>{files}</div>')
    if s["step"] == "margin":  # the step sits in the left margin, beside the answer
        return (f'<div style="position:relative"><div style="position:absolute;right:calc(100% + 22px);top:3px;width:150px;text-align:right;font-family:{SF};font-size:12px;line-height:1.4;color:#625E58">'
                f'{label}<br><span style="color:#4E4B46">{detail}</span></div></div>')
    return ""

def table(s):
    mono = "font-variant-numeric:tabular-nums;"
    f = s["answer_font"] or s["font"]
    fs = s["size"] - 1.5
    if s["table"] == "quiet":  # no lines: a soft fill behind the header row and the total
        head = (f'<div style="display:flex;padding:8px 12px;border-radius:8px;background:rgba(255,255,255,.035);font-family:{SF};font-size:12.5px;font-weight:600;color:#A19D95">'
                f'<span style="flex:1"></span><span style="width:130px;text-align:right">Swift Movers</span><span style="width:130px;text-align:right">Northline</span></div>')
        rows = ""
        for i, (k, a, c) in enumerate(ROWS):
            last = i == len(ROWS) - 1
            st = f"background:rgba(255,255,255,.035);border-radius:8px;color:{s['strong']};font-weight:{s['strong_w']};" if last else f"color:{s['body']};"
            rows += (f'<div style="display:flex;padding:7px 12px;{st}font-family:{f};font-size:{fs}px;{mono}{"margin-top:4px;" if last else ""}">'
                     f'<span style="flex:1;color:{"inherit" if last else "#A19D95"}">{k}</span><span style="width:130px;text-align:right">{a}</span><span style="width:130px;text-align:right">{c}</span></div>')
        return f'<div style="margin:6px 0 18px">{head}{rows}</div>'
    if s["table"] == "lines":  # hairlines between rows, no box
        out = (f'<div style="display:flex;padding:0 0 8px;font-family:{SF};font-size:12px;letter-spacing:.02em;color:#77736C">'
               f'<span style="flex:1"></span><span style="width:120px;text-align:right">Swift Movers</span><span style="width:120px;text-align:right">Northline</span></div>')
        for i, (k, a, c) in enumerate(ROWS):
            last = i == len(ROWS) - 1
            w = f"font-weight:{s['strong_w']};color:{s['strong']};" if last else f"color:{s['body']};"
            out += (f'<div style="display:flex;padding:8px 0;box-shadow:inset 0 1px 0 rgba(255,255,255,{.1 if last else .05});{w}font-family:{f};font-size:{fs}px;{mono}">'
                    f'<span style="flex:1">{k}</span><span style="width:120px;text-align:right">{a}</span><span style="width:120px;text-align:right">{c}</span></div>')
        return f'<div style="margin:6px 0 18px">{out}</div>'
    if s["table"] == "sheet":  # a raised sheet, like a pasted spreadsheet
        out = (f'<div style="display:flex;padding:10px 14px;font-family:{SF};font-size:12.5px;font-weight:600;color:#A19D95;box-shadow:inset 0 -1px 0 rgba(255,255,255,.06)">'
               f'<span style="flex:1">Cost</span><span style="width:120px;text-align:right">Swift Movers</span><span style="width:120px;text-align:right">Northline</span></div>')
        for i, (k, a, c) in enumerate(ROWS):
            last = i == len(ROWS) - 1
            w = f"font-weight:{s['strong_w']};color:{s['strong']};box-shadow:inset 0 1px 0 rgba(255,255,255,.06);" if last else f"color:{s['body']};"
            out += (f'<div style="display:flex;padding:7px 14px;{w}font-family:{f};font-size:{fs}px;{mono}">'
                    f'<span style="flex:1">{k}</span><span style="width:120px;text-align:right">{a}</span><span style="width:120px;text-align:right">{c}</span></div>')
        return f'<div style="margin:8px 0 18px;border-radius:12px;background:#1E1D1B;box-shadow:inset 0 0 0 1px rgba(255,255,255,.05);overflow:hidden">{out}</div>'
    return ""

def draft(s):
    f = s["answer_font"] or s["font"]
    if s["draft"] == "block":
        return (f'<div style="margin:4px 0 14px;border-radius:12px;background:#1F1E1C;box-shadow:inset 0 0 0 1px rgba(255,255,255,.05)">'
                f'<div style="display:flex;align-items:center;gap:8px;padding:9px 14px 0;font-family:{SF};font-size:12px;color:#77736C"><span>Email to Dana</span><span style="flex:1"></span>'
                f'<span style="display:inline-flex;align-items:center;gap:5px;color:#A19D95">{ic(COPY,13)}Copy</span></div>'
                f'<div style="padding:8px 14px 14px;font-family:{f};font-size:{s["size"] - 0.5}px;line-height:{s["lh"]};color:{s["body"]}">{DRAFT}</div></div>')
    if s["draft"] == "quote":
        return (f'<div style="margin:4px 0 14px;padding:2px 0 2px 18px;box-shadow:inset 2px 0 0 rgba(255,255,255,.12);font-family:{f};font-size:{s["size"]}px;line-height:{s["lh"]};color:{s["strong"]}">{DRAFT}'
                f'<div style="margin-top:8px;display:flex;align-items:center;gap:6px;font-family:{SF};font-size:12px;color:#77736C">{ic(COPY,13)}Copy</div></div>')
    if s["draft"] == "paper":  # light paper, like the email itself
        return (f'<div style="margin:6px 0 14px;border-radius:12px;background:#EDE9E2;color:#2A2926;padding:14px 18px;font-family:{f};font-size:{s["size"] - 0.5}px;line-height:{s["lh"]}">'
                f'<div style="font-family:{SF};font-size:12px;color:#8E8A83;margin-bottom:6px">To Dana · Re: office move quotes</div>{DRAFT}</div>')
    return ""

def conversation(s):
    t = []
    t.append(user_msg(s, U1, attachments=("Swift Movers quote.pdf", "Northline quote.pdf")))
    a1 = (step(s, "Read 2 documents", "4 pages") +
          (lead(s, "Northline is cheaper on paper, but not for your move.") +
           para(s, "Swift includes packing and the weekend rate, which Northline charges extra for. Add those back and they come out about the same.")
           if s["lead"] else
           para(s, f"{b(s, 'Northline is cheaper on paper, but not for your move.')} Swift includes packing and the weekend rate, which Northline charges extra for. Add those back and they come out about the same.")) +
          table(s) +
          para(s, f"On a weekday without packing, Northline saves you about $1,150. Otherwise it's a wash, and Swift's insurance is twice as high."))
    t.append(answer_wrap(s, a1))
    t.append(user_msg(s, U2))
    a2 = para(s, "Here's a reply you can send as is:") + draft(s) + para(s, "Want it a little warmer, or shorter?")
    t.append(answer_wrap(s, a2))
    if s["user"] == "gutter":
        g = s["gutter"]
        pairs = [(t[0], t[1]), (t[2], t[3])]
        return "".join(f'<div style="display:flex;gap:28px;margin-top:{s["turn_gap"] if i else 0}px;margin-left:-{g + 28}px">'
                       f'<div style="width:{g}px;flex:none;padding-top:3px">{u}</div><div style="flex:1;min-width:0">{a}</div></div>'
                       for i, (u, a) in enumerate(pairs))
    return "".join(f'<div style="margin-top:{s["turn_gap"] if i else 0}px">{x}</div>' for i, x in enumerate(t))

def frame(s, *, side="#181716", main="#181716"):
    col = s["col"]
    sb = sidebar(side, title_col="#A19D95", nav_col="#C4C0B9", icon_col="#7F7B74", sel=0)
    header = (f'<div style="position:absolute;left:22px;top:15px;font-family:{SF};font-size:13.5px;font-weight:500;color:#A19D95">{s["title"]}</div>'
              f'{panel_btn()}')
    convo = (f'<div style="position:absolute;left:0;right:0;top:52px;bottom:142px;overflow:hidden;'
             f'-webkit-mask-image:linear-gradient(to bottom,transparent 0,black 40px)">'
             f'<div style="position:absolute;left:50%;transform:translateX(-50%);bottom:18px;width:{col}px">{conversation(s)}</div></div>')
    comp = bottom_col(composer(col + 40, h=96, bg="#22211F", ph="Reply", ph_size=15.5), bottom=22, width=col + 40)
    return sb + f'<div style="position:absolute;left:248px;top:0;right:0;bottom:0;background:{main}">{header}{convo}{comp}</div>'

VARIANTS = [
    ("Chat1", "1 · SF, calmer: semibold in place of bold, warm bubbles, a quiet step line",
     S(), ()),
    ("Chat2", "2 · New York for answers, SF for everything else",
     S(answer_font=SERIF, size=17, lh=1.6, strong_w=600, user_font=SF, user_size=15.5, step="line", table="lines", draft="quote"), ()),
    ("Chat3", "3 · A thread: names and marks, no bubbles",
     S(user="named", user_col="#D9D5CE", size=15.5, lh=1.6, step="chip", table="sheet", draft="paper", turn_gap=30), ()),
    ("Chat4", "4 · Your words as headings, answers as a document",
     S(user="heading", user_col="#ECE9E3", size=16, lh=1.65, step="margin", table="lines", draft="quote", turn_gap=44, col=620), ()),
    ("Chat5", "5 · Geist, emphasis by brightness, not weight",
     S(font=GEIST, size=15.5, lh=1.62, body="#BDB8B0", strong="#F0EDE7", strong_w=500, track="-.006em", user_bg="#2A2826",
       table="quiet", draft="block"), (GEIST,)),
    ("Chat7", "7 · Your words in the gutter, the answer beside them",
     S(user="gutter", user_col="#A19D95", user_size=13.5, size=15.5, lh=1.62, step="files", table="lines", draft="block", col=600, turn_gap=40), ()),
    ("Chat8", "8 · Answer first: a lead sentence, then the detail",
     S(lead=True, user="plain", user_col="#8C8880", user_size=15, body="#BDB8B0", size=15.5, step="files", table="quiet", draft="quote", turn_gap=40), ()),
    ("Chat9", "9 · Dense, for scanning: 14.5 pt, tight rows, small bubbles",
     S(size=14.5, lh=1.55, user_size=14, user_bg="#2A2826", step="line", table="lines", draft="block", turn_gap=26, para_gap=10, col=620), ()),
    ("Chat10", "10 · Instrument Sans, your turns as soft bands",
     S(font=INSTR, size=16, lh=1.6, user="band", user_bg="rgba(255,255,255,.035)", user_col="#CFCBC4", user_size=15.5, step="files", table="quiet",
       draft="paper", turn_gap=30), (INSTR,)),
    ("Chat11", "11 · New York lead, SF body, plain right-hand messages",
     S(lead=True, head_font=SERIF, user="plain", user_col="#A19D95", user_size=15, size=15.5, step="line", table="sheet", draft="block"), ()),
    ("Chat12", "12 · SF Rounded, friendly but grown-up",
     S(font=RND, size=16, lh=1.6, strong_w=600, user_bg="#2B2926", step="chip", table="quiet", draft="block", turn_gap=34), ()),
    ("Chat6", "6 · Bigger and roomier, a margin rule for your messages",
     S(size=17, lh=1.68, col=680, user="margin", user_col="#BDB8B0", step="chip", table="quiet", draft="block", turn_gap=40, para_gap=16), ()),
]

for name, title, s, extra in VARIANTS:
    open(os.path.join(OUT, f"{name}.dc.html"), "w").write(board(title, frame(s), "#181716", SF, extra))
print("\n".join(f"{v[0]}\t{v[1]}" for v in VARIANTS))
