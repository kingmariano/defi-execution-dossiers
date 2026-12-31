# EX-247 Kana/Xyra stale Permit2 swap facet — broadcast package (NO-GO; guarded)

**Verdict: NO-GO (`no_go`).** The stale facet selector `0xf5d29362` -> facet
`0x3bddfe817B98c35c26376DCB1c1E3517B9E955cf` is still mapped on KanaDiamond
`0xA1BB807fF6701f4e1b404Eb35Da55d8E9f3fb25c` at fresh Polygon block **99,928,318**
(`2026-12-30T02:33:33Z`, hash `0xf994dc03...`) and the facet still lacks the allowlist.
The historical exploit at block 99,378,015 already drained 129 transfers from 114 victims
(~$181) — confirmed by fresh fork replay. **At the fresh pin, live extractable value is $0:**
- All 1,548 unique direct `(token, owner)` approvals to the diamond were scanned: 1,547 now have
  either zero balance or zero allowance. No approvals occurred after the exploit block.
- The sole pair with both balance and allowance is owner `0x3f80A4947a59406501D0e4216b9D1539DBE38fAd`
  with `89,000 BLCK` and `100,000 BLCK` allowance to the diamond. **BLCK.transferFrom reverts**
  because the token requires `stor10[from] == 1`; live `stor10[owner] = 0` (verified eth_call and
  fork; `addAllow` is restricted to `0x1f490e99657cd08a058c6bb6cd81dd38f59e0e7a`).
- Even if that token gate were bypassed, the only pool (QuickSwap BLCK/WMATIC
  `0xe4b60c0dec60dcd8f8444fb4c292ed100c5d0116`) holds only `18.406545694475351850 WMATIC` and
  `0.000000509562305883 BLCK`; quoting 89,000 BLCK returns `18.406545694369649 WMATIC`
  (~$0.998 at POL $0.05424) gross < `$5`.
**Do not broadcast as a profit play.** Guarded package included for auditability.

## Addresses (Polygon, chain id 137)
- Diamond: `0xA1BB807fF6701f4e1b404Eb35Da55d8E9f3fb25c` (4,152 bytes, keccak
  `0xb0510167de9b607168264487e958c60421b51dda4187ddbebec1e235c5a9b040`)
- Stale facet: `0x3bddfe817B98c35c26376DCB1c1E3517B9E955cf` (7,808 bytes, keccak
  `0xb0efb7108b87f6f3eafdff420c8290da599be1b2bb2de4c2a94385bea3a5ffbe`), selector `0xf5d29362`
- Owner (single EOA, unchanged): `0x01E6c37a730be3557CFF6079f59c6Fcf9274b3ba`
- Remaining candidate: owner `0x3f80A4947a59406501D0e4216b9D1539DBE38fAd`, token BLCK
  `0xb986A63dBB567E2DBB97436ae917cEaB4C50407c`, QuickSwap pair
  `0xe4B60C0DeC60dcD8F8444fb4C292Ed100c5D0116`
- Permit2: `0x000000000022D473030F116dDEE9F6B43aC78BA3`
- Explorer: https://polygonscan.com/address/0xA1BB807fF6701f4e1b404Eb35Da55d8E9f3fb25c

## Files
- `script/XyraDrainDemo.s.sol` — preflight (chain id, code sizes, facet mapping, owner),
  reads BLCK balance/allowance and `stor10[owner]`, dry-run default. Broadcast branch requires
  `CONFIRM_BROADCAST=YES_I_UNDERSTAND_EX247_NO_GO` and `PRIVATE_KEY`, signs the Permit2 permit,
  builds calldata, **and aborts unless `stor10[owner]==1`, balance/allowance sufficient, and
  diamond WPOL dust >=1** (so it aborts at the current state).
- `prefix_f5d29362.hex` — 772-byte static head of the historical calldata; script patches receiver
  (`0x284`) and 65-byte Permit2 signature (`0x1c4`) and appends a one-element SwapData array.
