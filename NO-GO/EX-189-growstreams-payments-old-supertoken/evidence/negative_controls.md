# EX-189 negative controls and live-state checks (Vara finalized block 38793810)

All simulations executed read-only via `gear_calculateReplyForHandle` against deployed Wasm at finalized block `38793810` hash `0x600b748726dadd9e61254ad9c3de9457fcfba724ff55e60ed84a8f39b1d0d8cc`; no extrinsic signed or broadcast.

- **CreateStream from fresh zero-balance attacker A** (`A=0xaa..aa`, `B=0xbb..bb`, token wVARA `0xf5e9...`, flow_rate `1e15` planck/s = 1000 VARA/s, initial_deposit `3.6e18`): returns stream id `4` (`0400000000000000`) while `TotalStreams=3`. Confirms permissionless, no token deposit pulled.
- **Control: initial_deposit = rate*3600 - 1**: panics `Initial deposit must cover minimum buffer` (`UserspacePanic`), proving the only reachable guard is the minimum-buffer check.
- **UpdateFlow(A,B,1e15,true) from controller old StreamCore `0xfbd6...`**: returns `Ok` (`00`).
- **Control: same UpdateFlow from unprivileged A**: returns error `Unauthorized` (`01 30 556e617574686f72697a6564`).
- **UnwrapNative(75 VARA) from inflated admin `0x8681...`**: returns `Ok` (`00`); live admin gVARA balance is 130,364.936 > total_supply 75 VARA.
- **Control: UnwrapNative(76 VARA)**: fails `NativeTransferFailed` (`01 50 4e61746976655472616e736665724661696c6564`); only 75 VARA is spendable (76 free minus 1 frozen ED).
- **Control: UnwrapNative(75 VARA) from zero-balance fresh A**: fails `InsufficientBalance` (`01 4c 496e73756666696369656e7442616c616e6365`).
- **Sibling control 0x4b67** (same old code, non-native wrapper): `UnwrapNative(30 VARA)` returns error `NotNativeWrapper` (`01 40 4e6f744e617469766557726170706572`); total_supply=0 so the 30 VARA spendable is not redeemable through unwrap.
- **IsPaused** returns `00`; IsFlowController(old StreamCore)=`01`; GetSuperToken(wVARA) on old StreamCore returns `0x71de...`; GetSuperToken on newer V3 StreamCore returns `0x0431...` (not the vulnerable token).
- **GetAccountState admin**: static balance 848.648 gVARA, net flow rate +8,000,000,000 planck/s (+0.008 VARA/s), updated_at 1781959596; `BalanceOf` live 130,364.936 gVARA vs total_supply 75 (unbacked inflation), dossier read 129,868.232 (difference +496.704 VARA from elapsed dynamic accrual).
