#!/usr/bin/env python3
# /// script
# requires-python = ">=3.11"
# dependencies = ["jinja2"]
# ///
"""Parses a Terragrunt plan/apply output file and generates a structured markdown comment.

Usage: generate-comment.py [input_file] [output_file] [mode]
  mode: plan (default), apply, drift
"""

import os
import re
import sys
from dataclasses import dataclass, field
from pathlib import Path

from jinja2 import Environment, FileSystemLoader

# Matches: "HH:MM:SS.mmm STDOUT [unit/path] tofu: <content>"
#          "HH:MM:SS.mmm STDERR [unit/path] tofu: <content>"
#          "HH:MM:SS.mmm STDOUT [unit/path] <content>"  (no tofu prefix)
LINE_RE = re.compile(r"^\S+ \S+ \[(?P<unit>[^\]]+)\] (?:tofu: )?(?P<content>.*)$")

# Counts in "Plan: 1 to import, 2 to add, ..." and "Apply complete! Resources: 1 imported, 2 added, ..."
COUNT_RE = re.compile(r"(\d+) (?:to )?(import|add|change|destroy|forg)")


@dataclass
class UnitStats:
    name: str
    mode: str
    lines: list[str] = field(default_factory=list)
    add: int | str = "-"
    change: int | str = "-"
    destroy: int | str = "-"
    state_only: int = 0  # imported or forgotten

    @property
    def display_name(self) -> str:
        return self.name.removeprefix("infrastructure/")

    @property
    def status(self) -> str:
        if self.add == "-":
            return "❓"
        if self.add == 0 and self.change == 0 and self.destroy == 0 and not self.state_only:
            return "✅"
        return "🚀" if self.mode == "apply" else "⚠️"

    @property
    def status_line(self) -> str:
        if self.status == "✅":
            return "**Status:** ✅ No changes"
        if self.status == "🚀":
            return f"**Status:** 🚀 Applied — **+{self.add}** add / **~{self.change}** change / **-{self.destroy}** destroy"
        if self.status == "⚠️":
            return f"**Status:** ⚠️ Changes — **+{self.add}** add / **~{self.change}** change / **-{self.destroy}** destroy"
        return "**Status:** ❓ Unknown (check raw output)"

    @property
    def output(self) -> str:
        return "\n".join(self.lines)


def parse(input_file: Path, mode: str) -> list[UnitStats]:
    unit_map: dict[str, UnitStats] = {}
    units: list[UnitStats] = []
    # An apply prints a "Plan:" line too, but that does not say what was applied.
    summary_prefix = "Apply complete! Resources:" if mode == "apply" else "Plan:"

    for raw_line in input_file.read_text().splitlines():
        if m := LINE_RE.match(raw_line):
            name, content = m.group("unit"), m.group("content")
            if name not in unit_map:
                unit_map[name] = UnitStats(name=name, mode=mode)
                units.append(unit_map[name])
            stat = unit_map[name]
            stat.lines.append(content)

            if content.startswith(summary_prefix):
                counts = {verb: int(n) for n, verb in COUNT_RE.findall(content)}
                stat.add, stat.change, stat.destroy = (counts.get(v, 0) for v in ("add", "change", "destroy"))
                stat.state_only = counts.get("import", 0) + counts.get("forg", 0)
            elif "No changes." in content:
                stat.add = 0
                stat.change = 0
                stat.destroy = 0

    return units


def render(units: list[UnitStats], input_file: Path, mode: str) -> str:
    env = Environment(
        loader=FileSystemLoader(Path(__file__).parent),
        trim_blocks=True,
        lstrip_blocks=True,
        keep_trailing_newline=True,
    )
    return env.get_template("comment.j2").render(
        units=units,
        raw_output=input_file.read_text(),
        mode=mode,
        env=os.environ,
    )


def main() -> None:
    input_file = Path(sys.argv[1]) if len(sys.argv) > 1 else Path("output.txt")
    output_file = Path(sys.argv[2]) if len(sys.argv) > 2 else Path("comment_body.txt")
    mode = sys.argv[3] if len(sys.argv) > 3 else "plan"

    units = parse(input_file, mode)

    if not units:
        print("WARNING: no units found in output, falling back to raw output", file=sys.stderr)

    output_file.write_text(render(units, input_file, mode))


if __name__ == "__main__":
    main()
