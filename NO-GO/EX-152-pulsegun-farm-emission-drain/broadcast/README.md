# EX-152 PulseGun Farm — broadcast package (PulseChain 369) — **NO-GO / no_go**

> Do not broadcast. Default mode is read-only preflight + fork verification. Broadcast requires
> `CONFIRM_BROADCAST=YES` **and** `CONFIRM_NO_GO_OVERRIDE=YES` plus interactive confirmation.
> Keys and RPC URLs come from environment variables only; nothing secret is stored here.

## Facts

- Target MasterChef: `0x1b9DD75c79Ef7308bC9aD449A9171fC5406403D8` (runtime codehash `0x420c5249…2d45`, 13,411 B)
- Reward token GunToken: `0xa39e7837B0c283e7ce07cfA7ca3DeEe58fbcbCd8` (codehash `0x0128dba7…ec3f`, 10,017 B)
- Pool 6 staking token PEPE: `0x4d3AeA379b7689E0Cb722826C909Fab39E54123d`
- Official Gun/WPLS pair: `0x9f498D94947ff4cF93F01c7f86C2f35f04683E6F`
- PulseX PEPE/WPLS pair: `0x36Aa4EDFde9B604c50dc138657646AEd8e0628Bc`
- WPLS: `0xA1077a294dDE1B09bB078844df40758a5D0f9a27`
- GunRouter02: `0xa79803f3168d0e34284bC127152F0e28d48270F2`
- Fresh pin checked: PulseChain block **28391397** hash `0x6fdbb815c7af8142ada5cef88a3b197782a5c2798aa799659d27b5c0b0747b82` (2026-12-24T19:56:25Z); dossier pin 28382608 reproduced (`live_state.json`).
- Explorer: https://scan.pulsechain.com/address/0x1b9DD75c79Ef7308bC9aD449A9171fC5406403D8 , https://scan.pulsechain.com/address/0x9f498D94947ff4cF93F01c7f86C2f35f04683E6F

## Economics (why NO-GO)

- Fresh on-chain local dust exploit works (fork test PASS): 1e6 wei WPLS → 1,298,580 wei PEPE stake → 37,639,999,999,998,583,230,400,000,053 wei Gun on next block → 1,746.46 WPLS out via GunRouter after 5% sell-tax marketing auto-sale.
- Liquidity-cap-optimized stake is only **2,933,642 wei WPLS** → **2,078.226926 WPLS gross** (≈ **$0.01068**); after ~976,520 gas at fresh base fee → **1,505.298078 WPLS ≈ $0.00774** local net. Official pair holds only 3,277.419 WPLS (≈ **$0.01685**); all Gun exit liquidity ≈ **$0.01864**.
- Cross-chain ETH treasury: PulseChain bridge in fee 0% (verified live), return fee 0.30% (verified live), min 0.018 ETH (~$27.69 docs); local profit below min and 0.3% fee on 0.018 ETH ($0.083) + Ethereum gas (~$0.024) makes all-in net ≈ **−$0.099**. Even if already funded with PLS, net is $0.0077 << $5 floor. **Expected realizable net now: $0.**

## Files

| File | Purpose |
|---|---|
| `src/PulseGunFarmAttack.s.sol` | Two-phase Foundry script: `PHASE=deposit` wraps dust WPLS, buys dust PEPE, approves and stakes in pool 6; `PHASE=withdraw` (later block) withdraws and swaps Gun→WPLS via GunRouter. Reads `PRIVATE_KEY`, `WPLS_IN`, `PHASE` from env only. Codehash guards. |
| `test/PulseGunForkVerification.t.sol` | Fork tests at block 28391397: live state asserts, dust exploit, stake sweep optimum, same-block zero-reward negative control, PulseX pair flash-swap test, lender balance checks, `pullTokens` negative control. |
| `run.sh` | Default `--dry-run` read-only preflight + fork tests; `--broadcast` guarded two-phase broadcast (requires env confirmations and 1+ block wait). |
| `submit.sh` | Private-mempool/submission wrapper; refuses unless explicit confirmations. No private relay exists on PulseChain; uses trusted direct RPC/validator endpoint. |
| `unsigned_tx.json` | Unsigned example calldata for all 8 phase-1/phase-2 steps (placeholder EOA `0x...a11c`), not signed, do not broadcast. |
| `lib/forge-std/` | Vendored test framework (not listed in `verdict.json.files`). |

