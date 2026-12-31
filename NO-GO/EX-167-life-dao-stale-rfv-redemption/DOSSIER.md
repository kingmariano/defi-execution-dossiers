# EXTRACTABLE (no EX ID yet) — Life DAO old LifeRedistribution stale RFV drains residual USDC.e

- **Protocol:** Life DAO (Reserve Currency, Avalanche; DefiLlama slug `life-dao`)
- **Chain:** Avalanche C-Chain (chain ID 43114)
- **Pinned block:** 103,874,586
- **Contract:** `LifeRedistribution` (old) `0x921E40DbFdA4B3C7339f6F7D197e2C021160eC8b`
- **Secondary affected contract:** `Life` token `0x5684a087C739A2e845F4AaAaBf4FBd261edc2bE8` (input token), `USDC.e` `0xA7D7079b0FEaD91F3e65f86E8915Cb59c1a4C664` (output token)
- **Attacker:** any unprivileged EOA / contract; no roles, no signatures, no owner cooperation
- **Confidence:** HIGH (deterministic fork PoC against deployed code)

## Summary

The verified `LifeRedistribution` contract at `0x921E...` exposes a permissionless `swap(uint256 _amount)` that pays USDC.e for LF at an owner-set static risk-free value `RFV = 558` (RFV has two decimals, i.e. contract pays `_amount * 558 / 100000`, equal to **$5.58 per LF** where LF has 9 decimals and USDC.e has 6). The LF market on Avalanche prices LF at roughly $0.0000013 (MIM/LF TraderJoe pool) — the stored RFV was never updated from 2021/2022 price levels. Any actor can buy a tiny amount of LF from the live TraderJoe MIM/LF pool and redeem it in `LifeRedistribution` for the remaining USDC.e balance.

At the pinned block the contract held **195,145 USDC.e base units = 0.195145 USDC**. The PoC atomically buys 34,972,401 LF base units (0.034972401 LF) for 2,871,635,267,887,521 wei MIM (0.002871635 MIM), approves `LifeRedistribution`, and calls `swap(34972401)`, receiving the entire 195,145 USDC.e balance. No admin/owner/trusted role is involved; `RFV` is 558 and `swap` is public.

A second, much larger newer deployment family found during the mandatory lineage sweep (`NLF` `0x9D000eA13463cC21a59775FBA4C92d7e02e2a0a6` and `LifeRedistribution` V2 `0xC432EEc308E35382C580Dd930a5d629f3Da12552`) holds **694,063.706358 USDC.e**, but it is **not unprivileged-extractable**: its `swap` requires the new `nLF` token, whose 132,898.1 supply is distributed across 4,386 addresses (4,381 EOAs and 5 contracts), with no DEX pair/liquidity found and owner-only mint (`NLF.mint` onlyOwner, owner `0xf643...`, pendingOwner 0). The only material contract holder of nLF is the redistribution contract itself (8,514.03 nLF, owner-only `transfer`); the remainder is in EOAs/smart-wallet proxies. Therefore the V2 USDC is not reachable by an unprivileged actor and is recorded here only as the reason the `0x921e` residual finding is distinct from the larger locked pool.

## Bug and root cause

`LifeRedistribution.swap` (verified source, Solidity 0.8.0; `Life redistribution.sol`) computes:

```solidity
value = _amount.mul(RFV).div(100000);
require(value <= IERC20(USDC).balanceOf(address(this)));
IERC20(USDC).transfer(msg.sender, value);
```

`RFV` is a static owner-set variable (`558` at pin; set once by `setRfv`, owner `0xf643...`). There is no oracle, freshness check, or cap tied to the live LF market price. The contract still holds residual redemption reserves (0.195145 USDC.e) after the project went dead. Because LF is freely buyable on TraderJoe's MIM/LF pool for ~$0.0000013/LF, redeeming at the stale $5.58 rate is an unprivileged positive-net extraction of the protocol's residual USDC.e.

