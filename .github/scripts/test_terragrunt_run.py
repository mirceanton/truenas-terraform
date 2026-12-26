"""Tests for terragrunt-run.sh, with a stub `terragrunt` on PATH.

Run with: uv run --with pytest pytest .github/scripts/test_terragrunt_run.py
"""

import json
import os
import shutil
import subprocess
from pathlib import Path

import pytest

SCRIPT = Path(__file__).with_name("terragrunt-run.sh")

# Takes the next line of $STUB_DIR/<init|plan|apply> as its behaviour, repeating the last one:
#   <exit code> <unit result, or "none" for an empty report> <last log line...>
STUB = r"""#!/usr/bin/env bash
echo "$*" >>"$STUB_DIR/calls"
while [ "$1" != -- ]; do
  if [ "$1" = --report-file ]; then report=$2; fi
  shift
done
kind=$2
n=$(grep -c -- "-- $kind" "$STUB_DIR/calls")
read -r code result line < <(head -n "$n" "$STUB_DIR/$kind" | tail -n 1)
echo "$kind call $n"
echo "a line on stderr" >&2
echo "$line"
if [ "$result" = none ]; then echo "[]" >"$report"
else printf '[\n  {\n    "Name": "infrastructure/truenas",\n    "Result": "%s"\n  }\n]\n' "${result//_/ }" >"$report"; fi
if [ "$code" = hang ]; then exec sleep 30; fi
exit "$code"
"""

NO_CHANGES = "0 succeeded No changes. Your infrastructure matches the configuration."
CHANGES = "2 succeeded Plan: 1 to add, 0 to change, 0 to destroy."
ERROR = "1 failed Error: Unable to connect"
APPLIED = "0 succeeded Apply complete! Resources: 0 added, 10 changed, 0 destroyed."
APPLIED_NOTHING = "0 succeeded Apply complete! Resources: 0 added, 0 changed, 0 destroyed."


class Runner:
    def __init__(self, tmp_path: Path):
        self.dir = tmp_path
        self.out = tmp_path / "work" / "out"
        self.github_output = tmp_path / "github_output"
        self.bin = tmp_path / "bin"
        self.bin.mkdir()
        (tmp_path / "work").mkdir()
        self.stub("terragrunt", STUB)

    def stub(self, name: str, content: str) -> None:
        path = self.bin / name
        path.write_text(content)
        path.chmod(0o755)

    def env(self, **extra: str) -> dict[str, str]:
        env = {k: v for k, v in os.environ.items() if not k.startswith(("TERRAGRUNT_RUN_", "TG_"))}
        return env | {
            "PATH": f"{self.bin}:{env['PATH']}",
            "STUB_DIR": str(self.dir),
            "GITHUB_OUTPUT": str(self.github_output),
            "TERRAGRUNT_RUN_DELAY": "0",
        } | extra

    def __call__(self, command: str, *behaviour: str, init: tuple = (NO_CHANGES,), **env: str):
        (self.dir / "init").write_text("\n".join(init) + "\n")
        (self.dir / command).write_text("\n".join(behaviour) + "\n")
        # The relative output directory is what the workflows pass.
        return subprocess.run(
            [SCRIPT, command, "out"], cwd=self.dir / "work", env=self.env(**env),
            capture_output=True, text=True, timeout=20,
        )

    def calls(self, kind: str) -> list[str]:
        lines = (self.dir / "calls").read_text().splitlines()
        return [line for line in lines if f"-- {kind}" in line]

    @property
    def verdict(self) -> str:
        verdict = (self.out / "verdict").read_text().strip()
        assert self.github_output.read_text() == f"verdict={verdict}\n"
        return verdict

    @property
    def log(self) -> str:
        return (self.out / "output.txt").read_text()


@pytest.fixture
def run(tmp_path):
    return Runner(tmp_path)


