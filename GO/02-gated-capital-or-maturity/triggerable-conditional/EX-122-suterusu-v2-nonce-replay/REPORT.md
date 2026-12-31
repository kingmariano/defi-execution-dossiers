# EX-122 — Suterusu (Suter Shield V2) — BNB Smart Chain (BSC, chain id 56)

**Verdict:** GO · **Category:** triggerable_conditional
**Confidence:** HIGH · **State checked at:** 2026-12-24T19:59:04Z / BSC block **141276721** (hash `0x8c60868e16f1239a883741f1aaa34f79684695f0554f5ccb88fb31bc9aeb88fb`, ts `1798142344`; ETH DAI_V2 check at Ethereum block **26702593**)
**Dossier:** `extractables/conditional/EX-122-suterusu-v2-nonce-replay.md` · **Broadcast package:** `broadcast/`

## 0. TL;DR

Suterusu V2 pools still execute the same valid ZK transfer proof twice in the same epoch because `transfer()` calls `validateNonce(u)` (which pushes the nonce) **before** `rollOver(yHash)` (which deletes `bank.nonceSet` on a new epoch); a second identical `transfer` in the same epoch passes and doubles the receiver pending balance. After the next epoch rollover, `burnTo` pays `1.98×T×unit` out of custody for a deposit of only `T×unit`. The deployed proxies and implementations are unchanged at fresh BSC block **141276721** (`impl 0x934cc570…` for BNB_V2, `0x48366522…` for ERC-20 pools; hashes match commit `e31141d` and ETH `0x696b…`/`0xe515…`). A fresh anvil fork of BSC block 141276721 replayed the complete attack on BNB_V2: pool 0.04 BNB → 0, attacker net **+0.028203772 BNB at 1 gwei** (delta +0.068725537 BNB after the 0.04 deposit; matches fork log).

Live economics at the fresh pin (BNB/USD $457.4398): four pools are economically viable (BNB_V2, BUSD_V2, CAKE_V2, SUTER_V2). Gross token/token-value profit after live Pancake V2 swaps and measured gas is **+0.05670057 BNB ($25.94)**; after deBridge ETH→BNB funding and BNB→ETH repatriation (quotes 0.025 ETH → 0.083411 BNB, 0.140112 BNB → 0.041347 ETH) and ~$0.09 mainnet/swap gas, **expected net now = $24.94**, max = **$24.94**. Min capital = **$38.34** (0.025 ETH bridge + Ethereum gas), within the $500 budget. The only gate is two automatic epoch boundaries (~22 s measured at ~0.478 s/block), so the category is `triggerable_conditional` (conditional dossier, permissionless waiting trigger, one-shot per pool). Flashloan is impossible (not merely unnecessary): the exploit spans two epoch boundaries (min 47 blocks / ~22 s), so no atomic flashloan can repay; principal is also dust (~$27.56 across the four pools).

## 1. Dossier re-derivation against live state

