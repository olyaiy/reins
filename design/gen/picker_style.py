import sys, os, json
sys.path.insert(0, os.path.dirname(__file__))
from common import *
import picker_redesign as base
from picker_redesign import L, STARF, LEVELS, RAIL, RECENT, star, stage
OUT = sys.argv[1]
W, H = base.W, base.H

# Round 4 · 3 ("Lighter, lifted, no badges") with its layout held exactly:
# rail, list, reasoning column with the facts under it. Only type, spacing,
# corners, tone and the selection style change.

def build(s):
    f = s["font"]
    sel_bg = s["sel"]
    def row(lg, name, sel=False, starred=False):
        sel_style = sel_bg if sel else ""
        return f'''<div style="height:{s["row"]}px;margin:0 {s["inset"]}px;border-radius:{s["r"]}px;{sel_style}display:flex;align-items:center;gap:{s["gap"]}px;padding:0 {s["pad"]}px">
  <span style="color:{s["hi"] if sel else s["mid"]};display:inline-flex;opacity:{1 if sel else s["iconDim"]}">{L(lg, s["icon"])}</span>
  <span style="font-family:{s.get("nameFont", f)};font-size:{s["size"]}px;color:{s["hi"] if sel else s["text"]};font-weight:{s["selW"] if sel else s["w"]};letter-spacing:{s["track"]}px">{name}</span>
  <span style="flex:1"></span>{starmark() if starred else ""}{selmark() if sel else ""}</div>'''
    def starmark():
        c = s.get("starColor")
        if not c: return star(True, s["star"])
        return f'<span style="color:{c};display:inline-flex"><svg width="{s["star"]}" height="{s["star"]}" viewBox="0 0 24 24">{STARF}</svg></span>'
    def selmark():
        if not s.get("selCheck"): return ""
        return f'<span style="color:{s["hi"]};display:inline-flex;margin-left:10px">{icon(CHECK, 12, 2)}</span>'
    def lvcheck(n):
        if n != 3 or not s.get("selCheck"): return ""
        return '<span style="margin-left:auto;display:inline-flex">' + icon(CHECK, 12, 2) + '</span>'
    def strip(n, on):
        if s.get("thinBars"):
            out = ''.join(f'<span style="width:2px;height:{3 + k * 3}px;border-radius:1px;background:{(s["hi"] if on else s["low"]) if k < n else s["off"]}"></span>' for k in range(4))
            return f'<span style="display:inline-flex;align-items:flex-end;gap:2px;height:12px;width:14px">{out}</span>'
        if s.get("noBars"): return ""
        return '<span style="display:inline-flex;gap:2px">' + ''.join(
            f'<span style="width:{s["bw"]}px;height:{s["bh"]}px;border-radius:{s["br"]}px;background:{(s["hi"] if on else s["low"]) if k < n else s["off"]}"></span>' for k in range(4)) + '</span>'
    rail = ''.join(f'<span style="width:{s["tile"]}px;height:{s["tile"]}px;display:flex;align-items:center;justify-content:center;color:{s["hi"]};opacity:{s["railDim"]}">{L(n, s["railIcon"])}</span>' for n in RAIL)
    lv = ''.join(f'<div style="height:{s["row"]}px;margin:0 {s["inset"]}px;border-radius:{s["r"]}px;display:flex;align-items:center;gap:{s["gap"]+1}px;padding:0 {s["pad"]}px;font-family:{f};font-size:{s["size"]}px;letter-spacing:{s["track"]}px;{(sel_bg + "color:" + s["hi"] + ";font-weight:" + str(s["selW"]) + ";") if n==3 else "color:" + s["text"] + ";"}">{strip(n, n==3)}{nm}{lvcheck(n)}</div>' for nm, n in LEVELS)
    div = f'<div style="width:1px;background:{s["line"]};margin:{s["lineInset"]}px 0"></div>'
    return f'''<div style="border-radius:{s["R"]}px;background:{s["bg"]};box-shadow:inset 0 1px 0 rgba(255,255,255,{s["highlight"]}),inset 0 0 0 1px {s["edge"]},{s["shadow"]};overflow:hidden;height:{s["h"]}px;display:flex;font-family:{f}">
  <div style="width:{s["railW"]}px;display:flex;flex-direction:column;align-items:center;padding-top:{s["top"]}px;gap:{s["railGap"]}px">
    <span style="width:{s["tile"]}px;height:{s["tile"]}px;border-radius:{s["r"]+1}px;background:{s["tileBg"]};display:flex;align-items:center;justify-content:center;color:{s["hi"]}"><svg width="{s["railIcon"]-2}" height="{s["railIcon"]-2}" viewBox="0 0 24 24">{STARF}</svg></span>{rail}
    <span style="color:{s["hi"]};opacity:{s["railDim"] * 0.85};margin-top:4px">{icon(PLUS, s["railIcon"]-1, 1.7)}</span></div>
  {div}
  <div style="width:{s["listW"]}px">
    <div style="display:flex;align-items:center;gap:9px;font-size:{s["size"]}px;color:{s["ph"]};height:{s["searchH"]}px;padding:0 {s["pad"] + s["inset"]}px;letter-spacing:{s["track"]}px">{icon(SEARCH, s["icon"]-1, 2.2)}Search models</div>
    {row("anthropic", "Opus 5.5", True, True)}{row("nous", "DeepSeek V4.1 Flash 1017", starred=True)}
    <div style="font-size:{s["label"]}px;color:{s["lab"]};padding:{s["labelPad"]};letter-spacing:{s["labelTrack"]}px;{s.get("labelExtra","")}">Recent</div>
    {"".join(row(lg, n) for lg, n in RECENT[:3])}</div>
  {div}
  <div style="flex:1;padding-top:{s["top"] - 2}px">{lv}
    <div style="margin:{s["factsTop"]}px {s["pad"] + s["inset"]}px 0;font-family:{s.get("factFont", f)};font-size:{s["fact"]}px;color:{s["lab"]};line-height:1.75;letter-spacing:{s.get("factTrack", 0)}px">1M context · sees images<br>$4 in · $20 out</div></div>
</div>'''

