#!/usr/bin/env python3
"""Generate painterly foliage alpha-cards, seamless organic caustics, mud/sand bed,
duckweed (ক্ষুদিপানা), bark, and rural hut textures for Beel Fishing in Godot."""
import math
import os
import random
from PIL import Image, ImageDraw, ImageFilter

OUT_DIR = "/home/carbonanik/code/game/fishing/godot/assets/textures"
os.makedirs(OUT_DIR, exist_ok=True)


def clamp(v, lo=0, hi=255):
    return int(max(lo, min(hi, round(v))))


def lerp(a, b, t):
    return a + (b - a) * t


def lerp_rgb(c0, c1, t):
    t = max(0.0, min(1.0, t))
    return (
        clamp(c0[0] + (c1[0] - c0[0]) * t),
        clamp(c0[1] + (c1[1] - c0[1]) * t),
        clamp(c0[2] + (c1[2] - c0[2]) * t),
    )


def make_caustics_tex(filename, size=256, seed=1, waves=None):
    """Seamless tileable organic optical caustic filaments via domain-warped wave interference.
    Produces soft shimmering sunlit water-web ribbons without hex/Voronoi polygons."""
    rng = random.Random(seed)
    if waves is None:
        waves = []
        # Strictly integer frequencies guarantee exact seamless wrapping on [0, 2*pi)
        for _ in range(10):
            kx = rng.choice([-4, -3, -2, -1, 1, 2, 3, 4])
            ky = rng.choice([-4, -3, -2, -1, 1, 2, 3, 4])
            ph = rng.uniform(0.0, math.tau)
            amp = 1.0 / math.sqrt(kx * kx + ky * ky)
            waves.append((kx, ky, ph, amp))

    warp_waves = [
        (2, 1, rng.uniform(0, math.tau), 0.34),
        (-1, 3, rng.uniform(0, math.tau), 0.28),
        (3, -2, rng.uniform(0, math.tau), 0.22),
    ]

    img = Image.new("L", (size, size), 0)
    px = img.load()
    two_pi_inv = math.tau / size
    sin = math.sin
    cos = math.cos
    exp = math.exp

    norm_amp = sum(w[3] for w in waves) * 0.42
    for y in range(size):
        vy = y * two_pi_inv
        for x in range(size):
            ux = x * two_pi_inv
            # Smooth seamless domain warp for flowing optical refraction look
            wx = 0.0
            wy = 0.0
            for kx, ky, ph, amp in warp_waves:
                a = kx * ux + ky * vy + ph
                wx += sin(a) * amp
                wy += cos(a + 1.1) * amp
            ux2 = ux + wx
            vy2 = vy + wy

            # Interference field from multiple organic directions
            s1 = 0.0
            s2 = 0.0
            for idx, (kx, ky, ph, amp) in enumerate(waves):
                v = sin(kx * ux2 + ky * vy2 + ph)
                if idx < 5:
                    s1 += v * amp
                else:
                    s2 += v * amp
            s1 /= max(0.001, norm_amp)
            s2 /= max(0.001, norm_amp)

            # Caustics brighten along crisp delicate zero-crossings / folds of two overlapping sheets
            r1 = exp(-((s1 * 6.2) ** 2))
            r2 = exp(-((s2 * 6.2) ** 2))
            val = min(1.0, (r1 * 0.52 + r2 * 0.52 + r1 * r2 * 1.15) * 0.78)
            px[x, y] = clamp(val * 255.0)

    img = img.filter(ImageFilter.GaussianBlur(radius=0.9))
    img.save(os.path.join(OUT_DIR, filename))
    print(f"Saved {filename}")


