#!/usr/bin/env python3
"""Build Qingdao stations.json + routes.json for the Subway tools app.

Sources:
  - rmp-gallery-qingdao.json : RMP Gallery project JSON for Qingdao
    (https://raw.githubusercontent.com/railmapgen/rmp-gallery/main/public/resources/real_world/qingdao.json,
     gallery metadata public/resources/metadata/qingdao.json, RMP version 79)
    Station x,y are the RMP node coordinates verbatim -- same convention as
    Shenzhen/Chengdu.
  - Official operating station lists (zh-Wikipedia station template, crawled
    2026-10-05; counts cross-checked against Amap live network data and the
    Qingdao Metro opening-day figures of 2026-09-22: 8 lines, 176 unique
    stations, 17 interchanges, 365 km).

Operating network encoded here (203 line-stations, 183 unique):
  1: 41, 2: 33, 3: 22, 4: 25, 6: 21, 8: 17, 11: 21, 13: 23.
  203 - 20 interchange extras (18 interchange stations; Qingdao North and
  May 4th Square are 3-line) = 183 unique. Matches the official figures
  after Line 2 phase 2 (Licun Park - Shibo Yuan, 8.9 km, 8 stations of
  which Shibo Yuan already existed on the Oceantec Valley Line) opened
  2026-12-26 08:00 (374 km network). The 7 new stations are not in the
  RMP source yet: their schematic x/y in MANUAL_XY were hand-placed
  between Licun Park and Shibo Yuan in the RMP coordinate system, and
  their English names (EN_MANUAL, from the en-Wikipedia Line 2 table)
  are not official-verified. Existing stations' en is preserved from
  the current stations.json when present.

Special cases (all verified, see NOTES.md):
  - The two RMP legend nodes (普通车站 / 换乘车站) are not stations; excluded.
  - 东南山 (Line 8 south section, between 青岛北站 and 闫家山) is built but
    NOT open (trains pass through; it is absent from the RMP map, from the
    2026-09-22 opening station list and from Amap's live data). It is NOT in
    the RMP data and NOT in the lists below.
  - 李村 has NO qd3-coloured edge in the RMP graph (its dot only carries qd2
    edges), although Line 3 serves it between 万年泉路 and 君峰路 (official
    station list). It is inserted into the Line 3 chain at that position.
  - RMP names use half-width parentheses and one embedded newline
    (四川路\n(轮渡)); official names use full-width parentheses. Names are
    normalised to the official full-width forms.
  - 兴国路-东郭庄 on Line 1 is Line 7 phase 1, operated as part of Line 1.

Pinyin: pypinyin with per-name fixes for 泊 (reads bo, not po, in Qingdao
place names -- verified against official English names Boli / Shuibo /
Haiboqiao): 泊里, 水泊, 海泊桥, 海泊河公园, 薛家泊子.

Outputs (same shape as Shenzhen/Chengdu):
  - stations.json : [{"n","py","ini","x","y"}] sorted by py
  - routes.json   : {"lines": {key: {"color","name","stations"}},
                     "edges": [[A,B,key],...]} edges in line order

Run: python3 build_qd.py   (needs pypinyin)
"""
import json, pathlib, re
from collections import defaultdict, deque
from pypinyin import lazy_pinyin

BASE = pathlib.Path(__file__).resolve().parent
RMP = json.load(open(BASE / 'rmp-gallery-qingdao.json', encoding='utf-8'))

CHAR_FIX = {
    '泊里': {0: 'bo'}, '水泊': {1: 'bo'}, '海泊桥': {1: 'bo'},
    '海泊河公园': {1: 'bo'}, '薛家泊子': {2: 'bo'},
    # Line 2 phase 2: pypinyin defaults fu/zhang, official en Fo'erya/Changjian
    '佛耳崖': {0: 'fo'}, '长涧': {0: 'chang'},
}

