# EX-172 — Miner ERCX — Ethereum

**Verdict:** NO-GO · **Category:** `no_go`
**Confidence:** HIGH · **State checked at:** 2026-12-24T19:56:23Z / pinned block `26702457`
**Dossier:** `extractables/executable_now/EX-172-miner-ercx-batchwrap.md` · **Broadcast package:** `broadcast/`

## 0. TL;DR

- xMINER `0x335D87736b4693E5ED3e5C4f6C737A5a87aFA029` batch-wrap (`0x84c8a0b5`) is live and unprivileged: it mints shares valued at `N × 1e18` underlying while pulling only `N × array[i]` wei MINER when `array[i] >= _nextTokenId()`. At fresh pin `26702457`, fork execution from **5e-9 MINER dust** returns **1,052.161680375729421314 MINER net in-kind** (`evidence/fork_fresh_drain_and_state.log`).
- **Decisive blocker — there is no exit liquidity for MINER.** DexScreener returns `pairs:null`; the only two Uniswap V3 MINER/WETH pools both have `liquidity() = 0`; selling 1 MINER into the 1% pool reverts `SPL`; Quoter fails; there is no Uniswap V2/SushiSwap/Pancake pair. Nominal stale GeckoTerminal marks ($19.71 and $30.07/MINER) value the in-kind haul at ~$20,742–$31,640 but **realizable USD = $0**. Per campaign rules realizable value is $0 => **NO-GO**.
- **Live state changed vs dossier pin:** a third-party transaction at block `26696743` (`0x8cdda7fa…12857`) inflated xMINER `totalSupply` from **1,139.95** (pin `26696400`) to **243,033.96 xMINER** (212.45×) by block `26700000`/fresh pin. Backing remains 1,220.28 MINER; our fresh fork still extracts 1,052.16 MINER from dust (leaving 168.12 MINER actual / 146.41 underlying). Existing holders can unwrap their diluted shares at any time — a race risk.
- Flashloan is **not feasible**: Aave V3 Pool, Balancer V2 Vault, Morpho Blue and all Uni V3 WETH/USDC/USDT pools hold **0 MINER**; the 1% MINER/WETH pool holds 2,401.87 MINER but `liquidity()=0` so `flash()` reverts `L` (fork-proven); 0.3% pool also `liquidity()=0`. A zero-MINER attacker therefore also cannot acquire the required dust permissionlessly (`token_acquirable=false`); only an existing holder/OTC can supply 5e-9 MINER.
- All-in minimum capital = gas only **~$5.53** (33.0M gas × 0.108895347 gwei × $1,538.02/ETH) + nominal dust <$0.0000001. Expected net now **$0**; max realizable **$0**; loopability false (no realizable market). Complete guarded broadcast package and raw fork/RPC evidence included.

## 1. Dossier re-derivation against live state

- **Protocol / chain / addresses (verified live at pinned block `26702457`, hash `0xb2d226a10137ea775027584b15c5a9cfa26aa4eb34385693976981acf7c1a1ef`, timestamp `1798142183` = `2026-12-24T19:56:23Z`; raw reads in `evidence/live_state_pin_26702457.json`):**
  - MINER ERC-X `0x23CbB9F0de3258DE03baaD2BCeA4FCCC55233af0`: 19,817 B; keccak codehash `0xf1f2072c…f8a58da3` (SHA3-256 `e4539582…4c8454`, exactly dossier `code_sha3`); name/symbol MINER, decimals 18, totalSupply `10000e18`, `tokensPerNFT() = 1e18`, owner `0x2Bb152…7a1d7`, storage slot 4 (`_nextTokenId`) = **50897** (dossier 50871 at 26696400).
  - xMINER wrapper `0x335D87736b4693E5ED3e5C4f6C737A5a87aFA029`: 11,960 B; keccak codehash `0x1cf4d3c5…1c64d40e` (SHA3-256 `9c4c19a9…14ee8ff`, matches dossier); `underlying() = MINER`, `tokensPerNFT() = 1e18`, wrapFee 20, unwrapFee 20, protocolFee 50, controllerFee(0x85f02dd6) 50, owner `0x2bb152…`; no proxy/initializer found. `totalSupply() = 243033963293453601246097`; actual MINER balance `1220278650096852886429`; underlyingBalance selector `0x59356c5c` = `1209114076094321264551`; protocolFeeAccrued raw `0x2b21eb6c` = `11164574002531621878`.
  - Sibling wrappers xPepe `0xDc0fE7…b6Ac`, xAndy `0x39cae2…10b6`, xBirdDog `0x2c9c3e…c45b` and Base xAndy `0x335D87…` on Base block 74775562 all have `tokensPerNFT() = 0` and are **not vulnerable** (batch wrap mints 0 shares; only caller donation).
