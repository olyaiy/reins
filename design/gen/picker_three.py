import sys, os, json
sys.path.insert(0, os.path.dirname(__file__))
from common import *
import picker_redesign as base
from picker_redesign import L, STARF, LEVELS, RAIL, RECENT, chk, star, stage
from picker_close import strip
OUT = sys.argv[1]
W, H = base.W, base.H

# Three takes on "Lighter, lifted, no badges" (Round 4 · 3): same calm, no
# badges, a lifted surface; each changes layout and surface, not just tone.

def lifted(bg="#262626", r=16):
    return f"border-radius:{r}px;background:{bg};box-shadow:inset 0 1px 0 rgba(255,255,255,0.09),inset 0 0 0 1px rgba(255,255,255,0.06),0 24px 56px rgba(0,0,0,0.55);overflow:hidden;position:relative"

SEARCH_ROW = lambda pad=17, h=46, color="#8E8E8E", size=13.5: f'<div style="display:flex;align-items:center;gap:9px;font-size:{size}px;color:{color};height:{h}px;padding:0 {pad}px">{icon(SEARCH,14,2.2)}Search models</div>'

boards = []

# ── 3a · Warm, and the model's facts live in its row ────────────────────
# Warm near-black like the app's dark theme. No dividers at all. The chosen
# row grows a second line with its facts; the right column is only reasoning.
def ra(lg, name, sel=False, starred=False, sub=""):
    second = f'<div style="font-size:11.5px;color:#A29C93;margin:3px 0 0 26px">{sub}</div>' if sel and sub else ''
    return f'''<div style="margin:0 6px;border-radius:10px;padding:{"8px 11px" if sel else "0 11px"};{"background:rgba(255,245,230,0.08);" if sel else "height:34px;display:flex;align-items:center;"}">
  <div style="display:flex;align-items:center;gap:11px;width:100%"><span style="color:{"#FFF8EE" if sel else "#C9C2B8"};display:inline-flex">{L(lg,15)}</span>
  <span style="font-size:13.5px;color:{"#FFF8EE" if sel else "#DCD5CB"};font-weight:{600 if sel else 400}">{name}</span><span style="flex:1"></span>{star(True,12) if starred else ""}</div>{second}</div>'''
raila = ''.join(f'<span style="width:34px;height:34px;display:flex;align-items:center;justify-content:center;color:#FFF8EE;opacity:0.4">{L(n,17)}</span>' for n in RAIL)
lva = ''.join(f'<div style="height:34px;margin:0 6px;border-radius:10px;display:flex;align-items:center;gap:12px;padding:0 11px;font-size:13.5px;{"background:rgba(255,245,230,0.08);color:#FFF8EE;font-weight:600;" if n==3 else "color:#C9C2B8;"}">{strip(n, n==3)}{nm}<span style="margin-left:auto">{chk(13) if n==3 else ""}</span></div>' for nm, n in LEVELS)
pa = f'''<div style="{lifted("#2A2826")};height:300px;display:flex">
  <div style="width:56px;display:flex;flex-direction:column;align-items:center;padding-top:10px;gap:3px">
    <span style="width:34px;height:34px;border-radius:10px;background:rgba(255,245,230,0.12);display:flex;align-items:center;justify-content:center;color:#FFF8EE"><svg width="15" height="15" viewBox="0 0 24 24">{STARF}</svg></span>{raila}</div>
  <div style="width:330px">{SEARCH_ROW(color="#8F887F")}
    {ra("anthropic","Opus 5.5",True,True,"1M context · sees images · $4 in, $20 out")}{ra("nous","DeepSeek V4.1 Flash 1017",starred=True)}
    <div style="font-size:11.5px;color:#857E75;padding:10px 17px 4px">Recent</div>{"".join(ra(lg,n) for lg,n in RECENT[:3])}</div>
  <div style="flex:1;padding-top:8px">{lva}</div>
</div>'''
boards.append(("PickThreeWarm.dc.html", "3a · Warm, no dividers, facts in the chosen row", stage(pa, 605),
    "The warm near-black of the app's dark theme instead of neutral grey, and no dividers at all: the columns are held apart by space. The chosen model grows a second line with its facts, so the right column is only reasoning, with a check on the level you're on."))

# ── 3b · Logos across the top ───────────────────────────────────────────
# The rail turns into a row of logos under the search; two columns below.
def rb(lg, name, prov, sel=False, starred=False):
    return f'''<div style="height:36px;margin:0 8px;border-radius:10px;{"background:rgba(255,255,255,0.09);" if sel else ""}display:flex;align-items:center;gap:11px;padding:0 11px">
  <span style="color:{"#FFF" if sel else "#C8C8C8"};display:inline-flex">{L(lg,15)}</span>
  <span style="font-size:13.5px;color:{"#FFF" if sel else "#DADADA"};font-weight:{600 if sel else 400}">{name}</span>
  <span style="font-size:12px;color:#7A7A7A">{prov}</span><span style="flex:1"></span>{star(True,12) if starred else ""}</div>'''
