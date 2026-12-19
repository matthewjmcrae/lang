#!/usr/bin/env python3
"""Runtime benchmark runner: same programs in Noria, C++ and Rust (and any other
language with an adapter in scripts/bench/languages/).

For each benchmark x size tier x flag profile it builds one binary per toolchain,
checks every run's output (against expected files and across languages), then
times warm-up + N interleaved runs and writes results.json, results.csv and
summary.md. See docs/BENCHMARKS.md.

Examples:
  scripts/bench/run.py                               # everything, release profile
  scripts/bench/run.py --profile all --only sieve    # every opt level
  scripts/bench/run.py --noria main=base/build/noria --noria pr=build/noria
  scripts/bench/run.py --compare old/results.json
"""

from __future__ import annotations

import argparse
import csv
import datetime as dt
import hashlib
import json
import os
import random
import sys
import time
from dataclasses import dataclass, field
from pathlib import Path

HERE = Path(__file__).resolve().parent
REPO = HERE.parents[1]
sys.path.insert(0, str(HERE))

import report  # noqa: E402
from languages import BuildRequest, Toolchain, ToolchainError, registry  # noqa: E402
from manifest import Benchmark, ManifestError, discover  # noqa: E402
from measure import git_info, host_info, normalize_output, rss_floor_bytes, run_once  # noqa: E402

RESULTS_SCHEMA_VERSION = 1
DEFAULT_LABEL = "default"


@dataclass
class Binary:
    bench: Benchmark
    size_tier: str
    profile: str
    toolchain: Toolchain
    path: Path
    build_argv: list[str]
    build_seconds: float
    stages: dict[str, str]
    samples: dict[str, list[int]] = field(
        default_factory=lambda: {"wall_ns": [], "user_ns": [], "sys_ns": [], "maxrss_bytes": [],
                                 "internal_ns": []}
    )


def parse_args(argv: list[str]) -> argparse.Namespace:
    p = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    p.add_argument("--benchmarks", type=Path, default=REPO / "benchmarks", help="benchmark folder")
    p.add_argument("--profiles-file", type=Path, default=HERE / "profiles.json")
    p.add_argument("--out", type=Path, default=REPO / "build-bench" / "runtime", help="output folder")
    p.add_argument("--profile", default=None,
                   help="comma-separated profiles or groups (e.g. release, O0,O3, all)")
    p.add_argument("--size", default="default", help="comma-separated size tiers (default: default)")
    p.add_argument("--only", default="", help="comma-separated benchmark names")
    p.add_argument("--tags", default="", help="comma-separated tags; a benchmark matching any is run")
    p.add_argument("--languages", default="", help="comma-separated languages (default: all with an adapter)")
    p.add_argument("--compiler", action="append", default=[], metavar="LANG[:LABEL]=PATH",
                   help="compiler for a language; repeat with labels to compare compilers")
    p.add_argument("--noria", action="append", default=[], metavar="LABEL=PATH",
                   help="shorthand for --compiler noria:LABEL=PATH")
    p.add_argument("--runs", type=int, default=3, help="timed runs per binary (default 3)")
    p.add_argument("--warmup", type=int, default=1, help="untimed runs per binary first (default 1)")
    p.add_argument("--seed", type=int, default=1, help="seed for the run-order shuffle")
    p.add_argument("--timeout", type=float, default=300.0, help="seconds before a run is killed")
    p.add_argument("--skip-missing", action="store_true",
                   help="skip languages whose compiler is not installed instead of failing")
    p.add_argument("--compare", type=Path, default=None,
                   help="earlier results.json to compare against (writes compare.md)")
    p.add_argument("--write-expected", action="store_true",
                   help="create missing expected files from the output, if at least two languages "
                        "agree and nothing failed (for adding a benchmark)")
    p.add_argument("--list", action="store_true", help="list benchmarks and exit")
    args = p.parse_args(argv)
    if args.runs < 1:
        p.error("--runs must be at least 1")
    if args.warmup < 0:
        p.error("--warmup must be >= 0")
    # Absolute paths: compilers resolve some paths (e.g. Rust's OUT_DIR in include!)
    # relative to the source file, not the working directory.
    args.out = args.out.resolve()
    args.benchmarks = args.benchmarks.resolve()
    return args


