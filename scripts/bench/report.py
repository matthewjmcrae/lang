#!/usr/bin/env python3
"""Markdown reports for runtime benchmark results.

  report.py summary results.json            # per-profile tables
  report.py compare base.json head.json     # before/after, matched by benchmark/size/profile/language
"""

from __future__ import annotations

import json
import sys
from pathlib import Path

DISPLAY = {"noria": "Noria", "cpp": "C++", "rust": "Rust"}
FAST_NS = 20_000_000  # below this, process start-up dominates (or the work was folded away)
# Changes smaller than this are reported as noise even when the min-max ranges do not overlap:
# with 3 runs, two identical binaries were measured up to a few percent apart (docs/BENCHMARKS.md).
NOISE_FLOOR_PCT = 3.0
# A peak-memory value this close to the measured floor (see measure.rss_floor_bytes) says only
# that the program used no more than the floor.
RSS_FLOOR_MARGIN = 1.05


def display(language: str) -> str:
    return DISPLAY.get(language, language)


def fmt_ns(ns: float) -> str:
    ms = ns / 1e6
    if ms >= 100:
        return f"{ms:.0f} ms"
    if ms >= 10:
        return f"{ms:.1f} ms"
    return f"{ms:.2f} ms"


def fmt_mib(n: float) -> str:
    return f"{n / 2**20:.1f} MiB"


def fmt_cell(st: dict | None) -> str:
    if not st:
        return "—"
    if st["n"] == 1:
        return fmt_ns(st["mean"])
    return f"{fmt_ns(st['mean'])} ({fmt_ns(st['min'])}–{fmt_ns(st['max'])})"


def same_binary(a: dict | None, b: dict | None) -> bool:
    """Both rows ran byte-identical executables, so any timing difference between them is noise."""
    sha = (a or {}).get("binary_sha256")
    return bool(sha) and sha == (b or {}).get("binary_sha256")


def change(before: dict, after: dict, identical: bool = False) -> str:
    """Percent change of the mean; '~noise' when the min–max ranges overlap or the change is
    under NOISE_FLOOR_PCT. With ``identical`` (same binary), the change is reported as noise."""
    pct = (after["mean"] - before["mean"]) / before["mean"] * 100
    if identical:
        return f"same binary: noise ({pct:+.1f}%)"
    if before.get("n", 2) < 2 or after.get("n", 2) < 2:
        return f"{pct:+.1f}% (1 run: no noise estimate)"
    overlap = after["min"] <= before["max"] and before["min"] <= after["max"]
    if overlap or abs(pct) < NOISE_FLOOR_PCT:
        return f"~noise ({pct:+.1f}%)"
    word = "slower" if pct > 0 else "faster"
    return f"**{pct:+.1f}%** {word}"


def toolchain_columns(rows: list[dict]) -> list[tuple[str, str]]:
    """Ordered (language, label) pairs: Noria first, then other languages alphabetically."""
    seen: list[tuple[str, str]] = []
    for r in rows:
        key = (r["language"], r["label"])
        if key not in seen:
            seen.append(key)
    return sorted(seen, key=lambda k: (k[0] != "noria", k[0]))  # stable: keeps label order


def column_title(key: tuple[str, str], keys: list[tuple[str, str]]) -> str:
    lang, label = key
    multiple = sum(1 for k in keys if k[0] == lang) > 1
    return f"{display(lang)} ({label})" if multiple else display(lang)


def wall(r: dict) -> dict | None:
    st = r.get("stats", {})
    return st.get("internal_ns") or st.get("wall_ns")


