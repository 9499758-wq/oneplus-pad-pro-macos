#!/usr/bin/env python3
"""Render the OPD2404 touch-keyboard skin at its real 1021x384 geometry.

This is a design preview only; the tablet itself is the source of truth.
"""
from PIL import Image, ImageDraw, ImageFont

W, H = 1021, 384
ROWS = [
    [("esc", 4, "fn"), ("`", 4, "key"), ("1", 4, "key"), ("2", 4, "key"),
     ("3", 4, "key"), ("4", 4, "key"), ("5", 4, "key"), ("6", 4, "key"),
     ("7", 4, "key"), ("8", 4, "key"), ("9", 4, "key"), ("0", 4, "key"),
     ("-", 4, "key"), ("=", 4, "key"), ("delete", 8, "fn")],
    [("tab", 10, "fn"), ("q", 4, "key"), ("w", 4, "key"), ("e", 4, "key"),
     ("r", 4, "key"), ("t", 4, "key"), ("y", 4, "key"), ("u", 4, "key"),
     ("i", 4, "key"), ("o", 4, "key"), ("p", 4, "key"), ("[", 4, "key"),
     ("]", 4, "key"), ("\\", 6, "key")],
    [("caps lock", 11, "fn"), ("a", 4, "key"), ("s", 4, "key"), ("d", 4, "key"),
     ("f", 4, "key"), ("g", 4, "key"), ("h", 4, "key"), ("j", 4, "key"),
     ("k", 4, "key"), ("l", 4, "key"), (";", 4, "key"), ("'", 4, "key"),
     ("return", 9, "return")],
    [("shift", 13, "latched"), ("z", 4, "key"), ("x", 4, "key"), ("c", 4, "key"),
     ("v", 4, "key"), ("b", 4, "key"), ("n", 4, "key"), ("m", 4, "key"),
     (",", 4, "key"), (".", 4, "key"), ("/", 4, "key"), ("shift", 11, "fn")],
    [("◎", 4, "fn"), ("control", 5, "fn"), ("option", 5, "fn"),
     ("command", 6, "fn"), ("", 19, "space"), ("command", 5, "fn"),
     ("←", 4, "fn"), ("↑", 4, "fn"), ("↓", 4, "fn"), ("→", 4, "fn"),
     ("⌄", 4, "fn")],
]

PALETTES = {
    # macOS native: neutral frosted panel, grey hierarchy, accent for state only
    "light": dict(
        panel_top=(248, 248, 250), panel_bottom=(238, 238, 242),
        border=(0, 0, 0), key=(255, 255, 255), fn=(224, 224, 230),
        ink=(28, 28, 30), fn_ink=(58, 58, 62), accent=(0, 122, 255),
        accent_dark=(110, 110, 116), candidate=(255, 255, 255),
        first=(0, 122, 255), muted=(110, 110, 116), shadow=(0, 0, 0),
        latched=(208, 208, 216), toggle=(232, 232, 238),
    ),
    "dark": dict(
        panel_top=(44, 44, 48), panel_bottom=(32, 32, 36),
        border=(255, 255, 255), key=(76, 76, 82), fn=(56, 56, 62),
        ink=(255, 255, 255), fn_ink=(220, 220, 226), accent=(10, 132, 255),
        accent_dark=(174, 174, 178), candidate=(52, 52, 58),
        first=(10, 132, 255), muted=(174, 174, 178), shadow=(0, 0, 0),
        latched=(92, 92, 100), toggle=(76, 76, 82),
    ),
}


def font(size, bold=False):
    paths = [
        "/usr/share/fonts/opentype/noto/NotoSansCJK-Bold.ttc" if bold
        else "/usr/share/fonts/opentype/noto/NotoSansCJK-Regular.ttc",
        "/usr/share/fonts/truetype/dejavu/DejaVuSans-Bold.ttf" if bold
        else "/usr/share/fonts/truetype/dejavu/DejaVuSans.ttf",
    ]
    for path in paths:
        try:
            return ImageFont.truetype(path, size)
        except OSError:
            pass
    return ImageFont.load_default()


def gradient(size, top, bottom, radius):
    img = Image.new("RGBA", size, (0, 0, 0, 0))
    px = img.load()
    for y in range(size[1]):
        t = y / max(1, size[1] - 1)
        color = tuple(round(top[i] + (bottom[i] - top[i]) * t) for i in range(3)) + (248,)
        for x in range(size[0]):
            px[x, y] = color
    mask = Image.new("L", size, 0)
    ImageDraw.Draw(mask).rounded_rectangle((0, 0, size[0] - 1, size[1] - 1), radius, fill=255)
    img.putalpha(mask)
    return img


