#!/usr/bin/env python3
"""
Generates every launcher icon (one per theme) from the default Livinkey icon.

  python3 tools/generate_seasonal_icons.py          (needs: pip install pillow)

Writes
  ios/Runner/Assets.xcassets/AppIcon-<Name>.appiconset/            single 1024 px set per icon (Xcode 14+)
  android/app/src/main/res/mipmap-*/ic_launcher_<id>.png            legacy square icons
  android/app/src/main/res/drawable-nodpi/ic_launcher_<id>_{background,foreground}.png   adaptive layers
  android/app/src/main/res/mipmap-anydpi-v26/ic_launcher_<id>.xml
  ../livinkey_admin/frontend/assets/img/app-icons/<id>.png          previews for the Developer console (if that folder exists)
  android/app/src/main/AndroidManifest.xml                         the <activity-alias> block between the ICONS markers
  ios/Runner.xcodeproj/project.pbxproj                              ASSETCATALOG_COMPILER_ALTERNATE_APPICON_NAMES

To add a festival: add it to DRAW + GRAD below, run this script, then add the id to
  - lib/services/app_icon_service.dart (kKnownIcons)       - LivinkeyActivity.kt (ALIASES)
  - backend config/festival.themes.js (the same id)
"""
import json, math, os, random, re
from PIL import Image, ImageDraw, ImageFilter

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
SRC = os.path.join(ROOT, "ios/Runner/Assets.xcassets/AppIcon.appiconset/Icon-App-1024x1024@1x.png")
RES = os.path.join(ROOT, "android/app/src/main/res")
XC = os.path.join(ROOT, "ios/Runner/Assets.xcassets")
PREVIEW = os.path.normpath(os.path.join(ROOT, "../../livinkey_admin/livinkey_admin/frontend/assets/img/app-icons"))
PREVIEW_ALT = os.path.normpath(os.path.join(ROOT, "../../livinkey_admin_1/livinkey_admin/frontend/assets/img/app-icons"))

GOLD = (255, 203, 74); WHITE = (255, 255, 255)

# background gradient (top-left colour, bottom-right colour)
GRAD = {
    "christmas": ((150, 18, 28), (38, 6, 10)), "winter": ((24, 86, 140), (6, 20, 40)),
    "ramadan": ((12, 96, 74), (3, 26, 20)), "eid": ((78, 40, 140), (20, 8, 44)),
    "newyear": ((34, 24, 96), (8, 8, 30)), "lohri": ((126, 24, 10), (28, 6, 4)),
    "sankranti": ((38, 150, 214), (10, 52, 120)), "republic": ((16, 44, 120), (5, 14, 50)),
    "independence": ((236, 128, 24), (16, 112, 46)), "valentine": ((208, 36, 88), (70, 6, 32)),
    "shivratri": ((34, 40, 112), (6, 8, 32)), "holi": ((44, 14, 72), (14, 6, 30)),
    "easter": ((132, 100, 214), (64, 42, 128)), "baisakhi": ((222, 152, 22), (112, 62, 6)),
    "rakhi": ((196, 34, 66), (72, 8, 26)), "onam": ((22, 110, 56), (6, 42, 22)),
    "janmashtami": ((18, 70, 134), (5, 20, 62)), "ganesh": ((232, 104, 22), (112, 42, 6)),
    "navratri": ((156, 22, 116), (50, 6, 62)), "dussehra": ((156, 34, 12), (50, 8, 4)),
    "halloween": ((40, 18, 58), (8, 4, 14)), "diwali": ((78, 24, 118), (20, 6, 46)),
    "gurpurab": ((24, 70, 150), (8, 26, 72)),
}

# ---------------------------------------------------------------- tiny drawing kit (all coordinates are 0..1 of the canvas)
class Cv:
    def __init__(self, size, ss=2):
        self.n = size * ss; self.ss = ss
        self.l = Image.new("RGBA", (self.n, self.n), (0, 0, 0, 0)); self.d = ImageDraw.Draw(self.l)
    def p(self, x, y): return (x * self.n, y * self.n)
    def pts(self, ps): return [self.p(x, y) for x, y in ps]
    def poly(self, ps, fill): self.d.polygon(self.pts(ps), fill=fill)
    def ell(self, cx, cy, rx, ry=None, fill=None, outline=None, w=0):
        ry = rx if ry is None else ry
        self.d.ellipse([ (cx - rx) * self.n, (cy - ry) * self.n, (cx + rx) * self.n, (cy + ry) * self.n ], fill=fill, outline=outline, width=int(w * self.n))
    def line(self, ps, fill, w): self.d.line(self.pts(ps), fill=fill, width=max(1, int(w * self.n)), joint="curve")
    def rrect(self, x0, y0, x1, y1, r, fill): self.d.rounded_rectangle([x0 * self.n, y0 * self.n, x1 * self.n, y1 * self.n], radius=r * self.n, fill=fill)
    def arc(self, cx, cy, r, a0, a1, fill, w):
        self.d.arc([(cx - r) * self.n, (cy - r) * self.n, (cx + r) * self.n, (cy + r) * self.n], a0, a1, fill=fill, width=max(1, int(w * self.n)))
    def blur(self, r): self.l = self.l.filter(ImageFilter.GaussianBlur(r * self.n)); self.d = ImageDraw.Draw(self.l)
    def merge(self, other): self.l.alpha_composite(other.l); self.d = ImageDraw.Draw(self.l)
    def out(self, size): return self.l.resize((size, size), Image.LANCZOS)

