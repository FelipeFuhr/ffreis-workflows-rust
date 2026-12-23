#!/usr/bin/env bats
# Tests that `mutation-aggregate` enforces the threshold whose SCOPE matches
# what was actually measured, and that neither direction of that choice can
# drift silently.
#
# WHY THIS SUITE EXISTS
# ----------------------
# The scorer ran cargo-mutants scoped to a PR's own changed LINES
# (`--in-diff`) and then enforced the WHOLE-REPO `threshold` against that
# sample. A gate built that way asserts "the changed slice is at or above the
# repo-wide floor" — false by construction for any below-average slice, and
# meaningless on a handful of mutants.
#
# Measured on ffreis-job-arbiter PR #123 (run 51174226554, job 158112000943):
#
#   THRESHOLD: 70
#   Caught: 3  Missed: 7  Timeout: 0  Unviable: 2
#   Score: 30%  Threshold: 70%
#   ##[error]Score 30% is below threshold 70%. Caught 3/10 mutants.
#
# TEN viable mutants, so one mutant was worth ten percentage points and every
# threshold from 61 to 70 was the same gate. `Run mutation testing` SUCCEEDED
# and the run died at `Compute score and enforce threshold` — the measurement
# was fine, only the comparison was wrong.
#
# THE FIX HAS TWO HALVES AND BOTH CAN BREAK INDEPENDENTLY.
#   - A scoped run must use `in-diff-threshold` when it is set.
#   - A whole-repo run must IGNORE it, always. Getting this half wrong is the
#     more dangerous direction: it silently loosens the scheduled sweep of any
#     caller that also sets `in-diff: true` on its PR job (3 repos in the fleet
#     today), which is the "silently weaken a gate" failure this repo's rules
#     forbid. `ci.yml` and `self-test.yml` each pin that half live by passing
#     an unsatisfiable `in-diff-threshold: 101` to a whole-repo job.
#
# CI CANNOT PROVE THE FAILING SIDE. GitHub forbids `continue-on-error` on a job
# that calls a reusable workflow (actionlint rejects it), so no self-test job
# can run a deliberately-below-threshold mutation gate without reddening
# itself — the same constraint recorded for `assert-clock-lint-can-fail` and
# `mutation_shard_completeness.bats`. And per workflow rule 17, turning on
# `in-diff: true` in self-test would be vacuous whenever the PR does not touch
# `examples/hello`. This suite is therefore the proof that the scoped gate can
# fail, and it runs the script EXTRACTED FROM THE YAML (workspace rule: "test
# the artifact as used") via the repo's generic tests/lib/extract_step.py.

WORKFLOW="$BATS_TEST_DIRNAME/../.github/workflows/rust-mutation.yml"
EXTRACT="$BATS_TEST_DIRNAME/lib/extract_step.py"

setup_file() {
  python3 "$EXTRACT" "$WORKFLOW" "Compute aggregate score and enforce threshold" \
    >"$BATS_FILE_TMPDIR/score.sh"
  [ -s "$BATS_FILE_TMPDIR/score.sh" ] || {
    echo "could not extract 'Compute aggregate score and enforce threshold' from rust-mutation.yml"
    return 1
  }

  python3 "$EXTRACT" "$WORKFLOW" "Compute effective shard count and matrix" \
    >"$BATS_FILE_TMPDIR/plan.sh"
  [ -s "$BATS_FILE_TMPDIR/plan.sh" ] || {
    echo "could not extract the shard-plan step from rust-mutation.yml"
    return 1
  }
}

workspace() {
  local d="$BATS_TEST_TMPDIR/ws.$$.$RANDOM"
  mkdir -p "$d"
  echo "$d"
}

# Builds a single shard report holding $1 caught and $2 missed mutants, so the
# scorer sees exactly that caught/total ratio.
make_outcomes() {
  local caught="$1" missed="$2" n
  mkdir -p downloaded/mutants-report-shard-0
  : >downloaded/mutants-report-shard-0/caught.txt
  : >downloaded/mutants-report-shard-0/missed.txt
  for ((n = 0; n < caught; n++)); do
    echo "src/lib.rs:${n}:5: replace foo -> i32 with 0" \
      >>downloaded/mutants-report-shard-0/caught.txt
  done
  for ((n = 0; n < missed; n++)); do
    echo "src/lib.rs:${n}:9: replace bar -> i32 with Default::default()" \
      >>downloaded/mutants-report-shard-0/missed.txt
  done
}

