#!/usr/bin/env python3
"""Render map.svg from the user-supplied RMP project (2026-12-26).
Audit fixes vs source: 解放广场/博物院 English names were copied from the
adjacent interchange (XINBAIGUANGCHANG/BEIGUOSHANGCHENG); 朝晖桥 is
ZHAOHUIQIAO in the existing app data. Line colours use the app palette.
"""
import json, html, pathlib
BASE=pathlib.Path(__file__).parent
d=json.load(open(BASE/'rmp-user-20261226.json'))
nodes={n['key']:n for n in d['graph']['nodes']}
COLORS={'sjz1':'#E53E30','sjz2':'#FEC30A','sjz3':'#00A1E0'}
FIX_EN={'解放广场':'JIEFANGGUANGCHANG','博物院':'BOWUYUAN','朝晖桥':'ZHAOHUIQIAO'}
def attrs(n): return n['attributes']
def data(n): return attrs(n).get(attrs(n).get('type'),{})
def esc(s): return html.escape(s,quote=True)
out=[]
# bounds incl labels/badges
out.append('<svg xmlns="http://www.w3.org/2000/svg" id="svg8" height="1060" width="1110" viewBox="-150 -590 1110 1060" xmlns:xlink="http://www.w3.org/1999/xlink"><!--c86-sjz-user-rmp-v85-20261226-->')
out.append('<defs><pattern id="opaque" width="5" height="5" patternUnits="userSpaceOnUse"><rect x="0" y="0" width="2.5" height="2.5" fill="black" fill-opacity="50%"></rect><rect x="2.5" y="2.5" width="2.5" height="2.5" fill="black" fill-opacity="50%"></rect></pattern></defs><g><g data-editor-layer="">')
# edges
for e in d['graph']['edges']:
 a=e['attributes']; line=a['single-color']['color'][1]; c=COLORS[line]
 s=attrs(nodes[e['source']]); t=attrs(nodes[e['target']]); x1,y1,x2,y2=s['x'],s['y'],t['x'],t['y']
 if a['type']=='perpendicular':
  # 45-degree elbow: diagonal then straight, rounded (RMP style)
  dx,dy=x2-x1,y2-y1; step=min(abs(dx),abs(dy))
  mx,my=x1+(step if dx>0 else -step),y1+(step if dy>0 else -step)
  # shorten both sides of elbow for quadratic corner
  import math
  def toward(px,py,qx,qy,r):
   L=math.hypot(qx-px,qy-py); return (px+(qx-px)*r/L,py+(qy-py)*r/L) if L else (px,py)
  r=10; p1=toward(mx,my,x1,y1,r); p2=toward(mx,my,x2,y2,r)
  path=f'M {x1} {y1} L {p1[0]:.2f} {p1[1]:.2f} Q {mx} {my} {p2[0]:.2f} {p2[1]:.2f} L {x2} {y2}'
 else:
  path=f'M {x1} {y1} L {x2} {y2}'
 out.append(f'<g id="{esc(e["key"])}"><path d="{path}" fill="none" stroke="{c}" stroke-width="5" stroke-linecap="round"/></g>')
# station line membership for circle colour / interchange dots
member={}
for e in d['graph']['edges']:
 line=e['attributes']['single-color']['color'][1]
 for k in (e['source'],e['target']):
  member.setdefault(k,[])
  if line not in member[k]: member[k].append(line)
for n in d['graph']['nodes']:
 a=attrs(n); x=data(n)
 if a.get('type') in ('bjsubway-basic','bjsubway-int'):
  zh,en=x['names']; en=FIX_EN.get(zh,en)
  ox,oy=x.get('nameOffsetX','middle'),x.get('nameOffsetY','top')
  if ox=='left': tx,anchor=-8,'end'
  elif ox=='right': tx,anchor=8,'start'
  else: tx,anchor=0,'middle'
  ty=-14.5 if oy=='top' else 17 if oy=='bottom' else 0
  if a['type']=='bjsubway-int':
   if ox=='left': tx=-13
   elif ox=='right': tx=13
   lines=member.get(n['key'],[])
   dots=''.join(f'<circle cx="{-2.5 if i==0 else 2.5}" cy="0" r="2" fill="{COLORS[l]}"/>' for i,l in enumerate(lines[:2]))
   shape=f'<rect x="-5.5" y="-3" width="11" height="6" ry="3" stroke="#616161" stroke-width="1" fill="white"/>{dots}'
  else:
   c=COLORS[member[n['key']][0]]
   shape=f'<circle r="3" stroke="{c}" stroke-width="1" fill="white"/>'
  out.append(f'<g id="{esc(n["key"])}" transform="translate({a["x"]}, {a["y"]})">{shape}<g transform="translate({tx}, {ty})" text-anchor="{anchor}"><g><text dy="-1" dx="0" dominant-baseline="auto" font-size="10" font-family="SimHei, \'STHeiti T0C\', \'PingFang SC\', sans-serif" style="font-synthesis: none;">{esc(zh)}</text></g><g><text dy="1" dx="0" dominant-baseline="hanging" font-size="5" fill="gray" font-family="Arial, sans-serif">{esc(en)}</text></g></g></g>')
 elif a.get('type')=='bjsubway-num-line-badge':
  num=x['num']; line=x['color'][1]; c=COLORS[line]
  out.append(f'<g transform="translate({a["x"]-16.422}, {a["y"]-8})"><g><rect fill="{c}" width="32.84375" height="16" rx="2"></rect><text font-family="Arial, sans-serif" text-anchor="middle" x="7.921875" y="13.5" fill="#fff" font-size="15" letter-spacing="-1.5">{num}</text><text x="14.84375" y="8.5" font-size="7" fill="#fff" font-family="SimHei, \'STHeiti T0C\', \'PingFang SC\', sans-serif" style="font-synthesis: none;">号线</text><text font-family="Arial, sans-serif" x="16.34375" y="13.5" font-size="4" fill="#fff">Line {num}</text></g></g>')
out.append('</g></g></svg>')
(BASE/'map.svg').write_text(''.join(out))
print('wrote',len(''.join(out)))
