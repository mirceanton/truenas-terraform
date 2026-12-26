#!/usr/bin/env python3
# /// script
# requires-python = ">=3.11"
# dependencies = ["jinja2"]
# ///
"""Turns a Terragrunt plan/apply log into a structured markdown comment.

Usage: generate-comment.py [input_file] [output_file] [mode]
  mode: plan (default), apply, drift

If a `report.json` (`terragrunt run --report-file report.json --report-format json`) sits next to the input file, the
unit list and the succeeded/failed/not-run results come from it. Otherwise they are derived from the log alone.
"""

import json
import os
import re
import sys
from dataclasses import dataclass, field
from pathlib import Path

from jinja2 import Environment, FileSystemLoader

# GitHub rejects comment and issue bodies over 65536 characters; stay a little below that.
MAX_BODY_CHARS = 65_000

ANSI_RE = re.compile(r"\x1b\[[0-9;]*m")

# "HH:MM:SS.mmm STDOUT [unit/path] tofu: <content>". Terragrunt pads the level, and drops "tofu: " on its own messages.
LINE_RE = re.compile(
    r"^\S+\s+(?P<level>STDOUT|STDERR|ERROR|WARN|INFO|DEBUG|TRACE)\s+\[(?P<unit>[^\]]+)\]"
    r"(?: (?:tofu|terraform):)? ?(?P<content>.*)$"
)
# These levels only carry init and download noise. They still tell us that a unit exists.
NOISE_LEVELS = {"INFO", "DEBUG", "TRACE"}

# "Plan: 1 to import, 0 to add, ..." and "Apply complete! Resources: 1 imported, 0 added, ..."
SUMMARY_RE = re.compile(r"^(?:Plan|(?P<done>\w+ complete!) Resources): (?P<counts>\d+ .*)$")
COUNT_RE = re.compile(r"(\d+) (?:to )?([a-z]+)")
ERROR_RE = re.compile(r"^[╷│\s]*Error: ")

# OpenTofu says "2 to add" in a plan and "2 added" after an apply. Verbs not listed here are shown as they are.
VERBS = {
    "added": "add",
    "changed": "change",
    "destroyed": "destroy",
    "imported": "import",
    "forgotten": "forget",
}
SYMBOLS = {"add": "+", "change": "~", "destroy": "-"}


@dataclass
class RunInfo:
    """Details of the workflow run, shown in the comment header."""

    apply_status: str = ""
    number: str = ""
    url: str = ""


@dataclass
class Unit:
    name: str
    mode: str
    lines: list[str] = field(default_factory=list)
    counts: dict[str, int] | None = None
    finished: bool = False  # the summary line that ends this kind of run was seen
    outputs_changed: bool = False
    failed: bool = False
    not_run: str = ""  # why the unit did not run

    @property
    def display_name(self) -> str:
        return display_name(self.name)

    @property
    def output(self) -> str:
        return "\n".join(self.lines)

    @property
    def icon(self) -> str:
        if self.not_run:
            return "⏭️"
        if self.failed:
            return "❌"
        if not self.finished:
            return "📤" if self.outputs_changed and self.mode != "apply" else "❓"
        if any(self.counts.values()):
            return "🚀" if self.mode == "apply" else "⚠️"
        return "📤" if self.outputs_changed else "✅"

    @property
    def status_line(self) -> str:
        planned = f" (planned: {self.describe_counts()})" if self.counts else ""
        text = {
            "⏭️": f"Not run — {self.not_run}",
            "❌": f"Failed{planned}",
            "❓": f"Unknown, no final summary in the output{planned}",
            "📤": "Applied — output values only" if self.mode == "apply" else "Changes — output values only",
            "🚀": f"Applied — {self.describe_counts()}",
            "⚠️": f"Changes — {self.describe_counts()}",
            "✅": "No changes",
        }[self.icon]
        return f"**Status:** {self.icon} {text}"

    def describe_counts(self) -> str:
        counts = {verb: 0 for verb in SYMBOLS} | (self.counts or {})
        return " / ".join(
            f"**{SYMBOLS.get(verb, '')}{count}** {verb}" for verb, count in counts.items() if count or verb in SYMBOLS
        )

    def cell(self, verb: str) -> int | str:
        """The table cell for a verb. Counts of a run that did not finish are not results, so they are left out."""
        if self.icon in ("✅", "⚠️", "🚀", "📤"):
            return (self.counts or {}).get(verb, 0)
        return "-"

    def add_line(self, level: str, content: str) -> None:
        if level in NOISE_LEVELS:
            return
        self.lines.append(content)

        if level == "ERROR" or (level == "STDERR" and ERROR_RE.match(content)):
            self.failed = True
        elif summary := SUMMARY_RE.match(content):
            self.counts = {VERBS.get(verb, verb): int(count) for count, verb in COUNT_RE.findall(summary["counts"])}
            # An apply prints a "Plan:" line first, which says nothing about how the apply itself went.
            if summary["done"] or self.mode != "apply":
                self.finish()
        elif content.startswith("No changes."):
            self.counts = {}
            self.finish()
        elif content.startswith("Changes to Outputs:"):
            self.outputs_changed = True

    def finish(self) -> None:
        self.finished = True
        self.failed = False  # an earlier error was retried

    def apply_report(self, run: dict) -> None:
        result, reason, cause = (str(run.get(key) or "") for key in ("Result", "Reason", "Cause"))
        error_shown, self.failed = self.failed, result == "failed"
        if result in ("early exit", "excluded"):
            self.not_run = reason or result
            if reason == "ancestor error" and cause:
                self.not_run = f"dependency `{display_name(cause)}` failed"
        elif self.failed and not error_shown:
            # The error did not come from OpenTofu, so the unit's own output does not show it.
            self.lines += (cause or reason).splitlines()


