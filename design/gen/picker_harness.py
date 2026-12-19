import sys, os, json
sys.path.insert(0, os.path.dirname(__file__))
from common import *
import picker_redesign as base
from picker_redesign import stage
import picker_style as ps
from harness import spark
OUT = sys.argv[1]
W, H = base.W, 560

# The Finder-rows picker (now in the app) with the harness choice added in
# four places. Rows, type and colours match the Finder board.

def finder_settings():
    # Round 7 "Finder rows", as built.
    flat = dict(R=10, r=6, selW=500, track=0, star=10, starColor="#8A8A8A", thinBars=True, highlight=0.04, edge="rgba(255,255,255,0.07)",
                shadow="0 10px 28px rgba(0,0,0,0.45)", railDim=0.38, iconDim=0.75, icon=14, railIcon=15, tile=30, bg="#232323")
    over = dict(flat, size=13, row=28, inset=0, pad=14, gap=10, r=0, sel="background:rgba(255,255,255,0.08);", text="#D0D0D0", h=268,
                searchH=40, lineInset=0, labelPad="8px 14px 3px", R=9)
    return dict(ps.BASE, **over)

def pi(size=14, color="currentColor"):
    return f'<i style="font-style:normal;font-family:\'New York\',Georgia,serif;font-size:{size}px;line-height:1;color:{color}">π</i>'

HAIR = "rgba(255,255,255,0.07)"

def wrap(inner, top="", bottom=""):
    s = finder_settings()
    return f'''<div style="border-radius:9px;background:{s["bg"]};box-shadow:inset 0 1px 0 rgba(255,255,255,0.04),inset 0 0 0 1px {s["edge"]},{s["shadow"]};overflow:hidden">{top}{inner}{bottom}</div>'''

def bare(**extra):
    s = finder_settings()
    s.update(R=0, edge="transparent", shadow="0 0 0 transparent", highlight=0)
    s.update(railW=48)
    s.update(extra)
    # The rail marks its provider with a square band the rail's width, as
    # the app now does, not a tile in the corner.
    return ps.build(s).replace(f'width:{s["tile"]}px;height:{s["tile"]}px;border-radius:{s["r"]+1}px;', 'width:48px;height:34px;border-radius:0;', 1)

def tab(mark, name, on):
    return f'<div style="flex:1;height:30px;display:flex;align-items:center;justify-content:center;gap:8px;font-size:13px;{"background:rgba(255,255,255,0.08);color:#FFF;font-weight:500;" if on else "color:#9A9A9A;"}">{mark}{name}</div>'

boards = []

# A · Above: two square tabs across the top
topA = f'<div style="display:flex;box-shadow:inset 0 -1px 0 {HAIR}">{tab(pi(14), "Pi", True)}<div style="width:1px;background:{HAIR}"></div>{tab(spark(12), "Claude Code", False)}</div>'
boards.append(("PickHarnessTop.dc.html", "A · Above: harness as two tabs across the top",
    stage(wrap(bare(), top=topA), 605),
    "The harness sits above everything, as two square tabs the width of the panel. Pick where it runs first; the rail, list and reasoning below change with it. Same row height and type as the list."))

# B · Below: a footer line
def chip(mark, name, on):
    return f'<span style="display:inline-flex;align-items:center;gap:7px;height:24px;padding:0 9px;font-size:12.5px;{"background:rgba(255,255,255,0.08);color:#FFF;font-weight:500;" if on else "color:#9A9A9A;"}">{mark}{name}</span>'
botB = f'<div style="display:flex;align-items:center;gap:4px;height:34px;padding:0 10px;box-shadow:inset 0 1px 0 {HAIR}"><span style="font-size:12px;color:#7A7A7A;margin-right:6px">Runs in</span>{chip(pi(13), "Pi", True)}{chip(spark(11), "Claude Code", False)}</div>'
boards.append(("PickHarnessBottom.dc.html", "B · Below: a quiet footer line",
    stage(wrap(bare(), bottom=botB), 605),
    "The harness waits at the foot, where the old toggles were: \"Runs in\" and two square chips. The list stays the first thing you see; switching harness is one click at the bottom."))

# C · In the search row: a small menu at its right end
s = finder_settings()
inner = bare()
menu = f'<span style="display:inline-flex;align-items:center;gap:6px;height:24px;padding:0 8px;font-size:12.5px;color:#C8C8C8;background:rgba(255,255,255,0.06)">{pi(13)}Pi<span style="color:#7A7A7A;display:inline-flex">{icon(CHEV,9,2.6)}</span></span>'
inner = inner.replace('Search models</div>', f'Search models<span style="flex:1"></span>{menu}</div>', 1)
boards.append(("PickHarnessSearch.dc.html", "C · In the search row: a small menu at the end",
    stage(wrap(inner), 605),
    "No new row at all. The harness is a small menu at the right end of the search field: \"π Pi\". It reads as a setting of the list you're searching, and costs no height."))

# D · Above, as a sentence line
topD = f'''<div style="display:flex;align-items:center;gap:8px;height:30px;padding:0 14px;font-size:12.5px;color:#8A8A8A;box-shadow:inset 0 -1px 0 {HAIR}">
  <span style="color:#C8C8C8;display:inline-flex">{pi(13)}</span><span>Running in <span style="color:#E6E6E6">Pi</span></span>
  <span style="flex:1"></span><span style="display:inline-flex;align-items:center;gap:6px;color:#9A9A9A">{spark(11)}Switch to Claude Code</span></div>'''
boards.append(("PickHarnessLine.dc.html", "D · Above, as one line of text",
    stage(wrap(bare(), top=topD), 605),
    "A single line over the panel says where the chat runs, with the other harness as a link at its end. With three or more harnesses the link becomes a small menu. Reads like a status line, not another control."))

for name, title, body, why in boards:
    open(os.path.join(OUT, name), "w").write(page(title, W, H, "", body))
json.dump({b[0]: [b[1], b[3]] for b in boards}, open(os.path.join(OUT, "..", "harnesspick-why.json"), "w"))
print("\n".join(b[0] for b in boards))
