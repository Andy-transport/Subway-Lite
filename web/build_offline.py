# Build the self-contained offline page for the metro map app.
# Run on the macOS Actions runner (or locally): downloads the production
# map SVG + PDF from the author's Tencent COS CDN and the JS libs from
# unpkg, then adapts template.html (upstream SierraQin/metro index.html)
# into offline/index.html with everything inlined/local.
# Output: offline/ (index.html + 3 JS libs + PDF)
import json, re, shutil, time, urllib.request, pathlib

BASE = pathlib.Path(__file__).resolve().parent
VENDOR = BASE / "vendor"
OUT = BASE / "offline"
VENDOR.mkdir(exist_ok=True)
OUT.mkdir(exist_ok=True)

URLS = {
    "MTR2.9.0.svg": "https://metro-1252278458.cos.ap-beijing.myqcloud.com/svg/MTR2.9.0.svg",
    "MTR2.9.0.pdf": "https://metro-1252278458.cos.ap-beijing.myqcloud.com/MTR/MTR2.9.0.pdf",
    "vue.global.prod.js": "https://unpkg.com/vue@3.2.29/dist/vue.global.prod.js",
    # Bundled hammer.min.js header reads "Hammer.JS - v2.0.7"
    # (2026-12-13, 26A71 report): the third-party list names
    # 2.0.7, the file actually shipped; do not "correct" the
    # list back to the package version without re-checking
    # the header of the file that lands in the bundle.
    "hammer.min.js": "https://unpkg.com/hammerjs@2.0.8/hammer.min.js",
    "svg-pan-zoom.js": "https://unpkg.com/svg-pan-zoom@3.6.1/dist/svg-pan-zoom.js",
}

for name, url in URLS.items():
    dest = VENDOR / name
    if dest.exists():
        print("reuse", name, dest.stat().st_size)
        continue
    # Vendored base64 copy in the repo (the PDF is binary, so it is
    # committed as .b64 and decoded here — no network needed).
    b64 = VENDOR / (name + ".b64")
    parts = sorted(VENDOR.glob(name + ".b64.part*"))
    if b64.exists() or parts:
        import base64 as _b64
        # C89: MTR2.9.0.pdf is not on the author COS yet (404),
        # so its base64 ships split into .part files (each
        # under the connector push batch limit).
        text = b64.read_text(encoding="utf-8") if b64.exists() else "".join(
            x.read_text(encoding="utf-8") for x in parts)
        dest.write_bytes(_b64.b64decode(text))
        print("decode", name, dest.stat().st_size)
        continue
    print("download", url)
    # Retry with backoff: the Actions runner's egress to the COS /
    # unpkg CDNs intermittently times out at the TLS handshake
    # (builds #159/#161/#162/#163 all died here). Download to a
    # .part file and rename on success so a failed attempt never
    # leaves a partial file that later runs would "reuse".
    part = dest.with_name(name + ".part")
    last_err = None
    for attempt in range(1, 9):
        try:
            req = urllib.request.Request(url, headers={"User-Agent": "Mozilla/5.0"})
            with urllib.request.urlopen(req, timeout=120) as r, open(part, "wb") as f:
                shutil.copyfileobj(r, f)
            part.replace(dest)
            last_err = None
            break
        except Exception as e:
            last_err = e
            print(f"  attempt {attempt} failed: {e!r}")
            part.unlink(missing_ok=True)
            if attempt < 8:
                time.sleep(15)
    if last_err is not None:
        raise last_err
    print(" ->", name, dest.stat().st_size)

html = (BASE / "template.html").read_text(encoding="utf-8")
assert "var I18N_EXTRA = " in html, "I18N_EXTRA definition missing from template.html (B84 raw mustache bug)"
svg = (VENDOR / "MTR2.9.0.svg").read_text(encoding="utf-8")
assert "</script" not in svg, "SVG must not contain </script"
assert "id=\"svg8\"" in svg

def sub_once(pattern, repl, text, name, flags=0):
    new, n = re.subn(pattern, repl, text, count=1, flags=flags)
    assert n == 1, f"pattern not found exactly once: {name}"
    return new

# A. favicon -> inline data URI + mobile viewport / app-capable metas
html = sub_once(
    r'<link rel="icon" href="https://[^"]+">',
    '<link rel="icon" href="data:image/svg+xml,%3Csvg xmlns=\'http://www.w3.org/2000/svg\' viewBox=\'0 0 64 64\'%3E%3Crect width=\'64\' height=\'64\' rx=\'12\' fill=\'%23003380\'/%3E%3Ctext x=\'32\' y=\'45\' font-size=\'36\' font-family=\'sans-serif\' font-weight=\'bold\' fill=\'white\' text-anchor=\'middle\'%3EM%3C/text%3E%3C/svg%3E">\n'
    '\t\t<meta name="viewport" content="width=device-width, initial-scale=1, maximum-scale=1, user-scalable=no, viewport-fit=cover" />\n'
    '\t\t<meta name="apple-mobile-web-app-capable" content="yes" />\n'
    '\t\t<meta name="apple-mobile-web-app-status-bar-style" content="default" />\n'
    '\t\t<meta name="theme-color" content="#003380" />',
    html, "favicon+viewport")

# B. unpkg scripts -> local files
html = sub_once(r'<script src="https://unpkg\.com/vue@3\.2\.29/dist/vue\.global\.prod\.js"></script>',
                '<script src="vue.global.prod.js"></script>', html, "vue")
html = sub_once(r'<script src="https://unpkg\.com/hammerjs@2\.0\.8/hammer\.min\.js"></script>',
                '<script src="hammer.min.js"></script>', html, "hammer")
html = sub_once(r'<script src="https://unpkg\.com/svg-pan-zoom@3\.6\.1/dist/svg-pan-zoom\.js"></script>',
                '<script src="svg-pan-zoom.js"></script>', html, "svg-pan-zoom")

# C. drop the stale CDN announcement popup script
html = sub_once(r'\s*<script src="https://metro-1252278458\.cos\.ap-beijing\.myqcloud\.com/mpVars/mtr\.qinxr\.cn_index\.js"></script>\n',
                '\n', html, "mpVars script")

# D. drop the uList block (CDN / GitHub API endpoints, no longer used)
html = sub_once(r'\n\t\t\tvar uList = \{.*?\n\t\t\t\};\n', '\n', html, "uList", flags=re.DOTALL)

# E. replace loadProd + loadDev with a local loader reading the inlined SVG
new_loader = '''\t\t\tfunction loadProd() {
\t\t\t\tvar raw = document.getElementById("svgData").textContent;
\t\t\t\tenv.prod.json = { mtrVer: "2.9.0", mtrDate: "2026-12-26" };
\t\t\t\tenv.prod.verName = "MTR2.9.0";
\t\t\t\tenv.prod.verInfo = "{ MTR2.9.0.svg , 2026-12-26 , SierraQin , CC0 1.0 }";
\t\t\t\tenv.prod.pdfUrl = "MTR2.9.0.pdf";
\t\t\t\t// Strip operator logos (user 2026-12-13): the
\t\t\t\t// inlined SVG is the raw upstream file, and this
\t\t\t\t// local loader replaces the template loadProd
\t\t\t\t// that strips on download — without this call the
\t\t\t\t// bundled 配线图 kept every logo on device (26A58).
\t\t\t\tenv.prod.svgDom = stripTrackLogos(raw.slice(raw.indexOf("<svg")));
\t\t\t\tenv.prod.success = true;
\t\t\t\tenv.curr = "PROD";
\t\t\t\tvm.curr = env.prod;
\t\t\t};
'''
# NOTE: the span must stop at the dark-mode recolour block that now
# sits between loadDev and setPanZoom — ending at setPanZoom (as
# before) silently deleted metroRecolorMap from the offline build
# (2026-12-01 dark-map bugs: station names invisible on the line
# map, track map stuck on white; every call site is try/caught).
html = sub_once(r'\n\t\t\tfunction loadProd\(u\) \{.*?\n\t\t\t// Dark-mode map recolour',
                '\n' + new_loader + '\n\t\t\t// Dark-mode map recolour',
                html, "loadProd+loadDev", flags=re.DOTALL)
assert "function metroRecolorMap" in html, "recolour block lost in loadProd replacement"
assert "function stripTrackLogos" in html, "stripTrackLogos definition lost in loadProd replacement"
assert "env.prod.svgDom = stripTrackLogos(raw.slice" in html, "offline loader must strip track logos"

# F. drop the "查看开发版" side-menu item
html = sub_once(r',\s*\{\s*text: "查看开发版",\s*icon: "",\s*onclick: "switchEnv\(\)"\s*\}',
                '', html, "dev menu item", flags=re.DOTALL)

# G. startup: call loadProd() directly; delete the switchEnv function
html = sub_once(r'\n\t\t\tswitchEnv\(\);', '\n\t\t\tloadProd();', html, "startup call")
html = sub_once(r'\n\t\t\tfunction switchEnv\(\) \{.*?\n\t\t\t\};\n', '\n',
                html, "switchEnv def", flags=re.DOTALL)

# H. inline the production SVG as plain text before the main script
svg_block = '<script type="text/plain" id="svgData">' + svg + '</script>\n\n\t\t'
html = sub_once(r'\n\t\t<script>\n\t\t\t//const pxSize',
                '\n\t\t' + svg_block + '<script>\n\t\t\t//const pxSize',
                html, "svgData block")

# I. inline the station index + Beijing logo (repo files, built into the page).
# stations.json is generated by gen_stations.py from the same SVG version
# (pypinyin is not on the Actions runner, so the index is precomputed).
stations = (BASE / "stations.json").read_text(encoding="utf-8")
logo_b64 = (BASE / "beijing-logo.b64").read_text(encoding="utf-8").strip()
# Settings row icons (user-supplied colored tiles, cut out
# 2026-11-29): web/seticon-<name>.b64 -> /*__SETICON_<NAME>__*/
for _sn in ["general", "location", "features", "upcoming", "mileage", "flow", "briefing", "trains", "about", "appearance", "language", "lasttrain", "clearcache", "cellular", "wifi", "test", "rmp", "moretools", "reserved", "reserved-dark", "siri", "siri-dark", "privacy", "planmap", "notice", "faretip", "cardface", "team", "team-tech", "team-test", "team-ops"]:
    _sb = (BASE / ("seticon-" + _sn + ".b64")).read_text(encoding="utf-8").strip()
    html = html.replace('/*__SETICON_' + _sn.upper() + '__*/', _sb)
    assert '/*__SETICON_' + _sn.upper() + '__*/' not in html, "seticon placeholder left: " + _sn
assert "</script" not in stations, "stations json must not contain </script"
html = sub_once(r'/\*__METRO_STATIONS__\*/\[\]', lambda _: stations, html, "stations json")
html = sub_once(r'/\*__BJ_LOGO__\*/', lambda _: logo_b64, html, "bj logo")
# C71 pink window Beijing Temple-of-Heaven mark (supplied pink
# artwork, white ground keyed transparent; app/*.b64 is the
# same source build.sh decodes to BeijingLogoDec26Pink.png).
bj_logo_pink_b64 = (BASE.parent / "app" / "beijing-logo-dec26-pink.b64").read_text(encoding="utf-8").strip()
html = sub_once(r'/\*__BJ_LOGO_DEC26_PINK__\*/', lambda _: bj_logo_pink_b64, html, "bj logo dec26 pink")
xiongan_logo_b64 = (BASE / "upcoming-logos" / "xiongan.b64").read_text(encoding="utf-8").strip()
html = sub_once(r'/\*__XIONGAN_LOGO__\*/', lambda _: xiongan_logo_b64, html, "xiongan logo")
# Card faces: not inlined and not bundled. Template downloads
# web/cardface-*.b64 on demand from native-26h (jsDelivr
# primary, GitHub raw backup, IndexedDB cache; native mirrors
# this via CardFaceRemote + Caches/CardFaces).
assert '/*__CARDFACE_' not in html, 'cardface placeholder left'
assert '../CardFace' not in html, 'bundled cardface reference left'

# J. inline the route graph (routes.json, built by finalize_routes.py).
routes = (BASE / "routes.json").read_text(encoding="utf-8")
assert "</script" not in routes, "routes json must not contain </script"
html = sub_once(r'/\*__METRO_ROUTES__\*/null', lambda _: routes, html, "routes json")

# J2. inline the Beijing schematic line map (线路图, RMP Gallery Beijing,
# rendered with the RMP app; see beijing/NOTES.md). This is the SECOND
# Beijing map: beijing/map.svg stays the 配线图 (track layout). The
# 417 stations in stations-line.json are the 418 app stations minus
# 红庙 (drawn on neither map and in no route). The 3 Line 18 stations
# are drawn on the SVG but are NOT in stations-line.json (not in the
# shared routes.json Line 18 route — searchable-but-unroutable otherwise).
import json as _json
bj_line_stations = (BASE / "beijing" / "stations-line.json").read_text(encoding="utf-8")
assert "</script" not in bj_line_stations, "bj line stations json must not contain </script"
# B20 (user 2026-12-17 bug: Beijing 线路图下载失败 on device):
# the Beijing line map is bundled again. It is the default city's
# schematic and only ~61 KB gzipped in the IPA, so viewing/export
# must never depend on jsDelivr/GitHub reachability from China.
# Other cities stay on-demand. JSON-encode so quotes/newlines in
# the SVG cannot break the inline script.
bj_line_map = (BASE / "beijing" / "map-line.svg").read_text(encoding="utf-8")
assert "</script" not in bj_line_map, "bj line map must not contain </script"
assert 'id="svg8"' in bj_line_map, "bj line map root id"
html = sub_once(r'/\*__BJ_LINE_MAP__\*/""', lambda _: _json.dumps(bj_line_map, ensure_ascii=False), html, "bj line map svg (B20: bundled seed)")
html = sub_once(r'/\*__BJ_LINE_STATIONS__\*/\[\]', lambda _: bj_line_stations, html, "bj line stations json")
bj_plan_stations = (BASE / "beijing" / "stations-plan.json").read_text(encoding="utf-8")
assert "</script" not in bj_plan_stations
html = sub_once(r'/\*__BJ_PLAN_STATIONS__\*/\[\]', lambda _: bj_plan_stations, html, "bj plan stations json")

# K. inline the Shenyang Metro data (6 operating lines, no Line 6).
# stations/routes are precomputed from Wikipedia line tables (see
# shenyang/NOTES.md); the map is the user's JPG wrapped in an SVG so
# svg-pan-zoom can pan/zoom it like the Beijing vector map.
import json as _json
sy_stations = (BASE / "shenyang" / "stations.json").read_text(encoding="utf-8")
sy_routes = (BASE / "shenyang" / "routes.json").read_text(encoding="utf-8")
sy_logo_b64 = (BASE / "shenyang" / "logo.b64").read_text(encoding="utf-8").strip()
assert "</script" not in sy_stations, "sy stations json must not contain </script"
assert "</script" not in sy_routes, "sy routes json must not contain </script"
html = sub_once(r'/\*__SY_STATIONS__\*/\[\]', lambda _: sy_stations, html, "sy stations json")
html = sub_once(r'/\*__SY_ROUTES__\*/null', lambda _: sy_routes, html, "sy routes json")
html = sub_once(r'/\*__SY_MAP__\*/""', lambda _: '""', html, "sy map svg (26E126 J: on-demand, no longer bundled)")
html = sub_once(r'/\*__SY_LOGO__\*/', lambda _: sy_logo_b64, html, "sy logo")

# L. inline the virtual-transfer data + walking icon (Beijing).
# transfers.json is hand-maintained (Wikipedia 转乘站); the icon is the
# user's walking pictogram with its white background made transparent.
transfers = (BASE / "transfers.json").read_text(encoding="utf-8")
walk_b64 = (BASE / "walk-icon.b64").read_text(encoding="utf-8").strip()
assert "</script" not in transfers, "transfers json must not contain </script"
html = sub_once(r'/\*__METRO_TRANSFERS__\*/\{\}', lambda _: transfers, html, "transfers json")
# L1. Beijing per-pair transfer-time estimates are no longer
# inlined or distributed (2026-12-10). The template placeholder
# /*__BJ_TRANSFER_TIMES__*/{} is replaced with an empty object;
# the page then falls back to the generic transfer time /
# transfers.json walkMin / measured transfer-dist, with no
# fabricated per-pair figure.
html = sub_once(r'/\*__BJ_TRANSFER_TIMES__\*/\{\}', lambda _: '{}', html, "bj transfer times json (removed, empty)")
# L1b (26E123). inline the Beijing MEASURED transfer distances
# (user's infographic parse, confirmed entries only; see
# transfer-dist-bj.json) and the virtual-transfer entrance guidance
# (vt-exits-bj.json). Display-only data.
bj_dist = (BASE / "transfer-dist-bj.json").read_text(encoding="utf-8")
assert "</script" not in bj_dist, "bj transfer dist json must not contain </script"
html = sub_once(r'/\*__BJ_TRANSFER_DIST__\*/\{\}', lambda _: bj_dist, html, "bj transfer dist json")
bj_form = (BASE / "transfer-form-bj.json").read_text(encoding="utf-8")
assert "</script" not in bj_form, "bj transfer form json must not contain </script"
html = sub_once(r'/\*__BJ_TRANSFER_FORM__\*/\{\}', lambda _: bj_form, html, "bj transfer form json")
bj_vtx = (BASE / "vt-exits-bj.json").read_text(encoding="utf-8")
assert "</script" not in bj_vtx, "bj vt exits json must not contain </script"
sh_dist = (BASE / "transfer-dist-sh.json").read_text(encoding="utf-8")
assert "</script" not in sh_dist, "sh transfer dist json must not contain </script"
html = sub_once(r'/\*__SH_TRANSFER_DIST__\*/\{\}', lambda _: sh_dist, html, "sh transfer dist json")
sh_form = (BASE / "transfer-form-sh.json").read_text(encoding="utf-8")
assert "</script" not in sh_form, "sh transfer form json must not contain </script"
html = sub_once(r'/\*__SH_TRANSFER_FORM__\*/\{\}', lambda _: sh_form, html, "sh transfer form json")
html = sub_once(r'/\*__BJ_VT_EXITS__\*/\[\]', lambda _: bj_vtx, html, "bj vt exits json")
# L1c (26E126). inline the Line 1 transfer-carriage tips (user's
# verbatim 2026-11-24 data, 11 interchanges; see
# transfer-carriage-bj.json + ~/workspace/line1-transfer-carriage/SOURCE.md).
# Display-only data.
bj_car = (BASE / "transfer-carriage-bj.json").read_text(encoding="utf-8")
assert "</script" not in bj_car, "bj transfer carriage json must not contain </script"
html = sub_once(r'/\*__BJ_TRANSFER_CARRIAGE__\*/\{\}', lambda _: bj_car, html, "bj transfer carriage json")
# L1d (26E126). inline the Beijing fastest-exit-doors data (user's
# 2026-11-24 CSVs, 129 rows, cross-refs resolved at build time; see
# transfer-doors-bj.json + ~/workspace/transfer-doors/SOURCE.md and
# build-doors.js). Display-only data.
bj_door = (BASE / "transfer-doors-bj.json").read_text(encoding="utf-8")
assert "</script" not in bj_door, "bj transfer doors json must not contain </script"
html = sub_once(r'/\*__BJ_TRANSFER_DOORS__\*/\{\}', lambda _: bj_door, html, "bj transfer doors json")
# L1e. inline the Beijing official inter-station distances
# (bjmoa.cn 路网车站站间距信息， harvested 2026-12-02; see
# distances/bj.json + ~/workspace/bjmoa-distances/COVERAGE.md).
# segKm/edgeKm sum these for Beijing fares when complete.
bj_distances = (BASE / "distances" / "bj.json").read_text(encoding="utf-8")
assert "</script" not in bj_distances, "bj distances json must not contain </script"
html = sub_once(r'/\*__BJ_DISTANCES__\*/\{\}', lambda _: bj_distances, html, "bj distances json")
html = sub_once(r'/\*__WALK_ICON__\*/', lambda _: walk_b64, html, "walk icon")
walk_ink_b64 = (BASE / "walk-icon-ink.b64").read_text(encoding="utf-8").strip()
html = sub_once(r'/\*__WALK_ICON_INK__\*/', lambda _: walk_ink_b64, html, "walk icon ink")
traveler_b64 = (BASE / "traveler-icon.b64").read_text(encoding="utf-8").strip()
traveler_ink_b64 = (BASE / "traveler-icon-ink.b64").read_text(encoding="utf-8").strip()
html = sub_once(r'/\*__TRAVELER_ICON__\*/', lambda _: traveler_b64, html, "traveler icon")
html = sub_once(r'/\*__TRAVELER_ICON_INK__\*/', lambda _: traveler_ink_b64, html, "traveler icon ink")
pin_b64 = (BASE / "pin-icon.b64").read_text(encoding="utf-8").strip()
pin_ink_b64 = (BASE / "pin-icon-ink.b64").read_text(encoding="utf-8").strip()
html = sub_once(r'/\*__PIN_ICON__\*/', lambda _: pin_b64, html, "pin icon")
html = sub_once(r'/\*__PIN_ICON_INK__\*/', lambda _: pin_ink_b64, html, "pin icon ink")
fare_b64 = (BASE / "wallet-icon.b64").read_text(encoding="utf-8").strip()
html = sub_once(r'/\*__FARE_ICON__\*/', lambda _: fare_b64, html, "fare icon")

