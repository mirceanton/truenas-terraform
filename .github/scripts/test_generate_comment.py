"""Tests generate-comment.py through its command line.

The fixtures are trimmed from real runs. The `mixed-*` ones come from a throwaway project with one unit per outcome,
and are the only ones with a matching Terragrunt report.
"""

import json
import os
import subprocess
import sys
from pathlib import Path

import pytest

SCRIPT = Path(__file__).with_name("generate-comment.py")
FIXTURES = Path(__file__).parent / "fixtures"
GITHUB_LIMIT = 65536
RUN_ENV = {"APPLY_STATUS": "success", "RUN_NUMBER": "42", "RUN_URL": "https://example.com/runs/42"}


def fixture(name: str) -> str:
    return (FIXTURES / name).read_text(encoding="utf-8")


def unit_log(*lines: str, unit: str = "infrastructure/truenas", level: str = "STDOUT") -> str:
    return "".join(f"12:00:00.000 {level} [{unit}] tofu: {line}\n" for line in lines)


@pytest.fixture
def comment(tmp_path):
    """Runs the script like the workflows do and returns the comment."""

    def run(log: str, mode: str = "plan", report: str | None = None, **env: str) -> str:
        (tmp_path / "output.txt").write_text(log, encoding="utf-8")
        if report is not None:
            (tmp_path / "report.json").write_text(report, encoding="utf-8")
        subprocess.run(
            [sys.executable, SCRIPT, tmp_path / "output.txt", tmp_path / "comment.txt", mode],
            check=True,
            env=os.environ | RUN_ENV | env,
        )
        return (tmp_path / "comment.txt").read_text(encoding="utf-8")

    return run


def table(body: str) -> dict[str, list[str]]:
    """Returns the table as {unit: [status, add, change, destroy, ...]}, with the header under "Unit"."""
    rows = [line.strip("|").split("|") for line in body.splitlines() if line.startswith("| ")]
    return {cells[0].strip(" `"): [cell.strip() for cell in cells[1:]] for cells in rows}


def section(body: str, unit: str) -> str:
    return body.split(f"### `{unit}`\n")[1].split("\n### ")[0]


def test_no_changes_in_two_units_listed_as_a_tree(comment):
    body = comment(fixture("no-changes.log"))
    assert body.startswith("## 🤖 Terragrunt Plan Results\n")
    assert table(body) == {
        "Unit": ["Status", "+Add", "~Change", "-Destroy"],
        "truenas": ["✅", "0", "0", "0"],
        "1password/kubernetes-home-ops-truenas": ["✅", "0", "0", "0"],
    }
    assert "```" not in body


def test_unit_list_wording_does_not_matter(comment):
    log = fixture("no-changes.log")
    assert comment(log[log.index("06:40:29") :]) == comment(log)


def test_import(comment):
    body = comment(fixture("import.log"))
    assert table(body) == {
        "Unit": ["Status", "+Add", "~Change", "-Destroy", "Import"],
        "truenas": ["⚠️", "0", "6", "0", "27"],
    }
    assert "**+0** add / **~6** change / **-0** destroy / **27** import" in body


@pytest.mark.parametrize(
    ("mode", "summary", "header", "row"),
    [
        (
            "plan",
            "Plan: 0 to add, 1 to change, 3 to destroy, 2 to forget.",
            ["Forget"],
            ["⚠️", "0", "1", "3", "2"],
        ),
        (
            "apply",
            "Apply complete! Resources: 40 imported, 0 added, 3 changed, 0 destroyed, 1 forgotten.",
            ["Import", "Forget"],
            ["🚀", "0", "3", "0", "40", "1"],
        ),
        ("plan", "Plan: 0 to add, 0 to change, 0 to destroy, 4 to move.", ["Move"], ["⚠️", "0", "0", "0", "4"]),
        ("plan", "Plan: 1 to add, 0 to change, 0 to destroy, 0 to forget.", [], ["⚠️", "1", "0", "0"]),
    ],
)
def test_summary_shapes(comment, mode, summary, header, row):
    rows = table(comment(unit_log(summary), mode))
    assert rows["Unit"][4:] == header
    assert rows["truenas"] == row