def make_mud_sand_tex(filename="mud_sand.png", size=256):
    """Seamless underwater Beel riverbed with sunlit sandy silt, mossy olive pockets & organic mottling."""
    img = Image.new("RGB", (size, size), (42, 74, 54))
    px = img.load()
    two_pi_inv = math.tau / size
    sin = math.sin
    cos = math.cos
    rng = random.Random(77)

    # Periodic harmonics for soft sandbars and silt hollows
    modes = [
        (1, 1, 0.3, 0.35),
        (-2, 1, 1.4, 0.25),
        (1, -2, 2.7, 0.22),
        (3, 2, 0.8, 0.16),
        (-2, -3, 4.1, 0.14),
        (5, -3, 1.9, 0.08),
        (4, 5, 3.3, 0.07),
    ]

    c_deep_silt = (24, 52, 42)
    c_moss_mud = (48, 82, 48)
    c_warm_sand = (118, 122, 76)
    c_pale_sand = (148, 146, 98)

    for y in range(size):
        vy = y * two_pi_inv
        for x in range(size):
            ux = x * two_pi_inv
            h = 0.0
            for kx, ky, ph, amp in modes:
                h += sin(kx * ux + ky * vy + ph) * amp
            h += 0.18 * cos(2 * ux - 1 * vy + sin(3 * vy) * 0.6)
            h = max(0.0, min(1.0, 0.5 + h * 0.58))

            # Subtle fine ripple sandbar streaks
            ripple = 0.5 + 0.5 * sin(6 * ux + 2 * vy + sin(2 * uy_val(vy)) * 0.9)
            t = max(0.0, min(1.0, h * 0.85 + ripple * 0.15))

            if t < 0.38:
                col = lerp_rgb(c_deep_silt, c_moss_mud, t / 0.38)
            elif t < 0.72:
                col = lerp_rgb(c_moss_mud, c_warm_sand, (t - 0.38) / 0.34)
            else:
                col = lerp_rgb(c_warm_sand, c_pale_sand, (t - 0.72) / 0.28)
            n = rng.uniform(-5.0, 5.0)
            px[x, y] = (clamp(col[0] + n), clamp(col[1] + n), clamp(col[2] + n))

    # Add subtle scattered river pebbles and organic detritus flecks (wrapped seamlessly)
    draw = ImageDraw.Draw(img)
    for _ in range(95):
        px0 = rng.randint(0, size - 1)
        py0 = rng.randint(0, size - 1)
        rr = rng.uniform(1.0, 2.8)
        tone = rng.choice([(56, 76, 48), (94, 96, 62), (34, 62, 44), (112, 112, 74)])
        for ox in (-size, 0, size):
            for oy in (-size, 0, size):
                cx, cy = px0 + ox, py0 + oy
                if -8 <= cx <= size + 8 and -8 <= cy <= size + 8:
                    draw.ellipse([cx - rr, cy - rr * 0.75, cx + rr, cy + rr * 0.75], fill=tone)

    img = img.filter(ImageFilter.GaussianBlur(radius=2.2))
    img.save(os.path.join(OUT_DIR, filename))
    print(f"Saved {filename}")


def uy_val(vy):
    return vy


def make_duckweed_tex(filename="duckweed.png", size=256):
    """Seamless floating algae/duckweed (ক্ষুদিপানা) mat texture with alpha cutout gaps."""
    img = Image.new("RGBA", (size, size), (0, 0, 0, 0))
    draw = ImageDraw.Draw(img)
    rng = random.Random(2026)

    # Create natural clumped drift centers wrapped seamlessly
    centers = []
    for _ in range(14):
        centers.append((rng.uniform(0, size), rng.uniform(0, size), rng.uniform(18, 42)))

    palette = [
        (78, 128, 38, 235),
        (98, 148, 44, 240),
        (118, 166, 52, 235),
        (56, 102, 30, 230),
        (136, 174, 62, 235),
    ]

    for cx, cy, spread in centers:
        count = rng.randint(55, 110)
        for _ in range(count):
            ang = rng.uniform(0, math.tau)
            dist = abs(rng.gauss(0.0, spread * 0.55))
            dx = (cx + math.cos(ang) * dist) % size
            dy = (cy + math.sin(ang) * dist) % size
            rx = rng.uniform(1.6, 3.8)
            ry = rng.uniform(1.2, 2.9)
            col = rng.choice(palette)
            for ox in (-size, 0, size):
                for oy in (-size, 0, size):
                    px0, py0 = dx + ox, dy + oy
                    if -6 <= px0 <= size + 6 and -6 <= py0 <= size + 6:
                        draw.ellipse([px0 - rx, py0 - ry, px0 + rx, py0 + ry], fill=col)

    img.save(os.path.join(OUT_DIR, filename))
    print(f"Saved {filename}")


