#!/usr/bin/env python3
"""
Neon Tüp - tek komutla APK üretici.

Kullanım (proje klasöründen):
    python tools/build_apk.py                 # release APK (telefona kurulabilir)
    python tools/build_apk.py --debug         # debug APK (hızlı derleme)
    python tools/build_apk.py --split         # ABI'ye göre küçük APK'lar
    python tools/build_apk.py --aab           # Play Store için .aab paketi de üret (android/key.properties şart)
    python tools/build_apk.py --prepare-only  # sadece android/ klasörünü hazırla/yamala, derleme yapma
    python tools/build_apk.py --sync-package  # android/ farklı bir paket adıyla oluşturulmuşsa config.dart'takine çevir

Paket adı (applicationId) TEK yerden gelir: lib/config.dart -> Config.packageId

Betik şunları yapar (her adım idempotent: tekrar çalıştırmak güvenlidir):
  1) Flutter'ın Android klasörünü oluşturur (yoksa)  -> flutter create
  2) namespace, applicationId ve MainActivity paketini Config.packageId ile eşler, sonra doğrular
  3) AndroidManifest'e internet izni + AdMob uygulama kimliği + uygulama adı ekler
  4) minSdk / compileSdk / targetSdk / ndkVersion değerlerini gereken seviyeye yükseltir
  5) Release imzalamasını android/key.properties dosyasına bağlar
  6) Üretilen ikonları Android klasörüne kopyalar
  7) flutter pub get + flutter build apk (+ appbundle)
  8) Sonucu dist/ klasörüne kopyalar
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
APP_DIR = os.path.join(ANDROID, "app")
KEY_PROPERTIES = os.path.join(ANDROID, "key.properties")
PROJECT_NAME = "neon_tup"
APP_LABEL = "Neon Tüp"

MIN_SDK = 24              # google_mobile_ads gereksinimi
COMPILE_SDK = 36          # Google Play: yeni uygulamalar API 36 (Android 16) hedeflemeli
TARGET_SDK = 36
NDK_VERSION = "27.0.12077973"  # eklentilerin (audioplayers, google_mobile_ads, ...) istediği NDK

KEY_FIELDS = ("storePassword", "keyPassword", "keyAlias", "storeFile")
PACKAGE_RE = re.compile(r"^[a-z][a-z0-9_]*(\.[a-z][a-z0-9_]*)+$")
PLACEHOLDER = "0000000000000000"


class BuildError(Exception):
    pass


def log(msg):
    print(f"\n==> {msg}", flush=True)


def warn(msg):
    print(f"\n[UYARI] {msg}", flush=True)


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
# config.dart / pubspec.yaml okuma
# ----------------------------------------------------------------------
def read_config():
    cfg = read(os.path.join(ROOT, "lib", "config.dart"))

    def grab(name):
        m = re.search(r"static const String %s = '([^']*)'" % name, cfg)
        return m.group(1) if m else ""

    use_test = re.search(r"static const bool useTestAds = (true|false)", cfg)
    return {
        "use_test": (use_test.group(1) == "true") if use_test else True,
        "test_app_id": grab("testAppId"),
        "prod_app_id": grab("prodAppId"),
        "prod_banner_id": grab("prodBannerId"),
        "prod_interstitial_id": grab("prodInterstitialId"),
        "prod_rewarded_id": grab("prodRewardedId"),
        "privacy_url": grab("privacyPolicyUrl"),
        "package_id": grab("packageId"),
        "version": grab("version"),
    }


def read_pubspec_version():
    m = re.search(r"^version:\s*([0-9]+\.[0-9]+\.[0-9]+)\+([0-9]+)\s*$",
                  read(os.path.join(ROOT, "pubspec.yaml")), flags=re.M)
    if not m:
        fail("pubspec.yaml içinde 'version: X.Y.Z+N' biçiminde bir sürüm bulunamadı.")
    return m.group(1), int(m.group(2))


def check_ads(cfg):
    """useTestAds=false iken prod kimlikler örnek değerde/bozuksa derlemeyi durdurur."""
    if cfg["use_test"]:
        return
    problems = []
    for key, sep in (("prod_app_id", "~"), ("prod_banner_id", "/"),
                     ("prod_interstitial_id", "/"), ("prod_rewarded_id", "/")):
        val = cfg[key]
        if not val or PLACEHOLDER in val or not val.startswith("ca-app-pub-") or sep not in val:
            problems.append(f"{key} = '{val}'")
    if problems:
        fail("lib/config.dart içinde useTestAds=false ama şu AdMob kimlikleri örnek değerde ya da hatalı:\n  "
             + "\n  ".join(problems)
             + "\nKendi AdMob kimliklerinizi yazın (uygulama kimliği '~', reklam birimleri '/' içerir).")
    if not cfg["privacy_url"] or "example.com" in cfg["privacy_url"]:
        warn("privacyPolicyUrl hâlâ örnek adres. Play Store ve AdMob için gerçek bir gizlilik politikası adresi gerekir.")


# ----------------------------------------------------------------------
# Manifest yamaları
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


def strip_manifest_package(text):
    """AGP 8+ paket adını namespace'ten alır; <manifest package="..."> kalmamalı."""
    return re.sub(r'(<manifest\b[^>]*?)\s+package="[^"]*"', r"\1", text, count=1, flags=re.S)