score() {
  GITHUB_OUTPUT="$PWD/gh_output" bash "$BATS_FILE_TMPDIR/score.sh"
}

# ---------------------------------------------------------------------------
# The defect itself: job-arbiter PR #123, reproduced from its real counts.
# ---------------------------------------------------------------------------

@test "job-arbiter #123 reproduced: 3 caught / 7 missed fails against the whole-repo 70 when in-diff-threshold is unset" {
  cd "$(workspace)"
  make_outcomes 3 7
  THRESHOLD=70 IN_DIFF_THRESHOLD=-1 IN_DIFF_ACTIVE=true run score
  [ "$status" -ne 0 ]
  [[ "$output" == *"Score: 30%"* ]]
  [[ "$output" == *"Threshold: 70%"* ]]
  # The fallback must be LOUD, not silent — that is the whole point.
  [[ "$output" == *"::warning title=Mutation threshold scope mismatch::"* ]]
  [[ "$output" == *"incorrect by construction"* ]]
}

@test "the same run passes once in-diff-threshold is set to a number derived for the sample" {
  # 3/10 clears a floor of 30; the point is that the floor is a SEPARATE,
  # scoped number, not that 30 is a good value for anyone else.
  cd "$(workspace)"
  make_outcomes 3 7
  THRESHOLD=70 IN_DIFF_THRESHOLD=30 IN_DIFF_ACTIVE=true run score
  [ "$status" -eq 0 ]
  [[ "$output" == *"Using in-diff-threshold 30%"* ]]
  [[ "$output" == *"Score: 30%  Threshold: 30%"* ]]
  [[ "$output" != *"scope mismatch"* ]]
}

@test "in-diff-threshold still FAILS a genuinely untested change — it is a lower floor, not an exemption" {
  cd "$(workspace)"
  make_outcomes 0 10
  THRESHOLD=70 IN_DIFF_THRESHOLD=30 IN_DIFF_ACTIVE=true run score
  [ "$status" -ne 0 ]
  [[ "$output" == *"Score: 0%"* ]]
  [[ "$output" == *"Mutation Score Too Low"* ]]
}

# ---------------------------------------------------------------------------
# The dangerous direction: a whole-repo sweep must never see the scoped floor.
# ---------------------------------------------------------------------------

@test "a whole-repo run IGNORES in-diff-threshold even when it is set lower" {
  # This is the silently-loosened-gate case. 3/10 = 30% must still fail the
  # whole-repo 70 when the run was not scoped.
  cd "$(workspace)"
  make_outcomes 3 7
  THRESHOLD=70 IN_DIFF_THRESHOLD=10 IN_DIFF_ACTIVE=false run score
  [ "$status" -ne 0 ]
  [[ "$output" == *"Threshold: 70%"* ]]
  [[ "$output" == *"Scope: whole-repo"* ]]
  [[ "$output" != *"Using in-diff-threshold"* ]]
}

@test "a whole-repo run IGNORES an unsatisfiable in-diff-threshold — the live guard ci.yml and self-test.yml pass" {
  # Mirrors `in-diff-threshold: 101` on the whole-repo `mutation` jobs: if the
  # scorer ever applied the scoped floor unconditionally, those jobs would go
  # red. Here the equivalent assertion is that a perfect score still passes.
  cd "$(workspace)"
  make_outcomes 10 0
  THRESHOLD=80 IN_DIFF_THRESHOLD=101 IN_DIFF_ACTIVE=false run score
  [ "$status" -eq 0 ]
  [[ "$output" == *"Score: 100%  Threshold: 80%"* ]]
}

@test "an unset IN_DIFF_ACTIVE (an older shard-plan, or a lost output) is treated as whole-repo, never as scoped" {
  # Fail CLOSED: an absent scope signal must select the STRICT floor, so a
  # renamed/dropped shard-plan output cannot quietly downgrade the gate.
  cd "$(workspace)"
  make_outcomes 3 7
  THRESHOLD=70 IN_DIFF_THRESHOLD=10 run score
  [ "$status" -ne 0 ]
  [[ "$output" == *"Scope: whole-repo"* ]]
  [[ "$output" != *"Using in-diff-threshold"* ]]
}