- **Chain / pin:** BSC chain id 56; fresh pin block **141276721** (`0x8c6086…`, timestamp 1798142344 = 2026-12-24T19:59:04Z); ETH comparison pin 26702593 (`0xc89fc0…`). Block headers and all raw calls are in `evidence/live_state_bsc_eth.json`; epoch boundary blocks in `evidence/epoch_schedule.json`.
- **Deployed code:** All BSC V2 pools are TransparentUpgradeableProxy contracts with implementation slot `0x360894a1…bbc` = `0x934cc5704165711296207b5afc87933ae0685a4c` (BNB_V2, 15,496 B runtime; keccak `0xf0fdc6c8a4202b7c3e65fe9738d998b7d2c67987d29b0593b75da86f2db5085a`) or `0x483665227aefcc74d02576e91909607c4fdf153a` (ERC-20 pools, 16,251 B runtime; keccak `0xb465ac600641d432a14875addafdc9bbf9f16c50ce2454325fac95d10f2595b3`). The ERC-20 implementation hash equals Ethereum DAI_V2 impl `0x696b03e8…` (`0xb465ac…`); BSC SuterETH impl equals ETH SuterETH impl `0xe515f7aa…` (`0xf0fdc6…`). V1 pools are non-proxies (direct code, no impl slot).
- **Exact bug path (re-derived from SuterBase.sol commit e31141d, `evidence/SuterBase_v2_commit_e31141d.sol`):** `transfer()` line 318 calls `validateNonce(u_tuple)` which checks the nonce is not in `bank.nonceSet` and pushes `keccak256(u)` (line 379). Then the party loop (lines 336-349) calls `rollOver(yHash)` (lines 245-265): if `bank.lastGlobalUpdate < currentEpoch` it sets `lastGlobalUpdate = e` and `delete bank.nonceSet` (line 262), erasing the nonce just pushed in the same transaction. `statement.epoch = bank.lastGlobalUpdate` and `verify` pass. A second identical `transfer` in the same epoch sees the empty `nonceSet`, pushes the same nonce, and `rollOver` does nothing because `lastGlobalUpdate == e`; it applies `pending[y][0] += C[i]`, `pending[y][1] += D` a second time (lines 341-349), doubling B's pending balance.
- **Why burn needs the next epoch:** `burnBase()` line 295 calls `rollOver(yHash)` before reading `bank.pending` / `bank.acc`; `rollOver` folds pending into `acc` only when `lastRollOver[yHash] < e` or `newEpoch >= 0` (line 248). During the transfer epoch, `lastRollOver[B]` was set to that epoch by the transfer loop, so the pending `2T` is folded only in a strictly later epoch. Hence the exploit requires **fund epoch e → transfers epoch e+1 → burn epoch e+2**, two boundaries (dossier said "one epoch boundary"; this is a dossier error).
- **Live state at fresh BSC pin 141276721 (raw in `evidence/live_state_bsc_eth.json`):**

| Pool | Proxy | Impl | `totalBalance` (units) | `unit` | Custody balance | `lastGlobalUpdate` | `currentEpoch` |
|---|---|---|---:|---|---:|---:|---:|
| BNB_V2 | `0x5bb6eE37…590Fa` | `0x934c…5a4c` | 4 | 1e16 | 0.04 BNB | 4,421,524 | 5,886,530 |
| BUSD_V2 | `0x382926Ba…66C89` | `0x4836…153a` | 2 | 1e18 | 2 BUSD | 4,421,525 | 5,886,530 |
| CAKE_V2 | `0xa19e53Af…037a2` | `0x4836…153a` | 4 | 1e18 | 4 CAKE | 676,760 | 5,886,530 |
| SUTER_V2 | `0x1E02013e…ABa2b85` | `0x4836…153a` | 206,100 | 1e18 | 206,100 SUTER | 702,645 | 5,886,530 |
| xSUTER_V2 | `0x41690D4E…Fa6BA02` | `0x4836…153a` | 1,150 | 1e15 | 1.15 xSUTER | 625,697 | 5,886,530 |
| BAKE_V2 | `0x6F3Ad49e…d1AdECa` | `0x4836…153a` | 0 | 1e18 | 0 | 0 | 5,886,530 |
| ETH DAI_V2 | `0xbdf418486…8ea70AD` | `0x696b…f4cefe` | 1 | 1e18 | 1 DAI | 547,149 | 1,112,608 |

- **V1 pools are not vulnerable:** BSC V1 source in `evidence/V1_SuterBase_bsc.sol` (lines 279-319) calls `rollOver(yHash)` inside the party loop **before** checking/pushing `nonceSet` (lines 305-312), so the current nonce survives the epoch reset. Live BSC V1 pools still hold balances (BNB_V1 0.04 BNB / totalBalance 4, BUSD_V1 13, CAKE_V1 104, SUTER_V1 ~10M?; raw values in JSON) but cannot be drained by this bug; ETH V1 pools likewise unchanged.
- **Is the path still reachable?** Yes: no pause, no allowlist; `register`, `fund`, `transfer`, `burnTo` are external and unprivileged. Proxy admin/owner is deployer EOA `0x7b08EdB7…9CdAB0` (can upgrade in theory; no upgrade observed since 2021; residual risk in §8).
- **Fresh fork proof:** `evidence/fork_bnb_replay.log` runs `exploit_v2_replay.js` against an anvil fork of BSC block 141276721 with publicnode archive state. Result: register A/B gas 150,379/150,391; fund 4 units (0.04 BNB) gas 220,995; mine to epoch 5,886,531; transfer1 gas 3,706,126 + replay tx2 gas 3,592,063 both `status true`; mine to epoch 5,886,532; burnTo gas 1,750,239 `status true`; final pool balance 0 wei, totalBalance 0; home balance start 9999.959478235 BNB → end 10000.028203772 BNB (delta +0.068725537 BNB after deposit, net **+0.028203772 BNB** at 1 gwei gas).
- **Difference table (dossier vs live):**