# L2. inline the per-city virtual-transfer data (same format as Beijing's
# transfers.json; each file is hand-maintained — see TRANSFERS-NOTES.md).
# Empty {} when a city has no verified virtual transfer. Chongqing's
# researched pairs (歇台子/玉带山/观音桥/杨家坪） are NOT wired yet
# (玉带山 passage expiry risk — re-check before wiring); its file is {}. 
sy_transfers = (BASE / "shenyang" / "transfers.json").read_text(encoding="utf-8")
sh_transfers = (BASE / "shanghai" / "transfers.json").read_text(encoding="utf-8")
hb_transfers = (BASE / "harbin" / "transfers.json").read_text(encoding="utf-8")
dl_transfers = (BASE / "dalian" / "transfers.json").read_text(encoding="utf-8")
jh_transfers = (BASE / "jinhua" / "transfers.json").read_text(encoding="utf-8")
cz_transfers = (BASE / "changzhou" / "transfers.json").read_text(encoding="utf-8")
cq_transfers = (BASE / "chongqing" / "transfers.json").read_text(encoding="utf-8")
sz_transfers = (BASE / "shenzhen" / "transfers.json").read_text(encoding="utf-8")
gz_transfers = (BASE / "guangzhou" / "transfers.json").read_text(encoding="utf-8")
nj_transfers = (BASE / "nanjing" / "transfers.json").read_text(encoding="utf-8")
wh_transfers = (BASE / "wuhan" / "transfers.json").read_text(encoding="utf-8")
hz_transfers = (BASE / "hangzhou" / "transfers.json").read_text(encoding="utf-8")
zz_transfers = (BASE / "zhengzhou" / "transfers.json").read_text(encoding="utf-8")
xa_transfers = (BASE / "xian" / "transfers.json").read_text(encoding="utf-8")
su_transfers = (BASE / "suzhou" / "transfers.json").read_text(encoding="utf-8")
hf_transfers = (BASE / "hefei" / "transfers.json").read_text(encoding="utf-8")
jn_transfers = (BASE / "jinan" / "transfers.json").read_text(encoding="utf-8")
cs_transfers = (BASE / "changsha" / "transfers.json").read_text(encoding="utf-8")
fz_transfers = (BASE / "fuzhou" / "transfers.json").read_text(encoding="utf-8")
km_transfers = (BASE / "kunming" / "transfers.json").read_text(encoding="utf-8")
nc_transfers = (BASE / "nanchang" / "transfers.json").read_text(encoding="utf-8")
tj_transfers = (BASE / "tianjin" / "transfers.json").read_text(encoding="utf-8")
for _t in (sy_transfers, sh_transfers, hb_transfers, dl_transfers, jh_transfers, cz_transfers, cq_transfers, sz_transfers, gz_transfers, nj_transfers, wh_transfers, hz_transfers, zz_transfers, xa_transfers, su_transfers, hf_transfers, jn_transfers, cs_transfers, fz_transfers, km_transfers, nc_transfers, tj_transfers):
    assert "</script" not in _t, "per-city transfers json must not contain </script"
html = sub_once(r'/\*__SY_TRANSFERS__\*/\{\}', lambda _: sy_transfers, html, "sy transfers json")
html = sub_once(r'/\*__SH_TRANSFERS__\*/\{\}', lambda _: sh_transfers, html, "sh transfers json")
html = sub_once(r'/\*__HB_TRANSFERS__\*/\{\}', lambda _: hb_transfers, html, "hb transfers json")
html = sub_once(r'/\*__DL_TRANSFERS__\*/\{\}', lambda _: dl_transfers, html, "dl transfers json")
html = sub_once(r'/\*__JH_TRANSFERS__\*/\{\}', lambda _: jh_transfers, html, "jh transfers json")
html = sub_once(r'/\*__CZ_TRANSFERS__\*/\{\}', lambda _: cz_transfers, html, "cz transfers json")
html = sub_once(r'/\*__CQ_TRANSFERS__\*/\{\}', lambda _: cq_transfers, html, "cq transfers json")
# Shenzhen virtual transfers (26E124): 福田口岸 4<->10 is an
# out-of-gate transfer (user's first-hand report) — modelled in
# shenzhen/transfers.json with NO dist and NO walkMin (no measured
# source; the engine's standard transfer penalty applies). 湖贝 /
# 红岭南 stay unbuilt — counterparts + distances unverified.
html = sub_once(r'/\*__SZ_TRANSFERS__\*/\{\}', lambda _: sz_transfers, html, "sz transfers json")
# Guangzhou virtual transfers (26F128): the operator's three official
# out-of-gate transfers — 广州塔 3<->APM, 林和西 3<->APM, 五羊邨 5<->10 —
# modelled in guangzhou/transfers.json like 福田口岸 (no dist/walkMin;
# the engine's standard transfer penalty applies). 琶洲 8<->11 stays
# in-station: two sources conflict, not decided (see guangzhou-city
# SOURCES.md).
html = sub_once(r'/\*__GZ_TRANSFERS__\*/\{\}', lambda _: gz_transfers, html, "gz transfers json")
# Nanjing virtual transfer (26F129): 竹山路 1<->5 is an out-of-gate
# walk transfer that bills CONTINUOUSLY （连续计费， see the nj branch
# of routeFare in template.html) — modelled in nanjing/transfers.json
# with NO dist and NO walkMin (no published measured value; the
# engine's standard transfer penalty applies to the time only).
html = sub_once(r'/\*__NJ_TRANSFERS__\*/\{\}', lambda _: nj_transfers, html, "nj transfers json")
# Wuhan virtual transfers (26F129): 8 official out-of-gate pairs
# (operator fare rules + 2025-07-31 announcement, triple-verified in
# the data package) — modelled in wuhan/transfers.json with NO dist
# and NO walkMin (no published measured value; the engine's standard
# transfer penalty applies to the time only). All 8 bill
# CONTINUOUSLY (30 min window, 45 min at 汉口火车站<->汉口站北广场） —
# see the wh branch of routeFare in template.html.
html = sub_once(r'/\*__WH_TRANSFERS__\*/\{\}', lambda _: wh_transfers, html, "wh transfers json")
# Hangzhou corridor transfer (26F129): 火车东站 (Lines 1/4) <-> 火车东
# 站（东广场） (Lines 6/19) is an in-station corridor pair (RMP
# gzmtr-virtual-int edge; the package models it as non-exit) —
# modelled in hangzhou/transfers.json with corridor:true and NO
# walkMin (unverified; standard penalty applies to the time only).
html = sub_once(r'/\*__HZ_TRANSFERS__\*/\{\}', lambda _: hz_transfers, html, "hz transfers json")
# Zhengzhou has no virtual transfers — transfers.json is {}.
html = sub_once(r'/\*__ZZ_TRANSFERS__\*/\{\}', lambda _: zz_transfers, html, "zz transfers json")
html = sub_once(r'/\*__XA_TRANSFERS__\*/\{\}', lambda _: xa_transfers, html, "xa transfers json")
html = sub_once(r'/\*__SU_TRANSFERS__\*/\{\}', lambda _: su_transfers, html, "su transfers json")
html = sub_once(r'/\*__HF_TRANSFERS__\*/\{\}', lambda _: hf_transfers, html, "hf transfers json")
html = sub_once(r'/\*__JN_TRANSFERS__\*/\{\}', lambda _: jn_transfers, html, "jn transfers json")
html = sub_once(r'/\*__CS_TRANSFERS__\*/\{\}', lambda _: cs_transfers, html, "cs transfers json")
html = sub_once(r'/\*__FZ_TRANSFERS__\*/\{\}', lambda _: fz_transfers, html, "fz transfers json")
html = sub_once(r'/\*__KM_TRANSFERS__\*/\{\}', lambda _: km_transfers, html, "km transfers json")
html = sub_once(r'/\*__NC_TRANSFERS__\*/\{\}', lambda _: nc_transfers, html, "nc transfers json")
# Tianjin virtual transfer (26G141): 天津大学六里台 7<->8 is an out-of-gate
# transfer (the connecting walkway is due 2027; card/app fares bill
# CONTINUOUSLY within 30 min — the interval-count fare already sums
# both legs, see the tj branch of routeFare in template.html) —
# modelled in tianjin/transfers.json with NO dist and NO walkMin
# (no published measured value; the engine's standard transfer
# penalty applies to the time only).
html = sub_once(r'/\*__TJ_TRANSFERS__\*/\{\}', lambda _: tj_transfers, html, "tj transfers json")

# M. inline the per-city splash (launch) images.
# BJ splash = the native LaunchScreen image (app/splash.b64, Beijing 北京/配线查询);
# SY splash = the user's Shenyang 沈阳/配线查询 image (web/shenyang/splash.b64).
bj_splash_b64 = (BASE.parent / "app" / "splash.b64").read_text(encoding="utf-8").strip()
sy_splash_b64 = (BASE / "shenyang" / "splash.b64").read_text(encoding="utf-8").strip()
html = sub_once(r'/\*__BJ_SPLASH__\*/', lambda _: bj_splash_b64, html, "bj splash")
html = sub_once(r'/\*__SY_SPLASH__\*/', lambda _: sy_splash_b64, html, "sy splash")
bj_splash_dark_b64 = (BASE.parent / "app" / "splash-dark.b64").read_text(encoding="utf-8").strip()
sy_splash_dark_b64 = (BASE / "shenyang" / "splash-dark.b64").read_text(encoding="utf-8").strip()
html = sub_once(r'/\*__BJ_SPLASH_DARK__\*/', lambda _: bj_splash_dark_b64, html, "bj splash dark")
html = sub_once(r'/\*__SY_SPLASH_DARK__\*/', lambda _: sy_splash_dark_b64, html, "sy splash dark")

# Universal launch splash (26D100): one pair for the whole app,
# picked by dark/light only (app/splash-st.b64 / splash-st-dark.b64,
# the same source files build.sh decodes into the bundle).
st_splash_b64 = (BASE.parent / "app" / "splash-st.b64").read_text(encoding="utf-8").strip()
st_splash_dark_b64 = (BASE.parent / "app" / "splash-st-dark.b64").read_text(encoding="utf-8").strip()
html = sub_once(r'/\*__ST_SPLASH__\*/', lambda _: st_splash_b64, html, "st splash")
html = sub_once(r'/\*__ST_SPLASH_DARK__\*/', lambda _: st_splash_dark_b64, html, "st splash dark")
ipad_splash_b64 = (BASE.parent / "app" / "splash-ipad.b64").read_text(encoding="utf-8").strip()
ipad_splash_dark_b64 = (BASE.parent / "app" / "splash-ipad-dark.b64").read_text(encoding="utf-8").strip()
html = sub_once(r'/\*__IPAD_SPLASH__\*/', lambda _: ipad_splash_b64, html, "ipad splash")
html = sub_once(r'/\*__IPAD_SPLASH_DARK__\*/', lambda _: ipad_splash_dark_b64, html, "ipad splash dark")
# iPad portrait posters (2026-12-18 user pair).
ipad_portrait_splash_b64 = (BASE.parent / "app" / "splash-ipad-portrait.b64").read_text(encoding="utf-8").strip()
ipad_portrait_splash_dark_b64 = (BASE.parent / "app" / "splash-ipad-portrait-dark.b64").read_text(encoding="utf-8").strip()
html = sub_once(r'/\*__IPAD_PORTRAIT_SPLASH__\*/', lambda _: ipad_portrait_splash_b64, html, "ipad portrait splash")
html = sub_once(r'/\*__IPAD_PORTRAIT_SPLASH_DARK__\*/', lambda _: ipad_portrait_splash_dark_b64, html, "ipad portrait splash dark")
# iPhone Duo inner-screen portrait posters (2026-12-18 user pair).
duo_inner_portrait_splash_b64 = (BASE.parent / "app" / "splash-duo-inner-portrait.b64").read_text(encoding="utf-8").strip()
duo_inner_portrait_splash_dark_b64 = (BASE.parent / "app" / "splash-duo-inner-portrait-dark.b64").read_text(encoding="utf-8").strip()
html = sub_once(r'/\*__DUO_INNER_PORTRAIT_SPLASH__\*/', lambda _: duo_inner_portrait_splash_b64, html, "duo inner portrait splash")
html = sub_once(r'/\*__DUO_INNER_PORTRAIT_SPLASH_DARK__\*/', lambda _: duo_inner_portrait_splash_dark_b64, html, "duo inner portrait splash dark")
# iPhone Duo outer-screen posters (2026-12-17 user pair); the
# unfolded inner screen reuses the iPad pair above.
duo_outer_splash_b64 = (BASE.parent / "app" / "splash-duo-outer.b64").read_text(encoding="utf-8").strip()
duo_outer_splash_dark_b64 = (BASE.parent / "app" / "splash-duo-outer-dark.b64").read_text(encoding="utf-8").strip()
html = sub_once(r'/\*__DUO_OUTER_SPLASH__\*/', lambda _: duo_outer_splash_b64, html, "duo outer splash")
html = sub_once(r'/\*__DUO_OUTER_SPLASH_DARK__\*/', lambda _: duo_outer_splash_dark_b64, html, "duo outer splash dark")
# C71 pink window splash pair (supplied light/dark posters;
# same app/*.b64 sources build.sh decodes for the native splash).
dec26_pink_splash_b64 = (BASE.parent / "app" / "splash-dec26-pink.b64").read_text(encoding="utf-8").strip()
dec26_pink_splash_dark_b64 = (BASE.parent / "app" / "splash-dec26-pink-dark.b64").read_text(encoding="utf-8").strip()
html = sub_once(r'/\*__DEC26_PINK_SPLASH__\*/', lambda _: dec26_pink_splash_b64, html, "dec26 pink splash")
html = sub_once(r'/\*__DEC26_PINK_SPLASH_DARK__\*/', lambda _: dec26_pink_splash_dark_b64, html, "dec26 pink splash dark")

# 26F128: the Siri settings-row icon inline is gone with the Siri
# Shortcuts feature (the placeholders left the template too).

# Depart-time button icon (26E127 fix 11): the user's walking-person
# artwork as a luminance→alpha template pair (app/depart-icon.b64
# black figure for light mode / depart-icon-dark.b64 white figure for
# dark mode), swapped by theme in the page.
depart_icon_b64 = (BASE.parent / "app" / "depart-icon.b64").read_text(encoding="utf-8").strip()
depart_icon_dark_b64 = (BASE.parent / "app" / "depart-icon-dark.b64").read_text(encoding="utf-8").strip()
html = sub_once(r'/\*__DEPART_ICON__\*/', lambda _: depart_icon_b64, html, "depart icon")
html = sub_once(r'/\*__DEPART_ICON_DARK__\*/', lambda _: depart_icon_dark_b64, html, "depart icon dark")

# Appearance settings-row icon (26D103): the user's contrast-glyph
# (app/appearance-icon.b64); a single variant used in both light
# and dark themes. 26F129 E: regenerated as an RGBA template
# (alpha = the glyph's luminance) — the old grayscale file had
# no alpha channel, so the CSS mask rendered a solid square.
appearance_icon_b64 = (BASE.parent / "app" / "appearance-icon.b64").read_text(encoding="utf-8").strip()
html = sub_once(r'/\*__APPEARANCE_ICON__\*/', lambda _: appearance_icon_b64, html, "appearance icon")

# N. inline the transit-app icons (App Store artwork, 120x120 PNG,
# rounded corners, transparent background; see web/*-icon.b64).
# Beijing Yikatong / Shenyang Shengjing Tong / Shanghai Metro大都会.
ykt_b64 = (BASE / "yikatong-icon.b64").read_text(encoding="utf-8").strip()
sjt_b64 = (BASE / "shengjingtong-icon.b64").read_text(encoding="utf-8").strip()
mddh_b64 = (BASE / "metrodaduhui-icon.b64").read_text(encoding="utf-8").strip()
hbct_b64 = (BASE / "harbinchengshitong-icon.b64").read_text(encoding="utf-8").strip()
dljt_b64 = (BASE / "dalianjiaotong-icon.b64").read_text(encoding="utf-8").strip()
rwx_b64 = (BASE / "renwoxing-icon.b64").read_text(encoding="utf-8").strip()
czm_b64 = (BASE / "czmetro-icon.b64").read_text(encoding="utf-8").strip()
ycx_b64 = (BASE / "yuchangxing-icon.b64").read_text(encoding="utf-8").strip()
cce_b64 = (BASE / "ccmetro-icon.b64").read_text(encoding="utf-8").strip()
html = sub_once(r'/\*__YKT_ICON__\*/', lambda _: ykt_b64, html, "yikatong icon")
html = sub_once(r'/\*__SJT_ICON__\*/', lambda _: sjt_b64, html, "shengjingtong icon")
html = sub_once(r'/\*__MDDH_ICON__\*/', lambda _: mddh_b64, html, "metrodaduhui icon")
html = sub_once(r'/\*__HBCT_ICON__\*/', lambda _: hbct_b64, html, "harbin city pass icon")
html = sub_once(r'/\*__DLJT_ICON__\*/', lambda _: dljt_b64, html, "dalian traffic icon")
html = sub_once(r'/\*__RWX_ICON__\*/', lambda _: rwx_b64, html, "renwoxing icon")
html = sub_once(r'/\*__CZM_ICON__\*/', lambda _: czm_b64, html, "changzhou metro icon")
html = sub_once(r'/\*__YCX_ICON__\*/', lambda _: ycx_b64, html, "yuchangxing icon")
html = sub_once(r'/\*__CCE_ICON__\*/', lambda _: cce_b64, html, "changchun e-travel icon")
szm_b64 = (BASE / "szmetro-icon.b64").read_text(encoding="utf-8").strip()
qdm_b64 = (BASE / "qdmetro-icon.b64").read_text(encoding="utf-8").strip()
html = sub_once(r'/\*__SZM_ICON__\*/', lambda _: szm_b64, html, "shenzhen metro app icon")
html = sub_once(r'/\*__QDM_ICON__\*/', lambda _: qdm_b64, html, "qingdao metro app icon")
sjzm_icon_path = BASE / "sjzmetro-icon.b64"
if sjzm_icon_path.exists():
    sjzm_b64 = sjzm_icon_path.read_text(encoding="utf-8").strip()
    html = sub_once(r'/\*__SJZM_ICON__\*/', lambda _: sjzm_b64, html, "shijiazhuang metro app icon")
# 26E116: Tianjin Metro official app icon + Wuxi 码上行 app icon
# (App Store artwork, 120x120 rounded-corner PNG, same treatment as
# the SJZ icon; substitute only when the file exists).
tjm_icon_path = BASE / "tjmetro-icon.b64"
if tjm_icon_path.exists():
    tjm_b64 = tjm_icon_path.read_text(encoding="utf-8").strip()
    html = sub_once(r'/\*__TJM_ICON__\*/', lambda _: tjm_b64, html, "tianjin metro app icon")
msx_icon_path = BASE / "mashangxing-icon.b64"
if msx_icon_path.exists():
    msx_b64 = msx_icon_path.read_text(encoding="utf-8").strip()
    html = sub_once(r'/\*__MSX_ICON__\*/', lambda _: msx_b64, html, "mashangxing app icon")
# 26F132: transit-app icons for the 13 cities added after 26E127
# (App Store artwork via iTunes Lookup, 120x120 PNG; same
# conditional treatment — a missing file leaves the pill
# label-only, guarded in the web's transitIcon()).
for _tok, _file, _label in [
    ("LYX_ICON", "luoyixing-icon.b64", "luoyixing app icon"),
    ("GZM_ICON", "gzmetro-icon.b64", "guangzhou metro app icon"),
    ("NJM_ICON", "njmetro-icon.b64", "nanjing metro app icon"),
    ("WHM_ICON", "whmetro-icon.b64", "wuhan metro app icon"),
    ("HZM_ICON", "hzmetro-icon.b64", "hangzhou metro app icon"),
    ("ZZM_ICON", "zzmetro-icon.b64", "zhengzhou metro app icon"),
    ("XAM_ICON", "xametro-icon.b64", "xian metro app icon"),
    ("SUM_ICON", "sumetro-icon.b64", "suzhou metro app icon"),
    ("HFM_ICON", "hfmetro-icon.b64", "hefei metro app icon"),
    ("JNM_ICON", "jnmetro-icon.b64", "jinan metro app icon"),
    ("CSM_ICON", "csmetro-icon.b64", "changsha metro app icon"),
    ("KMM_ICON", "kmmetro-icon.b64", "kunming metro app icon"),
    ("NCM_ICON", "ncmetro-icon.b64", "nanchang metro app icon"),
    ("HKM_ICON", "hkmetro-icon.b64", "hong kong metro app icon"),
    ("XZM_ICON", "xzmetro-icon.b64", "xuzhou metro app icon"),
    ("XMM_ICON", "xmmetro-icon.b64", "xiamen metro app icon"),
    ("WUHUM_ICON", "wuhumetro-icon.b64", "wuhu metro app icon"),
    ("WZM_ICON", "wzmetro-icon.b64", "wenzhou metro app icon"),
    ("WLMQM_ICON", "wlmqmetro-icon.b64", "urumqi metro app icon"),
    ("SXM_ICON", "sxmetro-icon.b64", "shaoxing metro app icon"),
    ("NBM_ICON", "nbmetro-icon.b64", "ningbo metro app icon"),
    ("NNM_ICON", "nnmetro-icon.b64", "nanning metro app icon"),
    ("GYM_ICON", "gymetro-icon.b64", "guiyang metro app icon"),
    ("FSM_ICON", "fsmetro-icon.b64", "foshan metro app icon"),
    ("CHUZHOUM_ICON", "chuzhoumetro-icon.b64", "chuzhou metro app icon"),
]:
    _p = BASE / _file
    if _p.exists():
        _b64 = _p.read_text(encoding="utf-8").strip()
        html = sub_once(r'/\*__' + _tok + r'__\*/', lambda _m, _v=_b64: _v, html, _label)

# O. inline the Shanghai Metro data (22 operating lines, 413 stations).
# Same pattern as Shenyang (step K): precomputed stations/routes from
# the Shanghai dataset (see shanghai/NOTES.md); the map is the user's
# JPG wrapped in an SVG so svg-pan-zoom can pan/zoom it; the logo is
# cropped from the map's top-left corner; the splash is the user's
# 上海/配线查询 image (shanghai/splash.b64).
sh_stations = (BASE / "shanghai" / "stations.json").read_text(encoding="utf-8")
sh_routes = (BASE / "shanghai" / "routes.json").read_text(encoding="utf-8")
sh_logo_b64 = (BASE / "shanghai" / "logo.b64").read_text(encoding="utf-8").strip()
sh_splash_b64 = (BASE / "shanghai" / "splash.b64").read_text(encoding="utf-8").strip()
assert "</script" not in sh_stations, "sh stations json must not contain </script"
assert "</script" not in sh_routes, "sh routes json must not contain </script"
html = sub_once(r'/\*__SH_STATIONS__\*/\[\]', lambda _: sh_stations, html, "sh stations json")
html = sub_once(r'/\*__SH_ROUTES__\*/null', lambda _: sh_routes, html, "sh routes json")
html = sub_once(r'/\*__SH_MAP__\*/""', lambda _: '""', html, "sh map svg (26E126 J: on-demand, no longer bundled)")
html = sub_once(r'/\*__SH_LOGO__\*/', lambda _: sh_logo_b64, html, "sh logo")
html = sub_once(r'/\*__SH_SPLASH__\*/', lambda _: sh_splash_b64, html, "sh splash")
sh_splash_dark_b64 = (BASE / "shanghai" / "splash-dark.b64").read_text(encoding="utf-8").strip()
html = sub_once(r'/\*__SH_SPLASH_DARK__\*/', lambda _: sh_splash_dark_b64, html, "sh splash dark")

