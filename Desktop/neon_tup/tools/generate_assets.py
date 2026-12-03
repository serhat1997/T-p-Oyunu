#!/usr/bin/env python3
"""
Neon Tüp - ses ve ikon üretici.

Çalıştırma:   python tools/generate_assets.py
Gerekenler:   pip install numpy pillow

Üretilenler:
  assets/audio/*.wav            -> oyun içi ses efektleri ve arka plan müziği
  tools/android_res/            -> Android başlatıcı ikonları (build_apk.py bunları kopyalar)
  store/icon_512.png            -> Play Store uygulama ikonu (512x512)
  store/feature_graphic.png     -> Play Store öne çıkan görsel (1024x500)
"""
import math
import os
import random
import wave

import numpy as np

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
AUDIO_DIR = os.path.join(ROOT, "assets", "audio")
SR = 22050


# ----------------------------------------------------------------------
# SES
# ----------------------------------------------------------------------
def save_wav(name, data, peak=0.85):
    data = np.asarray(data, dtype=np.float64)
    m = np.max(np.abs(data)) or 1.0
    data = data / m * peak
    pcm = (data * 32767).astype(np.int16)
    os.makedirs(AUDIO_DIR, exist_ok=True)
    with wave.open(os.path.join(AUDIO_DIR, name + ".wav"), "wb") as w:
        w.setnchannels(1)
        w.setsampwidth(2)
        w.setframerate(SR)
        w.writeframes(pcm.tobytes())


def t_axis(sec):
    return np.arange(int(SR * sec)) / SR


def env_decay(t, rate):
    return np.exp(-t * rate)


def tone(freq, sec, rate=8.0, harmonics=(1.0,), attack=0.003):
    t = t_axis(sec)
    y = np.zeros_like(t)
    for i, a in enumerate(harmonics, start=1):
        y += a * np.sin(2 * np.pi * freq * i * t)
    e = env_decay(t, rate) * np.minimum(1.0, t / attack)
    return y * e


def place(buf, sig, start_sec, gain=1.0):
    s = int(start_sec * SR)
    e = min(len(buf), s + len(sig))
    if s < len(buf):
        buf[s:e] += sig[: e - s] * gain


def make_tap():
    t = t_axis(0.06)
    y = np.sin(2 * np.pi * 760 * t) * env_decay(t, 60)
    save_wav("tap", y, 0.6)


def make_click():
    t = t_axis(0.05)
    f = 1500 - 900 * t / 0.05
    y = np.sin(2 * np.pi * np.cumsum(f) / SR) * env_decay(t, 70)
    save_wav("click", y, 0.55)


def make_select():
    t = t_axis(0.13)
    f = 520 + 520 * (t / 0.13)
    y = np.sin(2 * np.pi * np.cumsum(f) / SR) * env_decay(t, 18) * np.minimum(1, t / 0.004)
    save_wav("select", y, 0.7)


def make_pour():
    rnd = random.Random(5)
    n = 0.75
    buf = np.zeros(int(SR * n))
    t = t_axis(n)
    # yumuşak su gürültüsü
    noise = np.random.default_rng(3).normal(0, 1, len(t))
    k = 40
    noise = np.convolve(noise, np.ones(k) / k, mode="same")
    shape = np.sin(np.pi * np.clip(t / n, 0, 1)) ** 0.7
    buf += noise * shape * 0.5
    # "glug" kabarcıkları
    for _ in range(26):
        st = rnd.uniform(0.02, n - 0.12)
        f0 = rnd.uniform(280, 700)
        d = rnd.uniform(0.04, 0.08)
        tt = t_axis(d)
        f = f0 * (1 + 1.4 * tt / d)
        b = np.sin(2 * np.pi * np.cumsum(f) / SR) * np.exp(-tt * 45) * np.minimum(1, tt / 0.003)
        place(buf, b, st, rnd.uniform(0.25, 0.6) * (0.6 + 0.4 * math.sin(math.pi * st / n)))
    save_wav("pour", buf, 0.8)


