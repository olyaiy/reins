import sys, os, json
sys.path.insert(0, os.path.dirname(__file__))
from common import *
import picker_redesign as base  # reuses helpers; writes its boards too, harmlessly
from picker_redesign import L, STARF, STARO, CLOCK, LINES, COIN, SPARK, UP, RIGHT, LEVELS, RAIL, RECENT, bars, chk, star, stage
OUT = sys.argv[1]
W, H = base.W, base.H

# Four variations that stay close to today's picker: same three columns
# (providers, models, reasoning), cleaned up four different ways.

boards = []

def ring(r=13, bg="#1C1C1C", shadow="0 12px 32px rgba(0,0,0,0.45)", edge="rgba(255,255,255,0.08)"):
    return f"border-radius:{r}px;background:{bg};box-shadow:inset 0 0 0 1px {edge},{shadow};overflow:hidden;position:relative"

# ── 1 · Tone, not lines ─────────────────────────────────────────────────
# Columns separated by surface tone instead of hairlines; shortcuts only on
# the row under the pointer; labelled sections; bars brighter and calmer.
def r1(lg, name, sel=False, hover=False, starred=False, key=""):
    bg = "background:#2B2B2B;" if sel else ("background:#242424;" if hover else "")
    right = (star(True, 12) if starred else "") + (f'<span style="font-size:11.5px;color:#7A7A7A;margin-left:10px">{key}</span>' if hover else "")
    return f'''<div style="height:32px;margin:0 6px;border-radius:8px;{bg}display:flex;align-items:center;gap:10px;padding:0 10px">
  <span style="color:{"#FFF" if sel else "#B5B5B5"};display:inline-flex">{L(lg,15)}</span>
  <span style="font-size:13px;color:{"#FFF" if sel else "#D6D6D6"};font-weight:{600 if sel else 400}">{name}</span>
  <span style="flex:1"></span>{right}{chk(13) if sel else ""}</div>'''
def label1(text, ic=None):
    return f'<div style="display:flex;align-items:center;gap:7px;font-size:11.5px;color:#7A7A7A;padding:10px 16px 5px">{text}</div>'
rail1 = ''.join(f'<span style="width:34px;height:34px;border-radius:9px;display:flex;align-items:center;justify-content:center;color:#9E9E9E">{L(n,16)}</span>' for n in RAIL)
lv1 = ''.join(f'<div style="height:32px;margin:0 6px;border-radius:8px;display:flex;align-items:center;gap:11px;padding:0 10px;font-size:13px;{"background:#2E2E2E;color:#FFF;font-weight:600;" if n==3 else "color:#B5B5B5;"}">{bars(n, n==3)}{nm}</div>' for nm, n in LEVELS)
p1 = f'''<div style="{ring(14, "#1E1E1E")};height:300px;display:flex">
  <div style="width:52px;background:#191919;display:flex;flex-direction:column;align-items:center;padding-top:9px;gap:4px">
    <span style="width:34px;height:34px;border-radius:9px;background:#2E2E2E;display:flex;align-items:center;justify-content:center;color:#FFF"><svg width="15" height="15" viewBox="0 0 24 24">{STARF}</svg></span>
    <span style="height:6px"></span>{rail1}<span style="color:#7A7A7A;margin-top:6px">{icon(PLUS,16,1.7)}</span></div>
  <div style="width:350px">
    <div style="display:flex;align-items:center;gap:9px;font-size:13px;color:#7E7E7E;height:42px;margin:6px 6px 0;padding:0 10px;border-radius:9px;background:#252525">{icon(SEARCH,13,2.2)}Search models</div>
    {label1("Favourites")}{r1("anthropic","Opus 5.5",sel=True,starred=True)}{r1("nous","DeepSeek V4.1 Flash 1017",hover=True,starred=True,key="⌘2")}
    {label1("Recent")}{"".join(r1(lg,n) for lg,n in RECENT[:3])}</div>
  <div style="flex:1;background:#222222;padding:8px 0">{lv1}
    <div style="margin:12px 16px 0"><div style="display:flex;align-items:center;gap:7px;font-size:12.5px;font-weight:600;color:#F2F2F2;margin-bottom:4px">{L("anthropic",13)}Opus 5.5</div>{base.facts()}</div></div>
</div>'''
boards.append(("PickClose1.dc.html", "1 · Tone, not lines", stage(p1, 605),
    "Same three columns, told apart by shade instead of hairlines: the rail a step darker, reasoning a step lighter. Search becomes a filled field. Favourites gets a label like Recent. Shortcuts show only on the row you're pointing at, so the list stops looking like a spreadsheet."))