def _draw_leaf(draw, cx, cy, length, width, angle, color, vein_color):
    """Draw a pointed organic tropical leaf polygon (mango/banyan/rain tree silhouette)."""
    ca = math.cos(angle)
    sa = math.sin(angle)
    pts = []
    steps = 10
    # Upper curve
    for i in range(steps + 1):
        t = i / steps
        lx = (t - 0.5) * length
        ly = math.sin(t * math.pi) ** 0.78 * width * 0.5
        pts.append((cx + lx * ca - ly * sa, cy + lx * sa + ly * ca))
    # Lower curve back
    for i in range(steps, -1, -1):
        t = i / steps
        lx = (t - 0.5) * length
        ly = -math.sin(t * math.pi) ** 0.78 * width * 0.5
        pts.append((cx + lx * ca - ly * sa, cy + lx * sa + ly * ca))
    draw.polygon(pts, fill=color)
    # Soft central midrib highlight
    p0 = (cx - length * 0.42 * ca, cy - length * 0.42 * sa)
    p1 = (cx + length * 0.38 * ca, cy + length * 0.38 * sa)
    draw.line([p0, p1], fill=vein_color, width=max(1, int(width * 0.08)))


def make_foliage_cluster_tex(filename="foliage_cluster.png", size=512):
    """Rich layered painterly leaf-cluster alpha card for distant village trees."""
    img = Image.new("RGBA", (size, size), (0, 0, 0, 0))
    draw = ImageDraw.Draw(img)
    rng = random.Random(303)
    cx, cy = size * 0.5, size * 0.52

    # Build 3 depth passes: dark inner shadow leaves -> mid lush leaves -> sunlit outer/top tips
    passes = [
        (56, 0.0, 0.34, [(26, 56, 22, 255), (34, 68, 25, 255), (40, 76, 28, 255)], (48, 86, 32, 200), 66, 98),
        (68, 0.10, 0.40, [(44, 88, 28, 255), (56, 104, 32, 255), (66, 118, 36, 255)], (84, 134, 44, 200), 56, 86),
        (54, 0.14, 0.44, [(78, 128, 38, 255), (96, 148, 44, 255), (118, 166, 54, 255)], (142, 184, 68, 210), 44, 72),
    ]

    for count, r_min_f, r_max_f, colors, vein, l_min, l_max in passes:
        for _ in range(count):
            ang = rng.uniform(0, math.tau)
            # Slightly wider, fuller oval crown cluster
            rad = rng.uniform(r_min_f, r_max_f) * size
            # Bias sunlit pass toward upper-left/top of cluster
            y_bias = -size * 0.07 if l_min < 50 else size * 0.02
            lx = cx + math.cos(ang) * rad * 1.05
            ly = cy + math.sin(ang) * rad * 0.88 + y_bias
            leaf_len = rng.uniform(l_min, l_max)
            leaf_w = leaf_len * rng.uniform(0.36, 0.56)
            leaf_ang = ang + rng.uniform(-0.85, 0.85)
            col = rng.choice(colors)
            _draw_leaf(draw, lx, ly, leaf_len, leaf_w, leaf_ang, col, vein)

    # Trim outer margins slightly so cards never clip squarely
    mask = Image.new("L", (size, size), 255)
    md = ImageDraw.Draw(mask)
    md.rectangle([0, 0, size, 12], fill=0)
    md.rectangle([0, size - 12, size, size], fill=0)
    md.rectangle([0, 0, 12, size], fill=0)
    md.rectangle([size - 12, 0, size, size], fill=0)
    r, g, b, a = img.split()
    a = Image.composite(a, Image.new("L", (size, size), 0), mask)
    img = Image.merge("RGBA", (r, g, b, a))
    img.save(os.path.join(OUT_DIR, filename))
    print(f"Saved {filename}")