# Q. inline the Harbin Metro data (3 operating lines, 73 stations).
# Same pattern as Shenyang/Shanghai (steps K/O): precomputed stations/routes
# from the user's 2026.08 Metro Pro map (see harbin/NOTES.md); the map is
# the user's JPG wrapped in an SVG so svg-pan-zoom can pan/zoom it; the logo
# is cropped from the map's title box; the splash is the user's 哈尔滨/配线查询
# image (harbin/splash.b64, from splash-user.jpg).
hb_stations = (BASE / "harbin" / "stations.json").read_text(encoding="utf-8")
hb_routes = (BASE / "harbin" / "routes.json").read_text(encoding="utf-8")
hb_logo_b64 = (BASE / "harbin" / "logo.b64").read_text(encoding="utf-8").strip()
hb_splash_b64 = (BASE / "harbin" / "splash.b64").read_text(encoding="utf-8").strip()
assert "</script" not in hb_stations, "hb stations json must not contain </script"
assert "</script" not in hb_routes, "hb routes json must not contain </script"
html = sub_once(r'/\*__HB_STATIONS__\*/\[\]', lambda _: hb_stations, html, "hb stations json")
html = sub_once(r'/\*__HB_ROUTES__\*/null', lambda _: hb_routes, html, "hb routes json")
html = sub_once(r'/\*__HB_MAP__\*/""', lambda _: '""', html, "hb map svg (26E126 J: on-demand, no longer bundled)")
html = sub_once(r'/\*__HB_LOGO__\*/', lambda _: hb_logo_b64, html, "hb logo")
html = sub_once(r'/\*__HB_SPLASH__\*/', lambda _: hb_splash_b64, html, "hb splash")
hb_splash_dark_b64 = (BASE / "harbin" / "splash-dark.b64").read_text(encoding="utf-8").strip()
html = sub_once(r'/\*__HB_SPLASH_DARK__\*/', lambda _: hb_splash_dark_b64, html, "hb splash dark")

# R. inline the Dalian Metro data (6 operating lines, 100 stations).
# Same pattern as Shenyang/Shanghai/Harbin (steps K/O/Q): precomputed
# stations/routes from the user's Rail Map Painter map (see dalian/NOTES-dl.md);
# the map is the user's JPG wrapped in an SVG so svg-pan-zoom can pan/zoom it;
# the logo is the official Dalian Metro mark (Wikimedia, blue circle-D-Z);
# the splash is the user's 大连/配线查询 image (dalian/splash.b64, from
# splash-user.jpg). Line 3 branch is a separate "3B" line (not a loop).
dl_stations = (BASE / "dalian" / "stations.json").read_text(encoding="utf-8")
dl_routes = (BASE / "dalian" / "routes.json").read_text(encoding="utf-8")
dl_logo_b64 = (BASE / "dalian" / "logo.b64").read_text(encoding="utf-8").strip()
dl_splash_b64 = (BASE / "dalian" / "splash.b64").read_text(encoding="utf-8").strip()
assert "</script" not in dl_stations, "dl stations json must not contain </script"
assert "</script" not in dl_routes, "dl routes json must not contain </script"
html = sub_once(r'/\*__DL_STATIONS__\*/\[\]', lambda _: dl_stations, html, "dl stations json")
html = sub_once(r'/\*__DL_ROUTES__\*/null', lambda _: dl_routes, html, "dl routes json")
html = sub_once(r'/\*__DL_MAP__\*/""', lambda _: '""', html, "dl map svg (26E126 J: on-demand, no longer bundled)")
html = sub_once(r'/\*__DL_LOGO__\*/', lambda _: dl_logo_b64, html, "dl logo")
html = sub_once(r'/\*__DL_SPLASH__\*/', lambda _: dl_splash_b64, html, "dl splash")
dl_splash_dark_b64 = (BASE / "dalian" / "splash-dark.b64").read_text(encoding="utf-8").strip()
html = sub_once(r'/\*__DL_SPLASH_DARK__\*/', lambda _: dl_splash_dark_b64, html, "dl splash dark")

# S. inline the Jinhua Rail Transit data (Jinyi East Line, 2 routes, 29 stations).
# Same pattern as Harbin/Dalian: precomputed stations/routes from the user's
# ink-wash map (see jinhua/NOTES.md); the logo is the official mark
# (Wikimedia); the splash is the user's real image (web/jinhua/splash.b64).
jh_stations = (BASE / "jinhua" / "stations.json").read_text(encoding="utf-8")
jh_routes = (BASE / "jinhua" / "routes.json").read_text(encoding="utf-8")
jh_logo_b64 = (BASE / "jinhua" / "logo.b64").read_text(encoding="utf-8").strip()
jh_splash_b64 = (BASE / "jinhua" / "splash.b64").read_text(encoding="utf-8").strip()
assert "</script" not in jh_stations, "jh stations json must not contain </script"
assert "</script" not in jh_routes, "jh routes json must not contain </script"
html = sub_once(r'/\*__JH_STATIONS__\*/\[\]', lambda _: jh_stations, html, "jh stations json")
html = sub_once(r'/\*__JH_ROUTES__\*/null', lambda _: jh_routes, html, "jh routes json")
html = sub_once(r'/\*__JH_MAP__\*/""', lambda _: '""', html, "jh map svg (26E126 J: on-demand, no longer bundled)")
html = sub_once(r'/\*__JH_LOGO__\*/', lambda _: jh_logo_b64, html, "jh logo")
html = sub_once(r'/\*__JH_SPLASH__\*/', lambda _: jh_splash_b64, html, "jh splash")
jh_splash_dark_b64 = (BASE / "jinhua" / "splash-dark.b64").read_text(encoding="utf-8").strip()
html = sub_once(r'/\*__JH_SPLASH_DARK__\*/', lambda _: jh_splash_dark_b64, html, "jh splash dark")

# S2. inline the Changzhou Metro data (2 operating lines, 43 stations).
# Same pattern as Jinhua: precomputed stations/routes from the user's
# schematic map (see changzhou/NOTES.md); Lines 5/6 are drawn on the map
# but under construction and are NOT in the data files.
cz_stations = (BASE / "changzhou" / "stations.json").read_text(encoding="utf-8")
cz_routes = (BASE / "changzhou" / "routes.json").read_text(encoding="utf-8")
cz_logo_b64 = (BASE / "changzhou" / "logo.b64").read_text(encoding="utf-8").strip()
cz_splash_b64 = (BASE / "changzhou" / "splash.b64").read_text(encoding="utf-8").strip()
assert "</script" not in cz_stations, "cz stations json must not contain </script"
assert "</script" not in cz_routes, "cz routes json must not contain </script"
html = sub_once(r'/\*__CZ_STATIONS__\*/\[\]', lambda _: cz_stations, html, "cz stations json")
html = sub_once(r'/\*__CZ_ROUTES__\*/null', lambda _: cz_routes, html, "cz routes json")
html = sub_once(r'/\*__CZ_MAP__\*/""', lambda _: '""', html, "cz map svg (26E126 J: on-demand, no longer bundled)")
html = sub_once(r'/\*__CZ_LOGO__\*/', lambda _: cz_logo_b64, html, "cz logo")
html = sub_once(r'/\*__CZ_SPLASH__\*/', lambda _: cz_splash_b64, html, "cz splash")
cz_splash_dark_b64 = (BASE / "changzhou" / "splash-dark.b64").read_text(encoding="utf-8").strip()
html = sub_once(r'/\*__CZ_SPLASH_DARK__\*/', lambda _: cz_splash_dark_b64, html, "cz splash dark")

# S5. inline the Shenzhen Metro data (17 lines, 351 stations).
# Same pattern as Changzhou: precomputed stations/routes from the RMP
# Gallery map (see shenzhen/NETWORK.md); 20 unopened lines/segments
# are NOT in the data files.
sz_stations = (BASE / "shenzhen" / "stations.json").read_text(encoding="utf-8")
sz_routes = (BASE / "shenzhen" / "routes.json").read_text(encoding="utf-8")
assert "</script" not in sz_stations, "sz stations json must not contain </script"
assert "</script" not in sz_routes, "sz routes json must not contain </script"
html = sub_once(r'/\*__SZ_STATIONS__\*/\[\]', lambda _: sz_stations, html, "sz stations json")
html = sub_once(r'/\*__SZ_ROUTES__\*/null', lambda _: sz_routes, html, "sz routes json")
# 26E126 J: the Shenzhen map is on-demand now (jsDelivr, cached in
# IndexedDB) like the other 14 — the file stays in the repo so the CDN
# can serve it; nothing is inlined here any more.
html = sub_once(r'/\*__SZ_MAP__\*/""', lambda _: '""', html, "sz map svg (26E126 J: on-demand, no longer bundled)")
# Shenzhen splash (user-supplied 深圳/配线查询 image, web/shenzhen/splash.b64,
# JPEG). The template uses the empty-string comment pattern
# (window.SZ_SPLASH = /*__SZ_SPLASH__*/''), so match the marker + '' and
# replace with a quoted JPEG data URL. Logo: official Shenzhen Metro
# Corporation logo (Wikimedia), web/shenzhen/logo.b64 (PNG), same
# empty-string pattern as the splash.
sz_splash_path = BASE / "shenzhen" / "splash.b64"
if sz_splash_path.exists():
    sz_splash_b64 = sz_splash_path.read_text(encoding="utf-8").strip()
    html = sub_once(r"/\*__SZ_SPLASH__\*/''", lambda _: "'data:image/jpeg;base64," + sz_splash_b64 + "'", html, "sz splash")
else:
    print("WARNING: web/shenzhen/splash.b64 missing; Shenzhen splash will be empty")
sz_splash_dark_path = BASE / "shenzhen" / "splash-dark.b64"
if sz_splash_dark_path.exists():
    sz_splash_dark_b64 = sz_splash_dark_path.read_text(encoding="utf-8").strip()
    html = sub_once(r"/\*__SZ_SPLASH_DARK__\*/''", lambda _: "'data:image/jpeg;base64," + sz_splash_dark_b64 + "'", html, "sz splash dark")
else:
    print("WARNING: web/shenzhen/splash-dark.b64 missing; Shenzhen dark splash will be empty")
sz_logo_path = BASE / "shenzhen" / "logo.b64"
if sz_logo_path.exists():
    sz_logo_b64 = sz_logo_path.read_text(encoding="utf-8").strip()
    html = sub_once(r"/\*__SZ_LOGO__\*/''", lambda _: "'data:image/png;base64," + sz_logo_b64 + "'", html, "sz logo")
else:
    print("WARNING: web/shenzhen/logo.b64 missing; Shenzhen logo will be empty")

# S6. inline the Chengdu Metro data (17 operating lines, 364 stations).
# Same pattern as Changchun: precomputed stations/routes from the RMP
# Gallery map (see chengdu/NOTES.md); the T2 tram, the 6 built-but-
# unopened stations (白仁店, 玉虹路, 分水, 天府机场3号4号航站楼, 合江,
# 芦葭), the Line 10 third-phase platforms, 18号线三期 and S5/S11 are
# drawn on the map or under construction but are NOT in the data files.
cd_stations = (BASE / "chengdu" / "stations.json").read_text(encoding="utf-8")
cd_routes = (BASE / "chengdu" / "routes.json").read_text(encoding="utf-8")
assert "</script" not in cd_stations, "cd stations json must not contain </script"
assert "</script" not in cd_routes, "cd routes json must not contain </script"
html = sub_once(r'/\*__CD_STATIONS__\*/\[\]', lambda _: cd_stations, html, "cd stations json")
html = sub_once(r'/\*__CD_ROUTES__\*/null', lambda _: cd_routes, html, "cd routes json")
html = sub_once(r'/\*__CD_MAP__\*/""', lambda _: '""', html, "cd map svg (26E126 J: on-demand, no longer bundled)")
# Chengdu logo (official Chengdu Rail Transit icon, Wikimedia) and splash
# (user-supplied 成都/配线查询 image), both in web/chengdu/*.b64. The splash
# is a JPEG inlined under the template's image/png data URL, the same
# convention as the other cities' JPEG splashes.
cd_logo_path = BASE / "chengdu" / "logo.b64"
if cd_logo_path.exists():
    cd_logo_b64 = cd_logo_path.read_text(encoding="utf-8").strip()
    html = sub_once(r'/\*__CD_LOGO__\*/', lambda _: cd_logo_b64, html, "cd logo")
else:
    print("WARNING: web/chengdu/logo.b64 missing; Chengdu logo will be empty")
cd_splash_path = BASE / "chengdu" / "splash.b64"
if cd_splash_path.exists():
    cd_splash_b64 = cd_splash_path.read_text(encoding="utf-8").strip()
    html = sub_once(r'/\*__CD_SPLASH__\*/', lambda _: cd_splash_b64, html, "cd splash")
else:
    print("WARNING: web/chengdu/splash.b64 missing; Chengdu splash will be empty")
cd_splash_dark_path = BASE / "chengdu" / "splash-dark.b64"
if cd_splash_dark_path.exists():
    cd_splash_dark_b64 = cd_splash_dark_path.read_text(encoding="utf-8").strip()
    html = sub_once(r'/\*__CD_SPLASH_DARK__\*/', lambda _: cd_splash_dark_b64, html, "cd splash dark")
else:
    print("WARNING: web/chengdu/splash-dark.b64 missing; Chengdu dark splash will be empty")

# S7. inline the Qingdao Metro data (8 operating lines, 176 stations).
# Same pattern as Chengdu: precomputed stations/routes from the RMP
# Gallery map v79 (see qingdao/NOTES.md); unopened lines (2号线二期, 5,
# 6号线二期, 7号线二期, 8号线支线, 9, 15, 蓝谷快线二期) and the built-
# but-unopened 东南山 are NOT in the data files.
qd_stations = (BASE / "qingdao" / "stations.json").read_text(encoding="utf-8")
qd_routes = (BASE / "qingdao" / "routes.json").read_text(encoding="utf-8")
assert "</script" not in qd_stations, "qd stations json must not contain </script"
assert "</script" not in qd_routes, "qd routes json must not contain </script"
html = sub_once(r'/\*__QD_STATIONS__\*/\[\]', lambda _: qd_stations, html, "qd stations json")
html = sub_once(r'/\*__QD_ROUTES__\*/null', lambda _: qd_routes, html, "qd routes json")
html = sub_once(r'/\*__QD_MAP__\*/""', lambda _: '""', html, "qd map svg (26E126 J: on-demand, no longer bundled)")
# Qingdao logo (official Qingdao Metro lockup, Wikimedia) and splash
# (user-supplied 青岛/配线查询 image), both in web/qingdao/*.b64.
qd_logo_path = BASE / "qingdao" / "logo.b64"
if qd_logo_path.exists():
    qd_logo_b64 = qd_logo_path.read_text(encoding="utf-8").strip()
    html = sub_once(r'/\*__QD_LOGO__\*/', lambda _: qd_logo_b64, html, "qd logo")
else:
    print("WARNING: web/qingdao/logo.b64 missing; Qingdao logo will be empty")
qd_splash_path = BASE / "qingdao" / "splash.b64"
if qd_splash_path.exists():
    qd_splash_b64 = qd_splash_path.read_text(encoding="utf-8").strip()
    html = sub_once(r'/\*__QD_SPLASH__\*/', lambda _: qd_splash_b64, html, "qd splash")
else:
    print("WARNING: web/qingdao/splash.b64 missing; Qingdao splash will be empty")
qd_splash_dark_path = BASE / "qingdao" / "splash-dark.b64"
if qd_splash_dark_path.exists():
    qd_splash_dark_b64 = qd_splash_dark_path.read_text(encoding="utf-8").strip()
    html = sub_once(r'/\*__QD_SPLASH_DARK__\*/', lambda _: qd_splash_dark_b64, html, "qd splash dark")
else:
    print("WARNING: web/qingdao/splash-dark.b64 missing; Qingdao dark splash will be empty")

# S9. inline the Shijiazhuang Metro data (3 operating lines, 60 stations).
# Same pattern as Qingdao: precomputed stations/routes from the RMP
# Gallery map v56 (see shijiazhuang/NOTES.md); the unopened Line 1
# extension stations (东上泽/东洋/上庄/槐安路) and Lines 4/5/6 are NOT
# in the data files.
sjz_stations = (BASE / "shijiazhuang" / "stations.json").read_text(encoding="utf-8")
sjz_routes = (BASE / "shijiazhuang" / "routes.json").read_text(encoding="utf-8")
assert "</script" not in sjz_stations, "sjz stations json must not contain </script"
assert "</script" not in sjz_routes, "sjz routes json must not contain </script"
html = sub_once(r'/\*__SJZ_STATIONS__\*/\[\]', lambda _: sjz_stations, html, "sjz stations json")
html = sub_once(r'/\*__SJZ_ROUTES__\*/null', lambda _: sjz_routes, html, "sjz routes json")
html = sub_once(r'/\*__SJZ_MAP__\*/""', lambda _: '""', html, "sjz map svg (26E126 J: on-demand, no longer bundled)")
# Shijiazhuang logo: the official original is not prepared yet (see
# shijiazhuang/NOTES.md) — substitute only when the file appears,
# mirroring the Shenzhen logo pattern (placeholder default is '').
sjz_logo_path = BASE / "shijiazhuang" / "logo.b64"
if sjz_logo_path.exists():
    sjz_logo_b64 = sjz_logo_path.read_text(encoding="utf-8").strip()
    html = sub_once(r"/\*__SJZ_LOGO__\*/''", lambda _: "'data:image/png;base64," + sjz_logo_b64 + "'", html, "sjz logo")
else:
    print("WARNING: web/shijiazhuang/logo.b64 missing; Shijiazhuang logo will be empty")
sjz_splash_path = BASE / "shijiazhuang" / "splash.b64"
if sjz_splash_path.exists():
    sjz_splash_b64 = sjz_splash_path.read_text(encoding="utf-8").strip()
    html = sub_once(r'/\*__SJZ_SPLASH__\*/', lambda _: sjz_splash_b64, html, "sjz splash")
else:
    print("WARNING: web/shijiazhuang/splash.b64 missing; Shijiazhuang splash will be empty")
sjz_splash_dark_path = BASE / "shijiazhuang" / "splash-dark.b64"
if sjz_splash_dark_path.exists():
    sjz_splash_dark_b64 = sjz_splash_dark_path.read_text(encoding="utf-8").strip()
    html = sub_once(r'/\*__SJZ_SPLASH_DARK__\*/', lambda _: sjz_splash_dark_b64, html, "sjz splash dark")
else:
    print("WARNING: web/shijiazhuang/splash-dark.b64 missing; Shijiazhuang dark splash will be empty")

# S10. inline the Tianjin Metro data (12 operating lines, 229 stations,
# 26E116). Same pattern as Shijiazhuang: precomputed stations/routes
# from the RMP Gallery map v77, triple-cross-checked against the
# Wikipedia station template and the official line table (see the
# staging package SOURCES.md). Line colours are the OFFICIAL ones
# (sampled from the official 2026-07-21 network map), NOT the RMP
# palette. NOT in the data files: the Z4 line (opened 2026-01-18 but
# has no RMP drawing / coordinates — held back like Beijing Line 18's
# missing stations), the closed 新华路, and the built-but-unopened
# 梨双路北/上郭庄/咸水沽北. Line 4 is two disconnected operating
# segments (north 小街—西站, south 东南角—新兴村) with NO edge between
# them in routes.json, so no cross-segment direct ride can be built.
tj_stations = (BASE / "tianjin" / "stations.json").read_text(encoding="utf-8")
tj_routes = (BASE / "tianjin" / "routes.json").read_text(encoding="utf-8")
assert "</script" not in tj_stations, "tj stations json must not contain </script"
assert "</script" not in tj_routes, "tj routes json must not contain </script"
html = sub_once(r'/\*__TJ_STATIONS__\*/\[\]', lambda _: tj_stations, html, "tj stations json")
html = sub_once(r'/\*__TJ_ROUTES__\*/null', lambda _: tj_routes, html, "tj routes json")
html = sub_once(r'/\*__TJ_MAP__\*/""', lambda _: '""', html, "tj map svg (26E126 J: on-demand, no longer bundled)")
# Tianjin logo: the verified early red roundel (same file the
# upcoming-cities directory uses, web/upcoming-logos/tianjin.b64) —
# substitute only when the file appears, mirroring the SJZ pattern.
tj_logo_path = BASE / "tianjin" / "logo.b64"
if tj_logo_path.exists():
    tj_logo_b64 = tj_logo_path.read_text(encoding="utf-8").strip()
    html = sub_once(r"/\*__TJ_LOGO__\*/''", lambda _: "'data:image/png;base64," + tj_logo_b64 + "'", html, "tj logo")
else:
    print("WARNING: web/tianjin/logo.b64 missing; Tianjin logo will be empty")
tj_splash_path = BASE / "tianjin" / "splash.b64"
if tj_splash_path.exists():
    tj_splash_b64 = tj_splash_path.read_text(encoding="utf-8").strip()
    html = sub_once(r'/\*__TJ_SPLASH__\*/', lambda _: tj_splash_b64, html, "tj splash")
else:
    print("WARNING: web/tianjin/splash.b64 missing; Tianjin splash will be empty")
tj_splash_dark_path = BASE / "tianjin" / "splash-dark.b64"
if tj_splash_dark_path.exists():
    tj_splash_dark_b64 = tj_splash_dark_path.read_text(encoding="utf-8").strip()
    html = sub_once(r'/\*__TJ_SPLASH_DARK__\*/', lambda _: tj_splash_dark_b64, html, "tj splash dark")