# ── 2 · Detail pane ─────────────────────────────────────────────────────
# Reasoning column becomes a proper detail pane: the model's name and facts
# lead, reasoning sits under them as a vertical meter. Shortcuts as plain text.
def r2(lg, name, prov, sel=False, starred=False, key=""):
    bg = "background:linear-gradient(#2C2C2C,#2C2C2C);box-shadow:inset 0 0 0 1px rgba(255,255,255,0.06);" if sel else ""
    return f'''<div style="height:34px;margin:0 6px;border-radius:9px;{bg}display:flex;align-items:center;gap:10px;padding:0 10px">
  <span style="color:{"#FFF" if sel else "#B0B0B0"};display:inline-flex">{L(lg,15)}</span>
  <span style="font-size:13px;color:{"#FFF" if sel else "#D6D6D6"};font-weight:{500 if sel else 400}">{name}</span>
  <span style="font-size:12px;color:#6A6A6A">{prov}</span><span style="flex:1"></span>
  {star(True,12) if starred else ""}<span style="font-size:11.5px;color:#5E5E5E;width:22px;text-align:right">{key}</span></div>'''
rail2 = ''.join(f'<span style="width:32px;height:32px;display:flex;align-items:center;justify-content:center;color:#8E8E8E">{L(n,16)}</span>' for n in RAIL)
meter = ''.join(f'<div style="display:flex;align-items:center;gap:10px;height:28px;font-size:12.5px;color:{"#FFF" if n==3 else "#8E8E8E"};font-weight:{600 if n==3 else 400}"><span style="width:6px;height:6px;border-radius:50%;background:{"#FFF" if n==3 else "transparent"};box-shadow:inset 0 0 0 1.5px {"#FFF" if n==3 else "#555"}"></span>{nm}</div>' for nm, n in LEVELS)
p2 = f'''<div style="{ring(16, "#1C1C1C", "0 20px 48px rgba(0,0,0,0.5)")};height:306px;display:flex">
  <div style="width:48px;display:flex;flex-direction:column;align-items:center;padding-top:10px;gap:4px;box-shadow:inset -1px 0 0 rgba(255,255,255,0.05)">
    <span style="width:32px;height:32px;border-radius:9px;background:#2C2C2C;display:flex;align-items:center;justify-content:center;color:#FFF"><svg width="15" height="15" viewBox="0 0 24 24">{STARF}</svg></span>{rail2}
    <span style="color:#6E6E6E;margin-top:4px">{icon(PLUS,15,1.7)}</span></div>
  <div style="width:362px;box-shadow:inset -1px 0 0 rgba(255,255,255,0.05)">
    <div style="display:flex;align-items:center;gap:9px;font-size:13.5px;color:#7E7E7E;height:46px;padding:0 16px">{icon(SEARCH,14,2.2)}Search models</div>
    {r2("anthropic","Opus 5.5","Anthropic",True,True,"⌘1")}{r2("nous","DeepSeek V4.1 Flash 1017","Nous",starred=True,key="⌘2")}
    <div style="font-size:11.5px;color:#6A6A6A;padding:10px 16px 4px">Recent</div>
    {r2("deepseek","DeepSeek V4.1 Flash","DeepSeek",key="⌘3")}{r2("anthropic","Haiku 5.5","Anthropic",key="⌘4")}{r2("anthropic","Sonnet 5.5","Anthropic",key="⌘5")}</div>
  <div style="flex:1;padding:16px 16px">
    <div style="display:flex;align-items:center;gap:8px;font-size:15px;font-weight:600;color:#FFF">{L("anthropic",16)}Opus 5.5</div>
    <div style="font-size:12px;color:#8A8A8A;margin:4px 0 10px;line-height:1.5">1M context · sees images<br>$4 in · $20 out</div>
    <div style="font-size:11.5px;color:#6A6A6A;margin:4px 0 2px">Reasoning</div>{meter}</div>
</div>'''
boards.append(("PickClose2.dc.html", "2 · A detail pane on the right", stage(p2, 605),
    "The right column reads top-down like a detail pane: the model you're on, its facts in two short lines, then reasoning as a ring meter. Each row names its provider in grey, so the list makes sense without the rail. Shortcuts stay, as plain grey numbers instead of chips."))

