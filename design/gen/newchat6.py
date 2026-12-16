"""New chat · round 5: versions of R4·5 (lighter sidebar, ring on the box)
with the sidebar stepping closer to the page. Near-black throughout, no
charcoal. The page stays #171615 unless a board says otherwise.
"""
import sys, os
sys.path.insert(0, os.path.dirname(__file__))
from newchat5 import scene, board  # noqa: E402  (newchat5 writes its boards when imported; harmless)
OUT = sys.argv[1]

BOARDS = [
    ("T1", "R5·1 · Sidebar three steps up (R4·5 had five)", scene(side="#1A1917", main="#171615", comp="#201F1D", depth="ring"), "#1A1917"),
    ("T2", "R5·2 · Sidebar two steps up", scene(side="#191816", main="#171615", comp="#201F1D", depth="ring"), "#191816"),
    ("T3", "R5·3 · Sidebar one step up, its text does the rest", scene(side="#181715", main="#171615", comp="#201F1D", depth="ring", title_col="#9E9993"), "#181715"),
    ("T4", "R5·4 · Three steps, the whole window a touch deeper", scene(side="#171614", main="#141312", comp="#1D1C1A", depth="ring"), "#171614"),
    ("T5", "R5·5 · Four steps, box a touch lighter", scene(side="#1B1A18", main="#171615", comp="#22211F", depth="ring"), "#1B1A18"),
    ("T6", "R5·6 · Three steps, box fill with no ring", scene(side="#1A1917", main="#171615", comp="#21201E"), "#1A1917"),
]
for name, title, inner, win in BOARDS:
    open(os.path.join(OUT, f"New{name}.dc.html"), "w").write(board(title, inner, win))
print("\n".join(f"New{b[0]}\t{b[1]}" for b in BOARDS))
