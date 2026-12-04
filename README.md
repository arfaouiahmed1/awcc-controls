# Dux Dell G15 controls

Native Dux controls for the Dell G15 5520. The panel, desktop tachometers and optional bar fans share one managed daemon and the existing guarded `~/.local/bin/dell-g15-mode` backend.

## Current source and installed packages

Discover the active immutable release paths from the installed plugin manifests; historical deployment records below describe the initial 0.5.0 release. The CPU startup guard, governor audit, update/recovery procedure and remaining limits are documented in [docs/boot-policy.md](docs/boot-policy.md).

- One connected CPU/GPU deck retains sensor selection across refreshes. Heavy Google Sans Flex sensor labels contrast with light, tabular readouts; numbers change directly, never through invented intermediate readings.
- Settings live in the Dux Settings app, not in the thermal popout. Panel, Desktop, Bar and Motion categories explain each choice and show previews. Edits update already-open surfaces; opening or navigating settings saves nothing.
- Existing compact density is retained; new installations follow Dux. Temperature/RPM emphasis, expressive/restrained type, independent desktop motion and manual turbo-control visibility have separate preferences. The legacy turbo-status setting still means status visibility, not controls.
- Selecting **Custom** applies your saved CPU limits right away (40 W / 85 °C the first time). While Custom is active, two sliders set a 15–50 W ceiling and 65–90 °C target (hardware may narrow it); **Apply** appears once you change one, and closing the popup discards an unapplied draft. Entry uses real firmware Custom and Efficient turbo; Off/Efficient retain limits. Saved values survive preset changes but boot always selects Balanced/Efficient. The target controls throttling and can briefly overshoot. Requested **Custom cap**, actual **Adaptive limit**, and measured **Package** draw have separate readouts. See [verification and recovery](docs/custom-thermal-controls-verification.md).
- GPU utilization, power and VRAM remain read-only measurements. CPU policy is managed by the verified backend and adaptive governor; the TCC target is 85 °C for Off/Efficient and 90 °C for Full. GPU clocks/power and undervolting are not managed.
- G-Mode engages on selection, and from Custom it goes through Balanced first. Full turbo is disabled outside confirmed G-Mode and rejected again after the coordinator's fresh pre-action read. Off/Efficient remain usable in G-Mode.
- Separate CPU/GPU desktop fans use the composite `desktop` surface. In **Settings → Plugins → Dell G15 Controls**, press **Add CPU and GPU fans** once. The action is idempotent; defaults put them near opposite bottom corners. Move/resize them in Dux's desktop editor; each instance has sensor, temperature, accent, opacity and paused-motion settings.
- Optional bar fans mirror reading groups for GPU, never the number/unit order. Each opens a panel anchored to that fan. Auto-hidden fans retain a telemetry lease so they can return; other hidden surfaces release theirs. Right-click is inert. Dell G15 Controls must be enabled.
- Hidden fan surfaces release their telemetry subscriptions. Visible fans share one 2-second full read; open panels alone use 3 seconds; with neither, the daemon reads identity only every 30 seconds. There is no per-widget subprocess.
- Zero RPM is real; null, invalid, stale, future and failed readings show unavailable. Local pause and Dux reduced motion stop fan animation. Classic styling, system fonts, density and theme remain host-owned.

## Source map

- `plugin/runtime/{DellRuntime.qml,State.js}`: managed lifecycle, polling, serialized/coalesced actions and verified read-back.
- `plugin/Model.js`: freshness, sensor and metric validation.
- `plugin/DellG15.qml`: compact bar pill and revisioned, live-bound panel loader.
- `plugin/Presentation.js`: bounded appearance preferences and truthful finite-number labels.
- `plugin/ui/{DellPanel,DellThermalDeck,DellInstrument,DellFanDial,DellTurboControl}.qml`: connected instrument and guarded native controls.
- `plugin/ui/{DellSettingsView,DellSettingRow}.qml`: shared explained settings, native controls and live miniature previews.
- `plugin/{DesktopFan,DellSettings}.qml`: independent desktop instances and permission-aware settings wrapper.
- `fan-widgets/{dellCpuFan,dellGpuFan,dellFanCommon}`: thin CPU/GPU entries with a shared pill implementation.
- `plugin/assets/`, `plugin/fonts/`: retained user-owned artwork and fonts. Legacy hero/card files are retained but not mounted in the new panel.

