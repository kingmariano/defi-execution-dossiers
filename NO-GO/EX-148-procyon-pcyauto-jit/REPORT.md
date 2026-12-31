# EX-148 — Procyon PCYAutoCompound — Cronos (chain 25)

**Verdict:** NO-GO · **Category:** no_go
**Confidence:** HIGH · **State checked at:** 2026-12-24T19:48:52Z / block **113833000** (`0x1aa91ec722799f73acfeb42147015560c3aba7899c5a2940dcf2a39548c1d55f`)
**Dossier:** `extractables/executable_now/EX-148-procyon-pcyauto-jit.md` · **Broadcast package:** `broadcast/`

## 0. TL;DR

- The bug is **real and still live**: at fresh Cronos block 113833000, `PCYAutoCompound.balanceOf()` excludes `pendingPCY(0,vault) = 222,152.548921018567786695 PCY`, and `deposit()` mints shares before `_earn()` realises those rewards through MasterChef, while `withdraw()` charges only a 5% early fee. No pause/upgrade/permission gate.
- **Expected net now = $0.53662** on the verified 8 WCRO path (gross $0.550171, conservative gas 1.1M × 378.75 gwei = $0.013551). Optimized at ~500 WCRO capital ($16.26): gross $0.577147, **net $0.56360**. Absolute max near the $500 budget cap (~15,373 WCRO): gross $0.577487, **net $0.56394**.
- **NO-GO reason:** even the maximum extractable value is **<$1, far below the $5 GO floor**, and round-trip bridge/repatriation fixed costs ($0.04–$0.28) reduce treasury-realised value to ~$0.2–$0.5. The dossier's ~$0.537 is arithmetically close for 8 WCRO but is below the campaign's $5 threshold and omitted the bridge/repatriation cost.
- Atomic flashloan is **not usable**: ProcyonPair WCRO/USDC holds 39.087 WCRO and could lend 8 WCRO for 0.024 WCRO fee, but `deposit`/`withdraw` use `notContract` and the fork callback reverts **"contract not allowed"**. Capital is dust anyway ($0.26 for 8 WCRO). No lock/maturity; loopability 0 after one extraction.

## 1. Dossier re-derivation against live state

