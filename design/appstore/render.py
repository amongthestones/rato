"""Lays the app screens out as App Store images: python3 design/appstore/render.py
Run shoot.sh first. Output: out/<iphone|ipad>/<language>/<n>.png"""
import glob, os, subprocess

HERE = os.path.dirname(os.path.abspath(__file__))
CHROME = sorted(glob.glob(os.path.expanduser("~/Library/Caches/ms-playwright/chromium_headless_shell-*/*/*headless*shell")))[-1]
SIZES = {"iphone": (1320, 2868), "ipad": (2064, 2752)}
TEXT = {
    "en": {"hero": "Your iPhone is a trackpad for your iPad", "scroll": "Move, click and scroll",
           "gestures": "Use the iPad gestures you know", "media": "Music and volume at hand", "theme": "In light or dark mode"},
    "es": {"hero": "Tu iPhone es un trackpad para tu iPad", "scroll": "Mueve, haz clic y desplázate",
           "gestures": "Usa los gestos del iPad que ya conoces", "media": "La música y el volumen, a mano", "theme": "En modo claro u oscuro"},
}
ORDER = {"iphone": ["hero", "scroll", "gestures", "media", "theme"], "ipad": ["hero", "gestures", "theme"]}
DARK = {"scroll", "media"}


def page(kind, lang, name):
    w, h = SIZES[kind]
    shot = lambda n: f"file://{HERE}/shots/{n}-{lang}.png"
    phone = lambda n, width, style: f'<img class="s phone" src="{shot(n)}" style="width:{width}px;border-radius:{width*.13}px;{style}">'
    top = 640 if kind == "iphone" else 600
    if name == "hero":
        pad_w, ph_w = (1000, 560) if kind == "iphone" else (1240, 620)
        left = (w - pad_w) // 2 - (60 if kind == "iphone" else 200)
        body = (f'<img class="s" src="{shot("ipad")}" style="width:{pad_w}px;border-radius:44px;left:{left}px;top:{top}px">'
                f'<i style="left:{left + pad_w*.56}px;top:{top + pad_w*.49}px"></i>'
                + phone("pad-light", ph_w, f"right:{80 if kind == 'iphone' else 170}px;top:{h - ph_w*2.164 - 150}px"))
    elif name == "theme":
        # Dark phone in front, lower and to the right
        width = 820 if kind == "iphone" else 860
        side, drop = (70, 230) if kind == "iphone" else (250, 200)
        y = top - 60
        body = phone("pad-light", width, f"left:{side}px;top:{y}px") + phone("pad-dark", width, f"right:{side}px;top:{y + drop}px")
    else:
        width = 960 if kind == "iphone" else 900
        body = phone({"scroll": "pad-dark", "gestures": "gestures", "media": "media"}[name], width, f"left:{(w-width)//2}px;top:{top}px")
    dark = name in DARK
    return f'''<!doctype html><meta charset="utf-8"><style>
body{{margin:0;width:{w}px;height:{h}px;overflow:hidden;position:relative;background:{"#111213" if dark else "#F1F1EF"};color:{"#F4F4F2" if dark else "#1B1C1E"};font-family:-apple-system,"SF Pro Display",sans-serif}}
h1{{position:absolute;left:100px;right:100px;top:{170 if kind == "iphone" else 190}px;margin:0;font-size:{118 if kind == "iphone" else 132}px;line-height:1.08;letter-spacing:-.02em;font-weight:650;text-align:center;text-wrap:balance}}
.s{{position:absolute;display:block;box-shadow:0 0 0 3px {"#3A3C40" if dark else "#C9C9C5"}}}
.phone{{background:#000}}
i{{position:absolute;width:46px;height:46px;border-radius:50%;background:#1B1C1E66}}
</style><h1>{TEXT[lang][name]}</h1>{body}'''


for kind, (w, h) in SIZES.items():
    for lang in TEXT:
        folder = f"{HERE}/out/{kind}/{lang}"
        os.makedirs(folder, exist_ok=True)
        for n, name in enumerate(ORDER[kind], 1):
            html = f"{folder}/page.html"
            with open(html, "w") as f:
                f.write(page(kind, lang, name))
            subprocess.run([CHROME, "--disable-gpu", "--hide-scrollbars", "--allow-file-access-from-files",
                            "--force-device-scale-factor=1", f"--window-size={w},{h}",
                            f"--screenshot={folder}/{n}-{name}.png", f"file://{html}"],
                           check=True, timeout=40, stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL)
            os.remove(html)
