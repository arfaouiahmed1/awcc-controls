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

test('absent options follow the host without mutating the source', () => {
  const p = presentation(), source = Object.freeze({});
  const a = p.options(source, true);
  assert.equal(a.densityMode, 'host');
  assert.equal(a.compact, true);
  assert.equal(a.mainReading, 'temperature');
  assert.equal(a.typeEmphasis, 'expressive');
  assert.equal(a.panelWidth, 900);
  assert.equal(a.desktopMotionMode, 'follow');
  assert.equal(p.options(null, false).compact, false);
  assert.deepEqual(source, {});
});
test('legacy density and existing visibility meanings survive new options', () => {
  const p = presentation();
  assert.equal(p.options({compactDensity:'compact'}, false).compact, true);
  assert.equal(p.options({compactDensity:'comfortable'}, true).compact, false);
  assert.equal(p.options({densityMode:'host',compactDensity:'compact'}, false).compact, false);
  assert.equal(p.options({showTurboChip:false}, false).showTurboChip, false);
  assert.equal(p.options({showTurboChip:false}, false).showTurboControls, true);
  const a = p.options({showTurboControls:false,showTccChip:false,showPowerLine:false,showGpuUtilization:false,showEyebrow:false,showStatusBadge:false,desktopShowTemperature:false}, false);
  for (const key of ['showTurboControls','showTccChip','showPowerLine','showGpuUtilization','showEyebrow','showStatusBadge','desktopShowTemperature']) assert.equal(a[key],false,key);
});
test('invalid persisted values are bounded without coercing null or strings', () => {
  const p = presentation();
  for (const [source, width, size, opacity] of [
    [{panelWidth:-1,barPillTextSize:1,desktopBackgroundOpacity:-1},740,75,0],
    [{panelWidth:99999,barPillTextSize:999,desktopBackgroundOpacity:999},960,150,100],
    [{panelWidth:null,barPillTextSize:'120',desktopBackgroundOpacity:NaN},900,100,80],
    [{panelWidth:Infinity,barPillTextSize:undefined,desktopBackgroundOpacity:Infinity},900,100,80]
  ]) {
    const a=p.options(source,false);
    assert.equal(a.panelWidth,width);assert.equal(a.barPillTextSize,size);assert.equal(a.desktopBackgroundOpacity,opacity);
  }
  const a=p.options({mainReading:'bogus',typeEmphasis:'bogus',motionMode:'bogus',accentRole:'bogus',barDisplay:'bogus',desktopFanAccent:'bogus',desktopMotionMode:'bogus',showPowerLine:'false'},false);
  assert.equal(a.mainReading,'temperature');assert.equal(a.typeEmphasis,'expressive');assert.equal(a.motionMode,'normal');
  assert.equal(a.accentRole,'primary');assert.equal(a.desktopFanAccent,'primary');assert.equal(a.barDisplay,'icon_and_text');assert.equal(a.desktopMotionMode,'follow');assert.equal(a.showPowerLine,true);
});
test('explicit appearance options do not rewrite the hardware policy', () => {
  const p=presentation(),source=Object.freeze({mainReading:'rpm',typeEmphasis:'restrained',accentRole:'tertiary',motionMode:'reduced',desktopMotionMode:'reduced',densityMode:'comfortable',barDisplay:'text_only',turbo:'full'});
  const a=p.options(source,true);
  assert.equal(a.mainReading,'rpm');assert.equal(a.typeEmphasis,'restrained');assert.equal(a.accentRole,'tertiary');assert.equal(a.motionMode,'reduced');assert.equal(a.desktopMotionMode,'reduced');assert.equal(a.compact,false);assert.equal(a.barDisplay,'text_only');
  assert.equal(a.turbo,undefined);assert.equal(source.turbo,'full');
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
  assert.equal(P.fanDot({ fanPillShowSeparator: false }, 'cpu'), 'none');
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

test('rotor spin follows the option: opposite by default, shared direction or off', () => {
  const P = presentation();
  assert.equal(P.fanSpinSign({}, 'cpu'), -1);
  assert.equal(P.fanSpinSign({}, 'gpu'), 1);
  assert.equal(P.fanSpinSign({ fanPillSpinDirection: 'clockwise' }, 'cpu'), 1);
  assert.equal(P.fanSpinSign({ fanPillSpinDirection: 'counterclockwise' }, 'gpu'), -1);
  assert.equal(P.fanSpinSign({ fanPillSpinDirection: 'oppositeSwapped' }, 'cpu'), 1);
  assert.equal(P.fanSpinSign({ fanPillSpinDirection: 'oppositeSwapped' }, 'gpu'), -1);
  assert.equal(P.fanSpinSign({ fanPillSpin: false }, 'cpu'), 0);
});

test('icons instead of text is opt-in and separators resolve from the legacy dot flag', () => {
  const P = presentation();
  assert.equal(P.options({}, false).fanPillIcons, false);
  assert.equal(P.options({ fanPillIcons: true }, false).fanPillIcons, true);
  assert.equal(P.options({ fanPillShowSeparator: false }, false).fanPillSeparator, 'none');
  assert.equal(P.options({}, false).fanPillSeparator, 'dot');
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

test('heat level follows the live wall and treats unknown as calm', () => {
  const P = presentation();
  assert.equal(P.heatLevel(60, 85), 0);
  assert.equal(P.heatLevel(77, 85), 1);
  assert.equal(P.heatLevel(82, 85), 2);
  assert.equal(P.heatLevel(82, 90), 1);
  assert.equal(P.heatLevel(88, 90), 2);
  assert.equal(P.heatLevel(null, 85), 0);
  assert.equal(P.heatLevel(NaN, 85), 0);
  assert.equal(P.heatLevel(80, undefined), 1);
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
  assert.equal(P.options({}, false).fanPillHeat, false);
  assert.deepEqual(JSON.parse(JSON.stringify(P.fanGroups({ fanPillTrend: true }, 'cpu'))).pop(), ['trend']);
});

test('colour factors blend smoothly and honour which signals are on', () => {
  const P = presentation();
  assert.equal(P.heatFactor(60, 85), 0);
  assert.ok(P.heatFactor(75, 85) > 0.3 && P.heatFactor(75, 85) < 0.8);
  assert.equal(P.heatFactor(82, 85), 1);
  assert.equal(P.heatFactor(null, 85), 0);
  assert.equal(P.speedFactor(1000), 0);
  assert.ok(P.speedFactor(4000) > 0.4 && P.speedFactor(4000) < 0.6);
  assert.equal(P.speedFactor(6000), 1);
  assert.equal(P.speedFactor(-1), 0);
  assert.equal(P.colorFactor({}, 84, 85, 6000), 0);
  assert.equal(P.colorFactor({ fanPillHeat: true }, 84, 85, 0), 1);
  assert.equal(P.colorFactor({ fanPillSpeedColor: true }, 40, 85, 6000), 1);
  assert.equal(P.colorFactor({ fanPillHeat: true, fanPillSpeedColor: true }, 60, 85, 3000), P.speedFactor(3000));
  assert.equal(P.options({}, false).fanPillSpeedColor, false);
});

test('usage, ambient effect and signal strength', () => {
  const P = presentation();
  assert.equal(P.options({}, false).fanPillShowUsage, false);
  assert.equal(P.options({ fanPillShowUsage: true }, false).fanPillShowUsage, true);
  assert.equal(P.options({}, false).fanPillEffect, 'both');
  assert.equal(P.options({ fanPillEffect: 'wind' }, false).fanPillEffect, 'wind');
  assert.equal(P.options({ fanPillEffect: 'fire' }, false).fanPillEffect, 'fire');
  assert.equal(P.options({ fanPillEffect: 'fire_wind' }, false).fanPillEffect, 'fire_wind');
  assert.equal(P.options({ fanPillEffect: 'ice' }, false).fanPillEffect, 'both');
  assert.equal(P.effectHasWind('fire_wind'), true);
  assert.equal(P.effectHasFire('fire_wind'), true);
  assert.equal(P.effectHasLava('fire_wind'), false);
  assert.equal(P.effectHasWind('both'), true);
  assert.equal(P.effectHasLava('both'), true);
  assert.equal(P.effectHasFire('both'), false);
  assert.deepEqual(Array.from(P.fanTokens({ fanPillShowUsage: true }, 'cpu')), ['rotor', 'label', 'rpm', 'unit', 'temp', 'usage']);
  assert.deepEqual(Array.from(P.fanTokens({ fanPillShowUsage: true }, 'gpu')), ['usage', 'temp', 'rpm', 'unit', 'label', 'rotor']);
  assert.equal(P.usageText(36.6), '37%');
  assert.equal(P.usageText(0), '0%');
  assert.equal(P.usageText(140), '100%');
  assert.equal(P.usageText(null), '\u2013');
  assert.equal(P.usageText(-3), '\u2013');
  assert.equal(P.signalFactor(60, 85, 1000), 0);
  assert.equal(P.signalFactor(84, 85, 1000), 1);
  assert.equal(P.signalFactor(60, 85, 6000), 1);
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

test('wind and lava only appear when there is a reason', () => {
  const P = presentation();
  assert.equal(P.windLevel(0), 0);
  assert.equal(P.windLevel(1500), 0);
  assert.equal(P.windLevel(3500), 0);
  assert.ok(P.windLevel(4500) > 0.35 && P.windLevel(4500) < 0.45);
  assert.equal(P.windLevel(6000), 1);
  assert.equal(P.windLevel(-1), 0);
  assert.equal(P.windLevel(null), 0);
  assert.equal(P.lavaLevel(60, 85), 0);
  assert.equal(P.lavaLevel(73, 85), 0);
  assert.ok(P.lavaLevel(78, 85) > 0.5 && P.lavaLevel(78, 85) < 0.7);
  assert.equal(P.lavaLevel(82, 85), 1);
  assert.ok(Math.abs(P.lavaLevel(80, 90) - 2 / 9) < 1e-9);
  assert.equal(P.lavaLevel(null, 85), 0);
});

test('subtle ambient mode, rpmProgress and new desktop/panel appearance defaults', () => {
  const P = presentation();
  const defaults = P.options({}, false);
  assert.equal(defaults.ambientMode, 'reactive');
  assert.equal(defaults.desktopMainReading, 'rpm');
  assert.equal(defaults.desktopAmbient, 'follow');
  assert.equal(defaults.desktopShowTrend, true);
  assert.equal(defaults.desktopShowChip, false);
  assert.equal(defaults.desktopThermalTint, true);
  assert.equal(defaults.desktopClickAction, 'panel');
  assert.equal(defaults.panelAmbient, true);

  // Invalid choices fall back safely.
  const bogus = P.options({ ambientMode: 'wild', desktopMainReading: 'watts', desktopAmbient: 'ice', desktopClickAction: 'reboot', panelAmbient: 'no' }, false);
  assert.equal(bogus.ambientMode, 'reactive');
  assert.equal(bogus.desktopMainReading, 'rpm');
  assert.equal(bogus.desktopAmbient, 'follow');
  assert.equal(bogus.desktopClickAction, 'panel');
  assert.equal(bogus.panelAmbient, true);

  // Reactive mode preserves strict thresholds; subtle mode gives a gentle presence during everyday spinning/warmth.
  assert.equal(P.effectiveWindLevel({}, 2000), 0);
  assert.equal(P.effectiveWindLevel({ ambientMode: 'subtle' }, 0), 0);
  assert.equal(P.effectiveWindLevel({ ambientMode: 'subtle' }, 600), 0);
  assert.ok(P.effectiveWindLevel({ ambientMode: 'subtle' }, 2200) > 0.1 && P.effectiveWindLevel({ ambientMode: 'subtle' }, 2200) < 0.35);
  assert.equal(P.effectiveWindLevel({ ambientMode: 'subtle' }, 6000), 1);
  assert.equal(P.effectiveWindLevel({ ambientMode: 'subtle' }, null), 0);

  assert.equal(P.effectiveLavaLevel({}, 62, 85), 0);
  assert.ok(P.effectiveLavaLevel({ ambientMode: 'subtle' }, 62, 85) > 0.1 && P.effectiveLavaLevel({ ambientMode: 'subtle' }, 62, 85) < 0.31);
  assert.equal(P.effectiveLavaLevel({ ambientMode: 'subtle' }, 40, 85), 0);
  assert.equal(P.effectiveLavaLevel({ ambientMode: 'subtle' }, 82, 85), 1);
  assert.equal(P.effectiveLavaLevel({ ambientMode: 'subtle' }, null, 85), 0);

  // Tachometer RPM progress stays bounded in [0, 1] and never invents non-zero on unknown readings.
  assert.equal(P.rpmProgress(0), 0);
  assert.equal(P.rpmProgress(null), 0);
  assert.equal(P.rpmProgress(-10), 0);
  assert.equal(P.rpmProgress(3000), 0.5);
  assert.equal(P.rpmProgress(6000), 1);
  assert.equal(P.rpmProgress(9000), 1);

  // Desktop ambient resolution honours "follow" or explicit overrides.
  assert.equal(P.resolvedDesktopEffect({ fanPillEffect: 'wind', desktopAmbient: 'follow' }), 'wind');
  assert.equal(P.resolvedDesktopEffect({ fanPillEffect: 'both', desktopAmbient: 'lava' }), 'lava');
  assert.equal(P.resolvedDesktopEffect({ fanPillEffect: 'both', desktopAmbient: 'off' }), 'off');
});