def split(value: str) -> list[str]:
    return [v.strip() for v in value.split(",") if v.strip()]


def load_profiles(path: Path, requested: str | None) -> tuple[dict, list[str]]:
    data = json.loads(path.read_text())
    names = split(requested or data["default"])
    chosen: list[str] = []
    for name in names:
        expanded = data.get("groups", {}).get(name, [name])
        for profile in expanded:
            if profile not in data["profiles"]:
                raise SystemExit(f"unknown profile '{profile}' (known: {', '.join(data['profiles'])}; "
                                 f"groups: {', '.join(data.get('groups', {}))})")
            if profile not in chosen:
                chosen.append(profile)
    return data, chosen


def resolve_toolchains(args, adapters) -> tuple[list[Toolchain], list[str]]:
    wanted = split(args.languages) or sorted(adapters)
    for lang in wanted:
        if lang not in adapters:
            raise SystemExit(f"unknown language '{lang}' (known: {', '.join(sorted(adapters))})")

    specs: dict[str, list[tuple[str, str | None]]] = {}
    for item in [f"noria:{n}" for n in args.noria] + args.compiler:
        if "=" not in item:
            raise SystemExit(f"--compiler/--noria expects LANG[:LABEL]=PATH, got '{item}'")
        lhs, path = item.split("=", 1)
        lang, _, label = lhs.partition(":")
        if lang not in adapters:
            raise SystemExit(f"unknown language '{lang}' in '{item}'")
        specs.setdefault(lang, []).append((label or DEFAULT_LABEL, path))

    toolchains: list[Toolchain] = []
    warnings: list[str] = []
    for lang in wanted:
        adapter = adapters[lang]
        for label, path in specs.get(lang, [(DEFAULT_LABEL, None)]):
            if lang == "noria" and path is None:
                # Relative default resolved against the repo, so the runner works from any cwd.
                path = os.environ.get(adapter.env_override) or str(REPO / adapter.default_command)
            try:
                toolchains.append(adapter.resolve(label, path))
            except ToolchainError as exc:
                if not args.skip_missing:
                    raise SystemExit(f"{exc} (install it, pass --compiler, or use --skip-missing)")
                warnings.append(f"skipped {adapter.display}: {exc}")
    labels = [t.key for t in toolchains]
    if len(set(labels)) != len(labels):
        raise SystemExit("each LANG:LABEL may be given only once")
    return toolchains, warnings


def select_benchmarks(args, adapters) -> list[Benchmark]:
    try:
        benches = discover(args.benchmarks, adapters, allow_missing_expected=args.write_expected)
    except ManifestError as exc:
        raise SystemExit(str(exc))
    only, tags = set(split(args.only)), set(split(args.tags))
    unknown = only - {b.name for b in benches}
    if unknown:
        raise SystemExit(f"unknown benchmark(s): {', '.join(sorted(unknown))}")
    if only:
        benches = [b for b in benches if b.name in only]
    if tags:
        benches = [b for b in benches if tags & set(b.tags)]
    return benches


def record_failure(bench: Benchmark, tier: str, profile: str, tc: Toolchain, stage: str,
                   detail: str, errors: list[dict]) -> None:
    """Record a failure; failures listed in the manifest's known_failures do not fail the run."""
    known = bench.known_failure(tc.language, tier, profile)
    entry = {"benchmark": bench.name, "size": tier, "profile": profile, "toolchain": tc.key,
             "stage": stage, "detail": detail}
    where = f"{bench.name}/{tier}/{profile}/{tc.key}"
    first = detail.strip().splitlines()[0] if detail.strip() else ""
    if known:
        entry["known_failure"] = known.reason
        KNOWN.append(entry)
        print(f"  known failure {where} ({stage}): {first}")
    else:
        errors.append(entry)
        print(f"  {stage.upper()} FAILED {where}: {first}", file=sys.stderr)


KNOWN: list[dict] = []  # failures the manifests expect (known compiler/stdlib bugs)
FIXED: list[dict] = []  # known failures that passed this time


