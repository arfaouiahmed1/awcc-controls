const {test} = require('node:test');
const assert = require('node:assert/strict');
const fs = require('node:fs');
const path = require('node:path');
const vm = require('node:vm');

function presentation() {
  const file = path.join(__dirname, '../plugin/Presentation.js');
  assert.ok(fs.existsSync(file), 'Shared thermal-deck presentation contract is not implemented');
  const context = vm.createContext({});
  vm.runInContext(fs.readFileSync(file, 'utf8'), context);
  return context;
}

// Every stored setting: its default, values it accepts, and junk that must fall back to the default.
const BOOL_ON = ['fanAnimation','showPowerLine','showGpuUtilization','showTccChip','showTurboControls','showTurboChip','showEyebrow',
  'showStatusBadge','osdEnabled','fanPillShowIcon','fanPillShowLabel','fanPillShowRpm','fanPillShowUnit','fanPillTemperature',
  'desktopShowTemperature','desktopShowTrend','fanPillMirrorGpu'];
const BOOL_OFF = ['fanPillShowUsage','fanPillTrend','fanPillIcons','desktopShowChip','fanPillMirrorCpu'];
const CHOICES = {
  accentRole: ['primary','secondary','tertiary'], mainReading: ['temperature','rpm'], temperatureUnit: ['C','F'],
  densityMode: ['host','comfortable','compact'], typeEmphasis: ['expressive','restrained'],
  barDisplay: ['icon_and_text','icon_only','text_only'], barModeExtra: ['none','watts','turbo','both'],
  fanPillTrendMetric: ['temperature','rpm'], fanPillMirrorStyle: ['full','icons','order'], fanPillSeparator: ['dot','boxes','none'],
  fanPillAccent: ['primary','secondary','tertiary'], alerts: ['both','off','pill'], fanPillAutoHide: ['off','idle','cool'],
  desktopMainReading: ['rpm','temperature'], desktopFanAccent: ['primary','secondary','tertiary'], desktopClickAction: ['panel','none']
};
const RANGES = {panelWidth: [740,960,900], barPillTextSize: [75,150,100], fanPillHideBelow: [30,80,55], desktopBackgroundOpacity: [0,100,80]};
const JUNK = [null, undefined, '', 'bogus', 1, -1, NaN, Infinity, {}, [], 'true'];

