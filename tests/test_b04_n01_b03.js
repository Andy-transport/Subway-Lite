// B04/N01 + B03 regression: Beijing South -> Guomao at 05:10.
// The rideable 4->1 option (27 min total) must outrank the
// waiting 14号线 options (等候17 + 在途23 = 40) in Recommended
// AND 最短， the list's first item is the default selection,
// card/detail timing is the canonical total with the
// 等候+在途 breakdown, and starting a trip on a
// before-first / unknown route pauses awaiting 确认已上车
// instead of counting down. Mounts the real template in
// jsdom with the bundled Beijing routes/timetable injected.
// Run: node tests/test_b04_n01_b03.js (jsdom from ~/workspace/msjsdom)
const fs = require('fs');
const path = require('path');
const assert = require('assert');

const ROOT = path.join(__dirname, '..');
const TEMPLATE = path.join(ROOT, 'web', 'template.html');

// --- static guards: native mirror carries the same rules ---
const labels = fs.readFileSync(path.join(ROOT, 'app', 'TransferLabels.swift'), 'utf8');
const view = fs.readFileSync(path.join(ROOT, 'app', 'TransferView.swift'), 'utf8');
const engine = fs.readFileSync(path.join(ROOT, 'app', 'TransferEngine.swift'), 'utf8');
assert.ok(labels.includes('func routeTiming(_ r: RouteOption) -> RouteTiming'),
  'native canonical routeTiming');
assert.ok(!engine.includes('routeAnchoredArriveMin'),
  'native sorting no longer uses anchored-arrival minutes');
assert.ok(view.includes('selectSortedFirst()'),
  'native tab switch selects first item');
assert.ok(view.includes('firstLegState != .rideable'),
  'native trip start preserves before-first/unknown wait');
assert.ok(view.includes('查看首班') && view.includes('确认已上车'),
  'native trip bar offers 查看首班 / 确认已上车');
console.log('static guards ok');

let JSDOM;
try { ({ JSDOM } = require(path.join(process.env.HOME, 'workspace/msjsdom/node_modules/jsdom'))); }
catch (e) { console.log('jsdom unavailable, mount part skipped'); process.exit(0); }

