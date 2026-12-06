"""Clean Forever art for RP Voice (Assets/Clean).

    python tools/clean_art.py                  # write the PNGs
    python tools/clean_art.py --preview X.png  # also composite a mock /rpv window

The same pieces as BindCards' Clean Forever skin (BindCards tools/clean_art.py,
same tokens and shapes), plus `check` (checkbox tick) and `cap` (parchment
keycap). Every image is a power-of-two 9-slice: fixed corners of `margin`
texels, stretchable edges and centre. Sizes, margins and outsets must match
ART in CleanSkin.lua (tests/test_clean.lua checks them). "Neutral" pieces are
grey ramps tinted by vertex colour in game. Tokens: docs/CLEAN-SKIN.md.
"""
import os
import sys
from PIL import Image, ImageChops, ImageDraw, ImageFilter, ImageFont

SS = 8  # supersampling
HERE = os.path.dirname(os.path.abspath(__file__))
OUT = os.path.join(HERE, "..", "Assets", "Clean")


def rgb(hex_):
    return tuple(int(hex_[i:i + 2], 16) for i in (0, 2, 4))


# Tokens (docs/CLEAN-SKIN.md), the same values as BindCards.
WINDOW_TOP, WINDOW_BOTTOM = rgb("261910"), rgb("17100A")
WELL_TOP, WELL_BOTTOM = rgb("0F0A06"), rgb("150E09")
BUTTON_TOP, BUTTON_BOTTOM = rgb("6B4A1C"), rgb("3F2A10")
CAP_TOP, CAP_BOTTOM, CAP_EDGE = rgb("F6E9C8"), rgb("D6BD8A"), rgb("7A5F33")
GOLD = rgb("F2CC6B")
TOP_LIGHT = (255, 225, 160)

# name -> (size, margin, outset); mirrored by ART in CleanSkin.lua
SPEC = {
    "window": (64, 12, 0), "panel": (64, 8, 0), "well": (64, 8, 0), "edit": (64, 8, 0),
    "tile": (64, 6, 0), "button": (64, 6, 0), "button_down": (64, 6, 0),
    "tab_selected": (64, 10, 0), "cap": (64, 8, 0),
    "rim8": (64, 12, 0), "rim6": (64, 8, 0), "rim5": (64, 6, 0), "rim3": (64, 6, 0),
    "glow": (64, 22, 14), "shadow": (128, 48, 24),
    "close": (32, 0, 0), "check": (32, 0, 0),
}


def box(size, x0, y0, x1, y1, radius):
    """Anti-aliasing source: a rounded rectangle mask at SS resolution."""
    mask = Image.new("L", (size * SS, size * SS), 0)
    ImageDraw.Draw(mask).rounded_rectangle(
        (x0 * SS, y0 * SS, x1 * SS - 1, y1 * SS - 1), radius=max(0, radius) * SS, fill=255)
    return mask


def shape(size, inset, radius, dy=0.0):
    return box(size, inset, inset + dy, size - inset, size - inset + dy, radius)


def ramp(size, margin, top, bottom):
    """Vertical gradient: flat inside the margins, linear between them."""
    image = Image.new("RGB", (size * SS, size * SS))
    draw = ImageDraw.Draw(image)
    first, last = margin * SS, (size - margin) * SS
    for y in range(size * SS):
        t = min(1.0, max(0.0, (y - first) / float(last - first)))
        draw.line((0, y, size * SS, y),
                  fill=tuple(int(round(top[i] + (bottom[i] - top[i]) * t)) for i in range(3)))
    return image


def flat(size, color):
    return Image.new("RGB", (size * SS, size * SS), color)


def scale(mask, factor):
    return mask.point(lambda v: int(v * factor))


def blur(mask, radius):
    return mask.filter(ImageFilter.GaussianBlur(radius * SS))