test('the key list matches exactly the settings the options read', () => {
  const p = presentation();
  const covered = [...BOOL_ON, ...BOOL_OFF, ...Object.keys(CHOICES), ...Object.keys(RANGES)].sort();
  assert.deepEqual(Array.from(p.keys).sort(), covered);
  assert.equal(new Set(p.keys).size, p.keys.length, 'no duplicate keys');
});
test('every toggle has its default, accepts both values and ignores non-booleans', () => {
  const p = presentation();
  for (const [keys, def] of [[BOOL_ON, true], [BOOL_OFF, false]]) for (const key of keys) {
    assert.equal(p.options({}, false)[key], def, key + ' default');
    assert.equal(p.options({[key]: !def}, false)[key], !def, key + ' flips');
    for (const junk of JUNK) assert.equal(p.options({[key]: junk}, false)[key], def, key + ' ignores ' + String(junk));
  }
});
test('every choice has its default, accepts each listed value and rejects the rest', () => {
  const p = presentation();
  for (const [key, values] of Object.entries(CHOICES)) {
    assert.equal(p.options({}, false)[key], values[0], key + ' default');
    for (const value of values) assert.equal(p.options({[key]: value}, false)[key], value, key + '=' + value);
    for (const junk of JUNK.concat(['PRIMARY', ' rpm'])) assert.equal(p.options({[key]: junk}, false)[key], values[0], key + ' rejects ' + String(junk));
  }
});
test('every slider is bounded and never coerces strings or null', () => {
  const p = presentation();
  for (const [key, [min, max, def]] of Object.entries(RANGES)) {
    assert.equal(p.options({}, false)[key], def, key + ' default');
    assert.equal(p.options({[key]: min - 1000}, false)[key], min, key + ' low clamp');
    assert.equal(p.options({[key]: max + 1000}, false)[key], max, key + ' high clamp');
    assert.equal(p.options({[key]: (min + max) / 2 + 0.4}, false)[key], Math.round((min + max) / 2 + 0.4), key + ' rounds');
    for (const junk of [null, undefined, '120', NaN, Infinity, -Infinity, {}, true]) assert.equal(p.options({[key]: junk}, false)[key], def, key + ' ignores ' + String(junk));
  }
});
test('density follows the host only when set to host', () => {
  const p = presentation();
  assert.equal(p.options({}, true).compact, true);
  assert.equal(p.options({}, false).compact, false);
  assert.equal(p.options({densityMode: 'comfortable'}, true).compact, false);
  assert.equal(p.options({densityMode: 'compact'}, false).compact, true);
  assert.equal(p.options(null, true).compact, true);
});
test('settings from older versions are ignored and never change the result', () => {
  const p = presentation();
  const legacy = {compactDensity: 'compact', motionMode: 'reduced', desktopMotionMode: 'reduced', fanPillShowSeparator: false,
    fanPillEffect: 'fire_wind', ambientMode: 'subtle', desktopAmbient: 'both', panelAmbient: false, fanPillSpin: false,
    fanPillSpinDirection: 'clockwise', fanPillRotation: 'cw', fanPillHeat: true, fanPillHeatTarget: 'icon', fanPillSpeedColor: true,
    desktopThermalTint: true, turbo: 'full'};
  const source = Object.freeze(Object.assign({}, legacy));
  assert.deepEqual(JSON.parse(JSON.stringify(p.options(source, false))), JSON.parse(JSON.stringify(p.options({}, false))));
  assert.deepEqual(source, legacy, 'the stored object is not mutated');
  for (const name of ['heatFactor','speedFactor','colorFactor','signalFactor','windLevel','lavaLevel','fanSpinSign','desktopMotion','resolvedDesktopEffect','heatLevel'])
    assert.equal(typeof p[name], 'undefined', name + ' is gone');
});
test('finite labels preserve true zero and never turn unknown values into zero', () => {
  const p=presentation();
  assert.equal(p.numberLabel(0,0),'0');assert.equal(p.numberLabel(2850,0),'2850');assert.equal(p.numberLabel(52.28,1),'52.3');
  for (const value of [null,undefined,'0','2850',NaN,Infinity,-1]) assert.equal(p.numberLabel(value,0),'–');
});

