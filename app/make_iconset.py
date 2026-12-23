# Generate an Assets.xcassets app-icon set from app/icons.json — the same
# base64 PNG source decode_icons.py decodes into loose bundle files.
# SINGLE SIZE mode (one 1024 master per idiom, light + dark luminosity
# appearance): actool only honours dark/tinted app-icon appearances for
# single-size icon sets — in All Sizes mode it silently drops the
# appearance variants (proven on build #225: Assets.car held only the
# light renditions, no ~dark icon at all; Xcode's Attributes inspector
# likewise only offers the Appearance wells in Single Size mode).
# actool generates every concrete size from the 1024 masters.
# build.sh compiles the result with actool into Assets.car: iOS does not
# honour loose-file ~dark app icons in this hand-assembled bundle
# (26D109), but it does honour a catalog-compiled AppIcon set.
# Usage: python3 app/make_iconset.py <output Assets.xcassets dir>
import base64, json, pathlib, struct, sys

PNG_SIGNATURE = b"\x89PNG\r\n\x1a\n"

def png_size(raw, filename):
    # Pure-stdlib PNG dimension check (the CI runner's python3 has no
    # Pillow): after the 8-byte signature comes the IHDR chunk — its
    # length (4 bytes) and type (4 bytes) precede width/height as
    # big-endian uint32 at bytes 16-24.
    if len(raw) < 24 or raw[:8] != PNG_SIGNATURE or raw[12:16] != b"IHDR":
        sys.exit("ERROR: %s is not a valid PNG (bad signature or missing IHDR)" % filename)
    return struct.unpack(">II", raw[16:24])

# Single Size, the format current Xcode writes: ONE entry per
# appearance with idiom "universal" + platform "ios", 1024x1024, no
# scale. (The older per-idiom iphone/ipad/ios-marketing entries with a
# "~dark" filename suffix made actool miss the variant files entirely
# — build #228: "Did not find image named 'IconDark.png' for
# appearance 'dark'", and the dark rendition never reached Assets.car.
# "~" is a device-modifier separator in asset-catalog filenames, so
# variant files use Xcode's hyphen naming: AppIcon-Dark.png.)
# No tinted entry: with none declared the system generates the
# tinted variant itself (Apple-documented behaviour).
# (icons.json source key, output filename, appearances or None)
VARIANTS = [
    ("AppIcon1024.png", "AppIcon.png", None),
    ("AppIcon1024~dark.png", "AppIcon-Dark.png",
     [{"appearance": "luminosity", "value": "dark"}]),
]

OUT = pathlib.Path(sys.argv[1])
DATA = json.loads((pathlib.Path(__file__).resolve().parent / "icons.json").read_text(encoding="utf-8"))

iconset = OUT / "AppIcon.appiconset"
iconset.mkdir(parents=True, exist_ok=True)

images = []
for src, filename, appearances in VARIANTS:
    if src not in DATA:
        sys.exit("ERROR: %s missing from icons.json" % src)
    raw = base64.b64decode(DATA[src])
    # Self-check: the decoded PNG must be exactly 1024x1024 pixels.
    w, h = png_size(raw, src)
    if (w, h) != (1024, 1024):
        sys.exit("ERROR: %s is %dx%d, expected 1024x1024" % (src, w, h))
    (iconset / filename).write_bytes(raw)
    entry = {"filename": filename, "idiom": "universal",
             "platform": "ios", "size": "1024x1024"}
    if appearances:
        entry["appearances"] = appearances
    images.append(entry)
    print("wrote", iconset / filename, len(raw))

# 26F130 (fold-in 4): the launch screen shows the SAME universal
# 城轨通 poster the native splash uses (splash-st / splash-st-dark),
# so the very first frame already matches the splash instead of a
# blank white/black beat while the app starts. The poster is not
# per-city, so this does not revive the build-45 problem (a static
# Beijing splash flashing for other cities). Light + dark variants
# ride the luminosity appearance like the app icon.
# 26A78: renamed to bust the launch snapshot cache again; iPad gets
# its own landscape poster pair (splash-ipad / splash-ipad-dark,
# user-supplied, light edited 城轨通->轻地铁 + nose logo->A) via
# idiom entries — the launch storyboard's scaleAspectFill covers
# both orientations (centre crop, no letterbox, no stretch).
# iPhone keeps the splash-st pair.
# 2026-12-17 fix (user: iPad竖屏启动图bug, 竖屏iPhone图放大、
# 横屏不变): the ipad idiom carries ORIENTATION variants.
# 2026-12-18: portrait = the user's own iPad portrait pair
# (splash-ipad-portrait / -dark, 1206x1609), replacing the
# enlarged iPhone poster; landscape = the iPad poster pair,
# unchanged. Duo inner portrait cannot be told apart here
# (iphone idiom), so its first frame stays the splash-st pair
# until the native splash covers it with the Duo pair.
# Renamed 26A78 -> 26B08 -> 26B66 -> 26B66 (2026-12-18 iPad
# portrait pair) to bust the launch cache.