def manifest_paths():
    src = os.path.join(APP_DIR, "src")
    if not os.path.isdir(src):
        return []
    return [os.path.join(src, d, "AndroidManifest.xml") for d in sorted(os.listdir(src))
            if os.path.isfile(os.path.join(src, d, "AndroidManifest.xml"))]


# ----------------------------------------------------------------------
# Gradle yamaları (.kts ve Groovy)
# ----------------------------------------------------------------------
ID_RE = r"""\b(%s)(\s*=\s*|\s+)(["'])([^"']*)\3"""


def gradle_ids(text):
    """build.gradle(.kts) içindeki namespace ve applicationId değerleri."""
    out = {}
    for key in ("namespace", "applicationId"):
        m = re.search(ID_RE % key, text)
        out[key] = m.group(4) if m else None
    return out


def set_gradle_ids(text, pkg):
    for key in ("namespace", "applicationId"):
        text = re.sub(ID_RE % key, lambda m: f"{m.group(1)}{m.group(2)}{m.group(3)}{pkg}{m.group(3)}", text, count=1)
    # flutter create'in bıraktığı "kendi applicationId'nizi yazın" notu artık gereksiz
    text = re.sub(r"[ \t]*// TODO: Specify your own unique Application ID[^\n]*\n", "", text)
    return text


def raise_sdk(text, key, flutter_prop, minimum, kts):
    """`key = flutter.<prop>` -> `key = maxOf(flutter.<prop>, minimum)`; sabit düşük değerleri yükseltir."""
    fn = "maxOf" if kts else "Math.max"
    text = re.sub(
        r"\b%s(Version)?(\s*=\s*|\s+)flutter\.%s\b" % (key, flutter_prop),
        lambda m: f"{key}{m.group(1) or ''}{m.group(2)}{fn}(flutter.{flutter_prop}, {minimum})",
        text,
    )
    text = re.sub(
        r"(maxOf|Math\.max)\(flutter\.%s,\s*(\d+)\)" % flutter_prop,
        lambda m: m.group(0) if int(m.group(2)) >= minimum else f"{m.group(1)}(flutter.{flutter_prop}, {minimum})",
        text,
    )
    text = re.sub(
        r"\b%s(Version)?(\s*=\s*|\s+)(\d+)\b" % key,
        lambda m: m.group(0) if int(m.group(3)) >= minimum else f"{key}{m.group(1) or ''}{m.group(2)}{minimum}",
        text,
    )
    return text


def patch_sdk_versions(text, kts):
    text = raise_sdk(text, "minSdk", "minSdkVersion", MIN_SDK, kts)
    text = raise_sdk(text, "compileSdk", "compileSdkVersion", COMPILE_SDK, kts)
    text = raise_sdk(text, "targetSdk", "targetSdkVersion", TARGET_SDK, kts)
    text = re.sub(r"\bndkVersion(\s*=\s*|\s+)flutter\.ndkVersion\b",
                  lambda m: f'ndkVersion{m.group(1)}"{NDK_VERSION}"', text)
    return text


