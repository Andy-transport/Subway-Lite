#!/usr/bin/env python3
"""Generate web/beijing/stations-plan.json from the RMP construction-map
source (user file RMP_1797072892226.json, re-sent 2026-12-12): every
named station on the 建设图 with plan-space x/y and the lines serving
it, for plan-mode-only
search (22号线 / 京雄快线 included). Pinyin/initials/English come from
the operating stations.json where the station exists there; plan-only
stations use the hand table below (standard pinyin, no invented
English beyond the RMP drawing's own second name)."""
import json, os, sys

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
SRC = os.path.expanduser('~/workspace/user/files/RMP_1797072892226.json')

CODE_LINE = {
    'bj1': '1号线', 'bj2': '2号线', 'bj3': '3号线', 'bj4': '4号线',
    'bj5': '5号线', 'bj6': '6号线', 'bj7': '7号线', 'bj8': '8号线',
    'bj9': '9号线', 'bj10': '10号线', 'bj11': '11号线', 'bj12': '12号线',
    'bj13': '13号线', 'bj14': '14号线', 'bj15': '15号线', 'bj16': '16号线',
    'bj17': '17号线', 'bj18': '18号线', 'bj19': '19号线',
    'bj24yz': '亦庄线', 'bj25fs': '房山线', 'bj26s1': 'S1线',
    'bj27cp': '昌平线', 'bj34sj': '首都机场线', 'bj35dj': '大兴机场线',
    'btt1': '亦庄T1线', 'btxj': '西郊线',
}
# Plan-only stations: (pinyin, initials)
PY = {
    '九号村': ('jiuhaocun', 'jhc'), '台湖西': ('taihuxi', 'thx'),
    '国农港': ('guononggang', 'gng'), '大学': ('daxue', 'dx'),
    '定福庄': ('dingfuzhuang', 'dfz'), '平谷': ('pinggu', 'pg'),
    '慈云寺': ('ciyunsi', 'cys'), '昝岗': ('zangang', 'zg'),
    '永清临空': ('yongqinglinkong', 'yqlk'), '永顺': ('yongshun', 'ys'),
    '潞源': ('luyuan', 'ly'), '潞源东': ('luyuandong', 'lyd'),
    '潮白大街': ('chaobaidajie', 'cbdj'), '燕郊': ('yanjiao', 'yj'),
    '甘露园': ('ganluyuan', 'gly'), '神威大街': ('shenweidajie', 'swdj'),
    '红庙': ('hongmiao', 'hm'), '老观里': ('laoguanli', 'lgl'),
    '芙蓉西路': ('furongxilu', 'frxl'), '运河商务区': ('yunheshangwuqu', 'yhswq'),
    '金融岛': ('jinrongdao', 'jrd'), '陶然桥': ('taoranqiao', 'trq'),
    '雄安': ('xiongan', 'xa'), '雄安城际': ('xionganchengji', 'xacj'),
    '雄州': ('xiongzhou', 'xz'), '霸州开发区': ('bazhoukaifaqu', 'bzkfq'),
    '马坊物流港': ('mafangwuliugang', 'mfwlg'), '马昌营': ('machangying', 'mcy'),
    '高楼': ('gaolou', 'gl'), '齐心庄': ('qixinzhuang', 'qxz'),
    '八角游乐园': ('bajiaoyouleyuan', 'bjlyy'),
}
LINE22 = ['红庙', '慈云寺', '甘露园', '定福庄', '管庄', '永顺', '运河商务区',
          '芙蓉西路', '北运河东', '潞源', '潞源东', '燕郊', '神威大街',
          '潮白大街', '高楼', '齐心庄', '马坊物流港', '马昌营', '国农港', '平谷']
JINGXIONG = ['草桥', '大兴新城', '大兴机场', '永清临空', '霸州开发区',
             '雄安', '雄州', '大学', '金融岛', '雄安城际']
# 昝岗 is the branch （支线） station off 雄安站 (depot access
# line), not a main-line stop (user 2026-12-12).
JINGXIONG_BRANCH = ['昝岗']

