"""Benchmark manifests: ``benchmarks/<name>/bench.json``.

Adding a benchmark means adding a folder with a manifest and sources; the runner
finds it by scanning. Schema (version 1):

    {
      "schema_version": 1,
      "name": "fib_recursive",              # must equal the folder name
      "description": "Naive recursive Fibonacci.",
      "tags": ["calls", "recursion"],
      "input": "embedded",                  # embedded | args | stdin
      "timing": "external",                 # external | internal (BENCH_NS=<n> on stdout)
      "sizes": {"small": 24, "default": 35}, # tier -> int, or {"value": int, "stdin": "file"}
      "languages": {"noria": "main.noria", "cpp": "main.cpp", "rust": ["main.rs", "util.rs"]},
      "expected": {"default": "expected.txt"},  # optional, per size tier
      "requires": {"noria": ["i64"]},       # optional, adapter features per language
      "known_failures": [                   # optional: compiler/stdlib bugs being tracked
        {"language": "noria", "sizes": ["large"], "profiles": ["O0"], "reason": "..."}
      ],                                    # sizes / profiles omitted = all
      "notes": "Known differences between versions."  # optional
    }

A run listed in ``known_failures`` that fails is reported as a known failure
instead of failing the whole run; if it starts passing, the report says so, so
the entry can be removed.

Every language's output must also match every other language's output for the
same size, whether or not an expected file exists.
"""

from __future__ import annotations

import json
from dataclasses import dataclass, field
from pathlib import Path

SCHEMA_VERSION = 1
INPUT_MODES = ("embedded", "args", "stdin")
TIMING_MODES = ("external", "internal")
# Adapter feature a language needs for each input/timing mode.
MODE_FEATURES = {"args": "argv", "stdin": "stdin", "internal": "clock"}
_KNOWN_KEYS = {
    "schema_version", "name", "description", "tags", "input", "timing", "sizes",
    "languages", "expected", "requires", "known_failures", "notes",
}


class ManifestError(ValueError):
    pass


@dataclass
class Size:
    tier: str
    value: int
    stdin: Path | None = None


@dataclass
class KnownFailure:
    language: str
    sizes: list[str] | None  # None = every size tier
    profiles: list[str] | None  # None = every flag profile
    reason: str


@dataclass
class Benchmark:
    name: str
    root: Path
    description: str
    tags: list[str]
    input: str
    timing: str
    sizes: dict[str, Size]
    languages: dict[str, list[Path]]
    expected: dict[str, Path] = field(default_factory=dict)
    requires: dict[str, list[str]] = field(default_factory=dict)
    known_failures: list[KnownFailure] = field(default_factory=list)
    notes: str = ""

    def known_failure(self, language: str, tier: str, profile: str) -> KnownFailure | None:
        for kf in self.known_failures:
            if (kf.language == language and (kf.sizes is None or tier in kf.sizes)
                    and (kf.profiles is None or profile in kf.profiles)):
                return kf
        return None

    def missing_features(self, language: str, available: frozenset[str]) -> list[str]:
        needed = set(self.requires.get(language, []))
        for mode in (self.input, self.timing):
            if mode in MODE_FEATURES:
                needed.add(MODE_FEATURES[mode])
        return sorted(needed - set(available))