| Dossier claim | Live observation at fresh pin / fork | Difference / correction |
|---|---|---|
| Primary PoC at block 141051692, BNB_V2 0.04 BNB / totalBalance 4 | Block 141276721: still 0.04 BNB / totalBalance 4; 5 other pools unchanged (BUSD 2, CAKE 4, SUTER 206,100, xSUTER 1.15, BAKE 0) | State unchanged; pin refreshed by +225,029 blocks (~30 h) |
| "~24 blocks of waiting for one epoch rollover" | Fund calls `rollOver` and updates `lastGlobalUpdate` to fund epoch; transfer must be in next epoch, burn must fold pending in a **second** subsequent epoch (min 47 blocks / 22 s from pin: boundaries blocks 141276744 ts 19:59:15Z and 141276768 ts 19:59:26Z at ~0.478 s/block) | Dossier undercounted by one epoch boundary; timing corrected |
| Total at-risk ≈ $31; SUTER $4.36; xSUTER ~1.14 xSUTER counted; sum of token marks | Live Pancake V2 exit: 201,978 SUTER profit sells for only 0.0029716 WBNB ≈ **$1.36** (pair has 100.1M SUTER / 1.4795 WBNB); xSUTER WBNB pair holds only 0.002758 xSUTER (cannot acquire/exit 1.15 xSUTER; realizable ≈$0); CAKE 3.92 CAKE → $5.775; BUSD 1.96 → $1.956; BNB 0.0392 → $17.93 | Live exit liquidity lower than dossier marks; xSUTER not economically acquirable/exitable; total gross after DEX impact/gas = $25.94 before bridge |
| BNB_V2 net +0.028183293 BNB (1 gwei) | Fresh fork at 1 gwei: +0.028203772 BNB (difference gas units); at live 0.05 gwei gas price: +0.038650 BNB net ($17.68) | Confirms dossier net at its gas assumption; live gas improves net |
| ETH DAI_V2 $1.00 counted as extractable | DAI_V2 1 DAI → 0.98 DAI gross ($0.98); Ethereum gas at 0.1969 gwei × ~11M gas-equiv = 0.0022 ETH ≈ **$3.36** + swap, net negative | DAI_V2 pool is uneconomic; excluded |
| "profit positive on all funded V2 pools" | xSUTER gross exit $0.003 vs gas $0.25; DAI negative; BAKE zero | Excluded pools rooted in live exit/gas |

## 2. Cross-chain funding and repatriation (ETH treasury)

- **ETH → BSC (BNB):** deBridge DLN quote (raw `evidence/bridge_quotes.json`), public API quote at 1798143923Z: send **0.025 ETH** on Ethereum → receive **0.083411077748927028 BNB** on BSC (≈$38.17). Fee = 0.025×$1531.23 − 0.083411×$457.44 = **$0.125**; quote includes operating expenses; estimated fill seconds–minutes (deBridge typically <1 min). Min/limits fine at 0.025 ETH. Fallback: Binance/CEX deposit-withdraw (KYC, manual) or another BSC bridge (Stargate/LayerZero-based route); Across does not support BSC (its 1→56 quote returns a same-asset 1:1 WETH-like amount and is not usable for native BNB — do not use).
- **BSC → ETH (repatriation):** deBridge quote for the post-exploit 0.1401116466 BNB → **0.041347248478198420 ETH** on Ethereum (≈$63.62). Fee = 0.140112×$457.44 − $63.617 = **$0.476** (~1.25%), time seconds–minutes. Fallback: CEX BNB→ETH or bridge BNB→USDT/WETH via Stargate/LayerZero then ETH.
- **Gas-token acquisition:** Native BNB is acquired directly by the deBridge 1→56 route above; no separate gas token swap is needed. BSC gas at pin 0.05 gwei; measured BNB_V2 exploit gas-equivalent is 10.996M gas (including the contract’s `usedGas/5` transfer fee) = 0.0005498 BNB ($0.252). ERC-20 pools ~11.10M gas-equiv each ≈ 0.000555 BNB ($0.254) plus negligible approve/swap gas.
- **Net repatriated value:** gross BSC net after swaps/gas **0.05670057 BNB ($25.94)**; after bridge fees (in $0.125 + out $0.476) and ~$0.09 extra swap/mainnet deposit gas = **$24.94** realized in ETH on Ethereum. Start capital 0.025 ETH ($38.28) + ~$0.06 Ethereum gas = **$38.34**, under $500.