# ── 3 · Lighter glass ───────────────────────────────────────────────────
# A lighter, slightly lifted surface with a top highlight; the rail's logos
# dim until chosen; rows breathe more; bars become a 5-step strip per row.
def r3(lg, name, sel=False, starred=False):
    return f'''<div style="height:34px;margin:0 6px;border-radius:9px;{"background:rgba(255,255,255,0.09);" if sel else ""}display:flex;align-items:center;gap:11px;padding:0 11px">
  <span style="color:{"#FFF" if sel else "#C8C8C8"};display:inline-flex;opacity:{1 if sel else 0.85}">{L(lg,15)}</span>
  <span style="font-size:13.5px;color:{"#FFF" if sel else "#DADADA"};font-weight:{600 if sel else 400};letter-spacing:-0.1px">{name}</span>
  <span style="flex:1"></span>{star(True,12) if starred else ""}</div>'''
rail3 = ''.join(f'<span style="width:34px;height:34px;display:flex;align-items:center;justify-content:center;color:#FFF;opacity:{0.42}">{L(n,17)}</span>' for n in RAIL)
def strip(n, on):
    return '<span style="display:inline-flex;gap:2px">' + ''.join(f'<span style="width:5px;height:12px;border-radius:2px;background:{("#FFF" if on else "#9A9A9A") if k < n else "rgba(255,255,255,0.12)"}"></span>' for k in range(4)) + '</span>'
lv3 = ''.join(f'<div style="height:34px;margin:0 6px;border-radius:9px;display:flex;align-items:center;gap:12px;padding:0 11px;font-size:13.5px;{"background:rgba(255,255,255,0.09);color:#FFF;font-weight:600;" if n==3 else "color:#C8C8C8;"}">{strip(n, n==3)}{nm}</div>' for nm, n in LEVELS)
p3 = f'''<div style="border-radius:16px;background:#262626;box-shadow:inset 0 1px 0 rgba(255,255,255,0.09),inset 0 0 0 1px rgba(255,255,255,0.06),0 24px 56px rgba(0,0,0,0.55);overflow:hidden;height:306px;display:flex">
  <div style="width:54px;display:flex;flex-direction:column;align-items:center;padding-top:10px;gap:3px">
    <span style="width:34px;height:34px;border-radius:10px;background:rgba(255,255,255,0.12);display:flex;align-items:center;justify-content:center;color:#FFF"><svg width="15" height="15" viewBox="0 0 24 24">{STARF}</svg></span>{rail3}
    <span style="color:#FFF;opacity:0.35;margin-top:4px">{icon(PLUS,16,1.7)}</span></div>
  <div style="width:1px;background:rgba(255,255,255,0.06);margin:12px 0"></div>
  <div style="width:340px">
    <div style="display:flex;align-items:center;gap:9px;font-size:13.5px;color:#8E8E8E;height:46px;padding:0 17px">{icon(SEARCH,14,2.2)}Search models</div>
    {r3("anthropic","Opus 5.5",True,True)}{r3("nous","DeepSeek V4.1 Flash 1017",starred=True)}
    <div style="font-size:11.5px;color:#7A7A7A;padding:10px 17px 4px">Recent</div>
    {"".join(r3(lg,n) for lg,n in RECENT[:3])}</div>
  <div style="width:1px;background:rgba(255,255,255,0.06);margin:12px 0"></div>
  <div style="flex:1;padding-top:8px">{lv3}
    <div style="margin:10px 17px 0;font-size:11.5px;color:#8A8A8A;line-height:1.75">1M context · sees images<br>$4 in · $20 out</div></div>
</div>'''
boards.append(("PickClose3.dc.html", "3 · Lighter, lifted, no badges", stage(p3, 605),
    "A step lighter and lifted off the page, with a soft top highlight like a macOS popover. Provider logos rest dimmed until you pick one. Rows get a little more air, the ⌘ badges go, and reasoning bars become a chunkier four-step strip. Dividers stop short of the edges."))