def make_palm_frond_tex(filename="palm_frond.png", w=512, h=256):
    """Feathery graceful coconut palm frond alpha card (stem along +X, leaflets fanning ±Y)."""
    img = Image.new("RGBA", (w, h), (0, 0, 0, 0))
    draw = ImageDraw.Draw(img)
    rng = random.Random(505)
    mid_y = h * 0.5

    # Draw central woody-olive rachis stem
    for x in range(10, w - 12, 4):
        t = x / float(w)
        sw = max(2, int(8 * (1.0 - t * 0.8)))
        sc = lerp_rgb((82, 108, 42), (108, 134, 48), t)
        draw.line([(x, mid_y), (x + 5, mid_y)], fill=(*sc, 255), width=sw)

    # Draw paired feathery curving leaflets along the stem
    n_pairs = 34
    for i in range(n_pairs):
        t = 0.04 + (i / float(n_pairs)) * 0.94
        bx = t * w
        # Envelope: widest around 30-55%, tapering gracefully to tip & base
        env = math.sin(min(1.0, (t - 0.02) / 0.96) * math.pi) ** 0.72
        leaf_len = (h * 0.45) * (0.28 + 0.72 * env)
        for side in (-1.0, 1.0):
            ang = side * (0.98 - t * 0.58) + rng.uniform(-0.08, 0.08)
            base_c = lerp_rgb((36, 78, 28), (94, 142, 46), t * 0.75 + rng.uniform(0.0, 0.25))
            tip_c = lerp_rgb((58, 108, 34), (124, 168, 56), t * 0.7 + 0.25)
            pts = []
            lw = rng.uniform(6.5, 10.0) * (0.7 + 0.35 * env)
            dx = math.cos(ang)
            dy = math.sin(ang)
            px_v = -dy
            py_v = dx
            steps = 7
            for k in range(steps + 1):
                u = k / steps
                # Gentle backward curve of each leaflet
                curve = side * u * u * 16.0
                ox = bx + dx * leaf_len * u + curve
                oy = mid_y + dy * leaf_len * u
                hw = lw * (1.0 - u) ** 0.65 * (0.65 + 0.35 * math.sin(u * math.pi))
                pts.append((ox + px_v * hw, oy + py_v * hw))
            for k in range(steps, -1, -1):
                u = k / steps
                curve = side * u * u * 16.0
                ox = bx + dx * leaf_len * u + curve
                oy = mid_y + dy * leaf_len * u
                hw = lw * (1.0 - u) ** 0.65 * (0.65 + 0.35 * math.sin(u * math.pi))
                pts.append((ox - px_v * hw, oy - py_v * hw))
            draw.polygon(pts, fill=(*lerp_rgb(base_c, tip_c, 0.45), 255))

    img.save(os.path.join(OUT_DIR, filename))
    print(f"Saved {filename}")


def make_bamboo_spray_tex(filename="bamboo_spray.png", size=512):
    """Feathery drooping bamboo foliage spray alpha card."""
    img = Image.new("RGBA", (size, size), (0, 0, 0, 0))
    draw = ImageDraw.Draw(img)
    rng = random.Random(606)

    # Several radiating graceful twig fans
    twigs = [
        (size * 0.50, size * 0.88, -1.55, 290),
        (size * 0.50, size * 0.86, -2.05, 240),
        (size * 0.50, size * 0.86, -1.05, 240),
        (size * 0.50, size * 0.80, -2.42, 185),
        (size * 0.50, size * 0.80, -0.68, 185),
    ]
    for sx, sy, base_ang, tlen in twigs:
        ex = sx + math.cos(base_ang) * tlen
        ey = sy + math.sin(base_ang) * tlen
        draw.line([(sx, sy), (ex, ey)], fill=(76, 102, 42, 235), width=3)
        # Cluster of narrow lance-shaped bamboo leaves drooping off twig
        for i in range(18):
            u = rng.uniform(0.22, 1.0)
            bx = lerp(sx, ex, u)
            by = lerp(sy, ey, u)
            la = base_ang + rng.uniform(-1.35, 1.35)
            # Bias slightly downward droop
            la = lerp(la, math.pi * 0.5 if math.cos(la) > 0 else math.pi * 0.5, 0.14)
            llen = rng.uniform(54, 104)
            lw = rng.uniform(11, 18)
            if u < 0.45:
                col = rng.choice([(46, 88, 28, 255), (58, 104, 34, 255)])
                vein = (82, 126, 42, 210)
            else:
                col = rng.choice([(84, 134, 42, 255), (104, 152, 48, 255), (122, 168, 56, 255)])
                vein = (144, 184, 68, 210)
            _draw_leaf(draw, bx + math.cos(la) * llen * 0.42, by + math.sin(la) * llen * 0.42, llen, lw, la, col, vein)

    img.save(os.path.join(OUT_DIR, filename))
    print(f"Saved {filename}")


