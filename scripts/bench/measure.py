"""Running one benchmark binary and collecting its cost, plus host metadata."""

from __future__ import annotations

import os
import platform
import shutil
import signal
import subprocess
import sys
import tempfile
import threading
import time
from dataclasses import dataclass
from pathlib import Path

BENCH_NS_PREFIX = "BENCH_NS="


@dataclass
class RunResult:
    exit_code: int
    stdout: str
    stderr: str
    wall_ns: int
    user_ns: int
    sys_ns: int
    maxrss_bytes: int
    timed_out: bool = False
    internal_ns: int | None = None  # reported by the program in "internal" timing mode


def _maxrss_bytes(ru_maxrss: int) -> int:
    # Linux reports kilobytes, macOS bytes.
    return ru_maxrss if sys.platform == "darwin" else ru_maxrss * 1024


def run_once(argv: list[str], stdin: Path | None, timeout_s: float) -> RunResult:
    """Run ``argv`` once. Output goes to temp files so a chatty program cannot block on a pipe."""
    with tempfile.TemporaryFile() as out, tempfile.TemporaryFile() as err:
        stdin_handle = open(stdin, "rb") if stdin else subprocess.DEVNULL
        try:
            start = time.perf_counter_ns()
            proc = subprocess.Popen(argv, stdin=stdin_handle, stdout=out, stderr=err)
            timed_out = threading.Event()

            def kill() -> None:
                timed_out.set()
                try:
                    os.kill(proc.pid, signal.SIGKILL)
                except ProcessLookupError:
                    pass

            timer = threading.Timer(timeout_s, kill)
            timer.start()
            try:
                _, status, usage = os.wait4(proc.pid, 0)
            finally:
                timer.cancel()
            wall = time.perf_counter_ns() - start
            proc.returncode = os.waitstatus_to_exitcode(status)  # keep Popen from reaping again
        finally:
            if stdin:
                stdin_handle.close()
        out.seek(0)
        err.seek(0)
        stdout = out.read().decode(errors="replace")
        stderr = err.read().decode(errors="replace")

    internal = None
    kept: list[str] = []
    for line in stdout.splitlines():
        if line.startswith(BENCH_NS_PREFIX):
            try:
                internal = int(line[len(BENCH_NS_PREFIX):].strip())
            except ValueError:
                kept.append(line)
        else:
            kept.append(line)
    if internal is not None:
        stdout = "\n".join(kept) + ("\n" if kept else "")

    return RunResult(
        exit_code=proc.returncode,
        stdout=stdout,
        stderr=stderr,
        wall_ns=wall,
        user_ns=int(usage.ru_utime * 1e9),
        sys_ns=int(usage.ru_stime * 1e9),
        maxrss_bytes=_maxrss_bytes(usage.ru_maxrss),
        timed_out=timed_out.is_set(),
        internal_ns=internal,
    )


def rss_floor_bytes(timeout_s: float, runs: int = 3) -> int | None:
    """Peak RSS reported for a program that does almost nothing.

    On Linux the child's peak RSS includes the memory it inherited from this Python process
    before it called exec, so no measured program can report less than this. Reports show
    values near the floor as "at floor" instead of as the program's own memory use.
    """
    true = shutil.which("true")
    if not true:
        return None
    peaks = [run_once([true], None, timeout_s).maxrss_bytes for _ in range(runs)]
    return max(peaks)


def normalize_output(text: str) -> str:
    """Compare outputs line by line, ignoring trailing whitespace and a final newline."""
    return "\n".join(line.rstrip() for line in text.rstrip().splitlines())


def cpu_model() -> str:
    try:
        if sys.platform == "darwin":
            return subprocess.run(
                ["sysctl", "-n", "machdep.cpu.brand_string"], capture_output=True, text=True
            ).stdout.strip() or platform.processor()
        with open("/proc/cpuinfo") as f:
            for line in f:
                if line.startswith("model name"):
                    return line.split(":", 1)[1].strip()
    except OSError:
        pass
    return platform.processor() or "unknown"


def host_info() -> dict:
    return {
        "os": platform.platform(),
        "machine": platform.machine(),
        "cpu": cpu_model(),
        "cpus": os.cpu_count(),
        "python": platform.python_version(),
        "github_runner": os.environ.get("RUNNER_NAME"),
        "in_container": Path("/.dockerenv").exists(),
    }


def git_info(repo: Path) -> dict:
    def git(*args: str) -> str:
        try:
            return subprocess.run(
                ["git", "-C", str(repo), *args], capture_output=True, text=True, timeout=30
            ).stdout.strip()
        except (OSError, subprocess.TimeoutExpired):
            return ""

    return {
        "sha": git("rev-parse", "HEAD"),
        "branch": git("rev-parse", "--abbrev-ref", "HEAD"),
        "dirty": bool(git("status", "--porcelain", "--untracked-files=no")),
    }