def load(path: Path, known_languages: dict, allow_missing_expected: bool = False) -> Benchmark:
    """Parse and validate one manifest. ``known_languages`` maps name -> adapter.

    ``allow_missing_expected`` accepts expected files that do not exist yet (the
    runner's --write-expected mode creates them).
    """
    errors: list[str] = []
    try:
        data = json.loads(path.read_text())
    except (OSError, json.JSONDecodeError) as exc:
        raise ManifestError(f"{path}: cannot read manifest: {exc}") from exc
    if not isinstance(data, dict):
        raise ManifestError(f"{path}: manifest must be a JSON object")

    root = path.parent

    def err(msg: str) -> None:
        errors.append(msg)

    for key in sorted(set(data) - _KNOWN_KEYS):
        err(f"unknown key '{key}'")
    if data.get("schema_version") != SCHEMA_VERSION:
        err(f"schema_version must be {SCHEMA_VERSION}")
    name = data.get("name")
    if name != root.name:
        err(f"name must equal the folder name '{root.name}' (got {name!r})")
    description = data.get("description", "")
    if not isinstance(description, str) or not description:
        err("description must be a non-empty string")
    tags = data.get("tags", [])
    if not isinstance(tags, list) or not all(isinstance(t, str) for t in tags):
        err("tags must be a list of strings")
        tags = []
    input_mode = data.get("input", "embedded")
    if input_mode not in INPUT_MODES:
        err(f"input must be one of {', '.join(INPUT_MODES)}")
    timing = data.get("timing", "external")
    if timing not in TIMING_MODES:
        err(f"timing must be one of {', '.join(TIMING_MODES)}")

    sizes: dict[str, Size] = {}
    raw_sizes = data.get("sizes")
    if not isinstance(raw_sizes, dict) or not raw_sizes:
        err("sizes must be a non-empty object of tier -> size")
    else:
        if "default" not in raw_sizes:
            err("sizes must include a 'default' tier")
        for tier, spec in raw_sizes.items():
            stdin = None
            if isinstance(spec, dict):
                value = spec.get("value")
                if "stdin" in spec:
                    stdin = root / spec["stdin"]
                    if not stdin.is_file():
                        err(f"sizes.{tier}.stdin: file not found: {spec['stdin']}")
            else:
                value = spec
            if not isinstance(value, int) or isinstance(value, bool) or value < 0:
                err(f"sizes.{tier}: size must be a non-negative integer")
                continue
            if input_mode == "stdin" and stdin is None:
                err(f"sizes.{tier}: input 'stdin' needs a 'stdin' file")
            sizes[tier] = Size(tier, value, stdin)

    languages: dict[str, list[Path]] = {}
    raw_langs = data.get("languages")
    if not isinstance(raw_langs, dict) or not raw_langs:
        err("languages must be a non-empty object of language -> source file(s)")
    else:
        for lang, files in raw_langs.items():
            if lang not in known_languages:
                err(f"languages.{lang}: no adapter for this language "
                    f"(known: {', '.join(sorted(known_languages))})")
                continue
            file_list = [files] if isinstance(files, str) else files
            if not isinstance(file_list, list) or not file_list or not all(
                isinstance(f, str) for f in file_list
            ):
                err(f"languages.{lang}: expected a file name or a list of file names")
                continue
            paths = [root / f for f in file_list]
            for p, f in zip(paths, file_list):
                if not p.is_file():
                    err(f"languages.{lang}: file not found: {f}")
                elif p.suffix not in known_languages[lang].extensions:
                    err(f"languages.{lang}: {f} does not have a {lang} extension")
            languages[lang] = paths

    expected: dict[str, Path] = {}
    raw_expected = data.get("expected", {})
    if not isinstance(raw_expected, dict):
        err("expected must be an object of tier -> file")
    else:
        for tier, f in raw_expected.items():
            if tier not in sizes:
                err(f"expected.{tier}: no such size tier")
            elif not isinstance(f, str):
                err(f"expected.{tier}: expected a file name")
            elif not (root / f).is_file() and not allow_missing_expected:
                err(f"expected.{tier}: file not found: {f} (create it with --write-expected)")
            else:
                expected[tier] = root / f

    requires = data.get("requires", {})
    if not isinstance(requires, dict) or not all(
        isinstance(v, list) and all(isinstance(x, str) for x in v) for v in requires.values()
    ):
        err("requires must be an object of language -> list of feature names")
        requires = {}

    known_failures: list[KnownFailure] = []
    raw_kf = data.get("known_failures", [])
    if not isinstance(raw_kf, list):
        err("known_failures must be a list")
        raw_kf = []
    for n, entry in enumerate(raw_kf):
        where = f"known_failures[{n}]"
        if not isinstance(entry, dict):
            err(f"{where}: expected an object")
            continue
        lang = entry.get("language")
        if lang not in languages:
            err(f"{where}.language: {lang!r} is not one of this benchmark's languages")
        kf_sizes = entry.get("sizes")
        if kf_sizes is not None and (not isinstance(kf_sizes, list)
                                     or any(t not in sizes for t in kf_sizes)):
            err(f"{where}.sizes: must be a list of this benchmark's size tiers")
        kf_profiles = entry.get("profiles")
        if kf_profiles is not None and (not isinstance(kf_profiles, list) or not kf_profiles
                                        or not all(isinstance(p, str) for p in kf_profiles)):
            err(f"{where}.profiles: must be a non-empty list of profile names")
        reason = entry.get("reason")
        if not isinstance(reason, str) or not reason:
            err(f"{where}.reason: describe the bug (and link an issue) in a non-empty string")
        for key in sorted(set(entry) - {"language", "sizes", "profiles", "reason"}):
            err(f"{where}: unknown key '{key}'")
        known_failures.append(KnownFailure(lang, kf_sizes, kf_profiles, reason or ""))

    notes = data.get("notes", "")
    if not isinstance(notes, str):
        err("notes must be a string")
        notes = ""

    if errors:
        raise ManifestError(f"{path}:\n  - " + "\n  - ".join(errors))
    return Benchmark(
        name=name, root=root, description=description, tags=tags, input=input_mode,
        timing=timing, sizes=sizes, languages=languages, expected=expected,
        requires=requires, known_failures=known_failures, notes=notes,
    )


def discover(directory: Path, known_languages: dict,
             allow_missing_expected: bool = False) -> list[Benchmark]:
    """Load every ``<directory>/*/bench.json``; report all invalid manifests at once."""
    benchmarks: list[Benchmark] = []
    problems: list[str] = []
    for manifest in sorted(directory.glob("*/bench.json")):
        try:
            benchmarks.append(load(manifest, known_languages, allow_missing_expected))
        except ManifestError as exc:
            problems.append(str(exc))
    if problems:
        raise ManifestError("invalid benchmark manifests:\n" + "\n".join(problems))
    return benchmarks