else:
    print("WARNING: web/tianjin/splash-dark.b64 missing; Tianjin dark splash will be empty")

# S11. inline the Wuxi Metro data (5 operating lines, 94 stations,
# 26E116). Same pattern: precomputed stations/routes from the RMP
# Gallery map v26, station order triple-cross-checked (the RMP
# drawing's S1 order at 江阴中医院/江阴高铁站 is WRONG — the package
# follows Wikipedia + Wikidata latitude order). NOT in the data
# files: 安镇 (Line 2, unopened), 霞客湾科学城 (S1, built but
# unopened). Line 4 Phase 2 (博览中心-锡士路) opened 2026-12-14 and is included. S1 is its own line key
# sharing 堰桥 with Line 1 (through-running in reality), coloured
# with Line 1 red per the official palette.
wx_stations = (BASE / "wuxi" / "stations.json").read_text(encoding="utf-8")
wx_routes = (BASE / "wuxi" / "routes.json").read_text(encoding="utf-8")
assert "</script" not in wx_stations, "wx stations json must not contain </script"
assert "</script" not in wx_routes, "wx routes json must not contain </script"
html = sub_once(r'/\*__WX_STATIONS__\*/\[\]', lambda _: wx_stations, html, "wx stations json")
html = sub_once(r'/\*__WX_ROUTES__\*/null', lambda _: wx_routes, html, "wx routes json")
html = sub_once(r'/\*__WX_MAP__\*/""', lambda _: '""', html, "wx map svg (26E126 J: on-demand, no longer bundled)")
wx_logo_path = BASE / "wuxi" / "logo.b64"
if wx_logo_path.exists():
    wx_logo_b64 = wx_logo_path.read_text(encoding="utf-8").strip()
    html = sub_once(r"/\*__WX_LOGO__\*/''", lambda _: "'data:image/png;base64," + wx_logo_b64 + "'", html, "wx logo")
else:
    print("WARNING: web/wuxi/logo.b64 missing; Wuxi logo will be empty")
# 26E117: small-slot mark for Wuxi — the red symbol cropped out of the
# official lockup (crop only, artwork untouched; the full lockup above
# stays for large placements like the splash). The horizontal lockup
# shrank to illegibility in the 23-26px circular slots and its black
# text vanished on dark backgrounds; the symbol alone reads clearly
# at any size in both appearances.
# Dedup: web/wuxi/logo-mark.b64 was byte-identical to logo.b64
# (256x256, same SHA-256), so inlining it again only duplicated
# ~85 KB in index.html. Leave WX_MARK empty; template falls back
# to wxLogo (wxMark || wxLogo) with identical artwork. If a truly
# cropped mark is supplied later, restore a separate file here.
html = sub_once(r"/\*__WX_MARK__\*/''", lambda _: "''", html, "wx mark (dedup: falls back to wx logo)")
wx_splash_path = BASE / "wuxi" / "splash.b64"
if wx_splash_path.exists():
    wx_splash_b64 = wx_splash_path.read_text(encoding="utf-8").strip()
    html = sub_once(r'/\*__WX_SPLASH__\*/', lambda _: wx_splash_b64, html, "wx splash")
else:
    print("WARNING: web/wuxi/splash.b64 missing; Wuxi splash will be empty")
wx_splash_dark_path = BASE / "wuxi" / "splash-dark.b64"
if wx_splash_dark_path.exists():
    wx_splash_dark_b64 = wx_splash_dark_path.read_text(encoding="utf-8").strip()
    html = sub_once(r'/\*__WX_SPLASH_DARK__\*/', lambda _: wx_splash_dark_b64, html, "wx splash dark")
else:
    print("WARNING: web/wuxi/splash-dark.b64 missing; Wuxi dark splash will be empty")

# S12. inline the Luoyang Metro data (2 operating lines, 33 stations,
# 26E127). Same pattern: precomputed stations/routes from the RMP
# Gallery map, station order triple-cross-checked against the two
# zh-Wikipedia line articles. NOT in the data files: 青年宫 (renamed
# 洛邑古城 on 2024-03-04 — the current name is used). Line 1
# 红山—杨湾 19 stations, Line 2 二乔路—八里堂 15 stations, one
# interchange 解放路 (1/2, in-station). Map follows the 26E126 J
# on-demand route: the repo file stays for jsDelivr, nothing is
# inlined into the IPA. No splash file exists yet — the native
# splash is universal (SplashST), so the splash placeholders stay
# empty like Shenzhen's.
ly_stations = (BASE / "luoyang" / "stations.json").read_text(encoding="utf-8")
ly_routes = (BASE / "luoyang" / "routes.json").read_text(encoding="utf-8")
assert "</script" not in ly_stations, "ly stations json must not contain </script"
assert "</script" not in ly_routes, "ly routes json must not contain </script"
html = sub_once(r'/\*__LY_STATIONS__\*/\[\]', lambda _: ly_stations, html, "ly stations json")
html = sub_once(r'/\*__LY_ROUTES__\*/null', lambda _: ly_routes, html, "ly routes json")
html = sub_once(r'/\*__LY_MAP__\*/""', lambda _: '""', html, "ly map svg (26E126 J: on-demand, no longer bundled)")
ly_logo_path = BASE / "luoyang" / "logo.b64"
if ly_logo_path.exists():
    ly_logo_b64 = ly_logo_path.read_text(encoding="utf-8").strip()
    html = sub_once(r"/\*__LY_LOGO__\*/''", lambda _: "'data:image/png;base64," + ly_logo_b64 + "'", html, "ly logo")
else:
    print("WARNING: web/luoyang/logo.b64 missing; Luoyang logo will be empty")
ly_splash_path = BASE / "luoyang" / "splash.b64"
if ly_splash_path.exists():
    ly_splash_b64 = ly_splash_path.read_text(encoding="utf-8").strip()
    html = sub_once(r'/\*__LY_SPLASH__\*/', lambda _: ly_splash_b64, html, "ly splash")
else:
    print("WARNING: web/luoyang/splash.b64 missing; Luoyang splash will be empty")
ly_splash_dark_path = BASE / "luoyang" / "splash-dark.b64"
if ly_splash_dark_path.exists():
    ly_splash_dark_b64 = ly_splash_dark_path.read_text(encoding="utf-8").strip()
    html = sub_once(r'/\*__LY_SPLASH_DARK__\*/', lambda _: ly_splash_dark_b64, html, "ly splash dark")
else:
    print("WARNING: web/luoyang/splash-dark.b64 missing; Luoyang dark splash will be empty")

# S-DG. inline the Dongguan data (2 operating lines, 39 stations,
# batch 1 of the soon-city completion). Same pattern as Luoyang:
# precomputed stations/routes from the RMP Gallery map, station
# order cross-checked against the zh-Wikipedia line articles.
# Line 1 东莞西站—梅塘 25 stations, Line 2 东莞火车站—虎门火车站 15 stations, one interchange 市民中心 (1/2, in-station). Map follows the 26E126 J on-demand
# route: the repo file (generated from the RMP node paths, so its
# station dots sit on the routes.json x/y) stays for jsDelivr,
# nothing is inlined into the IPA. No splash file — the native
# splash is universal (SplashST), so no splash placeholders exist
# for this city.
dg_stations = (BASE / "dongguan" / "stations.json").read_text(encoding="utf-8")
dg_routes = (BASE / "dongguan" / "routes.json").read_text(encoding="utf-8")
assert "</script" not in dg_stations, "dg stations json must not contain </script"
assert "</script" not in dg_routes, "dg routes json must not contain </script"
html = sub_once(r'/\*__DG_STATIONS__\*/\[\]', lambda _: dg_stations, html, "dg stations json")
html = sub_once(r'/\*__DG_ROUTES__\*/null', lambda _: dg_routes, html, "dg routes json")
html = sub_once(r'/\*__DG_MAP__\*/""', lambda _: '""', html, "dg map svg (26E126 J: on-demand, no longer bundled)")
dg_logo_path = BASE / "dongguan" / "logo.b64"
if dg_logo_path.exists():
    dg_logo_b64 = dg_logo_path.read_text(encoding="utf-8").strip()
    html = sub_once(r"/\*__DG_LOGO__\*/''", lambda _: "'data:image/png;base64," + dg_logo_b64 + "'", html, "dg logo")
else:
    print("WARNING: web/dongguan/logo.b64 missing; Dongguan logo will be empty")

# S-TY. inline the Taiyuan data (2 operating lines, 46 stations,
# batch 1 of the soon-city completion). Same pattern as Luoyang:
# precomputed stations/routes from the RMP Gallery map, station
# order cross-checked against the zh-Wikipedia line articles.
# Line 1 河龙湾—武宿1号2号航站楼 24 stations, Line 2 尖草坪—西桥 23 stations, one interchange 大南门 (1/2, in-station). Map follows the 26E126 J on-demand
# route: the repo file (generated from the RMP node paths, so its
# station dots sit on the routes.json x/y) stays for jsDelivr,
# nothing is inlined into the IPA. No splash file — the native
# splash is universal (SplashST), so no splash placeholders exist
# for this city.
ty_stations = (BASE / "taiyuan" / "stations.json").read_text(encoding="utf-8")
ty_routes = (BASE / "taiyuan" / "routes.json").read_text(encoding="utf-8")
assert "</script" not in ty_stations, "ty stations json must not contain </script"
assert "</script" not in ty_routes, "ty routes json must not contain </script"
html = sub_once(r'/\*__TY_STATIONS__\*/\[\]', lambda _: ty_stations, html, "ty stations json")
html = sub_once(r'/\*__TY_ROUTES__\*/null', lambda _: ty_routes, html, "ty routes json")
html = sub_once(r'/\*__TY_MAP__\*/""', lambda _: '""', html, "ty map svg (26E126 J: on-demand, no longer bundled)")
ty_logo_path = BASE / "taiyuan" / "logo.b64"
if ty_logo_path.exists():
    ty_logo_b64 = ty_logo_path.read_text(encoding="utf-8").strip()
    html = sub_once(r"/\*__TY_LOGO__\*/''", lambda _: "'data:image/png;base64," + ty_logo_b64 + "'", html, "ty logo")
else:
    print("WARNING: web/taiyuan/logo.b64 missing; Taiyuan logo will be empty")

# S-NT. inline the Nantong data (2 operating lines, 43 stations,
# batch 1 of the soon-city completion). Same pattern as Luoyang:
# precomputed stations/routes from the RMP Gallery map, station
# order cross-checked against the zh-Wikipedia line articles.
# Line 1 平潮—振兴路 28 stations, Line 2 幸福—先锋 17 stations, interchanges 和平桥 and 文峰 (1/2, in-station). Map follows the 26E126 J on-demand
# route: the repo file (generated from the RMP node paths, so its
# station dots sit on the routes.json x/y) stays for jsDelivr,
# nothing is inlined into the IPA. No splash file — the native
# splash is universal (SplashST), so no splash placeholders exist
# for this city.
nt_stations = (BASE / "nantong" / "stations.json").read_text(encoding="utf-8")
nt_routes = (BASE / "nantong" / "routes.json").read_text(encoding="utf-8")
assert "</script" not in nt_stations, "nt stations json must not contain </script"
assert "</script" not in nt_routes, "nt routes json must not contain </script"
html = sub_once(r'/\*__NT_STATIONS__\*/\[\]', lambda _: nt_stations, html, "nt stations json")
html = sub_once(r'/\*__NT_ROUTES__\*/null', lambda _: nt_routes, html, "nt routes json")
html = sub_once(r'/\*__NT_MAP__\*/""', lambda _: '""', html, "nt map svg (26E126 J: on-demand, no longer bundled)")
nt_logo_path = BASE / "nantong" / "logo.b64"
if nt_logo_path.exists():
    nt_logo_b64 = nt_logo_path.read_text(encoding="utf-8").strip()
    html = sub_once(r"/\*__NT_LOGO__\*/''", lambda _: "'data:image/png;base64," + nt_logo_b64 + "'", html, "nt logo")
else:
    print("WARNING: web/nantong/logo.b64 missing; Nantong logo will be empty")

# S-LZ. inline the Lanzhou data (2 operating lines, 27 stations,
# batch 1 of the soon-city completion). Same pattern as Luoyang:
# precomputed stations/routes from the RMP Gallery map, station
# order cross-checked against the zh-Wikipedia line articles.
# Line 1 东岗—陈官营 20 stations, Line 2 雁白大桥—东方红广场 9 stations, interchanges 五里铺 and 东方红广场 (1/2, in-station). Map follows the 26E126 J on-demand
# route: the repo file (generated from the RMP node paths, so its
# station dots sit on the routes.json x/y) stays for jsDelivr,
# nothing is inlined into the IPA. No splash file — the native
# splash is universal (SplashST), so no splash placeholders exist
# for this city.
lz_stations = (BASE / "lanzhou" / "stations.json").read_text(encoding="utf-8")
lz_routes = (BASE / "lanzhou" / "routes.json").read_text(encoding="utf-8")
assert "</script" not in lz_stations, "lz stations json must not contain </script"
assert "</script" not in lz_routes, "lz routes json must not contain </script"
html = sub_once(r'/\*__LZ_STATIONS__\*/\[\]', lambda _: lz_stations, html, "lz stations json")
html = sub_once(r'/\*__LZ_ROUTES__\*/null', lambda _: lz_routes, html, "lz routes json")
html = sub_once(r'/\*__LZ_MAP__\*/""', lambda _: '""', html, "lz map svg (26E126 J: on-demand, no longer bundled)")
lz_logo_path = BASE / "lanzhou" / "logo.b64"
if lz_logo_path.exists():
    lz_logo_b64 = lz_logo_path.read_text(encoding="utf-8").strip()
    html = sub_once(r"/\*__LZ_LOGO__\*/''", lambda _: "'data:image/png;base64," + lz_logo_b64 + "'", html, "lz logo")
else:
    print("WARNING: web/lanzhou/logo.b64 missing; Lanzhou logo will be empty")

# S-HHHT. inline the Hohhot data (2 operating lines, 43 stations,
# batch 1 of the soon-city completion). Same pattern as Luoyang:
# precomputed stations/routes from the RMP Gallery map, station
# order cross-checked against the zh-Wikipedia line articles.
# Line 1 伊利健康谷—坝堰（机场） 20 stations, Line 2 阿尔山路—塔利东路 24 stations, one interchange 新华广场 (1/2, in-station). Map follows the 26E126 J on-demand
# route: the repo file (generated from the RMP node paths, so its
# station dots sit on the routes.json x/y) stays for jsDelivr,
# nothing is inlined into the IPA. No splash file — the native
# splash is universal (SplashST), so no splash placeholders exist
# for this city.
hhht_stations = (BASE / "hohhot" / "stations.json").read_text(encoding="utf-8")
hhht_routes = (BASE / "hohhot" / "routes.json").read_text(encoding="utf-8")
assert "</script" not in hhht_stations, "hhht stations json must not contain </script"
assert "</script" not in hhht_routes, "hhht routes json must not contain </script"
html = sub_once(r'/\*__HHHT_STATIONS__\*/\[\]', lambda _: hhht_stations, html, "hhht stations json")
html = sub_once(r'/\*__HHHT_ROUTES__\*/null', lambda _: hhht_routes, html, "hhht routes json")
html = sub_once(r'/\*__HHHT_MAP__\*/""', lambda _: '""', html, "hhht map svg (26E126 J: on-demand, no longer bundled)")
hhht_logo_path = BASE / "hohhot" / "logo.b64"
if hhht_logo_path.exists():
    hhht_logo_b64 = hhht_logo_path.read_text(encoding="utf-8").strip()
    html = sub_once(r"/\*__HHHT_LOGO__\*/''", lambda _: "'data:image/png;base64," + hhht_logo_b64 + "'", html, "hhht logo")
else:
    print("WARNING: web/hohhot/logo.b64 missing; Hohhot logo will be empty")

# S-TZ. inline the Taizhou data (1 operating line, 15 stations,
# batch 1 of the soon-city completion). Same pattern as Luoyang:
# precomputed stations/routes from the RMP Gallery map, station
# order cross-checked against the zh-Wikipedia line articles.
# Line S1 台州火车站—城南 15 stations (suburban rail, no interchange). Map follows the 26E126 J on-demand
# route: the repo file (generated from the RMP node paths, so its
# station dots sit on the routes.json x/y) stays for jsDelivr,
# nothing is inlined into the IPA. No splash file — the native
# splash is universal (SplashST), so no splash placeholders exist
# for this city.
tz_stations = (BASE / "taizhou" / "stations.json").read_text(encoding="utf-8")
tz_routes = (BASE / "taizhou" / "routes.json").read_text(encoding="utf-8")
assert "</script" not in tz_stations, "tz stations json must not contain </script"
assert "</script" not in tz_routes, "tz routes json must not contain </script"
html = sub_once(r'/\*__TZ_STATIONS__\*/\[\]', lambda _: tz_stations, html, "tz stations json")
html = sub_once(r'/\*__TZ_ROUTES__\*/null', lambda _: tz_routes, html, "tz routes json")
html = sub_once(r'/\*__TZ_MAP__\*/""', lambda _: '""', html, "tz map svg (26E126 J: on-demand, no longer bundled)")
tz_logo_path = BASE / "taizhou" / "logo.b64"
if tz_logo_path.exists():
    tz_logo_b64 = tz_logo_path.read_text(encoding="utf-8").strip()
    html = sub_once(r"/\*__TZ_LOGO__\*/''", lambda _: "'data:image/png;base64," + tz_logo_b64 + "'", html, "tz logo")
else:
    print("WARNING: web/taizhou/logo.b64 missing; Taizhou logo will be empty")

# inline the Hong Kong data (12 lines, 98 stations, 2026-12).
# Same pattern as Taizhou: stations/routes from the RMP Gallery
# map, order cross-checked against zh-Wikipedia. Map follows
# the 26E126 J on-demand route (repo file for jsDelivr, nothing
# inlined). No splash (universal native splash).
hk_stations = (BASE / "hongkong" / "stations.json").read_text(encoding="utf-8")
hk_routes = (BASE / "hongkong" / "routes.json").read_text(encoding="utf-8")
assert "</script" not in hk_stations, "hk stations json must not contain </script"
assert "</script" not in hk_routes, "hk routes json must not contain </script"
html = sub_once(r'/\*__HK_STATIONS__\*/\[\]', lambda _: hk_stations, html, "hk stations json")
html = sub_once(r'/\*__HK_ROUTES__\*/null', lambda _: hk_routes, html, "hk routes json")
html = sub_once(r'/\*__HK_MAP__\*/""', lambda _: '"\"', html, "hk map svg (26E126 J: on-demand, no longer bundled)")
hk_logo_path = BASE / "hongkong" / "logo.b64"
if hk_logo_path.exists():
    hk_logo_b64 = hk_logo_path.read_text(encoding="utf-8").strip()
    html = sub_once(r"/\*__HK_LOGO__\*/''", lambda _: "'data:image/png;base64," + hk_logo_b64 + "'", html, "hk logo")
else:
    print("WARNING: web/hongkong/logo.b64 missing; Hong Kong logo will be empty")


# inline the Xuzhou data (4 lines, 70 stations, 2026-12).
# Same pattern as Taizhou: stations/routes from the RMP Gallery
# map, order cross-checked against zh-Wikipedia. Map follows
# the 26E126 J on-demand route (repo file for jsDelivr, nothing
# inlined). No splash (universal native splash).
xz_stations = (BASE / "xuzhou" / "stations.json").read_text(encoding="utf-8")
xz_routes = (BASE / "xuzhou" / "routes.json").read_text(encoding="utf-8")
assert "</script" not in xz_stations, "xz stations json must not contain </script"
assert "</script" not in xz_routes, "xz routes json must not contain </script"
html = sub_once(r'/\*__XZ_STATIONS__\*/\[\]', lambda _: xz_stations, html, "xz stations json")
html = sub_once(r'/\*__XZ_ROUTES__\*/null', lambda _: xz_routes, html, "xz routes json")
html = sub_once(r'/\*__XZ_MAP__\*/""', lambda _: '"\"', html, "xz map svg (26E126 J: on-demand, no longer bundled)")
xz_logo_path = BASE / "xuzhou" / "logo.b64"
if xz_logo_path.exists():
    xz_logo_b64 = xz_logo_path.read_text(encoding="utf-8").strip()
    html = sub_once(r"/\*__XZ_LOGO__\*/''", lambda _: "'data:image/png;base64," + xz_logo_b64 + "'", html, "xz logo")
else:
    print("WARNING: web/xuzhou/logo.b64 missing; Xuzhou logo will be empty")


# inline the Xiamen data (5 lines, 92 stations, 2026-12).
# Same pattern as Taizhou: stations/routes from the RMP Gallery
# map, order cross-checked against zh-Wikipedia. Map follows
# the 26E126 J on-demand route (repo file for jsDelivr, nothing
# inlined). No splash (universal native splash).
xm_stations = (BASE / "xiamen" / "stations.json").read_text(encoding="utf-8")
xm_routes = (BASE / "xiamen" / "routes.json").read_text(encoding="utf-8")
assert "</script" not in xm_stations, "xm stations json must not contain </script"
assert "</script" not in xm_routes, "xm routes json must not contain </script"
html = sub_once(r'/\*__XM_STATIONS__\*/\[\]', lambda _: xm_stations, html, "xm stations json")
html = sub_once(r'/\*__XM_ROUTES__\*/null', lambda _: xm_routes, html, "xm routes json")
html = sub_once(r'/\*__XM_MAP__\*/""', lambda _: '"\"', html, "xm map svg (26E126 J: on-demand, no longer bundled)")
xm_logo_path = BASE / "xiamen" / "logo.b64"
if xm_logo_path.exists():
    xm_logo_b64 = xm_logo_path.read_text(encoding="utf-8").strip()
    html = sub_once(r"/\*__XM_LOGO__\*/''", lambda _: "'data:image/png;base64," + xm_logo_b64 + "'", html, "xm logo")
else:
    print("WARNING: web/xiamen/logo.b64 missing; Xiamen logo will be empty")


