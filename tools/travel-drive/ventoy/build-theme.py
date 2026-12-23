#!/usr/bin/env python3
"""Build the Ventoy theme and ventoy.json: one matched set of images and fonts per resolution.

Needs Pillow, google-chrome-stable, grub-mkfont, rsvg-convert, JetBrains Mono, and fetch-images.sh run once (Inter).
The menu title is $VAULT (default Vault). Output: out/ventoy/, copied to the drive as /ventoy.
Usage: build-theme.py [WIDTHxHEIGHT ...]
"""
import json, os, re, shutil, struct, subprocess, sys, tempfile
from concurrent.futures import ThreadPoolExecutor
from pathlib import Path
from PIL import Image, ImageDraw

HERE = Path(__file__).resolve().parent
OUT = HERE / "out" / "ventoy"
FONTS = HERE.parent / "downloads" / "inter" / "extras" / "ttf"
TITLE = os.environ.get("VAULT", "Vault")
MONO = Path("/usr/share/fonts/TTF/JetBrainsMonoNL-Medium.ttf")
RES = ["5120x2880", "5120x1440", "3840x2400", "3840x2160", "3840x1600", "3456x2234", "3072x1920", "3000x2000", "2880x1920", "2880x1800",
       "2256x1504", "1920x1280", "3440x1440", "2560x1600", "2560x1440", "2560x1080", "1920x1200", "1920x1080",
       "1680x1050", "1600x900", "1440x900", "1366x768", "1360x768", "1280x1024", "1280x800", "1280x720",
       "1024x768", "800x600"]
# Lucide (ISC): install, rescue, memory. Devicon (MIT): windows. Simple Icons (CC0): cachyos.
ICONS = sorted((HERE / "icons").glob("*.svg"))


def recolour(svg, color="#dbe8ff"):
    if "currentColor" in svg:
        return svg.replace("currentColor", color).replace('stroke-width="2"', 'stroke-width="1.75"')
    svg = re.sub(r'\sfill="[^"]*"', "", svg)
    # Solid logos fill their whole box: inset them so they match the line icons' visual size.
    size = float(re.search(r'viewBox="0 0 (\S+)', svg)[1])
    pad = size * 0.09
    svg = re.sub(r'viewBox="[^"]*"', f'viewBox="{-pad} {-pad} {size + 2 * pad} {size + 2 * pad}"', svg)
    return svg.replace("<svg", f'<svg fill="{color}"', 1)


def geometry(w, h):
    s = min(w / 1920, h / 1080)
    px = lambda v, lo=0: max(lo, round(v * s))
    g = dict(w=w, h=h, s=s, icon=px(36, 20), r=px(16, 8), gap=px(8, 3), font=px(26, 15), small=px(18, 13))
    g["pill"] = g["icon"] + 2 * g["r"]
    g["pad"] = px(26, 12)
    g["pw"] = min(px(1040, 620), w - 2 * px(60, 20))
    g["ip"] = px(6, 2)
    g["list"] = 5 * g["pill"] + 4 * g["gap"] + 2 * g["ip"]
    g["tipf"] = px(21, 14)
    g["tiplh"] = round(g["tipf"] * 1.5)
    g["tip"] = 2 * g["tiplh"] + px(26, 12)
    g["ph"] = g["list"] + g["tip"] + 2 * g["pad"]
    g["px"] = (w - g["pw"]) // 2
    g["py"] = round((h - g["ph"]) * 0.56)
    g["pr"] = px(34, 16)
    g["title"], g["sub"] = px(60, 32), px(25, 15)
    return g


