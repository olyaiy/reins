"""Chat view, judged on real chats: each of several looks applied to the
same real conversations, in the colours the app actually uses.

The chats are private, so they are never stored in this repo. Extract them
to JSON first (a list of {"k": "user"|"text"|"tool", "text": ...} items,
with tool arguments removed), then:

    ICONS=... python3 gen/realchat.py <chats-dir> <out-dir>

Each chat JSON in <chats-dir> becomes one row of boards in <out-dir>.
"""
import sys, os, re, json, html
sys.path.insert(0, os.path.dirname(__file__))
import newchat_parts as P
from newchat_parts import *
CHATS_DIR, OUT = sys.argv[1], sys.argv[2]
P.H = 1000
SERIF = "ui-serif, 'New York', Georgia, serif"
MONO = "ui-monospace, 'SF Mono', Menlo, monospace"
CHECK = '<path d="M5 12.5l4.5 4.5L19 7.5"></path>'
CHEVR = '<path d="M9 6l6 6-6 6"></path>'

# Surfaces from the app's palette: Coal is what's set today, Graphite the default.
COAL = dict(page="#0E0E0E", composer="#181818", bubble="#212121", fill="rgba(255,255,255,.04)")
GRAPHITE = dict(page="#181716", composer="#22211F", bubble="#2B2A27", fill="rgba(255,255,255,.04)")

def look(**k):
    base = dict(font=RND, size=16, lh=1.5, measure=560, body="#CFCAC2", strong="#ECE9E3", strong_w=600,
                note="#8F8B84", note_size=13.5, code_size=14, code_col="#CFCBC4", pal=COAL,
                para_gap=18, item_gap=8, user_font=None, answer_font=None, head_w=600)
    base.update(k)
    return base

LOOKS = [
    ("A", "As built today: SF Rounded 16/24 on Coal", look()),
    ("B", "SF Pro instead of Rounded, 16/25", look(font=SF, lh=1.56)),
    ("C", "New York for answers, 17/27", look(font=SF, answer_font=SERIF, size=17, lh=1.6, code_size=14.5, measure=580)),
    ("D", "Smaller and quieter: SF Pro 15/23.5, emphasis by brightness", look(font=SF, size=15, lh=1.57, body="#B9B4AC", strong="#F0EDE7", strong_w=500, code_size=13.5)),
    ("E", "SF Pro on Graphite, a touch warmer and softer", look(font=SF, lh=1.56, pal=GRAPHITE, body="#CBC6BE")),
    ("F", "Geist on Graphite, 15.5/25", look(font=GEIST, size=15.5, lh=1.6, pal=GRAPHITE, code_size=13.5)),
]

# ------------------------------------------------------------------ markdown
def inline(s, L):
    s = html.escape(s, quote=False)
    s = re.sub(r"`([^`]+)`", lambda m: f'<code style="font-family:{MONO};font-size:{L["code_size"]}px;color:{L["code_col"]}">{m.group(1)}</code>', s)
    s = re.sub(r"\*\*(.+?)\*\*", lambda m: f'<b style="font-weight:{L["strong_w"]};color:{L["strong"]}">{m.group(1)}</b>', s)
    s = re.sub(r"(?<![\w*])\*(?!\s)(.+?)(?<!\s)\*(?!\w)", r"<i>\1</i>", s)
    return s

def markdown(text, L, *, note=False):
    f = L["answer_font"] or L["font"]
    size = L["note_size"] if note else L["size"]
    col = L["note"] if note else L["body"]
    lines = text.split("\n")
    blocks, i = [], 0
    while i < len(lines):
        ln = lines[i]
        if not ln.strip():
            i += 1; continue
        if ln.startswith("```"):
            j = i + 1
            while j < len(lines) and not lines[j].startswith("```"): j += 1
            code = html.escape("\n".join(lines[i + 1:j]))
            blocks.append(("code", f'<pre style="margin:0;padding:12px 14px;border-radius:10px;background:{L["pal"]["composer"]};font-family:{MONO};font-size:12.5px;line-height:1.5;color:{L["body"]};white-space:pre-wrap">{code}</pre>'))
            i = j + 1; continue
        if ln.startswith("|"):
            rows = []
            while i < len(lines) and lines[i].startswith("|"):
                cells = [c.strip() for c in lines[i].strip().strip("|").split("|")]
                if not all(re.fullmatch(r":?-+:?", c) for c in cells): rows.append(cells)
                i += 1
            out = ""
            for r, cells in enumerate(rows):
                head = r == 0
                st = f"background:{L['pal']['fill']};border-radius:8px;font-weight:600;color:#A19D95;font-size:12.5px;" if head else f"color:{L['body']};font-size:{size - 1.5}px;"
                out += f'<div style="display:flex;gap:18px;padding:{7 if head else 6}px 12px;{st}">' + "".join(
                    f'<div style="flex:{1.6 if c == 0 else 1};min-width:0">{inline(x, L)}</div>' for c, x in enumerate(cells)) + "</div>"
            blocks.append(("table", f'<div style="font-family:{f};line-height:1.45">{out}</div>'))
            continue
        m = re.match(r"(#{1,4})\s+(.*)", ln)
        if m:
            hs = {1: 22, 2: 19, 3: 17, 4: 16}[len(m.group(1))]
            blocks.append(("head", f'<div style="font-family:{f};font-size:{hs}px;font-weight:{L["head_w"]};letter-spacing:-.01em;color:{L["strong"]}">{inline(m.group(2), L)}</div>'))
            i += 1; continue
        m = re.match(r"(\s*)([-*]|\d+\.)\s+(.*)", ln)
        if m:
            mark = "•" if m.group(2) in "-*" else m.group(2)
            blocks.append(("item", f'<div style="display:flex;gap:9px;padding-left:{len(m.group(1)) * 10}px;font-family:{f};font-size:{size}px;line-height:{L["lh"]};color:{col}">'
                                   f'<span style="color:#77736C;min-width:14px;text-align:right">{mark}</span><span style="flex:1">{inline(m.group(3), L)}</span></div>'))
            i += 1; continue
        para = [ln]
        i += 1
        while i < len(lines) and lines[i].strip() and not re.match(r"(\s*)([-*]|\d+\.)\s|#|\||```", lines[i]):
            para.append(lines[i]); i += 1
        blocks.append(("p", f'<p style="margin:0;font-family:{f};font-size:{size}px;line-height:{L["lh"]};color:{col}">{inline(" ".join(para), L)}</p>'))
    out = ""
    for n, (kind, h) in enumerate(blocks):
        gap = 0 if n == 0 else (6 if note else L["item_gap"] if kind == "item" and blocks[n - 1][0] == "item" else 8 if blocks[n - 1][0] == "head" else 22 if kind == "head" else L["para_gap"])
        out += f'<div style="margin-top:{gap}px">{h}</div>'
    return out

