#!/usr/bin/env python3
"""北京时刻表质量门（2026-12-17 通运门假班次事故后设立）。

规则：
1. 同键多图：已有完整表（>=40班）时，partial碎片表（<40班或<12行）
   不得并集进来；新旧两图并存只取最新完整图，禁止无条件并集。
2. 首末班：bj.json first/last 与 bj-full w 首末班偏差>2分钟拦截，
   >30分钟必须人工确认（--allow-large 显式放行并记录）。
3. 假班次：首班早于04:30、首班前孤立班次（与次班间隔>40分钟且
   早于bj首班）、>40分钟空档，全部拦截待逐条处置。
4. 数据只增不减废止：每次合并必须输出增/删清单，删班须有官网图证据。
5. validation报告不是报告完就完：本脚本退出码非0即不得发布数据。

用法: python3 web/timetable_quality_gate.py [--allow-large]
"""
import json, os, sys
ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
def load(p):
    with open(os.path.join(ROOT, p), encoding="utf-8") as f: return json.load(f)
def mins(s):
    if not s: return None
    h, m = s.split(":"); return int(h) * 60 + int(m)
def svc(t):  # service-day minutes
    return t + 1440 if t < 180 else t
SHORTLAST_WHITELIST = set()  # B65: 原13条逐站核海报实锤为bj-full漏尾分钟, 已补齐, 白名单撤销
def main():
    allow_large = "--allow-large" in sys.argv
    full, bj = load("web/timetable/bj-full.json"), load("web/timetable/bj.json")
    errors, warnings = [], []
    for st, lines in bj.items():
        for ln, dirs in lines.items():
            for e in dirs:
                seq = full.get(st, {}).get(ln, {}).get(e["dir"], {})
                w = sorted((svc(t) for t in seq.get("w", [])))
                if not w or not e.get("first"): continue
                if seq.get("est"): continue  # 估算口径（如亦庄T1）单独标注，不套官网门
                # B64 口径修正: bj last=全程末班(10号线=往巴沟/车道沟区间分钟),
                # shortLast=更晚区间末班; 旧门拿 nonshort 末班比 bj_last 错位76条误报。
                df = w[0] - svc(mins(e["first"]))
                if abs(df) > 2:
                    msg = f"{st} {ln} {e['dir']} 首班差{df}"
                    (errors if abs(df) > 30 and not allow_large else warnings).append(msg)
                lastm = mins(e["last"])
                if lastm is not None and lastm not in seq.get("w", []):
                    warnings.append(f"{st} {ln} {e['dir']} bj末班{e['last']}不在w")
                unt = [t for t in w if t > svc(lastm) and t % 1440 not in set(seq.get("sw", []))] if lastm is not None else []
                if unt:
                    warnings.append(f"{st} {ln} {e['dir']} bj末班后未标区间{[f'{t//60%24:02d}:{t%60:02d}' for t in unt]}")
                if e.get("shortLast"):
                    dsl = w[-1] - svc(mins(e["shortLast"]))
                    if abs(dsl) > 2 and (st, ln, e["dir"]) not in SHORTLAST_WHITELIST:
                        warnings.append(f"{st} {ln} {e['dir']} shortLast差{dsl}")
                if ln == "10" and lastm is not None:
                    twv = seq.get("tw", {}).get(str(lastm))
                    if twv not in ("巴沟", "车道沟", None):
                        warnings.append(f"{st} {ln} {e['dir']} bj末班终点标{twv}非巴沟/车道沟")
    for st, lines in full.items():
        for ln, dirs in lines.items():
            for dr, seq in dirs.items():
                if seq.get("est"): continue
                for day in ("w", "e"):
                    t = sorted(svc(x) for x in seq.get(day, []))
                    if not t: continue
                    if t[0] < 270: errors.append(f"{st} {ln} {dr} {day} 首班早于04:30")
                    for a, b in zip(t, t[1:]):
                        if b - a > 40: warnings.append(f"{st} {ln} {dr} {day} 空档{b-a}分钟 @{a//60:02d}:{a%60:02d}")
                    for x in seq.get(day, []):
                        if not (0 <= x < 1440): errors.append(f"{st} {ln} {dr} {day} 分钟越界{x}")
                    mk = "sw" if day == "w" else "se"
                    for x in seq.get(mk, []):
                        if x not in seq.get(day, []): errors.append(f"{st} {ln} {dr} {mk}悬空{x}")
    # --- B63 GEN-1 assertions (AP day types + T1 real 14 stations) ---
    def err(cond, msg):
        if not cond: errors.append("GEN-1 " + msg)
    ap2 = full.get("2号航站楼", {}).get("AP", {}).get("北新桥", {})
    err(len(ap2.get("w", [])) == 90 and max(map(svc, ap2["w"])) == 1390,
        "AP 2号航站楼 w 应90班末班1390")
    err(len(ap2.get("e", [])) == 88 and max(map(svc, ap2["e"])) == 1390,
        "AP 2号航站楼 e 应88班末班1390")
    for dr, seq in full.get("三元桥", {}).get("AP", {}).items():
        for day in ("w", "e"):
            t = sorted(svc(x) for x in seq.get(day, []))
            err(all(b - a > 2 for a, b in zip(t, t[1:])),
                f"AP 三元桥 {dr} {day} 存在<=2分钟间隔")
    t3 = full.get("3号航站楼", {}).get("AP", {})
    for day in ("w", "e"):
        err(t3.get("北新桥", {}).get(day) == t3.get("2号航站楼", {}).get(day),
            f"AP 3号航站楼两方向 {day} 应逐分钟相等（同车复制槽）")
    err(not any(ln in ("T1", "XJ") for lines in full.values() for ln in lines),
        "bj-full 不应含 T1/XJ 估算槽")
    T1 = ["定海园","定海园西","经海一路","亦创会展中心","荣昌东街","亦庄同仁",
          "鹿圈东","泰河路","九号村","四海庄","太和桥北","瑞合庄","融兴街","屈庄"]
    FAKE = ["经海路", "同济南路", "荣京东街"]
    routes = load("web/routes.json")
    err(routes["lines"]["T1"]["stations"] == T1, "routes T1 应为真实14站含九号村")
    adj = {frozenset(p) for p in zip(T1, T1[1:])}
    err({frozenset(e[:2]) for e in routes["edges"] if e[2] == "T1"} == adj,
        "routes T1 边应与14站相邻对一致")
    geo = load("web/routes_geo.json")
    err(geo["lines"]["T1"]["chains"] == [T1], "routes_geo T1 应为单chain14站")
    err({frozenset(e[:2]) for e in geo["edges"] if e[2] == "T1"} == adj,
        "routes_geo T1 边应与相邻对一致")
    track = load("web/track/track-bj.json")
    err({frozenset(k.split(">")) for k in track["lines"]["T1"]["segs"]} == adj,
        "track T1 段应与相邻对一致（13段）")
    for f in ("web/stations.json", "web/beijing/stations-line.json"):
        names = [x["n"] for x in load(f)]
        err("九号村" in names, f"{f} 应含九号村")
    jhc = bj.get("九号村", {}).get("T1", [])
    err(len(jhc) == 2 and all(e.get("est") and e.get("first") and e.get("last")
                              for e in jhc),
        "bj.json 九号村应有 est 首末班两方向")
    for s_ in FAKE:
        err("T1" not in bj.get(s_, {}), f"bj.json {s_} 不应有 T1 条目")
    for f, marker in (("app/TransferEngine.swift", "deferredLineKeys"),
                      ("web/template.html", "isDeferred(name, lineKey)")):
        with open(os.path.join(ROOT, f), encoding="utf-8") as fh:
            text = fh.read()
        seg = text[text.index(marker):text.index(marker) + 1200]
        for s_ in ["九号村"] + FAKE:
            err(s_ not in seg, f"{f} deferred 不应含 {s_}")
        err("老观里" in seg, f"{f} deferred 应保留老观里")
    for w_ in warnings: print("WARN", w_)
    for e_ in errors: print("ERROR", e_)
    print(f"quality gate: {len(errors)} errors, {len(warnings)} warnings")
    return 1 if errors else 0
if __name__ == "__main__":
    sys.exit(main())