- **Exact bug path:** selectors `0x84c8a0b5` / `0xc6286b55` compute share minting from `array.length × tokensPerNFT()` (1e18 per element) but pull `MINER.transferFrom(msg.sender, xMINER, array[i])`. MINER's mixed ERC-X `transferFrom` treats `value >= _nextTokenId()` as ERC-20 amount (else NFT id). Passing 1,400 elements of `1_000_000` wei (>= 50,897; << 1e18) pays 1.4e-9 MINER per batch yet mints shares as if 1,400 whole NFTs had been wrapped. `0xde0e9a3e(uint256)` unwrap redeems `underlyingBalance / totalSupply` per share.
- **Fresh fork results (`evidence/fork_fresh_drain_and_state.log`, `evidence/fork_flash_and_exit.log`, `evidence/broadcast_dryrun.log`):**
  - 3 × (N=1400, element=1e6) + unwrap all from 5e-9 MINER dust: final `1052.161680380729421314 MINER` (net gain `1052.161680375729421314 MINER`), leaving xMINER actual MINER `168.116969721123465115` and underlyingBalance `146.405126983122599521`, gas 32,875,052 in test / modeled 33.0M full sequence.
  - Flash tests: Uni V3 `flash()` on both MINER pools reverts `L` (liquidity=0); sell 1 MINER into 1% pool reverts `SPL`; Quoter returns failure.
- **Difference table — dossier vs live:**

| Item | Dossier claim (pin 26696400) | Live observation (pin 26702457) | Difference / assessment |
|---|---:|---:|---|
| MINER/ xMINER code | code_sha3 e4539582… / 9c4c19a9… | SHA3-256 identical; keccak `f1f2072c…` / `1cf4d3c5…` | **Code unchanged**; dossier labeled SHA3-256 as code_sha3, not a bug |
| xMINER totalSupply | `1139.952865412253050827` | `243,033.963293453601246097` | **212.45× higher**; third-party exploit tx `0x8cdda7fa…` block `26696743` after dossier pin |
| xMINER MINER balance | `1228.728370294158020564` | `1,220.278650096852886429` | −8.45 MINER since pin |
| xMINER underlyingBalance | `1224.569081984225311165` | `1,209.114076094321264551` | −15.45 MINER |
| MINER `_nextTokenId` | 50,871 | 50,897 | +26; element 1e6 remains in ERC-20 branch |
| MINER liquidity | zero active DEX | DexScreener `pairs:null`; two Uni V3 pools `liquidity()=0`; V2/Sushi/Pancake no pair | **Unchanged / confirmed no exit** |
| Flashloan | dossier: not needed, dust only | Aave/Balancer/Morpho/Uni pools MINER=0; Uni V3 `flash()` reverts `L` | **No atomic MINER flashloan** (LP pool has 2,401.87 MINER stuck with liquidity 0) |

## 2. Cross-chain funding and repatriation (ETH treasury)