(async () => {
  const dom = await JSDOM.fromFile(TEMPLATE, {
    runScripts: 'dangerously', resources: 'usable', pretendToBeVisual: true,
  });
  for (let i = 0; i < 60 && !dom.window.metroApp; i++)
    await new Promise(r => setTimeout(r, 500));
  const vm = dom.window.metroApp;
  assert.ok(vm, 'metroApp mounted');

  vm.city = 'bj';
  vm.routes = JSON.parse(fs.readFileSync(path.join(ROOT, 'web', 'routes.json'), 'utf8'));
  vm.bjTimetable = JSON.parse(
    fs.readFileSync(path.join(ROOT, 'web', 'timetable', 'bj.json'), 'utf8'));
  vm.departTime = '05:10';

  const seg = (line, from, to, stops) => ({
    line, name: line + '号线', color: '000000', text: '#ffffff',
    from, to, stops, virtual: false,
  });
  const routeA = { // 4 -> 1, rideable at 05:10, total 27
    stops: 11, transfers: 1, minutes: 27, depart: '05:10', fare: 4, km: 12,
    segments: [seg('4', '北京南站', '西单', 4), seg('1', '西单', '国贸', 7)],
    stations: ['北京南站', '陶然亭', '菜市口', '宣武门', '西单', '天安门西',
      '天安门东', '王府井', '东单', '建国门', '永安里', '国贸'],
  };
  const routeB = { // 14 -> 10, first train 05:27: wait 17 + ride 23 = 40
    stops: 9, transfers: 1, minutes: 23, depart: '05:10', fare: 4, km: 11,
    segments: [seg('14', '北京南站', '十里河', 5), seg('10', '十里河', '国贸', 4)],
    stations: ['北京南站', '永定门外', '景泰', '蒲黄榆', '方庄', '十里河',
      '潘家园', '劲松', '双井', '国贸'],
  };
  const routeC = { // 14 -> 1, same wait, total 40
    stops: 9, transfers: 1, minutes: 23, depart: '05:10', fare: 4, km: 11,
    segments: [seg('14', '北京南站', '大望路', 8), seg('1', '大望路', '国贸', 1)],
    stations: ['北京南站', '永定门外', '景泰', '蒲黄榆', '方庄', '十里河',
      '北工大西门', '平乐园', '九龙山', '大望路', '国贸'],
  };

  const infoA = vm.routeServiceInfo(routeA);
  const infoB = vm.routeServiceInfo(routeB);
  assert.strictEqual(infoA.rank, 0, '4->1 rideable');
  assert.strictEqual(infoA.effMinutes, 27, '4->1 total 27');
  assert.strictEqual(infoA.waitMinutes, 0, '4->1 wait 0');
  assert.strictEqual(infoB.rank, 1, '14->10 beforeFirst');
  assert.strictEqual(infoB.waitMinutes, 17, '14->10 wait 17');
  assert.strictEqual(infoB.rideMinutes, 23, '14->10 ride 23');
  assert.strictEqual(infoB.effMinutes, 40, '14->10 total 40');
  assert.strictEqual(vm.routeTimeText(routeA), '05:10 → 05:37');
  assert.strictEqual(vm.routeTimeText(routeB), '05:10 → 05:50');
  assert.strictEqual(vm.routeMinutesText(routeB), '40 分钟');
  assert.strictEqual(vm.routeBreakdownText(routeB), '等候17分钟 · 在途23分钟');
  assert.strictEqual(vm.routeBreakdownText(routeA), '');
  console.log('timing: 4->1 27 rideable; 14->10 等候17+在途23=40');

  // Sorting: rideable first in Recommended and 最短 alike,
  // and the first item becomes the default selection.
  const sig = r => r.segments.map(x => x.line).join('>');
  vm.routeList = [routeB, routeC, routeA];
  vm.routeResult = routeB;
  vm.routeTab = 'rec';
  assert.strictEqual(sig(vm.sortedRoutes[0]), '4>1', 'rec first is rideable 4->1');
  vm.setRouteTab('early');
  assert.strictEqual(sig(vm.sortedRoutes[0]), '4>1', 'early first is rideable 4->1');
  assert.strictEqual(sig(vm.routeResult), '4>1', 'tab switch selects first item');
  vm.setRouteTab('rec');
  assert.strictEqual(sig(vm.routeResult), sig(vm.sortedRoutes[0]),
    'rec selection = first');
  console.log('sorting: rideable first in rec/early; first = selected');

  // Trip on the waiting route: awaiting, no countdown.
  vm.fromStation = { n: '北京南站' };
  vm.toStation = { n: '国贸' };
  vm.routeResult = routeB;
  vm.pageTrip = null;
  vm.startPageTrip();
  assert.strictEqual(vm.tripActive, true, 'waiting trip starts');
  assert.strictEqual(vm.tripAwaiting, true, 'waiting trip pauses awaiting');
  const p0 = vm.tripProgress();
  assert.strictEqual(p0.awaitingBoarding, true, 'progress awaiting');
  assert.strictEqual(p0.cur, 0, 'progress does not advance past origin');
  const payload = vm.tripPayload('start', p0);
  assert.strictEqual(payload.awaitingBoarding, true);
  assert.strictEqual(payload.nextLabel, '未到首班');
  assert.strictEqual(payload.minutes, 40, 'island minutes = total');
  assert.ok(!('trainArrivalMs' in payload), 'no countdown payload');
  const info = vm.tripInfo;
  assert.strictEqual(info.pendingState, 'beforeFirst');
  assert.strictEqual(info.pendingNext, '05:27', '首班 05:27 shown');
  vm.confirmBoarding();
  assert.strictEqual(vm.tripAwaiting, false, '确认已上车 resumes');
  vm.exitPageTrip();
  console.log('trip before-first: awaiting + 首班05:27, confirm resumes');

  // Unknown timetable: starts awaiting, 时刻待确认, no ETA promise.
  const saved = vm.bjTimetable['北京南站']['14'];
  delete vm.bjTimetable['北京南站']['14'];
  const infoU = vm.routeServiceInfo(routeB);
  assert.strictEqual(infoU.rank, 2, 'unknown rank');
  assert.strictEqual(vm.routeTimeText(routeB), '时刻待确认');
  vm.routeResult = routeB;
  vm.pageTrip = null;
  vm.startPageTrip();
  assert.strictEqual(vm.tripActive, true, 'unknown trip starts awaiting');
  assert.strictEqual(vm.tripAwaiting, true, 'unknown trip pauses');
  assert.strictEqual(vm.tripInfo.pendingState, 'unknown');
  assert.strictEqual(
    vm.tripPayload('start', vm.tripProgress()).nextLabel, '时刻待确认');
  vm.exitPageTrip();
  vm.bjTimetable['北京南站']['14'] = saved;
  console.log('trip unknown: awaiting + 时刻待确认');

  // After last: never starts.
  const routeLate = Object.assign({}, routeA, { depart: '23:59' });
  assert.strictEqual(vm.routeServiceInfo(routeLate).rank, 3, 'afterLast rank');
  vm.routeResult = routeLate;
  vm.pageTrip = null;
  vm.startPageTrip();
  assert.strictEqual(vm.tripActive, false, 'after-last trip blocked');
  console.log('trip after-last: blocked');

  console.log('ALL B04/N01/B03 CHECKS PASSED');
  process.exit(0);
})().catch(e => { console.error(e); process.exit(1); });
