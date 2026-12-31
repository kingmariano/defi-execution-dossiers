# EX-285 Mayfair Fund — guarded broadcast package (NO-GO)

**Verdict:** NO-GO · **Category:** no_go · **Confidence:** MEDIUM · **Pinned Arbitrum block:** 537908700 (2026-12-30T01:31:26Z)
**The code bug is live and fork-proven, but the asset is not acquirable and has no exit liquidity: realizable USD = $0.**

This package is an auditable/reproducible guarded reproduction for a NO-GO finding. Default mode is read-only dry-run. Do NOT broadcast unless you already privately own MAY and understand the NO-GO result; the script aborts if your EOA holds no MAY. Never put private keys or key-bearing RPC URLs in files.

## Target addresses (verified at block 537908700)
| Role | Arbitrum One (42161) |
|---|---|
| MAY ERC20 (immutable, 3,000,000 supply) | `0xF9DF075716B2D9B95616341DC6bC64c85e56645c` |
| Old Staking v1b (bug target, 53.281454 MAY) | `0x5f54638dade598b9c478ecab330c3e62861d00c1` |
| Staking v2 (161,522.3019 MAY, RPT=0) | `0x3ad426dc2f005b721359a94f8b8d71b8890b3068` |
| Staking v1c / v1a (MAY balance 0) | `0xf2a8208eab311193221294b8f3a33707affb90ac` / `0xe401c80962c521e751454fc1c9ff34014e0b8ffb` |
| Sole MAY/WETH UniV3 1% pool (liquidity=0) | `0xC4cB50b2Ad4bEbB59d7ebe3cbEA9a747725c613C` |

Explorer: `https://arbiscan.io/address/<addr>`; tx: `https://arbiscan.io/tx/<hash>`.

## Why NO-GO (decisive live blockers)
1. **Permissionless acquisition impossible:** MAY has no DEX pair with liquidity on Arbitrum — UniV3 MAY/WETH 1% pool `0xC4cB...613C` has `liquidity()=0`, MAY balance `584491` wei (5.8e-13 MAY) and WETH `3051` wei; no UniV2/Sushi/Camelot pairs at source/fee axes; Balancer Vault MAY balance = 0; Aave V3 Arbitrum reserve absent (DataProvider returns 0/0/0 and oracle reverts); no UniV4 MAY pool; MAY has no `l1Address()`/bridge mapping and is a native Arbitrum ERC20. Existing holders (`0xa9A22...` holds 13,761 MAY) and v2 staking (161,522 MAY, `rewardPerToken(0)=0`, `periodFinish=0`) cannot be accessed permissionlessly.
2. **No exit / USD realization:** the only observable mark is the zero-liquidity GeckoTerminal pool price `$0.0061771836/MAY`; 53.281454 MAY = **$0.329 gross** (< $5) and cannot be sold. Even the dossier's generous implied `$0.0275/MAY` gives only **$1.465 gross** < $5. Realizable value is $0.
3. **Bug is live:** old Staking v1b at block 537908700 still has `paused=false`, `rewardPerToken(0)=383213117309211775`, `depositedAmount(0)=319338.732489278137989856`, MAY balance `53281454420747907053` wei; fork test drains it to 1 wei and pays 53.281454420747907052 MAY to the fresh `stakeFor` address. Full drain requires 139.038702001830232792 MAY principal (recovered same tx sequence); any partial stake yields 0.383213117309211775 MAY per 1 MAY staked.
4. **Other Staking siblings have no MAY value:** v1a/v1c hold 0 MAY (v1c has 5 pools with positive RPT but no reward token balance => reward transfer fails); v2 holds 161,522 MAY but RPT=0/periodFinish=0 => no claim; reactivation requires owner action.

## Files
- `script/MayfairExecute.s.sol` — Foundry script `runExploit()` and recovery `runExit()`; deploys `MayfairFresh(owner)` helper, approves old Staking, calls `stake(0, amount, fresh, 0)`, then `fresh.exitAndReturn(...)`. Reads key from env; preflight codehash/paused/RPT/balance checks.
- `test/DryRun.t.sol` — local fork reproduction at pin 537908700 (funding via test-only holder prank): drains 53.281454420747907052 MAY, verifies pool liquidity 0/realizable $0, and negative control zero-stake/zero-earned.
- `run.sh`, `submit.sh` — default dry-run; broadcast requires `CONFIRM_BROADCAST=YES_EX285_ARB` and `PRIVATE_KEY` from env.
- `unsigned_tx.json` — unsigned call intents + helper creation bytecode.
- `foundry.toml`, `lib/forge-std/` (vendored, not in verdict.files).