def draw_keyboard(mode):
    p = PALETTES[mode]
    img = Image.new("RGBA", (W, H), (0, 0, 0, 0))
    img.alpha_composite(gradient((W, H), p["panel_top"], p["panel_bottom"], 20))
    d = ImageDraw.Draw(img)
    d.rounded_rectangle((0.5, 0.5, W - 1.5, H - 1.5), 20,
                        outline=p["border"] + (36 if mode == "light" else 40,), width=1)
    d.line((20, 1.5, W - 20, 1.5), fill=(255, 255, 255, 160 if mode=="light" else 50), width=1)

    # Candidate bar: same material family as the panel, first choice is a
    # pale accent capsule rather than another saturated button.
    cand = (12, 10, W - 12, 54)
    d.rounded_rectangle(cand, 12, fill=p["candidate"] + (225,),
                        outline=p["border"] + (28 if mode == "light" else 34,), width=1)
    d.text((26, 32), "nihao", font=font(17), fill=p["muted"],
           anchor="lm")
    x = 112
    for i, word in enumerate(["你好", "你号", "尼好", "拟好", "你"]):
        label = f"{i + 1}  {word}"
        tw = d.textlength(label, font=font(19, i == 0))
        box = (x, 15, x + tw + 24, 49)
        if i == 0:
            d.rounded_rectangle(box, 8, fill=p["first"] + (255,))
        d.text((x + 12, 32), label, font=font(18, i == 0),
               fill=((255, 255, 255) if i == 0 else p["ink"]), anchor="lm")
        x = box[2] + 4
    toggle = (W - 84, 16, W - 20, 48)
    d.rounded_rectangle(toggle, 10, fill=p["toggle"] + (255,))
    d.text(((toggle[0] + toggle[2]) / 2, 32), "中/EN", font=font(14),
           fill=p["ink"], anchor="mm")

    keys_x, keys_y, keys_w, keys_h = 12, 62, W - 24, H - 72
    unit = keys_h / 5
    for row_i, row in enumerate(ROWS):
        before = 0
        for label, quarters, kind in row:
            x0 = keys_x + keys_w * before / 64
            x1 = keys_x + keys_w * (before + quarters) / 64
            y0 = keys_y + unit * row_i
            y1 = y0 + unit
            inset = unit * 0.06
            cap = (x0 + inset, y0 + inset, x1 - inset, y1 - inset)
            radius = unit * 0.16
            if kind == "return":
                face, ink = p["fn"], p["fn_ink"]
            elif kind == "latched":
                face, ink = p["latched"], p["fn_ink"]
            elif kind == "fn":
                face, ink = p["fn"], p["fn_ink"]
            else:
                face, ink = p["key"], p["ink"]
            d.rounded_rectangle((cap[0], cap[1] + 1.5, cap[2], cap[3] + 1.5), radius,
                                fill=p["shadow"] + (26 if mode == "light" else 90,))
            d.rounded_rectangle(cap, radius, fill=face + (250,),
                                outline=(p["border"] + (22 if mode == "light" else 28,)), width=1)
            d.line((cap[0] + radius, cap[1] + 0.7, cap[2] - radius, cap[1] + 0.7),
                   fill=(255, 255, 255, 90 if mode == "light" else 32), width=1)
            if label:
                size = 19 if len(label) == 1 else 12
                d.text(((cap[0] + cap[2]) / 2, (cap[1] + cap[3]) / 2), label,
                       font=font(size), fill=ink, anchor="mm")
            if kind == "latched":
                cx, cy = cap[0] + 13, cap[1] + 12
                d.ellipse((cx - 3, cy - 3, cx + 3, cy + 3), fill=p["accent"])
            before += quarters
    return img


def main():
    canvas = Image.new("RGB", (1121, 930), (242, 242, 244))
    d = ImageDraw.Draw(canvas)
    d.text((50, 34), "OPD2404 屏幕键盘 · macOS 原生风（真实尺寸 1021×384）",
           font=font(26, True), fill=(28, 28, 30))
    d.text((50, 72), "浅色跟随系统", font=font(17, True), fill=(110, 110, 116))
    canvas.paste(draw_keyboard("light"), (50, 104), draw_keyboard("light"))
    d.text((50, 518), "深色跟随系统", font=font(17, True), fill=(110, 110, 116))
    dark = draw_keyboard("dark")
    canvas.paste(dark, (50, 550), dark)
    out = "keyboard-skin-macos-preview.png"
    canvas.save(out)
    print(out, canvas.size)


if __name__ == "__main__":
    main()