KEYSTORE_BEGIN = "// neon_tup:keystore-begin"
SIGNING_BEGIN = "// neon_tup:signing-begin"
RELEASE_MARK = "// neon_tup:release-signing"

KEYSTORE_KTS = f"""
{KEYSTORE_BEGIN} (tools/build_apk.py ekler; elle silmeyin)
val keystorePropertiesFile = rootProject.file("key.properties")
val keystoreProperties = Properties()
val hasReleaseKeystore = keystorePropertiesFile.exists()
if (hasReleaseKeystore) {{
    FileInputStream(keystorePropertiesFile).use {{ keystoreProperties.load(it) }}
}} else {{
    logger.warn("UYARI: android/key.properties yok -> release derlemesi DEBUG anahtarıyla imzalanır (yalnızca test; Play Store kabul etmez).")
}}
// neon_tup:keystore-end
"""

KEYSTORE_GROOVY = f"""
{KEYSTORE_BEGIN} (tools/build_apk.py ekler; elle silmeyin)
def keystorePropertiesFile = rootProject.file("key.properties")
def keystoreProperties = new Properties()
def hasReleaseKeystore = keystorePropertiesFile.exists()
if (hasReleaseKeystore) {{
    keystorePropertiesFile.withInputStream {{ keystoreProperties.load(it) }}
}} else {{
    logger.warn("UYARI: android/key.properties yok -> release derlemesi DEBUG anahtarıyla imzalanır (yalnızca test; Play Store kabul etmez).")
}}
// neon_tup:keystore-end
"""

SIGNING_KTS = f"""{{indent}}{SIGNING_BEGIN}
{{indent}}signingConfigs {{{{
{{indent}}    if (hasReleaseKeystore) {{{{
{{indent}}        create("release") {{{{
{{indent}}            keyAlias = keystoreProperties.getProperty("keyAlias")
{{indent}}            keyPassword = keystoreProperties.getProperty("keyPassword")
{{indent}}            storeFile = rootProject.file(keystoreProperties.getProperty("storeFile"))
{{indent}}            storePassword = keystoreProperties.getProperty("storePassword")
{{indent}}        }}}}
{{indent}}    }}}}
{{indent}}}}}}
{{indent}}// neon_tup:signing-end

"""

SIGNING_GROOVY = f"""{{indent}}{SIGNING_BEGIN}
{{indent}}signingConfigs {{{{
{{indent}}    if (hasReleaseKeystore) {{{{
{{indent}}        release {{{{
{{indent}}            keyAlias keystoreProperties.getProperty("keyAlias")
{{indent}}            keyPassword keystoreProperties.getProperty("keyPassword")
{{indent}}            storeFile rootProject.file(keystoreProperties.getProperty("storeFile"))
{{indent}}            storePassword keystoreProperties.getProperty("storePassword")
{{indent}}        }}}}
{{indent}}    }}}}
{{indent}}}}}}
{{indent}}// neon_tup:signing-end

"""

RELEASE_KTS = (RELEASE_MARK + "\n{indent}signingConfig = if (hasReleaseKeystore) "
               'signingConfigs.getByName("release") else signingConfigs.getByName("debug")')
RELEASE_GROOVY = (RELEASE_MARK + "\n{indent}signingConfig = hasReleaseKeystore ? "
                  "signingConfigs.release : signingConfigs.debug")