# inline the Wuhu data (2 lines, 35 stations, 2026-12).
# Same pattern as Taizhou: stations/routes from the RMP Gallery
# map, order cross-checked against zh-Wikipedia. Map follows
# the 26E126 J on-demand route (repo file for jsDelivr, nothing
# inlined). No splash (universal native splash).
wuhu_stations = (BASE / "wuhu" / "stations.json").read_text(encoding="utf-8")
wuhu_routes = (BASE / "wuhu" / "routes.json").read_text(encoding="utf-8")
assert "</script" not in wuhu_stations, "wuhu stations json must not contain </script"
assert "</script" not in wuhu_routes, "wuhu routes json must not contain </script"
html = sub_once(r'/\*__WUHU_STATIONS__\*/\[\]', lambda _: wuhu_stations, html, "wuhu stations json")
html = sub_once(r'/\*__WUHU_ROUTES__\*/null', lambda _: wuhu_routes, html, "wuhu routes json")
html = sub_once(r'/\*__WUHU_MAP__\*/""', lambda _: '"\"', html, "wuhu map svg (26E126 J: on-demand, no longer bundled)")
wuhu_logo_path = BASE / "wuhu" / "logo.b64"
if wuhu_logo_path.exists():
    wuhu_logo_b64 = wuhu_logo_path.read_text(encoding="utf-8").strip()
    html = sub_once(r"/\*__WUHU_LOGO__\*/''", lambda _: "'data:image/png;base64," + wuhu_logo_b64 + "'", html, "wuhu logo")
else:
    print("WARNING: web/wuhu/logo.b64 missing; Wuhu logo will be empty")


# inline the Wenzhou data (2 lines, 36 stations, 2026-12).
# Same pattern as Taizhou: stations/routes from the RMP Gallery
# map, order cross-checked against zh-Wikipedia. Map follows
# the 26E126 J on-demand route (repo file for jsDelivr, nothing
# inlined). No splash (universal native splash).
wz_stations = (BASE / "wenzhou" / "stations.json").read_text(encoding="utf-8")
wz_routes = (BASE / "wenzhou" / "routes.json").read_text(encoding="utf-8")
assert "</script" not in wz_stations, "wz stations json must not contain </script"
assert "</script" not in wz_routes, "wz routes json must not contain </script"
html = sub_once(r'/\*__WZ_STATIONS__\*/\[\]', lambda _: wz_stations, html, "wz stations json")
html = sub_once(r'/\*__WZ_ROUTES__\*/null', lambda _: wz_routes, html, "wz routes json")
html = sub_once(r'/\*__WZ_MAP__\*/""', lambda _: '"\"', html, "wz map svg (26E126 J: on-demand, no longer bundled)")
wz_logo_path = BASE / "wenzhou" / "logo.b64"
if wz_logo_path.exists():
    wz_logo_b64 = wz_logo_path.read_text(encoding="utf-8").strip()
    html = sub_once(r"/\*__WZ_LOGO__\*/''", lambda _: "'data:image/png;base64," + wz_logo_b64 + "'", html, "wz logo")
else:
    print("WARNING: web/wenzhou/logo.b64 missing; Wenzhou logo will be empty")


# inline the Urumqi data (1 lines, 21 stations, 2026-12).
# Same pattern as Taizhou: stations/routes from the RMP Gallery
# map, order cross-checked against zh-Wikipedia. Map follows
# the 26E126 J on-demand route (repo file for jsDelivr, nothing
# inlined). No splash (universal native splash).
wlmq_stations = (BASE / "urumqi" / "stations.json").read_text(encoding="utf-8")
wlmq_routes = (BASE / "urumqi" / "routes.json").read_text(encoding="utf-8")
assert "</script" not in wlmq_stations, "wlmq stations json must not contain </script"
assert "</script" not in wlmq_routes, "wlmq routes json must not contain </script"
html = sub_once(r'/\*__WLMQ_STATIONS__\*/\[\]', lambda _: wlmq_stations, html, "wlmq stations json")
html = sub_once(r'/\*__WLMQ_ROUTES__\*/null', lambda _: wlmq_routes, html, "wlmq routes json")
html = sub_once(r'/\*__WLMQ_MAP__\*/""', lambda _: '"\"', html, "wlmq map svg (26E126 J: on-demand, no longer bundled)")
wlmq_logo_path = BASE / "urumqi" / "logo.b64"
if wlmq_logo_path.exists():
    wlmq_logo_b64 = wlmq_logo_path.read_text(encoding="utf-8").strip()
    html = sub_once(r"/\*__WLMQ_LOGO__\*/''", lambda _: "'data:image/png;base64," + wlmq_logo_b64 + "'", html, "wlmq logo")
else:
    print("WARNING: web/urumqi/logo.b64 missing; Urumqi logo will be empty")


# inline the Shaoxing data (3 lines, 40 stations, 2026-12).
# Same pattern as Taizhou: stations/routes from the RMP Gallery
# map, order cross-checked against zh-Wikipedia. Map follows
# the 26E126 J on-demand route (repo file for jsDelivr, nothing
# inlined). No splash (universal native splash).
sx_stations = (BASE / "shaoxing" / "stations.json").read_text(encoding="utf-8")
sx_routes = (BASE / "shaoxing" / "routes.json").read_text(encoding="utf-8")
assert "</script" not in sx_stations, "sx stations json must not contain </script"
assert "</script" not in sx_routes, "sx routes json must not contain </script"
html = sub_once(r'/\*__SX_STATIONS__\*/\[\]', lambda _: sx_stations, html, "sx stations json")
html = sub_once(r'/\*__SX_ROUTES__\*/null', lambda _: sx_routes, html, "sx routes json")
html = sub_once(r'/\*__SX_MAP__\*/""', lambda _: '"\"', html, "sx map svg (26E126 J: on-demand, no longer bundled)")
sx_logo_path = BASE / "shaoxing" / "logo.b64"
if sx_logo_path.exists():
    sx_logo_b64 = sx_logo_path.read_text(encoding="utf-8").strip()
    html = sub_once(r"/\*__SX_LOGO__\*/''", lambda _: "'data:image/png;base64," + sx_logo_b64 + "'", html, "sx logo")
else:
    print("WARNING: web/shaoxing/logo.b64 missing; Shaoxing logo will be empty")


# inline the Ningbo data (9 lines, 179 stations, 2026-12).
# Same pattern as Taizhou: stations/routes from the RMP Gallery
# map, order cross-checked against zh-Wikipedia. Map follows
# the 26E126 J on-demand route (repo file for jsDelivr, nothing
# inlined). No splash (universal native splash).
nb_stations = (BASE / "ningbo" / "stations.json").read_text(encoding="utf-8")
nb_routes = (BASE / "ningbo" / "routes.json").read_text(encoding="utf-8")
assert "</script" not in nb_stations, "nb stations json must not contain </script"
assert "</script" not in nb_routes, "nb routes json must not contain </script"
html = sub_once(r'/\*__NB_STATIONS__\*/\[\]', lambda _: nb_stations, html, "nb stations json")
html = sub_once(r'/\*__NB_ROUTES__\*/null', lambda _: nb_routes, html, "nb routes json")
html = sub_once(r'/\*__NB_MAP__\*/""', lambda _: '"\"', html, "nb map svg (26E126 J: on-demand, no longer bundled)")
nb_logo_path = BASE / "ningbo" / "logo.b64"
if nb_logo_path.exists():
    nb_logo_b64 = nb_logo_path.read_text(encoding="utf-8").strip()
    html = sub_once(r"/\*__NB_LOGO__\*/''", lambda _: "'data:image/png;base64," + nb_logo_b64 + "'", html, "nb logo")
else:
    print("WARNING: web/ningbo/logo.b64 missing; Ningbo logo will be empty")


# inline the Nanning data (5 lines, 95 stations, 2026-12).
# Same pattern as Taizhou: stations/routes from the RMP Gallery
# map, order cross-checked against zh-Wikipedia. Map follows
# the 26E126 J on-demand route (repo file for jsDelivr, nothing
# inlined). No splash (universal native splash).
nn_stations = (BASE / "nanning" / "stations.json").read_text(encoding="utf-8")
nn_routes = (BASE / "nanning" / "routes.json").read_text(encoding="utf-8")
assert "</script" not in nn_stations, "nn stations json must not contain </script"
assert "</script" not in nn_routes, "nn routes json must not contain </script"
html = sub_once(r'/\*__NN_STATIONS__\*/\[\]', lambda _: nn_stations, html, "nn stations json")
html = sub_once(r'/\*__NN_ROUTES__\*/null', lambda _: nn_routes, html, "nn routes json")
html = sub_once(r'/\*__NN_MAP__\*/""', lambda _: '"\"', html, "nn map svg (26E126 J: on-demand, no longer bundled)")
nn_logo_path = BASE / "nanning" / "logo.b64"
if nn_logo_path.exists():
    nn_logo_b64 = nn_logo_path.read_text(encoding="utf-8").strip()
    html = sub_once(r"/\*__NN_LOGO__\*/''", lambda _: "'data:image/png;base64," + nn_logo_b64 + "'", html, "nn logo")
else:
    print("WARNING: web/nanning/logo.b64 missing; Nanning logo will be empty")


# inline the Guiyang data (4 lines, 93 stations, 2026-12).
# Same pattern as Taizhou: stations/routes from the RMP Gallery
# map, order cross-checked against zh-Wikipedia. Map follows
# the 26E126 J on-demand route (repo file for jsDelivr, nothing
# inlined). No splash (universal native splash).
gy_stations = (BASE / "guiyang" / "stations.json").read_text(encoding="utf-8")
gy_routes = (BASE / "guiyang" / "routes.json").read_text(encoding="utf-8")
assert "</script" not in gy_stations, "gy stations json must not contain </script"
assert "</script" not in gy_routes, "gy routes json must not contain </script"
html = sub_once(r'/\*__GY_STATIONS__\*/\[\]', lambda _: gy_stations, html, "gy stations json")
html = sub_once(r'/\*__GY_ROUTES__\*/null', lambda _: gy_routes, html, "gy routes json")
html = sub_once(r'/\*__GY_MAP__\*/""', lambda _: '"\"', html, "gy map svg (26E126 J: on-demand, no longer bundled)")
gy_logo_path = BASE / "guiyang" / "logo.b64"
if gy_logo_path.exists():
    gy_logo_b64 = gy_logo_path.read_text(encoding="utf-8").strip()
    html = sub_once(r"/\*__GY_LOGO__\*/''", lambda _: "'data:image/png;base64," + gy_logo_b64 + "'", html, "gy logo")
else:
    print("WARNING: web/guiyang/logo.b64 missing; Guiyang logo will be empty")


# inline the Foshan data (3 lines, 75 stations, 2026-12).
# Same pattern as Taizhou: stations/routes from the RMP Gallery
# map, order cross-checked against zh-Wikipedia. Map follows
# the 26E126 J on-demand route (repo file for jsDelivr, nothing
# inlined). No splash (universal native splash).
fs_stations = (BASE / "foshan" / "stations.json").read_text(encoding="utf-8")
fs_routes = (BASE / "foshan" / "routes.json").read_text(encoding="utf-8")
assert "</script" not in fs_stations, "fs stations json must not contain </script"
assert "</script" not in fs_routes, "fs routes json must not contain </script"
html = sub_once(r'/\*__FS_STATIONS__\*/\[\]', lambda _: fs_stations, html, "fs stations json")
html = sub_once(r'/\*__FS_ROUTES__\*/null', lambda _: fs_routes, html, "fs routes json")
html = sub_once(r'/\*__FS_MAP__\*/""', lambda _: '"\"', html, "fs map svg (26E126 J: on-demand, no longer bundled)")
fs_logo_path = BASE / "foshan" / "logo.b64"
if fs_logo_path.exists():
    fs_logo_b64 = fs_logo_path.read_text(encoding="utf-8").strip()
    html = sub_once(r"/\*__FS_LOGO__\*/''", lambda _: "'data:image/png;base64," + fs_logo_b64 + "'", html, "fs logo")
else:
    print("WARNING: web/foshan/logo.b64 missing; Foshan logo will be empty")


# inline the Chuzhou data (1 lines, 10 stations, 2026-12).
# Same pattern as Taizhou: stations/routes from the RMP Gallery
# map, order cross-checked against zh-Wikipedia. Map follows
# the 26E126 J on-demand route (repo file for jsDelivr, nothing
# inlined). No splash (universal native splash).
chuzhou_stations = (BASE / "chuzhou" / "stations.json").read_text(encoding="utf-8")
chuzhou_routes = (BASE / "chuzhou" / "routes.json").read_text(encoding="utf-8")
assert "</script" not in chuzhou_stations, "chuzhou stations json must not contain </script"
assert "</script" not in chuzhou_routes, "chuzhou routes json must not contain </script"
html = sub_once(r'/\*__CHUZHOU_STATIONS__\*/\[\]', lambda _: chuzhou_stations, html, "chuzhou stations json")
html = sub_once(r'/\*__CHUZHOU_ROUTES__\*/null', lambda _: chuzhou_routes, html, "chuzhou routes json")
html = sub_once(r'/\*__CHUZHOU_MAP__\*/""', lambda _: '"\"', html, "chuzhou map svg (26E126 J: on-demand, no longer bundled)")
chuzhou_logo_path = BASE / "chuzhou" / "logo.b64"
if chuzhou_logo_path.exists():
    chuzhou_logo_b64 = chuzhou_logo_path.read_text(encoding="utf-8").strip()
    html = sub_once(r"/\*__CHUZHOU_LOGO__\*/''", lambda _: "'data:image/png;base64," + chuzhou_logo_b64 + "'", html, "chuzhou logo")
else:
    print("WARNING: web/chuzhou/logo.b64 missing; Chuzhou logo will be empty")


# inline the Macau data (3 lines, 15 stations, 2026-12). Station
# names in Traditional Chinese (Hong Kong precedent); schematic
# map only, line colours are secondary-source values; logo is
# the official Macau LRT mark — see web/macau/NOTES.md. Map follows the on-demand route.
mo_stations = (BASE / "macau" / "stations.json").read_text(encoding="utf-8")
mo_routes = (BASE / "macau" / "routes.json").read_text(encoding="utf-8")
assert "</script" not in mo_stations, "macau stations json must not contain </script"
assert "</script" not in mo_routes, "macau routes json must not contain </script"
html = sub_once(r'/\*__MO_STATIONS__\*/\[\]', lambda _: mo_stations, html, "macau stations json")
html = sub_once(r'/\*__MO_ROUTES__\*/null', lambda _: mo_routes, html, "macau routes json")
html = sub_once(r'/\*__MO_MAP__\*/""', lambda _: '"\"', html, "macau map svg (on-demand, no longer bundled)")
mo_logo_path = BASE / "macau" / "logo.b64"
if mo_logo_path.exists():
    mo_logo_b64 = mo_logo_path.read_text(encoding="utf-8").strip()
    html = sub_once(r"/\*__MO_LOGO__\*/''", lambda _: "'data:image/png;base64," + mo_logo_b64 + "'", html, "macau logo")
else:
    print("WARNING: web/macau/logo.b64 missing; Macau logo will be empty")





# S-GZ. inline the Guangzhou data (19 lines, 317 stations, 26F128).
# Same pattern as Luoyang: precomputed stations/routes from the RMP
# Gallery map (see guangzhou-city SOURCES.md for the modelling:
# Line 3 / Line 14 main+branch as single keys, Line 12 in two
# unconnected sections, Line 11 loop, 机场南 closed since 2026-05-07
# and not a rideable station). Map follows the 26E126 J on-demand
# route: the repo file stays for jsDelivr, nothing is inlined into
# the IPA. No splash file exists yet — the native splash is
# universal (SplashST), so the splash placeholders stay empty like
# Luoyang's.
gz_stations = (BASE / "guangzhou" / "stations.json").read_text(encoding="utf-8")
gz_routes = (BASE / "guangzhou" / "routes.json").read_text(encoding="utf-8")
assert "</script" not in gz_stations, "gz stations json must not contain </script"
assert "</script" not in gz_routes, "gz routes json must not contain </script"
html = sub_once(r'/\*__GZ_STATIONS__\*/\[\]', lambda _: gz_stations, html, "gz stations json")
html = sub_once(r'/\*__GZ_ROUTES__\*/null', lambda _: gz_routes, html, "gz routes json")
html = sub_once(r'/\*__GZ_MAP__\*/""', lambda _: '""', html, "gz map svg (26E126 J: on-demand, no longer bundled)")
gz_logo_path = BASE / "guangzhou" / "logo.b64"
if gz_logo_path.exists():
    gz_logo_b64 = gz_logo_path.read_text(encoding="utf-8").strip()
    html = sub_once(r"/\*__GZ_LOGO__\*/''", lambda _: "'data:image/png;base64," + gz_logo_b64 + "'", html, "gz logo")
else:
    print("WARNING: web/guangzhou/logo.b64 missing; Guangzhou logo will be empty")
gz_splash_path = BASE / "guangzhou" / "splash.b64"
if gz_splash_path.exists():
    gz_splash_b64 = gz_splash_path.read_text(encoding="utf-8").strip()
    html = sub_once(r'/\*__GZ_SPLASH__\*/', lambda _: gz_splash_b64, html, "gz splash")
else:
    print("WARNING: web/guangzhou/splash.b64 missing; Guangzhou splash will be empty")
gz_splash_dark_path = BASE / "guangzhou" / "splash-dark.b64"
if gz_splash_dark_path.exists():
    gz_splash_dark_b64 = gz_splash_dark_path.read_text(encoding="utf-8").strip()
    html = sub_once(r'/\*__GZ_SPLASH_DARK__\*/', lambda _: gz_splash_dark_b64, html, "gz splash dark")
else:
    print("WARNING: web/guangzhou/splash-dark.b64 missing; Guangzhou dark splash will be empty")

# S-NJ. inline the Nanjing data (15 lines, 263 stations, 26F129).
# Same pattern as Guangzhou: precomputed stations/routes from the RMP
# Gallery map (see nanjing-city SOURCES.md for the modelling: 10号线
# 二期 + 3号线三期 opened 2025-12-19, S2 opened 2026-04-22 with its
# Ma'anshan section counted into Nanjing, S6 Jurong section likewise;
# S4 宁滁线 is staged separately and NOT in the main network — no
# interchange with the Nanjing network yet). Map follows the 26E126 J
# on-demand route: the repo file stays for jsDelivr, nothing is
# inlined into the IPA. No splash file exists yet — the native splash
# is universal (SplashST), so the splash placeholders stay empty like
# Guangzhou's.
nj_stations = (BASE / "nanjing" / "stations.json").read_text(encoding="utf-8")
nj_routes = (BASE / "nanjing" / "routes.json").read_text(encoding="utf-8")
assert "</script" not in nj_stations, "nj stations json must not contain </script"
assert "</script" not in nj_routes, "nj routes json must not contain </script"
html = sub_once(r'/\*__NJ_STATIONS__\*/\[\]', lambda _: nj_stations, html, "nj stations json")
html = sub_once(r'/\*__NJ_ROUTES__\*/null', lambda _: nj_routes, html, "nj routes json")
html = sub_once(r'/\*__NJ_MAP__\*/""', lambda _: '""', html, "nj map svg (26E126 J: on-demand, no longer bundled)")
nj_logo_path = BASE / "nanjing" / "logo.b64"
if nj_logo_path.exists():
    nj_logo_b64 = nj_logo_path.read_text(encoding="utf-8").strip()
    html = sub_once(r"/\*__NJ_LOGO__\*/''", lambda _: "'data:image/png;base64," + nj_logo_b64 + "'", html, "nj logo")
else:
    print("WARNING: web/nanjing/logo.b64 missing; Nanjing logo will be empty")
nj_splash_path = BASE / "nanjing" / "splash.b64"
if nj_splash_path.exists():
    nj_splash_b64 = nj_splash_path.read_text(encoding="utf-8").strip()
    html = sub_once(r'/\*__NJ_SPLASH__\*/', lambda _: nj_splash_b64, html, "nj splash")
else:
    print("WARNING: web/nanjing/splash.b64 missing; Nanjing splash will be empty")
nj_splash_dark_path = BASE / "nanjing" / "splash-dark.b64"
if nj_splash_dark_path.exists():
    nj_splash_dark_b64 = nj_splash_dark_path.read_text(encoding="utf-8").strip()
    html = sub_once(r'/\*__NJ_SPLASH_DARK__\*/', lambda _: nj_splash_dark_b64, html, "nj splash dark")
else:
    print("WARNING: web/nanjing/splash-dark.b64 missing; Nanjing dark splash will be empty")

# S-WH. inline the Wuhan data (13 lines, 297 stations, 26F129).
# Same pattern as Nanjing: precomputed stations/routes from the RMP
# Gallery map (see wuhan-city SOURCES.md for the modelling: 12号线 loop fully open 2026-10-29 with 兴业路/丹水池 inserted per the official order; 阳逻线 counted into Wuhan; 光谷有轨电车/空轨 recorded only, NOT in the network).
# Map follows the 26E126 J on-demand route: the repo file stays for
# jsDelivr, nothing is inlined into the IPA. No splash file exists
# yet — the native splash is universal (SplashST), so the splash
# placeholders stay empty like Nanjing's.
wh_stations = (BASE / "wuhan" / "stations.json").read_text(encoding="utf-8")
wh_routes = (BASE / "wuhan" / "routes.json").read_text(encoding="utf-8")
assert "</script" not in wh_stations, "wh stations json must not contain </script"
assert "</script" not in wh_routes, "wh routes json must not contain </script"
html = sub_once(r'/\*__WH_STATIONS__\*/\[\]', lambda _: wh_stations, html, "wh stations json")
html = sub_once(r'/\*__WH_ROUTES__\*/null', lambda _: wh_routes, html, "wh routes json")
html = sub_once(r'/\*__WH_MAP__\*/""', lambda _: '""', html, "wh map svg (26E126 J: on-demand, no longer bundled)")
wh_logo_path = BASE / "wuhan" / "logo.b64"
if wh_logo_path.exists():
    wh_logo_b64 = wh_logo_path.read_text(encoding="utf-8").strip()
    html = sub_once(r"/\*__WH_LOGO__\*/''", lambda _: "'data:image/png;base64," + wh_logo_b64 + "'", html, "wh logo")
else:
    print("WARNING: web/wuhan/logo.b64 missing; Wuhan logo will be empty")
