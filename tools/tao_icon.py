"""Icon app: bìa hồ sơ trắng, trái tim san hô có nhịp tim, nền xanh ngọc.   python tools/tao_icon.py"""
import math, os
from PIL import Image, ImageDraw, ImageFilter
N, S = 1024, 4
W = N * S
nen = Image.new("RGB", (W, W)); d = ImageDraw.Draw(nen)
nho = Image.new("RGB", (64, 64))
for y in range(64):
    for x in range(64):
        t = (x + y) / 126
        nho.putpixel((x, y), tuple(round(a + (b - a) * t) for a, b in zip((9, 128, 122), (62, 201, 160))))
nen = nho.resize((W, W), Image.BICUBIC).convert("RGBA")
def k(v): return v * S
def bia(d, o, mau, tren):
    d.rounded_rectangle([k(182 + o), k(268), k(520 + o), k(480)], k(56), fill=mau) if tren else None
    d.rounded_rectangle([k(182), k(330 if tren else 392), k(842), k(790)], k(64), fill=mau)
bong = Image.new("RGBA", (W, W), (0, 0, 0, 0)); ImageDraw.Draw(bong).rounded_rectangle([k(182), k(300), k(842), k(812)], k(64), fill=(0, 60, 56, 110))
nen.alpha_composite(bong.resize((N, N)).filter(ImageFilter.GaussianBlur(26)).resize((W, W)))
d = ImageDraw.Draw(nen)
bia(d, 0, (196, 238, 226, 255), True)                 # nắp sau
d.rounded_rectangle([k(236), k(300), k(788), k(560)], k(30), fill=(255, 255, 255, 255))   # tờ phiếu
bia(d, 0, (255, 255, 255, 255), False)                # mặt trước
def tim(cx, cy, r):
    p = []
    for i in range(720):
        t = math.tau * i / 720
        p.append((k(cx + r * 16 * math.sin(t) ** 3 / 16), k(cy - r * (13 * math.cos(t) - 5 * math.cos(2 * t) - 2 * math.cos(3 * t) - math.cos(4 * t)) / 16)))
    return p
d.polygon(tim(512, 578, 168), fill=(255, 116, 88, 255))
nhip = [(372, 588), (452, 588), (484, 520), (526, 652), (560, 566), (578, 588), (652, 588)]
d.line([(k(x), k(y)) for x, y in nhip], fill=(255, 255, 255, 255), width=k(20), joint="curve")
for x, y in nhip: d.ellipse([k(x - 10), k(y - 10), k(x + 10), k(y + 10)], fill=(255, 255, 255, 255))
goc = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "ios", "Sources", "Assets.xcassets", "AppIcon.appiconset", "icon.png")
nen.resize((N, N), Image.LANCZOS).convert("RGB").save(goc)
