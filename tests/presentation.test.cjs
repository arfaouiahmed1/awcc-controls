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
const BOOL_ON = ['showLogo', 'fanAnimation','showPowerLine','showGpuUtilization','showTccChip','showBoardTemps','showCpuDetails','showIgpu','fanPillIgpu','showTurboControls','showTurboChip','showEyebrow',
  'showStatusBadge','osdEnabled','fanPillShowIcon','fanPillShowLabel','fanPillShowRpm','fanPillShowUnit','fanPillTemperature',
  'desktopShowTemperature','desktopShowTrend','fanPillMirrorGpu'];
const BOOL_OFF = ['fanPillShowUsage','fanPillTrend','fanPillIcons','desktopShowChip','fanPillMirrorCpu'];
const CHOICES = {
  accentRole: ['primary','secondary','tertiary'], mainReading: ['temperature','rpm'], panelGraph: ['temperature','rpm','off'], temperatureUnit: ['C','F'],
  densityMode: ['host','comfortable','compact'], typeEmphasis: ['expressive','restrained'],
  barDisplay: ['icon_and_text','icon_only','text_only'], barModeExtra: ['none','watts','turbo','both'], powerProfileSync: ['off','both','from_profile','to_profile'], onBatteryMode: ['off','battery','quiet','balanced'], onAcMode: ['off','quiet','balanced','performance'],
  fanPillTrendMetric: ['temperature','rpm'], fanPillMirrorStyle: ['full','icons','order'], fanPillSeparator: ['dot','boxes','none'],
  fanPillAccent: ['primary','secondary','tertiary'], fanPillAutoHide: ['off','idle','cool'],
  desktopMainReading: ['rpm','temperature'], desktopFanAccent: ['primary','secondary','tertiary'], desktopClickAction: ['panel','none']
};
const RANGES = {panelWidth: [740,960,900], barPillTextSize: [75,150,100], fanPillHideBelow: [30,80,55], desktopBackgroundOpacity: [0,100,80]};
const JUNK = [null, undefined, '', 'bogus', 1, -1, NaN, Infinity, {}, [], 'true'];

