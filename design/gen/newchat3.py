"""New chat · round 2 (redo): five whole-look variations each of B (one
surface) and C (start where it will live), then five mixes.

Each board changes several things at once: layout, surfaces, the composer,
what fills the empty space, colour and type. Reins is for everyday people,
so nothing here mentions folders, files or branches.
"""
import sys, os
sys.path.insert(0, os.path.dirname(__file__))
from newchat_parts import *
OUT = sys.argv[1]

BOARDS = []
def add(name, title, inner, win, font=SF, extra=(), color="#ECE9E3"):
    BOARDS.append((name, title, inner, win, font, extra, color))

# =============================================================== B row =====
# B·1 Warm halo: the composer glows faintly, mic beside the model, icons on chats.
win = "#171513"
add("B1", "B·1 · Warm halo, voice beside send",
    sidebar(win, icons=True) + f'''<div style="position:absolute;left:248px;top:0;right:0;bottom:0">{panel_btn()}
    {center(composer(680, h=150, bg="#24221F", ph="What's on your mind?", ph_size=19, ph_font=SFD, glow="rgba(217,119,87,.07)", mic=True))}</div>''', win)

# B·2 Notepad: a tall sheet you write into, labelled tools, quieter sidebar, Instrument Sans.
win = "#151413"
add("B2", "B·2 · A tall notepad with labelled tools",
    sidebar(win, title_col="#9E9A93", groups=True) + f'''<div style="position:absolute;left:248px;top:0;right:0;bottom:0">{panel_btn()}
    {center(composer(740, h=280, bg="#201F1D", ph="Start typing. A rough thought is fine.", ph_size=22, ph_col="#6E6A64", caret=True,
                     shadow=True, tools=((CLIP, "Attach"), (GLOBE, "Search the web"))), top="45%")}</div>''', win, INSTR)

# B·3 Compact bar with starters: one-line composer, a hello, four things to try as rows. Geist.
win = "#161514"
add("B3", "B·3 · One-line bar, four things to try",
    sidebar(win, icons=True, times=True) + f'''<div style="position:absolute;left:248px;top:0;right:0;bottom:0">{panel_btn()}
    {center(greet(["Hi Alex."], font=GEIST, size=26, weight=500, track="-.03em", cols=("#DCD8D1",)) +
            '<div style="height:18px"></div>' + composer(640, h=60, bg="#23211F", ph="Ask anything", single=True, shadow=True, mic=True, show_model=False) +
            '<div style="height:18px"></div>' + starters(hl=-1, size=14), top="44%", width=640)}
    <div style="position:absolute;left:50%;transform:translateX(-50%);bottom:24px">{model("#8C8880", "#5F5B55", 12.5)}</div></div>''', win, GEIST)

# B·4 Icon rail: the sidebar shrinks to a rail, the page is all composer. One "keep going" row. SF Rounded.
win = "#161514"
add("B4", "B·4 · Icon rail, everything to the composer",
    rail(win) + f'''<div style="position:absolute;left:64px;top:0;right:0;bottom:0">{panel_btn()}
    {center(composer(780, h=168, bg="#23211F", ph="What are we doing today?", ph_size=24, ph_font=RND, shadow=True, mic=True) +
            f'<div style="margin-top:14px;display:flex;align-items:center;gap:10px;padding:0 14px;height:36px;border-radius:8px;font-size:13.5px;color:#8C8880">'
            f'<span style="display:inline-flex">{ic(CHAT,15)}</span><span>Keep going with</span><span style="color:#CFCBC4">Why my rent went up</span><span style="flex:1"></span><span style="color:#5F5B55">now</span></div>',
            top="44%", width=780)}</div>''', win, RND)

# B·5 Lit surface: a soft light falls on the middle, greeting above, model and hints below the box. Bricolage head.
win = "#141312"
add("B5", "B·5 · Soft light, settings below the box",
    sidebar("transparent", title_col="#A9A49C") + f'''<div style="position:absolute;inset:0;background:radial-gradient(ellipse 700px 460px at 58% 44%, rgba(255,240,220,.055), transparent 70%);pointer-events:none"></div>
    <div style="position:absolute;left:248px;top:0;right:0;bottom:0">{panel_btn()}
    {center(greet(["Evening, Alex."], font=BRICO, size=44, weight=350, track="-.035em", cols=("#DAD5CD",), align="center") +
            '<div style="height:28px"></div>' + composer(700, h=130, bg="#211F1D", ph="Ask, write, plan, or drop in a photo", ph_size=17, shadow=True, show_model=False) +
            f'<div style="display:flex;align-items:center;margin-top:10px;padding:0 4px">{model("#8C8880", "#5F5B55", 12.5)}<span style="flex:1"></span>'
            f'<span style="font-size:12px;color:#5F5B55">⏎ send&nbsp;&nbsp;&nbsp;⇧⏎ new line</span></div>', top="44%")}</div>''', win, SF, (BRICO,))