# Dec26 alternate icon (user artwork 2026-12-23, light
# pink/black A + dark plum/light-pink A, not redrawn):
# single-size set with dark luminosity appearance,
# compiled as the Dec26Icon alternate app icon.
altset = OUT / "Dec26Icon.appiconset"
altset.mkdir(parents=True, exist_ok=True)
alt_images = []
for src, filename, appearances in (
        ("dec26-icon.b64", "Dec26Icon.png", None),
        ("dec26-icon-dark.b64", "Dec26Icon-Dark.png",
         [{"appearance": "luminosity", "value": "dark"}])):
    raw = base64.b64decode(
        (pathlib.Path(__file__).resolve().parent / src)
        .read_text(encoding="utf-8").strip())
    w, h = png_size(raw, src)
    if (w, h) != (1024, 1024):
        sys.exit("ERROR: %s is %dx%d, expected 1024x1024"
                 % (src, w, h))
    (altset / filename).write_bytes(raw)
    entry = {"filename": filename, "idiom": "universal",
             "platform": "ios", "size": "1024x1024"}
    if appearances:
        entry["appearances"] = appearances
    alt_images.append(entry)
    print("wrote", altset / filename, len(raw))
(altset / "Contents.json").write_text(
    json.dumps({"images": alt_images,
                "info": {"author": "xcode", "version": 1}},
               indent=2) + "\n",
    encoding="utf-8")

splashset = OUT / "LaunchSplash26B66.imageset"
splashset.mkdir(parents=True, exist_ok=True)
splash_images = []
for src, filename, idiom, orientation, appearances in (
        ("splash-st.b64", "LaunchSplash26B66.jpg", "iphone", None, None),
        ("splash-st-dark.b64", "LaunchSplash26B66-dark.jpg", "iphone",
         None, [{"appearance": "luminosity", "value": "dark"}]),
        ("splash-ipad-portrait.b64",
         "LaunchSplash26B66-ipad-portrait.jpg", "ipad",
         "portrait", None),
        ("splash-ipad-portrait-dark.b64",
         "LaunchSplash26B66-ipad-portrait-dark.jpg", "ipad",
         "portrait", [{"appearance": "luminosity", "value": "dark"}]),
        ("splash-ipad.b64", "LaunchSplash26B66-ipad-landscape.jpg",
         "ipad", "landscape", None),
        ("splash-ipad-dark.b64",
         "LaunchSplash26B66-ipad-landscape-dark.jpg", "ipad",
         "landscape", [{"appearance": "luminosity", "value": "dark"}])):
    raw = base64.b64decode((pathlib.Path(__file__).resolve().parent / src).read_text(encoding="utf-8").strip())
    if raw[:2] != b"\xff\xd8":
        sys.exit("ERROR: %s is not a JPEG" % src)
    (splashset / filename).write_bytes(raw)
    entry = {"filename": filename, "idiom": idiom}
    if orientation:
        entry["orientation"] = orientation
    if appearances:
        entry["appearances"] = appearances
    splash_images.append(entry)
    print("wrote", splashset / filename, len(raw))
(splashset / "Contents.json").write_text(
    json.dumps({"images": splash_images, "info": {"author": "xcode", "version": 1}}, indent=2) + "\n",
    encoding="utf-8")
print("wrote", splashset / "Contents.json", "with", len(splash_images), "image entries")

(iconset / "Contents.json").write_text(
    json.dumps({"images": images, "info": {"author": "xcode", "version": 1}}, indent=2) + "\n",
    encoding="utf-8")
(OUT / "Contents.json").write_text(
    json.dumps({"info": {"author": "xcode", "version": 1}}, indent=2) + "\n",
    encoding="utf-8")
print("wrote", iconset / "Contents.json", "with", len(images), "image entries")