- **ETH → Ethereum (target chain):** same chain (chainId 1). No bridge or CEX needed; gas in native ETH from treasury. Gas budget at pin: `33,000,000 × 108,895,347 wei = 3.5935e15 wei = 0.0035935 ETH = $5.53` at DefiLlama ETH `$1,538.02263` (`evidence/calculations.json`). Source of dust MINER is not a market purchase; the 5e-9 MINER can only come from a pre-existing holder or OTC transfer (nominal $1e-7 at stale $19.71/MINER).
- **Ethereum → ETH (repatriation):** same chain; MINER is an Ethereum ERC-20. But there is **no DEX/bridge market**: DexScreener null, Uniswap V3 pools 0 active liquidity and selling reverts `SPL`, no V2/Sushi/Pancake pair. A pure ERC-20 transfer to an off-chain buyer lacks any observable on-chain price/volume; **OTC/CEX bid UNVERIFIED**. Therefore net repatriated realizable value is **$0**; a nominal mark ($20.7k–$31.6k) is not cash.
- **Gas-token acquisition:** ETH is native on the target chain; no acquisition needed. Fallbacks/why worse: none helpful — bridging MINER out to another chain is not possible economically because MINER has no DEX liquidity on Ethereum and no verified bridge market; an off-chain OTC buyer must be found; no on-chain route can be relied on for settlement.
- **Net after all costs:** gas ~$5.53 (if executed) + dust nominal ~$0; exit $0 => **net = −$5.53 if broadcast**, realizable extraction $0.

## 3. Private mempool / front-running

- **Ethereum mainnet private route:** submit through **Flashbots Protect** `REDACTED` (alternatives: MEV Blocker `https://rpc.mevblocker.io`, bloXroute Protect). Command pattern: set `RPC_URL` to that private endpoint and run `./run.sh --broadcast` (requires the explicit env gates in `broadcast/README.md`); equivalent `./submit.sh`. Do not use a public mempool: calldata `0x84c8a0b5` is copyable and a searcher can replicate/dilute xMINER before unwrap.
- **Copycat analysis:** the bug is atomic and stateless; any observer seeing a batch-wrap tx can copy the same `(N=1400, element=1e6)` call. If our executor performs approve + 3 batch wraps + unwrap + transfer in one tx, a copycat cannot steal the funds inside our tx, but a public-pending copycat can land ahead and dilute backing/supply; with supply already inflated 213× by a prior third party, the race is material. Use a private bundle/single tx and fresh preflight (`_nextTokenId`, underlyingBalance/MINER balance) immediately before execution. Worst-case copycat loss = gas only (~$5.53) because no principal is locked in this atomic call.

## 4. Flashloan feasibility