## Commands

```bash
# 1) Read-only preflight + fork verification (no key needed, no broadcast)
cd execution-campaign/reports/EX-152-pulsegun-farm-emission-drain/broadcast
RPC_URL=https://rpc.pulsechain.com ./run.sh --dry-run
# expected: all 7 fork tests PASS; prints DRY-RUN COMPLETE ... NO-GO

# 2) Broadcast only if you deliberately override NO-GO (not recommended)
export RPC_URL="<your PulseChain RPC URL>"
export PRIVATE_KEY="0x..."                 # env only; never commit or pass in argv
export WPLS_IN=2933642                     # wei WPLS dust (optional; default 2933642)
export CONFIRM_BROADCAST=YES
export CONFIRM_NO_GO_OVERRIDE=YES
./run.sh --broadcast
# or: ./submit.sh   (same confirmations + interactive prompt)
```

Environment names: `RPC_URL` (or `PULSECHAIN_RPC_URL`), `PRIVATE_KEY`, `WPLS_IN`,
`CONFIRM_BROADCAST`, `CONFIRM_NO_GO_OVERRIDE`, `PIN_BLOCK` (optional, default 28391397),
`MAX_BASE_FEE_WEI` (optional preflight abort threshold, default 2000000000000000).

## Preflight checks and abort conditions (`run.sh` / script)

- chain id == 369; head block readable; base fee ≤ `MAX_BASE_FEE_WEI` (default 2e15 wei/gas ~break-even 2.13e15).
- MasterChef codehash == `0x420c5249…2d45`; GunToken codehash == `0x0128dba7…ec3f`.
- `GunPerBlock() == 1e42`; `poolInfo(6).allocPoint == 10000`.
- Phase 1 requires attacker PLS balance ≥ `WPLS_IN`; computes PEPE out from live reserves; aborts zero.
- Phase 2 requires `userInfo(6, attacker).amount > 0`; waits for ≥1 new block after phase 1; aborts if no block.
- Abort on any codehash/chain/alloc/gas mismatch, or if copying/gas makes expected net ≤0.

## Expected output

- `--dry-run`: 7/7 tests PASS, `DRY-RUN COMPLETE. EX-152 is NO-GO ...`.
- If broadcast (not recommended): phase 1 ~431k gas (fork), phase 2 ~499k gas (fork); attacker WPLS output ~2,078 WPLS max gross; singleton stake is withdrawn from pool 6 and Gun sold; 5% tax auto-sold to marketing EOA `0x861d...`. If phase 2 fails/aborts, stake remains withdrawable via `PHASE=withdraw` (retry with same `PRIVATE_KEY`), no funds stuck in a helper contract.

## Private mempool / front-running

No documented Flashbots Protect / MEV Blocker / bloXroute / Merkle / Titan relay exists for PulseChain (chain 369). Use a trusted direct RPC/validator endpoint in `RPC_URL`. The deposit tx is public-facing; a copycat could deposit a larger dust stake before the next block and dilute the emission. Mitigation: dust stake, low value (<$0.02 total), abort if unexpected stake appears; no private orderflow guarantee exists. Copying is not atomic across blocks.

## Rollback / exit plan

Phase 1 succeeds → stake (dust PEPE) sits in MasterChef pool 6. If phase 2 is not profitable or fails, call `MasterChef.withdraw(6, staked)` in any later block (script `PHASE=withdraw` does withdraw+swap; to withdraw only, call `withdraw(6, amount)` directly). No token approval to an untrusted contract; router is the verified GunRouter02. Leftover WPLS can be unwrapped to PLS with `WPLS.withdraw(amount)`. If phase 1 tx reverts, no state change; only gas lost.