def rot(ps, cx, cy, deg):
    a = math.radians(deg); c, s = math.cos(a), math.sin(a)
    return [(cx + (x - cx) * c - (y - cy) * s, cy + (x - cx) * s + (y - cy) * c) for x, y in ps]

def sparkle(c, x, y, r, col=GOLD + (255,)):
    c.poly([(x, y - r), (x + r * .2, y - r * .2), (x + r, y), (x + r * .2, y + r * .2), (x, y + r), (x - r * .2, y + r * .2), (x - r, y), (x - r * .2, y - r * .2)], col)

def dots(c, seed, n, col, rmin=.003, rmax=.009, a0=110, a1=230, area=(0, 0, 1, 1)):
    random.seed(seed)
    for _ in range(n):
        x = area[0] + random.random() * (area[2] - area[0]); y = area[1] + random.random() * (area[3] - area[1]); r = random.uniform(rmin, rmax)
        c.ell(x, y, r, fill=col + (random.randint(a0, a1),))

def heart_pts(cx, cy, s, n=60):
    out = []
    for i in range(n):
        t = 2 * math.pi * i / n
        x = 16 * math.sin(t) ** 3; y = -(13 * math.cos(t) - 5 * math.cos(2 * t) - 2 * math.cos(3 * t) - math.cos(4 * t))
        out.append((cx + x * s / 17, cy + y * s / 17))
    return out

def flame(cx, cy, w, h, n=40):
    L, R = [], []
    for i in range(n + 1):
        u = i / n; hw = w * math.sin(math.pi * u ** 1.6) * (1 - .15 * math.sin(u * 7)) ; y = cy - h + h * u
        L.append((cx - hw, y)); R.append((cx + hw, y))
    return L + R[::-1]

def star5(cx, cy, r, inner=.45):
    ps = []
    for i in range(10):
        a = -math.pi / 2 + i * math.pi / 5; rr = r if i % 2 == 0 else r * inner
        ps.append((cx + math.cos(a) * rr, cy + math.sin(a) * rr))
    return ps