# =============================================================== C row =====
WELL_WIN, WELL = "#121110", "#1B1A18"
def well(inner, *, left=248, bg=WELL):
    return f'<div style="position:absolute;left:{left}px;top:8px;right:8px;bottom:8px;background:{bg};border-radius:14px;overflow:hidden">{panel_btn("#807C75")}{inner}</div>'

# C·1 Starters above the composer: the greeting, then four rows to try, all on the column. SF Display.
add("C1", "C·1 · Greeting, then four things to try",
    sidebar(WELL_WIN, times=True) + well(
        bottom_col(greet(["Good evening.", "Where should we start?"], size=34, weight=400) + '<div style="height:22px"></div>' +
                   starters(hl=0, chev=True), bottom=168, width=656) +
        bottom_col(composer(676, h=112, mic=True), bottom=22, width=676)), WELL_WIN)

# C·2 Pick up where you left off: the last chat's final line as a quote, one click back in. Instrument Sans.
q = "So your rent can rise 2.5% this year under the guideline, and what they asked for is 4%. You can push back, and here's a short reply you could send."
add("C2", "C·2 · Pick up where you left off",
    sidebar(WELL_WIN, sel=None, times=True) + well(
        bottom_col(greet(["Welcome back, Alex."], font=INSTR, size=32, weight=450, track="-.02em", cols=("#ECE9E3",)) +
                   f'''<div style="margin-top:26px;padding:16px 18px;border-radius:14px;background:rgba(255,255,255,.035)">
                     <div style="display:flex;align-items:center;gap:8px;font-size:13px;color:#8C8880"><span style="display:inline-flex">{ic(CHAT,14)}</span><span style="color:#CFCBC4">Why my rent went up</span><span style="flex:1"></span><span>Continue</span>{ic(CHEVR,13)}</div>
                     <div style="margin-top:10px;font-size:14.5px;line-height:1.55;color:#A19D95">{q}</div></div>''',
                   bottom=168, width=656) +
        bottom_col(composer(676, h=112, ph="Ask something new"), bottom=22, width=676)), WELL_WIN, INSTR)

# C·3 Docked: the composer is the bottom of the well itself, the greeting sits big and light in the middle.
add("C3", "C·3 · Docked composer, big light greeting",
    sidebar(WELL_WIN, icons=True) + well(
        f'<div style="position:absolute;left:96px;top:50%;transform:translateY(-60%)">{greet(["Good evening.", "Bring me a messy idea."], size=56, weight=300, track="-.035em")}</div>' +
        f'''<div style="position:absolute;left:0;right:0;bottom:0;height:150px;background:#22211F;display:flex;justify-content:center">
            <div style="width:760px;padding-top:6px">{composer(760, h=138, bg="transparent", ph="Ask anything", ph_size=17, mic=True)}</div></div>'''), WELL_WIN)

# C·4 Paper: the same layout in light mode, warm paper and ink. Figtree.
PWIN, PWELL = "#E7E2D9", "#F6F3EE"
add("C4", "C·4 · Paper, the light version",
    sidebar(PWIN, times=True, title_col="#4A4741", nav_col="#2A2926", meta_col="#9A958C", icon_col="#6B6862") +
    f'''<div style="position:absolute;left:248px;top:8px;right:8px;bottom:8px;background:{PWELL};border-radius:14px;box-shadow:0 1px 2px rgba(60,50,40,.06)">{panel_btn("#8E8A83")}
      {bottom_col(greet(["Good evening.", "Bring me a messy idea."], font=FIG, size=36, weight=450, track="-.02em", cols=("#1F1E1C", "#A19B91")), bottom=190, width=656)}
      {bottom_col(composer(676, h=112, bg="#FFFFFF", ph_col="#A19B91", icon_col="#6B6862", send_bg="#E7E2D9", send_fg="#9A958C",
                           model_cols=("#2A2926", "#9A958C"), shadow=False, mic=True).replace("min-height", "box-shadow:0 1px 2px rgba(60,50,40,.08),0 10px 30px rgba(60,50,40,.08);min-height"), bottom=22, width=676)}
    </div>''', PWIN, FIG, color="#1F1E1C")