wh_splash_path = BASE / "wuhan" / "splash.b64"
if wh_splash_path.exists():
    wh_splash_b64 = wh_splash_path.read_text(encoding="utf-8").strip()
    html = sub_once(r'/\*__WH_SPLASH__\*/', lambda _: wh_splash_b64, html, "wh splash")
else:
    print("WARNING: web/wuhan/splash.b64 missing; Wuhan splash will be empty")
wh_splash_dark_path = BASE / "wuhan" / "splash-dark.b64"
if wh_splash_dark_path.exists():
    wh_splash_dark_b64 = wh_splash_dark_path.read_text(encoding="utf-8").strip()
    html = sub_once(r'/\*__WH_SPLASH_DARK__\*/', lambda _: wh_splash_dark_b64, html, "wh splash dark")
else:
    print("WARNING: web/wuhan/splash-dark.b64 missing; Wuhan dark splash will be empty")

# S-HZ. inline the Hangzhou data (12 lines, 259 stations, 26F129).
# Same pattern as Nanjing: precomputed stations/routes from the RMP
# Gallery map (see hangzhou-city SOURCES.md for the modelling: A口径： 12 lines + branch keys 3B/6B; 绍兴线 and 杭海城际 NOT included; unopened 汤家村/创明路/苕溪 excluded).
# Map follows the 26E126 J on-demand route: the repo file stays for
# jsDelivr, nothing is inlined into the IPA. No splash file exists
# yet — the native splash is universal (SplashST), so the splash
# placeholders stay empty like Nanjing's.
hz_stations = (BASE / "hangzhou" / "stations.json").read_text(encoding="utf-8")
hz_routes = (BASE / "hangzhou" / "routes.json").read_text(encoding="utf-8")
assert "</script" not in hz_stations, "hz stations json must not contain </script"
assert "</script" not in hz_routes, "hz routes json must not contain </script"
html = sub_once(r'/\*__HZ_STATIONS__\*/\[\]', lambda _: hz_stations, html, "hz stations json")
html = sub_once(r'/\*__HZ_ROUTES__\*/null', lambda _: hz_routes, html, "hz routes json")
html = sub_once(r'/\*__HZ_MAP__\*/""', lambda _: '""', html, "hz map svg (26E126 J: on-demand, no longer bundled)")
hz_logo_path = BASE / "hangzhou" / "logo.b64"
if hz_logo_path.exists():
    hz_logo_b64 = hz_logo_path.read_text(encoding="utf-8").strip()
    html = sub_once(r"/\*__HZ_LOGO__\*/''", lambda _: "'data:image/png;base64," + hz_logo_b64 + "'", html, "hz logo")
else:
    print("WARNING: web/hangzhou/logo.b64 missing; Hangzhou logo will be empty")
hz_splash_path = BASE / "hangzhou" / "splash.b64"
if hz_splash_path.exists():
    hz_splash_b64 = hz_splash_path.read_text(encoding="utf-8").strip()
    html = sub_once(r'/\*__HZ_SPLASH__\*/', lambda _: hz_splash_b64, html, "hz splash")
else:
    print("WARNING: web/hangzhou/splash.b64 missing; Hangzhou splash will be empty")
hz_splash_dark_path = BASE / "hangzhou" / "splash-dark.b64"
if hz_splash_dark_path.exists():
    hz_splash_dark_b64 = hz_splash_dark_path.read_text(encoding="utf-8").strip()
    html = sub_once(r'/\*__HZ_SPLASH_DARK__\*/', lambda _: hz_splash_dark_b64, html, "hz splash dark")
else:
    print("WARNING: web/hangzhou/splash-dark.b64 missing; Hangzhou dark splash will be empty")

# S-ZZ. inline the Zhengzhou data (13 lines, 233 stations, 26F129).
# Same pattern as Nanjing: precomputed stations/routes from the RMP
# Gallery map (see zhengzhou-city SOURCES.md for the modelling: 2号线<->城郊线 through-operation modelled as two line keys sharing 南四环； 郑许线 11 Xuchang-section stations counted in; unopened 须水/3号航站楼 excluded).
# Map follows the 26E126 J on-demand route: the repo file stays for
# jsDelivr, nothing is inlined into the IPA. No splash file exists
# yet — the native splash is universal (SplashST), so the splash
# placeholders stay empty like Nanjing's.
zz_stations = (BASE / "zhengzhou" / "stations.json").read_text(encoding="utf-8")
zz_routes = (BASE / "zhengzhou" / "routes.json").read_text(encoding="utf-8")
assert "</script" not in zz_stations, "zz stations json must not contain </script"
assert "</script" not in zz_routes, "zz routes json must not contain </script"
html = sub_once(r'/\*__ZZ_STATIONS__\*/\[\]', lambda _: zz_stations, html, "zz stations json")
html = sub_once(r'/\*__ZZ_ROUTES__\*/null', lambda _: zz_routes, html, "zz routes json")
html = sub_once(r'/\*__ZZ_MAP__\*/""', lambda _: '""', html, "zz map svg (26E126 J: on-demand, no longer bundled)")
zz_logo_path = BASE / "zhengzhou" / "logo.b64"
if zz_logo_path.exists():
    zz_logo_b64 = zz_logo_path.read_text(encoding="utf-8").strip()
    html = sub_once(r"/\*__ZZ_LOGO__\*/''", lambda _: "'data:image/png;base64," + zz_logo_b64 + "'", html, "zz logo")
else:
    print("WARNING: web/zhengzhou/logo.b64 missing; Zhengzhou logo will be empty")
zz_splash_path = BASE / "zhengzhou" / "splash.b64"
if zz_splash_path.exists():
    zz_splash_b64 = zz_splash_path.read_text(encoding="utf-8").strip()
    html = sub_once(r'/\*__ZZ_SPLASH__\*/', lambda _: zz_splash_b64, html, "zz splash")
else:
    print("WARNING: web/zhengzhou/splash.b64 missing; Zhengzhou splash will be empty")
zz_splash_dark_path = BASE / "zhengzhou" / "splash-dark.b64"
if zz_splash_dark_path.exists():
    zz_splash_dark_b64 = zz_splash_dark_path.read_text(encoding="utf-8").strip()
    html = sub_once(r'/\*__ZZ_SPLASH_DARK__\*/', lambda _: zz_splash_dark_b64, html, "zz splash dark")
else:
    print("WARNING: web/zhengzhou/splash-dark.b64 missing; Zhengzhou dark splash will be empty")

# 26F130: Xi'an (248 stations) — same pattern as Zhengzhou: precomputed
# stations/routes from the RMP Gallery map (see xian-city SOURCES.md).
# Map follows the 26E126 J on-demand route: the repo file stays for
# jsDelivr, nothing is inlined into the IPA. No splash file exists —
# the native splash is universal (SplashST), so the splash
# placeholders stay empty like Zhengzhou's.
xa_stations = (BASE / "xian" / "stations.json").read_text(encoding="utf-8")
xa_routes = (BASE / "xian" / "routes.json").read_text(encoding="utf-8")
assert "</script" not in xa_stations, "xa stations json must not contain </script"
assert "</script" not in xa_routes, "xa routes json must not contain </script"
html = sub_once(r'/\*__XA_STATIONS__\*/\[\]', lambda _: xa_stations, html, "xa stations json")
html = sub_once(r'/\*__XA_ROUTES__\*/null', lambda _: xa_routes, html, "xa routes json")
html = sub_once(r'/\*__XA_MAP__\*/""', lambda _: '""', html, "xa map svg (26E126 J: on-demand, no longer bundled)")
xa_logo_path = BASE / "xian" / "logo.b64"
if xa_logo_path.exists():
    xa_logo_b64 = xa_logo_path.read_text(encoding="utf-8").strip()
    html = sub_once(r"/\*__XA_LOGO__\*/''", lambda _: "'data:image/png;base64," + xa_logo_b64 + "'", html, "xa logo")
else:
    print("WARNING: web/xian/logo.b64 missing; Xi'an logo will be empty")
xa_splash_path = BASE / "xian" / "splash.b64"
if xa_splash_path.exists():
    xa_splash_b64 = xa_splash_path.read_text(encoding="utf-8").strip()
    html = sub_once(r'/\*__XA_SPLASH__\*/', lambda _: xa_splash_b64, html, "xa splash")
else:
    print("WARNING: web/xian/splash.b64 missing; Xi'an splash will be empty")
xa_splash_dark_path = BASE / "xian" / "splash-dark.b64"
if xa_splash_dark_path.exists():
    xa_splash_dark_b64 = xa_splash_dark_path.read_text(encoding="utf-8").strip()
    html = sub_once(r'/\*__XA_SPLASH_DARK__\*/', lambda _: xa_splash_dark_b64, html, "xa splash dark")
else:
    print("WARNING: web/xian/splash-dark.b64 missing; Xi'an dark splash will be empty")

# 26F130: Suzhou (235 stations) — same pattern as Zhengzhou: precomputed
# stations/routes from the RMP Gallery map (see suzhou-city SOURCES.md).
# Map follows the 26E126 J on-demand route: the repo file stays for
# jsDelivr, nothing is inlined into the IPA. No splash file exists —
# the native splash is universal (SplashST), so the splash
# placeholders stay empty like Zhengzhou's.
su_stations = (BASE / "suzhou" / "stations.json").read_text(encoding="utf-8")
su_routes = (BASE / "suzhou" / "routes.json").read_text(encoding="utf-8")
assert "</script" not in su_stations, "su stations json must not contain </script"
assert "</script" not in su_routes, "su routes json must not contain </script"
html = sub_once(r'/\*__SU_STATIONS__\*/\[\]', lambda _: su_stations, html, "su stations json")
html = sub_once(r'/\*__SU_ROUTES__\*/null', lambda _: su_routes, html, "su routes json")
html = sub_once(r'/\*__SU_MAP__\*/""', lambda _: '""', html, "su map svg (26E126 J: on-demand, no longer bundled)")
su_logo_path = BASE / "suzhou" / "logo.b64"
if su_logo_path.exists():
    su_logo_b64 = su_logo_path.read_text(encoding="utf-8").strip()
    html = sub_once(r"/\*__SU_LOGO__\*/''", lambda _: "'data:image/png;base64," + su_logo_b64 + "'", html, "su logo")
else:
    print("WARNING: web/suzhou/logo.b64 missing; Suzhou logo will be empty")
su_splash_path = BASE / "suzhou" / "splash.b64"
if su_splash_path.exists():
    su_splash_b64 = su_splash_path.read_text(encoding="utf-8").strip()
    html = sub_once(r'/\*__SU_SPLASH__\*/', lambda _: su_splash_b64, html, "su splash")
else:
    print("WARNING: web/suzhou/splash.b64 missing; Suzhou splash will be empty")
su_splash_dark_path = BASE / "suzhou" / "splash-dark.b64"
if su_splash_dark_path.exists():
    su_splash_dark_b64 = su_splash_dark_path.read_text(encoding="utf-8").strip()
    html = sub_once(r'/\*__SU_SPLASH_DARK__\*/', lambda _: su_splash_dark_b64, html, "su splash dark")
else:
    print("WARNING: web/suzhou/splash-dark.b64 missing; Suzhou dark splash will be empty")

# 26F130: Hefei (204 stations) — same pattern as Zhengzhou: precomputed
# stations/routes from the RMP Gallery map (see hefei-city SOURCES.md).
# Map follows the 26E126 J on-demand route: the repo file stays for
# jsDelivr, nothing is inlined into the IPA. No splash file exists —
# the native splash is universal (SplashST), so the splash
# placeholders stay empty like Zhengzhou's.
hf_stations = (BASE / "hefei" / "stations.json").read_text(encoding="utf-8")
hf_routes = (BASE / "hefei" / "routes.json").read_text(encoding="utf-8")
assert "</script" not in hf_stations, "hf stations json must not contain </script"
assert "</script" not in hf_routes, "hf routes json must not contain </script"
html = sub_once(r'/\*__HF_STATIONS__\*/\[\]', lambda _: hf_stations, html, "hf stations json")
html = sub_once(r'/\*__HF_ROUTES__\*/null', lambda _: hf_routes, html, "hf routes json")
html = sub_once(r'/\*__HF_MAP__\*/""', lambda _: '""', html, "hf map svg (26E126 J: on-demand, no longer bundled)")
hf_logo_path = BASE / "hefei" / "logo.b64"
if hf_logo_path.exists():
    hf_logo_b64 = hf_logo_path.read_text(encoding="utf-8").strip()
    html = sub_once(r"/\*__HF_LOGO__\*/''", lambda _: "'data:image/png;base64," + hf_logo_b64 + "'", html, "hf logo")
else:
    print("WARNING: web/hefei/logo.b64 missing; Hefei logo will be empty")
hf_splash_path = BASE / "hefei" / "splash.b64"
if hf_splash_path.exists():
    hf_splash_b64 = hf_splash_path.read_text(encoding="utf-8").strip()
    html = sub_once(r'/\*__HF_SPLASH__\*/', lambda _: hf_splash_b64, html, "hf splash")
else:
    print("WARNING: web/hefei/splash.b64 missing; Hefei splash will be empty")
hf_splash_dark_path = BASE / "hefei" / "splash-dark.b64"
if hf_splash_dark_path.exists():
    hf_splash_dark_b64 = hf_splash_dark_path.read_text(encoding="utf-8").strip()
    html = sub_once(r'/\*__HF_SPLASH_DARK__\*/', lambda _: hf_splash_dark_b64, html, "hf splash dark")
else:
    print("WARNING: web/hefei/splash-dark.b64 missing; Hefei dark splash will be empty")

# 26F130: Jinan (102 stations) — same pattern as Zhengzhou: precomputed
# stations/routes from the RMP Gallery map (see jinan-city SOURCES.md).
# Map follows the 26E126 J on-demand route: the repo file stays for
# jsDelivr, nothing is inlined into the IPA. No splash file exists —
# the native splash is universal (SplashST), so the splash
# placeholders stay empty like Zhengzhou's.
jn_stations = (BASE / "jinan" / "stations.json").read_text(encoding="utf-8")
jn_routes = (BASE / "jinan" / "routes.json").read_text(encoding="utf-8")
assert "</script" not in jn_stations, "jn stations json must not contain </script"
assert "</script" not in jn_routes, "jn routes json must not contain </script"
html = sub_once(r'/\*__JN_STATIONS__\*/\[\]', lambda _: jn_stations, html, "jn stations json")
html = sub_once(r'/\*__JN_ROUTES__\*/null', lambda _: jn_routes, html, "jn routes json")
html = sub_once(r'/\*__JN_MAP__\*/""', lambda _: '""', html, "jn map svg (26E126 J: on-demand, no longer bundled)")
jn_logo_path = BASE / "jinan" / "logo.b64"
if jn_logo_path.exists():
    jn_logo_b64 = jn_logo_path.read_text(encoding="utf-8").strip()
    html = sub_once(r"/\*__JN_LOGO__\*/''", lambda _: "'data:image/png;base64," + jn_logo_b64 + "'", html, "jn logo")
else:
    print("WARNING: web/jinan/logo.b64 missing; Jinan logo will be empty")
jn_splash_path = BASE / "jinan" / "splash.b64"
if jn_splash_path.exists():
    jn_splash_b64 = jn_splash_path.read_text(encoding="utf-8").strip()
    html = sub_once(r'/\*__JN_SPLASH__\*/', lambda _: jn_splash_b64, html, "jn splash")
else:
    print("WARNING: web/jinan/splash.b64 missing; Jinan splash will be empty")
jn_splash_dark_path = BASE / "jinan" / "splash-dark.b64"
if jn_splash_dark_path.exists():
    jn_splash_dark_b64 = jn_splash_dark_path.read_text(encoding="utf-8").strip()
    html = sub_once(r'/\*__JN_SPLASH_DARK__\*/', lambda _: jn_splash_dark_b64, html, "jn splash dark")
else:
    print("WARNING: web/jinan/splash-dark.b64 missing; Jinan dark splash will be empty")

# 26F130: Changsha (151 stations) — same pattern as Zhengzhou: precomputed
# stations/routes from the RMP Gallery map (see changsha-city SOURCES.md).
# Map follows the 26E126 J on-demand route: the repo file stays for
# jsDelivr, nothing is inlined into the IPA. No splash file exists —
# the native splash is universal (SplashST), so the splash
# placeholders stay empty like Zhengzhou's.
cs_stations = (BASE / "changsha" / "stations.json").read_text(encoding="utf-8")
cs_routes = (BASE / "changsha" / "routes.json").read_text(encoding="utf-8")
assert "</script" not in cs_stations, "cs stations json must not contain </script"
assert "</script" not in cs_routes, "cs routes json must not contain </script"
html = sub_once(r'/\*__CS_STATIONS__\*/\[\]', lambda _: cs_stations, html, "cs stations json")
html = sub_once(r'/\*__CS_ROUTES__\*/null', lambda _: cs_routes, html, "cs routes json")
html = sub_once(r'/\*__CS_MAP__\*/""', lambda _: '""', html, "cs map svg (26E126 J: on-demand, no longer bundled)")
cs_logo_path = BASE / "changsha" / "logo.b64"
if cs_logo_path.exists():
    cs_logo_b64 = cs_logo_path.read_text(encoding="utf-8").strip()
    html = sub_once(r"/\*__CS_LOGO__\*/''", lambda _: "'data:image/png;base64," + cs_logo_b64 + "'", html, "cs logo")
else:
    print("WARNING: web/changsha/logo.b64 missing; Changsha logo will be empty")
cs_splash_path = BASE / "changsha" / "splash.b64"
if cs_splash_path.exists():
    cs_splash_b64 = cs_splash_path.read_text(encoding="utf-8").strip()
    html = sub_once(r'/\*__CS_SPLASH__\*/', lambda _: cs_splash_b64, html, "cs splash")
else:
    print("WARNING: web/changsha/splash.b64 missing; Changsha splash will be empty")
cs_splash_dark_path = BASE / "changsha" / "splash-dark.b64"
if cs_splash_dark_path.exists():
    cs_splash_dark_b64 = cs_splash_dark_path.read_text(encoding="utf-8").strip()
    html = sub_once(r'/\*__CS_SPLASH_DARK__\*/', lambda _: cs_splash_dark_b64, html, "cs splash dark")
else:
    print("WARNING: web/changsha/splash-dark.b64 missing; Changsha dark splash will be empty")

# 26F130: Fuzhou (102 stations) — same pattern as Zhengzhou: precomputed
# stations/routes from the RMP Gallery map (see fuzhou-city SOURCES.md).
# Map follows the 26E126 J on-demand route: the repo file stays for
# jsDelivr, nothing is inlined into the IPA. No splash file exists —
# the native splash is universal (SplashST), so the splash
# placeholders stay empty like Zhengzhou's.
fz_stations = (BASE / "fuzhou" / "stations.json").read_text(encoding="utf-8")
fz_routes = (BASE / "fuzhou" / "routes.json").read_text(encoding="utf-8")
assert "</script" not in fz_stations, "fz stations json must not contain </script"
assert "</script" not in fz_routes, "fz routes json must not contain </script"
html = sub_once(r'/\*__FZ_STATIONS__\*/\[\]', lambda _: fz_stations, html, "fz stations json")
html = sub_once(r'/\*__FZ_ROUTES__\*/null', lambda _: fz_routes, html, "fz routes json")
html = sub_once(r'/\*__FZ_MAP__\*/""', lambda _: '""', html, "fz map svg (26E126 J: on-demand, no longer bundled)")
fz_logo_path = BASE / "fuzhou" / "logo.b64"
if fz_logo_path.exists():
    fz_logo_b64 = fz_logo_path.read_text(encoding="utf-8").strip()
    html = sub_once(r"/\*__FZ_LOGO__\*/''", lambda _: "'data:image/png;base64," + fz_logo_b64 + "'", html, "fz logo")
else:
    print("WARNING: web/fuzhou/logo.b64 missing; Fuzhou logo will be empty")
fz_splash_path = BASE / "fuzhou" / "splash.b64"
if fz_splash_path.exists():
    fz_splash_b64 = fz_splash_path.read_text(encoding="utf-8").strip()
    html = sub_once(r'/\*__FZ_SPLASH__\*/', lambda _: fz_splash_b64, html, "fz splash")
else:
    print("WARNING: web/fuzhou/splash.b64 missing; Fuzhou splash will be empty")
fz_splash_dark_path = BASE / "fuzhou" / "splash-dark.b64"
if fz_splash_dark_path.exists():
    fz_splash_dark_b64 = fz_splash_dark_path.read_text(encoding="utf-8").strip()
    html = sub_once(r'/\*__FZ_SPLASH_DARK__\*/', lambda _: fz_splash_dark_b64, html, "fz splash dark")
else:
    print("WARNING: web/fuzhou/splash-dark.b64 missing; Fuzhou dark splash will be empty")

# 26F130: Kunming (103 stations) — same pattern as Zhengzhou: precomputed
# stations/routes from the RMP Gallery map (see kunming-city SOURCES.md).
# Map follows the 26E126 J on-demand route: the repo file stays for
# jsDelivr, nothing is inlined into the IPA. No splash file exists —
# the native splash is universal (SplashST), so the splash
# placeholders stay empty like Zhengzhou's.
km_stations = (BASE / "kunming" / "stations.json").read_text(encoding="utf-8")
km_routes = (BASE / "kunming" / "routes.json").read_text(encoding="utf-8")
assert "</script" not in km_stations, "km stations json must not contain </script"
assert "</script" not in km_routes, "km routes json must not contain </script"
html = sub_once(r'/\*__KM_STATIONS__\*/\[\]', lambda _: km_stations, html, "km stations json")
html = sub_once(r'/\*__KM_ROUTES__\*/null', lambda _: km_routes, html, "km routes json")
html = sub_once(r'/\*__KM_MAP__\*/""', lambda _: '""', html, "km map svg (26E126 J: on-demand, no longer bundled)")
km_logo_path = BASE / "kunming" / "logo.b64"
if km_logo_path.exists():
    km_logo_b64 = km_logo_path.read_text(encoding="utf-8").strip()
    html = sub_once(r"/\*__KM_LOGO__\*/''", lambda _: "'data:image/png;base64," + km_logo_b64 + "'", html, "km logo")
else:
    print("WARNING: web/kunming/logo.b64 missing; Kunming logo will be empty")