def py_ini(name):
    parts = lazy_pinyin(name)
    for idx, syl in CHAR_FIX.get(name, {}).items():
        parts[idx] = syl
    return ''.join(parts), ''.join(p[0] for p in parts)

# ------------------------------------------------------------- official data
# (line key, display name, colour hex no '#', stations in official order)
LINES = [
    ('1', '1号线', 'F7B000', [
        '王家港', '石油大学', '太行山路', '井冈山路', '丁家河', '薛家岛',
        '天目山路', '安子', '新港山路', '南北屯', '山里', '凤凰岛', '团岛',
        '西镇', '青岛站', '中山路', '观象山（市立医院）', '广饶路', '台东',
        '海泊桥（海慈医疗）', '小村庄', '北岭', '水清沟', '中心医院',
        '胜利桥（纺织谷）', '安顺路', '青岛北站', '沧安路', '永年路',
        '兴国路', '南岭', '遵义路', '瑞金路', '仙家寨（汽车北站）', '流亭',
        '凤岗路', '小寨子', '正阳中路', '农业大学', '沟岔', '东郭庄']),
    ('2', '2号线', 'C32A05', [
        '四川路（轮渡）', '小港', '国际邮轮港', '泰山路', '利津路', '台东',
        '海信桥', '芝泉路', '五四广场', '浮山所', '青岛中央法务区（燕儿岛路）',
        '高雄路', '麦岛', '海游路', '海川路', '海安路', '石老人浴场',
        '苗岭路', '同安路', '辽阳东路', '东韩', '华楼山路', '枣山路',
        '李村', '李村公园', '下王埠（外贸学院）', '佛耳崖', '长涧', '上臧',
        '李家上流（八医东院区）', '南王家上流', '毕家上流（世博园南门）',
        '世博园']),
    ('3', '3号线', '006DBB', [
        '青岛站', '人民会堂', '汇泉广场', '中山公园', '太平角公园',
        '延安三路', '五四广场', '江西路', '宁夏路', '敦化路', '错埠岭',
        '清江路', '双山', '长沙路', '地铁大厦', '海尔路', '万年泉路',
        '李村', '君峰路', '振华路', '永平路', '青岛北站']),
    ('4', '4号线', '00763C', [
        '人民会堂', '信号山（青大附院）', '观象山（市立医院）', '泰山路',
        '昌乐路', '海泊河公园', '海泊桥（海慈医疗）', '西吴家村', '错埠岭',
        '福辽立交桥', '洪山坡（妇儿医院）', '劲松三路', '埠西', '大埠东',
        '辽阳东路', '董家下庄', '雄安路', '张村', '彭家庄', '南宅科',
        '小崂山', '沙子口', '段家埠', '登瀛', '大河东']),
    ('6', '6号线', '6CA3D8', [
        '灵山湾', '辛屯', '华山', '星海滩路', '赵家庙（影视产业园）',
        '毛家山（黄海学院）', '西门外', '北门外', '王家港', '九顶山',
        '钱塘江路（青职学院）', '扒山（滨海学院）', '青大附院西海岸院区',
        '港头', '薛家泊子', '马家楼', '抓马山', '青岛九中（幸福小镇）',
        '河洛埠（中德生态园）', '山王河（福莱社区）', '横云山路']),
    ('8', '8号线', 'E74893', [
        '胶州北站', '胶东机场', '胶东', '大涧', '红岛火车站', '健康中心',
        '健身中心（红岛会展）', '观涛', '红岛科技馆（方特）', '大洋',
        '青岛北站', '闫家山', '小水清沟', '大山', '西吴家村', '澳柯玛桥',
        '五四广场']),
    ('11', '蓝谷快线', '304299', [
        '苗岭路', '会展中心', '青岛二中', '青岛科大', '张村', '枯桃',
        '海洋大学', '世博园', '北宅', '北九水', '庙石', '浦里', '鳌山卫',
        '山东大学', '蓝色硅谷', '水泊', '博览中心', '温泉东', '皋虞',
        '臧村', '钱谷山']),
    ('13', '西海岸快线', '009C86', [
        '嘉陵江西路', '香江路', '井冈山路', '积米崖', '灵山卫', '学院路',
        '朝阳山', '辛屯', '两河', '隐珠', '凤凰山路', '双珠路', '世纪大道',
        '盛海路（世博城）', '大珠山', '张家楼', '古镇口', '龙湾', '琅琊',
        '贡口湾', '董家口港', '泊里', '董家口火车站']),
]
LEGEND = {'普通车站', '换乘车站'}