def patch_signing(text, kts):
    """Release imzalamasını android/key.properties'e bağlar. Tekrar çalıştırmada çoğaltmaz."""
    # 1) kts: import satırları en üstte olmalı
    if kts:
        for imp in ("import java.util.Properties", "import java.io.FileInputStream"):
            if not re.search(r"^%s\s*$" % re.escape(imp), text, flags=re.M):
                text = imp + "\n" + text

    # 2) key.properties okuma bloğu: plugins { } bloğundan hemen sonra
    if KEYSTORE_BEGIN not in text:
        m = re.search(r"^plugins\s*\{.*?^\}[ \t]*\n", text, flags=re.M | re.S)
        if not m:
            raise BuildError("build.gradle içinde 'plugins { }' bloğu bulunamadı; imzalama elle eklenmeli.")
        text = text[:m.end()] + (KEYSTORE_KTS if kts else KEYSTORE_GROOVY) + text[m.end():]

    # 3) signingConfigs bloğu: android { } içinde buildTypes'tan önce
    if SIGNING_BEGIN not in text:
        m = re.search(r"^([ \t]*)buildTypes\s*\{", text, flags=re.M)
        if not m:
            raise BuildError("build.gradle içinde 'buildTypes { }' bloğu bulunamadı; imzalama elle eklenmeli.")
        block = (SIGNING_KTS if kts else SIGNING_GROOVY).format(indent=m.group(1))
        text = text[:m.start()] + block + text[m.start():]

    # 4) release buildType: debug imzası yerine key.properties varsa release imzası
    if RELEASE_MARK not in text:
        pat = r'^([ \t]*)signingConfig(\s*=\s*|\s+)signingConfigs\.(getByName\("debug"\)|debug)[ \t]*$'
        m = re.search(pat, text, flags=re.M)
        if not m:
            raise BuildError("release buildType içinde 'signingConfig ... debug' satırı bulunamadı; imzalama elle eklenmeli.")
        line = (RELEASE_KTS if kts else RELEASE_GROOVY).format(indent=m.group(1))
        text = text[:m.start()] + m.group(1) + line + text[m.end():]
        text = re.sub(r"[ \t]*// TODO: Add your own signing config for the release build\.\n", "", text)
        text = re.sub(r"[ \t]*// Signing with the debug keys for now[^\n]*\n", "", text)
    return text


def patch_gradle(text, kts):
    return patch_signing(patch_sdk_versions(text, kts), kts)


def gradle_path():
    kts = os.path.join(APP_DIR, "build.gradle.kts")
    groovy = os.path.join(APP_DIR, "build.gradle")
    if os.path.exists(kts):
        return kts, True
    if os.path.exists(groovy):
        return groovy, False
    fail("android/app/build.gradle(.kts) bulunamadı.")


# ----------------------------------------------------------------------
# MainActivity paketini eşleme
# ----------------------------------------------------------------------
def find_main_activities():
    found = []
    for lang in ("kotlin", "java"):
        base = os.path.join(APP_DIR, "src", "main", lang)
        for dirpath, _, files in os.walk(base):
            for fn in files:
                if fn in ("MainActivity.kt", "MainActivity.java"):
                    found.append((base, os.path.join(dirpath, fn)))
    return found


def activity_package(path):
    m = re.search(r"^\s*package\s+([\w.]+)", read(path), flags=re.M)
    return m.group(1) if m else None


def remove_empty_dirs(start, stop):
    d = start
    while os.path.normcase(os.path.abspath(d)) != os.path.normcase(os.path.abspath(stop)):
        if os.path.isdir(d) and not os.listdir(d):
            os.rmdir(d)
            d = os.path.dirname(d)
        else:
            break


def sync_main_activity(pkg):
    found = find_main_activities()
    if len(found) != 1:
        fail(f"Tam olarak bir MainActivity bekleniyordu, {len(found)} bulundu: {[p for _, p in found]}")
    base, path = found[0]
    expected = os.path.join(base, *pkg.split("."), os.path.basename(path))
    text = read(path)
    new_text = re.sub(r"^(\s*package\s+)[\w.]+", lambda m: m.group(1) + pkg, text, count=1, flags=re.M)
    if os.path.normcase(path) == os.path.normcase(expected) and new_text == text:
        return
    log(f"MainActivity paketi {pkg} yapılıyor")
    os.makedirs(os.path.dirname(expected), exist_ok=True)
    write(expected, new_text)
    if os.path.normcase(path) != os.path.normcase(expected):
        os.remove(path)
        remove_empty_dirs(os.path.dirname(path), base)