## 3. Private mempool / front-running

- **EVM (BSC):** BSC has a public mempool; public submission exposes the multi-epoch exploit to copycats/front-runners. Exact private route: use a protected BSC RPC endpoint — bloXroute BSC Protect (`BSC Protect` protected RPC), 48Club validator private transaction endpoint, or NodeReal/MegaNode protected RPC — configured via env `RPC_URL` (never write key-bearing URLs in files). Submission command: `RPC_URL="$PRIVATE_RPC_URL" CONFIRM_BROADCAST=I_UNDERSTAND_BROADCAST_OWN_FUNDS ./submit.sh` (with `POOLS=...`). `SubmitRawTx.s.sol` can be submitted the same way with `forge script ... --rpc-url "$PRIVATE_RPC_URL" --broadcast`.
- **Copycat analysis:** The fund transaction increases the pool’s `totalBalance` and custody balance, visible on-chain. A copycat cannot forge proofs without knowing holder private keys, but it could deposit its own T and run the same replay against the now-larger pool during our two-epoch wait, taking the pool (including our deposit) first. The exposure window is the 2 epoch boundaries (~22 s at pin). Private ordering hides the transfer/burn calldata until inclusion; the fund tx itself is still visible unless sent via private RPC. Worst-case: our deposit principal (~$27.56 if all four pools funded simultaneously) plus gas; mitigated by executing one pool at a time, private RPC, and completing within ~22 s. There is no atomic bundle spanning blocks; each of the four stages is a separate transaction.

## 4. Flashloan feasibility

1. **Atomic flashloan of required asset (BNB/BUSD/CAKE/SUTER): IMPOSSIBLE.** The exploit requires state changes across at least two epoch boundaries (fund epoch e → transfer/replay e+1 → burn e+2; min 47 BSC blocks / ~22 s at pin because `burnBase` folds pending only in an epoch > transfer epoch). No EVM flashloan can remain outstanding across blocks/epochs; BSC DEX flash swaps (e.g., Pancake V2 WBNB/BUSD pair holding 7,747.5 WBNB / 3,548,147 BUSD) would have to be repaid in the same tx and therefore fail. Exact repayment math would require `0.0392`→`0.0792` BNB inside one tx, but the burn cannot occur until epoch e+2, so repayment is impossible. Not a liquidity issue — a state/time lock.
2. **Acquisition-only flashloan: IMPOSSIBLE** for the same multi-epoch blocker; even if a lender lent the deposit token for the fund tx, the funds are locked in pool custody across two epochs and cannot be returned atomically.
3. **LP / receipt / PT token flashloan: NOT APPLICABLE.** Suterusu deposits are represented by on-chain ElGamal ciphertexts tied to an off-chain ZK keypair (`y = (g^x, h^x)`), not an ERC-20 receipt/LP/PT token. There is no receipt token to flash-loan, and the pool itself is not a flash lender.
4. **Flashloan + collateralized loop: NOT APPLICABLE.** No collateral/loan market for Suter deposit positions; and the multi-epoch lock still blocks any atomic repayment. There is no loop because each pool’s `totalBalance` is drained to zero in one exploit (`evidence/fork_bnb_replay.log` final `totalBalance 0`, pool balance 0).
5. **Cross-chain / non-atomic substitute:** self-fund is required and is dust: per-pool deposit principal is BNB 0.04 BNB ($18.30), BUSD 2 ($2.00), CAKE 4 ($5.87), SUTER 206,100 ($1.39) = **$27.56**; plus ~$1.0 BSC gas and bridge in/out ~$0.60. Best route is the deBridge ETH→BNB quote in §2 (0.025 ETH → 0.083411 BNB) and reverse; no flashloan. **Final determination:** `impossible` (non-atomic multi-epoch), provider `"none"`, fee `$0`; principal is also under the $500 budget.

