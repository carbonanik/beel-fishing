#!/usr/bin/env python3
"""Generate crisp painterly-stylized textures for Beel Fishing assets & HUD icons."""
import math
import os
import random
from PIL import Image, ImageDraw, ImageFilter

OUT_TEX = "/home/carbonanik/code/game/fishing/blender/assets/textures"
HUD_TEX = "/home/carbonanik/code/game/fishing/godot/assets/textures"
os.makedirs(OUT_TEX, exist_ok=True)
os.makedirs(HUD_TEX, exist_ok=True)

rng = random.Random(42)


def clamp(v, lo=0, hi=255):
    return int(max(lo, min(hi, round(v))))


def lerp_c(a, b, t):
    return tuple(clamp(a[i] + (b[i] - a[i]) * t) for i in range(3))


def make_lungi_texture():
    """Traditional Bangladeshi plaid lungi texture (slate blue, teal, faded red, cream)."""
    size = 1024
    img = Image.new("RGB", (size, size), (56, 86, 108))
    px = img.load()

    # Define stripe palette repeating symmetrically across tile
    def stripe_color(u):
        p = u % 256
        if p < 22:
            return (176, 82, 74)   # warm rust red
        elif p < 30:
            return (224, 218, 204) # cream thin line
        elif p < 38:
            return (38, 56, 72)    # deep indigo
        elif p < 82:
            return (64, 104, 128)  # mid steel blue
        elif p < 90:
            return (218, 212, 198) # cream accent
        elif p < 104:
            return (46, 74, 92)    # slate navy
        elif p < 142:
            return (78, 128, 146)  # soft teal blue
        elif p < 150:
            return (188, 92, 82)   # rust line
        elif p < 156:
            return (228, 224, 212) # cream line
        elif p < 188:
            return (54, 92, 114)   # blue
        elif p < 204:
            return (162, 74, 68)   # faded crimson band
        elif p < 212:
            return (222, 216, 204) # cream line
        elif p < 220:
            return (42, 62, 78)    # dark navy
        else:
            return (72, 114, 134)  # sky-slate blue

    for y in range(size):
        cy = stripe_color(y)
        for x in range(size):
            cx = stripe_color(x)
            # Subtle woven cotton basket pattern
            weave = ((x // 2) + (y // 2)) % 2
            t = 0.62 if weave == 0 else 0.38
            r = cx[0] * t + cy[0] * (1.0 - t)
            g = cx[1] * t + cy[1] * (1.0 - t)
            b = cx[2] * t + cy[2] * (1.0 - t)
            # Fine thread noise
            n = math.sin(x * 1.4) * 3.0 + math.sin(y * 1.4) * 3.0
            px[x, y] = (clamp(r + n), clamp(g + n), clamp(b + n))

    # Add a subtle darker hem border at top and bottom (y near 0 and size)
    draw = ImageDraw.Draw(img)
    draw.rectangle([0, 0, size, 28], fill=(38, 56, 72))
    draw.rectangle([0, 28, size, 36], fill=(214, 206, 188))
    draw.rectangle([0, size - 40, size, size], fill=(34, 50, 66))
    draw.rectangle([0, size - 48, size, size - 40], fill=(176, 82, 74))

    img.save(os.path.join(OUT_TEX, "lungi_plaid.png"))


def make_wood_texture(filename, base_dark, base_mid, base_light, plank_count=6):
    """Painterly planked weathered wood grain texture."""
    w, h = 1024, 1024
    img = Image.new("RGB", (w, h), base_mid)
    px = img.load()
    plank_h = h // plank_count

    for y in range(h):
        plank_idx = y // plank_h
        ly = y % plank_h
        plank_shift = (plank_idx * 37) % 100
        plank_tint = ((plank_idx * 17) % 15 - 7) * 1.6
        # Seam darkening at plank edges
        seam = 1.0
        if ly < 5 or ly > plank_h - 6:
            seam = 0.42
        elif ly < 11 or ly > plank_h - 12:
            seam = 0.78

        for x in range(w):
            # Wavy wood grain
            g1 = math.sin((y + plank_shift) * 0.16 + math.sin(x * 0.015 + plank_idx) * 2.4)
            g2 = math.sin((y + plank_shift) * 0.45 + math.sin(x * 0.032 + plank_idx * 2.1) * 1.3)
            g3 = math.sin(x * 0.008 + plank_idx * 1.7) * 0.5 + 0.5
            grain = 0.5 + 0.25 * g1 + 0.14 * g2 + 0.11 * (g3 - 0.5)
            grain = max(0.0, min(1.0, grain))
            if grain < 0.5:
                c = lerp_c(base_dark, base_mid, grain * 2.0)
            else:
                c = lerp_c(base_mid, base_light, (grain - 0.5) * 2.0)
            # Subtle plank variation & weathering
            r = (c[0] + plank_tint) * seam
            g = (c[1] + plank_tint * 0.85) * seam
            b = (c[2] + plank_tint * 0.7) * seam
            px[x, y] = (clamp(r), clamp(g), clamp(b))

    # Add subtle plank joint vertical lines and tiny iron nails
    draw = ImageDraw.Draw(img)
    for i in range(plank_count):
        py0 = i * plank_h
        jx = int((0.25 + ((i * 0.37) % 0.55)) * w)
        draw.line([(jx, py0), (jx, py0 + plank_h)], fill=lerp_c(base_dark, (15, 10, 8), 0.55), width=3)
        for dy in (18, plank_h - 18):
            for dx in (-12, 12):
                nx = (jx + dx) % w
                draw.ellipse([nx - 3, py0 + dy - 3, nx + 3, py0 + dy + 3], fill=(42, 34, 28))

    img = img.filter(ImageFilter.SMOOTH)
    img.save(os.path.join(OUT_TEX, filename))


def make_bamboo_texture():
    """Golden-olive segmented bamboo stalk texture."""
    w, h = 512, 1024
    img = Image.new("RGB", (w, h), (186, 166, 108))
    px = img.load()
    node_spacing = 256
    for y in range(h):
        ly = y % node_spacing
        dist_node = min(ly, node_spacing - ly)
        # Dark ring right at node, pale ring just below it
        node_mul = 1.0
        if dist_node < 6:
            node_mul = 0.60 + 0.05 * dist_node
        elif dist_node < 15:
            node_mul = 1.08
        # Slight vertical gradient within each segment
        seg_t = ly / node_spacing
        seg_shade = 0.92 + 0.14 * math.sin(seg_t * math.pi)
        for x in range(w):
            fiber = math.sin(x * 0.55) * 6.0 + math.sin(x * 0.13 + y * 0.02) * 8.0
            r = (188 + fiber) * node_mul * seg_shade
            g = (170 + fiber * 0.92) * node_mul * seg_shade
            b = (106 + fiber * 0.65) * node_mul * seg_shade
            px[x, y] = (clamp(r), clamp(g), clamp(b))
    img.save(os.path.join(OUT_TEX, "bamboo.png"))


def make_khalui_weave_texture():
    """Woven bamboo basket texture for the traditional khalui fish basket."""
    w, h = 512, 512
    img = Image.new("RGB", (w, h), (168, 130, 82))
    draw = ImageDraw.Draw(img)
    cell_x, cell_y = 24, 16
    for row in range(h // cell_y + 1):
        y0 = row * cell_y
        # Horizontal woven strip
        shade = 1.0 + 0.08 * math.sin(row * 1.1)
        for col in range(w // cell_x + 1):
            x0 = col * cell_x
            over = (row + col) % 2 == 0
            if over:
                c_hi = (clamp(206 * shade), clamp(166 * shade), clamp(108 * shade))
                c_lo = (clamp(132 * shade), clamp(98 * shade), clamp(58 * shade))
                draw.rounded_rectangle([x0 + 1, y0 + 2, x0 + cell_x - 1, y0 + cell_y - 2], radius=4, fill=c_hi, outline=c_lo, width=2)
            else:
                c_mid = (clamp(158 * shade), clamp(122 * shade), clamp(76 * shade))
                c_lo = (clamp(96 * shade), clamp(68 * shade), clamp(38 * shade))
                draw.rounded_rectangle([x0 + 2, y0 + 1, x0 + cell_x - 2, y0 + cell_y - 1], radius=3, fill=c_mid, outline=c_lo, width=2)
    # Darken slightly with soft grain
    img = img.filter(ImageFilter.SMOOTH)
    img.save(os.path.join(OUT_TEX, "khalui_weave.png"))


def make_fish_texture(name, style):
    """Painterly fish flank textures (UV mapped horizontally U=head->tail, V=belly->back)."""
    w, h = 512, 256
    img = Image.new("RGB", (w, h), (120, 125, 100))
    px = img.load()

    for y in range(h):
        # v=0 top of image = dorsal (back), v=1 bottom = belly
        v = y / (h - 1)
        for x in range(w):
            u = x / (w - 1)
            # Subtle diamond scale pattern
            sx = math.sin(u * math.pi * 42.0)
            sy = math.sin(v * math.pi * 22.0 + (1.0 if int(u * 42) % 2 else 0.0) * math.pi)
            scale = max(0.0, sx * sy) * 0.14

            if style == "shol":
                # Giant snakehead: dark olive-brown dorsal, creamy belly, bold dark blotches
                base = lerp_c((66, 76, 54), (192, 186, 148), min(1.0, max(0.0, (v - 0.18) * 1.45)))
                # Characteristic vertical-oval snakehead blotches along flanks
                blotch_wave = math.sin(u * 28.0 + math.sin(v * 6.0) * 1.1) * math.sin((v - 0.48) * 5.2)
                if 0.15 < v < 0.78 and blotch_wave > 0.25:
                    base = lerp_c(base, (46, 52, 36), min(1.0, (blotch_wave - 0.25) * 2.1))
                # Darker dorsal stripe
                if v < 0.22:
                    base = lerp_c((42, 48, 34), base, v / 0.22)
                r, g, b = base[0] * (1 + scale), base[1] * (1 + scale), base[2] * (1 + scale)

            elif style == "taki":
                # Spotted snakehead: greener olive with scattered round dark spots
                base = lerp_c((74, 88, 56), (198, 194, 152), min(1.0, max(0.0, (v - 0.2) * 1.4)))
                spot = math.sin(u * 48.0) * math.sin(v * 24.0 + math.cos(u * 19.0))
                if 0.12 < v < 0.76 and spot > 0.42:
                    base = lerp_c(base, (42, 48, 30), min(1.0, (spot - 0.42) * 2.8))
                r, g, b = base[0] * (1 + scale), base[1] * (1 + scale), base[2] * (1 + scale)

            elif style == "boal":
                # Silvery-slate catfish: smooth scaleless sheen, blue-grey back, pearly belly
                base = lerp_c((68, 86, 102), (218, 224, 228), min(1.0, max(0.0, (v - 0.15) * 1.38)))
                sheen = math.sin(u * 6.0 + v * 4.0) * 8.0
                r, g, b = base[0] + sheen, base[1] + sheen, base[2] + sheen

            else:  # punti
                # Silvery-bronze carp with warm coral-red stripe & subtle sheen
                base = lerp_c((98, 108, 92), (222, 220, 206), min(1.0, max(0.0, (v - 0.16) * 1.35)))
                stripe = math.exp(-((v - 0.50) / 0.10) ** 2) * (1.0 - abs(u - 0.48) * 1.4)
                stripe = max(0.0, stripe)
                base = lerp_c(base, (206, 98, 76), stripe * 0.65)
                r, g, b = base[0] * (1 + scale * 1.3), base[1] * (1 + scale * 1.3), base[2] * (1 + scale * 1.3)

            px[x, y] = (clamp(r), clamp(g), clamp(b))

    img = img.filter(ImageFilter.SMOOTH)
    # Paint subtle gill arc and eye highlight near head (u ~ 0.12-0.25)
    draw = ImageDraw.Draw(img)
    gill_x = int(w * 0.23)
    draw.arc([gill_x - 36, int(h * 0.24), gill_x + 18, int(h * 0.78)], start=290, end=70, fill=(38, 42, 34), width=5)
    if style == "punti":
        # Classic dark spot near tail peduncle
        draw.ellipse([int(w * 0.80) - 10, int(h * 0.46) - 10, int(w * 0.80) + 10, int(h * 0.46) + 10], fill=(38, 40, 32))

    img.save(os.path.join(OUT_TEX, name))


def make_lilypad_texture():
    """Radial veined water lily pad texture (alpha cutout)."""
    s = 512
    img = Image.new("RGBA", (s, s), (0, 0, 0, 0))
    draw = ImageDraw.Draw(img)
    cx, cy = s // 2, s // 2
    r_max = s * 0.46
    # Draw circle with characteristic V-notch on one side
    pts = []
    notch_angle = 0.0
    for i in range(180):
        a = (i / 180.0) * math.tau
        diff = abs(((a - notch_angle + math.pi) % math.tau) - math.pi)
        if diff < 0.22:
            r = r_max * (diff / 0.22) * 0.85
        else:
            wob = 1.0 + 0.025 * math.sin(a * 11.0)
            r = r_max * wob
        pts.append((cx + math.cos(a) * r, cy + math.sin(a) * r))
    draw.polygon(pts, fill=(92, 136, 68, 255))

    # Inner softer green radial gradient + veins
    for i in range(16):
        a = (i / 16.0) * math.tau
        diff = abs(((a - notch_angle + math.pi) % math.tau) - math.pi)
        if diff < 0.24:
            continue
        x2 = cx + math.cos(a) * r_max * 0.90
        y2 = cy + math.sin(a) * r_max * 0.90
        draw.line([(cx, cy), (x2, y2)], fill=(128, 170, 92, 200), width=4)
    # Center warm dot
    draw.ellipse([cx - 14, cy - 14, cx + 14, cy + 14], fill=(142, 168, 86, 255))
    # Subtle brownish-olive rim
    draw.line(pts + [pts[0]], fill=(68, 98, 48, 255), width=6)

    img.save(os.path.join(OUT_TEX, "lilypad.png"))


def make_khalui_hud_icon():
    """Crisp illustrated khalui basket icon for Godot HUD (matching ref image 1)."""
    s = 256
    img = Image.new("RGBA", (s, s), (0, 0, 0, 0))
    draw = ImageDraw.Draw(img)

    # Outer rope handle curving around
    draw.arc([34, 70, 222, 198], start=195, end=345, fill=(116, 86, 52, 255), width=14)
    draw.arc([34, 70, 222, 198], start=195, end=345, fill=(198, 162, 108, 255), width=8)

    # Main woven basket body silhouette (gourd shape)
    body_pts = [
        (78, 56), (178, 56),   # top rim
        (170, 88), (192, 126), # flare out
        (206, 174), (194, 214),# bulbous belly
        (162, 232), (94, 232), # base
        (62, 214), (50, 174),
        (64, 126), (86, 88),
    ]
    draw.polygon(body_pts, fill=(176, 134, 76, 255), outline=(66, 44, 24, 255))

    # Horizontal weave shading bands
    for y in range(66, 228, 14):
        t = (y - 66) / 162.0
        half_w = 46 + math.sin(t * math.pi * 0.92) * 32
        x0, x1 = int(128 - half_w), int(128 + half_w)
        c = (138, 100, 52, 220) if (y // 14) % 2 == 0 else (206, 166, 104, 220)
        draw.line([(x0, y), (x1, y)], fill=c, width=6)

    # Re-stroke clean outline
    draw.line(body_pts + [body_pts[0]], fill=(64, 42, 22, 255), width=6)

    # Top flared mouth rim
    draw.ellipse([70, 38, 186, 74], fill=(192, 152, 92, 255), outline=(64, 42, 22, 255), width=6)
    draw.ellipse([86, 45, 170, 67], fill=(92, 62, 34, 255))

    # Side rope loops
    for sx in (64, 192):
        draw.ellipse([sx - 10, 96, sx + 10, 122], outline=(64, 42, 22, 255), width=7)
        draw.ellipse([sx - 10, 96, sx + 10, 122], outline=(212, 176, 120, 255), width=3)

    # Tiny silver fish silhouette badge in middle
    fx, fy = 128, 122
    draw.polygon([(fx - 26, fy), (fx - 12, fy - 11), (fx + 14, fy - 8), (fx + 28, fy),
                  (fx + 14, fy + 8), (fx - 12, fy + 11)], fill=(194, 206, 204, 255), outline=(48, 56, 52, 255))
    draw.polygon([(fx + 24, fy), (fx + 38, fy - 10), (fx + 35, fy), (fx + 38, fy + 10)],
                 fill=(162, 176, 172, 255), outline=(48, 56, 52, 255))
    draw.ellipse([fx - 17, fy - 4, fx - 12, fy + 1], fill=(32, 36, 34, 255))

    img.save(os.path.join(HUD_TEX, "khalui_icon.png"))


def make_sky_clouds_strip():
    """Soft stylized cumulus cloud panorama texture for Godot/Blender sky if desired."""
    w, h = 2048, 512
    img = Image.new("RGBA", (w, h), (0, 0, 0, 0))
    draw = ImageDraw.Draw(img)
    cloud_centers = [180, 460, 820, 1180, 1520, 1860]
    for idx, cx in enumerate(cloud_centers):
        base_y = 320 + (idx % 2) * 28
        puffs = [(-110, 18, 66), (-55, -22, 82), (8, -48, 98), (74, -18, 78), (125, 22, 58)]
        # Cool blue-grey underside
        for dx, dy, r in puffs:
            draw.ellipse([cx + dx - r, base_y + dy - r + 14, cx + dx + r, base_y + dy + r + 14],
                         fill=(206, 226, 240, 235))
        # Bright sunlit cream-white top
        for dx, dy, r in puffs:
            draw.ellipse([cx + dx - r, base_y + dy - r, cx + dx + r, base_y + dy + r],
                         fill=(248, 252, 255, 245))
    img = img.filter(ImageFilter.GaussianBlur(radius=3))
    img.save(os.path.join(OUT_TEX, "clouds_strip.png"))
    img.save(os.path.join(HUD_TEX, "clouds_strip.png"))


def main():
    make_lungi_texture()
    make_wood_texture("wood_hull_dark.png", (54, 38, 26), (82, 58, 40), (112, 82, 56), plank_count=6)
    make_wood_texture("wood_inner.png", (84, 62, 42), (126, 94, 64), (162, 126, 88), plank_count=6)
    make_bamboo_texture()
    make_khalui_weave_texture()
    make_fish_texture("fish_shol.png", "shol")
    make_fish_texture("fish_taki.png", "taki")
    make_fish_texture("fish_boal.png", "boal")
    make_fish_texture("fish_punti.png", "punti")
    make_lilypad_texture()
    make_khalui_hud_icon()
    make_sky_clouds_strip()
    print("Generated all textures successfully in:", OUT_TEX)


if __name__ == "__main__":
    main()