def make_complete():
    buf = np.zeros(int(SR * 0.9))
    h = (1.0, 0.45, 0.2, 0.1)
    place(buf, tone(880, 0.8, 5.5, h), 0.0, 0.9)
    place(buf, tone(1318.5, 0.8, 5.0, h), 0.09, 0.8)
    place(buf, tone(1760, 0.7, 6.0, h), 0.18, 0.6)
    save_wav("complete", buf, 0.8)


def make_win():
    buf = np.zeros(int(SR * 1.9))
    h = (1.0, 0.5, 0.25, 0.12)
    notes = [(523.25, 0.00), (659.25, 0.12), (783.99, 0.24), (1046.5, 0.36), (1318.5, 0.52), (1567.98, 0.68)]
    for f, st in notes:
        place(buf, tone(f, 1.0, 3.6, h), st, 0.7)
    # parlak final akoru
    for f in (523.25, 659.25, 783.99, 1046.5):
        place(buf, tone(f, 1.1, 2.6, h), 0.86, 0.55)
    save_wav("win", buf, 0.85)


def make_error():
    t = t_axis(0.22)
    y = np.sign(np.sin(2 * np.pi * 150 * t)) * 0.5 + np.sin(2 * np.pi * 110 * t) * 0.5
    y *= env_decay(t, 14) * np.minimum(1, t / 0.004)
    # basit alçak geçiren
    y = np.convolve(y, np.ones(6) / 6, mode="same")
    save_wav("error", y, 0.6)


def make_coin():
    buf = np.zeros(int(SR * 0.45))
    h = (1.0, 0.6, 0.3)
    place(buf, tone(1318.5, 0.25, 14, h), 0.0, 0.8)
    place(buf, tone(1760.0, 0.4, 9, h), 0.075, 1.0)
    save_wav("coin", buf, 0.8)


def make_star():
    t = t_axis(0.4)
    f = 880 + 900 * np.minimum(1, t / 0.12)
    y = np.sin(2 * np.pi * np.cumsum(f) / SR) + 0.35 * np.sin(2 * np.pi * np.cumsum(f * 2) / SR)
    y *= env_decay(t, 8) * np.minimum(1, t / 0.004)
    save_wav("star", y, 0.75)


def make_spin():
    dur = 4.3
    buf = np.zeros(int(SR * dur))
    n = 56
    for k in range(1, n + 1):
        x = 1 - (1 - k / n) ** (1 / 3)  # easeOutCubic'in tersi
        st = x * (dur - 0.05)
        tt = t_axis(0.03)
        tick = np.sin(2 * np.pi * (1100 + 15 * (k % 3)) * tt) * np.exp(-tt * 120)
        place(buf, tick, st, 0.35 + 0.65 * (1 - k / n))
    save_wav("spin", buf, 0.6)


def make_music():
    """16 sn, kesintisiz döngü yapan sakin 'lo-fi' pad + arpej."""
    dur = 16.0
    n = int(SR * dur)
    buf = np.zeros(n)
    t = np.arange(n) / SR
    chords = [
        (220.00, 261.63, 329.63, 440.00),   # Am
        (174.61, 220.00, 261.63, 349.23),   # F
        (261.63, 329.63, 392.00, 523.25),   # C
        (196.00, 246.94, 293.66, 392.00),   # G
    ]
    for ci, chord in enumerate(chords):
        s0 = ci * 4.0
        for f in chord:
            # tam döngüye oturması için frekansı 1/16 Hz ızgarasına yuvarla
            f = round(f * dur) / dur
            seg = np.sin(2 * np.pi * f * t) * 0.5 + np.sin(2 * np.pi * f * 2.0 * t) * 0.12
            w = np.zeros(n)
            # 4 sn'lik yumuşak zarf (dairesel)
            phase = (t - s0) % dur
            e = np.where(phase < 4.6, np.sin(np.pi * np.clip(phase / 4.6, 0, 1)) ** 2, 0.0)
            buf += seg * e * 0.16
    # arpej notaları (dairesel yerleşim)
    pat = [0, 2, 1, 3, 2, 3, 1, 2]
    for ci, chord in enumerate(chords):
        for i, idx in enumerate(pat):
            st = ci * 4.0 + i * 0.5
            f = chord[idx] * 2
            tt = t_axis(1.3)
            note = (np.sin(2 * np.pi * f * tt) + 0.3 * np.sin(2 * np.pi * 2 * f * tt)) * np.exp(-tt * 3.2) * np.minimum(1, tt / 0.01)
            s = int(st * SR)
            idxs = (np.arange(len(note)) + s) % n
            buf[idxs] += note * 0.11
    save_wav("music", buf, 0.55)