def build_all(args, benches, toolchains, adapters, profiles, chosen, errors, skipped) -> list[Binary]:
    tiers = split(args.size)
    binaries: list[Binary] = []
    build_root = args.out / "build"
    for bench in benches:
        for tier in tiers:
            if tier not in bench.sizes:
                skipped.append({"benchmark": bench.name, "size": tier, "reason": "no such size tier"})
        bench_tiers = [t for t in tiers if t in bench.sizes]
        for profile in chosen:
            for tc in toolchains:
                adapter = adapters[tc.language]
                if tc.language not in bench.languages:
                    continue
                missing = bench.missing_features(tc.language, adapter.features)
                if missing:
                    skipped.append({"benchmark": bench.name, "language": tc.language,
                                    "reason": f"needs {', '.join(missing)}"})
                    continue
                flags = (profiles["language_defaults"].get(tc.language, [])
                         + profiles["profiles"][profile]["flags"].get(tc.language, []))
                # Embedded sizes need one binary per tier; args/stdin reuse one binary.
                per_tier = bench.input == "embedded"
                shared: tuple[Path, list[str], float] | None = None
                for tier in bench_tiers:
                    out_dir = build_root / bench.name / profile / f"{tc.language}-{tc.label}" / (
                        tier if per_tier else "any")
                    binary = out_dir / f"{bench.name}.bin"
                    if per_tier or shared is None:
                        req = BuildRequest(
                            sources=bench.languages[tc.language], out_dir=out_dir, binary=binary,
                            flags=flags, size=bench.sizes[tier].value if per_tier else None,
                        )
                        if binary.exists():
                            binary.unlink()
                        start = time.perf_counter()
                        try:
                            argv = adapter.build(tc, req)
                        except ToolchainError as exc:
                            record_failure(bench, tier, profile, tc, "build", str(exc), errors)
                            continue
                        shared = (binary, argv, time.perf_counter() - start)
                    path, argv, seconds = shared
                    binaries.append(Binary(bench, tier, profile, tc, path, argv, seconds,
                                           adapter.stage_levels(flags)))
                    print(f"  built {bench.name}/{tier}/{profile}/{tc.key} ({seconds:.1f}s)")
    return binaries


def measure_all(args, binaries, adapters, errors) -> dict[tuple[str, str], tuple[str, set[str]]]:
    """Check and time every binary. Returns, for outputs checked only across languages
    (no expected file yet), (bench, tier) -> (output, languages that produced it)."""
    rng = random.Random(args.seed)
    references: dict[tuple[str, str], tuple[str, str]] = {}  # (bench, tier) -> (output, source)
    agreeing: dict[tuple[str, str], set[str]] = {}
    groups: dict[tuple[str, str, str], list[Binary]] = {}
    for b in binaries:
        groups.setdefault((b.bench.name, b.size_tier, b.profile), []).append(b)

    failed: set[int] = set()

    def run_and_check(b: Binary, timed: bool) -> None:
        size = b.bench.sizes[b.size_tier]
        argv = adapters[b.toolchain.language].run_command(b.path, size.value, b.bench.input)
        result = run_once(argv, size.stdin, args.timeout)
        where = f"{b.bench.name}/{b.size_tier}/{b.profile}/{b.toolchain.key}"
        problem = None
        if result.timed_out:
            problem = f"timed out after {args.timeout:.0f}s"
        elif result.exit_code != 0:
            problem = f"exit code {result.exit_code}: {result.stderr.strip()[:500]}"
        else:
            out = normalize_output(result.stdout)
            key = (b.bench.name, b.size_tier)
            expected_file = b.bench.expected.get(b.size_tier)
            if key not in references:
                if expected_file and expected_file.exists():
                    references[key] = (normalize_output(expected_file.read_text()),
                                       str(expected_file.relative_to(REPO)))
                else:
                    references[key] = (out, where)
                    agreeing[key] = set()
            ref, source = references[key]
            if out != ref:
                problem = (f"output differs from {source}:\n--- expected\n{ref[:500]}\n"
                           f"--- got\n{out[:500]}")
            elif key in agreeing:
                agreeing[key].add(b.toolchain.language)
            if b.bench.timing == "internal" and result.internal_ns is None:
                problem = "timing is 'internal' but the program printed no BENCH_NS= line"
        if problem:
            record_failure(b.bench, b.size_tier, b.profile, b.toolchain, "run", problem, errors)
            failed.add(id(b))
            return
        known = b.bench.known_failure(b.toolchain.language, b.size_tier, b.profile)
        if known and not any(f["toolchain"] == b.toolchain.key and f["benchmark"] == b.bench.name
                             and f["size"] == b.size_tier and f["profile"] == b.profile for f in FIXED):
            FIXED.append({"benchmark": b.bench.name, "size": b.size_tier, "profile": b.profile,
                          "toolchain": b.toolchain.key, "known_failure": known.reason})
            print(f"  known failure now passes: {where} (remove it from known_failures)")
        if timed:
            s = b.samples
            s["wall_ns"].append(result.wall_ns)
            s["user_ns"].append(result.user_ns)
            s["sys_ns"].append(result.sys_ns)
            s["maxrss_bytes"].append(result.maxrss_bytes)
            if result.internal_ns is not None:
                s["internal_ns"].append(result.internal_ns)

    for (name, tier, profile), group in groups.items():
        print(f"  timing {name}/{tier}/{profile}: {len(group)} binaries x "
              f"({args.warmup} warm-up + {args.runs} runs)")
        for _ in range(args.warmup):
            for b in group:
                if id(b) not in failed:
                    run_and_check(b, timed=False)
        for _ in range(args.runs):
            order = list(group)
            rng.shuffle(order)  # spread slow moments on a shared VM across languages
            for b in order:
                if id(b) not in failed:
                    run_and_check(b, timed=True)
    for b in binaries:
        if id(b) in failed:
            b.samples = {k: [] for k in b.samples}
    return {key: (references[key][0], langs) for key, langs in agreeing.items()}