## Exact commands
```bash
cd execution-campaign/reports/EX-285-mayfair-fund-stakefor-reward-theft/broadcast

# 1. DRY-RUN (no key, no broadcast): preflight + fork tests at block 537908700
RPC_URL=https://arbitrum-one.public.blastapi.io ./run.sh dry-run
# expected: "Preflight OK ... MAY_uniV3_liquidity=0 (NO-GO economics signal: no exit)", 2 tests PASS, no broadcast.

# 2. OPTIONAL audit-only simulation/broadcast (only if you already own MAY privately; NO-GO economically)
export RPC_URL=<arbitrum-one-or-private-rpc>
export PRIVATE_KEY=<funded EOA key from env only>
export MAY_STAKE=139038702001830232792      # omit to use max drain formula (needs >=139.038702 MAY)
CONFIRM_BROADCAST=YES_EX285_ARB ./submit.sh exploit
# expected: helper deployed, old staking MAY balance -> 1 wei, owner receives +53.281454420747907052 MAY minus any partial sizing; output notes realizable USD $0.
# If exploit stake succeeded but exit failed, recover with:
export FRESH_HELPER=<address printed by runExploit>
CONFIRM_BROADCAST=YES_EX285_ARB ./submit.sh exit
```
Broadcast wrapper `submit.sh` refuses to run without `CONFIRM_BROADCAST=YES_EX285_ARB`; `run.sh` simulates without `--broadcast` when called directly.

## Expected output (dry-run at pin)
`pool_before: 53281454420747907053`, `rpt: 383213117309211775`, `fresh_earned: 53281454420747907052`, `net_profit_wei: 53281454420747907052` (= 53.281454420747907052 MAY), `pool_after: 1`, `MAY_pool_liquidity: 0`, `realizable_usd: 0`. Gas measured: stake 283,158 + exit 206,439 + approve ~46k ≈ 535,597 gas; at 20.106M wei ≈ $0.022 at $1542 ETH; still not a viable acquisition/exit.

## Abort conditions / preflight
- Abort if chain id != 42161, old Staking codehash != `0x4eda7a99effefa862771ad2016c6a1f224db031462b2cf0ecb1f03d9ab16a6d3`, old Staking paused, MAY `rewardPerToken(0)==0`, old Staking MAY balance == 0 (already drained/fixed), or MAY UniV3 pool `liquidity()!=0` (liquidity changed -> re-evaluate NO-GO). Script `runExploit` aborts if owner MAY balance is 0 or stake amount > owner balance; it does not touch other pools/v2.
- If `MAY_STAKE` is omitted, script computes max stake = `floor(poolMAY*1e18/rewardPerToken(0))` = 139.038702001830232792 MAY; if owner has less, it caps at owner balance (partial extraction with 38.32% profit ratio; still NO exit).

## Private mempool / ordering
Arbitrum One has no public pending-tx mempool (centralized FIFO sequencer; no canonical Flashbots Protect/MEV Blocker Arbitrum relay confirmed). Use `RPC_URL`/`PRIVATE_RPC_URL` as your own/private Arbitrum RPC or direct sequencer `https://arb1-sequencer.arbitrum.io/rpc`; never rely on a public pending pool. If MAY ever gains a market, any EOA holding MAY can race the same `stakeFor` bug; the script's two-tx sequence (deploy/stake/exit) is guarded by helper `onlyOwner` and should be submitted via private RPC.

## Rollback / exit plan
- If approve/stake fails before tokens move, no state loss; retry.
- If `stake` lands but `exit` fails: old Staking credits the helper (`MayfairFresh`) with principal (`amount`) and pending reward; only `owner` can call `exitAndReturn`; run `./submit.sh exit` with `FRESH_HELPER` env; helper then returns all MAY to owner. No admin/owner action is needed.
- Old Staking MAY reserve is finite (`53.281454...`); once drained, no further reward exists. No funds remain locked in a protocol time lock (pool0 lock/withdrawDelay/vesting=0).
