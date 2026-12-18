#!/usr/bin/env python3
"""
Generates every seasonal launcher icon from the default Livinkey icon.

  python3 tools/generate_seasonal_icons.py            (needs: pip install pillow)

Writes
  ios/Runner/Assets.xcassets/AppIcon-<Name>.appiconset/   (single 1024 px set, Xcode 14+)
  android/app/src/main/res/mipmap-*/ic_launcher_<name>.png           (legacy square)
  android/app/src/main/res/drawable-nodpi/ic_launcher_<name>_{background,foreground}.png   (adaptive)
  android/app/src/main/res/mipmap-anydpi-v26/ic_launcher_<name>.xml
  ../livinkey_admin/frontend/assets/img/app-icons/<name>.png   (previews for the Developer console, if that folder exists)

To add a season: add an entry to SEASONS, run this script, then add the name to
  - android/app/src/main/AndroidManifest.xml  (one <activity-alias>)
  - ios Xcode build setting ASSETCATALOG_COMPILER_ALTERNATE_APPICON_NAMES  (and AppIconService.ios names)
  - lib/services/app_icon_service.dart  (kKnownIcons)
  - the backend list APP_ICONS in models/site.settings.model.js
"""
import json, math, os, random, sys
from PIL import Image, ImageDraw, ImageFilter

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
SRC = os.path.join(ROOT, "ios/Runner/Assets.xcassets/AppIcon.appiconset/Icon-App-1024x1024@1x.png")
RES = os.path.join(ROOT, "android/app/src/main/res")
XC = os.path.join(ROOT, "ios/Runner/Assets.xcassets")
PREVIEW = os.path.normpath(os.path.join(ROOT, "../../livinkey_admin/livinkey_admin/frontend/assets/img/app-icons"))

SEASONS = {  # name: (gradient top, gradient bottom)
    "christmas": ((150, 18, 28), (38, 6, 10)),
    "winter":    ((24, 86, 140), (6, 20, 40)),
    "ramadan":   ((12, 96, 74), (3, 26, 20)),
    "eid":       ((78, 40, 140), (20, 8, 44)),
}
GOLD = (255, 203, 74)

def logo_layer():
    im = Image.open(SRC).convert("RGB")
    px = im.load(); w, h = im.size
    out = Image.new("RGBA", (w, h)); op = out.load()
    for y in range(h):
        for x in range(w):
            r, g, b = px[x, y]; m = max(r, g, b)
            a = 0 if m < 24 else min(255, int((m - 24) * 255 / (255 - 24) * 1.25))
            if a: k = 255 / max(m, 1); op[x, y] = (min(255, int(r * k)), min(255, int(g * k)), min(255, int(b * k)), a)
    return out.crop(out.getbbox())

LOGO = logo_layer()

def gradient(size, top, bot):
    g = Image.new("RGB", (1, size)); gp = g.load()
    for y in range(size):
        t = y / (size - 1); gp[0, y] = tuple(int(top[i] + (bot[i] - top[i]) * t) for i in range(3))
    return g.resize((size, size)).convert("RGBA")

def sparkle(d, x, y, r, col):
    d.polygon([(x, y - r), (x + r * .22, y - r * .22), (x + r, y), (x + r * .22, y + r * .22), (x, y + r), (x - r * .22, y + r * .22), (x - r, y), (x - r * .22, y - r * .22)], fill=col)

def snow(size, seed, n=46, col=(255, 255, 255)):
    random.seed(seed); l = Image.new("RGBA", (size, size), (0, 0, 0, 0)); d = ImageDraw.Draw(l)
    for _ in range(n):
        x, y = random.random() * size, random.random() * size; r = random.uniform(.004, .011) * size
        d.ellipse([x - r, y - r, x + r, y + r], fill=col + (random.randint(120, 235),))
    return l

def crescent(size, cx, cy, r, col=GOLD):
    l = Image.new("RGBA", (size, size), (0, 0, 0, 0)); d = ImageDraw.Draw(l)
    d.ellipse([cx - r, cy - r, cx + r, cy + r], fill=col + (255,))
    d.ellipse([cx - r * .62, cy - r * 1.0, cx + r * 1.28, cy + r * .9], fill=(0, 0, 0, 0))
    # punch the bite out
    cut = Image.new("L", (size, size), 0); cd = ImageDraw.Draw(cut)
    cd.ellipse([cx - r * .55, cy - r * .95, cx + r * 1.3, cy + r * .95], fill=255)
    base = Image.new("RGBA", (size, size), (0, 0, 0, 0)); bd = ImageDraw.Draw(base)
    bd.ellipse([cx - r, cy - r, cx + r, cy + r], fill=col + (255,))
    base.paste((0, 0, 0, 0), mask=cut)
    return base

def hat(size, x, y, w):
    """Santa hat, tilted, sitting with its brim centred on (x, y)."""
    l = Image.new("RGBA", (size, size), (0, 0, 0, 0)); d = ImageDraw.Draw(l)
    h = w * .95
    d.polygon([(x - w * .5, y), (x + w * .5, y), (x + w * .2, y - h * .55), (x + w * .62, y - h * .95), (x + w * .02, y - h * .78), (x - w * .35, y - h * .45)], fill=(220, 38, 38, 255))
    d.polygon([(x - w * .5, y), (x - w * .1, y), (x - w * .1, y - h * .5), (x - w * .35, y - h * .45)], fill=(190, 24, 24, 255))
    d.rounded_rectangle([x - w * .56, y - w * .1, x + w * .56, y + w * .12], radius=w * .1, fill=(255, 255, 255, 255))
    d.ellipse([x + w * .5, y - h * 1.08, x + w * .76, y - h * .82], fill=(255, 255, 255, 255))
    return l.rotate(-12, center=(x, y), resample=Image.BICUBIC)