test('fan pill layout mirrors groups, flips icons when mirrored, and honours mirror style', () => {
  const P = presentation();
  assert.deepEqual(Array.from(P.fanTokens({}, 'cpu')), ['rotor', 'label', 'rpm', 'unit', 'temp']);
  assert.deepEqual(Array.from(P.fanTokens({ fanPillIcons: true }, 'cpu')), ['rotor', 'label', 'unit', 'rpm', 'temp']);
  assert.deepEqual(Array.from(P.fanTokens({ fanPillIcons: true }, 'gpu')), ['temp', 'rpm', 'unit', 'label', 'rotor']);
  assert.deepEqual(Array.from(P.fanTokens({ fanPillIcons: true, fanPillMirrorStyle: 'order' }, 'gpu')), ['temp', 'unit', 'rpm', 'label', 'rotor']);
  assert.deepEqual(Array.from(P.fanTokens({ fanPillIcons: true, fanPillMirrorStyle: 'icons' }, 'gpu')), ['rpm', 'unit', 'temp', 'label', 'rotor']);
  assert.deepEqual(Array.from(P.fanTokens({}, 'gpu')), ['temp', 'rpm', 'unit', 'label', 'rotor']);
  assert.deepEqual(Array.from(P.fanTokens({ fanPillMirrorCpu: true, fanPillMirrorGpu: false }, 'cpu')), ['temp', 'rpm', 'unit', 'label', 'rotor']);
  assert.deepEqual(Array.from(P.fanTokens({ fanPillShowLabel: false, fanPillShowUnit: false, fanPillTemperature: false }, 'cpu')), ['rotor', 'rpm']);
  assert.deepEqual(Array.from(P.fanTokens({ fanPillShowIcon: false, fanPillShowLabel: false, fanPillShowRpm: false, fanPillTemperature: false }, 'cpu')), ['rotor']);
  assert.equal(P.fanDot({}, 'cpu'), 'lead');
  assert.equal(P.fanDot({}, 'gpu'), 'trail');
  assert.equal(P.fanDot({ fanPillMirrorStyle: 'icons' }, 'gpu'), 'lead');
  assert.equal(P.fanDot({ fanPillShowRpm: false }, 'cpu'), 'none');
  assert.equal(P.fanDot({ fanPillSeparator: 'none' }, 'cpu'), 'none');
  assert.equal(P.fanDot({ fanPillSeparator: 'boxes' }, 'cpu'), 'none');
  assert.equal(P.fanMirrorOrder({}, 'gpu'), true);
  assert.equal(P.fanMirrorIcons({}, 'gpu'), true);
  assert.equal(P.fanMirrorOrder({ fanPillMirrorStyle: 'icons' }, 'gpu'), false);
  assert.equal(P.fanMirrorIcons({ fanPillMirrorStyle: 'icons' }, 'gpu'), true);
  assert.equal(P.fanMirrorOrder({ fanPillMirrorStyle: 'order' }, 'gpu'), true);
  assert.equal(P.fanMirrorIcons({ fanPillMirrorStyle: 'order' }, 'gpu'), false);
  assert.deepEqual(JSON.parse(JSON.stringify(P.fanGroups({}, 'cpu'))), [['rotor','label'],['rpm','unit'],['temp']]);
  assert.deepEqual(JSON.parse(JSON.stringify(P.fanGroups({}, 'gpu'))), [['temp'],['rpm','unit'],['label','rotor']]);
});

test('temperature unit converts and never invents a reading', () => {
  const P = presentation();
  assert.equal(P.tempText(57, {}, true), '57\u00b0C');
  assert.equal(P.tempText(57, { temperatureUnit: 'F' }, true), '135\u00b0F');
  assert.equal(P.tempText(0, { temperatureUnit: 'F' }, false), '32\u00b0');
  assert.equal(P.tempText(-1, {}, true), '\u2013');
  assert.equal(P.tempText(null, {}, true), '\u2013');
  assert.equal(P.options({ temperatureUnit: 'K' }, false).temperatureUnit, 'C');
  assert.equal(P.tempUnitLabel({ temperatureUnit: 'F' }), '\u00b0F');
});

test('auto-hide uses real readings only and has hysteresis', () => {
  const P = presentation();
  assert.equal(P.fanHidden(false, {}, 0, 40), false);
  assert.equal(P.fanHidden(false, { fanPillAutoHide: 'idle' }, 0, 40), true);
  assert.equal(P.fanHidden(true, { fanPillAutoHide: 'idle' }, 900, 40), false);
  assert.equal(P.fanHidden(false, { fanPillAutoHide: 'idle' }, null, 40), false);
  assert.equal(P.fanHidden(false, { fanPillAutoHide: 'idle' }, -1, 40), false);
  assert.equal(P.fanHidden(true, { fanPillAutoHide: 'idle' }, null, 40), true, 'a one-poll gap keeps the state');
  assert.equal(P.fanReadingKnown({ fanPillAutoHide: 'idle' }, null, 40), false);
  assert.equal(P.fanReadingKnown({ fanPillAutoHide: 'cool' }, null, 40), true);
  const cool = { fanPillAutoHide: 'cool', fanPillHideBelow: 55 };
  assert.equal(P.fanHidden(false, cool, 1200, 54), true);
  assert.equal(P.fanHidden(true, cool, 1200, 56), true);
  assert.equal(P.fanHidden(true, cool, 1200, 58), false);
  assert.equal(P.fanHidden(false, cool, 1200, 56), false);
  assert.equal(P.fanHidden(false, cool, 1200, null), false);
  assert.equal(P.options({ fanPillHideBelow: 5 }, false).fanPillHideBelow, 30);
});

