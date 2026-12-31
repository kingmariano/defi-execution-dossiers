# EX-412 — RoyalBet / SuperBet WPOL LiquidityVault — Polygon

**Verdict:** NO-GO · **Category:** no_go
**Confidence:** HIGH · **State checked at:** 2026-12-30T04:52:40Z / Polygon block 99933883
**Dossier:** `extractables/executable_now/EX-412-royalbet-liquidity-vault-donation.md` · **Broadcast package:** `broadcast/`

## 0. TL;DR

The WPOL `LiquidityVault` proxy at `0x4A4E...` still has `totalShares() == 0` with `1.011536248873001299 WPOL` stranded in it, and the deployed code's zero-supply branch lets the first depositor capture that balance: deposit `0.001 WPOL` (`1e15` wei) → mint `999,999,999,999,000` shares → withdraw `1.012536248871988762 WPOL`, netting `1.011536248871988762 WPOL`.

At the fresh pin the bug is live and fork-proven (2/2 tests pass), but the gross value is only **~$0.0544** (QuickSwap V2 sale of the payout: `54,424` micro-USDC), net on Polygon **~$0.0483** after ~405k gas at 275 gwei ($0.0060), far below the **$5** GO threshold. It is **one-shot** (residual `1,012,537` wei locked to 1,000 dead shares; second depositor nets −1 wei) and cannot be economically repatriated to an ETH treasury (Relay minimum 0.2185 USDC, Across minimum 0.500147 USDC; both exceed the $0.054 gross). **NO-GO.**

## 1. Dossier re-derivation against live state

- **Target:** Polygon PoS (chain id 137), proxy `0x4A4E4a65C9FF4cC7c6aAB6B0754731648615F6B5`; EIP-1967 implementation slot at fresh pin = `0xdfc7877E6fF217EbE05dE1dc11c7b08557004aa4`, matching the dossier.
- **Code:** proxy runtime code 163 bytes / codehash `0xd1ecc9f75aa849cf05f7e30fee1a4679d7ad6928795d87be788ccc2d9cdbf340`; implementation runtime **9,151 bytes**, codehash **`0xc106e86d558befa7a07ed786908f3a7445049f5b3f49019fb542500454de9b6b`** — identical to the dossier-pinned codehash. Verified source in dossier (`LiquidityVault.sol`, solc 0.8.24) shows:
  - `convertToShares`: `if (supply == 0) return assets;` — ignores pre-existing `asset.balanceOf(this)`.
  - `deposit`: on first deposit only `DEAD_SHARES = 1000` wei are subtracted from minted shares and added to `totalShares`; attacker receives `assets - 1000` shares.
  - `totalAssets() = asset.balanceOf(this) + deployedValue()` includes the pre-existing `D = 1.011536248873001299 WPOL`.
  - `withdraw` pays `floor(shares * totalAssets() / totalShares)`.
- **Fresh live state (pin block 99933883, hash `0x548abd0c6ad19b1130114721031f3270d4731354ac2f20e8bdbee73af710cc0f`, 2026-12-30T04:52:40Z):**
  - `asset()` = WPOL `0x0d500B1d8E8eF31E21C99d1Db9A6444d3ADf1270`
  - `totalShares()` = **0**; `totalAssets()` = **1,011,536,248,873,001,299** wei; `available()` = same; `deployed()` = 0; `market()` = `0x0`; `paused()` = **false**; `DEAD_SHARES()` = 1000; `owner()` = `0x30A47BF09600Cf3632bc94ef647968791d054EcF`.
  - WPOL `balanceOf(vault)` = **1,011,536,248,873,001,299** wei; vault native POL = 0.
  - State is **unchanged** from dossier pin 99911101 (+22,782 blocks): totalShares still 0, same donation, same codehash, unpaused.
- **Reconciliation:** dossier said `1.011536248873001299 WPOL` at block 99911101 and estimated net `+$0.04869`; live at block 99933883 says the same balance/code but live gas is 275 gwei (not dossier 280 gwei) and live QuickSwap output for the payout is `54,424` micro-USDC = **$0.05441** gross sale (dossier gross mid-price $0.05459); net on Polygon **$0.04835** (EOA sequence) / **$0.04975** (ideal bundled single context). The difference is price/gas source, not state.
- **Path still reachable:** yes, unprivileged single-block `deposit`+`withdraw`, no role/allowlist/oracle/victim. Only owner pause/upgrade (`owner` single EOA) is an admin risk, and `paused()` is false at pin.

## 2. Cross-chain funding and repatriation (ETH treasury)