## 5. Minimum capital and loopability

- **All-in minimum capital (recommended 4-pool package from ETH treasury):** 0.025 ETH bridged ($38.28) + ~$0.06 Ethereum deposit gas = **$38.34**. It funds 0.04 BNB deposit, ~0.0203 BNB token-acquisition cost for BUSD/CAKE/SUTER, ~0.0022 BNB gas for four pools, and leaves ~$10 buffer; fits the $500 budget with no shortfall. Starting from an already-funded BSC wallet, minimum BSC-native capital is ~0.0632 BNB (~$28.9) peak for the four pools.
- **Loopability:** **not loopable** (each pool is one-shot: after `burnTo(2T)` the pool’s `totalBalance` is 0 and custody retains only the 2% burn-fee dust = 0.02×T×unit, below the unit/gas cost). There are four independent viable pools/pools = four one-shot executions (BNB, BUSD, CAKE, SUTER), not repeatable loops. Binding constraints: epoch timing (~22 s for two boundaries) and pool `totalBalance`; no capital constraint at $500.

## 6. Maximum profit and siblings

- **Optimized size:** full `T = totalBalance` per pool is optimal and the only size that touches all existing custody (deposit `T*u`, burn `2T`, receive `1.98*T*u`). Live maximum across all pools = **$24.94 net** after swaps/gas/bridge (BSC-only net $25.94). Details in `evidence/economics_calc.json`:
  - BNB_V2: gross 0.0392 BNB − gas 0.0005498 BNB = **0.0386502 BNB ($17.68)**.
  - BUSD_V2: buy 2 BUSD costs 0.004378 BNB, sell 3.96 BUSD yields 0.008625 BNB; minus gas 0.000555 → **0.003692 BNB ($1.689)**.
  - CAKE_V2: buy 4 CAKE 0.012897 BNB, sell 7.92 CAKE 0.025408 BNB; minus gas → **0.011956 BNB ($5.469)**.
  - SUTER_V2: buy 206,100 SUTER 0.003060 BNB, sell 408,078 SUTER 0.006016 BNB; minus gas → **0.002402 BNB ($1.099)**.
  - xSUTER_V2: pair reserve only 0.002758 xSUTER vs 1.15 needed — no live acquisition/exit; value ≈$0. ETH DAI_V2: 0.98 DAI gross, Ethereum gas ~$3.36 → negative. BAKE_V2 totalBalance 0.
- **Sibling table (all live at pins; raw in `evidence/live_state_bsc_eth.json`):**

| Target | Chain | Address | TVL/liquidity at pin | Est. extractable | Status | Evidence |
|---|---|---|---:|---:|---|---|
| Suterusu BNB_V2 | BSC | `0x5bb6eE37…590Fa` | 0.04 BNB | $17.68 net | GO (included) | fork replay + live state |
| Suterusu BUSD_V2 | BSC | `0x382926Ba…66C89` | 2 BUSD | $1.69 net | GO (included) | live state + Pancake quotes |
| Suterusu CAKE_V2 | BSC | `0xa19e53Af…037a2` | 4 CAKE | $5.47 net | GO (included) | live state + Pancake quotes |
| Suterusu SUTER_V2 | BSC | `0x1E02013e…ABa2b85` | 206,100 SUTER | $1.10 net | GO (included) | live state + Pancake quotes |
| Suterusu xSUTER_V2 | BSC | `0x41690D4E…Fa6BA02` | 1.15 xSUTER; pair holds 0.00276 xSUTER | $0 | excluded (no exit liquidity) | live reserves |
| Suterusu BAKE_V2 | BSC | `0x6F3Ad49e…d1AdECa` | 0 | $0 | empty | live state |
| Suterusu DAI_V2 | Ethereum | `0xbdf41848…8ea70AD` | 1 DAI | $0 (net −$3.3 gas) | excluded (uneconomic) | live state + ETH gas |
| Suterusu V1 pools (6 BSC, 4 ETH) | BSC/ETH | e.g. `0x2A00d7…`, `0x02b4E0…` | BNB 0.04, BUSD 13, CAKE 104, SUTER 130k, etc. | $0 | not vulnerable (rollOver before nonce validate) | V1 source lines 279-319, live balances |
| Other Suterusu chains | — | — | only ETH/BSC deployments in lineage | — | none found | `addresses/suterusu.json` |