test('mode chip extras show only what is known', () => {
  const P = presentation();
  assert.equal(P.modeExtra({}, 42, 'efficient'), '');
  assert.equal(P.modeExtra({ barModeExtra: 'watts' }, 42.4, 'efficient'), '42 W');
  assert.equal(P.modeExtra({ barModeExtra: 'turbo' }, 42, 'off'), 'Turbo off');
  assert.equal(P.modeExtra({ barModeExtra: 'both' }, 42, 'full'), 'Full \u00b7 42 W');
  assert.equal(P.modeExtra({ barModeExtra: 'both' }, null, 'efficient'), 'Efficient');
  assert.equal(P.modeExtra({ barModeExtra: 'watts' }, null, 'efficient'), '');
  assert.equal(P.modeExtra({ barModeExtra: 'both' }, 0, undefined), '');
});

test('trend lines handle short, flat and noisy data', () => {
  const P = presentation();
  assert.equal(P.sparkPath(P.sparkPoints([], 50, 14, 2, 2)), '');
  assert.equal(P.sparkPath(P.sparkPoints([50], 50, 14, 2, 2)), '');
  const flat = P.sparkPoints([60, 60, 60, 60], 60, 20, 2, 2);
  assert.equal(flat.length, 4);
  assert.ok(flat.every(p => Math.abs(p[1] - 10) < 0.01), 'flat data sits mid-box');
  const noisy = P.sparkPoints([50, 70, 50, 70, 50], 80, 20, 2, 2);
  assert.ok(noisy.every(p => p[1] >= 2 - 0.01 && p[1] <= 18 + 0.01), 'stays inside the box');
  assert.ok(P.sparkPath(noisy).startsWith('M0.0'));
  assert.equal(P.options({ fanPillTrend: true }, false).fanPillTrend, true);
  assert.equal(P.options({}, false).fanPillTrend, false);
  assert.deepEqual(JSON.parse(JSON.stringify(P.fanGroups({ fanPillTrend: true }, 'cpu'))).pop(), ['trend']);
});

test('usage text and the dial progress never invent a reading', () => {
  const P = presentation();
  assert.equal(P.usageText(36.6), '37%');
  assert.equal(P.usageText(0), '0%');
  assert.equal(P.usageText(140), '100%');
  for (const value of [null, undefined, -3, NaN, '50']) assert.equal(P.usageText(value), '\u2013');
  assert.deepEqual(Array.from(P.fanTokens({ fanPillShowUsage: true }, 'cpu')), ['rotor', 'label', 'rpm', 'unit', 'temp', 'usage']);
  assert.deepEqual(Array.from(P.fanTokens({ fanPillShowUsage: true }, 'gpu')), ['usage', 'temp', 'rpm', 'unit', 'label', 'rotor']);
  assert.equal(P.rpmProgress(0), 0);
  assert.equal(P.rpmProgress(null), 0);
  assert.equal(P.rpmProgress(-10), 0);
  assert.equal(P.rpmProgress(3000), 0.5);
  assert.equal(P.rpmProgress(9000), 1);
});

