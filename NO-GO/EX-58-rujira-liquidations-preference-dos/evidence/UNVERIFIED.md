# EX-58 UNVERIFIED blockers / caveats

1. **No live permissionless trigger / oracle move.** Enshrined THORChain oracle prices and interest
   accrual determine when `adjusted_ltv >= 1`; no public endpoint to simulate price/interest path;
   exact time to threshold at current rates UNVERIFIED and not controllable. Live 3 liquidatable
   accounts cannot be armed because `Account` CheckAccount requires adjusted_ltv < 0.9; 0/505
   accounts currently have preferences.
2. **Public THORChain gateway `/cosmos/tx/v1beta1/simulate` not available** (HTTP 501/400); preflight
   + plan is read-only dry-run; full tx decode validation passed via `/cosmos/tx/v1beta1/decode`
   (`tx_decode_validation.json`). Broadcast signing format verified against a real MsgExecuteContract
   tx signature at block 29200458 (our SignDoc construction verified signature=True).
3. **ETH<->THORChain exact native swap quote/min fee not retrieved**; inbound/network params captured
   at pin, but exact swap quote slippage/minimum remains UNVERIFIED. CEX fallback exact fees/min not
   verified in this pass.
4. **Fresh state source equivalence:** code_id 211 wasm SHA-256 matches dossier's commit 8a15301
   checksum and fresh cargo tests; independent compile of deployed wasm not re-run in this pass.
5. **No positive-net extraction proof is a mathematical/economic conclusion from deployed rules +
   live state**, not a failed PoC: fresh cargo tests confirm the DoS reverts liquidation (`ZeroDebtTokens`,
   `NotFound`), and negative control `invalid_preference_does_not_block_liquidation` passes. The
   blocker is absence of attacker profit and owner-only trigger, not absence of bug.
