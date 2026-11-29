import re, os
ICONS = os.environ["ICONS"]
STAR = '<path d="M12 1.5C12.6 7 17 11.4 22.5 12C17 12.6 12.6 17 12 22.5C11.4 17 7 12.6 1.5 12C7 11.4 11.4 7 12 1.5Z"></path>'
def _inner(name):
    s = open(os.path.join(ICONS, name + ".svg")).read()
    s = re.sub(r'<title>.*?</title>', '', s)
    rule = 'fill-rule="evenodd" ' if 'fill-rule="evenodd"' in s.split('>')[0] else ''
    return rule, s[s.index('>') + 1: s.rindex('</svg>')]
FILES = {"anthropic": "anthropic", "openai": "openai", "deepseek": "deepseek", "openrouter": "openrouter",
         "vercel": "vercel", "mistral": "mistral", "xai": "xai", "meta": "meta", "qwen": "qwen", "groq": "groq"}
def logo(p, size=16, color="currentColor"):
    if p == "google":
        rule, inner = "", STAR
    else:
        rule, inner = _inner(FILES[p])
    return f'<svg width="{size}" height="{size}" viewBox="0 0 24 24" fill="{color}" {rule}aria-hidden="true">{inner}</svg>'
def icon(d, size=16, sw=1.7):
    return f'<svg width="{size}" height="{size}" viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="{sw}" stroke-linecap="round" stroke-linejoin="round" aria-hidden="true">{d}</svg>'
EYE = '<path d="M2.5 12s3.5-6.5 9.5-6.5S21.5 12 21.5 12s-3.5 6.5-9.5 6.5S2.5 12 2.5 12z"></path><circle cx="12" cy="12" r="2.8"></circle>'
BRAIN = '<path d="M9 18h6M10 21h4M12 3a6 6 0 00-3.5 10.9c.6.4 1 1.1 1 1.8V16h5v-.3c0-.7.4-1.4 1-1.8A6 6 0 0012 3z"></path>'
STARI = '<path d="M12 3.5l2.6 5.3 5.9.9-4.3 4.1 1 5.8L12 16.9l-5.2 2.7 1-5.8-4.3-4.1 5.9-.9z"></path>'
SEARCH = '<circle cx="11" cy="11" r="6.5"></circle><path d="M20 20l-4-4"></path>'
PLUS = '<path d="M12 5v14M5 12h14"></path>'
CHEV = '<path d="M6 9l6 6 6-6"></path>'
CHECK = '<path d="M5 12.5l4.5 4.5L19 7.5"></path>'
def page(title, w, h, css, body):
    return f'''<!doctype html>
<html lang="en">
<head>
<meta charset="utf-8">
<title>{title}</title>
<script src="./support.js"></script>
</head>
<body>
<x-dc>
<helmet>
<style>
body{{margin:0}}
{css}
</style>
</helmet>
{body}
</x-dc>
<script type="text/x-dc" data-dc-script data-props='{{"$preview":{{"width":{w},"height":{h}}}}}'>
class Component extends DCLogic {{
  renderVals() {{
    return {{}};
  }}
}}
</script>
</body>
</html>
'''
FONT = "-apple-system, BlinkMacSystemFont, 'SF Pro Text', 'Helvetica Neue', sans-serif"
