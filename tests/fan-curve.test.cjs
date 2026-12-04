const {test} = require('node:test');
const assert = require('node:assert/strict');
const fs = require('node:fs');
const vm = require('node:vm');
const path = require('node:path');
function load(file) {
  const context = vm.createContext({});
  vm.runInContext(fs.readFileSync(path.join(__dirname, '..', file), 'utf8'), context);
  return context;
}
const curve = load('plugin/FanCurve.js');
const state = load('plugin/runtime/State.js');
const points = [[55, 0], [70, 20], [82, 50], [92, 100]];
const settings = {cpu: points, gpu: [[50, 0], [65, 20], [77, 50], [87, 100]], modes: {cpu: 'curve', gpu: 'auto'}, offsets: {cpu: 0, gpu: 30}};
const plain = value => JSON.parse(JSON.stringify(value));

test('a dragged point stays between its neighbours and boost never drops', () => {
  assert.deepEqual(plain(curve.clampDrag(points, 1, 99, 90)), [[55, 0], [79, 50], [82, 50], [92, 100]]);
  assert.deepEqual(plain(curve.clampDrag(points, 0, 10, -5)), [[30, 0], [70, 20], [82, 50], [92, 100]]);
  assert.deepEqual(plain(curve.clampDrag(points, 3, 140, 120)), [[55, 0], [70, 20], [82, 50], [100, 100]]);
  assert.deepEqual(plain(curve.clampDrag(points, 2, 75.6, 49.4)), [[55, 0], [70, 20], [76, 49], [92, 100]]);
});

test('boostAt matches the backend: straight lines, flat ends, 5 % steps', () => {
  assert.deepEqual([30, 55, 62, 70, 76, 82, 90, 92, 105].map(t => curve.boostAt(points, t)), [0, 0, 10, 20, 35, 50, 90, 100, 100]);
});

test('change replaces one fan setting and leaves the original alone', () => {
  const next = curve.change(settings, 'gpu', 'modes', 'offset');
  assert.equal(next.modes.gpu, 'offset');
  assert.equal(settings.modes.gpu, 'auto');
  assert.equal(curve.change(settings, 'cpu', 'offsets', 40).offsets.cpu, 40);
  assert.ok(curve.same(curve.change(settings, 'cpu', 'points', points), settings));
});

test('a valid fan setting becomes one fan-curve set command; bad ones send nothing', () => {
  const argv = Array.from(state.args('fanCurve', settings));
  assert.deepEqual(argv.slice(0, 2), ['fan-curve', 'set']);
  assert.deepEqual(JSON.parse(argv[2]), settings);
  assert.deepEqual(Array.from(state.args('fanCurveReset', true)), ['fan-curve', 'reset']);
  for (const bad of [
    {...settings, modes: {cpu: 'max', gpu: 'auto'}},
    {...settings, offsets: {cpu: 101, gpu: 0}},
    {...settings, cpu: [[55, 0], [55, 20], [82, 50], [92, 100]]},
    {...settings, cpu: [[55, 30], [70, 20], [82, 50], [92, 100]]},
    {...settings, cpu: points.slice(0, 3)},
    null,
  ]) assert.equal(state.args('fanCurve', bad), null);
});

test('a saved fan setting is read back before the next action', () => {
  const s = state.create();
  const read = (curveValue, stamp) => JSON.stringify({mode: 'Custom', turbo_mode: 'full', mode_sampled_at_ms: stamp,
    custom_policy: {fan_curve: {curve: curveValue, defaults: settings}}});
  state.request(s, 'fanCurve', settings, 1000);
  assert.deepEqual(Array.from(state.finish(s, 0, read(settings, 1000), 1000)).slice(0, 2), ['fan-curve', 'set']);
  assert.deepEqual(Array.from(state.finish(s, 0, 'ok', 1100)), ['json']);
  assert.equal(state.finish(s, 0, read({...settings, offsets: {cpu: 0, gpu: 0}}, 1100), 1100), null);
  assert.match(s.error, /Fan curve read-back mismatch/);
});

test('every fan curve preset follows the curve rules, and Default is the default', () => {
  const defaults = {cpu: [[55,0],[70,20],[82,50],[92,100]], gpu: [[50,0],[65,20],[77,50],[87,100]]};
  for (const fan of ['cpu', 'gpu']) {
    const list = curve.presets(fan);
    assert.deepEqual(JSON.parse(JSON.stringify(list.map(p => p.name))), ['Silent', 'Default', 'Aggressive']);
    assert.deepEqual(JSON.parse(JSON.stringify(list[1].points)), defaults[fan]);
    for (const {points} of list) {
      assert.equal(points.length, 4);
      for (let i = 0; i < 4; i++) {
        assert.ok(points[i][0] >= 30 && points[i][0] <= 100 && points[i][1] >= 0 && points[i][1] <= 100);
        if (i) { assert.ok(points[i][0] >= points[i-1][0] + 3); assert.ok(points[i][1] >= points[i-1][1]); }
      }
    }
  }
});
