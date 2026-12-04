import unittest
from smoke_checks import assert_runtime_clean, assert_calls


class SmokeChecks(unittest.TestCase):
    def test_dependency_control_error_is_not_filtered_by_filename(self):
        with self.assertRaises(AssertionError):
            assert_runtime_clean('WARN @DCommon/Widgets/DDropdown.qml: TypeError: invalid selection')

    def test_undefined_assignment_and_binding_loop_are_rejected(self):
        for output in ['Unable to assign [undefined] to bool', 'Binding loop detected for property height']:
            with self.assertRaises(AssertionError):
                assert_runtime_clean(output)

    def test_ambient_missing_cache_warning_is_not_a_runtime_error(self):
        assert_runtime_clean('WARN FileView: cache.json failed: File does not exist')

    def test_zero_command_fixture_rejects_even_a_read(self):
        with self.assertRaises(AssertionError):
            assert_calls([['json']], allow_reads=False)

    def test_explicit_read_fixture_accepts_only_reads(self):
        assert_calls([['json'], ['mode-json']], allow_reads=True)
        with self.assertRaises(AssertionError):
            assert_calls([['turbo', 'full']], allow_reads=True)

    def test_empty_fixture_is_inert(self):
        assert_calls([], allow_reads=False)

    def test_known_audio_teardown_warning_after_pass_is_ambient(self):
        assert_runtime_clean('INFO qml: DELL_SMOKE_PASS: finished\n'
                             'WARN scene: @Services/AudioService.qml[144:5]: Unable to assign [undefined] to int')

    def test_audio_warning_before_pass_is_not_suppressed(self):
        with self.assertRaises(AssertionError):
            assert_runtime_clean('WARN scene: @Services/AudioService.qml[144:5]: Unable to assign [undefined] to int')

    def test_dependency_warning_after_pass_is_not_suppressed(self):
        with self.assertRaises(AssertionError):
            assert_runtime_clean('INFO qml: DELL_SMOKE_PASS: finished\n'
                                 'WARN scene: @DCommon/Widgets/DDropdown.qml[144:5]: Unable to assign [undefined] to int')


if __name__ == '__main__':
    unittest.main()
