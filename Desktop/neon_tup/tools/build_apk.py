#!/usr/bin/env python3
"""
Neon Tüp - tek komutla APK üretici.

Kullanım (proje klasöründen):
    python tools/build_apk.py                 # release APK (telefona kurulabilir)
    python tools/build_apk.py --debug         # debug APK (hızlı derleme)
    python tools/build_apk.py --split         # ABI'ye göre küçük APK'lar
    python tools/build_apk.py --aab           # Play Store için .aab paketi de üret
    python tools/build_apk.py --org com.sirketim   # paket adı: com.sirketim.neon_tup

Betik şunları yapar:
  1) Flutter'ın Android klasörünü oluşturur (yoksa)  -> flutter create
  2) AndroidManifest'e internet izni + AdMob uygulama kimliği + uygulama adı ekler
  3) minSdk değerini reklam SDK'sının istediği seviyeye yükseltir
  4) Üretilen ikonları Android klasörüne kopyalar
  5) flutter pub get + flutter build apk
  6) Sonucu dist/ klasörüne kopyalar
"""
import argparse
import os
import re
import shutil
import subprocess
import sys

try:
    sys.stdout.reconfigure(encoding="utf-8", errors="replace")
    sys.stderr.reconfigure(encoding="utf-8", errors="replace")
except Exception:
    pass

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
ANDROID = os.path.join(ROOT, "android")
MIN_SDK = 24
APP_LABEL = "Neon Tüp"


def log(msg):
    print(f"\n==> {msg}", flush=True)


def fail(msg, code=1):
    print(f"\n[HATA] {msg}", file=sys.stderr, flush=True)
    sys.exit(code)


def read(path):
    with open(path, "r", encoding="utf-8") as f:
        return f.read()


def write(path, text):
    with open(path, "w", encoding="utf-8", newline="\n") as f:
        f.write(text)


def run(cmd, check=True):
    print("   $", " ".join(cmd), flush=True)
    res = subprocess.run(cmd, cwd=ROOT)
    if check and res.returncode != 0:
        fail(f"Komut başarısız oldu (kod {res.returncode}): {' '.join(cmd)}")
    return res.returncode


# ----------------------------------------------------------------------
# config.dart okuma
# ----------------------------------------------------------------------
def read_config():
    cfg = read(os.path.join(ROOT, "lib", "config.dart"))

    def grab(name):
        m = re.search(r"static const String %s = '([^']*)'" % name, cfg)
        return m.group(1) if m else ""

    use_test = re.search(r"static const bool useTestAds = (true|false)", cfg)
    version = grab("version") or "1.0.0"
    return {
        "use_test": (use_test.group(1) == "true") if use_test else True,
        "test_app_id": grab("testAppId"),
        "prod_app_id": grab("prodAppId"),
        "version": version,
    }


# ----------------------------------------------------------------------
# Yamalar (idempotent: tekrar çalıştırmak güvenlidir)
# ----------------------------------------------------------------------
def patch_manifest(text, app_id, label):
    perms = [
        "android.permission.INTERNET",
        "android.permission.ACCESS_NETWORK_STATE",
        "com.google.android.gms.permission.AD_ID",
    ]
    add = ""
    for p in perms:
        if p not in text:
            add += f'\n    <uses-permission android:name="{p}"/>'
    if add:
        text = re.sub(r"(<manifest[^>]*>)", lambda m: m.group(1) + add, text, count=1)

    # uygulama adı
    m = re.search(r"<application\b[^>]*?>", text, flags=re.S)
    if m:
        tag = m.group(0)
        if re.search(r'android:label="[^"]*"', tag):
            new_tag = re.sub(r'android:label="[^"]*"', f'android:label="{label}"', tag, count=1)
        else:
            new_tag = tag.replace("<application", f'<application android:label="{label}"', 1)
        text = text.replace(tag, new_tag, 1)

    # AdMob uygulama kimliği
    meta = (
        "\n        <meta-data\n"
        '            android:name="com.google.android.gms.ads.APPLICATION_ID"\n'
        f'            android:value="{app_id}"/>\n'
    )
    if "com.google.android.gms.ads.APPLICATION_ID" in text:
        text = re.sub(
            r'(android:name="com\.google\.android\.gms\.ads\.APPLICATION_ID"\s*android:value=")[^"]*(")',
            lambda mm: mm.group(1) + app_id + mm.group(2),
            text,
        )
    else:
        text = text.replace("</application>", meta + "    </application>", 1)
    return text


def patch_gradle(text, kts):
    """minSdk'yi en az MIN_SDK yapar (flutter.minSdkVersion daha yüksekse onu korur)."""
    if "maxOf(flutter.minSdkVersion" in text or "Math.max(flutter.minSdkVersion" in text:
        return text
    fn = "maxOf" if kts else "Math.max"
    new = re.sub(
        r"minSdk(Version)?(\s*=\s*|\s+)flutter\.minSdkVersion",
        lambda m: f"minSdk{m.group(1) or ''}{m.group(2)}{fn}(flutter.minSdkVersion, {MIN_SDK})",
        text,
    )
    # Sabit düşük bir değer yazılmışsa yükselt
    new = re.sub(
        r"minSdk(Version)?(\s*=\s*|\s+)(\d+)\b",
        lambda m: m.group(0) if int(m.group(3)) >= MIN_SDK else f"minSdk{m.group(1) or ''}{m.group(2)}{MIN_SDK}",
        new,
    )
    return new


# ----------------------------------------------------------------------
def copy_tree(src, dst):
    for base, _, files in os.walk(src):
        rel = os.path.relpath(base, src)
        target = os.path.join(dst, rel) if rel != "." else dst
        os.makedirs(target, exist_ok=True)
        for fn in files:
            shutil.copy2(os.path.join(base, fn), os.path.join(target, fn))


