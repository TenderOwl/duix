import subprocess
import sys
import tempfile
import unittest
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
sys.path.insert(0, str(ROOT / "tools"))

import bootstrap_native  # noqa: E402


class PrepareCMakeBuildTest(unittest.TestCase):
    def setUp(self) -> None:
        self.temporary_directory = tempfile.TemporaryDirectory()
        self.root = Path(self.temporary_directory.name)
        self.source = self.root / "source"
        self.build = self.root / "build"
        self.build.mkdir()

    def tearDown(self) -> None:
        self.temporary_directory.cleanup()

    def write_cache(self, build: Path, source: Path) -> None:
        (self.build / "CMakeCache.txt").write_text(
            f"CMAKE_CACHEFILE_DIR:INTERNAL={build}\n"
            f"CMAKE_HOME_DIRECTORY:INTERNAL={source}\n",
            encoding="utf-8",
        )

    def test_current_location_preserves_build_tree(self) -> None:
        self.write_cache(self.build, self.source)
        marker = self.build / "marker"
        marker.touch()

        bootstrap_native.prepare_cmake_build(self.build, self.source)

        self.assertTrue(marker.exists())

    def test_previous_location_removes_build_tree(self) -> None:
        self.write_cache(self.root / "old-build", self.root / "old-source")

        bootstrap_native.prepare_cmake_build(self.build, self.source)

        self.assertFalse(self.build.exists())


class ClonePinnedTest(unittest.TestCase):
    """The checkout of a dependency follows the pinned revision."""

    def setUp(self) -> None:
        self.temporary_directory = tempfile.TemporaryDirectory()
        self.root = Path(self.temporary_directory.name)
        self.remote = self.root / "remote"
        self.destination = self.root / "source"
        self.make_remote()

    def tearDown(self) -> None:
        self.temporary_directory.cleanup()

    def git(self, cwd: Path, *arguments: str) -> str:
        result = subprocess.run(
            ["git", *arguments],
            cwd=cwd,
            capture_output=True,
            text=True,
            check=True,
        )
        return result.stdout.strip()

    def make_remote(self) -> None:
        """A remote with a tag and a branch, each with a commit of its own."""
        self.remote.mkdir()
        self.git(self.remote, "init", "--initial-branch=main")
        self.git(self.remote, "config", "user.email", "test@example.com")
        self.git(self.remote, "config", "user.name", "Test")
        (self.remote / "file.txt").write_text("one\n", encoding="utf-8")
        self.git(self.remote, "add", "file.txt")
        self.git(self.remote, "commit", "-m", "one")
        self.git(self.remote, "tag", "v1")
        self.git(self.remote, "checkout", "-b", "other")
        (self.remote / "file.txt").write_text("two\n", encoding="utf-8")
        self.git(self.remote, "commit", "-am", "two")

    def revision_of(self, ref: str) -> str:
        return self.git(self.remote, "rev-parse", ref)

    def test_missing_destination_clones_the_pinned_branch(self) -> None:
        bootstrap_native.clone_pinned(
            self.remote.as_uri(), "other", self.destination
        )

        self.assertEqual(
            bootstrap_native.local_revision(self.destination),
            self.revision_of("other"),
        )

    def test_missing_destination_clones_the_pinned_tag(self) -> None:
        bootstrap_native.clone_pinned(self.remote.as_uri(), "v1", self.destination)

        self.assertEqual(
            bootstrap_native.local_revision(self.destination),
            self.revision_of("v1"),
        )

    def test_old_checkout_moves_to_the_pinned_branch(self) -> None:
        bootstrap_native.clone_pinned(self.remote.as_uri(), "v1", self.destination)

        bootstrap_native.clone_pinned(
            self.remote.as_uri(), "other", self.destination
        )

        self.assertEqual(
            bootstrap_native.local_revision(self.destination),
            self.revision_of("other"),
        )
        self.assertEqual(
            (self.destination / "file.txt").read_text(encoding="utf-8"), "two\n"
        )

    def test_old_checkout_moves_to_the_pinned_tag(self) -> None:
        bootstrap_native.clone_pinned(
            self.remote.as_uri(), "other", self.destination
        )

        bootstrap_native.clone_pinned(self.remote.as_uri(), "v1", self.destination)

        self.assertEqual(
            bootstrap_native.local_revision(self.destination),
            self.revision_of("v1"),
        )

    def test_checkout_at_the_pinned_revision_is_kept(self) -> None:
        bootstrap_native.clone_pinned(
            self.remote.as_uri(), "other", self.destination
        )
        before = bootstrap_native.local_revision(self.destination)

        bootstrap_native.clone_pinned(
            self.remote.as_uri(), "other", self.destination
        )

        self.assertEqual(
            bootstrap_native.local_revision(self.destination), before
        )

    def test_damaged_directory_is_cloned_again(self) -> None:
        self.destination.mkdir()
        (self.destination / "junk.txt").write_text("junk\n", encoding="utf-8")

        bootstrap_native.clone_pinned(
            self.remote.as_uri(), "other", self.destination
        )

        self.assertFalse((self.destination / "junk.txt").exists())
        self.assertEqual(
            bootstrap_native.local_revision(self.destination),
            self.revision_of("other"),
        )

    def test_unknown_revision_fails(self) -> None:
        with self.assertRaises(RuntimeError):
            bootstrap_native.clone_pinned(
                self.remote.as_uri(), "missing", self.destination
            )


if __name__ == "__main__":
    unittest.main()