test('thermal events are debounced, edge-triggered and ignore unknown readings', () => {
  const P = presentation();
  const run = (series, wall) => {
    let state = null, out = [];
    for (const r of series) { const res = P.thermalEvents(state, r, wall); state = res.state; out.push(...JSON.parse(JSON.stringify(res.events))); }
    return out;
  };
  const cpu = (temp, rpm) => ({ cpu: { temp, rpm }, gpu: { temp: 50, rpm: 1000 } });
  // One hot sample is noise; two in a row is real; it fires once, not every sample.
  assert.deepEqual(run([cpu(83, 1000)], 85), []);
  assert.deepEqual(run([cpu(83, 1000), cpu(83, 1000), cpu(83, 1000), cpu(82, 1000)], 85).map(e => e.kind), ['hot']);
  // Reaching the limit adds a limit event; cooling far enough emits cooled exactly once.
  const kinds = run([cpu(84, 0), cpu(84, 0), cpu(85, 0), cpu(85, 0), cpu(80, 0), cpu(70, 0), cpu(70, 0)], 85).map(e => e.kind);
  assert.deepEqual(kinds, ['hot', 'limit', 'cooled']);
  // Hysteresis: dropping to 77 (8 below) is not yet cooled.
  assert.deepEqual(run([cpu(83, 0), cpu(83, 0), cpu(77, 0), cpu(77, 0)], 85).map(e => e.kind), ['hot']);
  // Unknown readings neither fire nor clear anything.
  assert.deepEqual(run([cpu(83, 0), cpu(null, 0), cpu(83, 0)], 85).map(e => e.kind), ['hot']);
  assert.deepEqual(run([cpu(83, 0), cpu(83, 0), cpu(null, 0), cpu(NaN, 0), cpu(null, 0)], 85).map(e => e.kind), ['hot']);
  // The 90 degree wall shifts the thresholds.
  assert.deepEqual(run([cpu(84, 0), cpu(84, 0)], 90), []);
  assert.deepEqual(run([cpu(88, 0), cpu(88, 0)], 90).map(e => e.kind), ['hot']);
  // Fan maxed, per device, with hysteresis.
  const fan = (rpm) => ({ cpu: { temp: 50, rpm: 1000 }, gpu: { temp: 50, rpm } });
  const fanEvents = run([fan(5300), fan(5300), fan(5300), fan(4500), fan(5300), fan(3000), fan(5300), fan(5300)], 85);
  assert.deepEqual(fanEvents.map(e => e.kind + ':' + e.device), ['fan:gpu', 'fan:gpu']);
  assert.equal(P.eventText({ kind: 'hot', device: 'cpu', temp: 84 }, {}), 'CPU hot \u00b7 84\u00b0C');
  assert.equal(P.eventText({ kind: 'hot', device: 'gpu', temp: 84 }, { temperatureUnit: 'F' }), 'GPU hot \u00b7 183\u00b0F');
  assert.equal(P.eventText({ kind: 'cooled', device: 'cpu' }, {}), 'CPU cooled down');
  assert.equal(P.eventGlyph('hot'), 'flame');
  assert.equal(P.eventGlyph('cooled'), 'check');
  assert.equal(P.options({}, false).alerts, 'both');
  assert.equal(P.options({ alerts: 'x' }, false).alerts, 'both');
});

test('separator dots go between every pair of adjacent data groups', () => {
  const P = presentation();
  const shape = (src, dev) => JSON.parse(JSON.stringify(P.fanLayout(src, dev))).map(e => e.dot ? '.' : e.tokens.join('+')).join(' ');
  assert.equal(shape({}, 'cpu'), 'rotor+label rpm+unit . temp');
  assert.equal(shape({}, 'gpu'), 'temp . rpm+unit label+rotor');
  assert.equal(shape({ fanPillShowUsage: true, fanPillTrend: true }, 'cpu'), 'rotor+label rpm+unit . temp . usage . trend');
  assert.equal(shape({ fanPillShowUsage: true, fanPillTrend: true }, 'gpu'), 'trend . usage . temp . rpm+unit label+rotor');
  assert.equal(shape({ fanPillSeparator: 'boxes', fanPillShowUsage: true }, 'cpu'), 'rotor+label rpm+unit temp usage');
  assert.equal(shape({ fanPillSeparator: 'none', fanPillShowUsage: true }, 'cpu'), 'rotor+label rpm+unit temp usage');
  assert.equal(shape({ fanPillShowIcon: false, fanPillShowLabel: false }, 'cpu'), 'rpm+unit . temp');
  assert.equal(shape({ fanPillShowRpm: false, fanPillTemperature: false }, 'cpu'), 'rotor+label');
});