@dataclass
class Output:
    """Text for a code block, possibly cut down to its end."""

    text: str
    fence: str
    truncated: bool = False


def display_name(name: str) -> str:
    return name.removeprefix("infrastructure/")


def load_report(path: Path) -> dict[str, dict]:
    """Reads Terragrunt's run report as {unit name: run}. Empty if there is none, or if it is unusable."""
    if not path.is_file():
        return {}
    try:
        return {run["Name"]: run for run in json.loads(path.read_text(encoding="utf-8"))}
    except (ValueError, TypeError, KeyError) as error:
        print(f"WARNING: ignoring unusable report {path}: {error!r}", file=sys.stderr)
        return {}


def parse(log: str, report: dict[str, dict], mode: str) -> list[Unit]:
    """Returns the units in the order they appear in the log, then those that only the report knows about."""
    units: dict[str, Unit] = {}
    for line in log.splitlines():
        if m := LINE_RE.match(line):
            name = m["unit"]
            if name == "." and len(report) == 1:
                name = next(iter(report))  # run from inside the unit: the log says ".", the report has its name
            units.setdefault(name, Unit(name, mode)).add_line(m["level"], m["content"])

    for name, run in report.items():
        units.setdefault(name, Unit(name, mode)).apply_report(run)
    return list(units.values())


def make_output(text: str) -> Output:
    """Picks a fence longer than any run of backticks in the text, so the text cannot close its own block."""
    longest = max((len(run) for run in re.findall(r"`+", text)), default=0)
    return Output(text, fence="`" * max(3, longest + 1))


def truncate(output: Output, limit: int) -> Output:
    """Keeps the end of the text, where OpenTofu prints its summary and errors."""
    if len(output.text) <= limit:
        return output
    tail = output.text[len(output.text) - limit :]
    _, newline, whole_lines = tail.partition("\n")
    return Output(whole_lines if newline else tail, output.fence, truncated=True)


def fit(outputs: list[Output], budget: int) -> list[Output]:
    """Shares the budget between the outputs. What short outputs leave unused goes to the longer ones."""
    fitted = {}
    by_length = sorted(range(len(outputs)), key=lambda i: len(outputs[i].text))
    for position, i in enumerate(by_length):
        fitted[i] = truncate(outputs[i], max(0, budget // (len(outputs) - position)))
        budget -= len(fitted[i].text)
    return [fitted[i] for i in range(len(outputs))]


def render(units: list[Unit], log: str, report: dict[str, dict], mode: str, run: RunInfo) -> str:
    env = Environment(
        loader=FileSystemLoader(Path(__file__).parent),
        trim_blocks=True,
        lstrip_blocks=True,
        keep_trailing_newline=True,
    )
    template = env.get_template("comment.j2")
    seen_verbs = dict.fromkeys(verb for unit in units for verb, count in (unit.counts or {}).items() if count)

    def fill(outputs: list[Output]) -> str:
        return template.render(
            units=list(zip(units, outputs)),
            raw_output=outputs[-1] if show_raw else None,
            extra_verbs=[verb for verb in seen_verbs if verb not in SYMBOLS],
            # Without a report, a unit that never started leaves no trace in the log.
            may_miss_units=not report and any(unit.failed for unit in units),
            mode=mode,
            run=run,
        )

    outputs = [make_output(unit.output) for unit in units]
    # Nothing could be attributed to a unit, so show the log as it is rather than hide it.
    show_raw = not any(unit.lines for unit in units)
    if show_raw:
        outputs.append(make_output(log))
    body = fill(outputs)
    if len(body) > MAX_BODY_CHARS:
        overhead = len(fill([Output(" " if o.text else "", o.fence, truncated=True) for o in outputs]))
        body = fill(fit(outputs, MAX_BODY_CHARS - overhead))
    return body


def main() -> None:
    input_file = Path(sys.argv[1]) if len(sys.argv) > 1 else Path("output.txt")
    output_file = Path(sys.argv[2]) if len(sys.argv) > 2 else Path("comment_body.txt")
    mode = sys.argv[3] if len(sys.argv) > 3 else "plan"
    run = RunInfo(
        apply_status=os.environ.get("APPLY_STATUS", ""),
        number=os.environ.get("RUN_NUMBER", ""),
        url=os.environ.get("RUN_URL", ""),
    )

    log = ANSI_RE.sub("", input_file.read_text(encoding="utf-8", errors="replace"))
    report = load_report(input_file.parent / "report.json")
    units = parse(log, report, mode)

    if not units:
        print("WARNING: no units found in output, falling back to raw output", file=sys.stderr)

    output_file.write_text(render(units, log, report, mode, run), encoding="utf-8")


if __name__ == "__main__":
    main()
