"""Uygulama ikonunu Android'deki ikon_on.xml çiziminden üretir: 1024x1024, saydamlıksız.

Android ikonunun 108 birimlik çiziminin yalnız ortadaki 72 birimi görünür; aynı görünüm için o bölüm alınır.
Kullanım: python araclar/ikon.py
"""
from pathlib import Path

from PIL import Image, ImageDraw

BOY = 1024
KAT = 4
KIRMIZI = (0xD0, 0x02, 0x1B)
E = [(46, 40), (64, 40), (64, 46.5), (53.5, 46.5), (53.5, 51), (62.5, 51), (62.5, 57), (53.5, 57), (53.5, 61.5), (64, 61.5), (64, 68), (46, 68)]


def n(v):
    return (v - 18) / 72 * BOY * KAT


r = Image.new("RGB", (BOY * KAT, BOY * KAT), KIRMIZI)
c = ImageDraw.Draw(r)
c.rounded_rectangle((n(28), n(28), n(80), n(80)), radius=12 / 72 * BOY * KAT, fill="white")
c.polygon([(n(x), n(y)) for x, y in E], fill=KIRMIZI)
hedef = Path(__file__).parent.parent / "Kaynaklar/Assets.xcassets/AppIcon.appiconset/ikon.png"
r.resize((BOY, BOY), Image.LANCZOS).save(hedef, optimize=True)