# ── 4 · Compact and exact ───────────────────────────────────────────────
# Tighter rows, smaller type, keyboard-first: everything the original has,
# at Finder density; selection by a bright row, details as a footer line.
def r4(lg, name, sel=False, starred=False, key=""):
    return f'''<div style="height:28px;margin:0 5px;border-radius:6px;{"background:#3A3A3A;" if sel else ""}display:flex;align-items:center;gap:9px;padding:0 9px">
  <span style="color:{"#FFF" if sel else "#A8A8A8"};display:inline-flex">{L(lg,13)}</span>
  <span style="font-size:12.5px;color:{"#FFF" if sel else "#D0D0D0"};font-weight:{500 if sel else 400}">{name}</span>
  <span style="flex:1"></span>{star(True,11) if starred else ""}<span style="font-size:11px;color:{"#BDBDBD" if sel else "#5E5E5E"};margin-left:8px;font-variant-numeric:tabular-nums">{key}</span></div>'''
rail4 = ''.join(f'<span style="width:28px;height:28px;display:flex;align-items:center;justify-content:center;color:#9A9A9A">{L(n,14)}</span>' for n in RAIL)
lv4 = ''.join(f'<div style="height:28px;margin:0 5px;border-radius:6px;display:flex;align-items:center;gap:10px;padding:0 9px;font-size:12.5px;{"background:#3A3A3A;color:#FFF;font-weight:500;" if n==3 else "color:#B5B5B5;"}">{bars(n, n==3, 12)}{nm}<span style="margin-left:auto;font-size:11px;color:#5E5E5E">{["⌥0","⌥1","⌥2","⌥3","⌥4"][n]}</span></div>' for nm, n in LEVELS)
p4 = f'''<div style="{ring(11, "#1B1B1B")}">
  <div style="display:flex;align-items:center;gap:8px;font-size:12.5px;color:#7A7A7A;height:36px;padding:0 12px;box-shadow:inset 0 -1px 0 rgba(255,255,255,0.06)">{icon(SEARCH,12,2.2)}Search models<span style="margin-left:auto;font-size:11px;color:#5A5A5A">296</span></div>
  <div style="display:flex;height:220px">
    <div style="width:40px;display:flex;flex-direction:column;align-items:center;padding-top:6px;gap:2px;box-shadow:inset -1px 0 0 rgba(255,255,255,0.05)">
      <span style="width:28px;height:28px;border-radius:7px;background:#2E2E2E;display:flex;align-items:center;justify-content:center;color:#FFF"><svg width="13" height="13" viewBox="0 0 24 24">{STARF}</svg></span>{rail4}</div>
    <div style="width:330px;padding-top:5px;box-shadow:inset -1px 0 0 rgba(255,255,255,0.05)">
      {r4("anthropic","Opus 5.5",True,True,"⌘1")}{r4("nous","DeepSeek V4.1 Flash 1017",starred=True,key="⌘2")}
      <div style="font-size:11px;color:#6A6A6A;padding:7px 14px 3px">Recent</div>
      {"".join(r4(lg,n,key=f"⌘{i+3}") for i,(lg,n) in enumerate(RECENT))}</div>
    <div style="flex:1;padding-top:5px">{lv4}</div></div>
  <div style="display:flex;align-items:center;gap:14px;height:32px;padding:0 12px;box-shadow:inset 0 1px 0 rgba(255,255,255,0.06);font-size:11.5px;color:#8A8A8A">
    <span style="display:inline-flex;align-items:center;gap:6px;color:#D6D6D6;font-weight:500">{L("anthropic",12)}Opus 5.5</span><span>1M context</span><span>Sees images</span><span>$4 in · $20 out</span></div>
</div>'''
boards.append(("PickClose4.dc.html", "4 · Compact and exact", stage(p4, 560),
    "Everything the original has, at Finder density: smaller rows, a slim search bar with the model count, shortcuts as quiet numbers (⌥ for reasoning too). The chosen model's facts move to one line along the foot, so the reasoning column is only reasoning."))

for name, title, body, why in boards:
    open(os.path.join(OUT, name), "w").write(page(title, W, H, "", body))
json.dump({b[0]: [b[1], b[3]] for b in boards}, open(os.path.join(OUT, "..", "close-why.json"), "w"))
print("\n".join(b[0] for b in boards))
