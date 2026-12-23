# ffreis-platform-workflows-rust

<!-- ffreis-badges:start -->
[![CI](https://img.shields.io/endpoint?url=https://raw.githubusercontent.com/FelipeFuhr/ffreis-badges/main/badges/ffreis-workflows-rust/ci.json)](https://github.com/FelipeFuhr/ffreis-workflows-rust/actions) [![Latest version](https://img.shields.io/endpoint?url=https://raw.githubusercontent.com/FelipeFuhr/ffreis-badges/main/badges/ffreis-workflows-rust/version.json)](https://github.com/FelipeFuhr/ffreis-workflows-rust/releases) [![License](https://img.shields.io/endpoint?url=https://raw.githubusercontent.com/FelipeFuhr/ffreis-badges/main/badges/ffreis-workflows-rust/license.json)](https://github.com/FelipeFuhr/ffreis-workflows-rust/blob/main/LICENSE)
<!-- ffreis-badges:end -->

Reusable GitHub Actions workflows for Rust projects in the ffreis org.


All workflows use `on: workflow_call` and should be consumed from other repositories by pinning to a specific commit SHA for reproducibility and security. Example:

```yaml
uses: ffreis/ffreis-platform-workflows-rust/.github/workflows/<file>.yml@<sha> # v1.x.y
```

Replace `<sha>` with the commit SHA corresponding to the desired release tag. Avoid using `@main` or floating `@vX` tags for production workflows.

---

## Workflows

| Workflow file | Purpose | Key inputs |
|---|---|---|
| `rust-fmt.yml` | `cargo fmt --all -- --check` | `toolchain`, `working-directory` |
| `rust-lint.yml` | Clippy with `-- -D warnings` | `toolchain`, `working-directory`, `clippy-args`, `packages` (JSON/comma/newline list — one job per crate, see [Splitting a job per package](#splitting-a-job-per-package)) |
| `rust-test.yml` | `cargo test` | `toolchain`, `working-directory`, `test-args`, `timeout-minutes`, `packages` (JSON/comma/newline list — one job per crate, see [Splitting a job per package](#splitting-a-job-per-package)) |
| `rust-build.yml` | Matrix build across Rust versions and runner legs | `rust-versions` (JSON), `os-list` (JSON **array of legs** — see [Matrix build](#matrix-build)), `working-directory`, `build-args` |
| `rust-security.yml` | `cargo-audit` CVE scan (schedule weekly in caller) | `toolchain`, `working-directory`, `ignore-advisories` |
| `rust-coverage.yml` | `cargo-llvm-cov` + Codecov upload (unit tests) | `toolchain`, `working-directory`, `coverage-args`, `coverage-threshold`, `codecov-flags`; secret `CODECOV_TOKEN` |
| `rust-integration-coverage.yml` | `cargo-llvm-cov --include-ignored` + Codecov upload (integration tests), gated as a separate metric from unit coverage | `toolchain`, `working-directory`, `coverage-args`, `coverage-threshold`, `codecov-flags`; secret `CODECOV_TOKEN` |
| `rust-container.yml` | Container image build (podman/docker) + smoke test | `image-name` (required), `containerfile`, `context`, `build-args` |
| `rust-deny.yml` | `cargo-deny` license/ban/advisory/source checks | `working-directory`, `checks` |
| `rust-docs.yml` | `cargo doc` with `RUSTDOCFLAGS=-D warnings` | `toolchain`, `working-directory`, `doc-args` |
| `rust-msrv.yml` | Compile + test-compile against declared MSRV | `msrv` (required), `working-directory`, `build-args` |
| `rust-bench.yml` | Criterion benchmarks + artifact upload | `toolchain`, `working-directory`, `bench-args`, `timeout-minutes` |
| `rust-miri.yml` | Miri undefined-behavior detection (nightly) | `working-directory`, `miri-args`, `timeout-minutes` |
| `rust-clock-lint.yml` | Flags direct wall-clock reads (`SystemTime::now()`, `Utc::now()`, `Local::now()`, `Instant::now()`) outside adapter paths. **Non-blocking by default** | `working-directory`, `fail_on_violation` (default **false**), `allowlist-file` |

---

## Caller examples

### Format check on every PR

```yaml
# .github/workflows/ci.yml  (in consumer repo)
name: CI

on:
  pull_request:
    branches: [main]

jobs:
  fmt:
    uses: ffreis/ffreis-platform-workflows-rust/.github/workflows/rust-fmt.yml@<sha> # v1.x.y
    with:
      working-directory: app
```

### Lint

```yaml
  lint:
    uses: ffreis/ffreis-platform-workflows-rust/.github/workflows/rust-lint.yml@<sha> # v1.x.y
    with:
      working-directory: app
      clippy-args: "-- -D warnings"
```

### Tests

```yaml
  test:
    uses: ffreis/ffreis-platform-workflows-rust/.github/workflows/rust-test.yml@<sha> # v1.x.y
    with:
      working-directory: app
      test-args: "--all-features"
      timeout-minutes: 20
```

### Splitting a job per package

`rust-lint.yml` and `rust-test.yml` accept an optional `packages` input. When
it is non-empty, the job runs as a **matrix with one leg per package**, each
invoking cargo with `-p <package>`, instead of one job over the whole
workspace. Each leg then compiles roughly one crate's worth.

This is the fix for a multi-crate workspace that does not fit the runner pod.
It is a different lever from `cargo-build-jobs`, which only caps how many
compile units run at once *inside* a single whole-workspace job — on the
`heavy` tier (1750m cpu / 3Gi memory, hard-capped) the workspace's peak is set
by its largest compilation unit, so capping parallelism alone cannot rescue a
workspace whose aggregate baseline exceeds the pod.

```yaml
  lint:
    uses: ffreis/ffreis-platform-workflows-rust/.github/workflows/rust-lint.yml@<sha> # v1.x.y
    with:
      working-directory: app
      packages: '["api", "domain", "storage"]'
      runner: '["self-hosted","local","heavy"]'
```

Three spellings are accepted and normalise to the same matrix:

| Spelling | Example |
|---|---|
| JSON array | `packages: '["api","domain"]'` |
| comma list | `packages: "api, domain"` |
| newline list | a YAML block scalar, one name per line |

Notes:

- **Empty (the default) is the pre-existing behaviour, unchanged** — a single
  job whose id is still `lint` / `test`, running the same whole-workspace
  command. The split runs under a separate job id (`lint-package` /
  `test-package`), so callers that do not set `packages` see no new job, no
  renamed job and no changed command. That matters because `lint` and `test`
  are required status checks on consumer repos.
- The matrix is `fail-fast: false`: one crate's failure does not cancel its
  siblings.
- Each leg gets an **isolated** cargo cache (the `rust-cache` key carries the
  package name), so a leg restores roughly one crate's `target/` rather than
  the whole workspace's.
- On `rust-test.yml`, leave `cargo-args` **empty** when using `packages` —
  `cargo-args` is the other package-selection slot (it is what
  `rust-affected.yml` feeds). Setting both emits a `::warning::`.
- A non-empty `packages` that parses to zero names is a **hard error**, never
  a silent fall back to the whole-workspace run.
- `heavy` is the largest runner tier these workflows target. Split the job
  rather than asking for a bigger tier.

### Matrix build

`os-list` is a **matrix axis**, not a label set: each *element* becomes one
build leg's entire `runs-on`. A leg that needs several labels must therefore be
an **array of its own**. This is the opposite of the `runner:` input every other
`rust-*.yml` carries, which *is* consumed directly as the label set.

```yaml
  build:
    uses: ffreis/ffreis-platform-workflows-rust/.github/workflows/rust-build.yml@<sha> # v2.x.y
    with:
      rust-versions: '["stable","1.88.0"]'
      # One leg on the self-hosted pool (this is the default).
      os-list: '[["self-hosted","local"]]'
      working-directory: app
```

```yaml
      # Two legs, one per runner type.
      os-list: '[["self-hosted","local"],["ubuntu-latest"]]'

      # One leg on a GitHub-hosted runner. Single-label legs need no nesting.
      os-list: '["ubuntu-latest"]'

      # WRONG: two legs labelled `self-hosted` and `local` SEPARATELY. Neither
      # matches a self-hosted runner class, so job-arbiter never scales for it
      # and the run is logged `"reason":"queued_unroutable"`.
      os-list: '["self-hosted","local"]'
```

### Security audit (scheduled weekly)

```yaml
  audit:
    uses: ffreis/ffreis-platform-workflows-rust/.github/workflows/rust-security.yml@<sha> # v1.x.y
    with:
      working-directory: app
      ignore-advisories: "RUSTSEC-2024-0001"
```

### Coverage with Codecov

```yaml
  coverage:
    uses: ffreis/ffreis-platform-workflows-rust/.github/workflows/rust-coverage.yml@<sha> # v1.x.y
    with:
      working-directory: app
      coverage-threshold: 80
      codecov-flags: unit
    secrets:
      CODECOV_TOKEN: ${{ secrets.CODECOV_TOKEN }}
```

### Integration coverage with Codecov

`#[ignore]`-tagged tests colocated with the crate under test (convention (a) —
see e.g. the rust-lambda project template) are the primary target. Runs
`--include-ignored --test-threads=1` by default and uploads to a separate
Codecov flag so unit and integration floors are tracked independently.

```yaml
  integration-coverage:
    uses: ffreis/ffreis-platform-workflows-rust/.github/workflows/rust-integration-coverage.yml@<sha> # v1.x.y
    with:
      working-directory: app
      coverage-threshold: 75
      codecov-flags: integration
    secrets:
      CODECOV_TOKEN: ${{ secrets.CODECOV_TOKEN }}
```

### Container build

```yaml
  container:
    uses: ffreis/ffreis-platform-workflows-rust/.github/workflows/rust-container.yml@<sha> # v1.x.y
    with:
      image-name: my-service:latest
      containerfile: Containerfile
      context: .
```

### cargo-deny

```yaml
  deny:
    uses: ffreis/ffreis-platform-workflows-rust/.github/workflows/rust-deny.yml@<sha> # v1.x.y
    with:
      working-directory: app
```

> **Note:** The calling repository must have a `deny.toml` at the workspace root.

### Docs

```yaml
  docs:
    uses: ffreis/ffreis-platform-workflows-rust/.github/workflows/rust-docs.yml@<sha> # v1.x.y
    with:
      working-directory: app
```

### MSRV check

```yaml
  msrv:
    uses: ffreis/ffreis-platform-workflows-rust/.github/workflows/rust-msrv.yml@<sha> # v1.x.y
    with:
      msrv: "1.80.0"
      working-directory: app
```

### Benchmarks

```yaml
  bench:
    uses: ffreis/ffreis-platform-workflows-rust/.github/workflows/rust-bench.yml@<sha> # v1.x.y
    with:
      working-directory: app
      timeout-minutes: 90
```

### Miri

```yaml
  miri:
    uses: ffreis/ffreis-platform-workflows-rust/.github/workflows/rust-miri.yml@<sha> # v1.x.y
    with:
      working-directory: app
      timeout-minutes: 60
```

### Clock lint (direct wall-clock reads)

Keeps a crate from quietly reintroducing untestable time. No token-expiry,
cooldown, lock-decay or contest-week scenario can be replayed while domain code
reads the host clock directly; `ffreis-rust-shared`'s `clock::Clock` /
`clock::Rng` / `clock::IdSource` ports are the seam, and this is step 4 of that
migration — the part that stops the gap reopening.

```yaml
  clock-lint:
    uses: FelipeFuhr/ffreis-workflows-rust/.github/workflows/rust-clock-lint.yml@<sha> # v3.x.y
    with:
      working-directory: .
      # Omit (or false) while the repo still reads the clock directly: the job
      # annotates every finding and stays green. Flip to true, in its own PR,
      # once the call sites take `&dyn Clock`.
      fail_on_violation: false
```

**It ships non-blocking on purpose.** `ffreis-rust-shared` itself, `ffreis-forma`
and petlook all call `Utc::now()` today, so a blocking default would turn the
Rust fleet red on merge the moment Renovate bumped a caller's pin — the same
failure mode rule 14 records for `in-diff`.

**Allowlist.** `allowlist-file` (default `.github/clock-lint-allowlist.txt`)
takes newline-separated shell globs; `#` starts a comment and `*` crosses `/`.
When the file is absent this documented baseline applies instead, and the job
says which source it used:

```
*/src/clock.rs        */src/bin/*       */tests/*
*/src/time.rs         */src/main.rs     */benches/*
*/adapters/*          */build.rs        */examples/*
*/adapter/*                             */target/*
*_adapter.rs
```

A committed allowlist **replaces** the baseline rather than extending it, so
copy the adapter lines you still need. For a single line that cannot move yet,
append `// clock-lint:allow — <reason>` to it.

Outputs `violations` and `files-checked`; assert on `files-checked` if you want
to prove a run was not vacuous. A scan that matches **no** `.rs` file is a hard
failure, not a pass.

### Mutation testing: pick the threshold that matches the scope

`rust-mutation.yml` has two thresholds, because it has two scopes.

| Input | Scope | Use for |
|---|---|---|
| `threshold` | whole repo (whatever `mutants-args` leaves in scope) | the `schedule:`/dispatch full sweep |
| `in-diff-threshold` | only the `.rs` **lines** a PR changed | the `in-diff: true` PR job |

cargo-mutants' `--in-diff` is genuinely **line**-level, not file-level: it
filters the mutant set itself ("Include only mutants in code touched by this
diff"). Verified on a three-function single file whose diff touched one
function's body — `cargo mutants --list` reported 17 mutants, `--list
--in-diff` reported the **7** on the changed line and excluded all 10 in the
two untouched functions in the same file.

Reusing `threshold` for such a run is **wrong by construction**, not merely
mistuned: it is a floor under a whole-repo *average*, so applying it to a
handful of mutants asserts *"the changed slice is at or above the repo-wide
floor"* — false by definition for any below-average slice, and it fails on a
*slice* rather than on whether the *change* is tested. Measured on
`ffreis-job-arbiter` PR #123: `Caught: 3  Missed: 7  Unviable: 2` — **ten**
viable mutants, 30% against `threshold: 70`, with the mutation run itself
succeeding and only the comparison failing.

**There is no default number, deliberately.** At n=10 one mutant is worth ten
percentage points, so every threshold from 61 to 70 is the same gate and a
round number carries no meaning. `in-diff-threshold` defaults to `-1`
("unset"), which falls back to `threshold` and emits a loud warning rather than
failing, so existing callers keep working unchanged. Derive your own value: for
`k` surviving mutants you are willing to merge out of a typical `n`, set
`floor(100 * (n - k) / n)`. The job now prints both `n` and the per-mutant
granularity on every run.

It also creates a **perverse incentive**: touching a weak file *in order to
improve it* pulls its lines into scope and is penalised for the weakness it is
there to fix. A lower number blunts this; only a no-regression gate (compare
the same code against the base commit) removes it, and cargo-mutants has no
built-in base comparison today.

`in-diff-threshold` is **ignored** on a whole-repo run — `in-diff` off, or any
non-`pull_request` event — so setting it can never loosen the scheduled sweep.

```yaml
  mutation:                 # full sweep
    if: github.event_name != 'pull_request'
    uses: ...@<sha>
    with: { working-directory: app, threshold: 70 }
  mutation-incremental:     # PR gate
    if: github.event_name == 'pull_request'
    uses: ...@<sha>
    with: { working-directory: app, in-diff: true, threshold: 70, in-diff-threshold: 40 }
```

## Action version pins

| Action | Pinned SHA |
|---|---|
| `actions/checkout` | `v6` |
| `dtolnay/rust-toolchain` | `e97e2d8cc328f1b50210efc529dca0028893a2d9` |
| `Swatinem/rust-cache` | `779680da715d629ac1d338a641029a2f4372abb5` |
| `codecov/codecov-action` | `671740ac38dd9b0130fbe1cec585b89eea48d3de` |

Pins are kept up to date by Renovate (see `renovate.json`).