BASE = dict(font=FONT, size=13.5, w=400, selW=600, track=-0.1, row=34, inset=6, pad=11, gap=11, r=9, R=16, icon=15, star=12,
            iconDim=0.85, bg="#262626", sel="background:rgba(255,255,255,0.09);", hi="#FFFFFF", text="#DADADA", mid="#C8C8C8",
            low="#9A9A9A", off="rgba(255,255,255,0.12)", ph="#8E8E8E", lab="#7A7A7A", line="rgba(255,255,255,0.06)", lineInset=12,
            highlight=0.09, edge="rgba(255,255,255,0.06)", shadow="0 24px 56px rgba(0,0,0,0.55)", h=306, railW=54, top=10,
            railGap=3, tile=34, tileBg="rgba(255,255,255,0.12)", railIcon=17, railDim=0.42, listW=340, searchH=46, label=11.5,
            labelPad="10px 17px 4px", labelTrack=0, bw=5, bh=12, br=2, fact=11.5, factsTop=10)

ROUNDED = "ui-rounded, 'SF Pro Rounded', -apple-system, sans-serif"
DISPLAY = "-apple-system, 'SF Pro Display', BlinkMacSystemFont, sans-serif"
MONO = "ui-monospace, 'SF Mono', Menlo, monospace"

VARIANTS = [
    ("PickStyleRounded.dc.html", "Rounded and roomy",
     dict(font=ROUNDED, size=14, selW=600, track=0, row=38, r=11, R=18, inset=7, pad=12, gap=12, icon=16, h=330, searchH=50,
          tile=36, railIcon=18, bh=13, bw=5, br=2.5, bg="#272727", labelPad="12px 19px 5px", fact=12, factsTop=12),
     "SF Rounded, a size up, taller rows and rounder corners throughout, like the chat's own type. Softer and friendlier; the same three columns, just more room in each."),
    ("PickStyleTight.dc.html", "Tight and sharp",
     dict(font=DISPLAY, size=13, selW=500, track=-0.15, row=30, r=7, R=12, inset=5, pad=10, gap=10, icon=14, h=276, searchH=40,
          tile=30, railIcon=15, railW=48, bh=11, bw=4, br=1.5, bg="#232323", sel="background:rgba(255,255,255,0.11);",
          hi="#FFFFFF", text="#E2E2E2", lineInset=0, line="rgba(255,255,255,0.07)", highlight=0.06, labelPad="8px 15px 3px",
          shadow="0 16px 40px rgba(0,0,0,0.5)"),
     "SF Pro Display at 13, medium instead of bold for the chosen row, tighter rows and smaller corners. Dividers run edge to edge again. Crisper and denser, closer to a Mac menu."),
    ("PickStyleWarm.dc.html", "Warm, outlined selection",
     dict(bg="#29272A".replace("29272A", "2A2825"), sel="box-shadow:inset 0 0 0 1px rgba(255,240,220,0.22);background:rgba(255,240,220,0.04);",
          hi="#FFF7EC", text="#DED6CB", mid="#CBC2B6", low="#A0978B", off="rgba(255,240,220,0.12)", ph="#91897E", lab="#867E73",
          tileBg="rgba(255,240,220,0.12)", line="rgba(255,240,220,0.07)", edge="rgba(255,240,220,0.07)", r=10, selW=500,
          labelExtra="text-transform:uppercase;font-weight:600;", label=10.5, labelTrack=0.6),
     "The app's warm near-black instead of neutral grey, warm white text, and the chosen row outlined rather than filled. Section labels go small caps. Same type and spacing as option 3."),
    ("PickStyleMono.dc.html", "Quiet details in mono",
     dict(size=13.5, selW=600, factFont=MONO, fact=11, factTrack=0, nameFont=FONT, bg="#242424",
          sel="background:rgba(255,255,255,0.075);", text="#D2D2D2", iconDim=0.7, railDim=0.32, lab="#727272", ph="#7E7E7E",
          bh=10, bw=6, br=1, low="#8A8A8A", factsTop=14, highlight=0.11, edge="rgba(255,255,255,0.05)"),
     "Names stay in SF Pro; the numbers (context, price) switch to SF Mono, so facts read as facts. Logos and unchosen rows recede further, the chosen row is a fainter wash, and the reasoning blocks get squarer."),
]

