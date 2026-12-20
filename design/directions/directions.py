"""Minimal looks for Rato. Writes directions.html: python3 directions.py"""
# {g} ground, {s} surface, {i} ink
MARK = {
'1': ('Trackpad', 'The surface and its two buttons, as they are.',
  '<rect x="282" y="202" width="460" height="620" rx="84" fill="{s}"/><path d="M282 662H742M512 662V822" stroke="{g}" stroke-width="16"/>'),
'2': ('Two fingers', 'Two strokes, one slightly ahead: a scroll.',
  '<path d="M418 420V720M606 304V604" stroke="{i}" stroke-width="104" stroke-linecap="round"/>'),
'3': ('Pointer', "The iPad's own pointer is a circle. Here it sits on the trackpad.",
  '<rect x="212" y="212" width="600" height="600" rx="120" fill="{s}"/><circle cx="604" cy="420" r="84" fill="{i}"/>'),
'4': ('Seam', 'Only the line between the surface and the buttons.',
  '<path d="M212 600H812M512 600V812" stroke="{i}" stroke-width="44" stroke-linecap="round"/>'),
}
DARK = dict(g='#111213', s='#E8E8E6', i='#F4F4F2')
LIGHT = dict(g='#F1F1EF', s='#1B1C1E', i='#1B1C1E')
def icon(k, c, size):
    c = dict(c)
    if k == '3': c['s'] = '#2A2C2F' if c['g'] == DARK['g'] else '#DADAD7'
    ring = 'box-shadow:0 0 0 1px #0001;' 
    return f'<svg viewBox="0 0 1024 1024" width="{size}" height="{size}" style="border-radius:{size*.225}px;{ring}"><rect width="1024" height="1024" fill="{c["g"]}"/><g fill="none">{MARK[k][2].format(**c)}</g></svg>'
def phone(bg, pad, line, text, finger):
    return f'''<svg viewBox="0 0 320 660" class="phone"><rect x=".5" y=".5" width="319" height="659" rx="48" fill="{bg}" stroke="#0002"/>
<g fill="{text}" font-size="15"><text x="26" y="46">iPad</text></g>
<g fill="none" stroke="{text}" stroke-width="1.6"><rect x="226" y="33" width="22" height="15" rx="3"/><path d="M231 43h12"/><circle cx="283" cy="41" r="8"/><circle cx="283" cy="41" r="2.5"/></g>
<rect x="10" y="66" width="300" height="566" rx="34" fill="{pad}"/><path d="M10 550H310M160 550V632" stroke="{line}" stroke-width="1.5"/>
<circle cx="125" cy="330" r="27" fill="{finger}"/><circle cx="195" cy="312" r="27" fill="{finger}"/></svg>'''
icons = ''.join(f'<section><h3>{k}. {v[0]}</h3><p>{v[1]}</p><div class="icons">{icon(k,DARK,150)}{icon(k,DARK,56)}</div><div class="icons">{icon(k,LIGHT,150)}{icon(k,LIGHT,56)}</div></section>' for k, v in MARK.items())
open('directions.html', 'w').write(f'''<!doctype html><html lang="en"><meta charset="utf-8"><meta name="viewport" content="width=device-width"><title>Rato: minimal</title>
<style>body{{margin:0;padding:40px;background:#fff;color:#1b1c1e;font:16px/1.45 -apple-system,sans-serif}}body>*{{max-width:1160px;margin-inline:auto}}.grid{{display:grid;grid-template-columns:repeat(auto-fit,minmax(240px,1fr));gap:36px}}h2{{font-size:24px;margin-block:0 20px}}h3{{margin:0;font-size:18px}}p{{margin:4px 0 18px;min-height:3em}}.icons{{display:flex;align-items:flex-end;gap:16px;margin-bottom:18px}}.ui{{display:flex;flex-wrap:wrap;gap:40px;margin-bottom:24px}}.phone{{width:270px}}.ui+h2{{margin-top:48px}}</style>
<h2>Icons</h2><div class="grid">{icons}</div><h2 style="margin-top:40px">The app, following the phone's light or dark mode</h2>
<div class="ui">{phone("#000","#1A1B1D","#34363A","#A3A5A9","#ffffff14")}{phone("#F1F1EF","#FFFFFF","#D9D9D6","#5C5E62","#00000012")}</div></html>''')
