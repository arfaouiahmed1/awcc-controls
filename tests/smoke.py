"""Hidden Wayland QML smoke test, with isolated settings and an inert CLI boundary."""
from pathlib import Path
import json
import os
import shutil
import subprocess
import tempfile
import sys
from smoke_checks import assert_runtime_clean, assert_calls

project = Path(__file__).resolve().parents[1]
package = Path(os.environ['DELL_TEST_PACKAGE']) if os.environ.get('DELL_TEST_PACKAGE') else None
plugin_source = package / 'Dell' if package else project / 'plugin'
fan_source = package / 'fans' if package else project / 'fan-widgets'
package_warm = "--package-warm" in sys.argv
custom_lifecycle = "--custom-lifecycle" in sys.argv
custom_policy = "--custom-policy" in sys.argv
startup = "--startup" in sys.argv
presentation = "--presentation" in sys.argv
runtime = "--runtime" in sys.argv
visual = "--visual" in sys.argv
upgrade = "--upgrade" in sys.argv
fan_options = "--fan-options" in sys.argv
fanchips = "--fanchips" in sys.argv or fan_options
followups = "--followups" in sys.argv
fans = "--fans" in sys.argv
thermal_deck = "--thermal-deck" in sys.argv
settings_deck = "--settings-deck" in sys.argv
interaction = "--interaction" in sys.argv
gallery = "--gallery" in sys.argv
vertical_bar = "--vertical-bar" in sys.argv
settings_matrix = "--settings-matrix" in sys.argv
review_edges = "--review-edges" in sys.argv
ambient_showcase = "--ambient-showcase" in sys.argv
visual_audit = "--visual-audit" in sys.argv
# The shell's runtime copy under /run/user can disappear on restart; fall back to the canonical shell source.
candidates = (Path("/run/user/1000/dms-shell/13e2e34644f9af14"),
              Path.home() / ".local/share/dux-shell/shell")
