// B06/B07 regression (26A71 report): repeated trip start/end must
// not accumulate the 1 s clock / 60 s theme timers, and an invalid
// search must not end a running trip. Mounts the real template in
// jsdom and drives the real startTrip/endTrip/doSearch methods with
// minimal stubs for station data / progress / native posts (the
// station dataset is injected by the shell and absent in jsdom).
// Run: node tests/test_b06_b07_trip.js   (jsdom from ~/workspace/msjsdom)
const fs = require('fs');
const path = require('path');
const assert = require('assert');

const TEMPLATE = path.join(__dirname, '..', 'web', 'template.html');
const html = fs.readFileSync(TEMPLATE, 'utf8');

// --- static guards on the shipped source ---
assert.strictEqual((html.match(/this\.themeTimer = setInterval/g) || []).length, 1,
  'themeTimer created exactly once (ensureAppTimers)');
assert.strictEqual((html.match(/this\.nowTimer = setInterval/g) || []).length, 1,
  'nowTimer created exactly once (ensureAppTimers)');
const doSearchBody = html.slice(html.indexOf('\tdoSearch() {'), html.indexOf('goStationOnMap'));
assert.ok(!/this\.endTrip\(\)/.test(doSearchBody), 'web doSearch never ends the trip');
const native = fs.readFileSync(path.join(__dirname, '..', 'app', 'TransferView.swift'), 'utf8');
const nativeDoSearch = native.slice(native.indexOf('func doSearch()'), native.indexOf('private func doViaSearch'));
assert.ok(!/endTrip\(\)/.test(nativeDoSearch), 'native doSearch never ends the trip');
console.log('static guards ok');

let JSDOM;
try { ({ JSDOM } = require(path.join(process.env.HOME, 'workspace/msjsdom/node_modules/jsdom'))); }
catch (e) { console.log('jsdom unavailable, mount part skipped'); process.exit(0); }