def test_text_that_only_resembles_a_summary_is_ignored(comment):
    body = comment(unit_log('  + note = "Plan: 5 to add. No changes."', "Plan: 1 to add, 0 to change, 0 to destroy."))
    assert table(body)["truenas"] == ["⚠️", "1", "0", "0"]


MIXED = {
    "a-ok": ["1", "0", "0", "0"],
    "d-forget": ["0", "0", "0", "2"],
    "e-output": ["0", "0", "0", "0"],
    "f-same": ["0", "0", "0", "0"],
    "b-fail": ["-", "-", "-", "-"],
}


@pytest.mark.parametrize(("mode", "changed"), [("plan", "⚠️"), ("apply", "🚀")])
@pytest.mark.parametrize("with_report", [True, False])
def test_every_outcome(comment, mode, changed, with_report):
    report = fixture(f"mixed-{mode}.report.json") if with_report else None
    body = comment(fixture(f"mixed-{mode}.log"), mode, report)

    icons = {"a-ok": changed, "d-forget": changed, "e-output": "📤", "f-same": "✅", "b-fail": "❌"}
    expected = {unit: [icons[unit], *counts] for unit, counts in MIXED.items()}
    if with_report:
        expected["c-dep"] = ["⏭️", "-", "-", "-", "-"]
    rows = table(body)
    assert rows.pop("Unit")[4:] == ["Forget"]
    assert rows == expected

    assert "2 to forget." in section(body, "d-forget")
    assert "output values only" in section(body, "e-output")
    assert '+ x = "one"' in section(body, "e-output")
    assert "❌ Failed" in section(body, "b-fail")
    assert "\nError: " in section(body, "b-fail")
    assert "### `f-same`" not in body

    # Without a report nothing in the unit output shows that c-dep exists, so the comment says it may be missing.
    assert ("may be missing" in body) is not with_report
    if with_report:
        assert "⏭️ Not run — dependency `b-fail` failed" in section(body, "c-dep")
        assert "<details>" not in section(body, "c-dep")


def test_failed_connection_without_a_report(comment):
    body = comment(fixture("connection-failed.log"))
    assert table(body)["truenas"] == ["❌", "-", "-", "-"]
    assert "Error: Unable to Connect to TrueNAS" in section(body, "truenas")


def test_failed_apply_does_not_pass_planned_counts_off_as_applied(comment):
    body = comment(fixture("mixed-apply.log"), "apply", fixture("mixed-apply.report.json"), APPLY_STATUS="failure")
    assert body.startswith("## ❌ Terragrunt Apply Results\n")
    assert "Failed (planned: **+2** add / **~0** change / **-0** destroy)" in section(body, "b-fail")


def test_interrupted_apply_is_unknown(comment):
    body = comment(unit_log("Plan: 1 to add, 0 to change, 0 to destroy.", "truenas_mail.this: Creating..."), "apply")
    assert table(body)["truenas"] == ["❓", "-", "-", "-"]
    assert "truenas_mail.this: Creating..." in body


def test_error_that_was_retried_is_not_a_failure(comment):
    log = unit_log("Error: timeout", level="STDERR") + unit_log("Plan: 1 to add, 0 to change, 0 to destroy.")
    assert table(comment(log))["truenas"] == ["⚠️", "1", "0", "0"]


def test_successful_apply(comment):
    log = unit_log(
        "Plan: 1 to add, 0 to change, 0 to destroy.",
        "Apply complete! Resources: 1 added, 0 changed, 0 destroyed.",
    )
    body = comment(log, "apply")
    assert body.startswith(
        "## ✅ Terragrunt Apply Results\n\n> Workflow run [#42](https://example.com/runs/42)\n\n| Unit |"
    )
    assert table(body)["truenas"] == ["🚀", "1", "0", "0"]
    assert "**Status:** 🚀 Applied — **+1** add / **~0** change / **-0** destroy" in body