- **Duplicate/overlap check:** searched `pocs/INDEX.csv` and all prior `execution-campaign/reports/EX-01…EX-83` — only EX-122 references Suterusu; no overlap with other dossiers. Sibling defect is limited to the same V2 implementation on the six BSC proxy pools and three ETH proxy pools (only DAI_V2 funded on ETH).

## 7. Timing, locks and maturity

- **Gate:** block-number epoch rollover (epochBase=0, epochLength=24). It cannot be manufactured by an unprivileged actor; anyone can register/fund/transfer/burn, and blocks advance permissionlessly on BSC. No victim, keeper or oracle action is needed.
- **Exact schedule from fresh pin:** pin block 141276721 (ts 1798142344 = 2026-12-24T19:59:04Z); next boundary block **141276744** (ts 1798142355 = 19:59:15Z); second boundary block **141276768** (ts 1798142366 = 19:59:26Z). Measured block time ≈0.478 s; min 47 blocks / **22 s** from pin (if funding already happened; fresh run starts at next available block and adds at most one epoch ≈11 s). No lock >24 h; `maturity_days = 0.0003`, `maturity_date` = "no lock; two epoch boundaries ≈22 s (2026-12-24T19:59:26Z at pin schedule)".
- **Dated execution calendar:** T0 = fund tx (register A/B + fund; ~0.5 s) → T0+≤11.5 s = epoch boundary e+1 (transfer tx1 + identical replay tx2 sent together; both must land same epoch) → T0+≤23 s = epoch boundary e+2 (`burnTo`, receive 1.98×T×unit) → gate: same tx for ERC-20 swap of proceeds to BNB via Pancake V2 → T0+~1 min: deBridge BNB→ETH quote (~$0.48 fee), funds back on Ethereum. If funding starts near a boundary, worst wait doubles to ~33 s; still <1 min.
- **Shorten/bypass:** none needed; attacker can start immediately before a boundary and use concurrent tx1/tx2 submission. Burn cannot be moved earlier than e+2 because `rollOver(B)` in `burnBase` only folds pending when `lastRollOver[B] < currentEpoch`. Owner `setEpochBase`/`setEpochLength` is privileged and not usable.

## 8. Risk assessment