def make_reed_blade_tex(filename="reed_blade.png", w=256, h=512):
    """Graceful tall shoreline marsh grass / reed tuft alpha card."""
    img = Image.new("RGBA", (w, h), (0, 0, 0, 0))
    draw = ImageDraw.Draw(img)
    rng = random.Random(808)

    for i in range(28):
        bx = w * 0.5 + rng.uniform(-w * 0.34, w * 0.34)
        bh = h * rng.uniform(0.45, 0.92)
        bend = rng.uniform(-w * 0.28, w * 0.28)
        bw = rng.uniform(6.0, 12.0)
        pts_l = []
        pts_r = []
        segs = 10
        base_c = rng.choice([(42, 74, 28), (52, 88, 32), (62, 98, 34)])
        tip_c = rng.choice([(112, 146, 54), (138, 164, 66), (166, 174, 88)])
        for s in range(segs + 1):
            u = s / segs
            x = bx + bend * (u * u)
            y = h - u * bh
            hw = bw * (1.0 - u) ** 0.78
            pts_l.append((x - hw, y))
            pts_r.append((x + hw, y))
        col = lerp_rgb(base_c, tip_c, rng.uniform(0.3, 0.8))
        draw.polygon(pts_l + list(reversed(pts_r)), fill=(*col, 255))
        # Subtle feathery seed plume on a few tallest reeds
        if bh > h * 0.78 and i % 3 == 0:
            tx, ty = bx + bend, h - bh
            for p in range(10):
                pu = p / 10.0
                px0 = tx - bend * pu * 0.16
                py0 = ty + pu * 46
                draw.ellipse([px0 - 6, py0 - 4, px0 + 6, py0 + 4], fill=(222, 214, 186, 225))

    img.save(os.path.join(OUT_DIR, filename))
    print(f"Saved {filename}")


def make_bark_tex(filename="bark.png", size=256):
    """Seamless tropical tree bark texture with soft vertical furrows & subtle moss."""
    img = Image.new("RGB", (size, size), (72, 54, 38))
    px = img.load()
    two_pi_inv = math.tau / size
    sin = math.sin
    rng = random.Random(909)
    for y in range(size):
        vy = y * two_pi_inv
        for x in range(size):
            ux = x * two_pi_inv
            furrow = (
                sin(ux * 10.0 + sin(vy * 3.0) * 1.1) * 0.5
                + sin(ux * 22.0 - sin(vy * 5.0) * 0.7) * 0.3
                + sin(vy * 4.0 + ux * 2.0) * 0.2
            )
            t = max(0.0, min(1.0, 0.5 + furrow * 0.55))
            c = lerp_rgb((46, 34, 24), (104, 80, 56), t)
            moss = max(0.0, sin(ux * 3.0 + vy * 2.0 + 1.4)) ** 3.0 * 0.32
            c = lerp_rgb(c, (62, 82, 38), moss)
            n = rng.uniform(-4, 4)
            px[x, y] = (clamp(c[0] + n), clamp(c[1] + n), clamp(c[2] + n))
    img = img.filter(ImageFilter.SMOOTH)
    img.save(os.path.join(OUT_DIR, filename))
    print(f"Saved {filename}")


