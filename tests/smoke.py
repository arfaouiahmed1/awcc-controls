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
plugin_source = package if package else project / 'plugin'
# One flag per fixture; --visual adds screenshots to any of them. --banner, --bar-gallery and --osd-motion
# render README images into $DELL_SHOT_DIR (the banner itself: sh tests/banner.sh <dir>); turn the --osd-motion frames into a GIF with:
#   (record with --visual so the pop-up keeps its card)
#   magick -delay 7 -loop 0 osd-frame-*.png -background "#2b2930" -alpha remove -bordercolor "#2b2930" -border 22x18 -layers Optimize osd-switch.gif
FIXTURES = {
    "--startup": "startup", "--runtime": "runtime", "--presentation": "presentation", "--custom-policy": "custom-policy",
    "--custom-lifecycle": "custom-lifecycle", "--followups": "followups", "--fans": "fan-surfaces",
    "--fanchips": "fanchips", "--fan-options": "fan-options", "--thermal-deck": "thermal-deck",
    "--settings-deck": "settings-deck", "--interaction": "interaction", "--gallery": "native-visuals",
    "--vertical-bar": "vertical-bar", "--settings-matrix": "settings-matrix", "--review-edges": "review-edges",
    "--osd": "osd", "--tuning": "tuning", "--glyphs": "glyphs", "--settings-shots": "settings-shots", "--banner": "banner", "--bar-gallery": "bar-gallery", "--osd-motion": "osd-motion",
    "--fan-curve": "fan-curve", "--desktop-widgets": "desktop-widgets", "--control-panel": "control-panel",
}
chosen = [FIXTURES[arg] for arg in sys.argv[1:] if arg in FIXTURES]
assert len(chosen) <= 1, "pick one fixture flag per run"
fixture = chosen[0] if chosen else "smoke"
visual = "--visual" in sys.argv
startup = fixture == "startup"
fan_options = fixture == "fan-options"
sys.path.insert(0, str(Path(__file__).resolve().parent))
from shell_env import shell_source, shot_dir, run_in_scratchpad, headless_compositor