def main():
    rmp = json.load(open(SRC))
    nodes = {n['key']: n for n in rmp['graph']['nodes']}
    def info(k):
        a = nodes[k]['attributes']
        for v in a.values():
            if isinstance(v, dict) and 'names' in v:
                return v['names']
        return None
    stations = {}
    for k, n in nodes.items():
        names = info(k)
        if not names or not names[0].strip():
            continue
        name = names[0].strip()
        if name in CODE_LINE.values() or name in ('八通线', '大兴线', '京雄快线', '燕房线'):
            continue  # legend labels, not stations
        a = n['attributes']
        if name not in stations:
            stations[name] = {'n': name, 'x': a['x'], 'y': a['y'],
                              'en': names[1] if len(names) > 1 else '',
                              'lines': []}
    adj = {}
    for e in rmp['graph']['edges']:
        s, t = info(e['source']), info(e['target'])
        if not s or not t:
            continue
        sn, tn = s[0].strip(), t[0].strip()
        line = None
        for v in e['attributes'].values():
            if isinstance(v, dict) and 'color' in v:
                code, hexcol = v['color'][1], v['color'][2].lower()
                if code == 'other' and hexcol == '#f5c1ca':
                    line = '22号线'
                elif code == 'other':
                    line = '亦庄线'
                elif code == 'sh1':
                    line = None
                else:
                    line = CODE_LINE.get(code)
        if not line:
            continue
        # 京雄快线 shares the 大兴机场线 colour in the drawing;
        # edges beyond 大兴机场 belong to 京雄快线.
        if line == '大兴机场线' and (sn in JINGXIONG[3:] or tn in JINGXIONG[3:]):
            line = '京雄快线'
        if sn in JINGXIONG_BRANCH or tn in JINGXIONG_BRANCH:
            line = '京雄快线支线'
        for nm in (sn, tn):
            if nm in stations and line not in stations[nm]['lines']:
                stations[nm]['lines'].append(line)
        adj.setdefault(sn, []).append((tn, line))
        adj.setdefault(tn, []).append((sn, line))
    # 大兴机场 is the 大兴机场线/京雄快线 interchange.
    if '京雄快线' not in stations['大兴机场']['lines']:
        stations['大兴机场']['lines'].append('京雄快线')
    # Branch junction: 雄安 carries the branch badge too, and
    # 昝岗 belongs to the branch even if the drawing's branch
    # edge colour was not classified above.
    if '京雄快线支线' not in stations['雄安']['lines']:
        stations['雄安']['lines'].append('京雄快线支线')
    if '京雄快线支线' not in stations['昝岗']['lines']:
        stations['昝岗']['lines'] = ['京雄快线支线']
    # Insertions into existing operating lines: plan stations the
    # drawing puts on an operating line but which are not in that
    # line's operating station list (e.g. 红庙 on 14号线 between
    # 金台路 and 大望路, 陶然桥, 八角游乐园, 运河商务区 on 6号线).
    # Emit ins=[[line, neighbour, ...], ...] from the drawing's own
    # adjacency so plan mode can badge/route the transfer. The RMP
    # source uses one code for 房山线/燕房线, so 燕房线 stations
    # reported as 房山线 are not insertions.
    routes = json.load(open(os.path.join(ROOT, 'web/routes.json')))['lines']
    by_name = {v['name']: v for v in routes.values()}
    yanfang = set(by_name.get('燕房线', {}).get('stations', []))
    for name, st in stations.items():
        ins = []
        for line in st['lines']:
            ln = by_name.get(line)
            if not ln or name in ln['stations']:
                continue
            if line == '房山线' and name in yanfang:
                continue
            nb = []
            for n, l in adj.get(name, []):
                if l == line and n in stations and n not in nb:
                    nb.append(n)
            if nb:
                ins.append([line] + nb)
        if ins:
            st['ins'] = ins
    # C70: 17号线广渠门外 (user 2026-12-24) — source
    # drawing does not connect it; hand override.
    if '广渠门外' in stations:
        g = stations['广渠门外']
        if '17号线' not in g['lines']:
            g['lines'].append('17号线')
        g['ins'] = [['17号线', '永安里', '潘家园西']]
    # 龙泽西/西二旗: the re-sent drawing (2026-12-12) removed the
    # dotted future-split edges （龙泽西-龙泽 on bj13, 西二旗-龙泽西
    # on bj18) and rerouted 13号线 龙泽-上地, so no correction is
    # needed here any more: 龙泽西 is 18号线 only, 西二旗 is
    # 13号线/昌平线, exactly as drawn.
    # C83 (user photo 2026-12-26, Line 22 station-name
    # translations checked station by station): the RMP
    # source misspells 国农港 'Agricultral' and drops the
    # space in 北运河东 'Beiyunhe Dong(E)'. Lock the
    # corrected English names so regeneration keeps them.
    EN_FIX = {'国农港': 'Agricultural Innovation Hub',
              '北运河东': 'Beiyunhe Dong (E)'}
    for nm, en in EN_FIX.items():
        if nm in stations:
            stations[nm]['en'] = en
    existing = {s['n']: s for s in json.load(open(os.path.join(ROOT, 'web/stations.json')))}
    out = []
    for name in sorted(stations):
        st = stations[name]
        ex = existing.get(name)
        if ex:
            st['py'], st['ini'] = ex.get('py', ''), ex.get('ini', '')
            if not st['en']:
                st['en'] = ex.get('en', '')
        elif name in PY:
            st['py'], st['ini'] = PY[name]
        else:
            print('no pinyin for', name, file=sys.stderr)
            st['py'] = st['ini'] = ''
        out.append(st)
    dst = os.path.join(ROOT, 'web/beijing/stations-plan.json')
    os.makedirs(os.path.dirname(dst), exist_ok=True)
    json.dump(out, open(dst, 'w'), ensure_ascii=False, separators=(',', ':'))
    print(len(out), 'plan stations ->', dst)

if __name__ == '__main__':
    main()