km_splash_path = BASE / "kunming" / "splash.b64"
if km_splash_path.exists():
    km_splash_b64 = km_splash_path.read_text(encoding="utf-8").strip()
    html = sub_once(r'/\*__KM_SPLASH__\*/', lambda _: km_splash_b64, html, "km splash")
else:
    print("WARNING: web/kunming/splash.b64 missing; Kunming splash will be empty")
km_splash_dark_path = BASE / "kunming" / "splash-dark.b64"
if km_splash_dark_path.exists():
    km_splash_dark_b64 = km_splash_dark_path.read_text(encoding="utf-8").strip()
    html = sub_once(r'/\*__KM_SPLASH_DARK__\*/', lambda _: km_splash_dark_b64, html, "km splash dark")
else:
    print("WARNING: web/kunming/splash-dark.b64 missing; Kunming dark splash will be empty")

# 26F130: Nanchang (113 stations) — same pattern as Zhengzhou: precomputed
# stations/routes from the RMP Gallery map (see nanchang-city SOURCES.md).
# Map follows the 26E126 J on-demand route: the repo file stays for
# jsDelivr, nothing is inlined into the IPA. No splash file exists —
# the native splash is universal (SplashST), so the splash
# placeholders stay empty like Zhengzhou's.
nc_stations = (BASE / "nanchang" / "stations.json").read_text(encoding="utf-8")
nc_routes = (BASE / "nanchang" / "routes.json").read_text(encoding="utf-8")
assert "</script" not in nc_stations, "nc stations json must not contain </script"
assert "</script" not in nc_routes, "nc routes json must not contain </script"
html = sub_once(r'/\*__NC_STATIONS__\*/\[\]', lambda _: nc_stations, html, "nc stations json")
html = sub_once(r'/\*__NC_ROUTES__\*/null', lambda _: nc_routes, html, "nc routes json")
html = sub_once(r'/\*__NC_MAP__\*/""', lambda _: '""', html, "nc map svg (26E126 J: on-demand, no longer bundled)")
nc_logo_path = BASE / "nanchang" / "logo.b64"
if nc_logo_path.exists():
    nc_logo_b64 = nc_logo_path.read_text(encoding="utf-8").strip()
    html = sub_once(r"/\*__NC_LOGO__\*/''", lambda _: "'data:image/png;base64," + nc_logo_b64 + "'", html, "nc logo")
else:
    print("WARNING: web/nanchang/logo.b64 missing; Nanchang logo will be empty")
nc_splash_path = BASE / "nanchang" / "splash.b64"
if nc_splash_path.exists():
    nc_splash_b64 = nc_splash_path.read_text(encoding="utf-8").strip()
    html = sub_once(r'/\*__NC_SPLASH__\*/', lambda _: nc_splash_b64, html, "nc splash")
else:
    print("WARNING: web/nanchang/splash.b64 missing; Nanchang splash will be empty")
nc_splash_dark_path = BASE / "nanchang" / "splash-dark.b64"
if nc_splash_dark_path.exists():
    nc_splash_dark_b64 = nc_splash_dark_path.read_text(encoding="utf-8").strip()
    html = sub_once(r'/\*__NC_SPLASH_DARK__\*/', lambda _: nc_splash_dark_b64, html, "nc splash dark")
else:
    print("WARNING: web/nanchang/splash-dark.b64 missing; Nanchang dark splash will be empty")

# S3. inline the Chongqing Rail Transit data (14 lines, 282 stations).
# Same pattern as Jinhua/Changzhou: precomputed stations/routes from the
# user's system-plan map (see chongqing/NOTES.md); the logo is cropped
# from the map; the splash is the user's real image, edited (see NOTES.md).
cq_stations = (BASE / "chongqing" / "stations.json").read_text(encoding="utf-8")
cq_routes = (BASE / "chongqing" / "routes.json").read_text(encoding="utf-8")
cq_logo_b64 = (BASE / "chongqing" / "logo.b64").read_text(encoding="utf-8").strip()
cq_splash_b64 = (BASE / "chongqing" / "splash.b64").read_text(encoding="utf-8").strip()
assert "</script" not in cq_stations, "cq stations json must not contain </script"
assert "</script" not in cq_routes, "cq routes json must not contain </script"
html = sub_once(r'/\*__CQ_STATIONS__\*/\[\]', lambda _: cq_stations, html, "cq stations json")
html = sub_once(r'/\*__CQ_ROUTES__\*/null', lambda _: cq_routes, html, "cq routes json")
html = sub_once(r'/\*__CQ_MAP__\*/""', lambda _: '""', html, "cq map svg (26E126 J: on-demand, no longer bundled)")
html = sub_once(r'/\*__CQ_LOGO__\*/', lambda _: cq_logo_b64, html, "cq logo")
html = sub_once(r'/\*__CQ_SPLASH__\*/', lambda _: cq_splash_b64, html, "cq splash")
cq_splash_dark_b64 = (BASE / "chongqing" / "splash-dark.b64").read_text(encoding="utf-8").strip()
html = sub_once(r'/\*__CQ_SPLASH_DARK__\*/', lambda _: cq_splash_dark_b64, html, "cq splash dark")

# S4. inline the Changchun Rail Transit data (8 operating lines, 142 stations).
# Same pattern as Harbin/Dalian/Jinhua/Changzhou/Chongqing: precomputed
# stations/routes from the user's schematic map (see changchun/NOTES.md);
# Line 9, the L3 天泽大路 extension, the L1 southern extension and the
# closed 辽宁路 are drawn on the map but are NOT in the data files.
cc_stations = (BASE / "changchun" / "stations.json").read_text(encoding="utf-8")
cc_routes = (BASE / "changchun" / "routes.json").read_text(encoding="utf-8")
cc_logo_b64 = (BASE / "changchun" / "logo.b64").read_text(encoding="utf-8").strip()
cc_splash_b64 = (BASE / "changchun" / "splash.b64").read_text(encoding="utf-8").strip()
assert "</script" not in cc_stations, "cc stations json must not contain </script"
assert "</script" not in cc_routes, "cc routes json must not contain </script"
html = sub_once(r'/\*__CC_STATIONS__\*/\[\]', lambda _: cc_stations, html, "cc stations json")
html = sub_once(r'/\*__CC_ROUTES__\*/null', lambda _: cc_routes, html, "cc routes json")
html = sub_once(r'/\*__CC_MAP__\*/""', lambda _: '""', html, "cc map svg (26E126 J: on-demand, no longer bundled)")
html = sub_once(r'/\*__CC_LOGO__\*/', lambda _: cc_logo_b64, html, "cc logo")
html = sub_once(r'/\*__CC_SPLASH__\*/', lambda _: cc_splash_b64, html, "cc splash")
cc_splash_dark_b64 = (BASE / "changchun" / "splash-dark.b64").read_text(encoding="utf-8").strip()
html = sub_once(r'/\*__CC_SPLASH_DARK__\*/', lambda _: cc_splash_dark_b64, html, "cc splash dark")

# P. inline the first/last-train timetable data (web/timetable/*.json,
# Sun-Thu standard timetable) + the user's calendar-clock tab icon.
bj_tt = (BASE / "timetable" / "bj.json").read_text(encoding="utf-8")
sy_tt = (BASE / "timetable" / "sy.json").read_text(encoding="utf-8")
sh_tt = (BASE / "timetable" / "sh.json").read_text(encoding="utf-8")
sh_hw_path = BASE / "timetable" / "sh-headway.json"
sh_hw = json.dumps({"lines": json.loads(sh_hw_path.read_text(encoding="utf-8"))["lines"]}, ensure_ascii=False) if sh_hw_path.exists() else "{}"
hb_tt = (BASE / "timetable" / "hb.json").read_text(encoding="utf-8")
dl_tt = (BASE / "timetable" / "dl.json").read_text(encoding="utf-8")
jh_tt = (BASE / "timetable" / "jh.json").read_text(encoding="utf-8")
cz_tt = (BASE / "timetable" / "cz.json").read_text(encoding="utf-8")
cq_tt = (BASE / "timetable" / "cq.json").read_text(encoding="utf-8")
cc_tt = (BASE / "timetable" / "cc.json").read_text(encoding="utf-8")
sz_tt = (BASE / "timetable" / "sz.json").read_text(encoding="utf-8")
cd_tt = (BASE / "timetable" / "cd.json").read_text(encoding="utf-8")
qd_tt_path = BASE / "timetable" / "qd.json"
qd_tt = qd_tt_path.read_text(encoding="utf-8") if qd_tt_path.exists() else "{}"
sjz_tt_path = BASE / "timetable" / "sjz.json"
sjz_tt = sjz_tt_path.read_text(encoding="utf-8") if sjz_tt_path.exists() else "{}"
# 石家庄1号线 2026-12-26 整表替换 (C73): dated table inlined
# beside the old one; template.html date-gates the merge.
sjz_tt26_path = BASE / "timetable" / "sjz-20261226.json"
sjz_tt26 = sjz_tt26_path.read_text(encoding="utf-8") if sjz_tt26_path.exists() else "{}"
tj_tt_path = BASE / "timetable" / "tj.json"
tj_tt = tj_tt_path.read_text(encoding="utf-8") if tj_tt_path.exists() else "{}"
wx_tt_path = BASE / "timetable" / "wx.json"
wx_tt = wx_tt_path.read_text(encoding="utf-8") if wx_tt_path.exists() else "{}"
ly_tt_path = BASE / "timetable" / "ly.json"
ly_tt = ly_tt_path.read_text(encoding="utf-8") if ly_tt_path.exists() else "{}"
dg_tt_path = BASE / "timetable" / "dg.json"
dg_tt = dg_tt_path.read_text(encoding="utf-8") if dg_tt_path.exists() else "{}"
ty_tt_path = BASE / "timetable" / "ty.json"
ty_tt = ty_tt_path.read_text(encoding="utf-8") if ty_tt_path.exists() else "{}"
nt_tt_path = BASE / "timetable" / "nt.json"
nt_tt = nt_tt_path.read_text(encoding="utf-8") if nt_tt_path.exists() else "{}"
lz_tt_path = BASE / "timetable" / "lz.json"
lz_tt = lz_tt_path.read_text(encoding="utf-8") if lz_tt_path.exists() else "{}"
hhht_tt_path = BASE / "timetable" / "hhht.json"
hhht_tt = hhht_tt_path.read_text(encoding="utf-8") if hhht_tt_path.exists() else "{}"
tz_tt_path = BASE / "timetable" / "tz.json"
tz_tt = tz_tt_path.read_text(encoding="utf-8") if tz_tt_path.exists() else "{}"
hk_tt_path = BASE / "timetable" / "hk.json"
hk_tt = hk_tt_path.read_text(encoding="utf-8") if hk_tt_path.exists() else "{}"
xz_tt_path = BASE / "timetable" / "xz.json"
xz_tt = xz_tt_path.read_text(encoding="utf-8") if xz_tt_path.exists() else "{}"
xm_tt_path = BASE / "timetable" / "xm.json"
xm_tt = xm_tt_path.read_text(encoding="utf-8") if xm_tt_path.exists() else "{}"
wuhu_tt_path = BASE / "timetable" / "wuhu.json"
wuhu_tt = wuhu_tt_path.read_text(encoding="utf-8") if wuhu_tt_path.exists() else "{}"
wz_tt_path = BASE / "timetable" / "wz.json"
wz_tt = wz_tt_path.read_text(encoding="utf-8") if wz_tt_path.exists() else "{}"
wlmq_tt_path = BASE / "timetable" / "wlmq.json"
wlmq_tt = wlmq_tt_path.read_text(encoding="utf-8") if wlmq_tt_path.exists() else "{}"
sx_tt_path = BASE / "timetable" / "sx.json"
sx_tt = sx_tt_path.read_text(encoding="utf-8") if sx_tt_path.exists() else "{}"
nb_tt_path = BASE / "timetable" / "nb.json"
nb_tt = nb_tt_path.read_text(encoding="utf-8") if nb_tt_path.exists() else "{}"
nn_tt_path = BASE / "timetable" / "nn.json"
nn_tt = nn_tt_path.read_text(encoding="utf-8") if nn_tt_path.exists() else "{}"
gy_tt_path = BASE / "timetable" / "gy.json"
gy_tt = gy_tt_path.read_text(encoding="utf-8") if gy_tt_path.exists() else "{}"
fs_tt_path = BASE / "timetable" / "fs.json"
fs_tt = fs_tt_path.read_text(encoding="utf-8") if fs_tt_path.exists() else "{}"
chuzhou_tt_path = BASE / "timetable" / "chuzhou.json"
chuzhou_tt = chuzhou_tt_path.read_text(encoding="utf-8") if chuzhou_tt_path.exists() else "{}"
mo_tt_path = BASE / "timetable" / "mo.json"
mo_tt = mo_tt_path.read_text(encoding="utf-8") if mo_tt_path.exists() else "{}"
gz_tt_path = BASE / "timetable" / "gz.json"
gz_tt = gz_tt_path.read_text(encoding="utf-8") if gz_tt_path.exists() else "{}"
nj_tt_path = BASE / "timetable" / "nj.json"
nj_tt = nj_tt_path.read_text(encoding="utf-8") if nj_tt_path.exists() else "{}"
wh_tt_path = BASE / "timetable" / "wh.json"
wh_tt = wh_tt_path.read_text(encoding="utf-8") if wh_tt_path.exists() else "{}"
hz_tt_path = BASE / "timetable" / "hz.json"
hz_tt = hz_tt_path.read_text(encoding="utf-8") if hz_tt_path.exists() else "{}"
zz_tt_path = BASE / "timetable" / "zz.json"
zz_tt = zz_tt_path.read_text(encoding="utf-8") if zz_tt_path.exists() else "{}"
xa_tt_path = BASE / "timetable" / "xa.json"
xa_tt = xa_tt_path.read_text(encoding="utf-8") if xa_tt_path.exists() else "{}"
su_tt_path = BASE / "timetable" / "su.json"
su_tt = su_tt_path.read_text(encoding="utf-8") if su_tt_path.exists() else "{}"
hf_tt_path = BASE / "timetable" / "hf.json"
hf_tt = hf_tt_path.read_text(encoding="utf-8") if hf_tt_path.exists() else "{}"
jn_tt_path = BASE / "timetable" / "jn.json"
jn_tt = jn_tt_path.read_text(encoding="utf-8") if jn_tt_path.exists() else "{}"
cs_tt_path = BASE / "timetable" / "cs.json"
cs_tt = cs_tt_path.read_text(encoding="utf-8") if cs_tt_path.exists() else "{}"
fz_tt_path = BASE / "timetable" / "fz.json"
fz_tt = fz_tt_path.read_text(encoding="utf-8") if fz_tt_path.exists() else "{}"
km_tt_path = BASE / "timetable" / "km.json"
km_tt = km_tt_path.read_text(encoding="utf-8") if km_tt_path.exists() else "{}"
nc_tt_path = BASE / "timetable" / "nc.json"
nc_tt = nc_tt_path.read_text(encoding="utf-8") if nc_tt_path.exists() else "{}"
tt_icon_b64 = (BASE / "timetable-icon.b64").read_text(encoding="utf-8").strip()
assert "</script" not in bj_tt, "bj timetable json must not contain </script"
assert "</script" not in sy_tt, "sy timetable json must not contain </script"
assert "</script" not in sh_tt, "sh timetable json must not contain </script"
assert "</script" not in sh_hw, "sh headway json must not contain </script"
assert "</script" not in hb_tt, "hb timetable json must not contain </script"
assert "</script" not in dl_tt, "dl timetable json must not contain </script"
assert "</script" not in jh_tt, "jh timetable json must not contain </script"
assert "</script" not in cz_tt, "cz timetable json must not contain </script"
assert "</script" not in cq_tt, "cq timetable json must not contain </script"
assert "</script" not in cc_tt, "cc timetable json must not contain </script"
assert "</script" not in sz_tt, "sz timetable json must not contain </script"
assert "</script" not in cd_tt, "cd timetable json must not contain </script"
assert "</script" not in qd_tt, "qd timetable json must not contain </script"
assert "</script" not in sjz_tt, "sjz timetable json must not contain </script"
assert "</script" not in sjz_tt26, "sjz-20261226 timetable json must not contain </script"
assert "</script" not in tj_tt, "tj timetable json must not contain </script"
assert "</script" not in wx_tt, "wx timetable json must not contain </script"
assert "</script" not in ly_tt, "ly timetable json must not contain </script"
assert "</script" not in dg_tt, "dg timetable json must not contain </script"
assert "</script" not in ty_tt, "ty timetable json must not contain </script"
assert "</script" not in nt_tt, "nt timetable json must not contain </script"
assert "</script" not in lz_tt, "lz timetable json must not contain </script"
assert "</script" not in hhht_tt, "hhht timetable json must not contain </script"
assert "</script" not in tz_tt, "tz timetable json must not contain </script"
assert "</script" not in gz_tt, "gz timetable json must not contain </script"
assert "</script" not in nj_tt, "nj timetable json must not contain </script"
assert "</script" not in wh_tt, "wh timetable json must not contain </script"
assert "</script" not in hz_tt, "hz timetable json must not contain </script"
assert "</script" not in zz_tt, "zz timetable json must not contain </script"
html = sub_once(r'/\*__BJ_TIMETABLE__\*/\{\}', lambda _: bj_tt, html, "bj timetable json")
html = sub_once(r'/\*__SY_TIMETABLE__\*/\{\}', lambda _: sy_tt, html, "sy timetable json")
html = sub_once(r'/\*__SH_TIMETABLE__\*/\{\}', lambda _: sh_tt, html, "sh timetable json")
html = sub_once(r'/\*__SH_HEADWAY__\*/\{\}', lambda _: sh_hw, html, "sh headway json")
html = sub_once(r'/\*__HB_TIMETABLE__\*/\{\}', lambda _: hb_tt, html, "hb timetable json")
html = sub_once(r'/\*__DL_TIMETABLE__\*/\{\}', lambda _: dl_tt, html, "dl timetable json")
html = sub_once(r'/\*__JH_TIMETABLE__\*/\{\}', lambda _: jh_tt, html, "jh timetable json")
html = sub_once(r'/\*__CZ_TIMETABLE__\*/\{\}', lambda _: cz_tt, html, "cz timetable json")
html = sub_once(r'/\*__CQ_TIMETABLE__\*/\{\}', lambda _: cq_tt, html, "cq timetable json")
html = sub_once(r'/\*__CC_TIMETABLE__\*/\{\}', lambda _: cc_tt, html, "cc timetable json")
html = sub_once(r'/\*__SZ_TIMETABLE__\*/\{\}', lambda _: sz_tt, html, "sz timetable json")
html = sub_once(r'/\*__CD_TIMETABLE__\*/\{\}', lambda _: cd_tt, html, "cd timetable json")
html = sub_once(r'/\*__QD_TIMETABLE__\*/\{\}', lambda _: qd_tt, html, "qd timetable json")
html = sub_once(r'/\*__SJZ_TIMETABLE__\*/\{\}', lambda _: sjz_tt, html, "sjz timetable json")
html = sub_once(r'/\*__SJZ_TIMETABLE_20261226__\*/\{\}', lambda _: sjz_tt26, html, "sjz-20261226 timetable json")
html = sub_once(r'/\*__TJ_TIMETABLE__\*/\{\}', lambda _: tj_tt, html, "tj timetable json")
html = sub_once(r'/\*__WX_TIMETABLE__\*/\{\}', lambda _: wx_tt, html, "wx timetable json")
html = sub_once(r'/\*__LY_TIMETABLE__\*/\{\}', lambda _: ly_tt, html, "ly timetable json")
html = sub_once(r'/\*__DG_TIMETABLE__\*/\{\}', lambda _: dg_tt, html, "dg timetable json")
html = sub_once(r'/\*__TY_TIMETABLE__\*/\{\}', lambda _: ty_tt, html, "ty timetable json")
html = sub_once(r'/\*__NT_TIMETABLE__\*/\{\}', lambda _: nt_tt, html, "nt timetable json")
html = sub_once(r'/\*__LZ_TIMETABLE__\*/\{\}', lambda _: lz_tt, html, "lz timetable json")
html = sub_once(r'/\*__HHHT_TIMETABLE__\*/\{\}', lambda _: hhht_tt, html, "hhht timetable json")
html = sub_once(r'/\*__TZ_TIMETABLE__\*/\{\}', lambda _: tz_tt, html, "tz timetable json")
html = sub_once(r'/\*__HK_TIMETABLE__\*/\{\}', lambda _: hk_tt, html, "hk timetable json")
html = sub_once(r'/\*__XZ_TIMETABLE__\*/\{\}', lambda _: xz_tt, html, "xz timetable json")
html = sub_once(r'/\*__XM_TIMETABLE__\*/\{\}', lambda _: xm_tt, html, "xm timetable json")
html = sub_once(r'/\*__WUHU_TIMETABLE__\*/\{\}', lambda _: wuhu_tt, html, "wuhu timetable json")
html = sub_once(r'/\*__WZ_TIMETABLE__\*/\{\}', lambda _: wz_tt, html, "wz timetable json")
html = sub_once(r'/\*__WLMQ_TIMETABLE__\*/\{\}', lambda _: wlmq_tt, html, "wlmq timetable json")
html = sub_once(r'/\*__SX_TIMETABLE__\*/\{\}', lambda _: sx_tt, html, "sx timetable json")
html = sub_once(r'/\*__NB_TIMETABLE__\*/\{\}', lambda _: nb_tt, html, "nb timetable json")
html = sub_once(r'/\*__NN_TIMETABLE__\*/\{\}', lambda _: nn_tt, html, "nn timetable json")
html = sub_once(r'/\*__GY_TIMETABLE__\*/\{\}', lambda _: gy_tt, html, "gy timetable json")
html = sub_once(r'/\*__FS_TIMETABLE__\*/\{\}', lambda _: fs_tt, html, "fs timetable json")
html = sub_once(r'/\*__CHUZHOU_TIMETABLE__\*/\{\}', lambda _: chuzhou_tt, html, "chuzhou timetable json")
html = sub_once(r'/\*__MO_TIMETABLE__\*/\{\}', lambda _: mo_tt, html, "macau timetable json")
html = sub_once(r'/\*__GZ_TIMETABLE__\*/\{\}', lambda _: gz_tt, html, "gz timetable json")
html = sub_once(r'/\*__NJ_TIMETABLE__\*/\{\}', lambda _: nj_tt, html, "nj timetable json")
html = sub_once(r'/\*__WH_TIMETABLE__\*/\{\}', lambda _: wh_tt, html, "wh timetable json")
html = sub_once(r'/\*__HZ_TIMETABLE__\*/\{\}', lambda _: hz_tt, html, "hz timetable json")
html = sub_once(r'/\*__ZZ_TIMETABLE__\*/\{\}', lambda _: zz_tt, html, "zz timetable json")
html = sub_once(r'/\*__XA_TIMETABLE__\*/\{\}', lambda _: xa_tt, html, "xa timetable json")
html = sub_once(r'/\*__SU_TIMETABLE__\*/\{\}', lambda _: su_tt, html, "su timetable json")
html = sub_once(r'/\*__HF_TIMETABLE__\*/\{\}', lambda _: hf_tt, html, "hf timetable json")
html = sub_once(r'/\*__JN_TIMETABLE__\*/\{\}', lambda _: jn_tt, html, "jn timetable json")
html = sub_once(r'/\*__CS_TIMETABLE__\*/\{\}', lambda _: cs_tt, html, "cs timetable json")
html = sub_once(r'/\*__FZ_TIMETABLE__\*/\{\}', lambda _: fz_tt, html, "fz timetable json")
html = sub_once(r'/\*__KM_TIMETABLE__\*/\{\}', lambda _: km_tt, html, "km timetable json")
html = sub_once(r'/\*__NC_TIMETABLE__\*/\{\}', lambda _: nc_tt, html, "nc timetable json")
html = sub_once(r'/\*__TT_ICON__\*/', lambda _: tt_icon_b64, html, "timetable icon")

