"""Unit tests for the benchmark harness. Run: python3 -m unittest discover -s scripts/bench"""

from __future__ import annotations

import json
import sys
import tempfile
import unittest
from pathlib import Path

HERE = Path(__file__).resolve().parent
sys.path.insert(0, str(HERE))

import report  # noqa: E402
from languages import registry  # noqa: E402
from manifest import ManifestError, discover, load  # noqa: E402

ADAPTERS = registry()
REPO = HERE.parents[1]


def valid_manifest(name: str) -> dict:
    return {
        "schema_version": 1,
        "name": name,
        "description": "test benchmark",
        "tags": ["t"],
        "input": "embedded",
        "timing": "external",
        "sizes": {"small": 1, "default": 2},
        "languages": {"noria": "main.noria", "cpp": "main.cpp"},
        "expected": {"default": "expected.txt"},
    }


class ManifestTests(unittest.TestCase):
    def setUp(self) -> None:
        self.tmp = tempfile.TemporaryDirectory()
        self.root = Path(self.tmp.name)

    def tearDown(self) -> None:
        self.tmp.cleanup()

    def make(self, name: str, data: dict, files=("main.noria", "main.cpp", "expected.txt")) -> Path:
        folder = self.root / name
        folder.mkdir()
        for f in files:
            (folder / f).write_text("x\n")
        path = folder / "bench.json"
        path.write_text(json.dumps(data))
        return path

    def test_valid_manifest_loads(self) -> None:
        bench = load(self.make("ok", valid_manifest("ok")), ADAPTERS)
        self.assertEqual(bench.name, "ok")
        self.assertEqual(bench.sizes["default"].value, 2)
        self.assertEqual([p.name for p in bench.languages["noria"]], ["main.noria"])

    def test_every_problem_is_reported(self) -> None:
        data = valid_manifest("wrong_name")
        data["extra"] = 1
        data["sizes"] = {"small": -1}
        data["languages"] = {"noria": "main.cpp", "cobol": "main.cob"}
        data["known_failures"] = [{"language": "rust", "reason": ""}]
        with self.assertRaises(ManifestError) as ctx:
            load(self.make("bad", data), ADAPTERS)
        message = str(ctx.exception)
        for fragment in ("unknown key 'extra'", "name must equal the folder name",
                         "'default' tier", "non-negative integer", "no adapter for this language",
                         "does not have a noria extension", "known_failures[0].language",
                         "known_failures[0].reason"):
            self.assertIn(fragment, message)

    def test_missing_expected_allowed_only_when_writing(self) -> None:
        path = self.make("noexp", valid_manifest("noexp"), files=("main.noria", "main.cpp"))
        with self.assertRaises(ManifestError):
            load(path, ADAPTERS)
        self.assertEqual(load(path, ADAPTERS, allow_missing_expected=True).name, "noexp")

    def test_discover_collects_all_invalid_manifests(self) -> None:
        self.make("good", valid_manifest("good"))
        self.make("bad_one", valid_manifest("nope"))
        self.make("bad_two", {**valid_manifest("bad_two"), "input": "telepathy"})
        with self.assertRaises(ManifestError) as ctx:
            discover(self.root, ADAPTERS)
        self.assertIn("bad_one", str(ctx.exception))
        self.assertIn("bad_two", str(ctx.exception))

    def test_input_and_timing_modes_require_language_features(self) -> None:
        data = {**valid_manifest("argv"), "input": "args", "timing": "internal"}
        bench = load(self.make("argv", data), ADAPTERS)
        self.assertEqual(bench.missing_features("cpp", ADAPTERS["cpp"].features), [])
        missing = bench.missing_features("noria", ADAPTERS["noria"].features)
        self.assertEqual(missing, sorted({"argv", "clock"} - ADAPTERS["noria"].features))

    def test_known_failure_matches_sizes(self) -> None:
        data = valid_manifest("kf")
        data["known_failures"] = [
            {"language": "noria", "sizes": ["small"], "reason": "bug"},
            {"language": "cpp", "profiles": ["O0"], "reason": "other bug"},
        ]
        bench = load(self.make("kf", data), ADAPTERS)
        self.assertIsNotNone(bench.known_failure("noria", "small", "release"))
        self.assertIsNone(bench.known_failure("noria", "default", "release"))
        self.assertIsNotNone(bench.known_failure("cpp", "default", "O0"))
        self.assertIsNone(bench.known_failure("cpp", "default", "O2"))


