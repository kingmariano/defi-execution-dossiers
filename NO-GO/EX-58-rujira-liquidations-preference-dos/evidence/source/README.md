# Source equivalence (read-only copy from /tmp/opencode/rj8a @ 8a153011272f8b401926426e3b48b6e432eb1f9b)

- Code ID 211 wasm SHA-256 at THORChain height 29200458: aeeee4ce87c3ff1f28cafc8106037f461076a8043024757db59a41cd80611d14
- Matches `artifacts/checksums.txt` at commit 8a15301 for rujira_ghost_credit.wasm (v1.0.5) per wave_12 evidence/source_checksums.txt.
- Audit PoC tests live in `liquidation.rs` patch; fresh `cargo test` logs are in `../cargo_poc_tests.log` and `../cargo_negative_control.log`.
- Key code: contract.rs ExecuteMsg::Account/DoAccount (owner-only SetPreferenceMsgs), DoLiquidate synchronous error handling, reply() skipping only submessage errors.