# ----------------------------------------------------------------------
# İKONLAR
# ----------------------------------------------------------------------
def make_icons():
    from PIL import Image, ImageDraw, ImageFilter, ImageFont

    S = 1024

    def gradient_bg(size, c1, c2, c3):
        img = Image.new("RGB", (size, size))
        px = img.load()
        for y in range(size):
            for x in range(size):
                d = (x * 0.35 + y * 0.65) / size
                if d < 0.5:
                    k = d / 0.5
                    c = tuple(int(c1[i] + (c2[i] - c1[i]) * k) for i in range(3))
                else:
                    k = (d - 0.5) / 0.5
                    c = tuple(int(c2[i] + (c3[i] - c2[i]) * k) for i in range(3))
                px[x, y] = c
        return img

    def draw_tubes(size, with_bg=True, scale=1.0):
        """Üç tüplü ikon sanatı. scale<1 adaptive ikon güvenli alanı içindir."""
        if with_bg:
            base = gradient_bg(size, (22, 12, 70), (60, 24, 130), (170, 30, 130)).convert("RGBA")
        else:
            base = Image.new("RGBA", (size, size), (0, 0, 0, 0))
        layer = Image.new("RGBA", (size, size), (0, 0, 0, 0))
        d = ImageDraw.Draw(layer)
        cols = [
            [(255, 59, 92), (255, 230, 0), (0, 184, 255), (155, 92, 255)],
            [(0, 230, 118), (255, 159, 28), (224, 64, 251), (0, 217, 192)],
            [(61, 90, 254), (255, 111, 181), (166, 255, 0), (255, 59, 92)],
        ]
        tw = size * 0.20 * scale
        th = size * 0.58 * scale
        gap = size * 0.055 * scale
        total = 3 * tw + 2 * gap
        x0 = (size - total) / 2
        y0 = (size - th) / 2 + size * 0.02
        glow = Image.new("RGBA", (size, size), (0, 0, 0, 0))
        gd = ImageDraw.Draw(glow)
        for i in range(3):
            x = x0 + i * (tw + gap)
            yo = (-0.035 if i == 1 else 0.02) * size * scale
            top = y0 + yo
            r = tw / 2
            seg_h = (th - tw * 0.55) / 4
            # sıvı katmanları
            for k, c in enumerate(cols[i]):
                yb = top + th - tw * 0.1 - k * seg_h
                ya = yb - seg_h
                if k == 0:
                    d.rounded_rectangle([x + 10, ya, x + tw - 10, yb], radius=int(r * 0.9), fill=c + (255,))
                    d.rectangle([x + 10, ya, x + tw - 10, yb - r], fill=c + (255,))
                else:
                    d.rectangle([x + 10, ya, x + tw - 10, yb], fill=c + (255,))
                gd.rectangle([x + 10, ya, x + tw - 10, yb], fill=c + (140,))
            # cam gövde
            d.rounded_rectangle([x, top, x + tw, top + th], radius=int(r), outline=(255, 255, 255, 235), width=max(4, int(size * 0.011)))
            d.rounded_rectangle([x - 6, top - 10, x + tw + 6, top + 14], radius=10, outline=(255, 255, 255, 235), width=max(4, int(size * 0.011)), fill=(255, 255, 255, 60))
            d.rounded_rectangle([x + tw * 0.2, top + th * 0.12, x + tw * 0.2 + max(4, size * 0.012), top + th * 0.78], radius=6, fill=(255, 255, 255, 110))
        glow = glow.filter(ImageFilter.GaussianBlur(size * 0.04))
        base = Image.alpha_composite(base, glow)
        base = Image.alpha_composite(base, layer)
        return base

    def rounded(img, radius_ratio=0.22):
        size = img.size[0]
        mask = Image.new("L", img.size, 0)
        ImageDraw.Draw(mask).rounded_rectangle([0, 0, size, size], radius=int(size * radius_ratio), fill=255)
        out = Image.new("RGBA", img.size, (0, 0, 0, 0))
        out.paste(img, (0, 0), mask)
        return out

    full = draw_tubes(S, True, 1.0)
    fg = draw_tubes(S, False, 0.72)

    res = os.path.join(ROOT, "tools", "android_res")
    legacy = {"mdpi": 48, "hdpi": 72, "xhdpi": 96, "xxhdpi": 144, "xxxhdpi": 192}
    adaptive = {"mdpi": 108, "hdpi": 162, "xhdpi": 216, "xxhdpi": 324, "xxxhdpi": 432}
    for dens, px in legacy.items():
        p = os.path.join(res, f"mipmap-{dens}")
        os.makedirs(p, exist_ok=True)
        rounded(full).resize((px, px), Image.LANCZOS).save(os.path.join(p, "ic_launcher.png"))
    for dens, px in adaptive.items():
        p = os.path.join(res, f"mipmap-{dens}")
        os.makedirs(p, exist_ok=True)
        fg.resize((px, px), Image.LANCZOS).save(os.path.join(p, "ic_launcher_foreground.png"))

    any_dir = os.path.join(res, "mipmap-anydpi-v26")
    os.makedirs(any_dir, exist_ok=True)
    with open(os.path.join(any_dir, "ic_launcher.xml"), "w", encoding="utf-8") as f:
        f.write(
            '<?xml version="1.0" encoding="utf-8"?>\n'
            '<adaptive-icon xmlns:android="http://schemas.android.com/apk/res/android">\n'
            '    <background android:drawable="@color/ic_launcher_background"/>\n'
            '    <foreground android:drawable="@mipmap/ic_launcher_foreground"/>\n'
            "</adaptive-icon>\n"
        )
    val_dir = os.path.join(res, "values")
    os.makedirs(val_dir, exist_ok=True)
    with open(os.path.join(val_dir, "ic_launcher_background.xml"), "w", encoding="utf-8") as f:
        f.write(
            '<?xml version="1.0" encoding="utf-8"?>\n'
            "<resources>\n"
            '    <color name="ic_launcher_background">#2A1066</color>\n'
            "</resources>\n"
        )

    # Mağaza görselleri
    store = os.path.join(ROOT, "store")
    os.makedirs(store, exist_ok=True)
    rounded(full, 0.0).resize((512, 512), Image.LANCZOS).convert("RGB").save(os.path.join(store, "icon_512.png"))

    W, H = 1024, 500
    bg = gradient_bg(1024, (14, 10, 52), (52, 20, 120), (190, 30, 130)).resize((W, H))
    bg = bg.convert("RGBA")
    art = draw_tubes(460, False, 0.95)
    bg.alpha_composite(art, (W - 470, 20))
    d = ImageDraw.Draw(bg)
    font_path = "/usr/share/fonts/truetype/dejavu/DejaVuSans-Bold.ttf"
    try:
        f1 = ImageFont.truetype(font_path, 92)
        f2 = ImageFont.truetype(font_path, 29)
    except Exception:
        f1 = f2 = ImageFont.load_default()
    d.text((56, 150), "NEON TÜP", font=f1, fill=(255, 255, 255, 255))
    d.text((60, 270), "Sort the colors. Catch the flow.", font=f2, fill=(0, 229, 255, 255))
    d.text((60, 320), "Renkleri sırala, akışı yakala.", font=f2, fill=(255, 111, 181, 255))
    bg.convert("RGB").save(os.path.join(store, "feature_graphic.png"))


if __name__ == "__main__":
    os.makedirs(AUDIO_DIR, exist_ok=True)
    for fn in (make_tap, make_click, make_select, make_pour, make_complete, make_win,
               make_error, make_coin, make_star, make_spin, make_music):
        fn()
        print("ses ->", fn.__name__)
    make_icons()
    print("ikonlar ve mağaza görselleri hazır.")