- **ETH → Polygon:** Live **Relay** quote (`evidence/bridge_quotes.json`): `0.0001 ETH` ($0.15719) → `2.301509799469632777 POL` ($0.126285), total impact **−19.66%** ($0.030905), time estimate ~1s. 2.30 POL is enough for the ~0.11 POL 5-tx gas + 0.001 POL wrap. Fallbacks: Polygon PoS canonical bridge (native POL; slower/withdraw challenge), Stargate/LayerZero, CEX withdrawal (KYC/min withdrawal). Polygon POL is the native gas token, acquired by same route or a DEX swap.
- **Polygon → ETH:** Profit must be swapped: QuickSwap V2 WPOL/USDP pair `0x6D9e...` gives `54,424` micro-USDC for the full payout. Repatriation: **Relay rejects 0.054424 USDC** — "amount must be greater than 0.2185 USDC (~$0.22)" (also rejects 0.1 USDC); **Across** min deposit `500,147` micro-USDC (0.500147 USDC), 0.1 USDC returns `AMOUNT_TOO_LOW`, and a 1 USDC quote charges `0.2024 USDC` (~20.2%). Both minimums exceed the entire gross output, so **net repatriated value to ETH treasury is negative (≤ $0)**; holding on Polygon yields ~$0.048 net, still far below $5. Fallback CEX withdrawal minimums/fees also exceed gross.
- **All-in from ETH treasury:** 0.0001 ETH ($0.157) → 2.3015 POL; after 0.1114 POL gas and 0.001 POL wrap, plus 0.0544 USDC exit, residual value ≈ $0.172 on Polygon vs $0.157 input (~+$0.015) **only if left on Polygon**; any bridge back to ETH (min >$0.22) destroys it.

## 3. Private mempool / front-running

- Polygon PoS has a public mempool; there is no Flashbots Protect/MEV Blocker endpoint on Polygon. Use **bloXroute Polygon Protect** private RPC (credential via env only; never in files) or an own Bor node/direct validator RPC. Even at $0.05, a copycat observing the `deposit` tx can front-run with its own tiny deposit to capture the donation; private submission is required to avoid theft. `Exploit.s.sol` uses a single Foundry broadcast script (5 sequential txs on-chain; not atomic). Worst-case loss if front-run after step 2 is gas (~$0.004–0.006) plus nothing material.

## 4. Flashloan feasibility

1. **Atomic flashloan of required asset (WPOL):** Technically feasible but **unnecessary**. Live providers at pin:
   - **Aave V3 Polygon Pool** `0x794a61358D6845594F94dc1DB02A252b5b4814aD` (code 2,400 bytes), `FLASHLOAN_PREMIUM_TOTAL()` = **5 bps**; WPOL aToken `0x6d80113e533a2C0fe82EaBD35f1875DcEA89Ea97` holds **28,355,340.129825666610368171 WPOL** (~$1.53M). Borrow 0.001 WPOL → fee 0.0000005 WPOL ($2.7e-8), repay 0.0010005 WPOL from payout 1.012536 WPOL.
   - **Balancer V2 Vault** `0xBA12222222228d8Ba445958a75a0704d566BF2C8` holds **877,719.693153031444022705 WPOL**; flash-loan fee `0` (fee collector `0xce886865...`, `getFlashLoanFeePercentage()` = 0).
   - **Uniswap V3 WPOL/USDC 0.05% pool** `0xB6e57ed85c4c9dbfEF2a68711e9d6f36c56e0FcB` holds **1,633,595.501510199776091826 WPOL** (flash fee 5 bps); 0.3% pool `0x2DB8...` holds 124,738.95 WPOL; 0.01% pool `0x504E...` 6,319.01 WPOL; 1% pool `0xc9F9...` 29,303.85 WPOL.
   - **QuickSwap V2 WPOL/USDC pair** `0x6D9e...` reserves **9,674.916456963483053929 WPOL** / 521.655404 USDC (flash swap fee 0.3%).
   - **Morpho Blue** `0xBBBBBbbBBb9cC5e90e3b3Af64bdAF62C37EEFFCb` has **0 bytes code on Polygon** — not available. Morpho not on chain; no Euler WPOL flash market verified.
   - Repayment math for 0.001 WPOL from Balancer (0 fee): withdraw payout 1.012536 WPOL → repay 0.001 WPOL → profit 1.011536 WPOL, before callback/contract gas. A flash receiver contract deploy/callback costs more than the $0.05 gross, and the capital is dust, so **not used**.