def main():
    ap = argparse.ArgumentParser(description="Neon Tüp APK üretici")
    ap.add_argument("--org", default="com.neontup", help="paket adı öneki (varsayılan: com.neontup)")
    ap.add_argument("--debug", action="store_true", help="debug APK üret")
    ap.add_argument("--split", action="store_true", help="ABI'ye göre ayrı APK'lar")
    ap.add_argument("--aab", action="store_true", help="Play Store için .aab de üret")
    ap.add_argument("--no-icons", action="store_true", help="özel ikonları kopyalama")
    args = ap.parse_args()

    flutter = shutil.which("flutter")
    if not flutter:
        fail("`flutter` komutu bulunamadı. Flutter'ı kurup PATH'e ekleyin: https://docs.flutter.dev/get-started/install")

    cfg = read_config()
    app_id = cfg["test_app_id"] if cfg["use_test"] else cfg["prod_app_id"]
    if not cfg["use_test"] and "0000000000000000" in app_id:
        fail("lib/config.dart içinde useTestAds=false ama prodAppId hâlâ örnek değer. Kendi AdMob kimliklerinizi yazın.")
    log(f"Reklam modu: {'TEST reklamları' if cfg['use_test'] else 'GERÇEK reklamlar'}  |  AdMob App ID: {app_id}")

    log("Flutter sürümü")
    run([flutter, "--version"])

    # 1) Android klasörü
    if not os.path.isdir(ANDROID):
        log("Android proje klasörü oluşturuluyor (flutter create)")
        keep = {}
        for rel in ("pubspec.yaml", os.path.join("lib", "main.dart"), "analysis_options.yaml"):
            p = os.path.join(ROOT, rel)
            if os.path.exists(p):
                keep[rel] = read(p)
        run([flutter, "create", ".", "--project-name", "neon_tup", "--org", args.org, "--platforms", "android"])
        for rel, content in keep.items():
            p = os.path.join(ROOT, rel)
            if not os.path.exists(p) or read(p) != content:
                write(p, content)
        wt = os.path.join(ROOT, "test", "widget_test.dart")
        if os.path.exists(wt) and "MyApp" in read(wt):
            os.remove(wt)
    else:
        log("android/ klasörü zaten var, yeniden oluşturulmuyor")

    # 2) Manifest
    manifest = os.path.join(ANDROID, "app", "src", "main", "AndroidManifest.xml")
    if not os.path.exists(manifest):
        fail(f"AndroidManifest.xml bulunamadı: {manifest}")
    log("AndroidManifest.xml düzenleniyor (internet izni, AdMob kimliği, uygulama adı)")
    write(manifest, patch_manifest(read(manifest), app_id, APP_LABEL))

    # 3) minSdk
    kts = os.path.join(ANDROID, "app", "build.gradle.kts")
    groovy = os.path.join(ANDROID, "app", "build.gradle")
    gpath, is_kts = (kts, True) if os.path.exists(kts) else (groovy, False)
    if os.path.exists(gpath):
        log(f"minSdk en az {MIN_SDK} yapılıyor ({os.path.basename(gpath)})")
        write(gpath, patch_gradle(read(gpath), is_kts))
    else:
        print("   (uyarı) android/app/build.gradle(.kts) bulunamadı; minSdk elle ayarlanmalı")

    # 4) İkonlar
    res_src = os.path.join(ROOT, "tools", "android_res")
    if not args.no_icons and os.path.isdir(res_src):
        log("Uygulama ikonları kopyalanıyor")
        copy_tree(res_src, os.path.join(ANDROID, "app", "src", "main", "res"))

    # 5) Derleme
    log("Bağımlılıklar indiriliyor (flutter pub get)")
    run([flutter, "pub", "get"])

    mode = "--debug" if args.debug else "--release"
    build = [flutter, "build", "apk", mode]
    if args.split:
        build.append("--split-per-abi")
    log("APK derleniyor (ilk derleme 5-15 dakika sürebilir)")
    run(build)

    # 6) Çıktıyı topla
    dist = os.path.join(ROOT, "dist")
    os.makedirs(dist, exist_ok=True)
    out_dir = os.path.join(ROOT, "build", "app", "outputs", "flutter-apk")
    ver = cfg["version"]
    produced = []
    if os.path.isdir(out_dir):
        for fn in sorted(os.listdir(out_dir)):
            if fn.endswith(".apk") and not fn.endswith(".sha1"):
                suffix = fn.replace("app-", "").replace(".apk", "")
                name = f"NeonTup-v{ver}-{suffix}.apk"
                shutil.copy2(os.path.join(out_dir, fn), os.path.join(dist, name))
                produced.append(os.path.join(dist, name))

    if args.aab:
        log("Play Store paketi (.aab) derleniyor")
        run([flutter, "build", "appbundle", "--release"])
        aab = os.path.join(ROOT, "build", "app", "outputs", "bundle", "release", "app-release.aab")
        if os.path.exists(aab):
            dst = os.path.join(dist, f"NeonTup-v{ver}.aab")
            shutil.copy2(aab, dst)
            produced.append(dst)

    if not produced:
        fail("Derleme bitti ama APK bulunamadı. Yukarıdaki çıktıyı kontrol edin.")

    print("\n" + "=" * 60)
    print("TAMAMLANDI! Üretilen dosyalar:")
    for p in produced:
        print("  ", p)
    print("\nTelefona aktarmak için:")
    print("  - APK'yı USB/Drive/WhatsApp ile telefona atıp açın (\"bilinmeyen kaynaklardan yükle\" izni gerekir), ya da")
    print("  - USB hata ayıklama açıkken:  adb install -r \"%s\"" % produced[0])
    print("=" * 60)


if __name__ == "__main__":
    main()