tabs = f'<span style="width:30px;height:30px;border-radius:9px;background:rgba(255,255,255,0.12);display:flex;align-items:center;justify-content:center;color:#FFF"><svg width="14" height="14" viewBox="0 0 24 24">{STARF}</svg></span>' + ''.join(f'<span style="width:30px;height:30px;display:flex;align-items:center;justify-content:center;color:#FFF;opacity:0.4">{L(n,16)}</span>' for n in RAIL)
lvb = ''.join(f'<div style="height:36px;margin:0 8px;border-radius:10px;display:flex;align-items:center;gap:12px;padding:0 12px;font-size:13.5px;{"background:rgba(255,255,255,0.09);color:#FFF;font-weight:600;" if n==3 else "color:#C8C8C8;"}">{strip(n, n==3)}{nm}</div>' for nm, n in LEVELS)
pb = f'''<div style="{lifted("#262626", 18)}">
  {SEARCH_ROW(18, 48)}
  <div style="display:flex;gap:4px;padding:0 13px 10px">{tabs}</div>
  <div style="display:flex">
    <div style="flex:1;padding-bottom:10px">{rb("anthropic","Opus 5.5","Anthropic",True,True)}{rb("nous","DeepSeek V4.1 Flash 1017","Nous",starred=True)}
      <div style="font-size:11.5px;color:#7A7A7A;padding:10px 19px 4px">Recent</div>{rb("deepseek","DeepSeek V4.1 Flash","DeepSeek")}{rb("anthropic","Sonnet 5.5","Anthropic")}</div>
    <div style="width:186px;padding-bottom:10px">{lvb}</div></div>
</div>'''
boards.append(("PickThreeTop.dc.html", "3b · Provider logos across the top", stage(pb, 600),
    "The rail becomes a row of logos under the search, so the panel is just two columns: models and reasoning. Each row names its provider in grey. Rounder corners and taller rows make it feel more like a sheet than a toolbar."))

# ── 3c · Reasoning as a strip along the foot ────────────────────────────
# Rail and list on top; reasoning spans the bottom as one wide control, with
# the chosen model's facts beside it. Larger type, fewer rows.
def rc(lg, name, sel=False, starred=False):
    return f'''<div style="height:40px;margin:0 7px;border-radius:11px;{"background:rgba(255,255,255,0.09);" if sel else ""}display:flex;align-items:center;gap:12px;padding:0 12px">
  <span style="color:{"#FFF" if sel else "#C8C8C8"};display:inline-flex">{L(lg,16)}</span>
  <span style="font-size:14.5px;color:{"#FFF" if sel else "#DADADA"};font-weight:{600 if sel else 400};letter-spacing:-0.15px">{name}</span><span style="flex:1"></span>{star(True,13) if starred else ""}{chk(14) if sel else ""}</div>'''
railc = ''.join(f'<span style="width:36px;height:36px;display:flex;align-items:center;justify-content:center;color:#FFF;opacity:0.4">{L(n,18)}</span>' for n in RAIL[:4])
segc = ''.join(f'<span style="flex:1;height:30px;display:flex;align-items:center;justify-content:center;border-radius:8px;font-size:12.5px;{"background:rgba(255,255,255,0.14);color:#FFF;font-weight:600;" if n==3 else "color:#9E9E9E;"}">{nm}</span>' for nm, n in LEVELS)
pc = f'''<div style="{lifted("#272727", 18)}">
  <div style="display:flex">
    <div style="width:58px;display:flex;flex-direction:column;align-items:center;padding-top:10px;gap:3px">
      <span style="width:36px;height:36px;border-radius:11px;background:rgba(255,255,255,0.12);display:flex;align-items:center;justify-content:center;color:#FFF"><svg width="16" height="16" viewBox="0 0 24 24">{STARF}</svg></span>{railc}</div>
    <div style="flex:1;padding-bottom:8px">{SEARCH_ROW(19, 50, size=14.5)}
      {rc("anthropic","Opus 5.5",True,True)}{rc("nous","DeepSeek V4.1 Flash 1017",starred=True)}{rc("deepseek","DeepSeek V4.1 Flash")}{rc("anthropic","Sonnet 5.5")}</div></div>
  <div style="margin:0 12px 12px;padding:10px 12px 12px;border-radius:12px;background:rgba(0,0,0,0.18)">
    <div style="display:flex;align-items:center;font-size:12px;color:#8E8E8E;margin-bottom:8px"><span>Reasoning</span><span style="margin-left:auto">1M context · sees images · $4 in, $20 out</span></div>
    <div style="display:flex;gap:3px">{segc}</div></div>
</div>'''
boards.append(("PickThreeFoot.dc.html", "3c · Bigger rows, reasoning along the foot", stage(pc, 520),
    "Bigger type and rows, fewer of them. Reasoning moves out of its column into one wide strip along the foot, sunk slightly into the panel, with the model's facts on the same line. The panel gets narrower, so it sits closer to the button."))

for name, title, body, why in boards:
    open(os.path.join(OUT, name), "w").write(page(title, W, H, "", body))
json.dump({b[0]: [b[1], b[3]] for b in boards}, open(os.path.join(OUT, "..", "three-why.json"), "w"))
print("\n".join(b[0] for b in boards))