(async () => {
  const active = new Map(); // id -> delay
  const dom = await JSDOM.fromFile(TEMPLATE, {
    runScripts: 'dangerously', resources: 'usable', pretendToBeVisual: true,
    beforeParse(window) {
      const si = window.setInterval.bind(window);
      const ci = window.clearInterval.bind(window);
      window.setInterval = (fn, delay, ...rest) => {
        const id = si(fn, delay, ...rest);
        active.set(id, delay);
        return id;
      };
      window.clearInterval = (id) => { active.delete(id); ci(id); };
    },
  });
  for (let i = 0; i < 60 && !dom.window.metroApp; i++)
    await new Promise(r => setTimeout(r, 500));
  const vm = dom.window.metroApp;
  assert.ok(vm, 'metroApp mounted');
  const count = d => [...active.values()].filter(x => x === d).length;
  const baseline = { s1: count(1000), s10: count(10000), s60: count(60000) };
  console.log('baseline timers', baseline);
  // Baseline-relative: vendor/page scripts may own other 1 s
  // intervals; ours are identified by handle below.
  assert.ok(vm.nowTimer != null && active.get(vm.nowTimer) === 1000,
    'clock timer initialised once at mount');
  assert.ok(vm.themeTimer != null && active.get(vm.themeTimer) === 60000,
    'theme timer initialised once at mount');
  assert.strictEqual(baseline.s10, 0, 'no trip timer before start');

  // Minimal stubs around the real trip/search methods.
  const route = { stations: ['A', 'B', 'C'], minutes: 10,
    segments: [{ line: '4', name: '4号线', from: 'A', to: 'C', stops: 2, virtual: false }] };
  const posts = [];
  vm.fromStation = { n: 'A' }; vm.toStation = { n: 'C' };
  vm.fromQuery = 'A'; vm.toQuery = 'C';
  vm.routeResult = route; vm.routeList = [route];
  vm.stName = st => (st ? st.n : '');
  vm.tripNextRideSeg = () => 0;
  vm.setTripRoute = () => {};
  vm.setSelectedRoute = () => {};
  vm.tripPost = (action, payload) => posts.push({ action, payload });
  vm.tripProgress = () => ({ next: 'B', remaining: 2, etaMs: Date.now() + 600000,
    cur: 0, done: false, awaitingBoarding: false, segIndex: 0, remainMin: 10 });
  vm.tripPayload = (action, p) => ({ action, from: vm.tripFromName, to: vm.tripToName, nextStation: p.next });
  vm.saveSearchHistory = () => {};
  vm.resolveStation = q => (q === 'A' ? { n: 'A' } : q === 'C' ? { n: 'C' } : null);
  vm.findRoutes = (a, b) => (a === 'A' && b === 'C' ? [route] : []);

  // B06: 20x start/end returns to baseline every cycle.
  for (let i = 1; i <= 20; i++) {
    vm.startTrip();
    assert.strictEqual(vm.tripActive, true, `cycle ${i} active`);
    assert.strictEqual(count(10000), 1, `cycle ${i}: one trip timer`);
    assert.strictEqual(count(1000), baseline.s1, `cycle ${i}: clock not stacked`);
    assert.strictEqual(count(60000), baseline.s60, `cycle ${i}: theme not stacked`);
    vm.endTrip();
    assert.strictEqual(vm.tripActive, false, `cycle ${i} ended`);
    assert.strictEqual(count(10000), 0, `cycle ${i}: trip timer released`);
    assert.strictEqual(count(1000), baseline.s1, `cycle ${i}: clock at baseline`);
    assert.strictEqual(count(60000), baseline.s60, `cycle ${i}: theme at baseline`);
  }
  console.log('B06 20x start/end: timers return to baseline every cycle');

  // B06: start-start (explicit replacement) never stacks either.
  vm.startTrip(); vm.startTrip(); vm.startTrip();
  assert.strictEqual(count(10000), 1, 'start-start: one trip timer');
  assert.strictEqual(count(1000), baseline.s1, 'start-start: clock not stacked');
  assert.strictEqual(count(60000), baseline.s60, 'start-start: theme not stacked');
  console.log('B06 start-start replacement: single timer set');

  // B07: invalid search (cleared destination) keeps the trip.
  const postsBefore = posts.length;
  vm.toStation = null; vm.toQuery = '';
  vm.endTripIfRouteInvalidated(); // field-clear call site
  vm.doSearch();
  assert.strictEqual(vm.tripActive, true, 'invalid search keeps tripActive');
  assert.strictEqual(count(10000), 1, 'invalid search keeps trip timer');
  assert.ok(vm.routeError, 'invalid search still reports the error');
  assert.ok(!posts.slice(postsBefore).some(p => p.action === 'end'),
    'invalid search posts no island/reminder end');
  assert.strictEqual(vm.tripFromName, 'A', 'trip snapshot from intact');
  assert.strictEqual(vm.tripToName, 'C', 'trip snapshot to intact');
  console.log('B07 invalid search: trip, timer, island post stream untouched');

  // B07: valid new search browses only; explicit start replaces.
  vm.toStation = { n: 'C' }; vm.toQuery = 'C';
  vm.doSearch();
  assert.strictEqual(vm.tripActive, true, 'valid search alone keeps trip');
  assert.ok(!posts.slice(postsBefore).some(p => p.action === 'end'),
    'valid search posts no end');
  vm.startTrip();
  assert.strictEqual(posts[posts.length - 2].action, 'end', 'explicit start ends old trip first');
  assert.strictEqual(posts[posts.length - 1].action, 'start', 'explicit start posts new trip');
  vm.exitPageTrip();
  assert.strictEqual(vm.tripActive, false, 'explicit exit ends trip');
  assert.strictEqual(count(10000), 0, 'trip timer released on exit');
  console.log('B07 valid search browses; only explicit start/exit replaces/ends');
  console.log('ALL B06/B07 CHECKS PASSED');
  process.exit(0);
})().catch(e => { console.error(e); process.exit(1); });