| Risk | Likelihood | Impact | Mitigation | Residual |
|---|---|---|---|---|
| Smart contract: proxy upgrade/pause/fix by owner `0x7b08…` | L | H | Verify impl slot/hash immediately preflight; execute quickly; monitor upgrade events | Could be upgraded while waiting; deposits recoverable only via burn if no pause (no pause function), but owner can change unit/epoch |
| Market / exit liquidity for ERC-20 pools (BUSD/CAKE/SUTER slippage) | M | M | Live Pancake V2 `getAmountsOut` quotes and exact reserve math at pin; restrict to BNB_V2 if liquidity moves; skip xSUTER | Slippage >5% on SUTER/CAKE in thin markets; worst case less profit, principal recovered through 1% burn |
| Execution / epoch timing (tx1 and replay must land in same epoch; burn only in e+2) | M | M | Wait for early epoch start (script waits `bn % 24 <= 3`); send tx1+tx2 with consecutive nonces concurrently same gas limit; abort on wrong-epoch receipt; no public submission | If replay misses epoch, nonceSet holds u and second transfer reverts; recovery waits one epoch and burns B's `T` balance (~99% deposit back minus 1% fee, see §9) |
| MEV / front-running / copycat deposits during ~22 s wait | M | M | Private BSC RPC (bloXroute Protect/48Club/NodeReal protected); execute one pool at a time; pre-register/fund timing; monitor `totalBalance` | Copycat can see fund tx if public and deposit own T to dilute/steal; worst case lose deposit principal (~$28) + gas |
| Bridge (deBridge contract/counterparty/delay) | L | M | Use small 0.025 ETH transfer, verified quote, fallback CEX/Stargate; split if needed | Bridge depeg/delay; funds stuck >expected time but recoverable; worst-case loss bridge fee + time |
| Regulatory / legal / sanctions | L | M | Permissionless DeFi contracts on BSC; no KYC/allowlist; small amounts; own funds | Chainalysis/MEV-blocker filtering on private RPC possible; fallback direct RPC |
| Counterparty/admin keys (deployer `0x7b08…`, Suter agency fee recipient) | L | H | Deployer has been unchanged since 2021; impl hash verified; no signature/role needed for exploit | Deployer could upgrade; residual low likelihood, high impact (funds lost if deposit before upgrade) |
| Token behavior (BUSD/CAKE/SUTER non-standard, fee-on-transfer, paused) | L | M | Verify balances transferFrom/transfer on live tokens; use only live router-quoted tokens; test BNB pool first | Token pause/blacklist unlikely for CAKE/SUTER/BUSD; BUSD deprecated but pair still deep 7,747 WBNB |
| Gas / RPC failure | M | L | Set explicit gas limits, public/private RPC fallback, abort on revert; gas cost ~$1 total | Wasted gas on failed stage <$1 |

**Worst-case loss:** if all four pools are funded and a copycat/bug prevents extraction, deposits at risk are **$27.56** plus ~$1 BSC gas plus ~$0.60 bridge fees + $0.06 mainnet gas ≈ **$29.2** (still far below $500); if only BNB_V2, worst-case loss ≈0.04 BNB deposit + gas + bridge ≈$19.4 (though recovery via burn recovers ~99% after the next epoch).

## 9. Execution package

- **Files:** `broadcast/attack.js` (proof/key/epoch orchestrator; reads `PRIVATE_KEY` only from env in broadcast mode, never logs it; dry-run default), `broadcast/run.sh` (installs deps in /tmp, loops `POOLS`), `broadcast/submit.sh` (guarded broadcast entry), `broadcast/package.json`, `broadcast/SubmitRawTx.s.sol` (Foundry `vm.startBroadcast` generic sender reading `PRIVATE_KEY`/`RPC_URL`/`TX_TO`/`TX_DATA`/`TX_VALUE` env), `broadcast/unsigned_tx_template.json` (unsigned deposit template), `broadcast/lib/` (vendored Suterusu JS utils/provers from commit e31141d + MIT LICENSE, not listed in verdict.files). Details in `broadcast/README.md`.
- **Exact commands:**
  - Dry-run: `cd broadcast && export RPC_URL="<bsc-rpc>" && POOL=BNB_V2 ./run.sh --dry-run` (read-only, no key needed; verifies chain id 56, implementation slot, unit, totalBalance, custody balance, router quotes, prints expected net).
  - Broadcast: `export RPC_URL="<protected-bsc-rpc>" PRIVATE_KEY="<env>" CONFIRM_BROADCAST=I_UNDERSTAND_BROADCAST_OWN_FUNDS && POOLS=BNB_V2,BUSD_V2,CAKE_V2,SUTER_V2 ./run.sh --broadcast` (or `./submit.sh`). The runner acquires ERC-20 deposits via Pancake V2 if needed, approves the pool, registers fresh random A/B keys, funds, waits epoch e+1, sends tx1+replay concurrently, waits e+2, calls `burnTo(you, B, 2T, ...)`, swaps proceeds to BNB.
  - Private mempool: set `RPC_URL` to a protected BSC endpoint (bloXroute BSC Protect / 48Club / NodeReal) and run the same `./submit.sh`; no public mempool submission recommended.