| Hypothesis | Provider / interface / live liquidity at pin | Fee / repayment math | Result |
|---|---|---|---|
| 1. Atomic flashloan of MINER | Aave V3 Pool `0x87870B…4E2` MINER balance **0**; Balancer V2 Vault `0xBA12…2C8` **0**; Morpho Blue `0xBBBB…FFCb` **0**; Uni V3 WETH/USDC and WETH/USDT pools **0 MINER**; only MINER pools: 1% `0xb5f2aCE1…0BF3` holds **2,401.874256823108567706 MINER** but `liquidity()=0`, 0.3% `0x6B7eE348…2E5e` holds 1 wei MINER, `liquidity()=0` | Uni V3 `flash()` requires `liquidity()>0`; fork test calls flash(5e9 wei) and reverts `L` on both pools. No other lender to repay. | **Impossible** — no MINER lender with liquidity>0; atomic flashloan not feasible (`flashloan_feasible=false`, fee $0). |
| 2. Acquisition-only flashloan | Borrow WETH from Aave/Balancer/Uni (deep: Aave aWETH 372,886.65 WETH, Balancer 1,231.08 WETH) and buy MINER on DEX | No buy/sell market: both MINER pools `liquidity()=0`; DexScreener null; no V2 pair; Quoter fails | **Impossible** — WETH flashloan cannot acquire MINER; cannot repay conversion in MINER terms. |
| 3. LP / receipt / PT token flashloan | xMINER is an ERC-20 wrapper but has no lending/flash market; third-party holders (e.g. tx `0x8cdda7fa…` transferred 202,623.89 xMINER) are EOAs/contracts, not flash lenders; no xMINER DEX pool | No provider/interface/liquidity; flash amount cannot be sourced | **Not feasible**. |
| 4. Flashloan + collateralized loop | No MINER collateral market (Aave/Morpho/Euler MINER balance 0; no oracle/borrow market found); deposit is dust 5e-9 MINER | Principal needed = 5e-9 MINER; no loop; gas $5.53 dominates | **Not feasible / unnecessary** as loop; no flash collateral. |
| 5. Cross-chain / non-atomic | Exploit is atomic on Ethereum; no bridge needed; best non-atomic funding = attacker already holds 5e-9 MINER dust or receives dust from a holder (test fixture pranks owner), plus own ETH gas $5.53 | No bridge fee/slippage; dust transfer non-market; requires holder cooperation if zero balance | **Best non-atomic route**; still no USD exit. |
| 6. Final determination | `flashloan_feasible=false`, `flashloan_provider="none — Aave/Balancer/Morpho/Uni V3 WETH pools hold 0 MINER; MINER/WETH 1% pool holds 2401.87 MINER but liquidity()=0 and flash() reverts 'L'; 0.3% pool reverts 'L'" | `flashloan_fee_usd=0` | **Impossible atomically; dust pre-held/holder-only.** |

## 5. Minimum capital and loopability

- **All-in minimum capital:** gas `33,000,000 × 0.108895347 gwei = 0.0035935 ETH = $5.53` at `$1,538.02/ETH`; 5e-9 MINER dust at stale $19.71/MINER = `$9.9e-8` (effectively $0); no bridge/slippage/flashloan/lock cost. Total **~$5.53**, far below the **$500 budget** (headroom ~$494.47). Cash USD gain = $0; expected net now = $0.
- **Binding constraint:** exit liquidity (no MINER/USD market) and initial dust availability (`token_acquirable=false`: no DEX/bridge/OTC acquisition path; only existing holder transfer). Capital is not the binding constraint.
- **Loopability:** in-kind batches can technically repeat to dilute further (the 3-batch cycle left 168.12 MINER actual / 146.41 underlying; additional cycles asymptote to drain more, bounded by remaining backing), but each cycle costs gas ~$5.53 and produces illiquid MINER with $0 realizable value. Economically **not loopable** (`loopable=false`, `loops=0`); stop condition = do not execute unless a verified buyer/exit exists. Max in-kind per 3-batch cycle ≈1,052.16 MINER; repeat cycles could approach ~1,200 MINER in-kind, never realizable USD.

## 6. Maximum profit and siblings

- **Optimized size against live state:** dust input (minimum 5e-9 MINER for 3×1400 elements; each batch pays 1.4e-9 MINER); 3 batches + unwrap maximizes clean extraction per gas vs unbounded batches; fork result **1,052.161680375729421314 MINER net in-kind** (from sender-funded dust). No reason to spend more gas; max realizable USD = **$0**.
- **Nominal marks (not cash):** GeckoTerminal stale quotes `$19.7142763069` and `$30.0713631071` per MINER imply `$20,742.61` and `$31,639.94` nominal; these pools have zero active liquidity, tick `-887272`, no 24h volume, and selling reverts. They are not realizable; max_profit_usd = 0.
- **Sibling table:**

| Target | Chain | Address | TVL / liquidity | Estimated extractable | Status | Evidence |
|---|---|---|---|---:|---|---|
| xMINER (target) | Ethereum | `0x335D87…aFA029` | 1,220.28 MINER backing; no DEX | 1,052.16 MINER in-kind; **$0 realizable** | live vulnerable, fork-proven | `live_state_pin_26702457.json`, `fork_fresh_drain_and_state.log` |
| xPepe | Ethereum | `0xDc0fE7…44b6Ac` | 47,621,632.7 xPEPE supply; tokensPerNFT=0 | 0 | not vulnerable | `siblings.json`, live reads |
| xAndy | Ethereum | `0x39cae2…FD10b6` | tokensPerNFT=0 | 0 | not vulnerable | `siblings.json`, live reads |
| xBirdDog | Ethereum | `0x2c9c3e…bbc45b` | tokensPerNFT=0 | 0 | not vulnerable | `siblings.json` |
| Base xAndy | Base | `0x335D87…` at Base 74775562 | tokensPerNFT=0, underlyingBalance 1,179.31 | 0 | not vulnerable | `base_sibling_live.json` |
| Third-party xMINER exploiter tx | Ethereum | tx `0x8cdda7fa…` block 26696743 | minted/transferred ~202,623.89 xMINER | already took/diluted supply; not our profit | state-change evidence | `historical_state_change.json`, `xminer_tokentx_etherscan.json` |

- **Overlap / duplicates:** `pocs/INDEX.csv` has only **EX-172** for Miner ERCX/xMINER; grep across the 223 dossiers and prior reports found no other xMINER/MINER target. No overlap. What caps total: no exit liquidity, finite xMINER backing, gas cost > realizable value.

## 7. Timing, locks and maturity

- **No gate/lock:** batch-wrap and unwrap are permissionless and atomic in one transaction; no epoch/oracle/keeper/victim action. `maturity_days=0`, `maturity_date=""`. Best execution window = any block, but **do not execute** because USD value is zero.
- **Race/liveness:** xMINER’s backing can be drained at any time by any existing xMINER holder unwrapping, or further diluted by copycats; third-party supply inflation already occurred at block 26696743. Preflight rechecks MINER balance/underlyingBalance and `_nextTokenId`; private mempool + single tx needed if ever testing.
- **Dated calendar:** T0 = current (no wait) → preflight (codehash/nextId/backing) → atomic execute (gas $5.53) → holds 1,052.16 MINER (no exit) → repatriation impossible ($0). Nothing to wait for; waiting only risks further dilution/backing drain.

## 8. Risk assessment

| Risk | Likelihood | Impact | Mitigation | Residual |
|---|---|---|---|---|
| Exit liquidity / market: no MINER DEX/CEX market; stale nominal marks $20.7k–$31.6k not realizable | H | H | Use realizable $0; do not execute; require verified OTC/CEX bid with settlement before any action | Decisive NO-GO; nominal value illusory |
| Smart contract: code change/pause/upgrade, unknown wrapper guard | L | M | Preflight checks live keccak codehash `0xf1f2…` / `0x1cf4…`, nextId in (0,1e6), backing ≥100 MINER; abort on mismatch | Code unchanged at pin; owner fee functions possible but not needed |
| State/competition: existing xMINER holders (post 2024 exploit supply inflation) can unwrap 1,209 MINER at any time; copycats can dilute | H | M | Preflight fresh underlyingBalance/MINER balance; single atomic private tx; abort if backing <100 MINER | Race cannot be eliminated; could leave only dust/fees |
| Token acquisition: zero-MINER attacker cannot acquire 5e-9 MINER permissionlessly (no DEX/flashloan/lender) | H (from zero balance) | M | Only execute with pre-held dust from existing holder/OTC; verify source; 5e-9 MINER cost nominal $1e-7 | `token_acquirable=false`; holder cooperation required |
| Execution / gas: 33M gas costs ~$5.53; revert wastes gas; RPC/nonce errors | M | L | Dry-run fork at pin, preflight, gas estimate, Flashbots private RPC; abort on any preflight mismatch | Worst-case loss gas ~$5.53 retry |
| MEV / front-run / copycat: public mempool exposes batch-wrap calldata, third parties can copy/dilute | M | M | Private Flashbots Protect/MEV Blocker; atomic executor; submit fresh bundle | No private relay guarantee; dilution risk |
| Market/valuation/oracle: stale GeckoTerminal prices ($19.71/$30.07) use $2,324 ETH and zero-liquidity pools | H | H | Reject nominal marks; use $0 realizable; verify quote/orderbook live | Valuation misleading if relied upon |
| Counterparty/admin: MINER/xMINER owner `0x2Bb152…` can set fees/ownership; no proxy found | L | M | Preflight owner/fees/codehash; no reliance on admin cooperation | Admin could alter future calls; execution atomic |
| Regulatory / legal: OTC token classification / sanctions / KYC if off-chain buyer | L | M | Lawful jurisdiction, verified counterparty, no securities marketing; keep audit/repro purpose | OTC route unverified; no on-chain sale anyway |
| Bridge / cross-chain funding: not required (same-chain Ethereum); if off-chain buyer on another chain, bridging MINER has no market | L | L | Stay on Ethereum; no bridge; require buyer take ERC-20 on Ethereum | None on primary path; OTC transfer must be arranged off-chain |
| Worst-case loss: gas $5.53 if broadcast and no exit; if dust sourced OTC, any paid consideration at risk | M | L | Do not broadcast; cap outlay to gas + ≤5e-9 MINER; no leverage/flashloan | ~$5.53 gas; no principal beyond dust |

## 9. Execution package

- **Files:** `broadcast/src/MinerExecutor.sol` (one-shot approve + 3× batch-wrap N=1400 element=1e6 + unwrap all + transfer beneficiary; `sweep(token)` recovery); `broadcast/script/Exploit.s.sol` (preflight + dry-run + broadcast branch); `broadcast/run.sh` (default dry-run; explicit broadcast gates); `broadcast/submit.sh` (gate wrapper); `broadcast/unsigned_tx.json` (unsigned deploy/fund/attack templates); `broadcast/foundry.toml`; `broadcast/lib/forge-std/` (vendored, unlisted); `broadcast/README.md`.
- **Exact commands (copy-pasteable):**
  - Dry-run (default, no key): `cd execution-campaign/reports/EX-172-miner-ercx-batchwrap/broadcast && export FORK_RPC_URL="<Ethereum archive RPC>" && ./run.sh --dry-run`
  - Expected output (verified `evidence/broadcast_dryrun.log`): `EX172_DRY_RUN miner_profit_wei 1052161680380729421314`, `EX172_DRY_RUN xMiner_supply 243033963293453601246097`, `EX172_DRY_RUN xMiner_underlying_wei 146405126983122599521`, `complete: no transaction signed or broadcast`.
  - Broadcast (NO-GO; gate + explicit ack; never in public mempool): `export RPC_URL="REDACTED"`; load `PRIVATE_KEY` from env; `export CONFIRM_BROADCAST=YES_BROADCAST_EX-172; export EX172_ACK_NO_GO=YES_I_UNDERSTAND_NO_GO; ./run.sh --broadcast` (sender must hold ≥5e9 wei MINER dust). Equivalent `./submit.sh --broadcast` after gates.
- **Preflight checks / abort conditions (script + run.sh):** chain id 1; MINER/xMINER codehash match; `MINER` storage slot 4 in (0,1e6); xMINER MINER balance & underlyingBalance ≥100 MINER; dry-run profit >1,000 MINER; broadcast sender balance ≥5e9 wei MINER; broadcast env gates exactly set. Any mismatch reverts/aborts before broadcast. Negative-control gate abort saved in `evidence/broadcast_gate_abort.log`.
- **Private-mempool submission command:** `RPC_URL=REDACTED ./run.sh --broadcast` (or MEV Blocker `https://rpc.mevblocker.io`), with env gates above; Flashbots Protect private bundle avoids public mempool copycats.
- **Rollback / exit plan:** if deploy succeeds but dust transfer/attack fails, executor holds only dust (5e-9 MINER); owner calls `sweep(MINER)` to recover; gas is sunk (~$5.53). After successful attack, MINER is held by beneficiary on Ethereum with no on-chain exit; do not sell into zero-liquidity pools (reverts `SPL`); if no verified off-chain buyer exists, write off as in-kind and stop (max loss gas). If a buyer is arranged, transfer ERC-20 on Ethereum and settle off-chain.