test('the key list matches exactly the settings the options read', () => {
  const p = presentation();
  const covered = ['deviceName', ...BOOL_ON, ...BOOL_OFF, ...Object.keys(CHOICES), ...Object.keys(RANGES)].sort();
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
test('the device name is cleaned, bounded and falls back to the detected model', () => {
  const p = presentation();
  assert.equal(p.options({}, false).deviceName, '');
  assert.equal(p.options({deviceName: '  My G15  '}, false).deviceName, 'My G15');
  assert.equal(p.options({deviceName: 'x'.repeat(80)}, false).deviceName.length, 32);
  assert.equal(p.options({deviceName: 'Bad\u0000\u001b[31mName\u202e'}, false).deviceName, 'Bad[31mName');
  for (const junk of [null, 42, {}, [], true]) assert.equal(p.options({deviceName: junk}, false).deviceName, '', String(junk));
  assert.equal(p.panelTitle({deviceName: 'Study laptop'}, 'Dell G15 5520'), 'Study laptop');
  assert.equal(p.panelTitle({deviceName: '   '}, 'Dell G15 5520'), 'Dell G15 5520');
  assert.equal(p.panelTitle({}, 'G15\u0007 5530'), 'G15 5530');
  assert.equal(p.panelTitle({}, 'y'.repeat(100)).length, 48);
  for (const missing of [null, undefined, '', '   ', 7]) assert.equal(p.panelTitle(null, missing), 'This laptop', String(missing));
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
    desktopThermalTint: true, alerts: 'both', turbo: 'full'};
  const source = Object.freeze(Object.assign({}, legacy));
  assert.deepEqual(JSON.parse(JSON.stringify(p.options(source, false))), JSON.parse(JSON.stringify(p.options({}, false))));
  assert.deepEqual(source, legacy, 'the stored object is not mutated');
  for (const name of ['heatFactor','speedFactor','colorFactor','signalFactor','windLevel','lavaLevel','fanSpinSign','desktopMotion','resolvedDesktopEffect','heatLevel','thermalEvents','eventText','eventGlyph'])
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
  assert.equal(P.rpmProgress(2000, 4000), 0.5);
  assert.equal(P.rpmProgress(3000, 0), 0.5);
  assert.equal(P.fanPercent(2150, 4300), 50);
  assert.deepEqual([0, 5, 6, 11, 12, 18, 60].map(P.smoothRadius), [0, 0, 1, 1, 2, 3, 3]);
  // Six points (the first minute) are drawn raw: the line spans the full range, not a flattened average.
  const early = P.sparkPoints([60, 50, 50, 50, 50, 50], 50, 20, 0, 0, 1).map(p => p[1]);
  assert.equal(Math.max(...early) - Math.min(...early), 20);
  assert.equal(P.fanPercent(0, 4000), 0);
  assert.equal(P.fanPercent(4600, 4300), 100);
  for (const [rpm, max] of [[null, 4000], [2000, null], [2000, 0], [-1, 4000], [NaN, 4000]]) assert.equal(P.fanPercent(rpm, max), null);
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

test('each thermal mode has its own colour role, unknown modes fall back to primary', () => {
  const p = presentation();
  const theme = {success: 'g', secondary: 's', primary: 'p', warning: 'o', tertiary: 't', error: 'r'};
  const tones = ['Battery Saver', 'Quiet', 'Balanced', 'Performance', 'Custom', 'G-Mode'].map(m => p.modeTone(m, theme));
  assert.deepEqual(tones, ['g', 's', 'p', 'o', 't', 'r']);
  assert.equal(p.modeTone('', theme), 'p');
  assert.equal(p.modeTone(undefined, theme), 'p');
  assert.equal(p.modeTone('Battery Saver', {primary: 'p'}), 'p', 'a theme without the role falls back to primary');
});

test('history caption says how far back the line goes and its range', () => {
  const P = presentation();
  const series = {times: [0, 60000], min: 52.4, max: 70.6};
  assert.equal(P.historyCaption(series, 'temperature', 12 * 60000, {}), '12 min \u00b7 52\u00b0\u201371\u00b0');
  assert.equal(P.historyCaption(series, 'temperature', 90 * 60000, {temperatureUnit: 'F'}), '30 min \u00b7 126\u00b0\u2013159\u00b0');
  assert.equal(P.historyCaption({times: [0], min: 1200, max: 2400}, 'rpm', 10000, {}), '1 min \u00b7 1200\u20132400 rpm');
  assert.equal(P.historyCaption(null, 'rpm', 0, {}), '');
});

test('history points share one scale, smooth single-step jitter once there is history, and skip gaps', () => {
  const P = presentation();
  const series = {times: [0, 10, 20, 30, 40], values: [44, 45, null, 44, 45]};
  const pts = JSON.parse(JSON.stringify(P.historyPoints(series, 100, 50, 40, 50, 0, 40)));
  assert.equal(pts.length, 4, 'the gap is skipped');
  assert.equal(pts[0][0], 0); assert.equal(pts[3][0], 100);
  const long = {times: [...Array(24).keys()].map(i => i * 10), values: [...Array(24).keys()].map(i => 44 + i % 2)};
  const ys = JSON.parse(JSON.stringify(P.historyPoints(long, 100, 50, 40, 50, 0, 230))).slice(3, -3).map(p => p[1]);
  assert.ok(Math.max(...ys) - Math.min(...ys) < 2, 'a 1-degree wiggle is smoothed flat: ' + ys);
  assert.deepEqual(JSON.parse(JSON.stringify(P.historyPoints(null, 1, 1, 0, 1, 0, 1))), []);
});

test('graphs use a fixed scale: 0-100% of the fan max, and at least 30 to the temp wall', () => {
  const P = presentation();
  const fan = P.graphScale('rpm', [0, 0, 0], 4000, 80, {});
  assert.deepEqual([fan.lo, fan.hi, fan.loLabel, fan.hiLabel], [0, 4000, '0%', '100%']);
  assert.equal(P.graphScale('rpm', [7000], 0, 80, {}).hi, 7000, 'no known max: the scale grows to fit');
  const temp = P.graphScale('temperature', [52, 61], 0, 85, {});
  assert.deepEqual([temp.lo, temp.hi], [30, 85]);
  assert.deepEqual([P.graphScale('temperature', [24, 97], 0, 85, {}).lo, P.graphScale('temperature', [24, 97], 0, 85, {}).hi], [24, 97]);
  assert.equal(P.historyCaption({times: [0], min: 0, max: 0}, 'rpm', 120000, {}), '2 min · stopped');
});

test('the header status drops what it does not know', () => {
  const P = presentation();
  assert.equal(P.headerStatus('Balanced', 24.6, 18, {available: true, level: 80, pluggedIn: true, charging: true}), 'Balanced \u00b7 43 W \u00b7 Charging 80%');
  assert.equal(P.headerStatus('Quiet', 9.2, null, {available: true, level: 64, pluggedIn: false}), 'Quiet \u00b7 9 W \u00b7 Battery 64%');
  assert.equal(P.headerStatus('Quiet', null, null, {available: true, level: 90, pluggedIn: true, charging: false}), 'Quiet \u00b7 Plugged in');
  assert.equal(P.headerStatus('', null, null, {available: false}), '');
});
