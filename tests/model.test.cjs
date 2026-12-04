const {test} = require('node:test');
const assert = require('node:assert/strict');
const fs = require('node:fs');
const vm = require('node:vm');
const path = require('node:path');
const file = path.join(__dirname, '../plugin/Model.js');
function model() {
  assert.ok(fs.existsSync(file), 'Dell command/state model is not implemented');
  const context = vm.createContext({});
  vm.runInContext(fs.readFileSync(file, 'utf8'), context);
  return context;
}
test('only explicit supported commands produce argv (the runtime builder)', () => {
  const ctx = vm.createContext({});
  vm.runInContext(fs.readFileSync(path.join(__dirname, '../plugin/runtime/State.js'), 'utf8'), ctx);
  for (const [kind, value, expected] of [
    ['mode', 'quiet', ['set', 'quiet']], ['turbo', 'efficient', ['turbo', 'efficient']], ['turbo', 'full', ['turbo', 'full']],
    ['custom', {power_w: 115, target_c: 95}, ['custom', '115', '95']], ['cpuFan', 15, ['fan-boost', 'cpu', '15']],
    ['gpuFan', 0, ['fan-boost', 'gpu', '0']], ['gmode', true, ['toggle-g']]
  ]) assert.deepEqual(Array.from(ctx.args(kind, value)), expected);
  for (const [kind, value] of [['mode','quiet; reboot'],['mode','gmode'],['turbo','toggle'],['custom',{power_w:116,target_c:90}],
      ['custom',{power_w:'35',target_c:80}],['custom',{power_w:35.5,target_c:80}],['cpuFan',100],['gpuFan','15'],['gmode','true'],['other','quiet']])
    assert.equal(ctx.args(kind, value), null, kind + ' ' + JSON.stringify(value));
});
test('the dGPU counts as asleep only on a fresh sample that says so', () => {
  const m = model();
  const at = (stamp, flag) => ({sampled_at_ms: stamp, gpu_suspended: flag});
  assert.equal(m.gpuAsleep(at(1000, true), 2000), true);
  assert.equal(m.gpuAsleep(at(1000, false), 2000), false);
  assert.equal(m.gpuAsleep(at(1000, true), 7000), false, 'stale');
  assert.equal(m.gpuAsleep(at(3000, true), 2000), false, 'future');
  for (const flag of [null, undefined, 'true', 1]) assert.equal(m.gpuAsleep(at(1000, flag), 2000), false, String(flag));
  assert.equal(m.gpuAsleep(null, 2000), false);
});
test('missing invalid stale future and zero sensor readings remain distinguishable', () => {
  const m = model();
  const data = {sampled_at_ms:1000,valid:{cpu_rpm:true},cpu_rpm:0};
  assert.equal(m.sensor(data, 'cpu_rpm', 2000), 0);
  assert.equal(m.sensor(data, 'cpu_rpm', 7000), null);
  assert.equal(m.sensor(data, 'cpu_rpm', 0), null);
  assert.equal(m.sensor({...data,valid:{}}, 'cpu_rpm', 2000), null);
  assert.equal(m.sensor({...data,cpu_rpm:-1}, 'cpu_rpm', 2000), null);
  assert.equal(m.sensor({...data,cpu_rpm:'0'}, 'cpu_rpm', 2000), null);
});
test('identity validates known actual modes without guessing a turbo profile', () => {
  const m = model();
  assert.equal(m.identity({mode:'Quiet',mode_sampled_at_ms:1000,turbo_mode:null},2000).turbo, null);
  assert.equal(m.identity({mode:'Bogus',mode_sampled_at_ms:1000},2000), null);
  assert.equal(m.identity({mode:'Quiet',mode_sampled_at_ms:1},20000), null);
});
test('GPU utilization is a finite percentage, with honest zero and unknown', () => {
  const m = model();
  for (const value of [0, 37, 100]) assert.equal(m.metric({sampled_at_ms:1000,gpu_utilization_pct:value}, 'gpu_utilization_pct', 2000), value);
  for (const value of [null, '37', -1, 101, Infinity, NaN]) assert.equal(m.metric({sampled_at_ms:1000,gpu_utilization_pct:value}, 'gpu_utilization_pct', 2000), null);
});