## 10. Verdict and reasoning

**NO-GO (`no_go`).** The xMINER batch-wrap bug is real, live, unprivileged, and fork-proven at fresh pin `26702457`: 3 batches (N=1400, element=1e6) + unwrap yields **1,052.161680375729421314 MINER net in-kind** from 5e-9 MINER dust, leaving xMINER with 168.12 MINER actual / 146.41 underlying. However **realizable USD = $0**: DexScreener `pairs:null`, both Uniswap V3 MINER/WETH pools have `liquidity()=0`, selling 1 MINER reverts `SPL`, Quoter fails, no V2/Sushi/Pancake pair. The dossier’s nominal $21k–$32k mark overstates realizable value; realizable exit cap is $0. Flashloan is impossible (no lender with MINER and pool `flash()` reverts `L`), and a zero-balance attacker cannot acquire dust permissionlessly (`token_acquirable=false`). Min capital ~$5.53 (gas) fits $500 but expected net now = $0; max realizable = $0; maturity 0; loopable false. Also note third-party supply inflation at block 26696743 (totalSupply 1,139.95 → 243,033.96), a live race risk. What would change the verdict: a verified, liquid off-chain or on-chain exit for MINER at a real price (e.g., new DEX pool with >$10 WETH depth and quotable swap, or signed OTC/CEX bid) plus clean acquisition of 5e-9 dust; then re-run with live quotes and update profit/capital. Residual caveat: dossier’s code hashes are SHA3-256 (matching live SHA3), not Ethereum keccak codehash; code is unchanged.

