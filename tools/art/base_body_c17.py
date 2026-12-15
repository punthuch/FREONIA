"""C-17 base body (owner reference 2026-12-15): bare forearms, bare feet, knotted deep-red loincloth.

Recolours the existing rig parts in place (same silhouettes and pivots, so animation and gear fit as before)
and draws the loincloth knot and front flap on the hips. One-time conversion: run it once on the pre-C-17 art
(git history keeps the originals).
Run from the project root: python3 tools/art/base_body_c17.py (then --masks for the skin dye masks)
"""
from pathlib import Path
from PIL import Image, ImageDraw, ImageFilter

ROOT = Path("assets/paperdoll/warrior/body")
VIEWS = ["s", "se", "e", "ne", "n"]
LINE = (60, 26, 35, 255)
SKIN = (255, 193, 139, 255)
SKIN_SH = (237, 144, 95, 255)
CLOTH = (142, 31, 39, 255)
CLOTH_SH = (94, 18, 25, 255)
CLOTH_HI = (184, 52, 58, 255)
SS = 4  # supersampling for drawn shapes


def is_line(p):
    r, g, b, a = p
    return a > 0 and (0.299 * r + 0.587 * g + 0.114 * b) < 85


def recolour(img, fill, shade, shade_side):
    """Fill every non-outline pixel with `fill`; the outer third on `shade_side` gets `shade`."""
    px = img.load()
    # Interior = at least 3 px inside the silhouette; only edge pixels can be outline.
    inner = img.getchannel("A").point(lambda a: 255 if a > 200 else 0).filter(ImageFilter.MinFilter(7)).load()
    box = img.getbbox()
    if box is None:
        return img
    x0, _, x1, _ = box
    cut = x0 + (x1 - x0) * (2 / 3) if shade_side > 0 else x0 + (x1 - x0) / 3
    for y in range(img.height):
        for x in range(img.width):
            p = px[x, y]
            if p[3] == 0 or (inner[x, y] == 0 and is_line(p)):
                continue
            side = x > cut if shade_side > 0 else x < cut
            c = shade if side else fill
            px[x, y] = (c[0], c[1], c[2], p[3])
    return img


def draw_over(img, shapes):
    """shapes: list of (polygon points in canvas px, fill). Drawn supersampled with a dark outline."""
    big = Image.new("RGBA", (img.width * SS, img.height * SS), (0, 0, 0, 0))
    d = ImageDraw.Draw(big)
    for pts, fill in shapes:
        scaled = [(x * SS, y * SS) for x, y in pts]
        d.polygon(scaled, fill=fill, outline=LINE, width=int(2.5 * SS))
    small = big.resize(img.size, Image.LANCZOS)
    return Image.alpha_composite(img, small)


def ellipse_pts(cx, cy, rx, ry, n=20):
    import math
    return [(cx + rx * math.cos(2 * math.pi * i / n), cy + ry * math.sin(2 * math.pi * i / n)) for i in range(n)]


def loincloth(img, view):
    img = recolour(img, CLOTH, CLOTH_SH, 1 if view in ("s", "se", "e") else -1)
    x0, y0, x1, y1 = img.getbbox()
    cx = (x0 + x1) / 2
    if view in ("s", "se"):
        k = cx + (6 if view == "se" else 0)
        flap = [(k - 15, y0 + 9), (k + 15, y0 + 9), (k + 11, y1 + 18), (k, y1 + 28), (k - 11, y1 + 18)]
        tail_l = [(k - 6, y0 + 4), (k - 26, y0 + 16), (k - 22, y0 + 24), (k - 4, y0 + 12)]
        tail_r = [(k + 6, y0 + 4), (k + 24, y0 + 14), (k + 20, y0 + 22), (k + 4, y0 + 12)]
        knot = ellipse_pts(k, y0 + 7, 10, 8)
        return draw_over(img, [(flap, CLOTH), (tail_l, CLOTH_HI), (tail_r, CLOTH_HI), (knot, CLOTH_HI)])
    if view == "e":
        k = x1 - 8
        flap = [(k - 10, y0 + 8), (k + 6, y0 + 8), (k + 10, y1 + 18), (k - 2, y1 + 26), (k - 10, y1 + 14)]
        knot = ellipse_pts(k - 2, y0 + 7, 8, 7)
        return draw_over(img, [(flap, CLOTH), (knot, CLOTH_HI)])
    # back views: the cloth passes between the legs; a short tail hangs at the back
    k = cx + (-6 if view == "ne" else 0)
    tail = [(k - 9, y0 + 6), (k + 9, y0 + 6), (k + 6, y1 + 12), (k - 6, y1 + 12)]
    return draw_over(img, [(tail, CLOTH_SH)])


def main():
    for v in VIEWS:
        folder = ROOT / v
        for part in ("forearm_l", "forearm_r", "foot_l", "foot_r"):
            path = folder / f"{part}.png"
            img = Image.open(path).convert("RGBA")
            recolour(img, SKIN, SKIN_SH, 1 if part.endswith("_r") else -1).save(path)
        path = folder / "hips.png"
        loincloth(Image.open(path).convert("RGBA"), v).save(path)


if __name__ == "__main__" and "--masks" not in __import__("sys").argv:
    main()


def skin_masks():
    """C-17 skin colour: a dye mask (red = skin) for every body part, so the skin dye tints bare skin only."""
    for v in VIEWS:
        for path in sorted((ROOT / v).glob("*.png")):
            if path.stem.endswith("_mask"):
                continue
            img = Image.open(path).convert("RGBA")
            mask = Image.new("RGBA", img.size, (0, 0, 0, 0))
            src, dst = img.load(), mask.load()
            for y in range(img.height):
                for x in range(img.width):
                    r, g, b, a = src[x, y]
                    if a and r > 190 and g > 110 and b > 60 and r > g > b and r - b > 60:
                        dst[x, y] = (255, 0, 0, a)
            if mask.getbbox():
                mask.save(path.with_name(path.stem + "_mask.png"))


if __name__ == "__main__" and "--masks" in __import__("sys").argv:
    skin_masks()
