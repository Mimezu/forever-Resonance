"""Clean Forever art for Resonance style D (Assets/Clean).

Same pieces as BindCards' tools/clean_art.py (the Clean Forever look), minus
the gold-fill button: Resonance's primary buttons use the bronze tab_selected.

    python tools/clean_art.py                  # write the PNGs
    python tools/clean_art.py --preview X.png  # also composite a mock editor

Every image is a power-of-two 9-slice: fixed corners of `margin` texels,
stretchable edges and centre. Vertical gradients live only between the top and
bottom margins, so stretching never bends them. Sizes, margins and outsets
must match the ART table in CleanSkin.lua (tests/CleanSkin.lua checks
the sizes). "Neutral" pieces are grey ramps tinted by vertex colour in game.
"""
import os
import sys
from PIL import Image, ImageChops, ImageDraw, ImageFilter, ImageFont

SS = 8  # supersampling
HERE = os.path.dirname(os.path.abspath(__file__))
OUT = os.path.join(HERE, "..", "Assets", "Clean")


def rgb(hex_):
    return tuple(int(hex_[i:i + 2], 16) for i in (0, 2, 4))


# Tokens (docs/CLEAN-SKIN.md)
WINDOW_TOP, WINDOW_BOTTOM = rgb("261910"), rgb("17100A")
WELL_TOP, WELL_BOTTOM = rgb("0F0A06"), rgb("150E09")
BUTTON_TOP, BUTTON_BOTTOM = rgb("6B4A1C"), rgb("3F2A10")
GOLD = rgb("F2CC6B")
TOP_LIGHT = (255, 225, 160)

# name -> (size, margin, outset); mirrored by ART in CleanSkin.lua
SPEC = {
    "window": (64, 12, 0), "panel": (64, 8, 0), "well": (64, 8, 0), "edit": (64, 8, 0),
    "tile": (64, 6, 0), "button": (64, 6, 0), "button_down": (64, 6, 0),
    "tab": (64, 6, 0), "tab_selected": (64, 10, 0),
    "rim8": (64, 12, 0), "rim6": (64, 8, 0), "rim5": (64, 6, 0), "rim3": (64, 6, 0),
    "glow": (64, 22, 14), "shadow": (128, 48, 24),
}


def shape(size, inset, radius, dy=0.0):
    """Anti-aliasing source: a rounded rectangle mask at SS resolution."""
    mask = Image.new("L", (size * SS, size * SS), 0)
    a, b = inset * SS, (size - inset) * SS - 1
    ImageDraw.Draw(mask).rounded_rectangle(
        (a, a + dy * SS, b, b + dy * SS), radius=max(0, radius) * SS, fill=255)
    return mask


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
    """Composite a solid colour through a mask onto an RGB image."""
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
    # Colour under the anti-aliased rim: black edge, or the fill itself (no fringe).
    image = flat(size, (0, 0, 0)) if edge else ramp(size, margin, top, bottom)
    image.paste(ramp(size, margin, top, bottom), (0, 0), fill)
    if glow:      # warm glow from the rim inwards
        color, sigma, strength = glow
        paint(image, color, inner_shadow(size, inset, radius - inset, 0, sigma, strength))
    if shadow:    # dark inner shadow from the top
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


def build():
    art = {
        # Window: token gradient, black outer edge, warm light under the rim.
        "window": surface("window", 8, WINDOW_TOP, WINDOW_BOTTOM, light=(TOP_LIGHT, 0.10)),
        # Neutral panel/card: tinted in game with the colour the addon asks for.
        "panel": surface("panel", 6, gray(0.88), gray(0.80), light=((255, 255, 255), 1.0)),
        "well": surface("well", 5, WELL_TOP, WELL_BOTTOM, edge=False, shadow=(1.5, 2.2, 0.80)),
        "edit": surface("edit", 5, WELL_TOP, WELL_BOTTOM, edge=False, shadow=(1.5, 2.0, 0.70)),
        "tile": surface("tile", 3, WELL_TOP, WELL_BOTTOM, shadow=(1.0, 1.6, 0.70)),
        # Neutral raised control: 0.88 -> 0.52 is the token button gradient
        # around its middle colour (CleanSkin scales the tint by 1 / 0.70).
        "button": surface("button", 5, gray(0.88), gray(0.52), edge=False,
                          light=((255, 255, 255), 0.45)),
        "button_down": surface("button_down", 5, gray(0.50), gray(0.60), edge=False,
                               shadow=(1.5, 1.6, 0.55)),
        "tab": surface("tab", 5, gray(0.92), gray(0.80), edge=False, light=((255, 255, 255), 0.5)),
        "tab_selected": surface("tab_selected", 5, BUTTON_TOP, BUTTON_BOTTOM, edge=False,
                                glow=(GOLD, 3.0, 0.30), light=(TOP_LIGHT, 0.25)),
        "rim8": rim("rim8", 8, 1), "rim6": rim("rim6", 6, 1),
        "rim5": rim("rim5", 5, 0), "rim3": rim("rim3", 3, 1),
        "glow": glow(), "shadow": drop_shadow(), "close": close(),
    }
    os.makedirs(OUT, exist_ok=True)
    for name, image in art.items():
        image.save(os.path.join(OUT, name + ".png"), optimize=True)
    return art




