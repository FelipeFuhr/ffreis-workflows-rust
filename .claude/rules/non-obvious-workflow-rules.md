---
paths:
  - ".github/workflows/**"
---

## Non-obvious rules (read before changing anything)

1. **ALL `rust-*.yml` workflows must appear in `self-test.yml`.** No exemptions.

   1a. **`rust-affected.yml`** computes which workspace crates a change touches and
   emits `cargo-args` (`--workspace` or `-p a -p b ...`) for downstream jobs to feed
   into their `*-args` inputs. It walks the **intra-workspace reverse-dependency
   graph** from `cargo metadata`, so editing a shared crate expands to every
   dependent (no false skips). It is over-approximating by design and falls back to
   `--workspace` on any uncertainty (unknown base commit, root manifest/lockfile,
   unmappable path). A single package at the repository root is represented
   explicitly; never make either case selective. **Push events always return
   `--workspace`** so a downstream
   delete-sync upload (e.g. lambdas-packer on main) never drops unchanged
   artifacts — selective build is a PR-only optimisation. Callers gate compile
   jobs on its `changed` output.

   1b. **sccache (S3 backend) is opt-in** on `rust-build/test/lint/coverage/docs`
   via the `sccache`, `sccache-bucket`, `sccache-region`, `sccache-role-arn`
   inputs. Default off → behaviour unchanged. When on with a role ARN, the job
   assumes that role via OIDC; that is why those five jobs carry
   `id-token: write` (a no-op unless sccache+role are set). `CARGO_INCREMENTAL=0`
   is forced under sccache (required — incremental + wrapper are incompatible).
   `SCCACHE_S3_KEY_PREFIX` is set to the caller repo (`github.repository`) so
   each repo's cache is isolated (bounds PR cache-poisoning across same-owner
   repos sharing one bucket).

   1c. **nextest is opt-in** on `rust-test.yml` (`nextest: true`). It runs
   `cargo nextest run` + a separate `cargo test --doc` (nextest skips doctests).
   Opt-in because nextest's post-`--` arg semantics differ from `cargo test`, so a
   hard swap would break callers passing `cargo test`-specific `test-args`.

2. **Miri special case:** Call Miri with `miri-args: --lib` in `self-test.yml` to avoid
   compiling Criterion benchmarks (FFI/unsafe, incompatible with Miri). Do not remove.

3. **`cargo-deny` requires `deny.toml`** at the calling repo's workspace root.
   Callers without it will fail at runtime. Do not make it optional silently.

4. **MSRV input is required** — always a concrete version (e.g., `1.80.0`), not `stable`.

