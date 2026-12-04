const {test} = require('node:test');
const assert = require('node:assert/strict');
const fs = require('node:fs');
const vm = require('node:vm');
const path = require('node:path');
const file = path.join(__dirname, '../plugin/runtime/State.js');
function state() {
  assert.ok(fs.existsSync(file), 'Dell state coordinator is not implemented');
  const context = vm.createContext({});
  vm.runInContext(fs.readFileSync(file, 'utf8'), context);
  return context;
}
function read(mode, stamp, turbo) {
  return JSON.stringify({mode, turbo_mode: turbo ?? 'off', mode_sampled_at_ms: stamp});
}
test('Full turbo is authorised across verified modes after read-back', () => {
  const s = state();
  for (const mode of ['Battery Saver', 'Quiet', 'Balanced', 'Performance', 'Custom', 'G-Mode']) {
    const subject = s.create();
    const now = 5000;
    assert.deepEqual(Array.from(s.request(subject, 'turbo', 'full', now)), ['mode-json']);
    const command = s.finish(subject, 0, read(mode, 5100), 5100);
    assert.deepEqual(Array.from(command), ['turbo', 'full'], mode + ' must authorize Full');
  }
});
test('Full turbo serializes behind an in-flight read without losing intent', () => {
  const s = state();
  const subject = s.create();
  subject.busy = true;
  subject.kind = 'read';
  assert.equal(s.request(subject, 'turbo', 'full', 5000), null);
  assert.equal(subject.queue[0].kind, 'turbo');
  assert.equal(subject.queue[0].value, 'full');
  const next = s.finish(subject, 0, read('Balanced', 5100), 5100);
  assert.deepEqual(Array.from(next), ['turbo', 'full']);
});
test('Off, Efficient, and Full stay available inside and outside G-Mode', () => {
  const s = state();
  for (const mode of ['G-Mode', 'Balanced', 'Custom']) {
    for (const value of ['off', 'efficient', 'full']) {
      const subject = s.create();
      s.request(subject, 'turbo', value, 5000);
      assert.deepEqual(Array.from(s.finish(subject, 0, read(mode, 5100), 5100)), ['turbo', value]);
    }
  }
});