ROUND = sys.argv[2] if len(sys.argv) > 2 else "1"
if ROUND == "2":
    FLAT = dict(R=10, r=6, selW=500, track=0, star=10, starColor="#8A8A8A", thinBars=True, highlight=0.04, edge="rgba(255,255,255,0.07)",
                shadow="0 10px 28px rgba(0,0,0,0.45)", railDim=0.38, iconDim=0.75, icon=14, railIcon=15, tile=30, bg="#232323")
    VARIANTS = [
        ("PickFlatBright.dc.html", "Brightness, not weight",
         dict(FLAT, size=13, w=400, selW=500, row=31, inset=6, pad=10, gap=10, sel="background:rgba(255,255,255,0.05);", text="#A8A8A8",
              mid="#A0A0A0", hi="#F4F4F4", h=286, searchH=42, labelPad="9px 16px 3px", selCheck=True),
         "The chosen row is told apart by brightness alone: white text at medium weight on a barely-there wash, everything else a soft grey. Corners drop to 6, stars go grey and small, reasoning bars go back to the original thin ones."),
        ("PickFlatFinder.dc.html", "Finder rows",
         dict(FLAT, size=13, row=28, inset=0, pad=14, gap=10, r=0, sel="background:rgba(255,255,255,0.08);", text="#D0D0D0", h=268,
              searchH=40, lineInset=0, labelPad="8px 14px 3px", R=9),
         "Rows run edge to edge with square ends, like a Finder list or System Settings, instead of rounded pills floating in the column. 28-point rows, 13-point type, dividers full height. The least decorated of the four."),
        ("PickFlatCheck.dc.html", "No fills, just a check",
         dict(FLAT, size=13, row=30, sel="", selCheck=True, selW=500, text="#B4B4B4", hi="#FFFFFF", h=280, searchH=42,
              labelPad="9px 17px 3px", tileBg="rgba(255,255,255,0.08)"),
         "No highlighted rows at all. What's chosen is white with a small check, the rest grey, the way a native Mac menu marks its current item. The panel is flat: no top highlight, a plain hairline edge."),
        ("PickFlatLight.dc.html", "Lighter type",
         dict(FLAT, font="-apple-system, 'SF Pro Text', sans-serif", size=13, w=300, selW=400, track=0.05, row=31, text="#C4C4C4", hi="#FFFFFF",
              sel="background:rgba(255,255,255,0.06);", h=286, searchH=42, label=11, labelTrack=0.2, labelPad="9px 16px 3px", lab="#6E6E6E", fact=11),
         "Everything a weight lighter: light for the list, regular for what's chosen, with a touch more letter spacing. It reads calmer and more expensive, and the panel's edge and shadow are kept to a minimum."),
    ]
boards = []
for name, title, over, why in VARIANTS:
    s = dict(BASE, **over)
    boards.append((name, title, stage(build(s), 605), why))

for name, title, body, why in boards:
    open(os.path.join(OUT, name), "w").write(page(title, W, H, "", body))
json.dump({b[0]: [b[1], b[3]] for b in boards}, open(os.path.join(OUT, "..", "style-why.json" if ROUND == "1" else "flat-why.json"), "w"))
print("\n".join(b[0] for b in boards))