def write_expected(benches, unverified, errors) -> None:
    failed = {e["benchmark"] for e in errors}
    by_name = {b.name: b for b in benches}
    for (name, tier), (output, langs) in sorted(unverified.items()):
        target = by_name[name].expected.get(tier) or by_name[name].root / (
            "expected.txt" if tier == "default" else f"expected.{tier}.txt")
        if name in failed:
            print(f"  not writing {target.relative_to(REPO)}: {name} had errors", file=sys.stderr)
        elif len(langs) < 2:
            print(f"  not writing {target.relative_to(REPO)}: only {', '.join(langs) or 'no language'} "
                  f"produced output; need two languages to agree", file=sys.stderr)
        else:
            target.write_text(output + "\n")
            print(f"  wrote {target.relative_to(REPO)} (agreed: {', '.join(sorted(langs))})")


def file_sha256(path: Path) -> str | None:
    """Lets reports tell two compilers that emitted the same binary (any timing difference is
    pure noise) from a real code change."""
    if not path.exists():
        return None
    digest = hashlib.sha256()
    with open(path, "rb") as f:
        for chunk in iter(lambda: f.read(1 << 20), b""):
            digest.update(chunk)
    return digest.hexdigest()


def stats(values: list[int]) -> dict | None:
    if not values:
        return None
    n = len(values)
    mean = sum(values) / n
    var = sum((v - mean) ** 2 for v in values) / (n - 1) if n > 1 else 0.0
    return {"n": n, "mean": mean, "min": min(values), "max": max(values), "stdev": var ** 0.5}


