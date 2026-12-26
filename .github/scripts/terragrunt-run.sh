#!/usr/bin/env bash
# Runs `terragrunt plan` or `apply` across all units and reduces the outcome to one verdict.
#
# Usage: terragrunt-run.sh <plan|apply> <output-dir>
#
# Written to <output-dir>:
#   output.txt   log of the last attempt (also streamed to stdout)
#   report.json  Terragrunt's run report for the last attempt
#   verdict      clean, changed or failed; also set as `verdict` in $GITHUB_OUTPUT if there is one
#
# Verdicts:
#   clean    the plan found no changes, or the apply changed no resources
#   changed  the plan found changes, or the final apply attempt changed resources
#   failed   every attempt errored, timed out, left a unit failed or skipped, or ran no unit at all
#
# Exits 0 for clean and changed, 1 for failed, 64 for wrong usage.
#
# Runs `init -upgrade` first. If that keeps failing, output.txt and report.json are those of the init.
# Failed attempts are retried; a plan that found changes is not a failure.
#
# Environment overrides (times in seconds):
#   TERRAGRUNT_RUN_INIT_ATTEMPTS  default 3; 0 skips init
#   TERRAGRUNT_RUN_ATTEMPTS       default 3 for plan, 5 for apply
#   TERRAGRUNT_RUN_DELAY          wait between attempts; default 10, or 60 between applies
#   TERRAGRUNT_RUN_INIT_TIMEOUT   limit per init attempt; default 300; 0 for none
#   TERRAGRUNT_RUN_TIMEOUT        limit per plan/apply attempt; default 600; 0 for none
#
# Limits need GNU `timeout`; without it (stock macOS) attempts run unlimited.
# Has to work with bash 3.2.
set -uo pipefail

usage() {
  echo "Usage: ${0##*/} <plan|apply> <output-dir>" >&2
  exit 64
}

say() { echo "terragrunt-run: $*" >&2; }

# attempt <init|plan|apply> <time limit> <OpenTofu arguments...>
# Runs Terragrunt once, with fresh output files, and sets $verdict.
attempt() {
  local kind=$1 limit=$2 code
  shift 2
  rm -f "$out/output.txt" "$out/report.json"

  local run=(terragrunt run --all --no-color --report-file "$out/report.json" --report-format json -- "$@")
  if [ "$limit" != 0 ] && command -v timeout >/dev/null; then
    if [ "$kind" = apply ]; then
      # Signal only Terragrunt, which passes it on to OpenTofu, and wait for as long as they need:
      # killing an apply loses state, and retrying next to one that still runs is worse.
      run=(timeout --foreground "$limit" "${run[@]}")
    else
      run=(timeout --kill-after=60 "$limit" "${run[@]}")
    fi
  fi

  "${run[@]}" 2>&1 | tee "$out/output.txt"
  code=${PIPESTATUS[0]}

  case "$kind:$code" in
    plan:2) verdict=changed ;;
    apply:0) if applied_changes; then verdict=changed; else verdict=clean; fi ;;
    *:0) verdict=clean ;;
    *) verdict=failed ;;
  esac

  # The exit code alone is not enough: Terragrunt passes on the code of any failing command, so a hook
  # that exits 2 looks like a plan with changes, and declining the apply prompt exits 0.
  if [ "$verdict" != failed ] && ! all_units_succeeded; then
    say "exit code $code, but the report does not show every unit succeeding"
    verdict=failed
  fi
  [ "$verdict" != failed ] || say "$kind failed (exit code $code)"
}

applied_changes() {
  grep -Eq 'Apply complete! Resources: .*[1-9][0-9]* (added|changed|destroyed)' "$out/output.txt"
}

all_units_succeeded() {
  grep -q '"Result":' "$out/report.json" 2>/dev/null &&
    ! grep -Eq '"Result": *"(failed|early exit)"' "$out/report.json"
}

# with_retries <attempts> <delay> <attempt arguments...>
with_retries() {
  local max=$1 delay=$2 n=1
  shift 2
  while true; do
    attempt "$@"
    [ "$verdict" = failed ] || return 0
    [ "$n" -lt "$max" ] || return 1
    n=$((n + 1))
    say "starting attempt $n of $max in ${delay}s"
    sleep "$delay"
  done
}

[ $# -eq 2 ] && [ -n "$2" ] || usage
command=$1
case "$command" in
  plan) args=(plan --detailed-exitcode) attempts=3 delay=10 ;;
  apply) args=(apply -auto-approve) attempts=5 delay=60 ;;
  *) usage ;;
esac
init_attempts=${TERRAGRUNT_RUN_INIT_ATTEMPTS:-3}
init_delay=${TERRAGRUNT_RUN_DELAY:-10}
init_timeout=${TERRAGRUNT_RUN_INIT_TIMEOUT:-300}
attempts=${TERRAGRUNT_RUN_ATTEMPTS:-$attempts}
delay=${TERRAGRUNT_RUN_DELAY:-$delay}
timeout=${TERRAGRUNT_RUN_TIMEOUT:-600}

# Absolute, because Terragrunt resolves the report path against its own working directory.
mkdir -p "$2" && out=$(cd "$2" && pwd) || exit 1

# Until proven otherwise, so that a killed run never leaves an old verdict behind.
verdict=failed
echo "$verdict" >"$out/verdict" || exit 1

if [ "$init_attempts" -eq 0 ] ||
  with_retries "$init_attempts" "$init_delay" init "$init_timeout" init -upgrade; then
  with_retries "$attempts" "$delay" "$command" "$timeout" "${args[@]}"
fi

echo "$verdict" >"$out/verdict"
if [ -n "${GITHUB_OUTPUT:-}" ]; then echo "verdict=$verdict" >>"$GITHUB_OUTPUT"; fi
say "$command verdict: $verdict"
[ "$verdict" != failed ]