Root cause: stale stored redemption rate (STB-03/stale stored-vs-live rate) combined with residual live redemption contract holding protocol funds (STB-10); no code-level access bypass is needed because `swap` is intentionally permissionless.

## Preconditions / state at pinned block 103,874,586

Verified on Avalanche archive RPC (`drpc.org`, key held in env) and public RPC; two sources agree:

| Item | Value at 103,874,586 |
|---|---:|
| `RFV()` | 558 |
| `LifeRedistribution` USDC.e balance | 195,145 base units = 0.195145 USDC |
| `LifeRedistribution` LF balance | 670,729,756,522,482 base units = 670,729.756522482 LF |
| LF total supply | 911,239,115,530,334 base units = 911,239.115530334 LF |
| TraderJoe JLP MIM/LF `getReserves` | MIM 59,154,789,061,850,475,393 (59.154789 MIM); LF 722,623,268,153 (722.623268153 LF) |
| LF token `vault()` | Treasury `0x1E63a2eB2827db56d3CB1e1FF17ef1040B2d3D3f` (owner `0xf643...`) |
| LifeRedistribution owner | `0xf64355CCb38874DBDAAe3d604D306A8bA2c8388a` (EOA) |
| JLP1 `totalSupply` | 3,883,211,191,961,562 |
| `LifeRedistribution` selector `0x94b918de` = `swap(uint256)` | public, no caller restriction |

The old `LifeRedistribution` also accepts LF only via `transferFrom(msg.sender, ...)`; the attacker approves the contract and calls `swap` in a separate call.

## Exploit path (PoC)

Foundry fork test: `research/campaigns/remaining-defi-categories/waves/wave_24/work/life-dao/fuzz/test/LifeDaoExploit.t.sol`
Test: `test_exploit_staleRfv_drainsUsdc()`; PoC output: `work/life-dao/evidence/poc_test.log`.

1. Pin fork at Avalanche block 103,874,586 with `AVAX_RPC_URL` pointing to archive RPC.
2. Read `USDC.balanceOf(LifeRedistribution)` = 195,145 and `RFV()` = 558.
3. Compute LF needed for full drain: `lfMax = floor(195145 * 100000 / 558)` adjusted so `floor(lfMax * 558 / 100000) == 195145` → **34,972,401 LF base units (0.034972401 LF)**.
4. Compute min MIM in via UniV2 formula with 0.3% fee on pool `0xd7cDC2e47aB29a6b651704e39374bb9857F02e02`:
   `mimIn = ceil(rMim * lfMax * 1000 / ((rLf - lfMax) * 997))` = **2,871,635,267,887,521 wei MIM (0.002871635 MIM)**.
5. Transfer `mimIn` MIM to the pair, call `pair.swap(0, lfMax, attacker, "")` → attacker receives 34,972,401 LF units.
6. `LF.approve(LifeRedistribution, lfMax)`, call `LifeRedistribution.swap(lfMax)` → contract transfers 195,145 USDC.e base units (0.195145 USDC) to attacker.
7. Contract USDC.e balance becomes 0; attacker net token delta: **+195,145 USDC.e**, **−2,871,635,267,887,521 wei MIM**, and 0 LF left.

Fork test result (PASS):

```
[PASS] test_exploit_staleRfv_drainsUsdc() (gas: 1090617)
  USDC in LifeRedistribution before: 195145
  RFV: 558
  JLP1 MIM reserve: 59154789061850475393
  JLP1 LF reserve: 722623268153
  USDC drained from redistribution: 195145
  LF spent: 34972401
  MIM spent (wei): 2871635267887521
  USDC received by attacker: 195145
  Attack gas used: 281331
  Base fee: 20000000000
  Gas cost (wei AVAX): 5626620000000000
```

## State delta and economics

At pin (baseFee 20 gwei; AVAX from DefiLlama at discovery 5.8026 USD; MIM 0.01559 USD; USDC 1 USD):