def summarize(doc: dict) -> str:
    out: list[str] = []
    settings = doc["settings"]
    git = doc.get("git", {})
    host = doc.get("host", {})
    floor = host.get("rss_floor_bytes")
    out.append("## Runtime benchmarks: Noria vs C++ vs Rust\n")
    out.append(
        f"Commit `{(git.get('sha') or '?')[:12]}`{' (dirty)' if git.get('dirty') else ''} · "
        f"{host.get('cpu', '?')} ({host.get('cpus', '?')} CPUs) · {host.get('os', '?')}"
        f"{' · container' if host.get('in_container') else ''}\n"
    )
    out.append(
        f"Each cell: mean wall time of {settings['runs']} run(s) after {settings['warmup']} "
        f"untimed warm-up(s), with (min–max). Run order is shuffled within each round. "
        f"Ratios divide Noria's mean by the other language's mean (lower is better for Noria).\n"
    )
    out.append("| Toolchain | Version |\n| --- | --- |")
    for t in doc["toolchains"]:
        out.append(f"| {display(t['language'])} ({t['label']}) | `{t['version']}` |")
    out.append("")

    results = doc["results"]
    for profile in settings["profiles"]:
        rows = [r for r in results if r["profile"] == profile]
        if not rows:
            continue
        pdef = settings["profile_definitions"][profile]
        flags = "; ".join(f"{display(lang)} `{' '.join(f)}`" for lang, f in pdef["flags"].items())
        out.append(f"### Profile `{profile}`\n")
        out.append(f"{pdef.get('description', '')} Flags: {flags}.\n")

        keys = toolchain_columns(rows)
        noria_keys = [k for k in keys if k[0] == "noria"]
        others = [k for k in keys if k[0] != "noria"]
        multi = {lang for lang, _ in keys if sum(1 for k in keys if k[0] == lang) > 1}

        header = ["Benchmark", "Size"] + [column_title(k, keys) for k in keys]
        for lang in sorted(multi):
            labels = [lab for lng, lab in keys if lng == lang]
            for lab in labels[1:]:
                header.append(f"{display(lang)} {lab} vs {labels[0]}")
        ratio_noria = noria_keys[-1] if noria_keys else None
        if ratio_noria:
            for k in others:
                header.append(f"Noria ÷ {column_title(k, keys)}")
        out.append("| " + " | ".join(header) + " |")
        out.append("| --- | --- |" + " ---: |" * (len(header) - 2))

        footnotes: set[str] = set()
        by_bench: dict[tuple[str, str], dict[tuple[str, str], dict]] = {}
        for r in rows:
            by_bench.setdefault((r["benchmark"], r["size"]), {})[(r["language"], r["label"])] = r
        for (bench, size), cells in sorted(by_bench.items()):
            line = [bench, size]
            for k in keys:
                r = cells.get(k)
                st = wall(r) if r else None
                mark = ""
                if r and r["stages"] and r["stages"].get("ir_opt") != r["stages"].get("codegen"):
                    mark += "†"
                    footnotes.add(
                        f"† {display(k[0])}: IR optimization at {r['stages']['ir_opt']} but code "
                        f"generation at {r['stages']['codegen']}, so this column is not like-for-like "
                        f"with the other languages at `{profile}`."
                    )
                if st and st["mean"] < FAST_NS:
                    mark += "‡"
                    footnotes.add("‡ Under 20 ms: dominated by process start-up, or the compiler "
                                  "folded the work away. Raise the size tier before reading into it.")
                line.append(fmt_cell(st) + mark)
            for lang in sorted(multi):
                labels = [lab for lng, lab in keys if lng == lang]
                base = cells.get((lang, labels[0]))
                for lab in labels[1:]:
                    other = cells.get((lang, lab))
                    if base and other and wall(base) and wall(other):
                        line.append(change(wall(base), wall(other), same_binary(base, other)))
                    else:
                        line.append("—")
            if ratio_noria:
                nr = cells.get(ratio_noria)
                for k in others:
                    o = cells.get(k)
                    if nr and o and wall(nr) and wall(o):
                        line.append(f"{wall(nr)['mean'] / wall(o)['mean']:.2f}×")
                    else:
                        line.append("—")
            out.append("| " + " | ".join(line) + " |")
        out.append("")
        for note in sorted(footnotes):
            out.append(note + "\n")

        # Secondary metrics: peak memory and binary size.
        out.append("<details><summary>Peak memory and binary size</summary>\n")
        if floor:
            out.append(f"Peak memory is the largest of the timed runs. A trivial program measured "
                       f"{fmt_mib(floor)} on this host: on Linux a child's peak includes memory "
                       f"inherited from the harness before exec. Values at that floor are shown "
                       f"as \"≤ floor\" and say only that the program used no more.\n")
        out.append("| Benchmark | Size | " + " | ".join(
            f"{column_title(k, keys)} RSS / binary" for k in keys) + " |")
        out.append("| --- | --- |" + " ---: |" * len(keys))
        for (bench, size), cells in sorted(by_bench.items()):
            line = [bench, size]
            for k in keys:
                r = cells.get(k)
                rss = (r or {}).get("stats", {}).get("maxrss_bytes")
                size_b = (r or {}).get("binary_bytes")
                if rss and size_b:
                    at_floor = floor and rss["max"] <= floor * RSS_FLOOR_MARGIN
                    mem = f"≤ floor ({fmt_mib(floor)})" if at_floor else fmt_mib(rss["max"])
                    line.append(f"{mem} / {size_b / 1024:.0f} KiB")
                else:
                    line.append("—")
            out.append("| " + " | ".join(line) + " |")
        out.append("\n</details>\n")

    if doc.get("skipped"):
        out.append("**Skipped:**\n")
        for s in doc["skipped"]:
            what = "/".join(str(s[k]) for k in ("benchmark", "size", "language") if k in s)
            out.append(f"- {what}: {s['reason']}")
        out.append("")
    if doc.get("known_failures"):
        out.append("**Known failures (tracked bugs, not counted as errors):**\n")
        for k in doc["known_failures"]:
            out.append(f"- {k['benchmark']}/{k['size']}/{k['profile']}/{k['toolchain']} "
                       f"({k['stage']}): {k['known_failure']}")
        out.append("")
    if doc.get("fixed_known_failures"):
        out.append("**Known failures that now pass (remove them from the manifest):**\n")
        for k in doc["fixed_known_failures"]:
            out.append(f"- {k['benchmark']}/{k['size']}/{k['profile']}/{k['toolchain']}")
        out.append("")
    if doc.get("errors"):
        out.append("**Errors (the run failed):**\n")
        for e in doc["errors"]:
            first = e["detail"].strip().splitlines()[0] if e["detail"].strip() else ""
            out.append(f"- {e['benchmark']}/{e['size']}/{e['profile']}/{e['toolchain']} "
                       f"({e['stage']}): {first}")
        out.append("")
    for w in doc.get("warnings", []):
        out.append(f"- warning: {w}")
    return "\n".join(out).rstrip() + "\n"