# ---------------------------------------------------------------------------
# Sample size is reported, because misreading it is what the old message caused.
# ---------------------------------------------------------------------------

@test "the scoped failure names the sample size and does NOT say 'add tests that exercise more code paths'" {
  cd "$(workspace)"
  make_outcomes 3 7
  THRESHOLD=70 IN_DIFF_THRESHOLD=-1 IN_DIFF_ACTIVE=true run score
  [ "$status" -ne 0 ]
  [[ "$output" == *"10 viable mutant(s)"* ]]
  [[ "$output" == *"one mutant is worth ~10 percentage points"* ]]
  [[ "$output" == *"SMALL SAMPLE"* ]]
  [[ "$output" == *"not by itself evidence of a regression"* ]]
  # The misdirection this replaces: on a scoped run the problem is sample size
  # and the wrong floor, not repo-wide coverage debt.
  [[ "$output" != *"Add tests that exercise more code paths"* ]]
}

@test "a whole-repo failure KEEPS the add-tests advice, which is correct at that scope" {
  cd "$(workspace)"
  make_outcomes 30 70
  THRESHOLD=70 IN_DIFF_THRESHOLD=-1 IN_DIFF_ACTIVE=false run score
  [ "$status" -ne 0 ]
  [[ "$output" == *"Add tests that exercise more code paths"* ]]
  [[ "$output" == *"scope: whole-repo"* ]]
}

@test "the 'more caught mutants needed' figure is exact, not an estimate" {
  # 3 caught of 10 against 70 needs ceil(7.0) = 7 caught, i.e. 4 more. Catching
  # a missed mutant moves it caught<-missed and leaves `total` unchanged, so
  # this is arithmetic, not a guess.
  cd "$(workspace)"
  make_outcomes 3 7
  THRESHOLD=70 IN_DIFF_THRESHOLD=70 IN_DIFF_ACTIVE=true run score
  [ "$status" -ne 0 ]
  [[ "$output" == *"4 more caught mutant(s) would clear the floor"* ]]
}

@test "a large sample reports sub-point granularity rather than dividing to zero" {
  # 100/total integer-divides to 0 above 100 mutants; the note must stay
  # truthful instead of claiming a mutant is worth 0 points.
  cd "$(workspace)"
  make_outcomes 140 10
  THRESHOLD=70 IN_DIFF_THRESHOLD=-1 IN_DIFF_ACTIVE=false run score
  [ "$status" -eq 0 ]
  [[ "$output" == *"150 viable mutant(s)"* ]]
  [[ "$output" == *"<1 percentage point"* ]]
}

# ---------------------------------------------------------------------------
# Input validation and the pre-existing contracts this must not break.
# ---------------------------------------------------------------------------

@test "a non-integer in-diff-threshold is a hard error, never a guessed floor" {
  cd "$(workspace)"
  make_outcomes 3 7
  THRESHOLD=70 IN_DIFF_THRESHOLD="sixty" IN_DIFF_ACTIVE=true run score
  [ "$status" -ne 0 ]
  [[ "$output" == *"Invalid in-diff-threshold"* ]]
  [[ "$output" != *"Score:"* ]]
}

@test "in-diff-threshold: 0 is a real floor, not 'unset' — only -1 means unset" {
  # The sentinel must be exactly -1. If 0 were treated as unset, a caller
  # asking for "no floor on scoped runs" would silently inherit the whole-repo
  # one instead.
  cd "$(workspace)"
  make_outcomes 0 10
  THRESHOLD=70 IN_DIFF_THRESHOLD=0 IN_DIFF_ACTIVE=true run score
  [ "$status" -eq 0 ]
  [[ "$output" == *"Using in-diff-threshold 0%"* ]]
  [[ "$output" != *"scope mismatch"* ]]
}

@test "an empty threshold is still a hard error" {
  cd "$(workspace)"
  make_outcomes 3 7
  THRESHOLD="" IN_DIFF_THRESHOLD=30 IN_DIFF_ACTIVE=true run score
  [ "$status" -ne 0 ]
  [[ "$output" == *"threshold input is required"* ]]
}