def background(g, path):
    html = f"""<!doctype html><meta charset=utf-8><style>
@font-face{{font-family:D;src:url('file://{FONTS}/InterDisplay-SemiBold.ttf')}}
@font-face{{font-family:T;src:url('file://{FONTS}/Inter-Regular.ttf')}}
*{{margin:0;box-sizing:border-box}}html,body{{width:{g['w']}px;height:{g['h']}px;overflow:hidden;background:#040a1c}}
.b{{position:absolute;inset:0;background:
 radial-gradient(52% 62% at 16% 10%,#123383 0,#12338300 100%),
 radial-gradient(46% 60% at 88% 92%,#0e3f9c 0,#0e3f9c00 100%),
 radial-gradient(40% 46% at 78% 8%,#0d2a72 0,#0d2a7200 100%),
 linear-gradient(160deg,#071434,#040a1c 60%,#061231)}}
.o{{position:absolute;border-radius:50%}}
.o1{{width:{g['pw']*.36}px;height:{g['pw']*.36}px;left:{g['px']-g['pw']*.15}px;top:{g['py']+g['ph']*.34}px;background:linear-gradient(145deg,#2b62d6,#0b2670)}}
.o2{{width:{g['pw']*.27}px;height:{g['pw']*.27}px;left:{g['px']+g['pw']*.86}px;top:{g['py']-g['ph']*.2}px;background:linear-gradient(200deg,#3c78ea,#0f3190)}}
.p{{position:absolute;left:{g['px']}px;top:{g['py']}px;width:{g['pw']}px;height:{g['ph']}px;border-radius:{g['pr']}px;
 background:linear-gradient(165deg,#1a3a8466,#0a1a42a6 45%,#0c215599);backdrop-filter:blur({44*g['s']}px) saturate(1.35);
 box-shadow:0 {30*g['s']}px {80*g['s']}px #01040f99,inset 0 {max(1,1.5*g['s'])}px 0 #d5e5ff66,inset 0 0 0 {max(1,g['s'])}px #9cc0ff33,inset 0 {-24*g['s']}px {60*g['s']}px #3c7dff1f}}
.t{{position:absolute;left:{g['px']+g['pad']}px;bottom:{g['h']-g['py']+26*g['s']}px;color:#f4f8ff}}
h1{{font:{g['title']}px/1.05 D;letter-spacing:-.022em;margin-left:-.03em}}p{{font:{g['sub']}px/1.4 T;color:#b9cdf7;margin-top:{8*g['s']}px}}
.l{{position:absolute;left:{g['px']+g['pad']}px;width:{g['pw']-2*g['pad']}px;top:{g['py']+g['pad']+g['list']+round(8*g['s'])}px;height:{max(1,round(g['s']))}px;background:#a9c8ff3d}}
</style><div class=b></div><div class="o o1"></div><div class="o o2"></div><div class=p></div><div class=l></div>
<div class=t><h1>{TITLE}</h1><p>Choose what to start</p></div>"""
    with tempfile.TemporaryDirectory() as t:
        (Path(t) / "i.html").write_text(html)
        subprocess.run(["google-chrome-stable", "--headless=new", "--disable-gpu", "--hide-scrollbars", "--no-first-run",
                        "--force-device-scale-factor=1", "--allow-file-access-from-files", f"--user-data-dir={t}/p",
                        f"--window-size={g['w']},{g['h']}", f"--screenshot={t}/o.png", f"file://{t}/i.html"],
                       check=True, capture_output=True, timeout=60)
        im = Image.open(f"{t}/o.png").convert("RGB")
        assert im.size == (g["w"], g["h"]), im.size
        im.save(path, optimize=True)