# C·5 Bold and warm: a big confident greeting with a warm second line, recent chats grouped by spacing. Geist.
add("C5", "C·5 · Big and warm, grouped recents",
    sidebar(WELL_WIN, groups=True, times=True) + well(
        bottom_col(greet(["Hi Alex,", "what's next?"], font=GEIST, size=60, weight=500, track="-.045em", cols=("#ECE9E3", "#D9A37A"), lh=1.02), bottom=180, width=700) +
        bottom_col(composer(720, h=112, ph="Ask anything, or drop in a photo", mic=True), bottom=22, width=720)), WELL_WIN, GEIST)

# =============================================================== mixes =====
win = "#161514"
add("M1", "Mix·1 · B's one surface, C's bottom layout, things to try",
    sidebar(win, icons=True) + f'''<div style="position:absolute;left:248px;top:0;right:0;bottom:0">{panel_btn()}
    {bottom_col(greet(["Good evening.", "Where should we start?"], size=34) + '<div style="height:20px"></div>' + starters(hl=-1), bottom=176, width=656)}
    {bottom_col(composer(676, h=120, bg="#22211F", shadow=True, mic=True), bottom=28, width=676)}</div>''', win)

add("M2", "Mix·2 · C's well, B's glowing box in the middle, pick up row",
    sidebar(WELL_WIN, times=True) + well(
        center(greet(["Evening, Alex."], size=30, weight=450, cols=("#DCD8D1",), align="center") + '<div style="height:24px"></div>' +
               composer(680, h=140, bg="#272624", ph="What's on your mind?", ph_size=18, glow="rgba(217,119,87,.06)", mic=True) +
               f'<div style="margin-top:14px;display:flex;align-items:center;gap:10px;padding:0 14px;height:36px;font-size:13.5px;color:#8C8880">'
               f'<span style="display:inline-flex">{ic(CHAT,15)}</span><span>Keep going with</span><span style="color:#CFCBC4">Why my rent went up</span></div>', top="46%", width=680)), WELL_WIN)

add("M3", "Mix·3 · Icon rail, docked composer, big greeting",
    rail(WELL_WIN) + well(
        f'<div style="position:absolute;left:50%;top:44%;transform:translate(-50%,-50%);width:760px">{greet(["Good evening.", "Bring me a messy idea."], size=52, weight=300, track="-.035em")}</div>' +
        f'''<div style="position:absolute;left:0;right:0;bottom:0;height:150px;background:#22211F;display:flex;justify-content:center">
            <div style="width:760px;padding-top:6px">{composer(760, h=138, bg="transparent", ph="Ask anything", ph_size=17, mic=True)}</div></div>''', left=64), WELL_WIN)

win = "#151413"
add("M4", "Mix·4 · One surface, the notepad at the bottom, two-tone greeting",
    sidebar(win, title_col="#9E9A93", times=True) + f'''<div style="position:absolute;left:248px;top:0;right:0;bottom:0">{panel_btn()}
    {bottom_col(greet(["Good evening.", "A rough thought is fine."], font=INSTR, size=36, weight=450, track="-.02em"), bottom=300, width=700)}
    {bottom_col(composer(720, h=240, bg="#201F1D", ph="Start typing", ph_size=20, ph_col="#6E6A64", caret=True, shadow=True,
                         tools=((CLIP, "Attach"), (GLOBE, "Search the web"))), bottom=28, width=720)}</div>''', win, INSTR)

add("M5", "Mix·5 · Paper, B's centred box with things to try",
    sidebar(PWIN, icons=True, title_col="#4A4741", nav_col="#2A2926", meta_col="#9A958C", icon_col="#6B6862") +
    f'''<div style="position:absolute;left:248px;top:8px;right:8px;bottom:8px;background:{PWELL};border-radius:14px">{panel_btn("#8E8A83")}
    {center(greet(["What are we making?"], font=FIG, size=30, weight=500, track="-.02em", cols=("#1F1E1C",), align="center") + '<div style="height:22px"></div>' +
            composer(660, h=128, bg="#FFFFFF", ph="Ask anything", ph_col="#A19B91", icon_col="#6B6862", send_bg="#E7E2D9", send_fg="#9A958C",
                     model_cols=("#2A2926", "#9A958C"), mic=True).replace("min-height", "box-shadow:0 1px 2px rgba(60,50,40,.08),0 14px 40px rgba(60,50,40,.10);min-height") +
            '<div style="height:18px"></div>' + starters(color="#4A4741", icon_col="#9A958C", hl=-1), top="46%", width=660)}</div>''', PWIN, FIG, color="#1F1E1C")

for name, title, inner, win, font, extra, color in BOARDS:
    open(os.path.join(OUT, f"New{name}.dc.html"), "w").write(board(title, inner, win, font, extra, color))
print("\n".join(f"New{b[0]}\t{b[1]}" for b in BOARDS))