- `foundry.toml` — solc 0.8.20, via_ir, fs read permission for `prefix_f5d29362.hex`.
- `run.sh` — preflight cast reads; dry-run default; broadcast requires explicit confirm.
- `submit.sh` — refuses unless `CONFIRM_BROADCAST`, `PRIVATE_KEY`, and `RPC_URL` are set.
- `tx_unsigned.json` — unsigned illustrative template (selector + manifest; not signed/broadcast).

## Exact commands
```bash
cd execution-campaign/reports/EX-247-xyra-labs-aggregator-permit2-batch-swap-arbitrary-call/broadcast
export RPC_URL="https://polygon-bor-rpc.publicnode.com"  # or trusted/private RPC; env name only
bash run.sh                                              # DRY-RUN preflight + simulation; sends nothing
# Never broadcast in current state: script guard aborts and the BLCK path reverts on-chain.
# Only if state changes after re-verification:
# export PRIVATE_KEY="<from your own env>"
# CONFIRM_BROADCAST=YES_I_UNDERSTAND_EX247_NO_GO bash submit.sh
```
Env names only: `RPC_URL`, `PRIVATE_KEY`, `CONFIRM_BROADCAST`.

## Expected dry-run output
`Preflight OK: chain=137 diamond=... code=4152 facet=... code=7808`,
`Remaining candidate: owner=0x3f80... BLCK balance=89000000000000000000000 allowance=100000000000000000000000 wei stor10[owner]=0x...0`,
and console logs showing `stor10[owner] = 0` and `EX-247 NO-GO...`; no tx sent.
Fork proof: `../evidence/fork_xyra_fresh_99928318.log` (3 tests PASS: quote/state, diamond call
reverts, direct transferFrom from diamond reverts); historical replay:
`../evidence/fork_historical_replay_99378014.log` (PASS).

## Abort conditions
- chain id != 137; diamond code size != 4,152; facet size != 7,808;
  `facetAddress(0xf5d29362) != 0x3bddfe817B98c35c26376DCB1c1E3517B9E955cf`;
  owner != `0x01E6c37a730be3557CFF6079f59c6Fcf9274b3ba`; BLCK `stor10[owner] != 1`
  (current state -> broadcast always aborts); insufficient balance/allowance/dust;
  missing/wrong `CONFIRM_BROADCAST`; missing `PRIVATE_KEY` for broadcast; RPC/decode failure.

## Private mempool / ordering
Polygon PoS has a public pending-transaction mempool and **no Flashbots Protect deployment**
(Ethereum mainnet only). If one ever executes this permissionless call on Polygon, use a
trusted/private submission route: your own node or a provider private-tx/relay endpoint such as
bloXroute Protect for Polygon (availability/credentials NOT verified here) or a direct aggregator
RPC; otherwise public broadcast is front-runnable: any searcher can see selector `0xf5d29362` +
`transferFrom` calldata and replace/copy it to send victim tokens to themselves. The transaction
is atomic (single diamond call); split/batch if needed. Copycat risk is high for any live
allowance, which is why the remaining state is not economically usable anyway.

## Rollback / exit plan
The diamond call is atomic; if it reverts, the Permit2 nonce is not consumed and no state changes.
If a future state passed the guard, tokens land at the broadcaster EOA; script approves QuickSwap
router `0xa5E0829CaCEd8fFDD4De3c43696c57F7D7A678ff` and swaps 89,000 BLCK -> WMATIC. Unwrap WMATIC
(`0xd0e30db0`/`withdraw`) to POL if desired; bridge/repatriate via Across Polygon WETH->Ethereum
(quote 0.005 WETH fee ~0.00001048 WETH, 6s) after swapping POL/WMATIC to WETH, but gas+bridge
fees exceed the ~$1 gross. No approval/position to unwind if the call reverts.
