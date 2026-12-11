"""Genera las texturas de <addon>/Media/ a partir de los SVG de esta carpeta: python tools/icons/build.py

Los iconos de las pestañas son blancos sobre transparente (64 × 64): el addon los tiñe con SetVertexColor.
El logo (128 × 128) va en color. WoW lee TGA de 32 bits sin comprimir con lados potencia de dos.
Necesita cairosvg y Pillow (pip install cairosvg pillow).
"""
import io
import pathlib

import cairosvg
from PIL import Image

HERE = pathlib.Path(__file__).resolve().parent
ROOT = HERE.parent.parent
# Iconos de pestaña de cada addon: van a <addon>/Media/Icons/<nombre>.tga.
TAB_ICONS = {
    "Arsilus": ["profiles", "modules", "theme"],
    "Arsilus_Healing": ["clicks", "frames", "appearance", "auras", "debuffs", "buffs", "styles"],
    "Arsilus_Tank": ["plates"],
    "Arsilus_Power": ["power"],
    "Arsilus_Groups": ["groups"],
    "Arsilus_GearScore": ["gearscore"],
}


def render(svg, size, target):
    png = cairosvg.svg2png(url=str(svg), output_width=size, output_height=size)
    image = Image.open(io.BytesIO(png)).convert("RGBA")
    target.parent.mkdir(parents=True, exist_ok=True)
    image.save(target, format="TGA", compression=None)
    return image


def main():
    count = 0
    for addon, names in TAB_ICONS.items():
        for name in names:
            render(HERE / f"{name}.svg", 64, ROOT / addon / "Media" / "Icons" / f"{name}.tga")
            count += 1
    render(HERE / "logo.svg", 128, ROOT / "Arsilus" / "Media" / "Logo.tga")
    render(HERE / "bags.svg", 64, ROOT / "Arsilus_Bags" / "Media" / "Bags.tga")
    print("%d iconos de pestaña, Arsilus/Media/Logo.tga, Arsilus_Bags/Media/Bags.tga" % count)


if __name__ == "__main__":
    main()
