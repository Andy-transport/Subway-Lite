#!/usr/bin/env python3
"""Regenerate the 车站通长 diagram font subsets.

Source: Noto Sans CJK SC (the Google/Adobe Source Han Sans /
思源黑体 family) Regular + Bold, SIL Open Font License 1.1.
The subset is a Modified Version under the OFL, so the family
is renamed to QingMetro Sans SC (reserved font names of the
original must not be used for modified versions); the Adobe
copyright notice is kept in the name table and OFL.txt ships
in the bundle.

Charset: every CJK character in web/**/*.json (all cities'
station/line names incl. construction plan data) plus app/*.swift
(diagram UI labels + Traditional conversion table), so future
station names already in the data render in-font; anything
missing falls back to PingFang via the font cascade in
LineDiagramView.swift.

Output is base64 text (app/diagram-font-*.b64) because the
push connector cannot push binaries; build.sh decodes them
into the app bundle like the icon .b64 files.

Usage: python3 app/fonts/make_diagram_font.py
Requires fontTools and a local Noto Sans CJK TTC
(/usr/share/fonts/opentype/noto/NotoSansCJK-{Regular,Bold}.ttc,
SC face index 2).
"""
import base64, glob, os, sys
from fontTools.ttLib import TTCollection
from fontTools import subset

ROOT = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))

def collect_charset():
    chars = set()
    for p in glob.glob(os.path.join(ROOT, "web/**/*.json"), recursive=True):
        if "offline" in p:
            continue
        txt = open(p, encoding="utf-8", errors="ignore").read()
        chars |= {c for c in txt if "\u3400" <= c <= "\u9fff"}
    for p in glob.glob(os.path.join(ROOT, "app/*.swift")):
        txt = open(p, encoding="utf-8", errors="ignore").read()
        chars |= {c for c in txt if "\u3400" <= c <= "\u9fff"}
    chars |= set("·—–-（）()、，。：；「」『』→/0123456789")
    chars |= {chr(c) for c in range(0x20, 0x7F)}  # ASCII incl. space
    return "".join(sorted(chars))

def rename(font, weight):
    family = "QingMetro Sans SC"
    ps = f"QingMetroSansSC-{weight}"
    full = family if weight == "Regular" else f"{family} {weight}"
    name = font["name"]
    for nid, val in [(1, family), (2, weight), (3, f"QingMetro Sans SC {weight}; subset of Noto Sans CJK SC"),
                     (4, full), (6, ps), (16, family), (17, weight)]:
        name.setName(val, nid, 3, 1, 0x409)
        name.setName(val, nid, 1, 0, 0)
    if "CFF " in font:
        font["CFF "].cff.fontNames = [ps]
        top = font["CFF "].cff.topDictIndex[0]
        top.FullName = full
        top.FamilyName = family
    font["head"].macStyle = 1 if weight == "Bold" else 0
    if "OS/2" in font:
        font["OS/2"].usWeightClass = 700 if weight == "Bold" else 400
        font["OS/2"].fsSelection = 0x20 if weight == "Bold" else 0x40

def main():
    chars = collect_charset()
    print("charset", len(chars))
    for weight in ("Regular", "Bold"):
        src = f"/usr/share/fonts/opentype/noto/NotoSansCJK-{weight}.ttc"
        if not os.path.exists(src):
            sys.exit(f"missing source font {src}")
        font = TTCollection(src).fonts[2]  # SC face
        opts = subset.Options(layout_features=["kern", "vert", "vrt2"],
                              name_IDs="*", notdef_outline=True,
                              recalc_bounds=True, drop_tables=["DSIG", "BASE"])
        ss = subset.Subsetter(options=opts)
        ss.populate(text=chars)
        ss.subset(font)
        rename(font, weight)
        out = os.path.join(ROOT, "app", f"diagram-font-{weight.lower()}.b64")
        import io
        buf = io.BytesIO()
        font.save(buf)
        data = buf.getvalue()
        with open(out, "w") as fh:
            fh.write(base64.b64encode(data).decode())
        print(weight, len(data), "bytes ->", out)

if __name__ == "__main__":
    main()