@pytest.mark.parametrize(
    ("command", "behaviour", "verdict", "exit_code", "attempts"),
    [
        ("plan", NO_CHANGES, "clean", 0, 1),
        ("plan", CHANGES, "changed", 0, 1),
        ("plan", ERROR, "failed", 1, 3),
        ("apply", APPLIED_NOTHING, "clean", 0, 1),
        ("apply", APPLIED, "changed", 0, 1),
        ("apply", ERROR, "failed", 1, 5),
        ("apply", "2 failed Error: exit code 2 has no special meaning for an apply", "failed", 1, 5),
    ],
)
def test_verdict(run, command, behaviour, verdict, exit_code, attempts):
    result = run(command, behaviour)

    assert run.verdict == verdict
    assert result.returncode == exit_code
    assert len(run.calls("init")) == 1
    assert len(run.calls(command)) == attempts
    assert json.loads((run.out / "report.json").read_text())

    # The log holds the last attempt only, stderr included, and was streamed as well.
    assert run.log == f"{command} call {attempts}\na line on stderr\n{behaviour.split(' ', 2)[2]}\n"
    assert run.log in result.stdout


def test_terragrunt_arguments(run):
    run("plan", NO_CHANGES)
    run("apply", APPLIED)

    options = f"run --all --no-color --report-file {run.out.resolve()}/report.json --report-format json --"
    assert run.calls("init")[0] == f"{options} init -upgrade"
    assert run.calls("plan") == [f"{options} plan --detailed-exitcode"]
    assert run.calls("apply") == [f"{options} apply -auto-approve"]


@pytest.mark.parametrize(
    "behaviour",
    ["2 failed Error: a hook exited with 2", "2 early_exit skipped", "0 none declined at the prompt"],
)
def test_report_overrules_the_exit_code(run, behaviour):
    assert run("plan", behaviour).returncode == 1
    assert run.verdict == "failed"


def test_recovers_after_a_failed_attempt(run):
    result = run("plan", ERROR, CHANGES)

    assert run.verdict == "changed"
    assert result.returncode == 0
    assert len(run.calls("plan")) == 2
    assert "Unable to connect" not in run.log


def test_failing_init_is_retried_and_reported(run):
    result = run("plan", NO_CHANGES, init=(ERROR,))

    assert run.verdict == "failed"
    assert result.returncode == 1
    assert len(run.calls("init")) == 3
    assert run.calls("plan") == []
    assert "Unable to connect" in run.log


def test_overrides(run):
    run("plan", ERROR, TERRAGRUNT_RUN_INIT_ATTEMPTS="0", TERRAGRUNT_RUN_ATTEMPTS="1")

    assert run.calls("init") == []
    assert len(run.calls("plan")) == 1


def test_works_without_github_output(run):
    assert run("plan", CHANGES, GITHUB_OUTPUT="").returncode == 0
    assert (run.out / "verdict").read_text() == "changed\n"


@pytest.mark.skipif(not shutil.which("timeout"), reason="needs GNU timeout")
@pytest.mark.parametrize("command", ["plan", "apply"])
def test_attempt_that_hangs_times_out(run, command):
    result = run(command, "hang succeeded hanging", TERRAGRUNT_RUN_TIMEOUT="1", TERRAGRUNT_RUN_ATTEMPTS="2")

    assert run.verdict == "failed"
    assert result.returncode == 1
    assert len(run.calls(command)) == 2


@pytest.mark.parametrize(
    ("command", "limits"),
    [
        ("plan", ["--kill-after=60 300 terragrunt", "--kill-after=60 600 terragrunt"]),
        # An apply is never killed the hard way.
        ("apply", ["--kill-after=60 300 terragrunt", "--foreground 600 terragrunt"]),
    ],
)
def test_time_limits(run, command, limits):
    run.stub("timeout", '#!/usr/bin/env bash\necho "$1 $2 $3" >>"$STUB_DIR/limits"\nshift 2\nexec "$@"\n')
    run(command, "0 succeeded done")

    assert (run.dir / "limits").read_text().splitlines() == limits


@pytest.mark.parametrize("args", [[], ["plan"], ["destroy", "out"], ["plan", "out", "extra"]])
def test_wrong_usage(run, args):
    result = subprocess.run([SCRIPT, *args], cwd=run.dir, env=run.env(), capture_output=True, text=True)

    assert result.returncode == 64
    assert "Usage:" in result.stderr
    assert not (run.dir / "calls").exists()