## Verification

```bash
node --test tests/*.test.cjs
python3 tests/backend_gpu.py
python3 tests/backend_cpu.py
python3 -m unittest discover -s tests -p 'test_*.py'
python3 tests/smoke.py
python3 tests/smoke.py --startup
python3 tests/smoke.py --runtime
python3 tests/smoke.py --custom-policy
python3 tests/smoke.py --custom-lifecycle
python3 tests/smoke.py --presentation
python3 tests/smoke.py --followups
python3 tests/smoke.py --fans
python3 tests/smoke.py --fanchips
python3 tests/smoke.py --upgrade
python3 tests/smoke.py --thermal-deck
python3 tests/smoke.py --settings-deck
python3 tests/smoke.py --settings-matrix
python3 tests/smoke.py --vertical-bar
python3 tests/smoke.py --interaction
python3 tests/smoke.py --fan-options
python3 tests/ipc.py
python3 tests/smoke.py --presentation --visual
python3 tests/smoke.py --fans --visual
python3 tests/smoke.py --gallery --visual
DELL_REVIEW_CASE=slider python3 tests/smoke.py --review-edges
DELL_REVIEW_CASE=miniature python3 tests/smoke.py --review-edges
DELL_REVIEW_CASE=motion python3 tests/smoke.py --review-edges
```

Smoke/IPC fixtures use an inert executable; UI fixtures have isolated XDG config/cache/state. GPU tests extract only the telemetry functions' AST, with inert subprocesses and a temporary cache. No real Dell action, stress test or sysfs write is part of verification. All visual fixture readings are explicitly test-only, never production fallback values. Native screenshots are saved in `/tmp/opencode/dell-thermal-deck/`; this folder is temporary.

## Install / update

The approved Custom release is main 0.6.2 and fan bundles 1.3.2. Discover their active immutable URLs from the installed manifests; historical directory names are retained. Deploy the complete matching runtime/UI/backend closure, including `CustomPolicy.js` in each local fan-panel bundle. The old presentation-only deployment record is historical. Current acceptance, backups and rollback are in [docs/custom-thermal-controls-verification.md](docs/custom-thermal-controls-verification.md).

For future updates, discover the active manifest paths instead of editing the retained inactive top-level QML. Back up the loaded Dell directories and current configuration first. Rescan only the Dell IDs; no shell restart is needed. Do not create duplicate plugin-ID directories or restore old settings over current values.

Preserve the live bar order and each entry's enablement at deployment time. Both fan entries were enabled when this implementation began; historical disabled defaults are not permission to disable them.

## Safety and recovery

Opening the panel and adding desktop fans only reads hardware. Deliberate hardware actions have deadlines, are serialized with the governor, are followed by read-back, and are never retried automatically. New boots establish Balanced/Efficient after AWCC is listening. Presets retain Battery Saver/Quiet → Off, Balanced/Performance → Efficient, G-Mode → Full; leaving G-Mode restores the previous normal preset. TCC is 85 °C for preset Off/Efficient, the requested target for managed Custom, and 90 °C for Full. Existing keyboard shortcuts and NVIDIA routing are unchanged. See the [startup-policy audit](docs/boot-policy.md) for boot ordering, fallback, recovery and verification limits.

Restore the backed-up Dell plugin directories and rescan to roll back UI changes. Restore the separately backed-up `dell-g15-mode` with its matching user service to roll back CPU policy. Do not restore whole settings files over newer user changes.

Current work and rulings: `docs/thermal-deck-native-progress.md`. Design: `docs/superpowers/specs/2026-11-13-thermal-deck-design.md`. Native verification: `docs/thermal-deck-native-verification.md`. Previous follow-up records and HTML verification do not verify this QML implementation.

## Preserved design reference

The approved concept and its design reasons remain in `docs/prototypes/dell-thermal-deck/`. Dated 2026 research, source links, reuse rights and local platform limitations remain in `research/expressive-2026/`. Native QML-specific findings, including variable-font measurement and fan-glyph rasterization, are recorded in `docs/thermal-deck-native-progress.md`; keep these distinctions when reusing the look.