## 11. Evidence index

- `evidence/live_state_pin_26702457.json` — raw batch RPC calls/code/storage/balances at pin 26702457 (MINER/xMINER/xPepe/xAndy/xBirdDog/factories/staking, lenders, DEX pools).
- `evidence/code_hashes.json` — keccak256 + SHA3-256 comparison proving code unchanged vs dossier.
- `evidence/historical_state_change.json` — pin 26696400 vs 26700000 vs 26702457, third-party tx `0x8cdda7fa…` block 26696743.
- `evidence/xminer_tokentx_etherscan.json`, `evidence/miner_tokentx_etherscan.json` — Etherscan tokentx raw histories showing supply/transfers.
- `evidence/fork_fresh_drain_and_state.log`, `evidence/fork_flash_and_exit.log`, `evidence/broadcast_dryrun.log` — Foundry fork proof of 1,052.16 MINER in-kind, flash revert `L`, sell revert `SPL`, dry-run.
- `evidence/broadcast_gate_abort.log` — negative control: broadcast aborts without env gates.
- `evidence/dexscreener_miner.json`, `evidence/geckoterminal_miner.json`, `evidence/defillama_prices.json` — live liquidity/prices (DexScreener null; Gecko stale pools; ETH $1538.02).
- `evidence/base_sibling_live.json`, `evidence/siblings.json` — Base/sibling scans and overlap check.
- `evidence/calculations.json` — exact arithmetic (gas $5.526956, nominal marks $20,742/$31,640, realizable $0).
- `broadcast/README.md`, `broadcast/run.sh`, `broadcast/submit.sh`, `broadcast/unsigned_tx.json`, `broadcast/src/MinerExecutor.sol`, `broadcast/script/Exploit.s.sol`, `broadcast/foundry.toml` — guarded package; `broadcast/lib/forge-std/` vendored unlisted.
- **UNVERIFIED blockers:** no verified off-chain OTC/CEX buyer for MINER; no verified permissionless dust source for a zero-MINER attacker; both are off-chain/unavailable by definition on current public state.