4a. **Private cross-repo cargo git dependencies (`PRIVATE_DEPS_TOKEN` secret).**
   Every workflow that resolves the Cargo dependency graph accepts an optional
   `PRIVATE_DEPS_TOKEN` workflow_call secret (originally added to
   `rust-coverage.yml`, `rust-deny.yml`, `rust-docs.yml`, `rust-lint.yml`,
   `rust-mutation.yml`, `rust-test.yml`, `rust-build.yml` in #54/#56/#57; later
   extended to `rust-bench.yml`, `rust-miri.yml`, `rust-msrv.yml`,
   `rust-proptest.yml`, `rust-quick-checks.yml`, `rust-security.yml`,
   `rust-integration-coverage.yml`, `rust-lock-sync.yml`). When set,
   a "Configure git for private cargo dependencies" step (right after checkout)
   runs `git config --global url."https://x-access-token:${TOKEN}@github.com/".insteadOf
   "https://github.com/"` and sets `CARGO_NET_GIT_FETCH_WITH_CLI=true` — required
   because cargo's libgit2 backend does not reliably honor `url.insteadOf`
   rewriting (confirmed empirically, see #56). Secret name is
   SCREAMING_SNAKE_CASE (not `private-deps-token`) because workflow_call secret
   IDs must be valid identifiers — a hyphenated name causes a silent
   `startup_failure` (zero jobs created). `rust-fmt.yml` is intentionally NOT
   wired: `cargo fmt` never resolves the dependency graph, so it has nothing to
   authenticate.

4b. **`rust-mutation.yml`: never pass `--output` to cargo-mutants, and never let
   "no results" mean "pass".** `cargo mutants --output DIR` treats `DIR` as the
   PARENT and writes `DIR/mutants.out/`. This workflow used `--output
   mutants.out` while the scorer read `mutants.out/*.txt`, so every count came
   back 0, the `total == 0 -> pass` branch fired, and the gate reported a clean
   **100% on all 24 consumer repos without ever measuring anything** (found
   2026-08-19; cargo-mutants 27.1.0). Two invariants now hold the fix:
   the default output path is used (`./mutants.out`), and a missing
   `mutants.out/` — or a `mutants.out/` with no `caught/missed/unviable/timeout.txt`
   — is a **hard error**, never a pass. Absence of evidence is not evidence of
   success.
   `examples/hello` could not catch this: a fully-tested crate scores 100
   whether the harness works or not. That is what `examples/partial` (half
   tested, scores 50) plus the `assert-mutation-not-vacuous` job in
   `self-test.yml` exist for — **do not add tests to `shrink_to_fit_len()`** or
   the fixture stops discriminating.

4c. **`in-diff: true` is how a real crate gets a usable mutation gate.** A full
   run scales with crate size and silently becomes unrunnable: `ffreis-job-arbiter`
   has 987 mutants against a ~28s suite, ≈123 min at 4 workers versus the 90 min
   default `timeout-minutes` — so it never completed once and the gate was pure
   cost. `in-diff: true` mutates only the lines a PR changed (7 mutants / 109s on
   that same repo, measured). Requires `fetch-depth: 0`, which the workflow sets
   itself; note the quoted `'0'`/`'1'` in that expression, because GitHub treats
   the *number* `0` as falsy and the unquoted form silently yields a shallow clone.
   cargo-mutants also rejects a diff that does not match the working tree, hence
   the three-dot `base...HEAD` diff computed on the PR head.

4d. **A mutation threshold must match the SCOPE of what was measured, and
   `rust-mutation.yml` therefore carries two: `threshold` (whole-repo) and
   `in-diff-threshold` (changed lines only).** Reusing the whole-repo floor on
   an `--in-diff` run is wrong *by construction*, not mistuned: it is a floor
   under an average, so it asserts the changed slice is at or above the
   repo-wide floor. Measured on `ffreis-job-arbiter` PR #123 (run
   51174226554): `Caught: 3  Missed: 7  Unviable: 2` — **ten viable mutants**,
   30% against `threshold: 70`, with `Run mutation testing` SUCCEEDED and the
   failure at `Compute score and enforce threshold`. The measurement was fine;
   the comparison was wrong. At n=10 one mutant is ten percentage points, so
   every threshold from 61 to 70 is the same gate.

   **Unlike `ffreis-workflows-python`'s `in-diff`, this one really is
   line-level** — do not copy that family's "it says lines but does files"
   correction over here. `cargo mutants -D/--in-diff` filters the mutant set
   itself ("Include only mutants in code touched by this diff", 27.1.0
   `--help`); verified on a three-function single file whose diff touched one
   function's body: `--list` = 17 mutants, `--list --in-diff` = the 7 on the
   changed line, excluding all 10 in the two untouched functions in the SAME
   file. Being honestly line-scoped makes the sample *smaller*, so the
   threshold mismatch bites harder here, not less.

   **`in-diff-threshold` defaults to the sentinel `-1` (unset → fall back to
   `threshold` with a loud `::warning`), never to a number.** 17 caller jobs
   across the fleet pass `in-diff: true` and every one of them passes
   `threshold: 70`; any numeric default would change their verdict on the next
   Renovate pin bump with no caller edit — item 14's "silently weaken a gate"
   trap. Pick a value from the arithmetic the scorer now prints (viable-mutant
   count n and the per-mutant granularity), not from a round number.

   **The whole-repo direction is the dangerous one to break.** `in-diff` is
   ignored on non-`pull_request` events, so keying the threshold off
   `inputs.in-diff` alone would apply the PR-sized floor to the scheduled
   sweep of the 3 repos that run both. `shard-plan` publishes
   `in-diff-active` as the ONE authority and `mutation-aggregate` reads it
   rather than re-deriving it, so the job that sizes the matrix and the job
   that picks the floor cannot drift. An absent signal selects the STRICT
   floor (fail closed). `ci.yml` and `self-test.yml` each pin this live by
   passing an unsatisfiable `in-diff-threshold: 101` to a whole-repo job —
   do not "tidy" those away.

   **The failure message is scope-aware on purpose.** "Add tests that exercise
   more code paths" is right for a whole-repo run and misdirecting on a scoped
   one, where the real facts are the sample size and (often) the wrong floor;
   the scoped branch says so and disclaims that the figure is evidence of a
   regression. `tests/mutation_threshold_scope.bats` pins all of the above,
   including that `in-diff-threshold: 0` is a real floor while only `-1` means
   unset.

   **The perverse incentive is inherent to any absolute floor here** and is
   documented in the input, not hidden: touching a weak file *in order to
   improve it* pulls its lines into scope and is penalised for the weakness it
   is there to fix. Only a no-regression gate (compare the same code against
   the base commit) removes it. cargo-mutants has the raw material —
   per-mutant `outcomes.json`, and `--iterate` already carries
   `previously_caught.txt` between runs — but no built-in base comparison, and
   a PR's genuinely new lines have no base counterpart, so it needs a durable
   per-file baseline from the scheduled sweep rather than a flag.

5. **Coverage threshold** (`coverage-threshold`, default 80) is per-workflow input.
   Callers override per their own standard.

6. **`dtolnay/rust-toolchain` pinned to full SHA.** Renovate manages this.

7. **Concurrency is caller-controlled.** Never add `concurrency:` to reusable workflows.

8. **Container build in `self-test.yml`:** pass `push: false` or omit registry inputs —
   no registry credentials required in this repo.