# Preview ---------------------------------------------------------------------
# Composites the pieces the way CleanSkin.lua paints them (same slices, tints
# and states) over Resonance's real editor geometry (UI.lua).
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


def lift(color, k, shade=1.0):
    k = min(k, 1.0 / max(max(color[:3]), 0.001)) * shade
    return tuple(c * k for c in color[:3]) + (color[3],)


C = {key: hexc(value) for key, value in {
    "gold": "F2CC6B", "goldInk": "FFE7A6", "strong": "7A5C2E", "line": "4A3620", "wellRim": "3A2A18",
    "hoverRim": "C79E4D", "cross": "D9C7A3", "panel": "1C130C", "raised": "2A1D11", "band": "150E09"}.items()}
INK = {"text": "F0E2C4", "title": "FFF3D6", "gold": "F2CC6B", "goldInk": "FFE7A6", "faint": "8F7D60",
       "muted": "B8A584", "wow": "FFD100", "white": "FFFFFF"}


def preview(art, path):
    W, H = 1040, 708
    canvas = Image.new("RGBA", (W + 40, H + 40), rgb("0B0806") + (255,))
    draw = ImageDraw.Draw(canvas)
    ox, oy = 20, 20  # window origin on the canvas

    def font(size, bold=False):
        names = ("georgiab.ttf", "segoeuib.ttf", "arialbd.ttf") if bold else ("georgia.ttf", "segoeui.ttf", "arial.ttf")
        for name in names:
            try:
                return ImageFont.truetype(name, size)
            except OSError:
                pass
        return ImageFont.load_default()

    def text(x, y, value, ink, size=12, anchor="lm", bold=False):
        draw.text((ox + x, oy + y), value, fill=rgb(INK.get(ink, ink)), font=font(size, bold), anchor=anchor)

    def piece(name, x, y, w, h, color=(1, 1, 1, 1), hollow=False):
        nine(canvas, art, name, ox + x, oy + y, w, h, color, hollow)

    def hover(x, y, w, h, rim):
        piece("button", x, y, w, h, (1, 0.9, 0.7, 0.07))
        piece("rim5", x, y, w, h, rim, hollow=True)

    def button(x, y, w, label, state="normal", kind=None, h=25, align="mm"):
        disabled = state == "disabled"
        if kind == "primary":
            shade = 0.55 if disabled else 0.80 if state == "pressed" else 1.0
            piece("tab_selected", x, y, w, h, (shade, shade, shade, 1))
            piece("rim5", x, y, w, h, C["gold"][:3] + (0.5 if disabled else 1,), hollow=True)
            if state == "hover":
                hover(x, y, w, h, C["goldInk"])
            ink = "faint" if disabled else "goldInk" if state == "hover" else "gold"
        else:
            selected = state == "selected"
            if selected:
                piece("glow", x, y, w, h, C["gold"][:3] + (0.5,), hollow=True)
            piece("button_down" if state == "pressed" else "button", x, y, w, h,
                  lift(C["raised"], 1 / 0.70, 0.6 if disabled else 1))
            rim = C["gold"] if state in ("pressed", "selected") else C["strong"]
            piece("rim5", x, y, w, h, rim[:3] + (0.5 if disabled else 1,), hollow=True)
            if state == "hover":
                hover(x, y, w, h, C["hoverRim"])
            ink = {"disabled": "faint", "hover": "title", "selected": "goldInk"}.get(state, "text")
        if align == "lm":
            text(x + 8, y + h / 2, label, ink)
        else:
            text(x + w / 2, y + h / 2, label, ink, anchor="mm")

    def edit(x, y, w, value, hint=False, focused=False):
        # x, width: the visible box (UI.lua); the box is 20px tall from y+2.
        if focused:
            piece("glow", x, y + 2, w, 20, C["gold"][:3] + (0.5,), hollow=True)
        piece("edit", x, y + 2, w, 20)
        piece("rim5", x, y + 2, w, 20, C["gold"] if focused else C["strong"], hollow=True)
        text(x + 8, y + 12, value, "muted" if hint else "white", 11 if hint else 12)

    def inset(x, y, w, h):
        piece("well", x, y, w, h)
        piece("rim5", x, y, w, h, C["wellRim"], hollow=True)

    # Window: shadow, gradient, rim in the native border's inner rectangle.
    wx, wy, ww, wh = 16, 16, W - 24, H - 28
    piece("shadow", wx, wy, ww, wh)
    piece("window", wx, wy, ww, wh)
    piece("rim8", wx, wy, ww, wh, C["strong"], hollow=True)

    def strip(y, h, color, alpha):
        layer = Image.new("RGBA", (ww, h), rgb(color) + (int(alpha * 255),))
        canvas.alpha_composite(layer, (ox + wx, oy + y))

    strip(16, 39 - 16, "FFE1A0", 0.035)
    strip(39, 1, "4A3620", 1)
    strip(40, 1, "FFE1A0", 0.05)
    strip(76, 1, "4A3620", 1)
    strip(77, 1, "FFE1A0", 0.05)
    text(W / 2 + 4, 27.5, "Resonance", "wow", 13, "mm", bold=True)
    # Close cross, at rest (no plate until hovered).
    cross = tinted(art["close"], C["cross"]).resize((14, 14), Image.LANCZOS)
    canvas.alpha_composite(cross, (ox + W - 15 - 22 + 4, oy + 16 + 4))
    text(28, 57.5, "Your actions. Your sounds.", "muted", 11)
    x = 1020
    for label, width, state in (("Stop", 64, "normal"), ("Sound sets", 108, "normal"),
                                ("Sound library", 122, "hover"), ("Sounds: on", 108, "normal"),
                                ("Settings", 90, "normal")):
        x -= width
        button(x, 45, width, label, state)
        x -= 6

    # Left column: drop slot, search, action list, new section.
    inset(28, 90, 248, 66)
    text(42, 90 + 15 + 7, "+  Drop an action here", "wow", 12, bold=True)
    text(42, 90 + 38 + 6, "Spell · ability · usable item", "muted", 11)
    edit(28, 164, 248, "Search actions…", hint=True, focused=False)
    inset(28, 197, 248, 422)
    y = 201
    actions = (("My actions", None), ("Fireball", "Per-rank sounds"), ("Frost Nova", "Shared sounds"),
               ("Combat", None), ("Blink", "Shared sounds"), ("Hearthstone", "Item"))
    icons = (("E8772E", "6B1D0C"), ("9FC4D8", "35566B"), ("7F8FD6", "2B2F6E"), ("FFF6DC", "8A6A3A"))
    icon_index = 0
    for name, detail in actions:
        if detail is None:
            piece("tab", 32, y, 240, 28, lift(C["band"], 1 / 0.86))
            piece("rim5", 32, y, 240, 28, C["line"], hollow=True)
            text(40, y + 14, name, "wow", 11, bold=True)
            y += 30
            continue
        selected, hovered = name == "Fireball", name == "Blink"
        if selected:
            piece("glow", 32, y, 240, 46, C["gold"][:3] + (0.55,), hollow=True)
            piece("tab_selected", 32, y, 240, 46)
            piece("rim5", 32, y, 240, 46, C["gold"], hollow=True)
        else:
            piece("button", 32, y, 240, 46, lift(C["panel"], 1 / 0.70))
            piece("rim5", 32, y, 240, 46, C["line"], hollow=True)
        if hovered:
            hover(32, y, 240, 46, C["hoverRim"])
        a, b = (rgb(v) for v in icons[icon_index % len(icons)])
        icon_index += 1
        icon = Image.new("RGB", (32, 32))
        icon.putdata([tuple(int(a[k] + (b[k] - a[k]) * (px + py) / 62.0) for k in range(3))
                      for py in range(32) for px in range(32)])
        canvas.paste(icon, (ox + 39, oy + y + 7))
        text(80, y + 14, name, "white", 12)
        text(80, y + 31, detail, "muted", 11)
        y += 48
    edit(28, 627, 156, "New section name", hint=True)
    button(192, 627, 84, "+ Section")
    strip(90, 0, "4A3620", 1)
    divider = Image.new("RGBA", (1, 562), rgb("4A3620") + (255,))
    canvas.alpha_composite(divider, (ox + 283, oy + 90))

    # Editor well: title, controls, moment cards with layer rows.
    ex, ey = 292, 90
    inset(ex, ey, 728, 562)
    text(ex + 20, ey + 18 + 9, "Fireball", "wow", 16, bold=True)
    button(ex + 728 - 20 - 116, ey + 14, 116, "Action: on")
    text(ex + 20, ey + 46 + 6, "Spell · 12 ranks available", "muted", 11)
    col2, col3 = 20 + 210 + 8, 20 + 210 + 8 + 262 + 8
    button(ex + 20, ey + 70, 210, "Auto: Cast time", align="lm")
    button(ex + col2, ey + 70, 262, "Section: My actions", "pressed", align="lm")
    button(ex + col3, ey + 70, 708 - col3, "Remove action")
    button(ex + 20, ey + 103, 210, "Customize ranks: on", align="lm")
    button(ex + col2, ey + 103, 262, "Rank 12 · 38692", align="lm")
    button(ex + col3, ey + 103, 708 - col3, "Reset to shared", "disabled")
    text(ex + 20, ey + 138 + 6, "This rank has its own sounds.", "muted", 11)
    cy = ey + 160
    for title, description, layers in (("Cast", "When the action succeeds", ("Fire Impact", "Whoosh Low")),
                                       ("Casting", "While casting; stops when the cast ends.", ("Fire Loop",))):
        ch = 62 + 12 + len(layers) * 48
        cx, cw = ex + 20, 688
        piece("panel", cx, cy, cw, ch, lift(C["panel"], 1 / 0.84))
        piece("rim6", cx, cy, cw, ch, C["line"], hollow=True)
        text(cx + 14, cy + 14 + 9, title, "title", 16, bold=True)
        text(cx + 14, cy + 39 + 6, description, "muted", 11)
        button(cx + cw - 14 - 100, cy + 12, 100, "+ Sound", "hover" if title == "Casting" else "normal", kind="primary")
        button(cx + cw - 14 - 100 - 6 - 100, cy + 12, 100, "Play layers")
        ry = cy + 62
        for index, sound in enumerate(layers):
            rx, rw = cx + 14, cw - 28
            piece("tile", rx, ry, rw, 44)
            piece("rim3", rx, ry, rw, 44, C["line"], hollow=True)
            right = rx + rw - 8
            button(right - 76, ry + 9, 76, "Remove")
            button(right - 76 - 6 - 52, ry + 9, 52, "On" if index == 0 else "Off")
            unit_x = right - 76 - 6 - 52 - 10 - 16
            text(unit_x, ry + 9 + 12.5, "ms", "muted", 11)
            delay_x = unit_x - 4 - 56
            edit(delay_x, ry + 9, 56, "350" if index else "0", focused=(index == 1))
            play_x = delay_x - 11 - 56
            button(play_x, ry + 9, 56, "Play")
            button(rx + 8, ry + 9, play_x - 6 - rx - 8, sound, align="lm")
            ry += 48
        cy += ch + 12

    # Footer: status, style button, its menu open above it.
    text(28, 672, "Active profile: “Default” · Save updates this profile · Autosave on", "muted", 11)
    button(870, 661, 150, "Style: D · Clean Forever", "selected", h=22)
    mx, my, mw, mh = 1020 - 235, 661 - 2 - (4 * 27 + 12), 235, 4 * 27 + 12
    piece("shadow", mx, my, mw, mh)
    piece("window", mx, my, mw, mh)
    piece("rim8", mx, my, mw, mh, C["strong"], hollow=True)
    for i, label in enumerate(("A · Classic", "B · Legacy", "C · Flat", "D · Clean Forever")):
        button(mx + 6, my + 6 + i * 27, 223, label, "selected" if i == 3 else "hover" if i == 1 else "normal",
               align="lm")
    check = Image.new("L", (12, 12), 0)
    ImageDraw.Draw(check).line(((1, 6), (4, 10), (11, 1)), fill=255, width=2)
    canvas.paste(Image.new("RGBA", (12, 12), rgb("FFD100") + (255,)), (ox + mx + 6 + 223 - 20, oy + my + 6 + 3 * 27 + 6), check)

    os.makedirs(os.path.dirname(os.path.abspath(path)), exist_ok=True)
    canvas = canvas.convert("RGB")
    canvas.save(path)
    root, ext = os.path.splitext(path)
    crop = canvas.crop((0, 0, 560, 380))
    crop.resize((crop.size[0] * 2, crop.size[1] * 2), Image.BICUBIC).save(root + "-zoom" + ext)


if __name__ == "__main__":
    pieces = build()
    print("wrote %d images to %s" % (len(pieces), os.path.normpath(OUT)))
    if "--preview" in sys.argv:
        target = sys.argv[sys.argv.index("--preview") + 1]
        preview(pieces, target)
        print("preview " + target)
