"""Strict assertions shared by the inert QML runner and its regression tests."""
import re


def assert_runtime_clean(output):
    finished = False
    for line in output.splitlines():
        finished = finished or 'DELL_SMOKE_PASS:' in line
        # Known host teardown only: these audio services lose backend objects after
        # Qt.quit(). Never exempt a control dependency, a pre-PASS warning or an error.
        if finished and re.fullmatch(r'\s*WARN scene: @Services/(?:AudioService|PipewireAudioBackend)\.qml'
                                     r'\[\d+:\d+\]: Unable to assign \[undefined\] to (?:QObject\*|int|QString|bool)\s*', line):
            continue
        for marker in ('ReferenceError', 'TypeError', 'is not a type', 'is not defined',
                       'Unable to assign [undefined]', 'Binding loop detected'):
            assert marker not in line, f'QML runtime error: {marker}: {line}'


def assert_calls(calls, *, allow_reads=False):
    if allow_reads:
        assert all(call in (['json'], ['mode-json']) for call in calls), 'unexpected backend mutation'
    else:
        assert not calls, 'inert presentation or settings fixture dispatched a backend command'