def paint(base, color, mask):
    base.paste(flat(base.size[0] // SS, color), (0, 0), mask)


def finish(rgb_image, alpha):
    image = rgb_image.convert("RGBA")
    image.putalpha(alpha)
    return image.resize((image.size[0] // SS, image.size[1] // SS), Image.BOX)


def inner_shadow(size, inset, radius, dy, sigma, strength):
    """Soft shadow cast by the rim onto the inside (CSS inset shadow)."""
    inside = shape(size, inset, radius)
    hole = ImageChops.invert(shape(size, inset, radius, dy))
    return scale(ImageChops.multiply(blur(hole, sigma), inside), strength)


def top_light(size, inset, radius):
    """One-pixel crescent that follows the top edge."""
    return ImageChops.subtract(shape(size, inset, radius), shape(size, inset, radius, 1))


def gray(v):
    c = int(round(v * 255))
    return (c, c, c)


def surface(name, radius, top, bottom, edge=True, light=None, shadow=None, glow=None):
    """A filled piece: optional 1 px black outer edge, gradient, light, shadows."""
    size, margin, _ = SPEC[name]
    inset = 1 if edge else 0
    fill = shape(size, inset, radius - inset)
    image = flat(size, (0, 0, 0)) if edge else ramp(size, margin, top, bottom)
    image.paste(ramp(size, margin, top, bottom), (0, 0), fill)
    if glow:
        color, sigma, strength = glow
        paint(image, color, inner_shadow(size, inset, radius - inset, 0, sigma, strength))
    if shadow:
        dy, sigma, strength = shadow
        paint(image, (0, 0, 0), inner_shadow(size, inset, radius - inset, dy, sigma, strength))
    if light:
        color, strength = light
        paint(image, color, scale(top_light(size, inset + 1, radius - inset - 1), strength))
    return finish(image, shape(size, 0, radius))


def rim(name, radius, inset):
    size = SPEC[name][0]
    ring = ImageChops.subtract(shape(size, inset, radius - inset),
                               shape(size, inset + 1, radius - inset - 1))
    return finish(flat(size, (255, 255, 255)), ring)


def glow():
    size, _, outset = SPEC["glow"]
    body = shape(size, outset, 6)
    halo = blur(body, 5.0)
    ring = blur(ImageChops.subtract(shape(size, outset - 2, 8), shape(size, outset + 1, 5)), 0.6)
    return finish(flat(size, (255, 255, 255)), ImageChops.lighter(halo, scale(ring, 0.9)))


def drop_shadow():
    size, _, outset = SPEC["shadow"]
    return finish(flat(size, (0, 0, 0)), scale(blur(shape(size, outset, 8, 5), 7.0), 0.75))


def close():
    size = 32
    mask = Image.new("L", (size * SS, size * SS), 0)
    draw = ImageDraw.Draw(mask)
    a, b, w = 9.5 * SS, 22.5 * SS, int(2.6 * SS)
    for line in ((a, a, b, b), (b, a, a, b)):
        draw.line(line, fill=255, width=w)
        for x, y in (line[:2], line[2:]):
            draw.ellipse((x - w / 2, y - w / 2, x + w / 2, y + w / 2), fill=255)
    return finish(flat(size, (255, 255, 255)), mask)


def check():
    """A rounded tick, white (tinted gold in game)."""
    size = 32
    mask = Image.new("L", (size * SS, size * SS), 0)
    draw = ImageDraw.Draw(mask)
    points = [(8.0 * SS, 16.5 * SS), (13.5 * SS, 22.0 * SS), (24.0 * SS, 10.0 * SS)]
    w = int(3.4 * SS)
    draw.line(points, fill=255, width=w, joint="curve")
    for x, y in (points[0], points[-1]):
        draw.ellipse((x - w / 2, y - w / 2, x + w / 2, y + w / 2), fill=255)
    return finish(flat(size, (255, 255, 255)), mask)


def cap():
    """Parchment keycap (BindCards' keycaps): face, 2 px bronze drop, top shine."""
    size, margin, _ = SPEC["cap"]
    radius = 5
    edge = box(size, 0, 2, size, size, radius)
    face = box(size, 0, 0, size, size - 2, radius)
    image = flat(size, CAP_EDGE)
    image.paste(ramp(size, margin, CAP_TOP, CAP_BOTTOM), (0, 0), face)
    shine = ImageChops.subtract(face, box(size, 0, 1, size, size - 2, radius))
    paint(image, (255, 246, 220), scale(shine, 0.9))
    return finish(image, ImageChops.lighter(edge, face))


def build():
    art = {
        "window": surface("window", 8, WINDOW_TOP, WINDOW_BOTTOM, light=(TOP_LIGHT, 0.10)),
        "panel": surface("panel", 6, gray(0.88), gray(0.80), light=((255, 255, 255), 1.0)),
        "well": surface("well", 5, WELL_TOP, WELL_BOTTOM, edge=False, shadow=(1.5, 2.2, 0.80)),
        "edit": surface("edit", 5, WELL_TOP, WELL_BOTTOM, edge=False, shadow=(1.5, 2.0, 0.70)),
        "tile": surface("tile", 3, WELL_TOP, WELL_BOTTOM, shadow=(1.0, 1.6, 0.70)),
        "button": surface("button", 5, gray(0.88), gray(0.52), edge=False,
                          light=((255, 255, 255), 0.45)),
        "button_down": surface("button_down", 5, gray(0.50), gray(0.60), edge=False,
                               shadow=(1.5, 1.6, 0.55)),
        "tab_selected": surface("tab_selected", 5, BUTTON_TOP, BUTTON_BOTTOM, edge=False,
                                glow=(GOLD, 3.0, 0.30), light=(TOP_LIGHT, 0.25)),
        "cap": cap(),
        "rim8": rim("rim8", 8, 1), "rim6": rim("rim6", 6, 1),
        "rim5": rim("rim5", 5, 0), "rim3": rim("rim3", 3, 1),
        "glow": glow(), "shadow": drop_shadow(), "close": close(), "check": check(),
    }
    os.makedirs(OUT, exist_ok=True)
    for name, image in art.items():
        image.save(os.path.join(OUT, name + ".png"), optimize=True)
    return art


# Preview ---------------------------------------------------------------------
# Composites the pieces the way CleanSkin.lua paints them (same slices, tints
# and roles), laid out like Options.lua at 1:1.
def tinted(image, color):
    r, g, b = [min(1.0, c) for c in color[:3]]
    a = color[3] if len(color) > 3 else 1.0
    bands = image.split()
    return Image.merge("RGBA", (bands[0].point(lambda v: int(v * r)), bands[1].point(lambda v: int(v * g)),
                                bands[2].point(lambda v: int(v * b)), bands[3].point(lambda v: int(v * a))))


def nine(canvas, art, name, x, y, w, h, color=(1, 1, 1, 1), hollow=False):
    size, margin, outset = SPEC[name]
    image = tinted(art[name], color)
    x, y, w, h = x - outset, y - outset, w + 2 * outset, h + 2 * outset
    m = int(min(margin, w // 2, h // 2))
    xs = ((0, m, 0, margin), (m, w - 2 * m, margin, size - margin), (w - m, m, size - margin, size))
    ys = ((0, m, 0, margin), (m, h - 2 * m, margin, size - margin), (h - m, m, size - margin, size))
    for row, (dy, dh, v0, v1) in enumerate(ys):
        for col, (dx, dw, u0, u1) in enumerate(xs):
            if dw <= 0 or dh <= 0 or (hollow and row == 1 and col == 1):
                continue
            piece = image.crop((u0, v0, u1, v1)).resize((dw, dh), Image.BILINEAR)
            canvas.alpha_composite(piece, (x + dx, y + dy))


def hexc(hex_, alpha=1.0):
    return tuple(c / 255.0 for c in rgb(hex_)) + (alpha,)


def lift(color, k):
    top = max(color[:3])
    k = min(k, 1 / top)
    return tuple(c * k for c in color[:3]) + (color[3],)


def preview(art, path):
    W, H = 660, 768
    canvas = Image.new("RGBA", (W + 40, H + 40), rgb("0B0806") + (255,))
    draw = ImageDraw.Draw(canvas)
    OX, OY = 20, 20  # frame origin on the canvas

    def font(size, bold=False):
        names = ("segoeuib.ttf", "arialbd.ttf") if bold else ("segoeui.ttf", "arial.ttf")
        for name in names:
            try:
                return ImageFont.truetype(name, size)
            except OSError:
                pass
        return ImageFont.load_default()

    def text(x, y, value, color, size=12, anchor="la", bold=False):
        draw.text((OX + x, OY + y), value, fill=rgb(color), font=font(size, bold), anchor=anchor)

    def n(name, x, y, w, h, color=(1, 1, 1, 1), hollow=False):
        nine(canvas, art, name, OX + x, OY + y, w, h, color, hollow)

    gold, line, border = hexc("F2CC6B"), hexc("4A3620"), hexc("5A4326")
    raised, panel, strong = hexc("2A1D11"), hexc("1C130C"), hexc("7A5C2E")
    hover_rim = (0.780, 0.620, 0.300, 1)

    def card(x, y, w, h, title):
        n("panel", x, y, w, h, lift(panel, 1 / 0.84))
        n("rim6", x, y, w, h, line, hollow=True)
        text(x + 14, y + 11, title, "FFF3D6", 12, bold=True)

    def edit(x, y, w, h, value, hint=False, focused=False):
        if focused:
            n("glow", x, y, w, h, hexc("F2CC6B", 0.50), hollow=True)
        n("edit", x, y, w, h)
        n("rim5", x, y, w, h, gold if focused else border, hollow=True)
        text(x + 8, y + (h // 2 if h < 30 else 8), value, "8F7D60" if hint else "F0E2C4", 11,
             "lm" if h < 30 else "la")

    def group(x, y, w, h):
        n("well", x, y, w, h)
        n("rim5", x, y, w, h, line, hollow=True)

    def cell(x, y, w, h, label, selected=False, hovered=False, small=True):
        if selected:
            n("glow", x, y, w, h, hexc("F2CC6B", 0.45), hollow=True)
            n("tab_selected", x, y, w, h)
            n("rim5", x, y, w, h, gold, hollow=True)
        elif hovered:
            n("rim5", x, y, w, h, hover_rim, hollow=True)
        text(x + w // 2, y + h // 2, label, "FFE7A6" if selected else "F0E2C4", 11 if small else 12, "mm")

    def segmented(x, y, w, values, current, hovered=None):
        group(x, y, w, 22)
        cw = w / len(values)
        for i, v in enumerate(values):
            cell(int(x + i * cw), y, int(cw) + 1, 22, v, v == current, v == hovered)

    def stepper(x, y, w, value):
        group(x, y, w, 22)
        cell(x, y, 24, 22, "<")
        cell(x + w - 24, y, 24, 22, ">")
        text(x + w // 2, y + 11, value, "F0E2C4", 12, "mm")

    def checkbox(x, y, label, checked, ink="F0E2C4"):
        bx, by = x + 4, y + 4
        n("tile", bx, by, 16, 16)
        n("rim3", bx, by, 16, 16, gold if checked else border, hollow=True)
        if checked:
            tick = tinted(art["check"], gold).resize((20, 20), Image.LANCZOS)
            canvas.alpha_composite(tick, (OX + bx - 2, OY + by - 2))
        text(x + 26, y + 12, label, ink, 12, "lm")

    def button(x, y, w, h, label, primary=False, hovered=False):
        if primary:
            if hovered:
                n("glow", x, y, w, h, hexc("F2CC6B", 0.35), hollow=True)
            n("tab_selected", x, y, w, h)
            n("rim5", x, y, w, h, gold, hollow=True)
            ink = "FFE7A6"
        else:
            n("button", x, y, w, h, lift(raised, 1 / 0.70))
            n("rim5", x, y, w, h, hover_rim if hovered else border, hollow=True)
            ink = "F0E2C4"
        text(x + w // 2, y + h // 2, label, ink, 12, "mm")

    def keycap(x, y, w, h, label):
        n("cap", x, y, w, h)
        text(x + w // 2, y + h // 2 - 1, label, "2A1A0C", 12, "mm", bold=True)

    # Window: plate inside the frame at WINDOW_INSET (6, 8, 4, 3).
    wx, wy, ww, wh = 6, 8, W - 10, H - 11
    n("shadow", wx, wy, ww, wh)
    n("window", wx, wy, ww, wh)
    n("rim8", wx, wy, ww, wh, strong, hollow=True)
    text(W // 2, 27, "RP Voice", "FFF3D6", 16, "mm", bold=True)
    cross = tinted(art["close"], hexc("D9C7A3")).resize((13, 13), Image.LANCZOS)
    canvas.alpha_composite(cross, (OX + W - 30 + 3, OY + 16 + 3))

    cx, cy = 26, 42  # content origin
    text(cx + 2, cy + 4, "Thrall", "FFD100", 12)
    text(cx + 48, cy + 4, "male Orc, Horde", "F0E2C4", 12)
    text(cx + 2, cy + 22, "Medium · Gruff   Shift+Enter · hold Ctrl+Enter", "B8A584", 11)
    checkbox(cx + 612 - 92, cy + 2, "Enabled", True)
    draw.line((OX + cx, OY + cy + 40, OX + cx + 612, OY + cy + 40), fill=rgb("4A3620"))

    COL = 301
    top = cy + 50
    # Character
    card(cx, top, COL, 186, "Character")
    rx = cx + 14
    text(rx, top + 34 + 6, "Name", "B8A584", 12)
    edit(rx + 102, top + 34 + 2, COL - 28 - 102, 22, "Thrall", hint=True)
    text(rx, top + 66 + 6, "Race", "B8A584", 12)
    stepper(rx + 102, top + 66 + 2, COL - 28 - 102, "Orc (own)")
    text(rx, top + 98 + 6, "Persona", "B8A584", 12)
    edit(rx + 102, top + 98 + 2, COL - 28 - 102, 80, "Gruff old veteran", focused=True)
    # Voice
    vy = top + 196
    card(cx, vy, COL, 294, "Voice")
    rows = (("Rewrite", ("Light", "Medium", "Strong"), "Medium"),
            ("Tone", None, "Gruff"),
            ("Native words", ("None", "Few", "Many"), "Few"),
            ("Length", ("Shorter", "Same", "Longer"), "Same"),
            ("Language", ("Same", "English"), "Same"),
            ("Talk", ("Voice", "Normal"), "Voice"),
            ("Talk to", None, "Chat box"))
    for i, (label, values, current) in enumerate(rows):
        ry = vy + 34 + i * 32
        text(rx, ry + 6, label, "B8A584", 12)
        if values:
            segmented(rx + 102, ry + 2, COL - 28 - 102, values, current, "Strong" if i == 0 else None)
        else:
            stepper(rx + 102, ry + 2, COL - 28 - 102, current)
    checkbox(rx + 96, vy + 34 + 7 * 32 + 2, "Auto-send", False)
    # Personal touches
    x2 = cx + COL + 10
    card(x2, top, COL, 186, "Personal touches")
    for i, (label, note, hint) in enumerate((("Favourite expressions", "Used now and then", "By my beard!, Light preserve us"),
                                              ("Never say", "", "mon, lass"))):
        ry = top + 34 + i * 66
        text(x2 + 14, ry + 2, label, "B8A584", 12)
        edit(x2 + 14, ry + 20, COL - 28, 22, hint, hint=True)
        if note:
            text(x2 + 15, ry + 46, note, "B8A584", 11)
    # Rewrite in
    card(x2, vy, COL, 294, "Rewrite in")
    text(x2 + COL - 14, vy + 12, "Off: left as typed", "8F7D60", 11, "ra")
    colW = (COL - 28) // 2
    for i, label in enumerate(("Say", "Yell", "Emote", "Party", "Raid", "Guild", "Whisper", "Channels")):
        checkbox(x2 + 10 + (i % 2) * colW, vy + 32 + (i // 2) * 28, label, label not in ("Raid", "Channels"))
    # Keys and look
    ky = top + 500
    card(cx, ky, 612, 96, "Keys and look")
    text(rx, ky + 34 + 8, "Open window", "B8A584", 12)
    keycap(rx + 96, ky + 34 + 2, 80, 24, "CTRL-R")
    checkbox(cx + COL + 6 + 14, ky + 34 + 2, "Minimap icon", True)
    text(rx, ky + 66 + 6, "Look", "B8A584", 12)
    segmented(rx + 102, ky + 66 + 2, COL - 28 - 102, ("Legacy", "Clean Forever"), "Clean Forever")
    # Footer
    text(30, H - 34, "Per character · Needs WoW Helper", "8F7D60", 11)
    button(W - 30 - 90, H - 20 - 24, 90, 24, "Close", primary=True)
    button(W - 30 - 90 - 8 - 90, H - 20 - 24, 90, 24, "Show tag", hovered=True)

    os.makedirs(os.path.dirname(os.path.abspath(path)), exist_ok=True)
    canvas.convert("RGB").save(path)


if __name__ == "__main__":
    pieces = build()
    print("wrote %d images to %s" % (len(pieces), os.path.normpath(OUT)))
    if "--preview" in sys.argv:
        target = sys.argv[sys.argv.index("--preview") + 1]
        preview(pieces, target)
        print("preview " + target)