- Gross USDC received: **0.195145 USD**
- MIM cost: 0.002871635 MIM × 0.01559 = **0.00004478 USD**
- Gross profit: **0.195100 USD**
- In-tx gas: 281,331 × 20 gwei = 0.00562662 AVAX = **0.03265 USD** (at $5.8026/AVAX)
- Net in-tx profit: **≈ 0.16245 USD**

The full Foundry test consumed 1,090,617 gas including the helper contract deployment and test setup; even charging that whole amount to the attacker gives 1,090,617 × 20 gwei = 0.02181234 AVAX ≈ **0.1266 USD**, leaving **≈ 0.0684 USD net positive** (and an EOA can execute the same sequence with router/approval transactions or a helper deployment far below 1.2M gas). Profit remains positive for AVAX up to roughly $8–$13 depending on gas path; AVAX was ~$5.80 at the pin. Net positive after gas and slippage (0.3% pool fee included in quote).

No flash loan needed; capital lockup is 0.00287 MIM (< $0.0001) and 0.035 LF for the duration of the transaction.

## Risks / caveats

- Value is small: the old contract's residual USDC.e is only 0.195145, so the net is ~$0.16 (dust). This is a live, deterministic extraction path, not a large-value exploit.
- The owner EOA (`0xf64355...`) can `setRfv(0)` or call `transfer(address,uint256,address)` to sweep the residual USDC at any time; the path exists while the contract is untouched.
- JLP1 pool liquidity is thin (59.15 MIM / 722.62 LF); the needed 0.035 LF is negligible and does not move the pool materially.
- No admin/governance/insider action is needed; only the public `swap` and the external TraderJoe pool.
- The larger 694k USDC in V2 `0xC432...` is not part of this extraction; it is gated by `nLF` ownership and distribution (see above).

## Reproduction

```bash
cd research/campaigns/remaining-defi-categories/waves/wave_24/work/life-dao/fuzz
set -a; . [local-workspace]/.env; set +a
export AVAX_RPC_URL="https://lb.drpc.org/ogrpc?network=avalanche&dkey=$DRPC_API_KEY"
forge test --match-test test_exploit_staleRfv_drainsUsdc -vv
```

The test pins block 103,874,586, asserts `USDC.balanceOf(redistribution) == 195145`, drains it, and asserts the attacker receives exactly 195,145 USDC.e base units and the contract ends at 0. No broadcast or key was used; fork is read-only.

## Skill lenses applied

- **nemesis-auditor (iterative Feynman↔State):** Feynman questioned why `LifeRedistribution.swap` trusts `RFV` without any market/oracle or freshness cap; State mapping coupled `RFV` (static) ↔ `USDC` reserve ↔ `LF` market pools. Cross-feed exposed that a permissionless input token can be sourced externally at 8e-5 MIM/LF while redemption is fixed at $5.58/LF, so the residual USDC is directly drainable; further lineage sweep then exposed the 2025 nLF/LifeRedistribution V2 family.
- **state-inconsistency-auditor:** mapped coupled pairs: `RFV` ↔ `USDC.balanceOf(this)` ↔ `LF.balanceOf(msg.sender)`/allowance; `LifeRedistribution` LF inventory vs USDC reserve; treasury `totalReserves` (4.44M from tLF) vs actual MIM/WAVAX; staking `contractBalance` vs `MEMOries.circulatingSupply`; `nLF` total supply vs distributed balances/UCSD reserve. Confirmed no missing update in swap (transferFrom then transfer) and that state is consistent enough for extraction; flags stale coupled rate `RFV` vs live pool price as the broken invariant.
- **feynman-auditor (final review):** checked that `swap` has no hidden owner/allowlist/KYC gate (decompiled/verified source: only msg.sender balance/allowance/`amount > 0`, USDC balance), that `RFV` is read at execution and not stale within tx, that rounding floor does not block the exact 195,145 drain, and that the route uses a live pair. Eliminated larger-V2 extraction hypothesis (nLF held by 4,386 EOAs/proxies, no DEX liquidity, owner-only mint) as non-realizable for an unprivileged actor.