def glass(w, h, r, top, bottom, edge, k=4):
    """Rounded glass shape: vertical gradient, lighter rim."""
    grad = Image.new("RGBA", (1, h))
    for y in range(h):
        f = y / max(1, h - 1)
        grad.putpixel((0, y), tuple(round(a + (b - a) * f) for a, b in zip(top, bottom)))
    mask = Image.new("L", (w * k, h * k))
    ImageDraw.Draw(mask).rounded_rectangle((0, 0, w * k - 1, h * k - 1), r * k, fill=255)
    rim = Image.new("L", (w * k, h * k))
    ImageDraw.Draw(rim).rounded_rectangle((0, 0, w * k - 1, h * k - 1), r * k, outline=255, width=max(k, r * k // 10))
    mask, rim = (m.resize((w, h), Image.LANCZOS) for m in (mask, rim))
    body = grad.resize((w, h))
    out = Image.new("RGBA", (w, h))
    bp, mp, rp, op = body.load(), mask.load(), rim.load(), out.load()
    for y in range(h):
        for x in range(w):
            q = rp[x, y] / 255 * (1 - .55 * y / h)
            c = bp[x, y]
            a = c[3] + (edge[3] - c[3]) * q
            op[x, y] = tuple(round(c[i] + (edge[i] - c[i]) * q) for i in range(3)) + (round(a * mp[x, y] / 255),)
    return out


def slices(im, r, prefix, d):
    w, h = im.size
    for n, box in dict(nw=(0, 0, r, r), n=(r, 0, w - r, r), ne=(w - r, 0, w, r), w=(0, r, r, h - r), c=(r, r, w - r, h - r),
                       e=(w - r, r, w, h - r), sw=(0, h - r, r, h), s=(r, h - r, w - r, h), se=(w - r, h - r, w, h)).items():
        im.crop(box).save(d / f"{prefix}_{n}.png")


def pill(im, r, d):
    w, h = im.size
    for n, b in dict(w=(0, 0, r, h), c=(r, 0, w - r, h), e=(w - r, 0, w, h)).items():
        im.crop(b).save(d / f"select_{n}.png")


def font(src, size, dst):
    subprocess.run(["grub-mkfont", "-s", str(size), "-r", "0x20-0x17f,0x2010-0x2027,0x2190-0x2193,0x2500-0x259f", "-o", dst, src], check=True, capture_output=True)
    b = dst.read_bytes()
    i = b.index(b"NAME") + 4
    n = struct.unpack(">I", b[i:i + 4])[0]
    return b[i + 4:i + 4 + n].rstrip(b"\0").decode()


def build(res):
    w, h = map(int, res.split("x"))
    g = geometry(w, h)
    d = OUT / "themes" / f"travel_{res}"
    (d / "icons").mkdir(parents=True)
    background(g, d / "background.png")
    # Ventoy always draws its own small copy of the tip and ignores alpha: match the corner it lands in.
    corner = Image.open(d / "background.png").crop((0, h - 32, 470, h)).resize((1, 1), Image.BOX).getpixel((0, 0))
    hide = "#%02x%02x%02x" % corner
    r = g["r"]
    pill(glass(2 * r + 8, g["pill"], r, (96, 158, 255, 150), (32, 92, 235, 175), (214, 231, 255, 235)), r, d)
    slices(glass(80, 80, 20, (9, 22, 58, 245), (5, 12, 34, 245), (120, 165, 255, 200)), 20, "terminal", d)
    sw = max(4, round(8 * g["s"]))
    bar = Image.new("RGBA", (sw, 12), (130, 175, 255, 190))
    for n, b in dict(n=(0, 0, sw, 2), c=(0, 2, sw, 10), s=(0, 10, sw, 12)).items():
        bar.crop(b).save(d / f"slider_{n}.png")
    for f in ICONS:
        subprocess.run(["rsvg-convert", "-w", str(g["icon"]), "-h", str(g["icon"]), "-o", d / "icons" / f"{f.stem}.png"],
                       input=recolour(f.read_text()).encode(), check=True)
    main = font(FONTS / "Inter-Medium.ttf", g["font"], d / "main.pf2")
    small = font(FONTS / "Inter-Medium.ttf", g["small"], d / "small.pf2")
    tipf = font(FONTS / "Inter-Medium.ttf", g["tipf"], d / "tip.pf2")
    mono = font(MONO, g["small"], d / "mono.pf2")
    lh = round(g["small"] * 1.6)
    tips = "".join(f"""+ label {{
  id = "VTOY_MENU_TIP_{n}"
  left = {g['px'] + g['pad'] + r}
  top = {g['py'] + g['pad'] + g['list'] + g['tip'] - (3 - n) * g['tiplh']}
  width = {g['pw'] - 2 * g['pad'] - 2 * r}
  height = {g['tiplh']}
  font = "{tipf}"
  color = "{c}"
  text = " "
}}
""" for n, c in ((1, "#d3e1ff"), (2, "#ffd58a")))
    foot = g["py"] + g["ph"] + round(26 * g["s"])
    def label(text, top, color, align="center"):
        return f'+ label {{\n  left = {g["px"] + g["pad"]}\n  top = {top}\n  width = {g["pw"] - 2 * g["pad"]}\n  height = {lh}\n  align = "{align}"\n  font = "{small}"\n  color = "{color}"\n  text = "{text}"\n}}\n'
    status = foot + lh + round(44 * g["s"])
    (d / "theme.txt").write_text(f"""# Travel drive theme for {res}. Generated by build-theme.py.
title-text: ""
desktop-image: "background.png"
desktop-color: "#040a1c"
menu-tip-left: "0"
menu-tip-top: "200%"
menu-tip-color: "{hide}"
terminal-font: "{mono}"
terminal-box: "terminal_*.png"
terminal-left: "8%"
terminal-top: "8%"
terminal-width: "84%"
terminal-height: "84%"

+ boot_menu {{
  left = {g['px'] + g['pad'] - g['ip']}
  top = {g['py'] + g['pad'] - g['ip']}
  width = {g['pw'] - 2 * g['pad'] + 2 * g['ip']}
  height = {g['list']}
  item_font = "{main}"
  item_color = "#dbe6ff"
  selected_item_font = "{main}"
  selected_item_color = "#ffffff"
  item_height = {g['pill']}
  item_padding = {g['ip']}
  item_spacing = {g['gap']}
  icon_width = {g['icon']}
  icon_height = {g['icon']}
  item_icon_space = {round(18 * g['s'])}
  selected_item_pixmap_style = "select_*.png"
  scrollbar = true
  scrollbar_width = {sw}
  scrollbar_thumb = "slider_*.png"
}}

""" + label("@VTOY_HOTKEY_TIP@", foot, "#b4c9f5", "left") + tips
        + label("@VTOY_MEM_DISK@", status, "#ffd27a") + label("@VTOY_ISO_RAW@", status, "#ffd27a")
        + label("@VTOY_GRUB2_MODE@", status, "#ffd27a", "left") + label("@VTOY_WIMBOOT_MODE@", status, "#ffd27a", "right")
        + label("@VTOY_ISO_UEFI_DRV@", status, "#ffd27a", "right"))
    return res, g, [f"/ventoy/themes/travel_{res}/{f}.pf2" for f in ("main", "small", "tip", "mono")]


if __name__ == "__main__":
    want = sys.argv[1:] or RES
    shutil.rmtree(HERE / "out", ignore_errors=True)
    with ThreadPoolExecutor(6) as ex:
        built = list(ex.map(build, want))
    I, X = "/Boot/Install", "/Boot/Diagnose"
    P7 = "Never choose the 1 TB Samsung PSSD P7. That is this drive."
    images = [(f"{I}/1-Windows11.iso", "Install Windows 11", "windows", "Erases the disk or partition you choose in setup.", P7),
              (f"{I}/2-CachyOS.iso", "Install CachyOS Linux", "cachyos", "Needs internet. Erases the disk you choose in setup.", P7),
              (f"{X}/3-SystemRescue.iso", "Diagnose and rescue a PC", "rescue", "Disk health, file recovery and hardware checks.", ""),
              (f"{X}/4-Memtest86.iso", "Test the memory", "memory", "One full pass can take an hour or more. Press Esc to stop.", "")]
    cfg = {
        "control": [{"VTOY_DEFAULT_SEARCH_ROOT": "/Boot"}, {"VTOY_FILT_DOT_UNDERSCORE_FILE": "1"}, {"VTOY_MENU_LANGUAGE": "en_US"}],
        "theme": {"file": [f"/ventoy/themes/travel_{r}/theme.txt" for r, _, _ in built], "default_file": 0, "resolution_fit": 1,
                  "gfxmode": "max", "ventoy_left": "2%", "ventoy_top": "91%", "ventoy_color": "#6f8fd0",
                  "fonts": [f for _, _, fs in built for f in fs]},
        "menu_alias": [{"image": i, "alias": a} for i, a, *_ in images],
        "menu_class": [{"key": Path(i).stem, "class": c} for i, _, c, *_ in images] + [{"parent": I, "class": "install"}],
        "menu_tip": {"left": "0", "top": "200%", "color": "#040a1c", "tips": [{"image": i, "tip1": a, "tip2": b or " "} for i, _, _, a, b in images]},
    }
    (OUT / "ventoy.json").write_text(json.dumps(cfg, indent=2) + "\n")
    print("built", len(built), "themes")