def test_drift_header(comment):
    body = comment(fixture("import.log"), "drift")
    assert body.startswith("## ⚠️ Drift detected in workflow run [#42](https://example.com/runs/42)\n\n| Unit |")


def test_failure_known_only_to_the_report_shows_its_cause(comment):
    runs = [
        {"Name": "infrastructure/truenas", "Result": "failed", "Reason": "run error", "Cause": "hook\nexploded"},
        {"Name": "infrastructure/other", "Result": "excluded", "Reason": "exclude block"},
    ]
    body = comment(unit_log("Plan: 1 to add, 0 to change, 0 to destroy."), report=json.dumps(runs))
    assert table(body)["truenas"] == ["❌", "-", "-", "-"]
    assert "\nhook\nexploded\n" in section(body, "truenas")
    assert "⏭️ Not run — exclude block" in section(body, "other")


def test_report_from_inside_a_unit(comment):
    report = json.dumps([{"Name": "truenas", "Result": "succeeded"}])
    body = comment(unit_log("No changes. Your infrastructure matches the configuration.", unit="."), report=report)
    assert list(table(body)) == ["Unit", "truenas"]


@pytest.mark.parametrize("report", ["", "{not json", "null", '{"Name": "x"}', '[{"Result": "failed"}]', "[]"])
def test_unusable_report_is_ignored(comment, report):
    log = fixture("mixed-plan.log")
    without_report = comment(log)
    assert comment(log, report=report) == without_report


@pytest.mark.parametrize("report", [None, json.dumps([{"Name": "infrastructure/truenas", "Result": "succeeded"}])])
def test_unparseable_log_is_shown_raw(comment, report):
    body = comment("something went\n```\nwrong\n", report=report)
    assert "````\nsomething went\n```\nwrong\n\n````\n" in body


def test_backticks_in_the_output_stay_inside_the_block(comment):
    body = comment(unit_log("```", "````", "</details>", "Plan: 1 to add, 0 to change, 0 to destroy."))
    assert body.endswith(
        "`````hcl\n```\n````\n</details>\nPlan: 1 to add, 0 to change, 0 to destroy.\n`````\n\n</details>\n\n"
    )


def test_oversized_output_keeps_the_table_and_the_end(comment):
    small = unit_log("small unit", "Plan: 1 to add, 0 to change, 0 to destroy.", unit="small")
    noise = [f"line {i}" for i in range(20_000)]
    big = "".join(
        unit_log(*noise, f"end of {unit}", "Plan: 2 to add, 0 to change, 0 to destroy.", unit=unit)
        for unit in ("big-1", "big-2")
    )
    body = comment(small + big)
    assert GITHUB_LIMIT * 0.95 < len(body) <= GITHUB_LIMIT
    assert table(body) == {
        "Unit": ["Status", "+Add", "~Change", "-Destroy"],
        "small": ["⚠️", "1", "0", "0"],
        "big-1": ["⚠️", "2", "0", "0"],
        "big-2": ["⚠️", "2", "0", "0"],
    }
    assert "small unit" in section(body, "small")
    assert "only the end is shown" not in section(body, "small")
    for unit in ("big-1", "big-2"):
        assert "only the end is shown" in section(body, unit)
        assert f"end of {unit}\nPlan: 2 to add" in section(body, unit)
        assert section(body, unit).rstrip().endswith("```\n\n</details>")


@pytest.mark.parametrize("log", ["x" * 100_000, unit_log("x" * 100_000)])
def test_single_oversized_line(comment, log):
    body = comment(log)
    assert GITHUB_LIMIT * 0.95 < len(body) <= GITHUB_LIMIT
    assert "only the end is shown" in body