def sync_manifest_activity(pkg):
    """Manifest'te MainActivity tam adla yazılmışsa (com.x.y.MainActivity) yeni pakete çevir."""
    main = os.path.join(APP_DIR, "src", "main", "AndroidManifest.xml")
    text = read(main)
    new = re.sub(r'android:name="[\w.]+\.MainActivity"', 'android:name=".MainActivity"', text)
    if new != text:
        write(main, new)


def verify_package(pkg):
    """Android tarafı Config.packageId ile tutarlı değilse net hata ver."""
    gpath, _ = gradle_path()
    ids = gradle_ids(read(gpath))
    problems = []
    for key, val in ids.items():
        if val != pkg:
            problems.append(f"{os.path.relpath(gpath, ROOT)}: {key} = {val!r}")
    for base, path in find_main_activities():
        if activity_package(path) != pkg:
            problems.append(f"{os.path.relpath(path, ROOT)}: package {activity_package(path)!r}")
        expected = os.path.join(base, *pkg.split("."))
        if os.path.normcase(os.path.dirname(path)) != os.path.normcase(expected):
            problems.append(f"{os.path.relpath(path, ROOT)}: klasör paket adıyla uyuşmuyor")
    for mpath in manifest_paths():
        if re.search(r'<manifest\b[^>]*\spackage="', read(mpath), flags=re.S):
            problems.append(f"{os.path.relpath(mpath, ROOT)}: package niteliği var (namespace kullanılmalı)")
    if problems:
        fail(f"Paket adı uyuşmazlığı (lib/config.dart packageId = {pkg!r}):\n  " + "\n  ".join(problems))


# ----------------------------------------------------------------------
# İmzalama anahtarı (android/key.properties)
# ----------------------------------------------------------------------
def read_key_properties():
    """java.util.Properties ile aynı temel kurallar: '#'/'!' yorum, key=value ya da key: value."""
    props = {}
    for raw in read(KEY_PROPERTIES).splitlines():
        line = raw.strip()
        if not line or line[0] in "#!":
            continue
        m = re.match(r"([^=:\s]+)\s*[=:]\s*(.*)$", line)
        if m:
            props[m.group(1)] = m.group(2).strip()
    return props


def check_signing(args):
    """key.properties varsa doğrular; yoksa --aab'de durur, APK'da açıkça uyarır."""
    if not os.path.exists(KEY_PROPERTIES):
        if args.aab:
            fail("Play Store paketi (.aab) için yükleme anahtarı gerekli ama android/key.properties yok.\n"
                 "  1) Anahtar oluşturun (proje klasöründe):\n"
                 "       keytool -genkey -v -keystore neontup-upload.jks -keyalg RSA -keysize 2048 -validity 10000 -alias upload\n"
                 "  2) android/key.properties.example dosyasını android/key.properties olarak kopyalayıp şifreleri yazın.\n"
                 "  Ayrıntılar: README.md -> 'İmzalama anahtarı'.")
        if not args.debug:
            warn("android/key.properties yok: release APK DEBUG anahtarıyla imzalanacak.\n"
                 "         Telefonda test için uygundur ama Play Store'a YÜKLENEMEZ. (README -> 'İmzalama anahtarı')")
        return False

    props = read_key_properties()
    missing = [k for k in KEY_FIELDS if not props.get(k)]
    if missing:
        fail(f"android/key.properties içinde eksik alan(lar): {', '.join(missing)}")
    if "\\" in props["storeFile"]:
        fail("android/key.properties: storeFile yolunda ters eğik çizgi (\\) var. Java bunu kaçış karakteri sayar;\n"
             "  yolu düz eğik çizgiyle yazın, ör. storeFile=../neontup-upload.jks ya da C:/anahtarlar/neontup-upload.jks")
    store = props["storeFile"]
    store_abs = store if os.path.isabs(store) else os.path.normpath(os.path.join(ANDROID, store))
    if not os.path.isfile(store_abs):
        fail(f"android/key.properties: storeFile bulunamadı: {store_abs}\n"
             "  (Göreli yollar android/ klasörüne göredir; proje kökündeki dosya için: storeFile=../neontup-upload.jks)")
    log(f"Release imzalama anahtarı: {store_abs} (alias: {props['keyAlias']})")
    return True