def make_hut_textures():
    """Seamless warm mud-plaster wall and weathered corrugated tin roof textures."""
    size = 256
    two_pi_inv = math.tau / size
    sin = math.sin
    rng = random.Random(1111)

    # Mud wall
    wimg = Image.new("RGB", (size, size), (146, 120, 88))
    wpx = wimg.load()
    for y in range(size):
        vy = y * two_pi_inv
        for x in range(size):
            ux = x * two_pi_inv
            m = 0.5 + 0.3 * sin(ux * 2.0 + vy * 1.0) + 0.2 * sin(ux * 7.0 - vy * 3.0)
            damp = max(0.0, (y / float(size) - 0.65) / 0.35) * 0.38
            c = lerp_rgb((118, 94, 68), (176, 148, 110), m)
            c = lerp_rgb(c, (78, 62, 44), damp)
            # Subtle horizontal bamboo slat hint
            slat = 0.96 + 0.04 * sin(vy * 24.0)
            n = rng.uniform(-3, 3)
            wpx[x, y] = (clamp(c[0] * slat + n), clamp(c[1] * slat + n), clamp(c[2] * slat + n))
    wimg.save(os.path.join(OUT_DIR, "hut_mud_wall.png"))
    print("Saved hut_mud_wall.png")

    # Corrugated tin roof
    rimg = Image.new("RGB", (size, size), (112, 122, 126))
    rpx = rimg.load()
    for y in range(size):
        vy = y * two_pi_inv
        for x in range(size):
            ux = x * two_pi_inv
            corr = 0.5 + 0.5 * sin(ux * 28.0)
            rust = max(0.0, sin(ux * 3.0 + vy * 2.0) * sin(vy * 4.0 - ux * 1.5)) ** 1.4
            c = lerp_rgb((76, 86, 92), (144, 154, 158), corr)
            c = lerp_rgb(c, (124, 80, 52), rust * 0.42)
            # Sheet overlap seam
            seam = 0.72 if (y % 85) < 3 else 1.0
            rpx[x, y] = (clamp(c[0] * seam), clamp(c[1] * seam), clamp(c[2] * seam))
    rimg.save(os.path.join(OUT_DIR, "hut_tin_roof.png"))
    print("Saved hut_tin_roof.png")


def make_tree_impostor_tex(filename="tree_impostor.png", size=512):
    """Whole tropical mango/rain-tree alpha impostor card for distant background groves."""
    img = Image.new("RGBA", (size, size), (0, 0, 0, 0))
    draw = ImageDraw.Draw(img)
    rng = random.Random(1404)

    # Trunk & forked limbs
    cx = size * 0.50
    trunk_col = (68, 52, 36, 255)
    trunk_dark = (46, 34, 24, 255)
    draw.polygon([
        (cx - 28, size - 6),
        (cx + 28, size - 6),
        (cx + 12, size * 0.44),
        (cx - 12, size * 0.44),
    ], fill=trunk_col)
    draw.polygon([
        (cx - 28, size - 6),
        (cx - 4, size - 6),
        (cx - 4, size * 0.44),
        (cx - 12, size * 0.44),
    ], fill=trunk_dark)
    limbs = [
        ((cx, size * 0.56), (cx - 108, size * 0.36), 16),
        ((cx, size * 0.54), (cx + 114, size * 0.34), 16),
        ((cx, size * 0.48), (cx - 44, size * 0.24), 12),
        ((cx, size * 0.46), (cx + 54, size * 0.23), 12),
    ]
    for p0, p1, w in limbs:
        draw.line([p0, p1], fill=trunk_col, width=w)

    # Layered painterly leaf canopy clusters (dark interior/under -> mid -> sunlit crown tips)
    centers = [
        (cx, size * 0.28, 128),
        (cx - 108, size * 0.34, 96),
        (cx + 110, size * 0.32, 98),
        (cx - 56, size * 0.19, 86),
        (cx + 62, size * 0.20, 88),
        (cx - 148, size * 0.40, 72),
        (cx + 148, size * 0.38, 72),
    ]
    passes = [
        (30, [(28, 56, 22, 255), (36, 68, 25, 255)], (48, 86, 32, 180), 42, 62, 0.06),
        (34, [(46, 90, 28, 255), (60, 108, 34, 255)], (86, 134, 44, 190), 34, 52, 0.0),
        (24, [(82, 130, 40, 255), (104, 152, 46, 255), (124, 168, 56, 255)], (146, 186, 70, 200), 26, 42, -0.08),
    ]
    for ccx, ccy, rad in centers:
        for count, colors, vein, l_min, l_max, y_bias in passes:
            for _ in range(count):
                ang = rng.uniform(0, math.tau)
                r = rng.uniform(0.0, rad)
                lx = max(18, min(size - 18, ccx + math.cos(ang) * r * 1.12))
                ly = max(18, min(size * 0.56, ccy + math.sin(ang) * r * 0.72 + y_bias * rad))
                llen = rng.uniform(l_min, l_max)
                lw = llen * rng.uniform(0.38, 0.56)
                _draw_leaf(draw, lx, ly, llen, lw, ang + rng.uniform(-0.8, 0.8), rng.choice(colors), vein)

    img.save(os.path.join(OUT_DIR, filename))
    print(f"Saved {filename}")


