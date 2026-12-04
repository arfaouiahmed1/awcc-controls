-- Dell thermal presets. No repeat-on-hold and no direct hardware subprocesses.
hl.unbind("ALT + Q")
hl.bind("ALT + Q", hl.dsp.exec_cmd("dms ipc call dell-g15 cycle next"), { description = "Next Dell thermal preset" })
hl.unbind("ALT + SHIFT + Q")
hl.bind("ALT + SHIFT + Q", hl.dsp.exec_cmd("dms ipc call dell-g15 cycle previous"), { description = "Previous Dell thermal preset" })