9. **`cargo-build-jobs` input (default `"auto"`) caps `CARGO_BUILD_JOBS`** on every
   reusable workflow that compiles Rust source: `rust-build.yml`, `rust-test.yml`,
   `rust-docs.yml`, `rust-mutation.yml`, `rust-coverage.yml`,
   `rust-integration-coverage.yml`, `rust-bench.yml`, `rust-miri.yml`,
   `rust-proptest.yml`, `rust-msrv.yml`, `rust-lint.yml` (clippy
   is a full compile), `rust-quick-checks.yml` (its clippy step), and
   `rust-sonar.yml` (its llvm-cov build). Prevents rustc's default full-core
   parallelism from OOM-SIGKILLing a job on a memory-constrained runner when
   compiling a heavy dependency graph (e.g. `aws-sdk-*` crates).

   **`"auto"` derives the cap from `/sys/fs/cgroup/memory.max` at job start**
   (~1 GiB per compile unit, MINUS a 1 GiB reserve for the runner agent,
   capped by `nproc`, floored at 1) in a `Resolve build parallelism` step that
   runs before anything invokes cargo.

   **The 1 GiB reserve is load-bearing, and its absence was a live outage.**
   The agent shares the pod cgroup with rustc, so budgeting the WHOLE limit to
   compile units kills the agent, not the build: the pod is OOMKilled
   (exit 137), restarts `0/1 Ready`, and the job surfaces as `cancelled` —
   which then cascades (a cancelled mutation shard makes `mutation-aggregate`
   fail with "Not computing an aggregate score"). Before the reserve, `auto`
   derived **3** on the `heavy` tier against that tier's hard 3Gi cap, i.e. it
   left zero bytes for the agent. With it, `heavy` derives **2**, which
   independently reproduces `ffreis-home-infra`'s own measured pin
   (`gha_runner_cargo_build_jobs: 2`, recorded there as "2 jobs peaks ~3 GiB
   vs ~5.4 GiB at the ~4-job default"). `light` (1.5Gi) still floors to 1, so
   the reserve changed exactly one tier — it is a targeted fix, not a
   fleet-wide retune.

   **The live tiers, and where they are defined.** The authority is
   `platform/ffreis-home-infra`'s ansible role
   `roles/gha_runner/defaults/main.yml`, key `gha_runner_deployments` (read
   2026-10-11): `heavy` = 1750m cpu / 3Gi memory / 24Gi ephemeral-storage,
   `light` = 1000m / 1.5Gi / 12Gi. `requests == limits` on both, so these are
   Guaranteed-QoS HARD caps with no burst room. **`heavy` is the largest tier
   these workflows target** — that role also defines `large` (5Gi) and `xl`
   (8Gi), and item 13 records why reaching for them is a trap (they are
   unschedulable alongside light/heavy, so a job queues forever instead of
   failing, which is worse than the OOM). Do not introduce a `large` or `xl`
   default here; split the job instead (item 9a).

   **The resolve step is the single authority on the value.**
   It is deliberately NOT a job-level `env:` any more: a `$GITHUB_ENV` write
   overrides both a job-level `env:` and the pod's container env (measured on
   a real runner, not assumed), so the step is authoritative — and if it were
   ever skipped, the pod's own value applies as a safe fallback instead of the
   variable being unset.

   **Why derived rather than a constant:** the previous default `"4"` was
   documented as memory-safe on a 4.5Gi pod and was never updated as the tier
   went 4.5Gi -> 2Gi -> 2.25Gi -> 2.5Gi -> 3Gi, silently over-committing every
   caller. That failure is not loud — the runner agent shares the pod cgroup,
   so it dies and the job reads as "the self-hosted runner lost communication
   with the server" with no logs. (This very list said `"4"` while `main` said
   `"2"`, which is the same drift one level up.)

   **An explicit number always wins over `auto`**, and some crates need it:
   `ffreis-rust-shared` peaked at 2541 MB with `jobs=1` against a 2560M limit,
   so memory is dominated by a per-crate baseline rather than being linear in
   job count — no derivation rescues a crate whose baseline alone exceeds the
   pod. The honest fix there is to make the JOB SMALLER (item 9a), not to ask
   for a bigger tier. Unreadable or unlimited limits (hosted runners,
   cgroup v1) fall back to `2`, never to a large guess.

   9a. **`packages` on `rust-lint.yml` and `rust-test.yml` splits one
   whole-workspace job into one job per crate** (a matrix leg per package,
   each invoking cargo with `-p <package>`). This is the lever that actually
   shrinks the work, where `cargo-build-jobs` only caps concurrency inside a
   job that still compiles everything — and peak memory is set by the largest
   compilation unit, not by how many run at once.

   **Backward compatibility is the whole design, and it is asserted, not
   assumed.** An empty `packages` (the default) leaves the pre-existing job
   untouched: same job id (`lint` / `test`), same command, no `needs`, no
   `strategy`. The split lives in a SEPARATE job id (`lint-package` /
   `test-package`) gated on `inputs.packages != ''`, and the original is gated
   on `inputs.packages == ''` — mutually exclusive, never both. The reason to
   be this careful: `lint` and `test` are required status checks on consumer
   repos across two owners, Renovate auto-merges pin bumps with no human
   review, and folding the original into a matrix would append the leg's
   values to the rendered job name and leave those checks permanently
   pending — which reads as "still running", not as a break.
   `tests/packages_matrix.bats` cases 8-11 assert each half of that
   structurally against the shipped YAML.

   **`fail-fast: false`** on the matrix: one crate's failure must not cancel
   its siblings, both because you want every crate's errors from one run and
   because a cancelled sibling surfaces as `cancelled` rather than a failure
   — the same misreading that cost multiple sessions in item 13.

   **Caches are ISOLATED per leg**, not shared: the `rust-cache` `key` carries
   the package name. A shared key would restore the whole workspace's
   `target/` into every leg, re-inflating both the memory and the 24Gi
   ephemeral-storage pressure the split exists to remove, and concurrent jobs
   sharing one cargo target dir have already corrupted results in this fleet.
   `rust-cache`'s default key already folds in the matrix, but relying on that
   is an undeclared assumption, so it is declared.

   **A non-empty `packages` that parses to zero names is a HARD ERROR**, never
   a silent fall back to the whole-workspace run — the caller set it precisely
   because the workspace does not fit, so quietly restoring the unsplit
   command reintroduces the OOM it was escaping. Same rule as item 4b: absence
   of evidence is not evidence of success. Package names must also START with
   an alphanumeric or `_`, because a bare charset class accepted `--workspace`
   and would have passed it to cargo as a FLAG (caught by its own bats case,
   not by review).

   Three input spellings normalise to the same matrix (JSON array, comma list,
   newline list). `ci.yml` and `self-test.yml` each dogfood BOTH paths —
   `lint`/`test` on the default, `lint-per-package`/`test-per-package` on the
   split, using the JSON and bare-name spellings respectively so both branches
   of the normaliser run for real on every PR, not only in bats.

   `tests/resolve_build_parallelism.bats` (run by `make test`, and by the
   `resolve-parallelism-tests` job in `ci.yml`) exercises the script
   **extracted from the YAML** rather than a copy, and guards the 13 duplicated
   copies against drifting apart. Its `case 2b` asserts the agent reserve as a
   PROPERTY (the compile-unit budget always leaves >= 1 GiB of the pod) rather
   than as three magic numbers, so a future retune that spends the whole limit
   again fails even if it updates `case 2`'s expected values to match itself.
   Which workflows need the step is derived from the cargo verbs each file
   invokes, not hand-listed.

   `rust-fmt.yml`, `rust-deny.yml`, `rust-affected.yml`, `rust-container.yml`,
   `rust-semgrep.yml`, `rust-security.yml`, and `rust-lock-sync.yml` are
   intentionally NOT wired — none compile the caller's workspace (`cargo
   fmt`/`cargo deny check`/`cargo metadata`/`cargo audit` all work off the
   manifest or lockfile, `cargo metadata --locked` likewise, and
   `rust-security.yml` deliberately uses a prebuilt cargo-audit binary rather
   than `cargo install`).

10. **`--locked` is conditional on `Cargo.lock` existing**, only in
    `rust-build.yml` and `rust-msrv.yml` — the only two reusable workflows that
    hardcode `--locked` against the *caller's own* workspace build. Every other
    `--locked` in this repo (`rust-quick-checks.yml`, `rust-sonar.yml`,
    `rust-mutation.yml`, `rust-security.yml`) is a `cargo install <tool>
    --locked` pinning the installed TOOL's own bundled lockfile, not the
    caller's — leave those hardcoded. Library crates in the fleet gitignore
    `Cargo.lock` (only binaries/Lambdas commit it), so an unconditional
    `--locked` broke every library caller. Do not hardcode `--locked`
    unconditionally again; detect with `[ -f Cargo.lock ] && locked_arr=("--locked")`.

11. **`rust-integration-coverage.yml` is a SEPARATE metric from `rust-coverage.yml`,
    not a merge of the two.** It runs `cargo llvm-cov ... -- --include-ignored
    --test-threads=1` to a distinct `lcov-integration.info` file, gated by its own
    `coverage-threshold` input, uploaded to Codecov under its own `codecov-flags`
    (default `integration` vs. the unit workflow's `unit`) so the two floors can be
    enforced and tracked independently. It targets convention (a) — `#[ignore]`-tagged
    tests colocated in the crate under test (see the rust-lambda project template) —
    as the primary path; convention (b) (a dedicated `integration-tests` workspace
    member, see a private consumer's `lambdas/integration-tests/`) also works
    unmodified since `--include-ignored` is a no-op with nothing ignored and
    `--workspace` already covers the extra member. `--test-threads=1` is the
    workflow default (not just a caller convention) because integration suites
    commonly share fixtures/DB state/env vars that break under parallel execution.

11b. **`CODECOV_TOKEN` is `required: false` on both coverage workflows'
    `secrets:` block, and the upload-gate step must actually honor that on
    EVERY trigger, push included.** A caller repo with no Codecov integration
    configured must never have its default-branch CI fail over this — the
    coverage-threshold check earlier in the same job is the real correctness
    gate; the Codecov upload is supplementary reporting. Do not reintroduce a
    push-specific hard-fail without deliberately flipping this secret to
    `required: true` fleet-wide first (i.e. auditing every caller for the
    token before tightening the contract, not after).

12. **`rust-mutation.yml`'s `mutants-args` default (`''`) mutates the WHOLE
    workspace** — every crate, not just the one under review. This is the exact
    failure mode that has filled the workspace's build machine's disk before.
    Multi-crate callers MUST pass `-p <crate-name>` (or run a matrix, one job per
    crate). The job itself now prints a `::warning::` (not a failure — a rollout
    safety net, not a policy gate) when `mutants-args` is empty AND the checked-out
    `Cargo.toml` declares a multi-member `[workspace]`, detected via `cargo
    metadata --no-deps` + `jq` (falls back to a `Cargo.toml` text scan if either is
    unavailable). Do NOT change the default without a deliberate, separately-flagged
    migration — single-crate callers rely on the current unscoped behavior being a
    no-op for them. There is no `packages` input on this workflow; the only
    (and correct) scoping mechanism is `mutants-args: '-p <crate>'` — some callers
    have historically passed an invalid `packages:` key that GitHub Actions
    silently drops (not a supported input; fix at the caller, not here).

13. **`rust-mutation.yml`'s `runner` input defaults to the `heavy` self-hosted
    tier (`["self-hosted","local","heavy"]`), not `light` and NOT `xl`.**
    cargo-mutants rebuilds the crate once per mutant and is the single most
    memory-hungry job in the fleet; the `light` tier is a 2Gi pod, and
    because the GitHub runner AGENT shares that pod's cgroup with the build,
    the agent itself gets OOM-killed before the job ever reaches `Compute
    score and enforce threshold`. That surfaces as "the self-hosted runner
    lost communication with the server" with `BlobNotFound` job logs —
    indistinguishable from a real network outage unless you check whether the
    scoring step ran — and was misdiagnosed as flaky infra for multiple
    sessions before being traced to the pod (measured live: 1714Mi against
    the 2Gi limit). Every other reusable `rust-*.yml` workflow in this repo
    still defaults `runner` to `light`; do not "fix" those too without
    separately verifying they need it — `rust-mutation.yml` is the outlier
    because it is the only workflow that rebuilds the crate per mutant rather
    than once.

    **A first correction over-shot to `xl` (8Gi) — do not repeat that
    mistake.** The reasoning at the time ("xl fits the footprint and scales
    to zero like light") sounded right but was never checked against
    scheduling: xl sits at 0 replicas because it is UNSCHEDULABLE, not idle.
    Its 8Gi pod cannot be admitted on either fleet node while light/heavy are
    already running (burst-node: 9.71Gi allocatable, ~4.7Gi free;
    local-server: 7.58Gi allocatable, ~3.6Gi free — job-arbiter only
    schedules a class when a single node can hold it), so a mutation job on
    xl queues forever instead of failing — worse than the OOM it replaced,
    because a queued job never surfaces as a failure at all. `heavy` (3Gi) is
    50% headroom over the 2Gi that OOM'd and IS schedulable alongside
    light/heavy on either node. Evidence it's enough without measuring a
    third tier: `ffreis-job-arbiter`'s mutation job PASSED on the 2Gi light
    tier; only `ffreis-cluster-warden`'s failed there — so the real
    requirement sits between 2Gi and something modest, not up at 8Gi. If a
    future crate's mutation job OOMs even on `heavy`, measure its actual
    footprint before reaching for `xl` again; do not assume by elimination.

14. **`rust-mutation.yml`'s `mutation` job is a matrix over `shard-count`
    shards (default 4), aggregated by a separate `mutation-aggregate` job —
    it is a JOB-SIZE fix, not a wall-clock fix.** The fleet's `heavy`
    self-hosted class (item 13) is capped at `max_replicas: 1`
    (`platform/ffreis-home-infra` ansible role `job_arbiter`, `ci-build`
    class), so shards queue and run SERIALLY on one pod — sharding here only
    guarantees no single job can exceed `timeout-minutes` (default 85,
    deliberately under job-arbiter's 90-min stale-job reaper) or get
    silently killed mid-run; it does NOT parallelize the work, and adds
    roughly N× the fixed per-shard overhead (checkout, toolchain install,
    baseline test run) to total wall-clock. Do not raise the default
    `shard-count` to "go faster" — it won't, under today's runner capacity —
    and do not add a second `runner: heavy` replica to make it actually
    parallel without first checking it fits: 2 × 3Gi = 6Gi exceeds either
    node's currently-free headroom (burst-node ~4.7Gi, local-server ~3.6Gi),
    the same unschedulable trap item 13's `xl` mistake fell into.

    The `in-diff` input (default `false`) is the lever that actually reduces
    wall-clock — it scopes the WORK (only the PR's changed `.rs` lines)
    rather than just redistributing the same work across more jobs. It
    defaults to `false` at this reusable-workflow level, not `true`,
    DELIBERATELY: this repo's own `renovate/github-actions.json` preset
    auto-merges minor/patch/digest bumps to `uses: FelipeFuhr/...@SHA` pins
    with no human review, so flipping the default here would silently
    narrow every already-migrated caller's mutation gate from whole-crate to
    diff-only the moment Renovate bumps their pin — with no scheduled
    full-sweep recovering the coverage that was lost, since (verified
    2026-08-23) not one fleet consumer of this workflow has a `schedule:`
    trigger for a full/unscoped run. That is exactly the "silently weaken a
    gate" failure mode the workspace rules forbid. Adopt `in-diff: true`
    per-repo, explicitly, paired with a companion `schedule:`-triggered full
    run (`in-diff` omitted/false, `shard-count` raised for that crate) in the
    SAME PR — never as a bare default flip.

    On a `pull_request` event with `in-diff` actually active, `shard-plan`
    collapses `shard-count` to 1 automatically regardless of the caller's
    input — a diff-scoped PR run is typically a handful of mutants (measured:
    7 mutants / 109s on ffreis-job-arbiter), and sharding that would pay N×
    fixed overhead for work that finishes in under a minute unsharded.


15. **A runner-label array means opposite things depending on how it is
    consumed. `runner:` inputs are FLAT; `rust-build.yml`'s `os-list` is a
    MATRIX AXIS and must be NESTED.**

    ```yaml
    runs-on: ${{ fromJson(inputs.runner) }}     # the array IS one label set
    runs-on: ${{ matrix.os }}                   # each ELEMENT of the array is
      # with  os: ${{ fromJson(inputs.os-list) }}  one leg's WHOLE label set
    ```

    So `'["self-hosted","local"]'` is correct for every `runner:` input in this
    repo and WRONG for `os-list`, where it expands to two legs labelled
    `self-hosted` and `local` separately. That is not a loud failure:
    job-arbiter's `match_class` requires a class's configured labels to be a
    SUBSET of the job's labels, so a single-label job matches zero classes,
    never triggers a scale-up, and is logged `"reason":"queued_unroutable"` —
    yet it still runs opportunistically on any pod a sibling job already scaled
    up. It strands only when nothing else is scaling that tier.

    v2.0.0 (#74) rewrote every runner default from `["ubuntu-latest"]` to
    `["self-hosted","local"]` in one pass; correct for the 17 `runner:` inputs,
    wrong for `os-list`, and it went unnoticed across the whole v2.x line until
    `ffreis-forma-lambdas-rust` #21. `os-list`'s default is now
    `'[["self-hosted","local"]]'`. A multi-leg value still works
    (`'[["self-hosted","local"],["ubuntu-latest"]]'` = two legs), and a
    single-label GitHub-hosted leg needs no nesting (`'["ubuntu-latest"]'`).

    `tests/runner_labels.bats` asserts BOTH directions structurally over every
    workflow — matrix axes nested, directly-consumed inputs flat — so neither
    a new matrix-axis workflow nor an over-eager sweep can reintroduce either
    half. Do not "fix" a `runner:` input by nesting it.

16. **`rust-lock-sync.yml` (added for a fleet consumer that has a real
    `Cargo.lock`, mirroring `ffreis-workflows-python`'s `python-lock-sync.yml`
    — no equivalent existed for Cargo before this).** Uses `cargo metadata
    --locked --all-features --format-version 1` as the check: `--locked`
    makes cargo fail rather than silently re-resolve if `Cargo.lock` would
    need to change to satisfy `Cargo.toml`, and `cargo metadata` never
    invokes rustc, so this is a manifest/lockfile-only check like
    `rust-deny.yml`, not a build. **Skips cleanly (exit 0, not a failure)
    when no `Cargo.lock` is checked in** — per item 10, library crates in the
    fleet gitignore it, and a caller with nothing committed has nothing to
    check; do not make this an error. `examples/hello` commits `Cargo.lock`
    (binary-shaped fixture) specifically so `self-test.yml`'s `lock-sync` job
    exercises the real check path, not just the skip branch.

17. **`rust-mutation.yml`'s `--in-diff` path handling is relative to
    `working-directory`, and MUST stay that way.** cargo-mutants runs inside
    `inputs.working-directory` and reads the diff's paths as relative to there.
    The diff step therefore runs in that same directory and uses
    `git diff --relative`. Computing it at the repo root instead emits
    repo-root paths, and for any caller whose Cargo workspace sits in a
    subdirectory every hunk path then carries a prefix cargo-mutants cannot
    match — it logs `No mutants to filter`, writes no outcome files, and the
    scorer hard-fails on a run that measured nothing.

    That is not hypothetical: it silently disabled this gate on EVERY
    `*-lambdas-rust` repo in the fleet, all of which pass
    `working-directory: lambdas`. It stayed invisible for as long as the scorer
    treated "no outcomes" as a clean 100% (see the `--output` note in
    `rust-mutation.yml`), and surfaced only once that was hardened.

    A guard in the diff step now fails loudly, naming the offending path, if
    the first diff entry does not resolve relative to the workspace directory.
    Do not remove it: without it the symptom appears three steps later as an
    unexplained scorer failure. `self-test.yml` exercises a subdirectory
    workspace (`examples/hello`) but NOT with `in-diff: true`, which is exactly
    why this was not caught there — and turning it on in that job would make
    its threshold check vacuous whenever the PR happens not to touch
    `examples/hello`, so the guard is the lock, not a self-test.

18. **`rust-clock-lint.yml` ships NON-BLOCKING (`fail_on_violation` defaults to
    `false`) and must stay that way.** `ffreis-rust-shared` itself,
    `ffreis-forma` and petlook all call `Utc::now()` today, so flipping the
    default here turns the whole Rust fleet red on merge the next time
    Renovate bumps a caller's pin — the identical "silently tighten a gate on
    every already-migrated caller" trap item 14 records for `in-diff`.
    Blocking is adopted PER REPO, explicitly, in that repo's own PR, once its
    call sites take `&dyn Clock` and its allowlist covers its adapters.

    **A committed `allowlist-file` REPLACES the built-in baseline, it does not
    extend it.** A repo adopting an allowlist has to carry the adapter/bin/
    test patterns over or it starts flagging its own `Clock` adapter.
    `tests/clock_lint.bats` asserts exactly that (1 violation, not 0, against
    `tests/fixtures/clock-violations/allowlist.txt`), because the opposite
    behaviour is the intuitive guess.

    **Two vacuity guards are load-bearing.** A scan matching zero `.rs` files
    is a HARD FAILURE (a wrong `working-directory` must never read as clean —
    item 4b), and an allowlist that swallows every file emits a `::warning::`
    instead of passing quietly. A non-blocking lint is the easiest kind to
    break unnoticed: nothing ever goes red, so "found nothing" and "cannot
    find anything" look identical.

    **`self-test.yml` proves it can fail, and cannot do so with a second
    `uses:` job.** GitHub forbids `continue-on-error` on a job that calls a
    reusable workflow (actionlint rejects it outright), so an expected-failure
    job would redden self-test itself. `assert-clock-lint-can-fail` therefore
    asserts the non-blocking call's `violations`/`files-checked` outputs AND
    runs the workflow's own scan step — extracted from the YAML by step name,
    the same artifact `tests/clock_lint.bats` runs — with
    `FAIL_ON_VIOLATION=true`, requiring a nonzero exit. Renaming the step
    `Scan for direct clock reads` breaks both; the extraction fails loudly
    rather than silently testing nothing.

    `tests/fixtures/clock-violations/` is DELIBERATELY violating: five real
    reads (imported, fully-qualified, chrono's `Utc::now()`, a
    `*slot = Instant::now();` deref whose leading asterisk a naive comment
    filter swallows, and a bare `chrono::Local::now()` call — added because
    `Local::now()` previously had only NEGATIVE fixture cases, a comment
    mention and a `clock-lint:allow`-suppressed line, so that spelling was
    never actually proven to fire), plus a commented mention, a
    baseline-allowlisted adapter, and a `clock-lint:allow` line — none of
    which may be counted. Do not "fix" it, for the same reason
    `examples/partial`'s `shrink_to_fit_len()` stays untested.

19. **`rust-mutation.yml`'s aggregate scores a SHARD UNION, and that union has
    to be proven complete before it is scored — which is the only reason every
    successful shard leaves a receipt.**

    `mutation-aggregate`'s scorer sums outcome files with
    `downloaded/mutants-report-shard-*/<file>` under `shopt -s nullglob`, so a
    shard whose artifact never arrived contributes 0 caught and 0 missed
    SILENTLY. The score becomes a ratio over whatever subset did arrive and the
    run reports a pass on a partial measurement; with every artifact missing it
    takes the `total == 0` branch and reports a clean 100 — item 4b's bug one
    level up. Demonstrated on a fixture: 4 planned shards, shard 2 (holding 10
    surviving mutants) absent, scorer alone reports **100% ≥ 80%, exit 0**;
    the same fixture complete is **37%**.

    **`Fail fast if any shard did not succeed` does not catch it.** That step
    reads `needs.mutation.result`, the MATRIX AGGREGATE, which reads `success`
    as long as no leg failed — an upload that failed, an artifact that expired,
    or a leg skipped individually all leave it at `success`. `Download all
    shard reports` is deliberately `continue-on-error: true`
    (`download-artifact` errors when a `pattern:` matches nothing), so a
    download that failed outright is invisible there too. `Assert every shard
    reported` is the only place either shape surfaces.

    **The receipt is what makes the assertion possible, not a nicety.** Two
    cases were indistinguishable from the artifact side: a shard that ran and
    legitimately had nothing to mutate (no `mutants.out/`, so
    `if-no-files-found: ignore` creates NO artifact — item 4b's and item 17's
    `--in-diff` cases, plus `steps.diff.outputs.result == 'empty'` skipping
    `Run mutation testing` outright), versus a shard whose artifact went
    missing. Both land as zero directories. `Leave a shard receipt so the
    aggregate can count reporters` writes `mutants.out/shard-receipt.txt` on
    every successful shard, so "all N reported and collectively had nothing to
    mutate" arrives as N directories holding only receipts and still passes via
    the scorer's `total == 0` branch, while "fewer than N reported" fails.
    **Zero shard artifacts in total must stay a legitimate pass** — do not
    "simplify" this by having the assertion tolerate a zero count instead,
    which waves through exactly the worst case (every artifact missing, clean
    100).

    Two orderings are load-bearing. The receipt step runs AFTER `Guard against
    a silent harness failure`, never before — creating `mutants.out/` ahead of
    that guard masks its missing-directory and missing-outcome-file checks. And
    the assertion runs BEFORE the scorer, or it is decoration. The receipt
    filename must stay outside `caught/missed/unviable/timeout.txt` or every
    shard inflates the counts by one. The receipt step carries no `if:`, so a
    shard that actually failed leaves none and is caught twice over.

    Missing indices are a hard failure; an index OUTSIDE `0..total-1` is only a
    `::warning::` — extra evidence cannot hide a surviving mutant, and it is
    structurally impossible while the matrix comes from `shard-plan`'s
    `seq 0 total-1`. The check is per-index rather than a bare count comparison
    so one missing shard plus one stray directory cannot cancel out to the
    right total.

    **`self-test.yml` and `ci.yml` exercise only the passing side.** GitHub
    forbids `continue-on-error` on a job that calls a reusable workflow
    (actionlint rejects it), so neither can run a mutation job with a
    deliberately-deleted shard artifact without reddening itself — the same
    constraint recorded for `assert-clock-lint-can-fail` in item 18.
    `tests/mutation_shard_completeness.bats` is the proof the gate can fail: it
    runs both steps extracted from the YAML by step name and asserts the
    missing-shard, all-missing, absent-`downloaded/`, unknown-`total` and
    stray-plus-missing shapes, alongside the legitimate "all reported, nothing
    to mutate" pass assembled end to end from the receipt step's own output.
    Renaming either step breaks the extraction loudly rather than silently
    testing nothing.

20. **`rust-mutation.yml` redirects `TMPDIR` off the pod's `tmp` volume, and
    the per-tier emptyDir `sizeLimit`s are a FOURTH axis that is invisible in
    `resources.requests`.** cargo-mutants copies the source tree — and, via
    its default `copy_target`, `target/` with it — into one scratch directory
    PER PARALLEL JOB and builds there. Those land under `TMPDIR`, i.e. `/tmp`,
    which in this fleet's runner pods is an emptyDir whose cap NO tier raises
    above 10Gi. The pod is Evicted mid-run and the job reports only:

    ```
    Found 442 mutants to test
    ok      Unmutated baseline in 285s build + 4s test
    ERROR interrupted
    ##[error]The runner has received a shutdown signal.
    ```

    The cause is visible only in the kubelet event — `Evicted: Usage of
    EmptyDir volume "tmp" exceeds the limit "10Gi"` — never in the job log, so
    it reads as the same "runner lost communication" network failure items 9
    and 13 were each misdiagnosed as. Measured 2026-11-04 on
    `ffreis-urbs-admin` run 41738911842: 13m13s elapsed, **zero mutants
    tested**, and item 4b's "absence of evidence is not evidence of success"
    guard is the only reason it did not report a pass.

    **The volume caps, which do not follow from the resource requests:**

    | tier | cpu | memory | ephemeral-storage | `work` | **`tmp`** |
    | --- | --- | --- | --- | --- | --- |
    | light | 1 | 1536Mi | 12Gi | 8Gi | **2Gi** |
    | heavy | 1750m | 3Gi | 24Gi | 14Gi | **8Gi** |
    | large | 2 | 5Gi | 32Gi | 20Gi | **10Gi** |
    | xl | 4 | 8Gi | 40Gi | 28Gi | **10Gi** |

    Read the volume `sizeLimit`s, not just `resources`, before concluding a job
    fits a tier. Note `large` dominates `heavy` on every axis including these
    two — but **no tier gives cargo-mutants more than 10Gi of `/tmp`, `xl`
    included**, so moving up a tier was never going to fix this.

    The fix is the same one `RUSTUP_HOME` already applies for the same reason
    (that env block's comment derives it in full): point it at the `work`
    emptyDir, the only mount with room. It is a `$GITHUB_ENV` write in a
    `Redirect TMPDIR off the tmp volume` step that is **the FIRST step of the
    `mutation` job**, not a job-level `env:`, for two independent reasons:
    `RUNNER_TEMP` is only readable from a step, so the value stays correct on
    the hosted runners the `runs-on` expression routes public repos to; and the
    variable cannot exist before the `mkdir` that backs it, so no step — the
    node-based actions that read `os.tmpdir()` included — can observe a
    `TMPDIR` that is not there. A job-level `env:` has exactly that window.

    **This buys a bigger budget; it does not remove the limit** — `work` is
    shared with `target/`. `in-place: true` is what removes the tree copies
    altogether and is the better answer for any caller whose suite is safe
    against a live checkout; prefer it where that holds.

    `mutation-warm` deliberately does NOT get the redirect: its one build is
    an ordinary `cargo test --no-run` with no tree copy, the shape every other
    `rust-*.yml` job runs on these tiers without eviction. That choice is
    asserted, not just stated — `tests/mutation_tmpdir.bats` case 6 fails if
    the step is copied there, so a future need to add it prompts updating the
    reasoning rather than quietly forking a second copy that then drifts the
    way item 9's thirteen copies of the parallelism script could.

    Two wrong turns not to repeat. **`mutants-args: -p <crate>`** is the right
    advice for the multi-crate workspaces the workflow warns about, and does
    nothing here: `ffreis-urbs-admin` is single-crate (`member_count=0`, the
    step logs `exit 0 # single-crate repo`) — check `cargo metadata` before
    quoting that warning. And **removing duplication is not removing
    complexity**: on the same PR, extracting three repeated
    audit-persist-respond blocks left a `rust:S3776` finding at 20 unchanged,
    because cognitive complexity counts BRANCHES, not statements. Re-measure
    before reporting a fix.

21. **An undeclared `secrets:`/`with:` key on a `workflow_call` is a
    `startup_failure`, and `tests/caller_callee_secret_contract.bats` is what
    catches it now.** Zero jobs are created, there is no log to read, and the
    check renders as though it is still queuing rather than as a failure —
    which is why this class has cost multiple sessions and keeps recurring
    (items 4a and 9a each record an instance).

    The suite walks every LOCAL `uses: ./...` call in `self-test.yml` and
    asserts the keys it passes are a subset of what the callee declares. Local
    calls only: a remote `uses:` cannot be resolved offline and guessing would
    make the check lie. `secrets: inherit` is a string rather than a mapping
    and declares nothing, so it is skipped rather than mis-parsed.

    **Two traps in the checker itself, both of which made it pass vacuously
    before being fixed:**

    - PyYAML parses an unquoted `on:` key as the **boolean `True`**, so a
      reusable workflow's trigger block is under `True`, not `"on"`. Looking
      only for the string finds nothing and declares everything valid.
    - `"./.github/workflows/x.yml".lstrip("./")` yields
      `"github/workflows/x.yml"` — `lstrip` strips every leading `.` and `/`
      CHARACTER, not the prefix. Use `removeprefix("./")`, and `resolve()`
      the workflows dir before taking `.parent`, since the path handed in
      contains `..`.

    Case 3 feeds it a known-bad fixture and case 4 asserts the inspected-call-
    site count is non-zero, because "no problems found" and "nothing was
    looked at" are otherwise identical outputs — same rule as item 4b.

    This matters most where the self-test cannot provide the coverage by
    running: `self-test.yml`'s `sonar` job is gated on
    `vars.SONAR_ENABLED == 'true'`, which is **not set on this repo**, so that
    job never executes here and could never catch a typo in `rust-sonar.yml`'s
    secret ids dynamically. Note the fleet asymmetry while you are here —
    `rust-sonar.yml` is opt-IN (`== 'true'`) whereas
    `ffreis-workflows-terraform`'s `tf-sonar.yml` is opt-OUT
    (`!= 'false'`), so terraform repos get sonar by default and Rust repos do
    not.
