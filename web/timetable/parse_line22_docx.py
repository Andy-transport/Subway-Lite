#!/usr/bin/env python3
"""Parse 北京地铁22号线全线各站站台分时段列车时刻表-v3.docx (推算版)
into structured JSON: per station/direction/day-type minute lists,
with 小交路 (blue bold in source) minutes flagged.
Usage: parse_line22_docx.py <docx> <out.json>
"""
import json, re, sys, zipfile
import xml.etree.ElementTree as ET

NS = {"w": "http://schemas.openxmlformats.org/wordprocessingml/2006/main"}
W = "{%s}" % NS["w"]

def cell_runs(cell):
    """[(text, bold, color)] for runs in a table cell."""
    out = []
    for r in cell.iter(W + "r"):
        t = "".join(x.text or "" for x in r.iter(W + "t"))
        if not t:
            continue
        rpr = r.find(W + "rPr")
        bold = rpr is not None and rpr.find(W + "b") is not None
        color = None
        if rpr is not None:
            c = rpr.find(W + "color")
            if c is not None:
                color = c.get(W + "val")
        out.append((t, bold, color))
    return out

def main():
    docx, out_path = sys.argv[1], sys.argv[2]
    with zipfile.ZipFile(docx) as z:
        root = ET.fromstring(z.read("word/document.xml"))
    tables = []
    for tbl in root.iter(W + "tbl"):
        rows = []
        for tr in tbl.findall(W + "tr"):
            rows.append([cell_runs(tc) for tc in tr.findall(W + "tc")])
        tables.append(rows)

    sections = []
    cur = None
    for rows in tables:
        flat = " ".join(t for row in rows for cell in row for t, _, _ in cell)
        if "站列车时刻表" in flat:
            m = re.search(r"(\S+?)站列车时刻表\s*｜\s*开往\s*([^｜]+?)方向\s*｜\s*(工作日|双休日)", flat)
            if not m:
                raise SystemExit(f"unparsed header: {flat[:200]}")
            cur = {"station": m.group(1), "dirText": m.group(2).strip(),
                   "day": "weekday" if m.group(3) == "工作日" else "weekend",
                   "header": flat, "minutes": [], "short": []}
            fm = re.search(r"首班车：(\d{2}:\d{2})", flat)
            lm = re.search(r"全程末班：(\d{2}:\d{2})", flat)
            sm = re.search(r"小交路（潞源东区间）末班：(\d{2}:\d{2})", flat)
            cur["first"] = fm.group(1) if fm else None
            cur["last"] = lm.group(1) if lm else None
            cur["shortLast"] = sm.group(1) if sm else None
            sections.append(cur)
            continue
        # hour table: rows whose first cell is a bare hour number
        hour_rows = [r for r in rows if r and re.fullmatch(r"\d{1,2}",
                     "".join(t for t, _, _ in r[0]).strip())]
        if not hour_rows:
            continue
        if cur is None:
            raise SystemExit("hour table before any header")
        for row in hour_rows:
            hour = int("".join(t for t, _, _ in row[0]).strip())
            for cell in row[1:]:
                for text, bold, color in cell:
                    for tok in re.findall(r"\d{2}", text):
                        minute = hour * 60 + int(tok)
                        cur["minutes"].append(minute)
                        # 小交路 minutes are blue bold (1D4ED8);
                        # ordinary minutes are 1A1A1A, also bold.
                        if color == "1D4ED8":
                            cur["short"].append(minute)
    for s in sections:
        s["minutes"] = sorted(set(s["minutes"]))
        s["short"] = sorted(set(s["short"]) & set(s["minutes"]))
    json.dump(sections, open(out_path, "w"), ensure_ascii=False, indent=1)
    print(f"{len(sections)} sections")
    for s in sections:
        print(s["station"], s["dirText"], s["day"], s["first"], s["last"],
              s["shortLast"], len(s["minutes"]), "short", len(s["short"]),
              "grid", s["minutes"][0], s["minutes"][-1])

if __name__ == "__main__":
    main()