def _index(doc: dict) -> dict[tuple, dict]:
    rows = doc["results"]
    labels_per_lang: dict[str, set[str]] = {}
    for r in rows:
        labels_per_lang.setdefault(r["language"], set()).add(r["label"])
    index = {}
    for r in rows:
        # With one compiler per language, match across files by language alone so
        # results from different machines/labels still line up.
        label = r["label"] if len(labels_per_lang[r["language"]]) > 1 else ""
        index[(r["benchmark"], r["size"], r["profile"], r["language"], label)] = r
    return index


def compare(base: dict, head: dict) -> str:
    out = ["## Comparison with an earlier run\n"]
    bsha = (base.get("git", {}).get("sha") or "?")[:12]
    hsha = (head.get("git", {}).get("sha") or "?")[:12]
    out.append(f"Before: `{bsha}` ({base.get('host', {}).get('cpu', '?')}) · "
               f"After: `{hsha}` ({head.get('host', {}).get('cpu', '?')})\n")
    if base.get("host", {}).get("cpu") != head.get("host", {}).get("cpu"):
        out.append("> Different CPUs: absolute times are not comparable; compare ratios instead.\n")
    out.append("C++ and Rust code does not change between commits, so their rows show how much "
               "the machine itself drifted. Treat Noria changes smaller than that drift as noise.\n")
    out.append("| Benchmark | Size | Profile | Toolchain | Before | After | Change |")
    out.append("| --- | --- | --- | --- | ---: | ---: | ---: |")
    bi, hi = _index(base), _index(head)
    for key in sorted(set(bi) & set(hi), key=lambda k: (k[0], k[1], k[2], k[3] != "noria", k[3], k[4])):
        b, h = wall(bi[key]), wall(hi[key])
        if not b or not h:
            continue
        bench, size, profile, lang, label = key
        name = f"{display(lang)} ({label})" if label else display(lang)
        out.append(f"| {bench} | {size} | {profile} | {name} | {fmt_ns(b['mean'])} | "
                   f"{fmt_ns(h['mean'])} | {change(b, h, same_binary(bi[key], hi[key]))} |")
    only_base = sorted(set(bi) - set(hi))
    only_head = sorted(set(hi) - set(bi))
    if only_base or only_head:
        out.append("")
        out.append(f"Unmatched rows: {len(only_base)} only before, {len(only_head)} only after.")
    return "\n".join(out) + "\n"


def main(argv: list[str]) -> int:
    if len(argv) == 2 and argv[0] == "summary":
        print(summarize(json.loads(Path(argv[1]).read_text())), end="")
        return 0
    if len(argv) == 3 and argv[0] == "compare":
        base, head = (json.loads(Path(p).read_text()) for p in argv[1:])
        print(compare(base, head), end="")
        return 0
    print(__doc__, file=sys.stderr)
    return 2


if __name__ == "__main__":
    sys.exit(main(sys.argv[1:]))