source = shell_source()
shots = shot_dir()
with tempfile.TemporaryDirectory(prefix="dell-smoke-") as temporary:
    root = Path(temporary)
    for directory in source.iterdir():
        if directory.is_dir():
            (root / directory.name).symlink_to(directory, target_is_directory=True)
    (root / "Dell").symlink_to(plugin_source, target_is_directory=True)
    # The CPU and GPU bar fans are variants of the one AWCC Controls widget; fixtures import them by these names.
    for folder, name, variant in (("CpuFan", "DellCpuFan", "cpu"), ("GpuFan", "DellGpuFan", "gpu")):
        (root / folder).mkdir()
        (root / folder / f"{name}.qml").write_text(f'import QtQuick\nimport "../Dell" as Dell\nDell.AwccControls {{ variantId: "{variant}" }}\n')
    qml = f"tests/{fixture}.qml"
    shutil.copyfile(project / qml, root / "shell.qml")
    backend = root / "fake-backend"
    shutil.copyfile(project / "tests/fake_backend.py", backend)
    backend.chmod(0o700)
    config = root / "config/dms"
    config.mkdir(parents=True)
    settings = {"generateThemeAtStartup": False, "runDmsMatugenTemplates": False, "runUserMatugenTemplates": False}
    # Screenshots use the stock theme and a generated wallpaper unless DELL_SMOKE_LIVE_THEME=1 asks for yours.
    live_theme = visual and os.environ.get("DELL_SMOKE_LIVE_THEME") == "1"
    live_settings = {}
    if live_theme:
        live_settings = json.loads((Path.home() / ".config/dms/settings.json").read_text())
        for key in ("currentThemeName", "currentThemeCategory", "interfaceStyle", "fontFamily", "displayFontFamily"):
            if key in live_settings:
                settings[key] = live_settings[key]
    (config / "settings.json").write_text(json.dumps(settings))
    wallpaper = project / "tests/fixtures/wallpaper.png"
    if live_theme:
        session = json.loads((Path.home() / ".local/state/dms/session.json").read_text())
        current_wallpaper = Path(session.get("wallpaperPath", ""))
        if current_wallpaper.is_file():
            wallpaper = current_wallpaper
    (root / "state/dms").mkdir(parents=True)
    (root / "state/dms/session.json").write_text(json.dumps({"wallpaperPath": str(wallpaper)}))
    env = dict(os.environ, QT_QPA_PLATFORM="wayland", QT_QPA_PLATFORMTHEME="", QT_QPA_PLATFORMTHEME_QT6="", QT_QUICK_BACKEND="software", XDG_CONFIG_HOME=str(root / "config"),
               XDG_CACHE_HOME=str(root / "cache"), XDG_STATE_HOME=str(root / "state"), DMS_DISABLE_MATUGEN="1",
                 DELL_TEST_DIR=str(root), DELL_TEST_BACKEND=str(backend), DELL_TEST_WALLPAPER=str(wallpaper), DELL_SHOT_DIR=str(shots), XDG_CURRENT_DESKTOP="DellOffscreenTest")
    if visual:
        env["DELL_TEST_VISUAL"] = "1"
        env["DELL_TEST_SCREENSHOT"] = str(shots / "dell-qml-dark.png")
        env["DELL_VISUAL_FONT_SCALE"] = str(live_settings.get("fontScale", 1))
        env.pop("QT_QUICK_BACKEND", None)
        palette = Path.home() / ".cache/dms/dms-colors.json"
        if live_theme and palette.is_file():
            (root / "cache/dms").mkdir(parents=True)
            shutil.copyfile(palette, root / "cache/dms/dms-colors.json")
    for key in ("HYPRLAND_INSTANCE_SIGNATURE", "NIRI_SOCKET", "DISPLAY"):
        env.pop(key, None)
    if startup:
        env["PATH"] = "/nonexistent-dell-startup-fixture"
    # Screenshot fixtures render in a private headless compositor: steady frames, nothing on your screen.
    show = visual or fixture in ("control-panel", "native-visuals", "glyphs", "settings-shots", "banner", "bar-gallery", "osd-motion")
    if show and shutil.which("labwc"):
        with headless_compositor() as display:
            result = run_in_scratchpad(["/usr/bin/qs", "-p", str(root), "--no-color"], dict(env, WAYLAND_DISPLAY=display), timeout=60)
    else:
        result = run_in_scratchpad(["/usr/bin/qs", "-p", str(root), "--no-color"], env, timeout=(150 if fan_options else 25), show=show)
    output = result.stdout + result.stderr
    print(output)
    print("Runner exit:", result.returncode)
    if (root / "calls.jsonl").exists():
        print("Fixture calls:", (root / "calls.jsonl").read_text())
    assert result.returncode == 0 and "DELL_SMOKE_PASS" in output, "QML smoke test did not complete"
    assert "DELL_SMOKE_FAIL" not in output
    assert_runtime_clean(output)
    if fixture != "smoke" and not startup:
        calls = [json.loads(line) for line in (root / "calls.jsonl").read_text().splitlines()] if (root / "calls.jsonl").exists() else []
        if fixture == "runtime":
            assert calls and all(call in (["json"], ["mode-json"]) for call in calls), "runtime fixture dispatched a mutation"
        elif fixture in ("fanchips", "fan-options"):
            assert all(call in (["json"], ["mode-json"]) for call in calls), "fan chips dispatched a mutation"
        elif fixture == "interaction":
            assert all(call in (["json"], ["mode-json"]) or call[:1] == ["custom"] for call in calls), "interaction sent something other than the Custom slider edit"
        elif fixture == "control-panel":
            assert all(call in (["json"], ["mode-json"], ["health"]) or call[:1] == ["photo"] for call in calls), "the Control Panel fixture dispatched a mutation"
        elif fixture in ("fan-surfaces", "bar-gallery"):
            assert_calls(calls, allow_reads=True)
        else:
            assert_calls(calls)
    elif fixture == "smoke":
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