# Line 2 phase 2 (opened 2026-12-26): not in RMP source yet.
MANUAL_XY = {
    '下王埠（外贸学院）': (1503.0, 610.0), '佛耳崖': (1529.0, 606.0),
    '长涧': (1555.0, 602.0), '上臧': (1580.0, 598.0),
    '李家上流（八医东院区）': (1605.0, 594.0), '南王家上流': (1630.0, 588.0),
    '毕家上流（世博园南门）': (1655.0, 581.0),
}
EN_MANUAL = {
    '下王埠（外贸学院）': 'Xiawangbu (Shandong Foreign Trade Vocational College)',
    '佛耳崖': 'Fo’erya', '长涧': 'Changjian', '上臧': 'Shangzang',
    '李家上流（八医东院区）': 'Lijiashangliu (East Campus of Qingdao Eighth People’s Hospital)',
    '南王家上流': 'Nanwangjiashangliu',
    # suffix （世博园南门） English not found; main name only, do not invent
    '毕家上流（世博园南门）': 'Bijiashangliu',
}

def clean_name(s):
    s = re.sub(r'[\s\u3000\xa0]+', '', s or '')
    return s.replace('(', '（').replace(')', '）')

# ---------------------------------------------------------------- RMP graph
nodes = {n['key']: n for n in RMP['graph']['nodes']}
edges = RMP['graph']['edges']

def stn_name(n):
    a = n.get('attributes', {})
    if a.get('type') == 'qingdao-metro-basic':
        return clean_name(a['qingdao-metro-basic']['names'][0])
    return None

stn_nodes = {}   # node key -> official-style name
for k, n in nodes.items():
    nm = stn_name(n)
    if nm is not None and nm not in LEGEND:
        stn_nodes[k] = nm
name_to_key = {}
for k, nm in stn_nodes.items():
    assert nm not in name_to_key, f'duplicate station node name {nm}'
    name_to_key[nm] = k

def edge_line(e):
    sc = e['attributes'].get('single-color', {}).get('color')
    if sc and re.fullmatch(r'qd\d+', sc[1]):
        return sc[1][2:]
    return None

# per-line adjacency over ALL nodes (tracks pass through virtual waypoints)
line_adj = defaultdict(lambda: defaultdict(set))
for e in edges:
    lid = edge_line(e)
    if lid:
        line_adj[lid][e['source']].add(e['target'])
        line_adj[lid][e['target']].add(e['source'])

def station_neighbours(lid, start_key):
    """Stations reachable from start_key along lid edges without passing
    through another station."""
    adj = line_adj[lid]
    seen = {start_key}
    out = set()
    dq = deque([start_key])
    while dq:
        cur = dq.popleft()
        for nb in adj[cur]:
            if nb in seen:
                continue
            seen.add(nb)
            if nb in stn_nodes:
                out.add(nb)
            else:
                dq.append(nb)
    return out

def walk_line(lid, official):
    """Order the line's stations by walking the RMP station-level graph;
    assert the result matches the official list (or its reverse)."""
    # 李村 has no qd3 edge in the RMP graph: walk Line 3 without it and
    # insert it afterwards at its official position.
    # Line 2 phase-2 stations are absent from RMP: walk the RMP part and
    # append the manual tail (incl. 世博园, which is an RMP node but has
    # no qd2 edge) in official order.
    if lid == '2':
        tail = official[official.index('下王埠（外贸学院）'):]
        walked = walk_line_rmp(lid, official[:len(official) - len(tail)])
        return walked + tail
    return walk_line_rmp(lid, official)