def write_outputs(args, binaries, toolchains, profiles, chosen, errors, skipped, warnings, started,
                  rss_floor: int | None) -> dict:
    rows = []
    for b in binaries:
        rows.append({
            "benchmark": b.bench.name,
            "tags": b.bench.tags,
            "size": b.size_tier,
            "size_value": b.bench.sizes[b.size_tier].value,
            "profile": b.profile,
            "language": b.toolchain.language,
            "label": b.toolchain.label,
            "compiler_version": b.toolchain.version,
            "build_argv": b.build_argv,
            "build_seconds": round(b.build_seconds, 3),
            "binary_bytes": b.path.stat().st_size if b.path.exists() else None,
            "binary_sha256": file_sha256(b.path),
            "stages": b.stages,
            "timing": b.bench.timing,
            "samples": b.samples,
            "stats": {k: stats(v) for k, v in b.samples.items() if v},
        })
    doc = {
        "schema_version": RESULTS_SCHEMA_VERSION,
        "started": started,
        "finished": dt.datetime.now(dt.timezone.utc).isoformat(timespec="seconds"),
        "host": {**host_info(), "rss_floor_bytes": rss_floor},
        "git": git_info(REPO),
        "settings": {
            "runs": args.runs, "warmup": args.warmup, "seed": args.seed, "profiles": chosen,
            "sizes": split(args.size), "timeout_s": args.timeout,
            "profile_definitions": {p: profiles["profiles"][p] for p in chosen},
            "language_defaults": profiles["language_defaults"],
        },
        "toolchains": [{"language": t.language, "label": t.label, "path": t.path, "version": t.version}
                       for t in toolchains],
        "results": rows,
        "skipped": skipped,
        "errors": errors,
        "known_failures": KNOWN,
        "fixed_known_failures": FIXED,
        "warnings": warnings,
    }
    args.out.mkdir(parents=True, exist_ok=True)
    (args.out / "results.json").write_text(json.dumps(doc, indent=2) + "\n")

    with open(args.out / "results.csv", "w", newline="") as f:
        w = csv.writer(f)
        w.writerow(["benchmark", "size", "profile", "language", "label", "run",
                    "wall_ns", "user_ns", "sys_ns", "maxrss_bytes", "binary_bytes"])
        for r in rows:
            s = r["samples"]
            for i in range(len(s["wall_ns"])):
                w.writerow([r["benchmark"], r["size"], r["profile"], r["language"], r["label"], i + 1,
                            s["wall_ns"][i], s["user_ns"][i], s["sys_ns"][i], s["maxrss_bytes"][i],
                            r["binary_bytes"]])

    (args.out / "summary.md").write_text(report.summarize(doc))
    return doc


def main(argv: list[str]) -> int:
    args = parse_args(argv)
    adapters = registry()
    benches = select_benchmarks(args, adapters)
    if args.list:
        for b in benches:
            langs = ", ".join(sorted(b.languages))
            print(f"{b.name:24} [{', '.join(b.tags)}] sizes={','.join(b.sizes)} langs={langs}")
        return 0
    if not benches:
        raise SystemExit("no benchmarks selected")

    profiles, chosen = load_profiles(args.profiles_file, args.profile)
    toolchains, warnings = resolve_toolchains(args, adapters)
    for w in warnings:
        print(f"warning: {w}", file=sys.stderr)
    for t in toolchains:
        print(f"{t.key:20} {t.version}  ({t.path})")

    started = dt.datetime.now(dt.timezone.utc).isoformat(timespec="seconds")
    errors: list[dict] = []
    skipped: list[dict] = []
    print(f"building {len(benches)} benchmark(s) for profile(s) {', '.join(chosen)}")
    binaries = build_all(args, benches, toolchains, adapters, profiles, chosen, errors, skipped)
    print("checking output and timing")
    # Measured before and after timing: this process's own memory (the floor on Linux) can grow.
    floors = [rss_floor_bytes(args.timeout)]
    unverified = measure_all(args, binaries, adapters, errors)
    floors.append(rss_floor_bytes(args.timeout))
    rss_floor = max((f for f in floors if f is not None), default=None)
    if args.write_expected:
        write_expected(benches, unverified, errors)
    elif unverified:
        print("note: no expected file for " + ", ".join(f"{n}/{t}" for n, t in sorted(unverified))
              + "; outputs were only checked against each other")
    doc = write_outputs(args, binaries, toolchains, profiles, chosen, errors, skipped, warnings, started,
                        rss_floor)

    summary = (args.out / "summary.md").read_text()
    if args.compare:
        base = json.loads(args.compare.read_text())
        comparison = report.compare(base, doc)
        (args.out / "compare.md").write_text(comparison)
        summary += "\n" + comparison
    print()
    print(summary)
    print(f"results: {args.out}/results.json, results.csv, summary.md")
    if errors:
        print(f"{len(errors)} error(s); see results.json 'errors'", file=sys.stderr)
        return 1
    return 0


if __name__ == "__main__":
    sys.exit(main(sys.argv[1:]))