# ----------------------------------------------------------------------
def copy_tree(src, dst):
    for base, _, files in os.walk(src):
        rel = os.path.relpath(base, src)
        target = os.path.join(dst, rel) if rel != "." else dst
        os.makedirs(target, exist_ok=True)
        for fn in files:
            shutil.copy2(os.path.join(base, fn), os.path.join(target, fn))


def prepare_android(args, cfg, flutter):
    pkg = cfg["package_id"]

    # 1) Android klasörü
    fresh = not os.path.isdir(ANDROID)
    if fresh:
        log("Android proje klasörü oluşturuluyor (flutter create)")
        keep = {}
        for rel in ("pubspec.yaml", os.path.join("lib", "main.dart"), "analysis_options.yaml", "README.md"):
            p = os.path.join(ROOT, rel)
            if os.path.exists(p):
                keep[rel] = read(p)
        org = pkg.rsplit(".", 1)[0]
        run([flutter, "create", ".", "--project-name", PROJECT_NAME, "--org", org, "--platforms", "android"])
        for rel, content in keep.items():
            p = os.path.join(ROOT, rel)
            if not os.path.exists(p) or read(p) != content:
                write(p, content)
        wt = os.path.join(ROOT, "test", "widget_test.dart")
        if os.path.exists(wt) and "MyApp" in read(wt):
            os.remove(wt)
    else:
        log("android/ klasörü zaten var, yeniden oluşturulmuyor")

    # 2) Paket adı: applicationId yayınlanmış uygulamanın kimliğidir, sessizce değiştirilmez.
    gpath, is_kts = gradle_path()
    gtext = read(gpath)
    ids = gradle_ids(gtext)
    if ids["applicationId"] != pkg and not (fresh or args.sync_package):
        fail(f"Paket adı uyuşmazlığı: lib/config.dart packageId = {pkg!r}, "
             f"ama {os.path.relpath(gpath, ROOT)} applicationId = {ids['applicationId']!r}.\n"
             "  - config.dart'taki doğruysa:  python tools/build_apk.py --sync-package\n"
             "  - android/ tarafındaki doğruysa: lib/config.dart içindeki packageId'yi düzeltin.\n"
             "  Not: applicationId değişirse telefon/Play bunu AYRI bir uygulama sayar.")
    if ids["namespace"] != pkg or ids["applicationId"] != pkg:
        log(f"namespace / applicationId -> {pkg}")
        gtext = set_gradle_ids(gtext, pkg)
    sync_main_activity(pkg)
    sync_manifest_activity(pkg)

    # 3) Manifest(ler)
    app_id = cfg["test_app_id"] if cfg["use_test"] else cfg["prod_app_id"]
    log("AndroidManifest.xml düzenleniyor (internet izni, AdMob kimliği, uygulama adı)")
    for mpath in manifest_paths():
        text = strip_manifest_package(read(mpath))
        if mpath.endswith(os.path.join("main", "AndroidManifest.xml")):
            text = patch_manifest(text, app_id, APP_LABEL)
        write(mpath, text)

    # 4-5) SDK sürümleri + imzalama
    log(f"Gradle: minSdk>={MIN_SDK}, compileSdk/targetSdk>={COMPILE_SDK}, NDK {NDK_VERSION}, release imzalama "
        f"({os.path.basename(gpath)})")
    try:
        gtext = patch_gradle(gtext, is_kts)
    except BuildError as e:
        fail(str(e))
    write(gpath, gtext)

    # Son doğrulama: Android tarafı packageId ile birebir aynı olmalı
    verify_package(pkg)

    # 6) İkonlar
    res_src = os.path.join(ROOT, "tools", "android_res")
    if not args.no_icons and os.path.isdir(res_src):
        log("Uygulama ikonları kopyalanıyor")
        copy_tree(res_src, os.path.join(APP_DIR, "src", "main", "res"))


