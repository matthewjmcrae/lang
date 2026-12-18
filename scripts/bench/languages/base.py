"""Language adapter interface for the runtime benchmark runner.

An adapter knows how to find one language's toolchain, compile a benchmark's
sources for a flag profile, and run the result. Adding a language means adding
one module in this package that defines ``ADAPTER``; the runner discovers it.

Benchmarks get their problem size in one of three ways (the manifest's
``input`` field):

* ``embedded``: the size is a compile-time constant. Each adapter injects it in
  its language's natural way (see ``write_size_source``), so every size tier is
  its own binary. This is the only option while Noria has no argv or stdin.
* ``args``: one binary per profile; the size is passed as ``argv[1]``.
* ``stdin``: one binary per profile; a per-size input file is piped to stdin.
"""

from __future__ import annotations

import os
import shutil
import subprocess
from dataclasses import dataclass, field
from pathlib import Path


class ToolchainError(RuntimeError):
    """Raised when a toolchain is missing or a build fails."""


@dataclass
class Toolchain:
    """One concrete compiler for a language, e.g. ``noria`` labelled ``pr``."""

    language: str
    label: str
    path: str
    version: str = "unknown"
    extra: dict = field(default_factory=dict)

    @property
    def key(self) -> str:
        return f"{self.language}:{self.label}"


@dataclass
class BuildRequest:
    sources: list[Path]  # entry file first
    out_dir: Path  # private scratch dir for this build
    binary: Path  # where the executable must end up
    flags: list[str]  # profile flags + language defaults
    size: int | None  # set only for input == "embedded"


class Adapter:
    #: Short id used in manifests, profiles and results (e.g. "cpp").
    name: str = ""
    #: Human-readable name for reports (e.g. "C++").
    display: str = ""
    #: Source file extensions this adapter accepts, for manifest validation.
    extensions: tuple[str, ...] = ()
    #: Default executable looked up on PATH when no --compiler override is given.
    default_command: str = ""
    #: Environment variable that overrides the default executable.
    env_override: str = ""
    #: Language features this toolchain supports. Manifests may list
    #: ``requires: {lang: [feature, ...]}``; unmet requirements skip the
    #: benchmark for that language instead of failing the run.
    features: frozenset[str] = frozenset()

    # ---- toolchain discovery -------------------------------------------------

    def resolve(self, label: str, path: str | None) -> Toolchain:
        """Find the compiler executable and its version."""
        candidate = path or os.environ.get(self.env_override or "", "") or self.default_command
        resolved = shutil.which(candidate) or (candidate if Path(candidate).is_file() else None)
        if not resolved:
            raise ToolchainError(f"{self.display}: compiler '{candidate}' not found")
        # Absolute, but do not follow symlinks: multiplexers such as the rustup proxy
        # (~/.cargo/bin/rustc -> rustup), ccache, or clang++ -> clang pick their
        # behaviour from the name they were invoked as.
        absolute = os.path.abspath(resolved)
        return Toolchain(
            language=self.name,
            label=label,
            path=absolute,
            version=self.version(absolute),
        )

    def version(self, path: str) -> str:
        try:
            out = subprocess.run(
                [path, "--version"], capture_output=True, text=True, timeout=30
            )
        except (OSError, subprocess.TimeoutExpired):
            return "unknown"
        text = (out.stdout or out.stderr).strip().splitlines()
        return text[0] if text else "unknown"

    # ---- building ------------------------------------------------------------

    def write_size_source(self, req: BuildRequest) -> list[Path]:
        """Make ``req.size`` visible to the program; return the sources to compile."""
        raise NotImplementedError

    def build_command(self, tc: Toolchain, req: BuildRequest, sources: list[Path]) -> tuple[list[str], dict]:
        """Return (argv, extra environment) that compiles ``sources`` to ``req.binary``."""
        raise NotImplementedError

    def build(self, tc: Toolchain, req: BuildRequest) -> list[str]:
        req.out_dir.mkdir(parents=True, exist_ok=True)
        sources = self.write_size_source(req) if req.size is not None else list(req.sources)
        argv, env_extra = self.build_command(tc, req, sources)
        env = dict(os.environ)
        env.update(env_extra)
        proc = subprocess.run(argv, capture_output=True, text=True, env=env)
        if proc.returncode != 0 or not req.binary.exists():
            output = (proc.stdout + proc.stderr).strip()
            first = next((line for line in output.splitlines() if line.strip()), "no output")
            raise ToolchainError(
                f"{self.display} build failed (exit {proc.returncode}): {first}\n"
                f"$ {' '.join(argv)}\n{output}"
            )
        return argv

    # ---- reporting -----------------------------------------------------------

    def stage_levels(self, flags: list[str]) -> dict[str, str]:
        """Optimization level each pipeline stage actually used for ``flags``.

        The report flags profiles where stages disagree (for example an IR
        optimizer at -O0 feeding a code generator at its default -O2), because
        such rows are not like-for-like with other languages at that profile.
        """
        return {}

    def run_command(self, binary: Path, size: int | None, input_mode: str) -> list[str]:
        argv = [str(binary)]
        if input_mode == "args" and size is not None:
            argv.append(str(size))
        return argv


def opt_level(flags: list[str], default: str = "-O0") -> str:
    """Last -O<n> flag in ``flags`` (compilers honour the last one)."""
    level = default
    for flag in flags:
        if flag.startswith("-O") and len(flag) <= 4:
            level = flag
    return level