- **Preflight checks:** chainId 56; `unit` equals expected; implementation slot equals expected; `totalBalance>0`; custody balance ≥ `totalBalance*unit`; sender BNB balance ≥ acquisition cost + gas + 0.001 BNB buffer; token balance/allowance (auto-acquired/approved in broadcast).
- **Expected output:** dry-run prints `POOL ... DEPOSIT_T_UNITS`, `ACQUIRE_COST_BNB_WEI`, `EXIT_PROCEEDS_BNB_WEI`, `GROSS_PROFIT_BNB_WEI`, `EST_GAS_BNB_WEI`, `EST_NET_BNB_WEI`; broadcast prints tx hashes/gas for register/fund/transfer1/replay/burn and exit swap; at fork it reproduces +0.028203772 BNB at 1 gwei on BNB_V2.
- **Abort conditions:** wrong chain/impl/unit/zero totalBalance/custody shortfall; insufficient balance; wrong-epoch receipt after tx1 (abort before any burn); any receipt status 0; router output below 95% min for exit; USDC/other not relevant here. If replay fails after tx1 lands, **recovery/rollback:** wait next epoch (e+2), build a burn proof for B's single `T` balance (not 2T) and call `burnTo`; this returns ~`0.99×T×unit` (recover ~99% of deposit, losing 1% burn fee + gas). For ERC-20 pools, swap the returned tokens back to BNB and bridge back via deBridge. If a tx is stuck, do not reuse nonce; resubmit with next nonce via private RPC.

## 10. Verdict and reasoning

**GO — `triggerable_conditional`.** Live deployed code unchanged and vulnerable; fresh anvil fork of BSC block 141276721 reproduces the full exploit (pool drained 0.04→0, net +0.028203772 BNB at 1 gwei). Four pools remain economically viable at live Pancake V2 exits, with expected net **$24.94** after all swaps, gas, and deBridge round-trip (**max $24.94**), min capital **$38.34** (<$500), no lock >24 h (two epoch boundaries ~22 s), one-shot per pool (not loopable). Flashloan is **impossible** due to the multi-epoch state lock (min 47 blocks / ~22 s); capital is dust and self-funded. Conditional gate is an automatic permissionless block-epoch rollover, hence `triggerable_conditional`. Residual caveats: BSC public mempool/copycat risk during the 22 s wait (use private RPC, one pool at a time); proxy owner could upgrade; xSUTER/DAI pools excluded due no/negative live exit liquidity.

## 11. Evidence index

- `evidence/live_state_bsc_eth.json` — raw BSC pin block 141276721 + ETH pin 26702593 headers, all V2/V1 pool storage/state/custody/impl hashes, BSC Chainlink BNB/USD `latestRoundData`, Pancake V2 pair reserves and router quotes.
- `evidence/economics_calc.json` — per-pool acquisition/exit/gas math, BNB price $457.4398, deBridge quotes, final BNB/ETH/USD cashflow ($24.94 net).
- `evidence/bridge_quotes.json` — raw deBridge 1→56 and 56→1 quotes (plus Across 1→56 showing unsupported/non-BNB route to avoid).
- `evidence/fork_bnb_replay.log` — anvil fork at block 141276721 exploit run (proofs, tx hashes/gases, final balances; net +0.028203772 BNB at 1 gwei).
- `evidence/epoch_schedule.json` — block hashes/timestamps of pins and epoch boundaries 141276721/141276744/141276768; measured ~0.478 s/block, 22 s minimum wait.
- `evidence/SuterBase_v2_commit_e31141d.sol` — exact V2 source ordering (`validateNonce` before `rollOver`, `delete bank.nonceSet`, `burnBase` rollOver).
- `evidence/V1_SuterBase_bsc.sol` — V1 source showing rollOver before nonce push (not vulnerable).
- `evidence/...` plus broadcast files listed in `verdict.json.files`. `UNVERIFIED`: exact future block production cadence (0.478 s/block is measured over pin window; epoch boundaries are deterministic in block number, time ±seconds); deBridge exact settlement time (quote seconds–minutes, not on-chain guaranteed); Suterusu off-chain proof library matches deployed verifier via successful fork execution (no formal verifier equivalence proof).