2. **Acquisition-only flashloan:** Attacker only needs `A = 0.001 WPOL` ($0.000054) which is obtained by wrapping 0.001 POL already held for gas (`WPOL.deposit{value: 0.001 ether}`). Borrowing it adds contract deployment/callback gas greater than the entire profit. Not needed.
3. **LP/receipt/PT token flashloan:** No such token exists for this vault; shares are internal accounting (`sharesOf` mapping) with `totalShares = 0` before the attack. **Not applicable.**
4. **Flashloan + collateralized loop:** No lending/leverage path uses vault shares; after one deposit the zero-supply branch is gone (`totalShares = 1000` dead shares; residual 1,012,537 wei locked). Loop impossible (see §5 negative control).
5. **Cross-chain / non-atomic substitute:** Attack is atomic within one block; non-atomic cross-chain funding is unnecessary and uneconomic (Relay ETH→POL $0.157 minimum; profit ~$0.05).

**Final determination:** flashloan **unnecessary (capital is dust, $0.000054)**; providers exist but any flash contract overhead makes net negative. `flashloan_feasible=false`, `flashloan_fee_usd=0` (not used).

## 5. Minimum capital and loopability

- **On-chain minimum:** deposit principal `0.001 WPOL` = **$0.000054** + gas. Fork snapshot gas for wrap+approve+deposit+withdraw+unwrap = **310,731** gas; EOA 5-tx sequence adds intrinsic/calldata gas, estimated **405,000** gas at live `eth_gasPrice` **275 gwei** (base fee 250 gwei) = `0.111375 POL` = **$0.006012** at POL $0.0539807. Total on-chain min capital ≈ **$0.00607** (well under $500). All-in from ETH treasury with Relay min 0.0001 ETH ($0.157) is **$0.157**, still <$500 but not profitable after repatriation.
- **Fork proof:** `evidence/fork_test.log` (fork of block 99933883 via public RPC) — `testFreshExploit` PASS: shares `999999999999000`, payout `1012536248871988762` wei, profit `1011536248871988762` wei, vault residual `1012537` wei, residual `totalShares=1000`.
- **Negative control:** `testSecondDepositNegativeControl` PASS: after capture, a second attacker depositing `1e12` wei gets back `999,999,999,999` wei (net **−1 wei**); the residual 1,012,537 wei is locked to 1,000 dead shares. One-shot, **not loopable**; `loopable=false`, `loops=0`, cumulative profit is fixed at one capture.

## 6. Maximum profit and siblings

- **Optimized size:** Since `convertToShares` returns `assets` when supply is 0, profit is essentially independent of `A` above `DEAD_SHARES`: gross captured = `D - ceil-ish rounding` ≈ **1.011536248871988762 WPOL** (for A=1e15; at smaller A rounding changes dust only). Exit cap: QuickSwap pair has 9,674.9 WPOL/521.7 USDC depth; 1.0125 WPOL sale moves price negligibly, output **54,424 µUSDC = $0.05441**. Net after EOA-sequence gas = **$0.04835** (ideal single-context $0.04975). **Max extractable at current state ≈ $0.0497 gross-of-bridge-net; realizable to ETH treasury $0.**
- **Sibling table:**

| Target | Chain | Address | Live balance / TVL | Est. extractable | Status / evidence |
|---|---|---|---|---|---|
| WPOL LiquidityVault (primary) | Polygon | `0x4A4E4a65C9FF4cC7c6aAB6B0754731648615F6B5` | 1.011536248873001299 WPOL (~$0.0544) | $0.0544 gross / $0.0483 net | LIVE, fork-proven 2/2; this report |
| USDC LiquidityVault proxy | Polygon | `0x48c03dea44E9c9fc8D25cD9defa107E4747fEf91` | totalShares 0, totalAssets **0**, 0 USDC | $0 | LIVE fresh; impl `0x0f3990...`; nothing to capture |
| POL MatchExchange (uses vault as treasury) | Polygon | `0xccdf36acaaa8c868b4b6e198207bad2ee0aa6600` | 59.194422541701766144 WPOL (~$3.19) | $0 unprivileged | Fresh read; `settle(8)`/`redeem` pay eligible holders, operator-gated `fill`, owner-only `emergencyVoid`/upgrade |
| MatchArena stale match id 8 | Polygon | `0xdCBAa77a989Acb93e9420b0e386Fc97A4e6B90Ae` | 200 POL (~$10.80) | $0 unprivileged | `cancelUnaccepted(8)` refunds player1 only; fresh native balance 200e18 |
| RoyalBet deployer family | Base | 8 contracts (lineage snapshot) | no target codehash, no token balances | $0 | Fresh codehash check matches dossier; no LiquidityVault `0xc106e86d`; `evidence/siblings_base_bsc_fresh.json` |
| RoyalBet deployer family | BSC | 8 contracts (lineage snapshot) | no target codehash, no token balances | $0 | Fresh codehash check; no target vault codehash; `evidence/siblings_base_bsc_fresh.json` |