def make_palm_impostor_tex(filename="palm_impostor.png", size=512):
    """Graceful coconut palm silhouette impostor card for distant horizon layers."""
    img = Image.new("RGBA", (size, size), (0, 0, 0, 0))
    draw = ImageDraw.Draw(img)
    rng = random.Random(1505)

    # Gently curved slender ringed trunk
    pts_l = []
    pts_r = []
    steps = 18
    for i in range(steps + 1):
        t = i / float(steps)
        x = size * 0.44 + math.sin(t * math.pi * 0.68) * 58.0
        y = (size - 4) - t * (size * 0.72)
        hw = 15.0 * (1.0 - 0.55 * t)
        pts_l.append((x - hw, y))
        pts_r.append((x + hw, y))
    draw.polygon(pts_l + list(reversed(pts_r)), fill=(74, 58, 42, 255))

    crown_x = (pts_l[-1][0] + pts_r[-1][0]) * 0.5
    crown_y = pts_l[-1][1]
    # 10 arched feathery fronds radiating from crown
    frond_defs = [
        (-2.85, 165, 58), (-2.38, 178, 72), (-1.92, 162, 52),
        (-1.42, 148, 38), (-0.98, 164, 56), (-0.48, 175, 74),
        (-0.10, 162, 68), (0.34, 138, 86), (2.78, 144, 88), (2.28, 128, 76),
    ]
    for ang, flen, droop in frond_defs:
        dx = math.cos(ang)
        dy = math.sin(ang)
        prev = (crown_x, crown_y)
        for s in range(1, 22):
            u = s / 21.0
            px = crown_x + dx * flen * u
            py = crown_y + dy * flen * u + droop * u * u
            draw.line([prev, (px, py)], fill=(62, 96, 36, 255), width=max(2, int(6 * (1.0 - u))))
            prev = (px, py)
            env = math.sin(min(1.0, u) * math.pi) ** 0.72
            leaf_len = (24 + 44 * env) * (0.85 + 0.3 * rng.random())
            for side in (-1.0, 1.0):
                la = ang + side * 0.85 + (0.35 if u > 0.5 else 0.0) * side
                # Gravity pulls leaflets slightly downward
                tx = px + math.cos(la) * leaf_len * 0.65
                ty = py + math.sin(la) * leaf_len * 0.65 + leaf_len * 0.42
                col = lerp_rgb((34, 72, 26), (98, 146, 48), max(0.0, min(1.0, u * 0.7 + (0.25 if dy < 0 else 0.0))))
                draw.polygon([
                    (px - 5, py), (px + 5, py), (tx, ty)
                ], fill=(*col, 255))

    img.save(os.path.join(OUT_DIR, filename))
    print(f"Saved {filename}")


def main():
    make_caustics_tex("caustics_a.png", size=256, seed=11)
    make_caustics_tex("caustics_b.png", size=256, seed=29)
    make_mud_sand_tex("mud_sand.png", size=256)
    make_duckweed_tex("duckweed.png", size=256)
    make_foliage_cluster_tex("foliage_cluster.png", size=512)
    make_palm_frond_tex("palm_frond.png", w=512, h=256)
    make_bamboo_spray_tex("bamboo_spray.png", size=512)
    make_reed_blade_tex("reed_blade.png", w=256, h=512)
    make_bark_tex("bark.png", size=256)
    make_hut_textures()
    make_tree_impostor_tex("tree_impostor.png", size=512)
    make_palm_impostor_tex("palm_impostor.png", size=512)
    print("All environment textures generated cleanly!")


if __name__ == "__main__":
    main()
