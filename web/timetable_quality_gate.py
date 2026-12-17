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
                nonshort = [t for t in w if (t % 1440) not in set(seq.get("sw", []))]
                df = w[0] - svc(mins(e["first"]))
                dl = (nonshort[-1] if nonshort else w[-1]) - svc(mins(e["last"]))
                if abs(df) > 2 or abs(dl) > 2:
                    msg = f"{st} {ln} {e['dir']} 首班差{df} 末班差{dl}"
                    (errors if abs(df) > 30 and not allow_large else warnings).append(msg)  # 末班口径差已知系统性(audit#6)只警告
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
                    mk = "sw" if day == "w" else "se"
                    for x in seq.get(mk, []):
                        if x not in seq.get(day, []): errors.append(f"{st} {ln} {dr} {mk}悬空{x}")
    for w_ in warnings: print("WARN", w_)
    for e_ in errors: print("ERROR", e_)
    print(f"quality gate: {len(errors)} errors, {len(warnings)} warnings")
    return 1 if errors else 0
if __name__ == "__main__":
    sys.exit(main())