- **Chain / addresses (all live at pin 113833000, `live_state_pin.json`):** Cronos chain id 25. Vault `PCYAutoCompound` `0x63A3F0a1DC1944FfA8C8fA7cc1F9fb212ce69E9D` (10,304 B, runtime keccak `0x9c3516e1633b24f497fe0c99362973c905cec42902d9e6d7c88ec15f9469144f`), MasterChef `0x27e85F98B48D447D0148AFeCa7b149b0E69c2c2e` (9,396 B, `0x33653f...d83f8`), PCY `0xAd421C4F5F091f597361080d47B6f44ED44F155a` (7,499 B, `0x517d4d...85bf`), WCRO/PCY pair `0xFa7Eb59bf6c92796d897e6C252BD6a2a862A408b`, PCY/USDC pair `0xf0AE7f424d0ef955C38B613df5cadB2A64288E6A`. Identical code hashes at dossier pin 113650000 (`dossier_pin_state_113650000.json`).
- **Bug path (deployed source / live fork):** `deposit(uint256)` computes `pool = balanceOf()` = `token.balanceOf(vault) + masterchef.userInfo(PCYPID,vault).amount` — it **omits pendingPCY**; mints `currentShares = amount * totalShares / pool`; then calls `_earn()` → `masterchef.deposit(0, bal, treasury)` → `updatePool(0)` realises the vault's accrued pending rewards into the vault **after** shares are minted. `withdraw(shares)` prices shares on post-realisation `balanceOf()` and charges 5% (`withdrawFee=500`) only if `block.timestamp < user.lastDepositedTime + 604800`. No pause (`paused=false`), owner/admin are deployer EOA `0xC89C...`, treasury `0x782e...`, token/MC immutable.
- **Live state vs dossier:** vault `balanceOf=5,126.212783276185824951 PCY`, `totalShares=1,057.328372202225690325`, pps `4.848269391087276338`, available `364.666816152183796285 PCY`; all identical to dossier pin. `pendingPCY(0,vault)` at old pin confirmed **221,772.593149285887739476 PCY**; fresh pin **222,152.548921018567786695 PCY** (+379.955772 PCY = 0.018683 PCY/block × vault's 11.11% share of pool 0 over 183,000 blocks). MC `pcyPerBlock=1e17`, `totalAllocPoint=21410`, `pool0.allocPoint=4000`, `poolLength=20`, MC PCY balance `42,845.907808723395990936`. Pairs: WCRO/PCY `6.092482539785680010 WCRO / 23,654.677405484206509757 PCY`; PCY/USDC `79,188.572089823786771284 PCY / 0.725615 USDC`; additionally factory pair TUSD/PCY `0.000732674608807555 TUSD / 0.163031715152872132 PCY` (negligible). Gas price `378.75 gwei`, base fee `375 gwei`.

| Item | Dossier said | Fresh live observation (pin 113833000) | Difference |
|---|---|---|---|
| Vault/MC/PCY codehash | verified source, unchanged | identical at old/fresh pins (`0x9c3516...`, `0x33653f...`, `0x517d4d...`) | none |
| pendingPCY(0,vault) | 221,772.593149285887739476 PCY at 113650000 | 222,152.548921018567786695 PCY | +379.955772 PCY (+0.171%); old pin raw confirms dossier value |
| vault shares/balance/pps | 1,057.328372 / 5,126.212783 / 4.848269 | exact same | none |
| performanceFee / callFee | source defaults 400 / 25 bps; dossier did not state live overrides | live **100 / 100 bps** (1%/1%) | live overrides differ from source defaults; harvest call fee 1% (~2,221 PCY ≈ $0.02) makes public harvest competitive |
| withdrawFee / period / paused | 500 / 604800 / false | exact same | none |
| Pairs | WCRO/PCY 6.0924825 / 23,654.6774; PCY/USDC 79,188.5721 / 0.725615 | exact same; plus TUSD/PCY 0.0007327 TUSD / 0.163 PCY | extra negligible pair |
| 8 WCRO PoC result | final 11.4926438 WCRO + 0.436246 USDC; gross $0.548726; gas 934,111; net $0.537333 | final 11.5339398 WCRO + 0.435316 USDC; gross $0.550171; gas 927,635 one-tx; net $0.53662 after 1.1M gas | fresh pending + CRO $0.032526 vs dossier $0.032205; net within $0.0007 |
| Old vault sibling | pending 16,225,023.132 old PCY; ~$0.01–0.02 extra net | pending 16,251,347.250 old PCY; fork gross +0.699836 WCRO ($0.02276), net ~$0.0129 after one-tx gas | matches ~$0.01–0.02 claim; capped by 0.700584 WCRO old pair reserve |
| CRO price | $0.032205 | on-chain WCRO/USDC = $0.032526; DefiLlama $0.03261 | +1.0% |

- **Reachability / guards:** `deposit`/`withdraw` only enforce `whenNotPaused` / `notContract`; no allowlist, no role, no signature, no lock beyond optional 5% fee period. Attack is reachable by any EOA now (verified fork PASS at fresh pin 113833000). The EOA-only guard (`msg.sender == tx.origin` and `!isContract(msg.sender)`) blocks all contract-based atomic flashloan wrappers (fork control reverts `contract not allowed`).

## 2. Cross-chain funding and repatriation (ETH treasury)

- **ETH → Cronos (gas + principal):** live LiFi quote via Relay depository (`evidence/lifi_quotes.json`): `0.01 ETH → 462.578072523871608320 CRO`, execution ~1 s. Fees: LiFi fixed `0.000025 ETH` ($0.0384), relayer gas+service `$0.0447` DAI, L1 gas estimate `454,469 @ 137.72M wei = 0.00006259 ETH` ($0.0963). Output worth ~$15.10 vs input $15.38 at quote prices → **~$0.28 total loss on 0.01 ETH** (~1.8%; fixed costs dominate dust). CRO is the gas token; WCRO wrapped via `WCRO.deposit()` at `0x5C7F...` (or swap CRO→WCRO on WCRO/USDC pair `0x9c6b...`).
- **Cronos → Ethereum (exit):** profit is in WCRO + USDC.e on Cronos. Live LiFi quote: `1 USDC.e → 0.000625081897755030 ETH` via Relay depository, ~4 s; fees `0.0025 USDC` fixed + `0.013622` relayer gas + `0.020697` service = `$0.0368`, source gas `0.240885 CRO` ($0.0079); output ~$0.961 at quote ETH → **~$0.047 loss (4.7%) on $1**. WCRO (`0x5C7F...`) is marked `supportsBridging=false` in Relay chain config; swap WCRO→USDC.e on the WCRO/USDC pair first, or unwrap to CRO and bridge CRO. Fallbacks: Crypto.com bridge/app, other aggregators, or retain CRO/USDC on Cronos (not treasury). Fixed/percentage bridge costs exceed the entire ~$0.56 on-chain profit; treasury net is ~$0.2–$0.5 depending size.
- **Gas-token acquisition:** Cronos native gas is CRO. LiFi direct ETH→CRO native output; for dust amounts (~0.4 CRO needed for 1.1M gas) the fixed LiFi/relayer fee ($0.04–$0.10) exceeds the gas value (~$0.014). Acquiring 500 WCRO ($16.26) via the 0.01 ETH quote scaled ~1.03× costs ~$0.29 initial bridge + ~$0.05 exit.
- **Net repatriated value:** at 8 WCRO ($0.260 principal), $0.550 gross − $0.0136 gas = $0.5366 on Cronos; bridge out of ~$0.55 costs ~$0.04–$0.08 → ~$0.46–$0.50, and funding from ETH adds fixed cost. Optimized 500 WCRO: $0.5771 gross − $0.0136 gas = $0.5636 on Cronos; bridge out ~$0.04–$0.08 → **~$0.49–$0.52 net to Ethereum**, still <$5.

## 3. Private mempool / front-running

- Cronos EVM (chain 25) has **no documented Flashbots Protect / MEV Blocker / bloXroute private relay** route verified for Cronos; treat as public mempool / validator visibility (**UNVERIFIED private endpoint**). Recommended operational mitigation (if ever executed): submit directly through a trusted/own RPC node, small size, and accept that sequencer/validator sees the tx.
- **Copycat / harvest race (material):** the JIT window exists while `pendingPCY` is unclaimed. Any third party can call public `vault.harvest()` (`notContract whenNotPaused`) to realise pending into the vault, take `callFee = 1%` (~2,221 PCY ≈ $0.02) and `performanceFee = 1%`, and **destroy the JIT setup** before the attacker's deposit; 1% of 222k PCY (~$0.02) is worth more than gas (~$0.01), so bots have an incentive. A competing EOA can also deposit first and capture share of pending. The attack requires multiple sequential EOA txs (swap, approve, deposit, withdraw, sells) because `notContract` forbids batching via a contract; the mempool reveals the first swap/deposit. Copycat sees the sequence and can front-run with own deposit+withdraw/harvest; attacker cannot atomically bundle. Worst-case loss is gas + fees/slippage, not principal beyond ~5% fee (see §8).
- **Non-EVM:** N/A (EVM Cronos).

## 4. Flashloan feasibility

- **Hypothesis 1 — atomic flashloan of required asset (WCRO):** Concrete lender verified live: ProcyonPair **WCRO/USDC `0x9c6b6Ba26E78c73713BDbBEE02fDa1671326b3a4`**, reserves **39.087213555226837487 WCRO / 1.271360 USDC** at pin; source is UniswapV2 fork (`swap` with callback `IProcyonCallee.procyonCall`, 0.30% invariant fee). Borrowing 8 WCRO requires repayment **8.024 WCRO** (0.024 WCRO fee ≈ $0.00078). Pair WCRO/PCY holds only 6.092482 WCRO (<8 WCRO), so not enough for 8 WCRO alone. **However atomic use is impossible**: vault `deposit`/`withdraw` have `notContract` requiring `msg.sender == tx.origin` and `extcodesize(msg.sender)==0`. Fresh fork test `test_Control_FlashSwapBorrowerBlocked` calls pair swap with data, receives callback in a contract, and the callback's `vault.deposit` reverts **"contract not allowed"** (`evidence/fork_sibling_flash_controls.log`). Same for a `vault.withdraw` callback.
- **Hypothesis 2 — acquisition-only flashloan:** borrow WCRO/USDC, buy PCY, deposit, withdraw, sell, repay 8.024 WCRO + fees in same tx — same contract borrower/callback → reverts at vault. EOA cannot receive/execute flashloan callback atomically without a contract.
- **Hypothesis 3 — LP/receipt/PT token flashloan:** vault shares are non-transferable internal `userInfo[address].shares` accounting (no ERC20 receipt token, no transfer/approve), so no flashloan or LP token exists; not applicable.
- **Hypothesis 4 — flashloan + collateralized loop:** no on-chain lending/borrow market for PCY or vault shares verified on Cronos; no leverage/loop; not applicable.
- **Hypothesis 5 — cross-chain / non-atomic:** atomicity is not needed for the exploit itself; an EOA can execute sequential transactions with own 8 WCRO ($0.26) or 500 WCRO ($16.26). Cross-chain flashloan cannot call Cronos vault atomically across chains. Best funding is own CRO→WCRO.
- **Final determination:** **not feasible as atomic flashloan (contract receiver blocked by `notContract`) and unnecessary (principal is dust: $0.26 for 8 WCRO, $16.26 for optimized path).** `flashloan_feasible=false`, fee used $0 (hypothetical 0.30% fee 0.024 WCRO ≈ $0.00078).

## 5. Minimum capital and loopability

- **All-in minimum:**
  - 8 WCRO verified path: principal `8 WCRO = $0.26021` (at $0.032526/CRO) + execution gas `1.1M × 378.75 gwei = 0.416625 CRO = $0.013551` + optional CRO→WCRO wrap gas (~$0.001) = **~$0.274**; from ETH treasury add bridge fixed ~$0.17–$0.28 (larger than principal).
  - Optimized ~500 WCRO path: principal `$16.26312` + gas `$0.013551` = **$16.2767**; from ETH treasury ~$16.55 including initial bridge. Both **well under the $500 budget** (no capital shortfall).
- **Loopability: NO.** The large 222,152.55 PCY pending reward is a one-time stale accrual. After the first deposit/withdraw, `pendingPCY` resets to 0; future accrual is `0.1 PCY/block × 4000/21410 × (vault user amount / total staked PCY) ≈ 0.002076 PCY/block` for the vault (~32 PCY/day at Cronos ~5.6s/block → ~$0.00026/day), far below gas (~$0.014). Binding constraint: **AMM exit liquidity** — pools hold only 6.092 WCRO + 0.725615 USDC (~$0.92 total at spot, less after slippage) and 5% early fee; 1 loop extracts the pending pool; stop after one loop. No loop sequence exceeds $0.58 gross. Waiting 7 days avoids the 5% early fee but raises max gross only from $0.57749 to ~$0.58998 (+$0.0125) while locking capital 7 days; still <$5, not chosen. Maturity days = 0 for immediate path.

## 6. Maximum profit and siblings

- **Optimized size:** exact arithmetic and fork-verified at 8 WCRO (`$0.550171` gross) and 500 WCRO split 31% to WCRO pair (`$0.577147` gross). Grid search over capital up to the $500 cap (15,380 WCRO) peaks at ~**$0.577487 gross** / **$0.56394 net after 1.1M gas**; max gross is bounded by draining almost all of the two pools' saleable value (~6.09 WCRO + 0.7256 USDC). At 8 WCRO split 27.5–28% gives $0.5502 gross; 100 WCRO split 31% $0.57525; 500 WCRO $0.577147; 1,000 WCRO $0.577277; 15,380 WCRO $0.577487. Exact numbers in `evidence/calculations.json`/`calculations.md`.
- **Sibling table (live at pin 113833000 unless noted):**

| Target | Chain | Address | TVL / liquidity | Est. extractable net | Status | Evidence |
|---|---|---|---|---|---|---|
| New PCYAutoCompound (primary) | Cronos | `0x63A3F0a1DC1944FfA8C8fA7cc1F9fb212ce69E9D` | 5,126.21 PCY assets + 222,152.55 PCY pending; exit pools 6.09 WCRO + 0.7256 USDC | **$0.537 (8 WCRO) / $0.564 max** | LIVE, fork-proven at fresh pin 113833000 | `live_state_pin.json`, `fork_fresh_*.log` |
| Old PCYAutoCompound (same flaw) | Cronos | `0x762051d44D68199774a651b5958e385639B76719` | 230.682 old PCY assets + 16,251,347.25 old PCY pending; old WCRO/PCY pair 0.700584 WCRO / 0.2 old PCY; old PCY/USDC pair 1.3974 old PCY / 1 micro-USDC | **~$0.0129 net** (gross 0.699836 WCRO = $0.02276, one-tx gas $0.00984) | LIVE same code path (identical old MC runtime hash); fork-proven at 113833000 | `fork_sibling_flash_controls.log`, `dossier_pin_state_113650000.json` |
| TUSD/PCY(new) pair | Cronos | `0x581a1e918c9F6B009b1868b2D85d5d08E18F6aBa` | 0.0007327 TUSD / 0.16303 PCY | ~$0 | negligible liquidity; no extra exit | `live_state_pin.json` |
| Other 20 Procyon factory pairs | Cronos | factory `0x280bDa3B...` | no PCY reserve (only WCRO/USDC/WETH/etc.) | $0 | no PCY exit path | `live_state_pin.json` factory scan |
| Other chains | n/a | none | Cronos-only deployment, no bridge/OFT contract | $0 | no cross-chain sibling | lineage results, dossier address sweep |

- **Duplicate / overlap check:** `pocs/INDEX.csv` contains only EX-148 for Procyon; no EX-01…EX-83 execution report or other dossier targets Procyon/PCYAutoCompound. No overlap.
- **Cap on total:** AMM reserves (especially 0.725615 USDC and 6.092 WCRO) and 5% early-withdraw fee cap all extraction; both new and old vaults together max <$0.60 gross.

## 7. Timing, locks and maturity

- **Best execution window:** now — `pendingPCY` 222,152.55 is already accrued and unclaimed at pin; anyone could harvest/deposit first, so window is fragile. No epoch/gate needed.
- **Locks >24h:** immediate `withdraw` applies 5% fee (`withdrawFee=500` if `< lastDepositedTime + 604800`), no lock; attacker can exit immediately. Alternative wait 7 days avoids 5% fee but only adds ~$0.0125 max gross (to $0.590) and locks capital; not material and not required.
- **Dated calendar (T0 = execution block):** T0 swap WCRO→PCY + approve + vault.deposit (same block/next blocks; EOA txs); T0+1–3 blocks vault.withdraw; T0+3–5 blocks sell PCY to both pairs; T0+5–10 blocks bridge USDC/CRO to Ethereum (Relay ~4 s) or retain on Cronos. Maturity: none (0 days). No gate to manufacture; no watch period.

## 8. Risk assessment

| Risk | Likelihood | Impact | Mitigation | Residual |
|---|---|---|---|---|
| Smart contract: vault paused/admin changes fee, MC changed, hidden guard, rounding | L | M | Preflight checks codehash, paused, pendingPCY>0, withdrawFee=500; fork proof at pin; abort if mismatch | Low; admin EOA can pause/change fees but no gain path for us if aborted before signing |
| Smart contract: `notContract` gate / unexpected token behavior (transfer tax, fee) | L | H (for flashloan/contract approaches) | Only EOA path; fork tests verify; flashloan blocked | Atomic flashloan impossible; EOA path fork-proven |
| Market: PCY/AMM price impact and 5% early fee; liquidity caps profit | H (caps profit) | M | Small size; split sells 28–31% WCRO pair / 69–72% USDC pair; exact on-chain simulation | Max extractable ~$0.58 gross; profit stays <$5 |
| MEV/front-run: public mempool; competing EOA deposit or permissionless vault.harvest() destroys JIT; harvest callFee 1% incentivized (~$0.02) | H | M (loses setup/gas, possibly share of reward) | No verified Cronos private relay; direct/trusted RPC, small size, minimize tx count, simulate first | High residual; no guaranteed private ordering; attack may be front-run/harvested |
| Execution: multi-tx EOA sequence fails midway; gas price spike; nonce/RPC error; key handling | M | L–M | Dry-run default, codehash/state preflight, explicit broadcast env gates, key only via env; abort conditions | If deposit succeeds but withdraw fails, capital sits in vault shares (5% fee / pause risk) until retry; bounded to ~$16.28 max at optimized size |
| Bridge: LiFi/Relay route failure, fixed fee > profit, minimum/latency, USDC.e vs native | H (cost dominates) | M | Live quotes saved; fallback Crypto.com app/bridge, hold CRO/USDC on Cronos, other aggregator; never bridge without quote | Fixed fees reduce already sub-$1 net; route outage can delay/strand small amounts |
| Regulatory/legal: sanctions/KYC/allowlist unlikely for permissionless token; tax reporting | L | L | Permissionless EOA, no KYC path; keep records; no guarantee | Low; not primary blocker |
| Counterparty/admin: owner/admin EOA `0xC89C...` can pause, set fees, emergencyWithdraw; MasterChef owner is 6h Timelock | L | M | Check paused/admin; abort if changed; size tiny | Admin can freeze vault mid-sequence; cannot steal more than our tiny principal at our size |

- **Worst-case loss:** at 8 WCRO path: gas ~$0.014 + wrap/approve dust ≈ **$0.02–$0.03** if reverted before deposit; if deposit succeeds then withdraw blocked, worst-case ~principal $0.26 trapped/5%-fee-loss. At optimized 500 WCRO path ($16.28): worst-case loss of full $16.28 if vault paused permanently or PCY price collapses while held; realistic partial ~$0.8–$1.5 (5% fee + slippage) plus gas/bridge ~$0.3. Not only upside; still all below $500 budget.

## 9. Execution package

- **Files:** `broadcast/README.md` (exact commands, env names, addresses, expected output, abort conditions, explorer links, private-mempool analysis, rollback), `broadcast/run.sh` (default dry-run; chain-id/codehash/paused/pending preflight; broadcast requires `CONFIRM_BROADCAST=YES`, `ACKNOWLEDGE_NO_GO=YES_BELOW_5USD_THRESHOLD`, `PRIVATE_KEY`), `broadcast/submit.sh`, `broadcast/foundry.toml`, `broadcast/script/ProcyonJit.s.sol` (EOA sequence; dry-run cheat-funds SENDER via WCRO slot; broadcast uses `vm.startBroadcast(pk)` and requires existing WCRO), `broadcast/test/ProcyonForkVerification.t.sol` (fresh fork exploit, optimized, old-vault sibling, contract/flashswap negative controls), `broadcast/unsigned_tx.json`, `broadcast/calldata.json`.
- **Exact commands:**
  ```bash
  cd execution-campaign/reports/EX-148-procyon-pcyauto-jit/broadcast
  export RPC_URL="https://cronos.drpc.org"   # or own Cronos RPC; never put key-bearing URL in files
  export SENDER="0xYourEOA"
  ./run.sh --dry-run
  # pinned fork proof (needs archive state at block 113833000):
  forge test --match-contract ProcyonForkVerificationTest --fork-url "$RPC_URL" --fork-block-number 113833000 -vv
  # broadcast only if explicit override (not recommended, NO-GO):
  export PRIVATE_KEY="<env-only>"   # never commit/echo
  export BROADCAST_RPC_URL="https://cronos.drpc.org"
  CONFIRM_BROADCAST=YES ACKNOWLEDGE_NO_GO=YES_BELOW_5USD_THRESHOLD ./submit.sh --broadcast
  ```
- **Preflight/abort:** chain id 25, vault codehash `0x9c3516...`, MC codehash `0x33653f...`, `paused()==false`, `pendingPCY(0,vault)>0`; abort on mismatch. Default `--dry-run` ignores/unset `PRIVATE_KEY`.
- **Expected dry-run output:** preflight lines + `Script ran successfully` (`evidence/broadcast_dryrun.log`); fork test expected `test_FreshJit8WCRO` final_wcro 11.533939769640656986, final_usdc 435316, gas 927635, gross_usd_e6 550260; optimized 500 WCRO final_wcro 503.708861151491918364, final_usdc 456513, gross_usd_e6 577147; controls revert `contract not allowed`.
- **Private-mempool submission:** none documented/verified for Cronos; if ever broadcasting, use direct node/trusted RPC and accept public visibility; see §3. **Rollback/exit:** if swap buys PCY but deposit reverts, sell PCY back (loses 0.3% fee + slippage) and unwrap/keep CRO; if deposit succeeds but withdraw fails, shares remain in vault `userInfo` and can be withdrawn after unpause or after 7 days (fee-free but lock); do not send more capital. `unsigned_tx.json` steps 1–7 map to broadcast script. Explorer: `https://explorer.cronos.com/address/0x63A3F0a1DC1944FfA8C8fA7cc1F9fb212ce69E9D`, `https://explorer.cronos.com/address/0x27e85F98B48D447D0148AFeCa7b149b0E69c2c2e`.

## 10. Verdict and reasoning

- **NO-GO — category `no_go`.** Decisive verified facts: (1) maximum realisable extraction after all on-chain costs is **~$0.564**, and **$0.537** at the dossier's 8 WCRO size; both are **below the $5 GO floor**; (2) exit liquidity is only 6.092 WCRO + 0.725615 USDC (plus negligible TUSD) and caps gross at $0.5775; (3) treasury repatriation adds fixed/percentage bridge costs that consume ~$0.04–$0.28, leaving ~$0.2–$0.5 net on Ethereum (negative at dust sizes); (4) atomic flashloan is impossible due `notContract` (`contract not allowed` fork revert) and unnecessary at $0.26 capital; (5) public-mempool harvest/copycat race is real.
- **What would flip to GO:** PCY exit liquidity/AMM depth >~10× (or an external buyer willing to buy 165k+ PCY at >>spot) raising max net >$5; pending rewards scale >~10× while capital remains under $500 and bridge costs amortize; or a documented private-mempool route plus price/liquidity improvement. Not present at pin.
- **Residual caveats for parent:** old-vault sibling adds only ~$0.013 net and uses same flaw; live performanceFee/callFee are 100/100 bps (source defaults 400/25); no private Cronos relay verified; bridge quotes are indicative LiFi/Relay quotes not executed.

## 11. Evidence index

- `evidence/live_state_pin.json` — raw eth_call/eth_getCode/block header at pin 113833000 (drpc), all key reads and 22 factory pairs.
- `evidence/dossier_pin_state_113650000.json` — comparison reads at dossier pin (evm.cronos.org) including pendingPCY 221,772.593149... and code hashes.
- `evidence/fork_fresh_8wcro.log`, `evidence/fork_fresh_optimized_500wcro.log` — forge fork logs at pin 113833000 (PASS).
- `evidence/fork_sibling_flash_controls.log`, `evidence/fork_control_notcontract.log` — old-vault sibling fork proof, flash-borrower notContract revert, contract deposit revert (PASS).
- `evidence/calculations.json`, `evidence/calculations.md` — exact arithmetic, prices, bridge fees, optimization grid.
- `evidence/lifi_quotes.json`, `evidence/prices_defillama.json` — live bridge/price snapshots.
- `evidence/broadcast_dryrun.log` — dry-run script output.
- `evidence/UNVERIFIED.md` — explicit unverified items and blockers.
- (Failed transient RPC log removed; all successful logs above.)