@test "the nothing-to-mutate pass survives, and names its scope" {
  # Pre-existing contract (workflow rule 19): all shards reported, collectively
  # nothing mutable -> score 100, exit 0. Must not regress, and must not warn
  # about a scope mismatch it cannot be affected by.
  cd "$(workspace)"
  mkdir -p downloaded/mutants-report-shard-0
  echo "shard 0 of 1 reported" >downloaded/mutants-report-shard-0/shard-receipt.txt
  THRESHOLD=80 IN_DIFF_THRESHOLD=-1 IN_DIFF_ACTIVE=true run score
  [ "$status" -eq 0 ]
  [[ "$output" == *"Nothing to score"* ]]
  [[ "$output" == *"scope: changed lines only"* ]]
  grep -q '^score=100$' gh_output
}

# ---------------------------------------------------------------------------
# shard-plan is the ONE authority on the scope, and must publish it.
# ---------------------------------------------------------------------------

@test "shard-plan publishes in-diff-active alongside the shard count" {
  # mutation-aggregate reads `needs.shard-plan.outputs.in-diff-active` instead
  # of re-deriving `inputs.in-diff && event == pull_request`. If this output
  # stops being written, the scorer falls back to whole-repo (fail closed, per
  # the test above) and the scoped floor becomes dead input — so assert the
  # producer, not just the consumer.
  cd "$(workspace)"
  GITHUB_OUTPUT="$PWD/gh_output" REQUESTED_SHARDS=4 IN_DIFF_ACTIVE=true \
    run bash "$BATS_FILE_TMPDIR/plan.sh"
  [ "$status" -eq 0 ]
  grep -q '^in-diff-active=true$' gh_output
  grep -q '^total=1$' gh_output
  [[ "$output" == *"changed lines only"* ]]

  cd "$(workspace)"
  GITHUB_OUTPUT="$PWD/gh_output" REQUESTED_SHARDS=4 IN_DIFF_ACTIVE=false \
    run bash "$BATS_FILE_TMPDIR/plan.sh"
  [ "$status" -eq 0 ]
  grep -q '^in-diff-active=false$' gh_output
  grep -q '^total=4$' gh_output
  [[ "$output" == *"whole-repo"* ]]
}

@test "the two jobs agree: a collapsed-to-1-shard plan and a scoped threshold come from the same signal" {
  # The drift this guards: shard-plan collapsing to one shard (because the run
  # is scoped) while the scorer grades it whole-repo, which is exactly the
  # shape of the shipped bug.
  local ws
  ws="$(workspace)"
  cd "$ws"
  GITHUB_OUTPUT="$ws/plan_out" REQUESTED_SHARDS=4 IN_DIFF_ACTIVE=true \
    bash "$BATS_FILE_TMPDIR/plan.sh" >/dev/null
  grep -q '^total=1$' "$ws/plan_out"
  local active
  active="$(sed -n 's/^in-diff-active=//p' "$ws/plan_out")"
  make_outcomes 3 7
  THRESHOLD=70 IN_DIFF_THRESHOLD=30 IN_DIFF_ACTIVE="$active" run score
  [ "$status" -eq 0 ]
  [[ "$output" == *"Using in-diff-threshold 30%"* ]]
}

# ---------------------------------------------------------------------------
# Default-value drift guard — the sentinel is load-bearing.
# ---------------------------------------------------------------------------

@test "in-diff-threshold still declares default -1 and threshold still declares 60" {
  # A future "simplification" to a round default would silently change the
  # verdict for the 17 fleet caller jobs that pass `in-diff: true` with only
  # `threshold: 70`, the moment Renovate bumps their pin.
  run python3 - "$WORKFLOW" <<'PY'
import sys
import yaml

doc = yaml.safe_load(open(sys.argv[1], encoding="utf-8"))
# PyYAML parses an unquoted `on:` key as the boolean True.
inputs = (doc.get("on", doc.get(True)) or {})["workflow_call"]["inputs"]
assert inputs["in-diff-threshold"]["default"] == -1, inputs["in-diff-threshold"]["default"]
assert inputs["in-diff-threshold"]["type"] == "number"
assert inputs["threshold"]["default"] == 60, inputs["threshold"]["default"]
assert inputs["in-diff"]["default"] is False
print("defaults ok")
PY
  [ "$status" -eq 0 ]
  [[ "$output" == *"defaults ok"* ]]
}