class RepositoryTests(unittest.TestCase):
    def test_checked_in_benchmarks_are_valid(self) -> None:
        benches = discover(REPO / "benchmarks", ADAPTERS, allow_missing_expected=True)
        self.assertGreater(len(benches), 0)
        for bench in benches:
            self.assertIn("noria", bench.languages, bench.name)

    def test_profiles_cover_every_language(self) -> None:
        profiles = json.loads((HERE / "profiles.json").read_text())
        self.assertIn(profiles["default"], profiles["profiles"])
        for name, group in profiles["groups"].items():
            for member in group:
                self.assertIn(member, profiles["profiles"], f"group {name}")
        for name, profile in profiles["profiles"].items():
            self.assertEqual(set(profile["flags"]), set(ADAPTERS), f"profile {name}")
        self.assertEqual(set(profiles["language_defaults"]), set(ADAPTERS))


class AdapterTests(unittest.TestCase):
    def test_noria_reports_codegen_level_mismatch(self) -> None:
        levels = ADAPTERS["noria"].stage_levels(["-O0"])
        self.assertEqual(levels["ir_opt"], "-O0")
        self.assertIn(levels["codegen"], ("-O0", "-O2"))

    def test_rust_and_cpp_levels(self) -> None:
        self.assertEqual(ADAPTERS["rust"].stage_levels(["-C", "opt-level=3"]),
                         {"ir_opt": "-O3", "codegen": "-O3"})
        self.assertEqual(ADAPTERS["cpp"].stage_levels(["-std=c++20", "-O1"]),
                         {"ir_opt": "-O1", "codegen": "-O1"})


class ReportTests(unittest.TestCase):
    def test_change_marks_overlapping_ranges_as_noise(self) -> None:
        before = {"mean": 100.0, "min": 95.0, "max": 105.0}
        self.assertTrue(report.change(before, {"mean": 103.0, "min": 99.0, "max": 107.0})
                        .startswith("~noise"))
        self.assertIn("faster", report.change(before, {"mean": 80.0, "min": 79.0, "max": 81.0}))
        self.assertIn("slower", report.change(before, {"mean": 120.0, "min": 119.0, "max": 121.0}))
        # Disjoint but tiny ranges are still noise (below the floor).
        self.assertTrue(report.change({"mean": 100.0, "min": 99.9, "max": 100.1},
                                      {"mean": 101.6, "min": 101.5, "max": 101.7}).startswith("~noise"))
        single = {"n": 1, "mean": 50.0, "min": 50.0, "max": 50.0}
        self.assertIn("no noise estimate", report.change(single, single | {"mean": 80.0}))

    def test_identical_binaries_are_reported_as_noise(self) -> None:
        # The first CI run showed bst_map 8% "faster" with non-overlapping ranges for a PR that
        # did not change generated code.
        main = {"mean": 870.0, "min": 840.0, "max": 908.0, "binary_sha256": "ab"}
        pr = {"mean": 795.0, "min": 786.0, "max": 805.0, "binary_sha256": "ab"}
        self.assertIn("faster", report.change(main, pr))
        self.assertTrue(report.same_binary(main, pr))
        self.assertFalse(report.same_binary(main, pr | {"binary_sha256": "cd"}))
        self.assertFalse(report.same_binary(main | {"binary_sha256": None}, pr | {"binary_sha256": None}))
        self.assertTrue(report.change(main, pr, identical=True).startswith("same binary"))

    def test_peak_memory_at_floor_is_not_reported_as_the_programs_own(self) -> None:
        def row(lang: str, rss: int) -> dict:
            return {"benchmark": "b", "size": "default", "profile": "release", "language": lang,
                    "label": "default", "stages": {}, "binary_bytes": 4096,
                    "stats": {"wall_ns": {"n": 3, "mean": 5e7, "min": 5e7, "max": 5e7},
                              "maxrss_bytes": {"n": 3, "mean": rss, "min": rss, "max": rss}}}
        mib = 2**20
        doc = {"settings": {"runs": 3, "warmup": 1, "profiles": ["release"],
                            "profile_definitions": {"release": {"flags": {}}}},
               "host": {"rss_floor_bytes": 18 * mib}, "toolchains": [],
               "results": [row("noria", 18 * mib), row("cpp", 200 * mib)]}
        text = report.summarize(doc)
        self.assertIn("≤ floor (18.0 MiB) / 4 KiB", text)
        self.assertIn("200.0 MiB / 4 KiB", text)


if __name__ == "__main__":
    unittest.main()
