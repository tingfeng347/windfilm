"""Pin the decimal MB limits without checking large fixtures into Git."""
from contextlib import redirect_stdout
from io import StringIO
from pathlib import Path
import runpy
from unittest import TestCase, mock


class TrackedSizeTests(TestCase):
    def check(self, *sizes):
        listing = b''.join(
            f'100644 blob {i:040x} {size}\tfile {i}\0'.encode()
            for i, size in enumerate(sizes))
        with mock.patch('subprocess.check_output', return_value=listing), redirect_stdout(StringIO()):
            runpy.run_path(str(Path(__file__).with_name('check-size.py')), run_name='__main__')

    def test_exact_tree_and_file_limits_are_allowed(self):
        self.check(*([1_000_000] * 30))

    def test_one_byte_over_tree_limit(self):
        with self.assertRaisesRegex(SystemExit, '30 MB'):
            self.check(*([1_000_000] * 30), 1)

    def test_single_oversized_file_is_named(self):
        with self.assertRaisesRegex(SystemExit, 'file 1'):
            self.check(1, 1_000_001)