def flake(size, cx, cy, r, col=(255, 255, 255, 235)):
    l = Image.new("RGBA", (size, size), (0, 0, 0, 0)); d = ImageDraw.Draw(l)
    for k in range(6):
        a = k * math.pi / 3; ex, ey = cx + math.cos(a) * r, cy + math.sin(a) * r
        d.line([(cx, cy), (ex, ey)], fill=col, width=max(2, int(r * .09)))
        for t in (.55, .8):
            px_, py_ = cx + math.cos(a) * r * t, cy + math.sin(a) * r * t
            for s in (-1, 1):
                b = a + s * math.pi / 3
                d.line([(px_, py_), (px_ + math.cos(b) * r * .22, py_ + math.sin(b) * r * .22)], fill=col, width=max(2, int(r * .07)))
    return l

def layers(name, size, logo_w):
    """-> (background RGBA, foreground RGBA) ; foreground = logo + decorations on transparent."""
    top, bot = SEASONS[name]; bg = gradient(size, top, bot); fg = Image.new("RGBA", (size, size), (0, 0, 0, 0))
    lw = int(size * logo_w); lh = int(lw * LOGO.height / LOGO.width); lg = LOGO.resize((lw, lh), Image.LANCZOS)
    lx, ly = (size - lw) // 2, (size - lh) // 2 + int(size * .045)
    fg.alpha_composite(lg, (lx, ly))
    if name == "christmas":
        bg.alpha_composite(snow(size, 1)); fg.alpha_composite(hat(size, lx + lw * .105, ly + lh * .05, size * .21))
        d = ImageDraw.Draw(fg); sparkle(d, size * .84, size * .2, size * .045, (255, 236, 160, 255)); sparkle(d, size * .16, size * .78, size * .03, (255, 236, 160, 255))
    elif name == "winter":
        bg.alpha_composite(snow(size, 2, 60)); fg.alpha_composite(flake(size, size * .8, size * .2, size * .11)); fg.alpha_composite(flake(size, size * .18, size * .8, size * .07, (200, 230, 255, 220)))
    elif name == "ramadan":
        bg.alpha_composite(snow(size, 3, 26, (255, 236, 170))); fg.alpha_composite(crescent(size, size * .5, size * .25, size * .13))
        d = ImageDraw.Draw(fg); sparkle(d, size * .64, size * .21, size * .045, GOLD + (255,)); sparkle(d, size * .22, size * .78, size * .03, GOLD + (255,)); sparkle(d, size * .8, size * .76, size * .035, GOLD + (255,))
    elif name == "eid":
        bg.alpha_composite(snow(size, 4, 40, (255, 220, 120))); fg.alpha_composite(crescent(size, size * .5, size * .25, size * .13))
        d = ImageDraw.Draw(fg)
        for (x, y, r) in [(.3, .2, .04), (.7, .18, .05), (.15, .7, .035), (.85, .72, .045), (.5, .88, .03), (.62, .22, .03)]: sparkle(d, size * x, size * y, size * r, GOLD + (255,))
    return bg, fg

def flat(name, size, logo_w=.84):
    bg, fg = layers(name, size, logo_w); bg.alpha_composite(fg); return bg

def save(img, path, rgb=False):
    os.makedirs(os.path.dirname(path), exist_ok=True)
    (img.convert("RGB") if rgb else img).save(path, optimize=True)

for name in SEASONS:
    cap = name.capitalize()
    # iOS: one 1024 px set per alternate icon (no alpha)
    d = os.path.join(XC, f"AppIcon-{cap}.appiconset"); save(flat(name, 1024), os.path.join(d, "icon-1024.png"), rgb=True)
    json.dump({"images": [{"filename": "icon-1024.png", "idiom": "universal", "platform": "ios", "size": "1024x1024"}], "info": {"author": "xcode", "version": 1}}, open(os.path.join(d, "Contents.json"), "w"), indent=2)
    # Android legacy square icons
    big = flat(name, 512)
    for dens, px in {"mdpi": 48, "hdpi": 72, "xhdpi": 96, "xxhdpi": 144, "xxxhdpi": 192}.items():
        save(big.resize((px, px), Image.LANCZOS), os.path.join(RES, f"mipmap-{dens}", f"ic_launcher_{name}.png"), rgb=True)
    # Android adaptive layers (108 dp canvas -> 432 px; visible area is the centre 66 %)
    bg, fg = layers(name, 432, .56)
    save(bg, os.path.join(RES, "drawable-nodpi", f"ic_launcher_{name}_background.png"), rgb=True); save(fg, os.path.join(RES, "drawable-nodpi", f"ic_launcher_{name}_foreground.png"))
    os.makedirs(os.path.join(RES, "mipmap-anydpi-v26"), exist_ok=True)
    open(os.path.join(RES, "mipmap-anydpi-v26", f"ic_launcher_{name}.xml"), "w").write(
        f'<?xml version="1.0" encoding="utf-8"?>\n<adaptive-icon xmlns:android="http://schemas.android.com/apk/res/android">\n'
        f'  <background android:drawable="@drawable/ic_launcher_{name}_background"/>\n  <foreground android:drawable="@drawable/ic_launcher_{name}_foreground"/>\n</adaptive-icon>\n')
    if os.path.isdir(os.path.dirname(PREVIEW)): save(flat(name, 512).resize((192, 192), Image.LANCZOS), os.path.join(PREVIEW, f"{name}.png"), rgb=True)
if os.path.isdir(os.path.dirname(PREVIEW)):
    base = Image.open(SRC).convert("RGB").resize((192, 192), Image.LANCZOS); save(base, os.path.join(PREVIEW, "default.png"))
print("done:", ", ".join(SEASONS))