# ------------------------------------------------------------------ transcript
def step_tag(n, L):
    label = "Ran a command" if n == 1 else f"Ran {n} commands"
    return (f'<div style="display:inline-flex;align-items:center;gap:8px;height:28px;padding:0 10px 0 6px;border-radius:8px;background:{L["pal"]["fill"]};'
            f'font-family:{L["font"]};font-size:12.5px;color:#86827A"><span style="display:inline-flex;width:16px;justify-content:center;color:#77736C">{ic(CHECK,11,2.4)}</span>{label}'
            f'<span style="display:inline-flex;color:#5F5B55">{ic(CHEVR,10,2.2)}</span></div>')

def transcript(items, L):
    # Text right before a tool is a note to itself; the rest is the answer.
    out, n = [], len(items)
    i = 0
    while i < n:
        it = items[i]
        if it["k"] == "user":
            uf = L["user_font"] or L["font"]
            text = html.escape(it["text"]).replace("\n", "<br>")
            out.append(("user", f'<div style="display:flex;justify-content:flex-end"><div style="max-width:78%;padding:10px 15px;border-radius:16px;background:{L["pal"]["bubble"]};'
                                f'font-family:{uf};font-size:{L["size"]}px;line-height:1.45;color:{L["body"]}">{text}</div></div>'))
            i += 1
        elif it["k"] == "tool":
            j = i
            while j < n and items[j]["k"] == "tool": j += 1
            out.append(("step", step_tag(j - i, L)))
            i = j
        else:
            is_note = i + 1 < n and items[i + 1]["k"] == "tool"
            out.append(("note" if is_note else "answer", markdown(it["text"], L, note=is_note)))
            i += 1
    html_out = ""
    for k, (kind, h) in enumerate(out):
        prev = out[k - 1][0] if k else None
        gap = 0 if k == 0 else 34 if kind == "user" or prev == "user" and kind != "user" else 12
        html_out += f'<div style="margin-top:{gap}px">{h}</div>'
    return html_out

def window(chat, L, title, sel=0):
    pal = L["pal"]
    sb = sidebar(pal["page"], title_col="#A19D95", nav_col="#C4C0B9", icon_col="#7F7B74", sel=sel)
    col = L["measure"] + 56
    head = f'<div style="position:absolute;left:22px;top:15px;font-family:{SF};font-size:13.5px;font-weight:500;color:#A19D95">{html.escape(title)}</div>{panel_btn()}'
    convo = (f'<div style="position:absolute;left:0;right:0;top:52px;bottom:130px;overflow:hidden;-webkit-mask-image:linear-gradient(to bottom,transparent 0,black 40px)">'
             f'<div style="position:absolute;left:50%;transform:translateX(-50%);bottom:18px;width:{L["measure"]}px">{transcript(chat, L)}</div></div>')
    comp = bottom_col(composer(col, h=88, bg=pal["composer"], ph="Reply", ph_size=15.5), bottom=20, width=col)
    return sb + f'<div style="position:absolute;left:248px;top:0;right:0;bottom:0;background:{pal["page"]}">{head}{convo}{comp}</div>'

# The sidebar lists the user's real chat titles.
P.CHATS = [(t, CHAT, "") for t in ["why dont you use ?", "hi there what can you do?", "do you have access to agent…",
                                     "do these until we get 100% s…", "what can you do", "whats going on? explain. let…",
                                     "can remove display link mana…"]]

os.makedirs(OUT, exist_ok=True)
rows = []
for path in sorted(os.listdir(CHATS_DIR)):
    if not path.endswith(".json"): continue
    data = json.load(open(os.path.join(CHATS_DIR, path)))
    name = path[:-5]
    items = data["items"][-int(data.get("tail", 14)):]
    title = data.get("title", name)
    for key, label, L in LOOKS:
        fname = f"Real{name.capitalize()}{key}"
        doc = board(f"{label}", window(items, L, title, data.get("sel", 0)), L["pal"]["page"], L["font"], tuple(f for f in (L["font"], L["answer_font"]) if f in P.LINKS))
        open(os.path.join(OUT, fname + ".dc.html"), "w").write(doc)
        rows.append((name, key, fname, label))
print(json.dumps(rows))
