# Changelog

## [3.5.0](https://github.com/FelipeFuhr/ffreis-workflows-rust/compare/v3.4.0...v3.5.0) (2026-12-30)


### Features

* **coverage:** publish lcov.info so rust-sonar.yml can stop rebuilding it ([#141](https://github.com/FelipeFuhr/ffreis-workflows-rust/issues/141)) ([27e75fa](https://github.com/FelipeFuhr/ffreis-workflows-rust/commit/27e75fabf6581bcd507f4c8d25024bf7a022c481))

## [3.4.0](https://github.com/FelipeFuhr/ffreis-workflows-rust/compare/v3.3.3...v3.4.0) (2026-12-28)


### Features

* **coverage:** expose timeout-minutes input ([#139](https://github.com/FelipeFuhr/ffreis-workflows-rust/issues/139)) ([0663a0f](https://github.com/FelipeFuhr/ffreis-workflows-rust/commit/0663a0f08d54267d0d8d395afe898bec6dc36bce))
* **mutation:** gate an in-diff run with its own scoped threshold ([#137](https://github.com/FelipeFuhr/ffreis-workflows-rust/issues/137)) ([df0fc89](https://github.com/FelipeFuhr/ffreis-workflows-rust/commit/df0fc894b4c94f24a9e5e2205b699bffff8a743f))
* **sonar:** expose timeout-minutes input ([#140](https://github.com/FelipeFuhr/ffreis-workflows-rust/issues/140)) ([53b217c](https://github.com/FelipeFuhr/ffreis-workflows-rust/commit/53b217c70f814bb4358c143a833ff8ef081773c1))


### Bug Fixes

* **ci:** gate the self-hosted RUSTUP_HOME redirect on runner.environment ([#135](https://github.com/FelipeFuhr/ffreis-workflows-rust/issues/135)) ([645cd3e](https://github.com/FelipeFuhr/ffreis-workflows-rust/commit/645cd3e4bf27e898a6568fc6a4a6f4dc27773a55))

## [3.3.3](https://github.com/FelipeFuhr/ffreis-workflows-rust/compare/v3.3.2...v3.3.3) (2026-11-05)


### Bug Fixes

* **sonar:** pass the self-hosted token through rust-sonar ([#133](https://github.com/FelipeFuhr/ffreis-workflows-rust/issues/133)) ([9c63c54](https://github.com/FelipeFuhr/ffreis-workflows-rust/commit/9c63c54a3e718040c0b0f192efd6e363cff9596f))

## [3.3.2](https://github.com/FelipeFuhr/ffreis-workflows-rust/compare/v3.3.1...v3.3.2) (2026-11-04)


### Bug Fixes

* **make:** move pin comments off the assignment line ([#128](https://github.com/FelipeFuhr/ffreis-workflows-rust/issues/128)) ([1b7002e](https://github.com/FelipeFuhr/ffreis-workflows-rust/commit/1b7002ed2f64a1975ab185d73db873e12fa4b32f))
* **mutation:** redirect TMPDIR off the pod's tmp volume, and make the cargo stubs reachable ([#132](https://github.com/FelipeFuhr/ffreis-workflows-rust/issues/132)) ([5cf8950](https://github.com/FelipeFuhr/ffreis-workflows-rust/commit/5cf8950546519491b07fdbd20eb455e7b1919d12))

## [3.3.1](https://github.com/FelipeFuhr/ffreis-workflows-rust/compare/v3.3.0...v3.3.1) (2026-10-15)


### Bug Fixes

* **mutation:** fail the aggregate when a shard report is missing ([#126](https://github.com/FelipeFuhr/ffreis-workflows-rust/issues/126)) ([f46f185](https://github.com/FelipeFuhr/ffreis-workflows-rust/commit/f46f185bdebf200e6b65df45ddfd5a22abe3e0c3))

## [3.3.0](https://github.com/FelipeFuhr/ffreis-workflows-rust/compare/v3.2.0...v3.3.0) (2026-10-11)


### Features

* **rust-ci:** split Rust CI jobs per package and reserve the agent's memory ([#124](https://github.com/FelipeFuhr/ffreis-workflows-rust/issues/124)) ([423103a](https://github.com/FelipeFuhr/ffreis-workflows-rust/commit/423103a7347880f86b2c8d7d7b63a9fc87696cb8))
* **sonar:** route through the shared local-fallback composite ([67f3124](https://github.com/FelipeFuhr/ffreis-workflows-rust/commit/67f3124a92061859bfbe142e36f261dd9875f8a6))


### Bug Fixes

* **sonar:** wire run_on_draft into the job gate ([7247f99](https://github.com/FelipeFuhr/ffreis-workflows-rust/commit/7247f9985858b89ff200980bc6dc9149ff73ce63))

## [3.2.0](https://github.com/FelipeFuhr/ffreis-workflows-rust/compare/v3.1.0...v3.2.0) (2026-10-01)


### Features

* **clock-lint:** non-blocking lint for direct wall-clock reads ([#118](https://github.com/FelipeFuhr/ffreis-workflows-rust/issues/118)) ([77e4b02](https://github.com/FelipeFuhr/ffreis-workflows-rust/commit/77e4b02271d7643977e203e54fc3091dc6ae876c))

## [3.1.0](https://github.com/FelipeFuhr/ffreis-workflows-rust/compare/v3.0.0...v3.1.0) (2026-09-30)


### Features

* **mutation:** bound a runaway mutant so the pod survives ([#114](https://github.com/FelipeFuhr/ffreis-workflows-rust/issues/114)) ([6b78dbd](https://github.com/FelipeFuhr/ffreis-workflows-rust/commit/6b78dbdbfa1fe4be0d9744e5e805cfc341783f56))


### Bug Fixes

* **mutation:** stop shards cold-building, and balance them ([#113](https://github.com/FelipeFuhr/ffreis-workflows-rust/issues/113)) ([ca8ac66](https://github.com/FelipeFuhr/ffreis-workflows-rust/commit/ca8ac661ca9f31515fd5e772b57dd2afb453ad4c))

## [3.0.0](https://github.com/FelipeFuhr/ffreis-workflows-rust/compare/v2.4.0...v3.0.0) (2026-09-30)


### ⚠ BREAKING CHANGES

* **rust-build:** callers that OMIT `os-list` go from four build legs to two, and the leg names change from `build (stable, self-hosted)` / `build (stable, local)` to `build (stable, self-hosted, local)`. Any repo listing the old names as required status checks must update them or its PRs will wait forever for a check that is no longer produced. Callers that pass `os-list` explicitly are unaffected.

### Features

* **rust-lock-sync:** add Cargo.lock staleness check workflow ([#110](https://github.com/FelipeFuhr/ffreis-workflows-rust/issues/110)) ([d2e2ca2](https://github.com/FelipeFuhr/ffreis-workflows-rust/commit/d2e2ca2cb06c6745cc286d7f3b2874cdf2a4569a))


### Bug Fixes

* **mutation:** fail the shard when the unmutated baseline failed ([#111](https://github.com/FelipeFuhr/ffreis-workflows-rust/issues/111)) ([b235bd0](https://github.com/FelipeFuhr/ffreis-workflows-rust/commit/b235bd06bd85965f22c47bc0ee19b360136d89c7))
* **mutation:** make --in-diff paths relative to working-directory ([#112](https://github.com/FelipeFuhr/ffreis-workflows-rust/issues/112)) ([38669e0](https://github.com/FelipeFuhr/ffreis-workflows-rust/commit/38669e0ecfe165dd428f1618e691b7c5b7c31f24))
* **rust-build:** nest the os-list default onto one fully-labelled leg ([#108](https://github.com/FelipeFuhr/ffreis-workflows-rust/issues/108)) ([302b587](https://github.com/FelipeFuhr/ffreis-workflows-rust/commit/302b587898cef60b8ca1e94dbc0968e0c7a3367a))

## [2.4.0](https://github.com/FelipeFuhr/ffreis-workflows-rust/compare/v2.3.0...v2.4.0) (2026-09-07)


### Features

* **ci:** expose timeout-minutes on rust-build and rust-docs ([#104](https://github.com/FelipeFuhr/ffreis-workflows-rust/issues/104)) ([100c5ea](https://github.com/FelipeFuhr/ffreis-workflows-rust/commit/100c5ea883c1dae5bd97f0df1ee74bb49eb0f65f))

## [2.3.0](https://github.com/FelipeFuhr/ffreis-workflows-rust/compare/v2.2.2...v2.3.0) (2026-08-31)


### Features

* **mutation:** expose fail-fast as a workflow_call input ([#103](https://github.com/FelipeFuhr/ffreis-workflows-rust/issues/103)) ([87bd3e7](https://github.com/FelipeFuhr/ffreis-workflows-rust/commit/87bd3e7845b239b9ef505c925a32f1a438926004))


### Bug Fixes

* **ci:** run validation for root Rust crates in rust-affected.yml ([#99](https://github.com/FelipeFuhr/ffreis-workflows-rust/issues/99)) ([c574690](https://github.com/FelipeFuhr/ffreis-workflows-rust/commit/c574690a2d222a7931f5b942dc18dc507dee389d))

## [2.2.2](https://github.com/FelipeFuhr/ffreis-workflows-rust/compare/v2.2.1...v2.2.2) (2026-08-29)


### Bug Fixes

* **coverage:** don't hard-fail push events when CODECOV_TOKEN is unset ([#98](https://github.com/FelipeFuhr/ffreis-workflows-rust/issues/98)) ([4161912](https://github.com/FelipeFuhr/ffreis-workflows-rust/commit/4161912c076fef554ce449b231f1ee4b95d4f77d))

## [2.2.1](https://github.com/FelipeFuhr/ffreis-workflows-rust/compare/v2.2.0...v2.2.1) (2026-08-23)


### Bug Fixes

* **mutation:** heavy runner default, sharded matrix, sub-90-min timeout ([#96](https://github.com/FelipeFuhr/ffreis-workflows-rust/issues/96)) ([37e2d13](https://github.com/FelipeFuhr/ffreis-workflows-rust/commit/37e2d13a25fff83c2bd8ae662ead5b6093ff3799))

## [2.2.0](https://github.com/FelipeFuhr/ffreis-workflows-rust/compare/v2.1.2...v2.2.0) (2026-08-21)


### Features

* **rust:** derive CARGO_BUILD_JOBS from the pod's real memory limit ([#94](https://github.com/FelipeFuhr/ffreis-workflows-rust/issues/94)) ([fd0c033](https://github.com/FelipeFuhr/ffreis-workflows-rust/commit/fd0c0331892aa6ecd421fdc7a59e0af42c98c777))

## [2.1.2](https://github.com/FelipeFuhr/ffreis-workflows-rust/compare/v2.1.1...v2.1.2) (2026-08-20)


### Bug Fixes

* **rust:** put RUSTUP_HOME on the volume that has room ([#92](https://github.com/FelipeFuhr/ffreis-workflows-rust/issues/92)) ([d47b46d](https://github.com/FelipeFuhr/ffreis-workflows-rust/commit/d47b46dd705729e7af1d8a563e819707e60a5164))

## [2.1.1](https://github.com/FelipeFuhr/ffreis-workflows-rust/compare/v2.1.0...v2.1.1) (2026-08-20)


### Bug Fixes

* **rust:** keep rustup's home off the image's overlay lower layer ([#90](https://github.com/FelipeFuhr/ffreis-workflows-rust/issues/90)) ([b3b0636](https://github.com/FelipeFuhr/ffreis-workflows-rust/commit/b3b063636f2aa7639b8c47dede6703821b05f2f2))

## [2.1.0](https://github.com/FelipeFuhr/ffreis-workflows-rust/compare/v2.0.2...v2.1.0) (2026-08-20)


### Features

* **rust:** cut CI build memory 20% via line-tables-only debuginfo ([#88](https://github.com/FelipeFuhr/ffreis-workflows-rust/issues/88)) ([b92f988](https://github.com/FelipeFuhr/ffreis-workflows-rust/commit/b92f9883d34e27c03a4d598001ec2a727cd40608))

## [2.0.2](https://github.com/FelipeFuhr/ffreis-workflows-rust/compare/v2.0.1...v2.0.2) (2026-08-20)


### Bug Fixes

* **mutation:** "nothing to mutate" is a pass, not a harness error ([#86](https://github.com/FelipeFuhr/ffreis-workflows-rust/issues/86)) ([3f80d49](https://github.com/FelipeFuhr/ffreis-workflows-rust/commit/3f80d49a4baa8939202e6d8a3549f73e9750149f))
* **rust:** force public repos to hosted runners; correct stale jobs default ([#85](https://github.com/FelipeFuhr/ffreis-workflows-rust/issues/85)) ([3ede1ea](https://github.com/FelipeFuhr/ffreis-workflows-rust/commit/3ede1eace6cee30c58ae91c6fee81c6028fdac93))

## [2.0.1](https://github.com/FelipeFuhr/ffreis-workflows-rust/compare/v2.0.0...v2.0.1) (2026-08-19)


### Bug Fixes

* **ci:** install cargo tools as prebuilt binaries, not from source ([#84](https://github.com/FelipeFuhr/ffreis-workflows-rust/issues/84)) ([dce60a7](https://github.com/FelipeFuhr/ffreis-workflows-rust/commit/dce60a7ead96367c8e90f6b66d68d6d0b82ec1e8))
* **ci:** route DevOps/Security jobs to ubuntu-latest ([#81](https://github.com/FelipeFuhr/ffreis-workflows-rust/issues/81)) ([9b94d9f](https://github.com/FelipeFuhr/ffreis-workflows-rust/commit/9b94d9f60991e0de06606a83a69edd827817931c))
* **mutation:** stop the gate passing vacuously, and make it finish ([#83](https://github.com/FelipeFuhr/ffreis-workflows-rust/issues/83)) ([9430ce4](https://github.com/FelipeFuhr/ffreis-workflows-rust/commit/9430ce4131a568e43243fa07907c12aaab1ca7ac))

## [2.0.0](https://github.com/FelipeFuhr/ffreis-workflows-rust/compare/v1.3.0...v2.0.0) (2026-08-11)


### ⚠ BREAKING CHANGES

* **runner:** callers that rely on the implicit ubuntu-latest default now land on [self-hosted, local] instead (except rust-container.yml, unchanged).

### Features

* **rust:** add integration-coverage workflow + mutation disk-safety guard ([#71](https://github.com/FelipeFuhr/ffreis-workflows-rust/issues/71)) ([a9176e8](https://github.com/FelipeFuhr/ffreis-workflows-rust/commit/a9176e8abdc63c60617fbfd67f780554287188b8))


### Bug Fixes

* **ci:** mirror missing id-token:write on 5 self-test/CI caller jobs ([#70](https://github.com/FelipeFuhr/ffreis-workflows-rust/issues/70)) ([d1453f4](https://github.com/FelipeFuhr/ffreis-workflows-rust/commit/d1453f48d844436e20e177f4b15f4c3fd102bea8))
* **ci:** pin own internal CI to ubuntu-latest — public repo can't use self-hosted ([#76](https://github.com/FelipeFuhr/ffreis-workflows-rust/issues/76)) ([b83d526](https://github.com/FelipeFuhr/ffreis-workflows-rust/commit/b83d5261fe42d74d991c5ee487d1f63f969016b9))
* **ci:** remove redundant standalone scorecards.yml ([#75](https://github.com/FelipeFuhr/ffreis-workflows-rust/issues/75)) ([52c02df](https://github.com/FelipeFuhr/ffreis-workflows-rust/commit/52c02dfa019b6e92eefe88df3d8545ad10d359c8))
* **examples:** unblock hello self-test (deny/audit/coverage/container) ([#77](https://github.com/FelipeFuhr/ffreis-workflows-rust/issues/77)) ([5bbc4dc](https://github.com/FelipeFuhr/ffreis-workflows-rust/commit/5bbc4dcbcd5b157dbc602a4ae18b90555f427040))
* **runner:** default the runner input to self-hosted, not ubuntu-latest ([#74](https://github.com/FelipeFuhr/ffreis-workflows-rust/issues/74)) ([58205ac](https://github.com/FelipeFuhr/ffreis-workflows-rust/commit/58205ac301580a0b8cd31ce74df61e16eba5b237))
* **sonar:** fix dead-code fallback that always used repo-owner org ([#78](https://github.com/FelipeFuhr/ffreis-workflows-rust/issues/78)) ([744f232](https://github.com/FelipeFuhr/ffreis-workflows-rust/commit/744f2327dfee02a7d1b7bf960613228432593b66))

## [1.3.0](https://github.com/FelipeFuhr/ffreis-workflows-rust/compare/v1.2.1...v1.3.0) (2026-08-07)


### Features

* add self-hosted runner input across remaining rust-*.yml workflows ([#61](https://github.com/FelipeFuhr/ffreis-workflows-rust/issues/61)) ([489ab8f](https://github.com/FelipeFuhr/ffreis-workflows-rust/commit/489ab8ff64368670d84daf3f0c92f8cf0c152ea8))
* **rust:** add integration-coverage workflow + mutation disk-safety guard ([#71](https://github.com/FelipeFuhr/ffreis-workflows-rust/issues/71)) ([a9176e8](https://github.com/FelipeFuhr/ffreis-workflows-rust/commit/a9176e8abdc63c60617fbfd67f780554287188b8))
* **rust:** build-wrapper + opt-in affected-only-on-push for constrained runners ([#60](https://github.com/FelipeFuhr/ffreis-workflows-rust/issues/60)) ([84f900e](https://github.com/FelipeFuhr/ffreis-workflows-rust/commit/84f900e5a218b370e335808984555ccfc8d751e0))
* **rust:** complete PRIVATE_DEPS_TOKEN coverage across cargo workflows ([#69](https://github.com/FelipeFuhr/ffreis-workflows-rust/issues/69)) ([231bccb](https://github.com/FelipeFuhr/ffreis-workflows-rust/commit/231bccb36090c10d03582460ac99dbadad281ae2))
* **semgrep:** replace Docker-container semgrep-action with native CLI ([#62](https://github.com/FelipeFuhr/ffreis-workflows-rust/issues/62)) ([4765527](https://github.com/FelipeFuhr/ffreis-workflows-rust/commit/47655272bbc8162af0cf92f2eb2d105120d36ee3))


### Bug Fixes

* **ci:** mirror missing id-token:write on 5 self-test/CI caller jobs ([#70](https://github.com/FelipeFuhr/ffreis-workflows-rust/issues/70)) ([d1453f4](https://github.com/FelipeFuhr/ffreis-workflows-rust/commit/d1453f48d844436e20e177f4b15f4c3fd102bea8))
* **rust:** cap CARGO_BUILD_JOBS and auto-detect --locked ([#64](https://github.com/FelipeFuhr/ffreis-workflows-rust/issues/64)) ([9545e1a](https://github.com/FelipeFuhr/ffreis-workflows-rust/commit/9545e1a2c1e7ba88096bae1c5808ac0fab2eb6f1))
* **rust:** extend PRIVATE_DEPS_TOKEN auth to remaining cargo workflows ([#63](https://github.com/FelipeFuhr/ffreis-workflows-rust/issues/63)) ([b3fee9b](https://github.com/FelipeFuhr/ffreis-workflows-rust/commit/b3fee9bbf0f9b9d6927658bf851955bf797d3bea))
* **rust:** force git-fetch-with-cli for private cargo deps ([#56](https://github.com/FelipeFuhr/ffreis-workflows-rust/issues/56)) ([c23893e](https://github.com/FelipeFuhr/ffreis-workflows-rust/commit/c23893e5610332226c71b2ec52e6658372c38c1c))
* **rust:** support optional private-deps-token for private cargo git deps ([#54](https://github.com/FelipeFuhr/ffreis-workflows-rust/issues/54)) ([f294fd2](https://github.com/FelipeFuhr/ffreis-workflows-rust/commit/f294fd2e793093c2e68e65cd57bbc3167fd37388))
* **rust:** support PRIVATE_DEPS_TOKEN in rust-build.yml ([#57](https://github.com/FelipeFuhr/ffreis-workflows-rust/issues/57)) ([3e2fcf5](https://github.com/FelipeFuhr/ffreis-workflows-rust/commit/3e2fcf57bb07bae6346db12d59579aa06af0250a))

## [1.2.1](https://github.com/FelipeFuhr/ffreis-workflows-rust/compare/v1.2.0...v1.2.1) (2026-06-26)


### Bug Fixes

* **ci:** pin ffreis-workflows-general to v1.7.0 ([#52](https://github.com/FelipeFuhr/ffreis-workflows-rust/issues/52)) ([856a88e](https://github.com/FelipeFuhr/ffreis-workflows-rust/commit/856a88e6467835aeff011f2868059193e0107b74))

## [1.2.0](https://github.com/FelipeFuhr/ffreis-workflows-rust/compare/v1.1.0...v1.2.0) (2026-06-15)


### Features

* opt-in sccache, nextest, and affected-crate detection ([#33](https://github.com/FelipeFuhr/ffreis-workflows-rust/issues/33)) ([7d1a437](https://github.com/FelipeFuhr/ffreis-workflows-rust/commit/7d1a437aa234bc743864aa655d93190e35b48d09))


### Bug Fixes

* **grype:** bump workflows-general SHA to prevent self-scan CVEs ([#37](https://github.com/FelipeFuhr/ffreis-workflows-rust/issues/37)) ([d783976](https://github.com/FelipeFuhr/ffreis-workflows-rust/commit/d783976ad20b5b358e656540dff7e642a179e661))
* resolve SonarQube issues ([#40](https://github.com/FelipeFuhr/ffreis-workflows-rust/issues/40)) ([aa543c5](https://github.com/FelipeFuhr/ffreis-workflows-rust/commit/aa543c5223c43d3dd55ef26cb7e337bcfe53fd1a))

## [1.1.0](https://github.com/FelipeFuhr/ffreis-workflows-rust/compare/v1.0.0...v1.1.0) (2026-05-24)


### Features

* add rust-proptest reusable workflow + wire into self-test ([#20](https://github.com/FelipeFuhr/ffreis-workflows-rust/issues/20)) ([20b3c82](https://github.com/FelipeFuhr/ffreis-workflows-rust/commit/20b3c826c18c32b5e64573a0dcef656e679d8d62))
* migrate to platform standards ([#16](https://github.com/FelipeFuhr/ffreis-workflows-rust/issues/16)) ([0a0d885](https://github.com/FelipeFuhr/ffreis-workflows-rust/commit/0a0d885285ab8cff96c67bce86f7e7970f3bc224))

## 1.0.0 (2026-05-06)


### Features

* add first sonar scan ([d272eca](https://github.com/FelipeFuhr/ffreis-workflows-rust/commit/d272ecaf70d6cc813fec769f80d8110c3131eff5))
* add first sonar scan ([e5542ed](https://github.com/FelipeFuhr/ffreis-workflows-rust/commit/e5542ede5551102af6bec1c1e13097642daa46b9))
* ci improvements ([98d9ec8](https://github.com/FelipeFuhr/ffreis-workflows-rust/commit/98d9ec8dacc14662578832c7419ff49e224fa4f3))
* **deps:** migrate to ffreis-platform-standards ([#14](https://github.com/FelipeFuhr/ffreis-workflows-rust/issues/14)) ([15ef3bd](https://github.com/FelipeFuhr/ffreis-workflows-rust/commit/15ef3bd1da1425098a3b018279aa7e2939d5422f))
* improve ci ([2aff57a](https://github.com/FelipeFuhr/ffreis-workflows-rust/commit/2aff57aaf06b0e9d0855073c3759e52664999b44))
* improvements based on usage ([31af9db](https://github.com/FelipeFuhr/ffreis-workflows-rust/commit/31af9dbc9492200d9c552ae80b998652b04bdada))
* improvements based on usage ([32af969](https://github.com/FelipeFuhr/ffreis-workflows-rust/commit/32af969de0d9df15042b6f19b29a9ab0d4e1d49b))
* more workflows ([bbce2ca](https://github.com/FelipeFuhr/ffreis-workflows-rust/commit/bbce2ca67ac304523f2a2b10f5d14ee98ed72b25))
* more workflows ([20be8d5](https://github.com/FelipeFuhr/ffreis-workflows-rust/commit/20be8d55a6d3add600cd0aabef6cf3bcd2da51ff))
* rust workflows ([8506783](https://github.com/FelipeFuhr/ffreis-workflows-rust/commit/8506783ac01483648db2cd1ff2622be7fa77926a))
* setup repo ([39cf709](https://github.com/FelipeFuhr/ffreis-workflows-rust/commit/39cf709ea34339d490f567ec730ada4f842a4bb5))


### Bug Fixes

* actionlint + grype gating ([623b540](https://github.com/FelipeFuhr/ffreis-workflows-rust/commit/623b54040ffba0ed0e15d003ecb99a61ae59a6a0))
* address PR review comments on dependabot and concurrency groups ([2d66a7a](https://github.com/FelipeFuhr/ffreis-workflows-rust/commit/2d66a7a1026662d008f1cb7f112c1f09e0cac760))
* address PR review feedback ([33a9d12](https://github.com/FelipeFuhr/ffreis-workflows-rust/commit/33a9d126ccb22d5843046b728bec9ffeaeeed7e5))
* address review feedback on dependabot, concurrency groups ([c60e3a4](https://github.com/FelipeFuhr/ffreis-workflows-rust/commit/c60e3a4175d60bfa1d6de1718a91fc95036d96a0))
* address six code review issues from initial scaffolding PR ([43c5969](https://github.com/FelipeFuhr/ffreis-workflows-rust/commit/43c59696eda74362a0e4e98b268552a5ef72c26a))
* ci ([f762609](https://github.com/FelipeFuhr/ffreis-workflows-rust/commit/f762609c3cd6d1317867a7504445385910d6f16a))
* ci ([27f20b2](https://github.com/FelipeFuhr/ffreis-workflows-rust/commit/27f20b2217ce940ecfdd2bc9a4ff475e0f43ae0f))
* ci ([aee4b39](https://github.com/FelipeFuhr/ffreis-workflows-rust/commit/aee4b398833ae09ec8e32221cd8c8e5bda1bb8c7))
* ci ([8620739](https://github.com/FelipeFuhr/ffreis-workflows-rust/commit/8620739241c2d3e79b2cec564d9db59790bac1f9))
* ci ([d734e05](https://github.com/FelipeFuhr/ffreis-workflows-rust/commit/d734e050a2e838dffc19c31d13882c3744b6c298))
* ci ([#12](https://github.com/FelipeFuhr/ffreis-workflows-rust/issues/12)) ([98d5d13](https://github.com/FelipeFuhr/ffreis-workflows-rust/commit/98d5d139853a40c6ae4175ead25a5b09e4130104))
* dependabot dedup, concurrency group correctness ([5b5e8eb](https://github.com/FelipeFuhr/ffreis-workflows-rust/commit/5b5e8ebb8127c6afe570ac2ace9d3d18037a1853))
* fix ci ([91e5aea](https://github.com/FelipeFuhr/ffreis-workflows-rust/commit/91e5aea780aaafd1793415451448f748ebe08905))
* fix ci ([de4c187](https://github.com/FelipeFuhr/ffreis-workflows-rust/commit/de4c18749a0d64dc50de0245ea2c56eb4f63058d))
* merge with main ([4b7b053](https://github.com/FelipeFuhr/ffreis-workflows-rust/commit/4b7b05396140001b5dbad45b80d5848bc033b297))
* remove duplicate dependabot/Renovate overlap and fix concurrency groups ([a38b297](https://github.com/FelipeFuhr/ffreis-workflows-rust/commit/a38b297790a4120e8b15bbd2ae0328da96373f34))
