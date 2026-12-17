// B20 regression (user 2026-12-17 bug: Beijing 线路图下载失败）.
// Beijing line map is bundled again (build_offline inlines
// beijing/map-line.svg); ensureMap/loadCachedMap/delete must use
// the seed with zero network. Download chains validate inside the
// chain (bad-but-200 body falls through to the next source), the
// 建设图 chain includes the native-26h copy (the .b64 is not on
// the dataRef branch), and loadProd must not mark 配线图 failed
// on intermediate readyState 2/3.
// Run: node tests/test_b20_bj_map.js   (jsdom from ~/workspace/msjsdom)
const fs = require('fs');
const path = require('path');
const assert = require('assert');

const ROOT = path.join(__dirname, '..');
const TEMPLATE = path.join(ROOT, 'web', 'template.html');
const html = fs.readFileSync(TEMPLATE, 'utf8');
const bjSvg = fs.readFileSync(path.join(ROOT, 'web', 'beijing', 'map-line.svg'), 'utf8');

// --- static guards ---
const buildOffline = fs.readFileSync(path.join(ROOT, 'web', 'build_offline.py'), 'utf8');
assert.ok(buildOffline.includes('beijing" / "map-line.svg"'), 'build_offline inlines bj map-line.svg');
assert.ok(!buildOffline.includes('bj line map svg (26E126'), 'old on-demand bj rule gone');
assert.ok(html.includes("concat(METRO_REMOTE.urls('web/beijing/map-plan-2050.b64', 'native-26h'))"),
  'plan chain includes native-26h fallback');
const loadProdBody = html.slice(html.indexOf('function loadProd'), html.indexOf('function loadDev'));
assert.ok(loadProdBody.includes('if (this.readyState != 4) return;'),
  'loadProd ignores intermediate readyState');
assert.ok(loadProdBody.includes('_prodLoading'), 'loadProd in-flight guard');
console.log('static guards ok');

let JSDOM;
try { ({ JSDOM } = require(path.join(process.env.HOME, 'workspace/msjsdom/node_modules/jsdom'))); }
catch (e) { console.log('jsdom unavailable, mount part skipped'); process.exit(0); }

// Simulate the built page: placeholder replaced by JSON seed,
// exactly as build_offline.py does.
assert.ok(html.includes('/*__BJ_LINE_MAP__*/""'), 'seed placeholder present');
const built = html.replace('/*__BJ_LINE_MAP__*/""', JSON.stringify(bjSvg));

(async () => {
  const xhrs = [];
  let fetchCalls = 0;
  const dom = new JSDOM(built, {
    url: 'https://example.com/',
    runScripts: 'dangerously', resources: 'usable', pretendToBeVisual: true,
    beforeParse(window) {
      window.fetch = () => { fetchCalls++; return Promise.reject(new Error('offline')); };
      window.XMLHttpRequest = class {
        constructor() { xhrs.push(this); this.readyState = 0; this.status = 0; }
        open() {}
        send() {}
      };
    },
  });
  for (let i = 0; i < 60 && !dom.window.metroApp; i++)
    await new Promise(r => setTimeout(r, 500));
  const vm = dom.window.metroApp;
  assert.ok(vm, 'metroApp mounted');

  // Seed present at init, Beijing ready without any download.
  assert.ok(vm.bjLineMap && vm.bjLineMap.length > 1000000, 'bjLineMap seeded from bundle');
  assert.strictEqual(vm.mapState.bj, 'ready', 'mapState.bj ready at init');

  // ensureMap('bj') resolves the seed, zero fetch.
  fetchCalls = 0;
  vm.bjLineMap = ''; vm.mapState.bj = ''; if (vm._mapMem) delete vm._mapMem.bj;
  const seed = await vm.ensureMap('bj');
  assert.ok(seed && seed.length > 1000000, 'ensureMap bj returns seed offline');
  assert.strictEqual(fetchCalls, 0, 'ensureMap bj makes no fetch');
  assert.strictEqual(vm.mapState.bj, 'ready');

  // loadCachedMap('bj') also seed-backed.
  vm.bjLineMap = ''; vm.mapState.bj = ''; if (vm._mapMem) delete vm._mapMem.bj;
  const cached = await vm.loadCachedMap('bj');
  assert.ok(cached && cached.length > 1000000, 'loadCachedMap bj returns seed');
  assert.strictEqual(vm.mapState.bj, 'ready');

  // Delete / delete-all cannot remove the bundled map.
  vm.deleteCityMap('bj');
  assert.strictEqual(vm.mapState.bj, 'ready', 'delete bj keeps ready');
  assert.ok(vm.bjLineMap.length > 1000000, 'delete bj keeps seed');
  vm.nativeApp = true; // skip web confirm
  vm.deleteAllMaps();
  assert.strictEqual(vm.mapState.bj, 'ready', 'deleteAll keeps bj ready');

  // Chain: first source 200-but-invalid body -> next source wins.
  vm.allowWifi = true;
  const goodSvg = '<svg id="svg8" xmlns="http://www.w3.org/2000/svg"><path d="M0 0L1 1"/>' +
    '<!--' + 'x'.repeat(2000) + '--></svg>';
  let chainCalls = 0;
  vm.fetchTextWithProgress = () => {
    chainCalls++;
    return Promise.resolve(chainCalls === 1 ? '<html>not a map</html>' : goodSvg);
  };
  vm.mapState.sy = ''; if (vm._mapMem) delete vm._mapMem.sy;
  const sy = await vm.ensureMap('sy');
  assert.ok(sy && sy.includes('<path'), 'invalid first source falls through to backup');
  assert.strictEqual(chainCalls, 2, 'exactly two sources tried');
  assert.strictEqual(vm.mapState.sy, 'ready');

  // loadProd: intermediate readyState must not mark failure;
  // readyState 4 + non-200 must.
  vm.city = 'bj'; vm.bjMapType = 'track';
  const before = { svgDom: '', verInfo: '', success: false };
  vm.curr = before;
  let xhr = xhrs.find(x => typeof x.onreadystatechange === 'function');
  if (!xhr) { dom.window.loadProd(); xhr = xhrs[xhrs.length - 1]; }
  assert.ok(xhr && xhr.onreadystatechange, 'loadProd XHR captured');
  xhr.readyState = 2; xhr.status = 0; xhr.onreadystatechange.call(xhr);
  xhr.readyState = 3; xhr.status = 200; xhr.onreadystatechange.call(xhr);
  assert.strictEqual(vm.curr.verInfo, '', 'intermediate readyState does not fail 配线图');
  xhr.readyState = 4; xhr.status = 404; xhr.onreadystatechange.call(xhr);
  assert.ok(vm.curr.verInfo, 'readyState 4 non-200 marks failure');
  assert.ok(vm.curr.verInfo && !vm.curr.success, 'failure state recorded');

  console.log('B20 bj map tests ok');
  dom.window.close();
  process.exit(0);
})().catch(e => { console.error(e); process.exit(1); });