- **Overlap/duplicate check:** `pocs/INDEX.csv` has no other RoyalBet/vault target; same first-depositor class appears in EX-07/EX-12/EX-29/EX-52/EX-74/EX-110/EX-277 but those are distinct contracts/chains. No existing EX-01..EX-223 report mentions RoyalBet/`0x4A4E...`/`LiquidityVault` (grep empty). **No duplicate GO.**
- **Caps:** protocol-owned vault balance ($0.054), one-shot zero-supply branch, and ETH bridge minimums (>gross) cap total to dust.

## 7. Timing, locks and maturity

- **Gate:** none — public `deposit`/`withdraw` permissionless now; can execute atomically in one block/same tx (script batches 5 sequential txs; helper contract could make atomic). Best execution is immediately at T0 while `totalShares==0` and not paused. No oracle/epoch/victim.
- **Locks >24h:** none (`maturity_days=0`); only risk is owner pause/upgrade or another attacker taking the one-shot donation.
- **Calendar:** T0 (now) preflight `totalShares==0` → wrap+deposit+withdraw+unwrap same block/sequential txs → swap WPOL→USDC (~$0.054) → no viable bridge to ETH (Relay/Across minimums exceed amount); leave on Polygon or abandon. No maturity date.

## 8. Risk assessment

| Risk | Likelihood | Impact | Mitigation | Residual |
|---|---|---|---|---|
| Smart contract: `deposit`/`withdraw` reverts or hidden guard | L | M | Fresh fork test at block 99933883 passes; preflight checks asset/shares/paused/deployed/market/balance; exact calldata in `unsigned_txs.json` | Low; codehash verified |
| Market: WPOL price / QuickSwap slippage | L | L | 1 WPOL vs 9,674 WPOL/521 USDC reserves; live `getAmountsOut` = 54,424 µUSDC; gross $0.054 | negligible price impact, still <$5 |
| Execution: gas spike / RPC failure | M | M | Gas ~405k at 275 gwei = $0.006; set maxFee 400 gwei; retry withdraw if step 4 fails; worst-case gas $0.011 at 500k/400 gwei | Profit can go negative only with >~2,800 gwei gas |
| MEV/front-run: copycat deposits first and captures donation | M | H (relative to $0.05) | Use bloXroute Polygon Protect/private RPC; low absolute value reduces incentive; abandon if shares≠0 | Private relay trust; copycat still possible if public |
| Bridge: ETH→POL funding / POL→ETH repatriation fails or minimums | H | H | Relay live quote 0.0001 ETH→2.3015 POL; do not bridge back (min 0.2185 USDC / 0.50 USDC > gross) | Repatriation uneconomic; $0 ETH value |
| Regulatory/legal: none specific; dust sweep of own protocol funds | L | L | Protocol-owned unclaimed dust; no KYC/sanctions interaction on-chain | Negligible but unauthorized-taking grey area |
| Counterparty/admin: owner single EOA can pause/upgrade/withdraw | M | H | `paused()==false` at pin; execute promptly/privately; codehash immutable until upgrade | Admin can front-run pause/upgrade |
| Token behavior: WPOL standard WETH-like wrap/unwrap; no fee-on-transfer | L | L | Fresh `deposit`/`withdraw`/`balanceOf` verified in fork; WPOL is canonical Polygon wrapped POL | None observed |

- **Worst-case loss:** if broadcast from an ETH-funded EOA and front-run/failed after wrap/approve/deposit, loss is gas ~0.11 POL ($0.006) + 0.001 POL wrap ($0.000054) = **~$0.006**; if including ETH→POL Relay minimum 0.0001 ETH ($0.157), all-in loss up to **~$0.157** (plus inability to repatriate residual POL profitably). No borrow/locked collateral.

## 9. Execution package

