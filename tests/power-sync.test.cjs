const {test} = require('node:test');
const assert = require('node:assert/strict');
const fs = require('node:fs');
const vm = require('node:vm');
const path = require('node:path');
const context = vm.createContext({});
vm.runInContext(fs.readFileSync(path.join(__dirname, '..', 'plugin/runtime/PowerSync.js'), 'utf8'), context);
const s = context;

test('unknown settings mean off, and off does nothing', () => {
  assert.equal(s.setting('sideways'), 'off');
  assert.equal(s.setting(undefined), 'off');
  assert.equal(s.profileFor('off', 'Performance', 'balanced'), null);
  assert.equal(s.modeFor('off', 'Balanced', 'performance'), null);
});

test('each direction only works when picked', () => {
  assert.equal(s.profileFor('from_profile', 'Performance', 'balanced'), null);
  assert.equal(s.modeFor('to_profile', 'Balanced', 'performance'), null);
  assert.equal(s.profileFor('to_profile', 'Performance', 'balanced'), 'performance');
  assert.equal(s.modeFor('from_profile', 'Balanced', 'performance'), 'performance');
});

test('modes map to profiles; Custom drives none', () => {
  assert.equal(s.profileFor('both', 'Battery Saver', 'balanced'), 'power-saver');
  assert.equal(s.profileFor('both', 'Quiet', 'performance'), 'balanced');
  assert.equal(s.profileFor('both', 'G-Mode', 'balanced'), 'performance');
  assert.equal(s.profileFor('both', 'Custom', 'balanced'), null);
  assert.equal(s.profileFor('both', 'Balanced', 'balanced'), null, 'already there');
});

test('profiles map to modes, without moving a mode that already fits', () => {
  assert.equal(s.modeFor('both', 'Balanced', 'power-saver'), 'battery');
  assert.equal(s.modeFor('both', 'Quiet', 'balanced'), null);
  assert.equal(s.modeFor('both', 'G-Mode', 'performance'), null);
  assert.equal(s.modeFor('both', 'Custom', 'performance'), 'performance', 'picking a profile leaves Custom');
  assert.equal(s.modeFor('both', null, 'performance'), null, 'unknown mode: wait');
  assert.equal(s.modeFor('both', 'Balanced', 'unknown'), null);
});

test('both ways never bounce', () => {
  for (const mode of Object.keys(s.profileOf)) {
    const profile = s.profileFor('both', mode, 'none');
    assert.equal(s.modeFor('both', mode, profile), null, mode);
  }
  for (const profile of Object.keys(s.modeOf)) {
    const key = s.modeOf[profile];
    const mode = {battery: 'Battery Saver', balanced: 'Balanced', performance: 'Performance'}[key];
    assert.equal(s.profileFor('both', mode, profile), null, profile);
  }
});

test('plugging in or unplugging picks the chosen mode, unless off or already there', () => {
  assert.equal(s.sourceMode(true, 'battery', 'performance', 'Performance'), 'battery');
  assert.equal(s.sourceMode(false, 'battery', 'performance', 'Battery Saver'), 'performance');
  assert.equal(s.sourceMode(true, 'off', 'performance', 'Performance'), null);
  assert.equal(s.sourceMode(false, 'battery', 'off', 'Battery Saver'), null);
  assert.equal(s.sourceMode(true, 'quiet', 'balanced', 'Quiet'), null);
  assert.equal(s.sourceMode(true, 'quiet', 'balanced', 'Custom'), 'quiet', 'leaves Custom too');
  assert.equal(s.sourceMode(true, 'gmode', 'balanced', 'Balanced'), null, 'only the four presets');
});