def main():
    ap = argparse.ArgumentParser(description="Neon Tüp APK üretici")
    ap.add_argument("--org", help=argparse.SUPPRESS)  # eski seçenek: artık lib/config.dart packageId kullanılır
    ap.add_argument("--debug", action="store_true", help="debug APK üret")
    ap.add_argument("--split", action="store_true", help="ABI'ye göre ayrı APK'lar")
    ap.add_argument("--aab", action="store_true", help="Play Store için .aab de üret (android/key.properties şart)")
    ap.add_argument("--no-icons", action="store_true", help="özel ikonları kopyalama")
    ap.add_argument("--prepare-only", action="store_true", help="android/ klasörünü hazırla, derleme yapma")
    ap.add_argument("--sync-package", action="store_true",
                    help="android/ tarafındaki paket adını lib/config.dart packageId'ye çevir")
    args = ap.parse_args()

    if args.org:
        fail("--org artık kullanılmıyor. Paket adını lib/config.dart içindeki packageId belirler "
             "(şu an: %r)." % read_config()["package_id"])
    if args.aab and args.debug:
        fail("--aab ile --debug birlikte kullanılamaz (Play Store'a yalnızca release paket yüklenir).")

    flutter = shutil.which("flutter")
    if not flutter:
        fail("`flutter` komutu bulunamadı. Flutter'ı kurup PATH'e ekleyin: https://docs.flutter.dev/get-started/install")

    cfg = read_config()
    pkg = cfg["package_id"]
    if not PACKAGE_RE.match(pkg or ""):
        fail(f"lib/config.dart packageId geçersiz: {pkg!r} (ör. com.serhat.neontup; küçük harf, rakam, '_' ve '.')")

    ver_name, ver_code = read_pubspec_version()
    if cfg["version"] != ver_name:
        fail(f"Sürüm uyuşmazlığı: pubspec.yaml version = {ver_name}+{ver_code}, "
             f"lib/config.dart version = {cfg['version']!r}. İkisini aynı yapın.")

    check_ads(cfg)
    app_id = cfg["test_app_id"] if cfg["use_test"] else cfg["prod_app_id"]
    log(f"Paket: {pkg}  |  Sürüm: {ver_name} (build {ver_code})")
    log(f"Reklam modu: {'TEST reklamları' if cfg['use_test'] else 'GERÇEK reklamlar'}  |  AdMob App ID: {app_id}")

    check_signing(args)

    log("Flutter sürümü")
    run([flutter, "--version"])

    prepare_android(args, cfg, flutter)
    if args.prepare_only:
        log("android/ klasörü hazır (--prepare-only: derleme yapılmadı)")
        return

    # 7) Derleme
    log("Bağımlılıklar indiriliyor (flutter pub get)")
    run([flutter, "pub", "get"])

    mode = "--debug" if args.debug else "--release"
    build = [flutter, "build", "apk", mode]
    if args.split:
        build.append("--split-per-abi")
    log("APK derleniyor (ilk derleme 5-15 dakika sürebilir)")
    run(build)

    # 8) Çıktıyı topla
    dist = os.path.join(ROOT, "dist")
    os.makedirs(dist, exist_ok=True)
    out_dir = os.path.join(ROOT, "build", "app", "outputs", "flutter-apk")
    produced = []
    if os.path.isdir(out_dir):
        for fn in sorted(os.listdir(out_dir)):
            if fn.endswith(".apk"):
                suffix = fn.replace("app-", "").replace(".apk", "")
                name = f"NeonTup-v{ver_name}-{suffix}.apk"
                shutil.copy2(os.path.join(out_dir, fn), os.path.join(dist, name))
                produced.append(os.path.join(dist, name))

    if args.aab:
        log("Play Store paketi (.aab) derleniyor")
        run([flutter, "build", "appbundle", "--release"])
        aab = os.path.join(ROOT, "build", "app", "outputs", "bundle", "release", "app-release.aab")
        if os.path.exists(aab):
            dst = os.path.join(dist, f"NeonTup-v{ver_name}+{ver_code}.aab")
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
