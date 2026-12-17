"""C-18 starter clothes (owner, 2026-12-15): one plain shirt and one pair of plain trousers for a new character.

Each piece follows the bare body part it covers (same canvas, same pivot), grown by a few pixels so the cloth
sits over the skin, filled flat with a darker side and a dark outline, like the C-17 base body. The mask is red
where the cloth is, so the primary dye recolours it.
  pieces/starter_plain/top/<view>/{chest,torso,upper_arm_l,upper_arm_r}.png (+ _mask.png)
  pieces/starter_plain/bottom/<view>/{hips,thigh_l,thigh_r,shin_l,shin_r}.png (+ _mask.png)
  pieces/sandals_plain/feet/<view>/{foot_l,foot_r}.png (+ _mask.png)   C-20: a sole under the foot and one strap
Run from the project root: python3 tools/art/starter_clothes_c18.py, then godot --headless --path . --import
Deterministic: the same body art always gives the same pieces.
"""
from pathlib import Path
from PIL import Image, ImageFilter

import sys
# C-21: --root warrior_tall builds the same clothes for the taller body (views without body art are skipped).
CHAR = sys.argv[sys.argv.index("--root") + 1] if "--root" in sys.argv else "warrior"
BODY = Path(f"assets/paperdoll/{CHAR}/body")
OUT = Path(f"assets/paperdoll/{CHAR}/pieces/starter_plain")
VIEWS = ["s", "se", "e", "ne", "n"]
LINE = (60, 26, 35, 255)
PIECES = {
    # slot: (bones, fill, shade, grow px)
    "top": (["chest", "torso", "upper_arm_l", "upper_arm_r"], (233, 223, 200), (196, 181, 154), 3),
    "bottom": (["hips", "thigh_l", "thigh_r", "shin_l", "shin_r"], (58, 74, 122), (38, 48, 84), 2),
}
# The light comes from the viewer's left: the right third of every part is in shade (as in base_body_c17.py).
SHADE_SIDE = 1


def piece(body: Image.Image, fill, shade, grow: int) -> tuple[Image.Image, Image.Image]:
    alpha = body.getchannel("A").point(lambda a: 255 if a > 40 else 0)
    outer = alpha.filter(ImageFilter.MaxFilter(grow * 2 + 1))
    inner = outer.filter(ImageFilter.MinFilter(7))  # 3 px outline
    box = outer.getbbox()
    out = Image.new("RGBA", body.size, (0, 0, 0, 0))
    mask = Image.new("RGBA", body.size, (0, 0, 0, 0))
    if box is None:
        return out, mask
    x0, _, x1, _ = box
    cut = x0 + (x1 - x0) * (2 / 3) if SHADE_SIDE > 0 else x0 + (x1 - x0) / 3
    o, i, p, m = outer.load(), inner.load(), out.load(), mask.load()
    for y in range(box[1], box[3]):
        for x in range(box[0], box[2]):
            if o[x, y] == 0:
                continue
            if i[x, y] == 0:
                p[x, y] = LINE
                continue
            c = shade if (x > cut) == (SHADE_SIDE > 0) else fill
            p[x, y] = (*c, 255)
            m[x, y] = (255, 0, 0, 255)
    return out, mask


SANDAL = Path(f"assets/paperdoll/{CHAR}/pieces/sandals_plain/feet")
SOLE, SOLE_SH, STRAP = (122, 74, 42), (92, 54, 30), (150, 96, 52)


def sandal(body: Image.Image) -> tuple[Image.Image, Image.Image]:
    """The foot's own outline stays visible; a sole fills its lower quarter (grown 2 px) and a strap crosses it."""
    alpha = body.getchannel("A").point(lambda a: 255 if a > 40 else 0)
    grown = alpha.filter(ImageFilter.MaxFilter(5))
    inner = grown.filter(ImageFilter.MinFilter(5))
    out = Image.new("RGBA", body.size, (0, 0, 0, 0))
    mask = Image.new("RGBA", body.size, (0, 0, 0, 0))
    box = alpha.getbbox()
    if box is None:
        return out, mask
    x0, y0, x1, y1 = box
    h = y1 - y0
    sole_top, strap = y0 + int(h * 0.70), (y0 + int(h * 0.30), y0 + int(h * 0.46))
    a, g, i, p, m = alpha.load(), grown.load(), inner.load(), out.load(), mask.load()
    for y in range(y0, y1 + 3):
        for x in range(x0 - 2, x1 + 3):
            if y >= sole_top and g[x, y]:
                p[x, y] = LINE if not i[x, y] or y >= y1 else (*(SOLE_SH if y > sole_top + (y1 - sole_top) // 2 else SOLE), 255)
            elif strap[0] <= y < strap[1] and a[x, y]:
                p[x, y] = LINE if y in (strap[0], strap[1] - 1) or not i[x, y] else (*STRAP, 255)
            else:
                continue
            if p[x, y] != LINE:
                m[x, y] = (255, 0, 0, 255)
    return out, mask


def main() -> None:
    for slot, (bones, fill, shade, grow) in PIECES.items():
        for v in VIEWS:
            if not (BODY / v).exists():
                continue
            d = OUT / slot / v
            d.mkdir(parents=True, exist_ok=True)
            for bone in bones:
                src = BODY / v / f"{bone}.png"
                if not src.exists():
                    continue
                img, mask = piece(Image.open(src).convert("RGBA"), fill, shade, grow)
                img.save(d / f"{bone}.png")
                mask.save(d / f"{bone}_mask.png")
    for v in VIEWS:
        if not (BODY / v).exists():
            continue
        d = SANDAL / v
        d.mkdir(parents=True, exist_ok=True)
        for bone in ["foot_l", "foot_r"]:
            img, mask = sandal(Image.open(BODY / v / f"{bone}.png").convert("RGBA"))
            img.save(d / f"{bone}.png")
            mask.save(d / f"{bone}_mask.png")


if __name__ == "__main__":
    main()