def glow(c, x, y, r, col, a=150):
    g = Cv(c.n // c.ss, c.ss); g.ell(x, y, r, fill=col + (a,)); g.blur(r * .55); c.merge(g)

# ---------------------------------------------------------------- the original four
def crescent(c, cx, cy, r, col=GOLD):
    c.ell(cx, cy, r, fill=col + (255,))
    cut = Cv(c.n // c.ss, c.ss); cut.ell(cx + r * .42, cy - r * .08, r * .86, fill=(255, 255, 255, 255))
    a = c.l.split()[3]; m = cut.l.split()[3]
    from PIL import ImageChops
    c.l.putalpha(ImageChops.subtract(a, m)); c.d = ImageDraw.Draw(c.l)

def hat(c, x, y, w):
    h = w * .95
    t = Cv(c.n // c.ss, c.ss)
    t.poly([(x - w * .5, y), (x + w * .5, y), (x + w * .2, y - h * .55), (x + w * .62, y - h * .95), (x + w * .02, y - h * .78), (x - w * .35, y - h * .45)], (220, 38, 38, 255))
    t.poly([(x - w * .5, y), (x - w * .1, y), (x - w * .1, y - h * .5), (x - w * .35, y - h * .45)], (190, 24, 24, 255))
    t.rrect(x - w * .56, y - w * .1, x + w * .56, y + w * .12, w * .1, (255, 255, 255, 255)); t.ell(x + w * .63, y - h * .95, w * .13, fill=(255, 255, 255, 255))
    t.l = t.l.rotate(-12, center=(x * t.n, y * t.n), resample=Image.BICUBIC); c.merge(t)

def flake(c, cx, cy, r, col=(255, 255, 255, 235)):
    for k in range(6):
        a = k * math.pi / 3; c.line([(cx, cy), (cx + math.cos(a) * r, cy + math.sin(a) * r)], col, r * .09)
        for t in (.55, .8):
            px, py = cx + math.cos(a) * r * t, cy + math.sin(a) * r * t
            for s in (-1, 1):
                b = a + s * math.pi / 3; c.line([(px, py), (px + math.cos(b) * r * .22, py + math.sin(b) * r * .22)], col, r * .07)

def d_christmas(bg, fg, lg):
    dots(bg, 1, 46, WHITE); hat(fg, lg[0] + lg[2] * .105, lg[1] + lg[3] * .05, .21); sparkle(fg, .84, .2, .045, (255, 236, 160, 255)); sparkle(fg, .16, .78, .03, (255, 236, 160, 255))
def d_winter(bg, fg, lg):
    dots(bg, 2, 60, WHITE); flake(fg, .8, .2, .11); flake(fg, .18, .8, .07, (200, 230, 255, 220))
def d_ramadan(bg, fg, lg):
    dots(bg, 3, 26, (255, 236, 170)); crescent(fg, .5, .25, .13); sparkle(fg, .64, .21, .045); sparkle(fg, .22, .78, .03); sparkle(fg, .8, .76, .035)
def d_eid(bg, fg, lg):
    dots(bg, 4, 40, (255, 220, 120)); crescent(fg, .5, .25, .13)
    for (x, y, r) in [(.3, .2, .04), (.7, .18, .05), (.15, .7, .035), (.85, .72, .045), (.5, .88, .03), (.62, .22, .03)]: sparkle(fg, x, y, r)

# ---------------------------------------------------------------- the new festival motifs
def burst(c, cx, cy, r, col, n=22):
    for k in range(n):
        a = 2 * math.pi * k / n; x0, y0 = cx + math.cos(a) * r * .28, cy + math.sin(a) * r * .28; x1, y1 = cx + math.cos(a) * r, cy + math.sin(a) * r
        c.line([(x0, y0), (x1, y1)], col + (235,), r * .045); c.ell(x1, y1, r * .06, fill=col + (255,))
def d_newyear(bg, fg, lg):
    dots(bg, 5, 50, (255, 235, 180), a0=90, a1=200)
    burst(fg, .24, .24, .17, (255, 196, 64)); burst(fg, .76, .2, .14, (255, 92, 160)); burst(fg, .8, .78, .11, (90, 200, 255)); burst(fg, .2, .8, .1, (255, 196, 64), 18)
    sparkle(fg, .5, .1, .035)
def d_lohri(bg, fg, lg):
    dots(bg, 6, 30, (255, 180, 60), rmax=.007)
    glow(bg, .5, .93, .34, (255, 110, 20), 170)
    for (cx, w, h, col) in [(.5, .15, .33, (230, 50, 30, 255)), (.5, .10, .26, (255, 130, 20, 255)), (.5, .05, .17, (255, 215, 80, 255)), (.3, .08, .2, (230, 60, 30, 255)), (.7, .08, .22, (230, 60, 30, 255))]:
        fg.poly(flame(cx, .97, w, h), col)
    fg.line([(.22, .94), (.78, .98)], (80, 44, 20, 255), .035); fg.line([(.22, .98), (.78, .94)], (60, 32, 14, 255), .035)
    random.seed(8)
    for _ in range(18): fg.ell(random.uniform(.2, .8), random.uniform(.12, .62), random.uniform(.004, .009), fill=(255, random.randint(150, 220), 60, 220))
def kite(c, cx, cy, s, col, ang):
    body = rot([(cx, cy - s * 1.0), (cx + s * .62, cy), (cx, cy + s * 1.3), (cx - s * .62, cy)], cx, cy, ang)
    c.poly(body, col + (255,)); c.poly([body[0], body[1], (cx, cy), ], tuple(min(255, v + 40) for v in col) + (255,)); c.poly([body[2], body[3], (cx, cy)], tuple(int(v * .72) for v in col) + (255,))
    c.line([body[0], body[2]], (255, 255, 255, 200), s * .05); c.line([body[1], body[3]], (255, 255, 255, 200), s * .05)
    t = rot([(cx, cy + s * 1.3), (cx + s * .1, cy + s * 1.9), (cx - s * .1, cy + s * 2.4), (cx + s * .08, cy + s * 2.9)], cx, cy, ang); c.line(t, (255, 255, 255, 210), s * .06)
def d_sankranti(bg, fg, lg):
    dots(bg, 24, 18, WHITE, a0=50, a1=110)
    kite(fg, .22, .2, .11, (255, 82, 82), -18); kite(fg, .8, .17, .09, (255, 193, 7), 14); kite(fg, .62, .78, .08, (124, 77, 255), 24); kite(fg, .16, .8, .07, (0, 200, 83), -22)
def chakra(c, cx, cy, r, col):
    c.ell(cx, cy, r, outline=col, w=r * .1); c.ell(cx, cy, r * .16, fill=col)
    for k in range(24):
        a = 2 * math.pi * k / 24; c.line([(cx + math.cos(a) * r * .2, cy + math.sin(a) * r * .2), (cx + math.cos(a) * r * .9, cy + math.sin(a) * r * .9)], col, r * .035)
def d_republic(bg, fg, lg):
    for i, col in enumerate([(255, 153, 51, 255), (255, 255, 255, 255), (19, 136, 8, 255)]): fg.rrect(.1, .86 + i * .025, .9, .886 + i * .025, .012, col)
    dots(bg, 9, 30, (200, 215, 255)); chakra(fg, .8, .2, .1, (120, 160, 255, 255)); sparkle(fg, .2, .18, .035, (255, 153, 51, 255)); sparkle(fg, .3, .26, .02, (255, 255, 255, 255))
def d_independence(bg, fg, lg):
    dots(bg, 10, 28, WHITE); chakra(fg, .82, .18, .09, (255, 255, 255, 235)); chakra(fg, .16, .84, .055, (255, 255, 255, 190))
def d_valentine(bg, fg, lg):
    random.seed(11)
    for _ in range(14):
        x, y, s = random.uniform(.05, .95), random.uniform(.05, .95), random.uniform(.025, .06)
        if abs(y - .5) < .13 and .12 < x < .88: continue
        bg.poly(heart_pts(x, y, s), (255, 255, 255, random.randint(60, 150)))
    fg.poly(heart_pts(.78, .2, .13), (255, 120, 160, 255)); fg.poly(heart_pts(.2, .8, .09), (255, 170, 195, 255)); fg.poly(heart_pts(.84, .8, .06), (255, 200, 215, 255))
def d_shivratri(bg, fg, lg):
    dots(bg, 12, 44, (200, 210, 255)); crescent(fg, .22, .22, .1, (225, 232, 255))
    cx = .8
    fg.line([(cx, .09), (cx, .36)], (210, 220, 255, 255), .012); fg.line([(cx - .045, .17), (cx - .045, .1)], (210, 220, 255, 255), .012); fg.line([(cx + .045, .17), (cx + .045, .1)], (210, 220, 255, 255), .012)
    fg.arc(cx, .17, .045, 0, 180, (210, 220, 255, 255), .012); fg.poly([(cx, .05), (cx - .012, .1), (cx + .012, .1)], (210, 220, 255, 255)); fg.poly([(cx - .045, .06), (cx - .057, .105), (cx - .033, .105)], (210, 220, 255, 255)); fg.poly([(cx + .045, .06), (cx + .057, .105), (cx + .033, .105)], (210, 220, 255, 255))
    fg.line([(cx - .05, .24), (cx + .05, .24)], (210, 220, 255, 255), .008); fg.line([(cx - .045, .27), (cx + .045, .27)], (210, 220, 255, 255), .008)
    sparkle(fg, .55, .12, .03, (255, 220, 120, 255)); sparkle(fg, .15, .78, .03, (255, 220, 120, 255)); sparkle(fg, .86, .8, .04, (200, 210, 255, 255))
def d_holi(bg, fg, lg):
    random.seed(13); cols = [(255, 46, 147), (255, 214, 10), (0, 180, 216), (124, 219, 63), (155, 93, 229), (255, 122, 0)]
    for i, (x, y, r) in enumerate([(.18, .2, .2), (.84, .16, .17), (.12, .86, .17), (.86, .84, .21), (.5, .96, .15), (.52, .02, .14)]): bg.ell(x, y, r, fill=cols[i % 6] + (190,))
    bg.blur(.045)
    for _ in range(40):
        x, y = random.choice([(.2, .2), (.84, .18), (.14, .85), (.86, .83)]); fg.ell(x + random.gauss(0, .1), y + random.gauss(0, .1), random.uniform(.004, .012), fill=random.choice(cols) + (230,))
def egg(c, cx, cy, w, h, base, stripe):
    ps = []
    for i in range(48):
        t = 2 * math.pi * i / 48; ps.append((cx + w * math.sin(t), cy - h * math.cos(t) * (1.0 if math.cos(t) > 0 else .86) * (1 + .12 * math.sin(t) * 0)))
    c.poly(ps, base + (255,))
    for k, yy in enumerate([-.35, 0, .35]):
        yv = cy + yy * h; c.line([(cx - w * .98 * math.sqrt(max(0, 1 - (yy) ** 2)), yv), (cx - w * .5, yv + h * .06), (cx, yv - h * .06), (cx + w * .5, yv + h * .06), (cx + w * .98 * math.sqrt(max(0, 1 - yy ** 2)), yv)], stripe + (255,), h * .07)
def d_easter(bg, fg, lg):
    dots(bg, 14, 30, WHITE, a0=70, a1=150)
    egg(fg, .2, .2, .085, .11, (255, 179, 199), (255, 255, 255)); egg(fg, .8, .2, .075, .1, (184, 224, 210), (255, 255, 255)); egg(fg, .78, .8, .09, .115, (255, 226, 154), (255, 150, 120)); egg(fg, .2, .8, .07, .095, (255, 255, 255), (199, 184, 245))
def d_baisakhi(bg, fg, lg):
    glow(bg, .5, .92, .4, (255, 220, 100), 140); fg.ell(.5, .1, .06, fill=(255, 240, 160, 255)); glow(fg, .5, .1, .12, (255, 230, 120), 120)
    for i, x in enumerate([.12, .2, .28, .72, .8, .88]):
        top = .74 - (i % 3) * .05
        fg.line([(x, .98), (x + (.02 if x < .5 else -.02), top + .1)], (255, 225, 120, 255), .008)
        for j in range(6):
            yy = top + j * .03; xx = x + (.02 if x < .5 else -.02) * (j / 6)
            fg.ell(xx - .014, yy, .012, .02, fill=(255, 232, 140, 255)); fg.ell(xx + .014, yy + .01, .012, .02, fill=(255, 214, 90, 255))
def d_rakhi(bg, fg, lg):
    dots(bg, 15, 24, (255, 210, 120)); cx, cy = .5, .2
    for k in range(8):
        a = 2 * math.pi * k / 8; fg.ell(cx + math.cos(a) * .065, cy + math.sin(a) * .065, .035, fill=(255, 190, 70, 255))
    fg.ell(cx, cy, .05, fill=(220, 40, 70, 255)); fg.ell(cx, cy, .028, fill=(255, 220, 130, 255)); fg.ell(cx, cy, .012, fill=(220, 40, 70, 255))
    fg.line([(cx - .1, cy + .02), (cx - .22, cy + .06), (cx - .3, cy + .02)], (255, 205, 90, 255), .008); fg.line([(cx + .1, cy + .02), (cx + .22, cy + .06), (cx + .3, cy + .02)], (255, 205, 90, 255), .008)
    for x in (.08, .92): fg.ell(x, .22, .014, fill=(255, 205, 90, 255))
    sparkle(fg, .18, .8, .035); sparkle(fg, .84, .78, .03)
def pookalam(c, cx, cy, r):
    cols = [(255, 214, 10), (255, 122, 0), (230, 57, 70), (255, 255, 255), (124, 219, 63)]
    for ring, (rr, n, col) in enumerate([(1.0, 20, cols[1]), (.78, 16, cols[0]), (.58, 12, cols[2]), (.4, 10, cols[3]), (.24, 8, cols[4])]):
        for k in range(n):
            a = 2 * math.pi * k / n + ring * .2; x, y = cx + math.cos(a) * r * rr * .82, cy + math.sin(a) * r * rr * .82
            c.ell(x, y, r * rr * .17, r * rr * .1, fill=col + (255,)) if False else c.poly(rot([(x - r * rr * .16, y), (x, y - r * rr * .085), (x + r * rr * .16, y), (x, y + r * rr * .085)], x, y, math.degrees(a)), col + (255,))
    c.ell(cx, cy, r * .1, fill=(255, 214, 10, 255))
def d_onam(bg, fg, lg):
    dots(bg, 16, 24, (255, 235, 150)); pookalam(fg, .84, .17, .11); pookalam(fg, .15, .83, .09)
def d_janmashtami(bg, fg, lg):
    dots(bg, 17, 40, (200, 225, 255)); crescent(fg, .8, .14, .07, (235, 240, 255))
    # peacock feather
    fg.line([(.22, .4), (.21, .32), (.23, .24), (.27, .17)], (60, 140, 110, 255), .008)
    fg.ell(.28, .15, .06, .09, fill=(30, 140, 130, 255)); fg.ell(.28, .15, .045, .068, fill=(30, 90, 170, 255)); fg.ell(.28, .15, .025, .04, fill=(255, 205, 80, 255)); fg.ell(.28, .15, .012, .02, fill=(20, 60, 140, 255))
    # flute
    fg.line([(.6, .84), (.9, .76)], (235, 190, 90, 255), .02)
    for k in range(5): x = .66 + k * .045; fg.ell(x, .83 - k * .0125, .005, fill=(120, 80, 20, 255))
    sparkle(fg, .12, .8, .03)
def lotus(c, cx, cy, w):
    for ang, col in [(-60, (255, 170, 190)), (60, (255, 170, 190)), (-30, (255, 140, 170)), (30, (255, 140, 170)), (0, (255, 110, 150))]:
        ps = rot([(cx, cy), (cx - w * .22, cy - w * .35), (cx, cy - w * .8), (cx + w * .22, cy - w * .35)], cx, cy, ang); c.poly(ps, col + (255,))
    c.poly([(cx - w * .6, cy + .005), (cx + w * .6, cy + .005), (cx + w * .35, cy + w * .14), (cx - w * .35, cy + w * .14)], (255, 255, 255, 120))
def d_ganesh(bg, fg, lg):
    glow(bg, .5, .1, .3, (255, 200, 80), 110); dots(bg, 18, 26, (255, 225, 150))
    lotus(fg, .5, .24, .24) if False else None
    lotus(fg, .5, .27, .27)
    for (x, y) in [(.16, .8), (.84, .8)]: fg.poly(flame(x, y + .07, .035, .1), (255, 235, 150, 255)); fg.poly([(x - .06, y + .04), (x + .06, y + .04), (x + .04, y + .08), (x - .04, y + .08)], (205, 120, 40, 255))
    sparkle(fg, .15, .2, .035); sparkle(fg, .86, .22, .03)
def d_navratri(bg, fg, lg):
    dots(bg, 19, 34, (255, 200, 120)); cx, cy = .5, .2
    for k in range(12):
        a = 2 * math.pi * k / 12; fg.poly(rot([(cx, cy - .05), (cx - .03, cy - .1), (cx, cy - .16), (cx + .03, cy - .1)], cx, cy, math.degrees(a)), [(255, 159, 28, 255), (255, 214, 10, 255), (46, 196, 182, 255)][k % 3])
    fg.ell(cx, cy, .04, fill=(255, 255, 255, 255))
    for (x, y, a) in [(.16, .8, 35), (.84, .8, -35)]:
        fg.rrect(x - .012, y - .1, x + .012, y + .1, .012, (255, 196, 80, 255)); fg.rrect(x - .012, y - .03, x + .012, y + .0, .0, (220, 40, 90, 255)) if False else None
        fg.l = fg.l  # (kept simple: sticks drawn upright then rotated below)
    sticks = Cv(fg.n // fg.ss, fg.ss)
    for (x, y, a) in [(.18, .8, 35), (.82, .8, -35)]:
        t = Cv(fg.n // fg.ss, fg.ss); t.rrect(x - .013, y - .11, x + .013, y + .11, .013, (255, 196, 80, 255)); t.rrect(x - .013, y - .06, x + .013, y - .03, 0, (220, 40, 90, 255)); t.rrect(x - .013, y + .02, x + .013, y + .05, 0, (46, 196, 182, 255))
        t.l = t.l.rotate(a, center=(x * t.n, y * t.n), resample=Image.BICUBIC); sticks.merge(t)
    fg.merge(sticks)
def d_dussehra(bg, fg, lg):
    glow(bg, .5, .06, .34, (255, 190, 60), 140); dots(bg, 20, 26, (255, 190, 80), rmax=.007)
    fg.ell(.5, .04, .08, fill=(255, 214, 90, 255)) if False else None
    fg.arc(.2, .2, .13, 250, 110, (255, 214, 120, 255), .014) if False else None
    cx, cy = .2, .2
    fg.arc(cx + .02, cy, .15, 300, 60, (255, 214, 120, 255), .016); fg.line([(cx + .02 + math.cos(math.radians(300)) * .15, cy + math.sin(math.radians(300)) * .15), (cx + .02 + math.cos(math.radians(60)) * .15, cy + math.sin(math.radians(60)) * .15)], (255, 240, 200, 255), .004)
    fg.line([(.14, .2), (.34, .2)], (255, 240, 200, 255), .008); fg.poly([(.36, .2), (.32, .18), (.32, .22)], (255, 240, 200, 255))
    fg.poly([(.14, .2), (.11, .18), (.12, .2), (.11, .22)], (255, 214, 120, 255))
    sparkle(fg, .8, .2, .045, (255, 230, 150, 255)); sparkle(fg, .86, .8, .03); sparkle(fg, .16, .8, .035)
def pumpkin(c, cx, cy, r):
    for dx, rx, col in [(-.55, .5, (230, 110, 20)), (.55, .5, (230, 110, 20)), (-.28, .62, (255, 138, 31)), (.28, .62, (255, 138, 31)), (0, .6, (255, 150, 40))]:
        c.ell(cx + dx * r, cy, r * rx, r * .82, fill=col + (255,))
    c.rrect(cx - r * .07, cy - r * 1.05, cx + r * .07, cy - r * .7, r * .04, (70, 120, 40, 255))
    for ex in (-.32, .32): c.poly([(cx + ex * r, cy - r * .3), (cx + ex * r - r * .14, cy), (cx + ex * r + r * .14, cy)], (60, 20, 10, 255))
    c.poly([(cx - r * .45, cy + r * .2), (cx - r * .2, cy + r * .1), (cx - r * .1, cy + r * .28), (cx, cy + r * .12), (cx + r * .1, cy + r * .28), (cx + r * .2, cy + r * .1), (cx + r * .45, cy + r * .2), (cx + r * .3, cy + r * .5), (cx, cy + r * .4), (cx - r * .3, cy + r * .5)], (60, 20, 10, 255))
def bat(c, cx, cy, s, col=(20, 10, 30, 255)):
    c.poly([(cx, cy), (cx - s * .5, cy - s * .35), (cx - s, cy - s * .1), (cx - s * .8, cy + s * .25), (cx - s * .5, cy + s * .1), (cx - s * .25, cy + s * .3), (cx, cy + s * .1), (cx + s * .25, cy + s * .3), (cx + s * .5, cy + s * .1), (cx + s * .8, cy + s * .25), (cx + s, cy - s * .1), (cx + s * .5, cy - s * .35)], col)
def d_halloween(bg, fg, lg):
    glow(bg, .78, .17, .2, (255, 140, 30), 150); bg.ell(.78, .17, .085, fill=(255, 170, 60, 255)); dots(bg, 21, 24, (255, 200, 120), rmax=.005)
    pumpkin(fg, .2, .8, .1); bat(fg, .3, .16, .06, (10, 4, 16, 255)); bat(fg, .62, .3, .035, (10, 4, 16, 255)); bat(fg, .86, .78, .04, (10, 4, 16, 255))
def diya(c, cx, cy, w):
    glow(c, cx, cy - w * .3, w * .9, (255, 170, 40), 150)
    c.poly(flame(cx, cy - w * .08, w * .17, w * .65), (255, 150, 30, 255)); c.poly(flame(cx, cy - w * .08, w * .09, w * .42), (255, 230, 120, 255))
    ps = [(cx - w * .5 + w * i / 20, cy + math.sin(math.pi * i / 20) * w * .26 * 1.0) for i in range(21)]
    c.poly([(cx - w * .5, cy - w * .02), (cx + w * .5, cy - w * .02)] + ps[::-1], (205, 120, 40, 255)); c.poly([(cx - w * .5, cy - w * .02), (cx + w * .5, cy - w * .02), (cx + w * .4, cy + w * .02), (cx - w * .4, cy + w * .02)], (240, 170, 70, 255))
def d_diwali(bg, fg, lg):
    dots(bg, 22, 46, (255, 200, 90), rmax=.008); diya(fg, .2, .2, .17); diya(fg, .8, .84, .17); diya(fg, .83, .2, .1); diya(fg, .17, .85, .1)
    sparkle(fg, .5, .08, .035); sparkle(fg, .5, .93, .03)
def d_gurpurab(bg, fg, lg):
    glow(bg, .5, .5, .45, (255, 190, 70), 60); dots(bg, 23, 30, (255, 220, 150), rmax=.006)
    cx, cy, k = .5, .17, 1.45; col = (255, 186, 60, 255)
    fg.ell(cx, cy, .075 * k, outline=col, w=.011 * k)
    fg.poly([(cx, cy - .1 * k), (cx + .017 * k, cy), (cx, cy + .1 * k), (cx - .017 * k, cy)], col)
    fg.arc(cx - .03 * k, cy, .12 * k, 300, 60, col, .011 * k); fg.arc(cx + .03 * k, cy, .12 * k, 120, 240, col, .011 * k)
    sparkle(fg, .14, .82, .035); sparkle(fg, .87, .8, .03); sparkle(fg, .88, .2, .025); sparkle(fg, .12, .2, .02)

DRAW = {"christmas": d_christmas, "winter": d_winter, "ramadan": d_ramadan, "eid": d_eid, "newyear": d_newyear, "lohri": d_lohri, "sankranti": d_sankranti,
        "republic": d_republic, "independence": d_independence, "valentine": d_valentine, "shivratri": d_shivratri, "holi": d_holi, "easter": d_easter, "baisakhi": d_baisakhi,
        "rakhi": d_rakhi, "onam": d_onam, "janmashtami": d_janmashtami, "ganesh": d_ganesh, "navratri": d_navratri, "dussehra": d_dussehra, "halloween": d_halloween,
        "diwali": d_diwali, "gurpurab": d_gurpurab}
IDS = list(DRAW.keys())

# ---------------------------------------------------------------- logo + composition
def logo_layer():
    im = Image.open(SRC).convert("RGB"); px = im.load(); w, h = im.size
    out = Image.new("RGBA", (w, h)); op = out.load()
    for y in range(h):
        for x in range(w):
            r, g, b = px[x, y]; m = max(r, g, b)
            a = 0 if m < 24 else min(255, int((m - 24) * 255 / (255 - 24) * 1.25))
            if a: k = 255 / max(m, 1); op[x, y] = (min(255, int(r * k)), min(255, int(g * k)), min(255, int(b * k)), a)
    return out.crop(out.getbbox())
LOGO = logo_layer()

def gradient(size, top, bot):
    g = Image.new("RGB", (size, size)); px = g.load()
    for y in range(size):
        for x in range(size):
            t = (x + y) / (2 * (size - 1)); px[x, y] = tuple(int(top[i] + (bot[i] - top[i]) * t) for i in range(3))
    return g.convert("RGBA")

def layers(name, size, logo_w):
    """-> (background RGBA, foreground RGBA); foreground = logo + decoration on transparent."""
    top, bot = GRAD[name]; bg = Cv(size); fg = Cv(size)
    lw = int(size * logo_w); lh = int(lw * LOGO.height / LOGO.width); lx, ly = (size - lw) // 2, (size - lh) // 2 + int(size * .03)
    DRAW[name](bg, fg, (lx / size, ly / size, lw / size, lh / size))
    base = gradient(size // 4, top, bot).resize((size, size), Image.BICUBIC)
    base.alpha_composite(bg.out(size))
    # soft dark halo keeps the white logo readable on bright backgrounds
    halo = Image.new("RGBA", (size, size), (0, 0, 0, 0)); ImageDraw.Draw(halo).ellipse([lx - lw * .06, ly - lh * .35, lx + lw * 1.06, ly + lh * 1.35], fill=(0, 0, 0, 58))
    base.alpha_composite(halo.filter(ImageFilter.GaussianBlur(size * .06)))
    f = Image.new("RGBA", (size, size), (0, 0, 0, 0)); f.alpha_composite(LOGO.resize((lw, lh), Image.LANCZOS), (lx, ly)); f.alpha_composite(fg.out(size))
    return base, f

def flat(name, size, logo_w=.84):
    bg, fg = layers(name, size, logo_w); bg.alpha_composite(fg); return bg

def save(img, path, rgb=False):
    os.makedirs(os.path.dirname(path), exist_ok=True); (img.convert("RGB") if rgb else img).save(path, optimize=True)

def build_manifest_aliases():
    out = []
    for name in IDS:
        cap = name.capitalize()
        out.append(f'''        <activity-alias
            android:name=".Icon{cap}"
            android:targetActivity=".LivinkeyActivity"
            android:exported="true"
            android:enabled="false"
            android:label="Livinkey"
            android:icon="@mipmap/ic_launcher_{name}"
            android:roundIcon="@mipmap/ic_launcher_{name}">
            <intent-filter>
                <action android:name="android.intent.action.MAIN"/>
                <category android:name="android.intent.category.LAUNCHER"/>
            </intent-filter>
        </activity-alias>
''')
    return "".join(out)

if __name__ == "__main__":
    previews = [d for d in (PREVIEW, PREVIEW_ALT) if os.path.isdir(os.path.dirname(d))]
    for name in IDS:
        cap = name.capitalize()
        d = os.path.join(XC, f"AppIcon-{cap}.appiconset"); save(flat(name, 1024), os.path.join(d, "icon-1024.png"), rgb=True)
        json.dump({"images": [{"filename": "icon-1024.png", "idiom": "universal", "platform": "ios", "size": "1024x1024"}], "info": {"author": "xcode", "version": 1}}, open(os.path.join(d, "Contents.json"), "w"), indent=2)
        big = flat(name, 512)
        for dens, px in {"mdpi": 48, "hdpi": 72, "xhdpi": 96, "xxhdpi": 144, "xxxhdpi": 192}.items():
            save(big.resize((px, px), Image.LANCZOS), os.path.join(RES, f"mipmap-{dens}", f"ic_launcher_{name}.png"), rgb=True)
        bg, fg = layers(name, 432, .56)
        save(bg, os.path.join(RES, "drawable-nodpi", f"ic_launcher_{name}_background.png"), rgb=True); save(fg, os.path.join(RES, "drawable-nodpi", f"ic_launcher_{name}_foreground.png"))
        os.makedirs(os.path.join(RES, "mipmap-anydpi-v26"), exist_ok=True)
        open(os.path.join(RES, "mipmap-anydpi-v26", f"ic_launcher_{name}.xml"), "w").write(
            f'<?xml version="1.0" encoding="utf-8"?>\n<adaptive-icon xmlns:android="http://schemas.android.com/apk/res/android">\n'
            f'  <background android:drawable="@drawable/ic_launcher_{name}_background"/>\n  <foreground android:drawable="@drawable/ic_launcher_{name}_foreground"/>\n</adaptive-icon>\n')
        for pv in previews: save(flat(name, 512).resize((192, 192), Image.LANCZOS), os.path.join(pv, f"{name}.png"), rgb=True)
    for pv in previews: save(Image.open(SRC).convert("RGB").resize((192, 192), Image.LANCZOS), os.path.join(pv, "default.png"))

    # AndroidManifest: replace everything between the markers (or insert them the first time)
    mp = os.path.join(ROOT, "android/app/src/main/AndroidManifest.xml"); m = open(mp).read()
    block = "        <!-- ICONS:BEGIN (generated by tools/generate_seasonal_icons.py) -->\n" + build_manifest_aliases() + "        <!-- ICONS:END -->\n"
    if "ICONS:BEGIN" in m: m = re.sub(r"[ \t]*<!-- ICONS:BEGIN.*?ICONS:END -->\n", lambda _: block, m, flags=re.S)
    else:
        a = m.index('        <activity-alias\n            android:name=".IconChristmas"'); b = m.index("<meta-data", m.rindex("</activity-alias>"))
        b = m.rindex("\n", 0, b) + 1; m = m[:a] + block + m[b:]
    open(mp, "w").write(m)
    # Xcode: the alternate icon names
    pp = os.path.join(ROOT, "ios/Runner.xcodeproj/project.pbxproj"); p = open(pp, newline="").read()
    names = " ".join(f"AppIcon-{n.capitalize()}" for n in IDS)
    p = re.sub(r'ASSETCATALOG_COMPILER_ALTERNATE_APPICON_NAMES = "[^"]*";', f'ASSETCATALOG_COMPILER_ALTERNATE_APPICON_NAMES = "{names}";', p)
    open(pp, "w", newline="").write(p)
    print("done:", ", ".join(IDS))
