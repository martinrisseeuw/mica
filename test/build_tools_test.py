#!/usr/bin/env python3
"""Build provenance and preflight checks; no downloads, signing, or compilation."""
import hashlib
import io
import json
import pathlib
import sys
import tempfile
import unittest
from unittest import mock

sys.path.insert(0, str(pathlib.Path(__file__).resolve().parents[1] / 'scripts'))
import bootstrap
import build_cef
import package


class CodecBuildTests(unittest.TestCase):
    def test_insufficient_space_stops_before_tool_execution(self):
        with mock.patch.object(build_cef.platform, 'system', return_value='Darwin'), \
             mock.patch.object(build_cef.platform, 'machine', return_value='arm64'), \
             mock.patch.object(build_cef, 'available_bytes', return_value=16_000_000_000), \
             mock.patch.object(build_cef.subprocess, 'run') as run:
            with self.assertRaisesRegex(ValueError, '16.0 GB available'):
                build_cef.preflight(pathlib.Path('/Volumes/test/cef'), build_cef.configuration())
            run.assert_not_called()

    def test_workspace_with_spaces_is_rejected(self):
        with mock.patch.object(build_cef.platform, 'system', return_value='Darwin'), \
             mock.patch.object(build_cef.platform, 'machine', return_value='arm64'), \
             mock.patch.object(build_cef.subprocess, 'run') as run:
            with self.assertRaisesRegex(ValueError, 'without spaces'):
                build_cef.preflight(pathlib.Path('/Volumes/My Disk/cef'), build_cef.configuration())
            run.assert_not_called()

    def test_changed_upstream_script_is_rejected(self):
        with mock.patch.object(build_cef.urllib.request, 'urlopen', return_value=io.BytesIO(b'changed script')):
            with self.assertRaisesRegex(ValueError, 'SHA-256'):
                build_cef.verified_script(build_cef.configuration())

    def test_verified_script_is_returned_unchanged(self):
        content = b'upstream script fixture'
        config = dict(build_cef.configuration(), automateSHA256=hashlib.sha256(content).hexdigest())
        with mock.patch.object(build_cef.urllib.request, 'urlopen', return_value=io.BytesIO(content)):
            self.assertEqual(build_cef.verified_script(config), content)


class BootstrapEngineTests(unittest.TestCase):
    def setUp(self):
        self.temp = tempfile.TemporaryDirectory()
        self.addCleanup(self.temp.cleanup)
        self.root = pathlib.Path(self.temp.name).resolve()

    def make_engine(self, name):
        engine = self.root / name
        (engine / 'include').mkdir(parents=True)
        (engine / 'include/cef_version.h').write_text('#define CEF_COMMIT_HASH "test"\n')
        (engine / 'Release/Chromium Embedded Framework.framework').mkdir(parents=True)
        return engine

    def test_prefers_dora_cef_root_over_legacy_mica_var(self):
        dora = self.make_engine('dora-cef')
        mica = self.make_engine('mica-cef')
        resolved = bootstrap.resolve_cef_root({'DORA_CEF_ROOT': str(dora), 'MICA_CEF_ROOT': str(mica)})
        self.assertEqual(resolved, dora)

    def test_accepts_legacy_mica_cef_root(self):
        mica = self.make_engine('mica-cef')
        self.assertEqual(bootstrap.resolve_cef_root({'MICA_CEF_ROOT': str(mica)}), mica)

    def test_incomplete_override_is_rejected(self):
        incomplete = self.root / 'incomplete'
        incomplete.mkdir()
        with self.assertRaisesRegex(ValueError, 'complete CEF binary distribution'):
            bootstrap.resolve_cef_root({'DORA_CEF_ROOT': str(incomplete)})


class PackagedEngineTests(unittest.TestCase):
    def setUp(self):
        self.temp = tempfile.TemporaryDirectory()
        self.addCleanup(self.temp.cleanup)
        self.root = pathlib.Path(self.temp.name).resolve()
        self.engine = self.root / 'custom-codec-engine'
        (self.engine / 'include').mkdir(parents=True)
        (self.root / 'resources').mkdir()
        (self.root / 'build').mkdir()
        self.config = build_cef.configuration()
        (self.root / 'resources/cef.json').write_text(json.dumps(self.config))
        (self.engine / 'include/cef_version.h').write_text(f'#define CEF_COMMIT_HASH "{self.config["commit"]}"\n')
        (self.root / 'build/CMakeCache.txt').write_text(
            f'CEF_ROOT:PATH={self.engine}\nCMAKE_HOME_DIRECTORY:INTERNAL={self.root}\n')

    def test_packaging_uses_custom_engine_selected_by_cmake(self):
        with mock.patch.object(package, 'ROOT', self.root):
            self.assertEqual(package.built_cef_root(), self.engine)

    def test_missing_cache_is_rejected(self):
        (self.root / 'build/CMakeCache.txt').unlink()
        with mock.patch.object(package, 'ROOT', self.root), self.assertRaisesRegex(ValueError, 'cache is missing'):
            package.built_cef_root()

    def test_wrong_engine_revision_is_rejected(self):
        (self.engine / 'include/cef_version.h').write_text('#define CEF_COMMIT_HASH "another-revision"\n')
        with mock.patch.object(package, 'ROOT', self.root), self.assertRaisesRegex(ValueError, 'revision differs'):
            package.built_cef_root()

    def test_cache_from_another_project_is_rejected(self):
        (self.root / 'build/CMakeCache.txt').write_text(
            f'CEF_ROOT:PATH={self.engine}\nCMAKE_HOME_DIRECTORY:INTERNAL=/another/project\n')
        with mock.patch.object(package, 'ROOT', self.root), self.assertRaisesRegex(ValueError, 'source tree'):
            package.built_cef_root()

    def test_missing_engine_selection_is_rejected(self):
        (self.root / 'build/CMakeCache.txt').write_text(f'CMAKE_HOME_DIRECTORY:INTERNAL={self.root}\n')
        with mock.patch.object(package, 'ROOT', self.root), self.assertRaisesRegex(ValueError, 'no CEF_ROOT'):
            package.built_cef_root()

    def test_missing_version_header_is_rejected(self):
        (self.engine / 'include/cef_version.h').unlink()
        with mock.patch.object(package, 'ROOT', self.root), self.assertRaisesRegex(ValueError, 'missing include/cef_version.h'):
            package.built_cef_root()


if __name__ == '__main__':
    unittest.main()