# U. inline verified station lat/lng (web/latlng/latlng-{city}.json,
# Wikidata-sourced, 6 decimals; name -> [lat, lng]). Unmatched stations
# are simply absent from a table — never invented or interpolated. The
# web merges each city's table into its station objects by exact Chinese
# name (see applyLatLng in template.html); stations without a match keep
# no lat/lng and are skipped by the nearest-station search.
bj_ll = (BASE / "latlng" / "latlng-bj.json").read_text(encoding="utf-8")
sy_ll = (BASE / "latlng" / "latlng-sy.json").read_text(encoding="utf-8")
sh_ll = (BASE / "latlng" / "latlng-sh.json").read_text(encoding="utf-8")
hb_ll = (BASE / "latlng" / "latlng-hb.json").read_text(encoding="utf-8")
dl_ll = (BASE / "latlng" / "latlng-dl.json").read_text(encoding="utf-8")
jh_ll = (BASE / "latlng" / "latlng-jh.json").read_text(encoding="utf-8")
cz_ll = (BASE / "latlng" / "latlng-cz.json").read_text(encoding="utf-8")
cq_ll = (BASE / "latlng" / "latlng-cq.json").read_text(encoding="utf-8")
cc_ll = (BASE / "latlng" / "latlng-cc.json").read_text(encoding="utf-8")
sz_ll = (BASE / "latlng" / "latlng-sz.json").read_text(encoding="utf-8")
cd_ll = (BASE / "latlng" / "latlng-cd.json").read_text(encoding="utf-8")
qd_ll = (BASE / "latlng" / "latlng-qd.json").read_text(encoding="utf-8")
sjz_ll = (BASE / "latlng" / "latlng-sjz.json").read_text(encoding="utf-8")
tj_ll = (BASE / "latlng" / "latlng-tj.json").read_text(encoding="utf-8")
wx_ll = (BASE / "latlng" / "latlng-wx.json").read_text(encoding="utf-8")
ly_ll = (BASE / "latlng" / "latlng-ly.json").read_text(encoding="utf-8")
dg_ll = (BASE / "latlng" / "latlng-dg.json").read_text(encoding="utf-8")
ty_ll = (BASE / "latlng" / "latlng-ty.json").read_text(encoding="utf-8")
nt_ll = (BASE / "latlng" / "latlng-nt.json").read_text(encoding="utf-8")
lz_ll = (BASE / "latlng" / "latlng-lz.json").read_text(encoding="utf-8")
hhht_ll = (BASE / "latlng" / "latlng-hhht.json").read_text(encoding="utf-8")
tz_ll = (BASE / "latlng" / "latlng-tz.json").read_text(encoding="utf-8")
hk_ll = (BASE / "latlng" / "latlng-hk.json").read_text(encoding="utf-8")
xz_ll = (BASE / "latlng" / "latlng-xz.json").read_text(encoding="utf-8")
xm_ll = (BASE / "latlng" / "latlng-xm.json").read_text(encoding="utf-8")
wuhu_ll = (BASE / "latlng" / "latlng-wuhu.json").read_text(encoding="utf-8")
wz_ll = (BASE / "latlng" / "latlng-wz.json").read_text(encoding="utf-8")
wlmq_ll = (BASE / "latlng" / "latlng-wlmq.json").read_text(encoding="utf-8")
sx_ll = (BASE / "latlng" / "latlng-sx.json").read_text(encoding="utf-8")
nb_ll = (BASE / "latlng" / "latlng-nb.json").read_text(encoding="utf-8")
nn_ll = (BASE / "latlng" / "latlng-nn.json").read_text(encoding="utf-8")
gy_ll = (BASE / "latlng" / "latlng-gy.json").read_text(encoding="utf-8")
fs_ll = (BASE / "latlng" / "latlng-fs.json").read_text(encoding="utf-8")
chuzhou_ll = (BASE / "latlng" / "latlng-chuzhou.json").read_text(encoding="utf-8")
mo_ll = (BASE / "latlng" / "latlng-mo.json").read_text(encoding="utf-8")
gz_ll = (BASE / "latlng" / "latlng-gz.json").read_text(encoding="utf-8")
nj_ll = (BASE / "latlng" / "latlng-nj.json").read_text(encoding="utf-8")
wh_ll = (BASE / "latlng" / "latlng-wh.json").read_text(encoding="utf-8")
hz_ll = (BASE / "latlng" / "latlng-hz.json").read_text(encoding="utf-8")
zz_ll = (BASE / "latlng" / "latlng-zz.json").read_text(encoding="utf-8")
xa_ll = (BASE / "latlng" / "latlng-xa.json").read_text(encoding="utf-8")
su_ll = (BASE / "latlng" / "latlng-su.json").read_text(encoding="utf-8")
hf_ll = (BASE / "latlng" / "latlng-hf.json").read_text(encoding="utf-8")
jn_ll = (BASE / "latlng" / "latlng-jn.json").read_text(encoding="utf-8")
cs_ll = (BASE / "latlng" / "latlng-cs.json").read_text(encoding="utf-8")
fz_ll = (BASE / "latlng" / "latlng-fz.json").read_text(encoding="utf-8")
km_ll = (BASE / "latlng" / "latlng-km.json").read_text(encoding="utf-8")
nc_ll = (BASE / "latlng" / "latlng-nc.json").read_text(encoding="utf-8")
assert "</script" not in bj_ll, "bj latlng json must not contain </script"
assert "</script" not in sy_ll, "sy latlng json must not contain </script"
assert "</script" not in sh_ll, "sh latlng json must not contain </script"
assert "</script" not in hb_ll, "hb latlng json must not contain </script"
assert "</script" not in dl_ll, "dl latlng json must not contain </script"
assert "</script" not in jh_ll, "jh latlng json must not contain </script"
assert "</script" not in cz_ll, "cz latlng json must not contain </script"
assert "</script" not in cq_ll, "cq latlng json must not contain </script"
assert "</script" not in cc_ll, "cc latlng json must not contain </script"
assert "</script" not in sz_ll, "sz latlng json must not contain </script"
assert "</script" not in cd_ll, "cd latlng json must not contain </script"
assert "</script" not in qd_ll, "qd latlng json must not contain </script"
assert "</script" not in sjz_ll, "sjz latlng json must not contain </script"
assert "</script" not in tj_ll, "tj latlng json must not contain </script"
assert "</script" not in wx_ll, "wx latlng json must not contain </script"
assert "</script" not in ly_ll, "ly latlng json must not contain </script"
assert "</script" not in dg_ll, "dg latlng json must not contain </script"
assert "</script" not in ty_ll, "ty latlng json must not contain </script"
assert "</script" not in nt_ll, "nt latlng json must not contain </script"
assert "</script" not in lz_ll, "lz latlng json must not contain </script"
assert "</script" not in hhht_ll, "hhht latlng json must not contain </script"
assert "</script" not in tz_ll, "tz latlng json must not contain </script"
assert "</script" not in gz_ll, "gz latlng json must not contain </script"
assert "</script" not in nj_ll, "nj latlng json must not contain </script"
assert "</script" not in wh_ll, "wh latlng json must not contain </script"
assert "</script" not in hz_ll, "hz latlng json must not contain </script"
assert "</script" not in zz_ll, "zz latlng json must not contain </script"
html = sub_once(r'/\*__BJ_LATLNG__\*/\{\}', lambda _: bj_ll, html, "bj latlng json")
html = sub_once(r'/\*__SY_LATLNG__\*/\{\}', lambda _: sy_ll, html, "sy latlng json")
html = sub_once(r'/\*__SH_LATLNG__\*/\{\}', lambda _: sh_ll, html, "sh latlng json")
html = sub_once(r'/\*__HB_LATLNG__\*/\{\}', lambda _: hb_ll, html, "hb latlng json")
html = sub_once(r'/\*__DL_LATLNG__\*/\{\}', lambda _: dl_ll, html, "dl latlng json")
html = sub_once(r'/\*__JH_LATLNG__\*/\{\}', lambda _: jh_ll, html, "jh latlng json")
html = sub_once(r'/\*__CZ_LATLNG__\*/\{\}', lambda _: cz_ll, html, "cz latlng json")
html = sub_once(r'/\*__CQ_LATLNG__\*/\{\}', lambda _: cq_ll, html, "cq latlng json")
html = sub_once(r'/\*__CC_LATLNG__\*/\{\}', lambda _: cc_ll, html, "cc latlng json")
html = sub_once(r'/\*__SZ_LATLNG__\*/\{\}', lambda _: sz_ll, html, "sz latlng json")
html = sub_once(r'/\*__CD_LATLNG__\*/\{\}', lambda _: cd_ll, html, "cd latlng json")
html = sub_once(r'/\*__QD_LATLNG__\*/\{\}', lambda _: qd_ll, html, "qd latlng json")
html = sub_once(r'/\*__SJZ_LATLNG__\*/\{\}', lambda _: sjz_ll, html, "sjz latlng json")
html = sub_once(r'/\*__TJ_LATLNG__\*/\{\}', lambda _: tj_ll, html, "tj latlng json")
html = sub_once(r'/\*__WX_LATLNG__\*/\{\}', lambda _: wx_ll, html, "wx latlng json")
html = sub_once(r'/\*__LY_LATLNG__\*/\{\}', lambda _: ly_ll, html, "ly latlng json")
html = sub_once(r'/\*__DG_LATLNG__\*/\{\}', lambda _: dg_ll, html, "dg latlng json")
html = sub_once(r'/\*__TY_LATLNG__\*/\{\}', lambda _: ty_ll, html, "ty latlng json")
html = sub_once(r'/\*__NT_LATLNG__\*/\{\}', lambda _: nt_ll, html, "nt latlng json")
html = sub_once(r'/\*__LZ_LATLNG__\*/\{\}', lambda _: lz_ll, html, "lz latlng json")
html = sub_once(r'/\*__HHHT_LATLNG__\*/\{\}', lambda _: hhht_ll, html, "hhht latlng json")
html = sub_once(r'/\*__TZ_LATLNG__\*/\{\}', lambda _: tz_ll, html, "tz latlng json")
html = sub_once(r'/\*__HK_LATLNG__\*/\{\}', lambda _: hk_ll, html, "hk latlng json")
html = sub_once(r'/\*__XZ_LATLNG__\*/\{\}', lambda _: xz_ll, html, "xz latlng json")
html = sub_once(r'/\*__XM_LATLNG__\*/\{\}', lambda _: xm_ll, html, "xm latlng json")
html = sub_once(r'/\*__WUHU_LATLNG__\*/\{\}', lambda _: wuhu_ll, html, "wuhu latlng json")
html = sub_once(r'/\*__WZ_LATLNG__\*/\{\}', lambda _: wz_ll, html, "wz latlng json")
html = sub_once(r'/\*__WLMQ_LATLNG__\*/\{\}', lambda _: wlmq_ll, html, "wlmq latlng json")
html = sub_once(r'/\*__SX_LATLNG__\*/\{\}', lambda _: sx_ll, html, "sx latlng json")
html = sub_once(r'/\*__NB_LATLNG__\*/\{\}', lambda _: nb_ll, html, "nb latlng json")
html = sub_once(r'/\*__NN_LATLNG__\*/\{\}', lambda _: nn_ll, html, "nn latlng json")
html = sub_once(r'/\*__GY_LATLNG__\*/\{\}', lambda _: gy_ll, html, "gy latlng json")
html = sub_once(r'/\*__FS_LATLNG__\*/\{\}', lambda _: fs_ll, html, "fs latlng json")
html = sub_once(r'/\*__CHUZHOU_LATLNG__\*/\{\}', lambda _: chuzhou_ll, html, "chuzhou latlng json")
html = sub_once(r'/\*__MO_LATLNG__\*/\{\}', lambda _: mo_ll, html, "macau latlng json")
html = sub_once(r'/\*__GZ_LATLNG__\*/\{\}', lambda _: gz_ll, html, "gz latlng json")
html = sub_once(r'/\*__NJ_LATLNG__\*/\{\}', lambda _: nj_ll, html, "nj latlng json")
html = sub_once(r'/\*__WH_LATLNG__\*/\{\}', lambda _: wh_ll, html, "wh latlng json")
html = sub_once(r'/\*__HZ_LATLNG__\*/\{\}', lambda _: hz_ll, html, "hz latlng json")
html = sub_once(r'/\*__ZZ_LATLNG__\*/\{\}', lambda _: zz_ll, html, "zz latlng json")
html = sub_once(r'/\*__XA_LATLNG__\*/\{\}', lambda _: xa_ll, html, "xa latlng json")
html = sub_once(r'/\*__SU_LATLNG__\*/\{\}', lambda _: su_ll, html, "su latlng json")
html = sub_once(r'/\*__HF_LATLNG__\*/\{\}', lambda _: hf_ll, html, "hf latlng json")
html = sub_once(r'/\*__JN_LATLNG__\*/\{\}', lambda _: jn_ll, html, "jn latlng json")
html = sub_once(r'/\*__CS_LATLNG__\*/\{\}', lambda _: cs_ll, html, "cs latlng json")
html = sub_once(r'/\*__FZ_LATLNG__\*/\{\}', lambda _: fz_ll, html, "fz latlng json")
html = sub_once(r'/\*__KM_LATLNG__\*/\{\}', lambda _: km_ll, html, "km latlng json")
html = sub_once(r'/\*__NC_LATLNG__\*/\{\}', lambda _: nc_ll, html, "nc latlng json")

# S8. Unsupported-city operator logos are no longer inlined or shown;
# those rows use original text badges. Template keeps SOON_LOGOS = {}.

# T. inline the transit briefing seed (web/briefing.json): the 10 upcoming
# lines + the Dalian Line 4 delay. The page renders from this seed when
# offline; when online the app fetches the live file from GitHub and
# caches it in localStorage (see refreshBriefing in template.html).
briefing = (BASE / "briefing.json").read_text(encoding="utf-8")
assert "</script" not in briefing, "briefing json must not contain </script"
html = sub_once(r'/\*__BRIEFING_SEED__\*/\{\}', lambda _: briefing, html, "briefing seed json")

# T2. inline the trains seed (web/trains.json): the 12-city train list for
# the Settings train search. Same offline pattern as the briefing seed.
trains = (BASE / "trains.json").read_text(encoding="utf-8")
assert "</script" not in trains, "trains json must not contain </script"
html = sub_once(r'/\*__TRAINS_SEED__\*/\{\}', lambda _: trains, html, "trains seed json")

# T3. inline the passenger-flow seed (web/flow.json): the 29-city daily /
# annual / peak-day figures for the Settings 客流数据 page (26G141).
# Display fields only — sources/conflicts stay in the research package
# (~/workspace/passenger-flow/). Same offline pattern as the seeds above.
flow = (BASE / "flow.json").read_text(encoding="utf-8")
assert "</script" not in flow, "flow json must not contain </script"
html = sub_once(r'/\*__FLOW_SEED__\*/\{\}', lambda _: flow, html, "flow seed json")

# T4. inline station elevation types （地上站/高架站，
# web/station-elevation.json, OSM-derived by
# gen_station_elevation.py): the station detail tag reads this;
# the native side bundles the same file (build.sh). Missing
# station = unknown, no tag — never invented.
station_elevation = (BASE / "station-elevation.json").read_text(encoding="utf-8")
assert "</script" not in station_elevation, "station elevation json must not contain </script"
html = sub_once(r'/\*__STATION_ELEVATION__\*/\{\}', lambda _: station_elevation, html, "station elevation json")


# C81 IPA size pass. Two safe cuts, no artwork change:
# 1. Per-city splash posters (SY..WX pairs, ~4.0M base64 chars)
#    are unreferenced since the universal splash (26D100):
#    splashImg() only picks DEC26_PINK / IPAD* / DUO* / ST, with
#    BJ as the last-resort fallback. Blank those window vars in
#    the built page; every .b64 source stays in the repo and
#    template.html is untouched, so re-enabling is one revert.
#    build.sh likewise stops decoding the native loose copies.
# 2. Remaining inline data:image/...;base64 images move to
#    offline/img/<sha256-16>.<ext> (bundle: web/img/, referenced
#    from index.html as img/...) and identical bytes share one
#    file. The Beijing diagram SVG inside #svgData is excluded:
#    map export serialises that SVG, so its embedded rasters
#    must stay inline. Placeholder icons (/*__CDM_ICON__*/ etc.,
#    cities with no transit icon) and JS-built data URIs do not
#    match the pattern and stay as they are. The native shell
#    resolves the posted transit/pin icon img/ paths from the
#    bundle (decodeActionIcon), and build.sh copies + verifies
#    web/img against the references in index.html.
for _city in ("SY", "SH", "HB", "DL", "JH", "CZ", "CQ", "CC",
              "SZ", "CD", "QD", "SJZ", "TJ", "WX"):
    for _suffix in ("", "_DARK"):
        _name = _city + "_SPLASH" + _suffix
        html, _n = re.subn(
            r"window\." + _name +
            r" = (?:\"data:image/[^\"]*\"|'data:image/[^']*');",
            "window." + _name + " = '';", html)
        assert _n == 1, f"unreferenced splash not blanked once: {_name}"
import base64 as _b64mod
import hashlib as _hashlib
_img_dir = OUT / "img"
shutil.rmtree(_img_dir, ignore_errors=True)
_img_dir.mkdir(parents=True)
_svg_start = html.index('<script type="text/plain" id="svgData">')
_svg_end = html.index("</script>", _svg_start)
_img_files = {}
_img_ext = {"png": "png", "jpeg": "jpg", "jpg": "jpg",
            "gif": "gif", "webp": "webp", "svg+xml": "svg"}
def _externalise(m):
    raw = _b64mod.b64decode(m.group(2))
    # Extension from the bytes, not the declared mime: several
    # splash posters are JPEG bytes under a data:image/png label.
    if raw[:3] == b"\xff\xd8\xff":
        ext = "jpg"
    elif raw[:8] == b"\x89PNG\r\n\x1a\n":
        ext = "png"
    elif raw[:4] == b"GIF8":
        ext = "gif"
    elif raw[:4] == b"RIFF" and raw[8:12] == b"WEBP":
        ext = "webp"
    else:
        ext = _img_ext[m.group(1)]
    name = _hashlib.sha256(raw).hexdigest()[:16] + "." + ext
    _img_files.setdefault(name, raw)
    assert _img_files[name] == raw, f"img hash collision: {name}"
    return "img/" + name
_img_pat = re.compile(
    r"data:image/(png|jpeg|jpg|gif|webp|svg\+xml);base64,"
    r"([A-Za-z0-9+/=]{100,})")
_head, _n_head = _img_pat.subn(_externalise, html[:_svg_start])
_tail, _n_tail = _img_pat.subn(_externalise, html[_svg_end:])
html = _head + html[_svg_start:_svg_end] + _tail
for _name, _raw in _img_files.items():
    (_img_dir / _name).write_bytes(_raw)
_img_refs = re.findall(r"img/[0-9a-f]{16}\.(?:png|jpg|gif|webp|svg)", html)
assert len(_img_refs) == _n_head + _n_tail, "img ref count mismatch"
assert set(_img_refs) == {"img/" + n for n in _img_files}, \
    "img refs and files diverge"
print("C81 img externalise:", _n_head + _n_tail, "refs,",
      len(_img_files), "unique files,",
      sum(len(v) for v in _img_files.values()), "bytes")

# Guard (2026-12-12, user: 线路图/配线图/建设图都打不开): a
# backslash-escaped quote inside the Vue template markup
# ({{ t(\'tt.deferred\') }}) is invalid JS once Vue compiles
# the in-DOM template, so the whole web app failed to mount
# and every map tab was blank white with no loading/error
# state. Escaped quotes are never valid in template markup
# (only inside <script> strings) — fail the build instead
# of shipping a blank app again.
_tpl_start = html.index('<div id="app"')
_tpl_end = html.index('<script type="text/plain" id="svgData">')
assert "\\'" not in html[_tpl_start:_tpl_end], "escaped quote in Vue template markup (breaks Vue compile, blank app)"

out = OUT / "index.html"
out.write_text(html, encoding="utf-8")

for name in ["vue.global.prod.js", "hammer.min.js", "svg-pan-zoom.js", "MTR2.9.0.pdf", "THIRD-PARTY-LICENSES.txt"]:
    shutil.copy2(VENDOR / name, OUT / name)

print("wrote", out, out.stat().st_size, "bytes")
for p in sorted(OUT.iterdir()):
    if p.is_dir():
        print(" ", p.name + "/", len(list(p.iterdir())), "files")
    else:
        print(" ", p.name, p.stat().st_size)