source = next((candidate for candidate in candidates if candidate.is_dir()), candidates[-1])
Path("/tmp/opencode").mkdir(parents=True, exist_ok=True)
with tempfile.TemporaryDirectory(prefix="dell-smoke-", dir="/tmp/opencode") as temporary:
    root = Path(temporary)
    if gallery:
        Path("/tmp/opencode/dell-thermal-deck").mkdir(parents=True, exist_ok=True)
    for directory in source.iterdir():
        if directory.is_dir():
            (root / directory.name).symlink_to(directory, target_is_directory=True)
    if upgrade:
        shutil.copytree(plugin_source, root / "Dell", ignore=shutil.ignore_patterns("DellPanel.qml", "DellMetricCard.qml"))
        (root / "Dell/DellG15.qml").write_text('import QtQuick\nimport "." as Local\nItem { property var shared: Local.DellService }\n')
    else:
        (root / "Dell").symlink_to(plugin_source, target_is_directory=True)
    if fanchips or fans or gallery or package_warm or custom_lifecycle or visual_audit:
        (root / "CpuFan").symlink_to(fan_source / "dellCpuFan", target_is_directory=True)
        (root / "GpuFan").symlink_to(fan_source / "dellGpuFan", target_is_directory=True)
        if custom_lifecycle:
            # Give the retained fan panel its own real import directory, matching installed bundles.
            shutil.copytree(fan_source / "dellFanCommon", root / "dellFanCommon")
            if not (root / "dellFanCommon/CustomPolicy.js").exists():
                shutil.copy2(plugin_source / "CustomPolicy.js",root / "dellFanCommon/CustomPolicy.js")
        else:
            (root / "dellFanCommon").symlink_to(fan_source / "dellFanCommon", target_is_directory=True)
        (root / "dellCpuFan").symlink_to(fan_source / "dellCpuFan", target_is_directory=True)
    qml = "tests/vertical-bar.qml" if vertical_bar else "tests/native-visuals.qml" if gallery else "tests/interaction.qml" if interaction else "tests/thermal-deck.qml" if thermal_deck else "tests/settings-deck.qml" if settings_deck else "tests/fan-surfaces.qml" if fans else "tests/followups.qml" if followups else "tests/fanchips.qml" if fanchips else "tests/startup.qml" if startup else "tests/upgrade.qml" if upgrade else "tests/runtime.qml" if runtime else "tests/presentation.qml" if presentation else "tests/smoke.qml"
    if package_warm:
        installed = next(path for path in (Path.home()/'.config/dms/plugins').glob('*/plugin.json')
                         if json.loads(path.read_text()).get('id') == 'dellG15')
        daemon = json.loads(installed.read_text())['components']['daemon']
        shutil.copytree((installed.parent/daemon).resolve().parent.parent,root/'Old')
        qml = "tests/package-warm.qml"
    if custom_lifecycle:
        qml = "tests/custom-lifecycle.qml"
    if custom_policy:
        qml = "tests/custom-policy.qml"
    if fan_options:
        qml = "tests/fan-options.qml"
    if settings_matrix:
        qml = "tests/settings-matrix.qml"
    if review_edges:
        qml = "tests/review-edges.qml"
    if ambient_showcase:
        qml = "tests/ambient-showcase.qml"
    if visual_audit:
        qml = "tests/visual-audit-matrix.qml"
    shutil.copyfile(project / qml, root / "shell.qml")
    backend = root / "fake-backend"
    shutil.copyfile(project / "tests/fake_backend.py", backend)
    backend.chmod(0o700)
    config = root / "config/dms"
    config.mkdir(parents=True)
    settings = {"generateThemeAtStartup": False, "runDmsMatugenTemplates": False, "runUserMatugenTemplates": False}
    if visual:
        live_settings = json.loads((Path.home() / ".config/dms/settings.json").read_text())
        for key in ("currentThemeName", "currentThemeCategory", "interfaceStyle", "fontFamily", "displayFontFamily"):
            if key in live_settings:
                settings[key] = live_settings[key]
    (config / "settings.json").write_text(json.dumps(settings))
    # A real local image, not a synthetic hardware reading. Keep all session writes isolated.
    wallpaper = project / "plugin/assets/dell-g15.png"
    if visual:
        session = json.loads((Path.home() / ".local/state/dms/session.json").read_text())
        current_wallpaper = Path(session.get("wallpaperPath", ""))
        if current_wallpaper.is_file():
            wallpaper = current_wallpaper
    (root / "state/dms").mkdir(parents=True)
    (root / "state/dms/session.json").write_text(json.dumps({"wallpaperPath": str(wallpaper)}))
    env = dict(os.environ, QT_QPA_PLATFORM="wayland", QT_QPA_PLATFORMTHEME="", QT_QPA_PLATFORMTHEME_QT6="", QT_QUICK_BACKEND="software", XDG_CONFIG_HOME=str(root / "config"),
               XDG_CACHE_HOME=str(root / "cache"), XDG_STATE_HOME=str(root / "state"), DMS_DISABLE_MATUGEN="1",
                 DELL_TEST_DIR=str(root), DELL_TEST_BACKEND=str(backend), DELL_TEST_WALLPAPER=str(wallpaper), XDG_CURRENT_DESKTOP="DellOffscreenTest")
    if upgrade:
        env.update(DELL_UPGRADE_SCRIPT=str(project / "tests/upgrade_fixture.py"), DELL_UPGRADE_SOURCE=str(plugin_source), DELL_UPGRADE_DEST=str(root / "Dell"))
    if visual:
        env["DELL_TEST_VISUAL"] = "1"
        env["DELL_TEST_SCREENSHOT"] = "/tmp/opencode/dell-qml-dark.png"
        env["DELL_VISUAL_FONT_SCALE"] = str(live_settings.get("fontScale", 1))
        env.pop("QT_QUICK_BACKEND", None)
        palette = Path.home() / ".cache/dms/dms-colors.json"
        (root / "cache/dms").mkdir(parents=True)
        shutil.copyfile(palette, root / "cache/dms/dms-colors.json")
    for key in ("HYPRLAND_INSTANCE_SIGNATURE", "NIRI_SOCKET", "DISPLAY"):
        env.pop(key, None)
    if startup:
        env["PATH"] = "/nonexistent-dell-startup-fixture"
    result = subprocess.run(["/usr/bin/qs", "-p", str(root), "--no-color"], env=env, capture_output=True, text=True, timeout=(150 if fan_options else 25))
    output = result.stdout + result.stderr
    print(output)
    print("Runner exit:", result.returncode)
    if (root / "calls.jsonl").exists():
        print("Fixture calls:", (root / "calls.jsonl").read_text())
    assert result.returncode == 0 and "DELL_SMOKE_PASS" in output, "QML smoke test did not complete"
    assert "DELL_SMOKE_FAIL" not in output
    assert_runtime_clean(output)
    if custom_lifecycle or package_warm or custom_policy or presentation or upgrade or runtime or fanchips or followups or fans or thermal_deck or settings_deck or interaction or gallery or vertical_bar or settings_matrix or review_edges or ambient_showcase or visual_audit:
        calls = [json.loads(line) for line in (root / "calls.jsonl").read_text().splitlines()] if (root / "calls.jsonl").exists() else []
        if package_warm:
            mutations=[call for call in calls if call not in (["json"],["mode-json"])]
            assert mutations == [["custom","35","80"],["set","balanced"]], mutations
            for index,call in enumerate(calls):
                if call in mutations:
                    assert calls[index+1] == ["json"], "package action lacks read-back"
        elif custom_lifecycle or custom_policy or presentation or followups or vertical_bar or settings_matrix or review_edges or thermal_deck or settings_deck or interaction or gallery or ambient_showcase or visual_audit:
            assert_calls(calls)
        elif runtime:
            assert calls and all(call in (["json"], ["mode-json"]) for call in calls), "runtime fixture dispatched a mutation"
        elif fanchips:
            assert all(call in (["json"], ["mode-json"]) for call in calls), "fan chips dispatched a mutation"
        else:
            assert_calls(calls,allow_reads=True)
    elif not startup:
        calls = [json.loads(line) for line in (root / "calls.jsonl").read_text().splitlines()]
        mutations = [call for call in calls if call not in (["json"], ["mode-json"])]
        expected = [["set", mode] for mode in ("battery", "quiet", "balanced", "performance")]
        expected += [["toggle-g"], ["turbo", "full"], ["toggle-g"]]
        expected += [["turbo", "off"], ["turbo", "efficient"]]
        assert mutations == expected, "missing, extra, reordered or incorrectly routed hardware action"
        assert calls[0] in (["json"], ["mode-json"]), "opening must read before any deliberate action"
        for index, call in enumerate(calls):
            if call not in (["json"], ["mode-json"]):
                assert calls[index + 1] == ["json"], "every action needs immediate read-back"
    print("PASS: inert QML fixture; no real hardware commands.")