def walk_line_rmp(lid, official):
    skip = {'李村'} if lid == '3' else set()
    keys = [name_to_key[nm] for nm in official
            if nm in name_to_key and nm not in skip]
    graph = {k: station_neighbours(lid, k) for k in keys}
    deg1 = [k for k, ns in graph.items() if len(ns) == 1]
    assert len(deg1) == 2, f'line {lid}: expected 2 termini, got {len(deg1)}'
    order, prev, cur = [], None, deg1[0]
    while True:
        order.append(stn_nodes[cur])
        nxt = [x for x in graph[cur] if x != prev]
        if not nxt:
            break
        prev, cur = cur, nxt[0]
    assert len(order) == len(keys), f'line {lid}: walked {len(order)} of {len(keys)}'
    if order == official:
        return order
    if order == official[::-1]:
        return official
    # special case: 李村 has no qd3 edge -- the walk skips it
    if lid == '3' and '李村' not in order:
        i = order.index('万年泉路')
        assert order[i + 1] == '君峰路', 'line 3: 李村 insertion point moved'
        order = order[:i + 1] + ['李村'] + order[i + 1:]
        if order == official:
            return order
        if order == official[::-1]:
            return official
    raise AssertionError(f'line {lid}: walked order != official order\nwalked: {order}\nofficial: {official}')

# ------------------------------------------------------------------- build
lines_out = {}
edges_out = []
all_names = []
for key, disp, color, official in LINES:
    walked = walk_line(key, official)
    lines_out[key] = {'color': color, 'name': disp, 'stations': walked}
    all_names += walked
    for a, b in zip(walked, walked[1:]):
        edges_out.append([a, b, key])
    print(f'line {key}: {len(walked)} stations OK')

uniq = sorted(set(all_names))
print(f'line-stations: {len(all_names)}, unique: {len(uniq)}, edges: {len(edges_out)}')
assert len(uniq) == 183, f'unique station count {len(uniq)} != 183'
assert len(all_names) == 203
assert len(edges_out) == 195  # 203 - 8 lines

# every RMP station node must be an operating station (no drawn-but-unopened);
# manual phase-2 stations are the only operating stations absent from RMP
rmp_names = set(stn_nodes.values())
assert rmp_names == set(uniq) - set(MANUAL_XY), (
    f'RMP-only: {sorted(rmp_names - set(uniq))}, missing from RMP: {sorted(set(uniq) - rmp_names - set(MANUAL_XY))}')

try:
    _prev_en = {s['n']: s['en'] for s in
                json.load(open(BASE / 'stations.json', encoding='utf-8'))
                if s.get('en')}
except Exception:
    _prev_en = {}
stations_out = []
for nm in uniq:
    py, ini = py_ini(nm)
    if nm in MANUAL_XY:
        x, y = MANUAL_XY[nm]
    else:
        a = nodes[name_to_key[nm]]['attributes']
        x, y = float(a['x']), float(a['y'])
    entry = {'n': nm, 'py': py, 'ini': ini, 'x': x, 'y': y}
    en = EN_MANUAL.get(nm) or _prev_en.get(nm)
    if en:
        entry['en'] = en
    stations_out.append(entry)
stations_out.sort(key=lambda s: (s['py'], s['n']))

with open(BASE / 'stations.json', 'w', encoding='utf-8') as f:
    json.dump(stations_out, f, ensure_ascii=False, indent=1)
with open(BASE / 'routes.json', 'w', encoding='utf-8') as f:
    json.dump({'lines': lines_out, 'edges': edges_out}, f, ensure_ascii=False, indent=1)
print('WROTE stations.json + routes.json -- ALL CHECKS PASS')