- `broadcast/Exploit.s.sol` — Foundry script with `vm.startBroadcast(pk)`, preflight checks (chain id 137, asset WPOL, `totalShares==0`, unpaused, `deployed==0`, `market==0`, vault balance exact `1011536248873001299`), wraps `DEPOSIT_WEI` (default 1e15), approves vault, deposits, withdraws, unwraps; reads `PRIVATE_KEY`/`DEPOSIT_WEI` from env.
- `broadcast/foundry.toml` — solc 0.8.24, src `script`.
- `broadcast/run.sh` — dry-run default (`forge script ...` without `--broadcast`); requires `CONFIRM_BROADCAST=YES` for `--broadcast`; uses `POLYGON_RPC` env name only.
- `broadcast/submit.sh` — raw 5-tx `cast send` sequence with preflight state checks; prints plan only unless `CONFIRM_BROADCAST=YES`; uses `PRIVATE_KEY`/`POLYGON_RPC` (or `POLYGON_PRIVATE_RPC`) env only.
- `broadcast/unsigned_txs.json` — unsigned EOA tx JSON for all 5 steps (chain id 137, to, value, calldata, gas limit, maxFee/priority), exact shares/payout.
- `broadcast/README.md` — commands, env names, addresses, expected output, abort conditions, explorer links, private-mempool route, rollback/exit plan.
- **Exact commands:** see `broadcast/README.md` (dry-run `./run.sh`; broadcast `CONFIRM_BROADCAST=YES ./submit.sh`; no keys in files).
- **Preflight/abort:** listed in README and enforced in script/submit; expected output payout `1012536248871988762` wei WPOL, residual `1012537` wei.
- **Simulation evidence:** `evidence/fork_test.log` (2/2 PASS at block 99933883), `evidence/ExploitFresh.t.sol`.
- **Rollback/exit:** if deposit lands and withdraw fails, call `withdraw(shares)` again; if copycat deposits first, abort (gas-only loss). After unwrap, exit via QuickSwap V2 WPOL→USDC (live 54,424 µUSDC); do not bridge (minimum > gross).

## 10. Verdict and reasoning

**NO-GO — category `no_go`.**

Decisive verified blockers:
1. **Profit < $5:** Gross capture is `1.011536248871988762 WPOL`; live QuickSwap V2 sale of the full `1.012536248871988762 WPOL` payout returns only **54,424 micro-USDC = $0.05441** (POL mid-price $0.05398; gross mid $0.05460). After on-chain gas (~405k gas × 275 gwei = 0.111375 POL = **$0.00601**) net on Polygon is **$0.04835** (ideal single-context max $0.04975). This is ~100× below the $5 GO floor.
2. **No viable ETH-treasury repatriation:** Relay Polygon→Ethereum minimum is **0.2185 USDC** (rejects 0.054424 and 0.1 USDC); Across minimum deposit is **0.500147 USDC** and charges ~20% even on 1 USDC. Net to ETH treasury is negative/zero.
3. **One-shot, not loopable/time-accruing:** after the first deposit `totalShares=1000` dead shares and residual `1,012,537` wei is locked; a second depositor loses 1 wei (negative control). No repeatable stream.
4. **Flashloan unnecessary:** capital is $0.000054 dust; providers are feasible (Balancer 0 fee, Aave 5 bps) but flash contract overhead exceeds profit.

What would flip the verdict: a materially larger WPOL (or other valuable token) donation to this still-zero-share vault; or a gas token price collapse making gross exceed $5; or discovery of a second independent path draining the 59.19 WPOL `POL MatchExchange` / 200 POL `MatchArena` that is unprivileged (not found; those paths are holder/operator/owner gated). None exists at the pin.

**Residual caveats for parent:** gas/L1 fee not applicable on Polygon PoS (no separate L1 data fee); live private relay credentials are env-only and not tested with funded key; no broadcast/sign/transfer performed.

## 11. Evidence index

- `evidence/polygon_fresh_state.json` — fresh pinned block header/hash/timestamp, proxy/impl code and codehash, storage slots, all vault view calls, WPOL/USDC vault balances, POL MatchExchange/MatchArena balances, QuickSwap/Uniswap pools.
- `evidence/calculations.json` — exact share/payout/profit math, gas scenarios, QuickSwap `getAmountsOut` outputs, live POL price, Aave/Balancer/UniV3/QuickSwap flash-loan provider balances/fees, Morpho code size 0.
- `evidence/bridge_quotes.json` — live Relay ETH→POL and Polygon→ETH USDC quotes (minimums/rejections), Across quotes (min deposit/fees).
- `evidence/fork_test.log` + `evidence/ExploitFresh.t.sol` — Foundry fork test at block 99933883 (exploit PASS, second-deposit negative control PASS, 310,731 gas snapshot).
- `evidence/siblings_base_bsc_fresh.json` — fresh codehash check of Base/BSC deployer family (no target vault codehash).
- **UNVERIFIED:** none blocking; bloXroute private RPC credential not used; no live funded broadcast (by rule).
