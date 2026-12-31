# EX-427 — O2 DAO wMEMO bond — Avalanche C-Chain

**Verdict:** NO-GO · **Category:** no_go
**Confidence:** HIGH · **State checked at:** 2026-12-31T00:22:36Z / block 104491246 (hash `0xdaa572f8163bf6f682d78a9492a0f05cebec3857c8d30b59dc1fef83a903219e`)
**Dossier:** `extractables/conditional/EX-427-o2-dao-wmemo-bond-payout.md` · **Broadcast package:** `broadcast/`

## 0. TL;DR

- **Bug is live and unchanged:** `OTWOwMEMOBondDepositoryAdjustedPayout` `0x350c5a...` divides payout by `1e14`, paying **4× nominal value**, and is a `TreasuryV2` reward manager with `excessReserves() = 851,710` raw OTWO. A deposit of `212,927,000,000,000` raw wMEMO (value 212,927 raw OTWO) mints `851,708` raw OTWO, leaving 2 raw excess.
- **Fresh pin 104491246:** excess 851,710; payoutFor(212927)=851,708; payoutFor(212928)=851,712 (would revert over excess); code bytes identical at dossier pin 104476672 and fresh pin; fork reproduces the drain and caps it at 851,708.
- **Economics:** fresh fork gross `0.091467683600326582 AVAX` = **$0.5149** at on-chain WAVAX/USDC $5.6289; gas ~1,151,022 at 20.35 gwei costs 0.02340 AVAX ($0.1318) → net **$0.3830**; at 25 gwei net **$0.3529**. Break-even gas ~79.5 gwei. Max extractable is hard-capped by excess at ~$0.52 gross, **far below $5**.
- **ETH treasury route kills it:** LI.FI ETH→AVAX quote for 0.01 ETH delivers 2.80631514 AVAX ($16.02) with $0.098 bridge fees + $0.338 L1 gas = **$0.436 cost**, already larger than the entire gross and net. All-in from ETH treasury is negative.
- **Maturity:** 432,000 s (5 days) vesting → 2027-01-05T00:22:37Z if deposited at pin. Single-use drain, not loopable.
- **Verdict: NO-GO** — real permissionless leak, but max gross $0.52 / net $0.35 < $5, negative after ETH→AVAX bridge, one-shot capped by 851,710 raw excess.

## 1. Dossier re-derivation against live state

- **Chain / deployment:** Avalanche C-Chain, chainId 43114. Fresh pin **104491246**, timestamp 1798676556 (2026-12-31T00:22:36Z), baseFee 20,350,256,914 wei. Dossier pin 104476672, timestamp 1798659910 (2026-12-30T19:45:10Z), ~4.63 h earlier.
- **Deployed code:** runtime bytecode is byte-identical at dossier pin 104476672 and fresh pin 104491246 for OTWO (`0xaa2439db...`, 5,369 B, keccak `0x2dadc8d79cf47d09079bd25de7943944990c90b374493d6f69262c19d0db4025`), TreasuryV2 (`0x10c12b73...`, 13,998 B, keccak `0x3c9a6804...`), bond `0x350c5aee...` (10,532 B, keccak `0x4616fc36...`), and the pairs/router. Verified source for the bond/Treasury/token is saved in `evidence/source/` (Snowtrace/Routescan/Etherscan V2). The dossier's `o2_codehashes_pin.json` hashes for some contracts (e.g. OTWO `0xd46bdd26...`) do **not** reproduce with `keccak256(runtime bytecode)`; runtime bytes across both pins are identical, so code is unchanged and the dossier hash used a different domain.
- **Bug path in deployed code:** `Bond.deposit(amount, maxPrice, depositor)` computes `value = TreasuryV2.valueOf(wMEMO, amount) = amount * 1e9 / 1e18` and `payout = payoutFor(value) = FixedPoint.fraction(value, bondPrice()).decode112with18() / 1e14`. With `bondPrice()=2500` and `minimumPrice=2500`, payout = 4× value. The bond calls `TreasuryV2.mintRewards(bond, payout)`, which only checks `amount <= excessReserves()`, then records `bondInfo[depositor] = {payout, vesting: 432000, lastTime: block.timestamp}`.
- **Live fresh state (raw in `evidence/raw_reads_o2.json`):** OTWO totalSupply `66,002,886,987`; TreasuryV2 totalReserves `66,003,738,697`, totalDebt 0, excessReserves **851,710**; `isRewardManager(0x350c5a)=true`; `terms=(30,2500,2000,1e24,432000)`; `bondPrice()=2500`; `payoutFor(212927)=851,708`; `maxPayout()=1,320,057,739` (not binding; excess is binding); OTWO balance of bond `2,052,392`; OTWO self-held `8,573,396`; Treasury OTWO balance 0.
- **Path reachable?** Yes, permissionless, no role/signature/victim. Fork at fresh pin (`evidence/fork/O2Fresh.t.sol`, log `evidence/fork/fork_test.log`): deposit mints 851,708, excess → 2; warp 432001 s; redeem pays 851,708; swaps OTWO→gOHM→WAVAX→AVAX; 3 tests pass (exploit, over-cap revert at 212928, negative controls: attacker `mintRewards` reverts, DistributorV2 `distribute()` reverts, old V1 bond dead).
- **Difference table (dossier vs live):**

| Item | Dossier | Fresh live (block 104491246) | Difference |
|---|---|---|---|
| Runtime code | codehash file values | bytes identical at 104476672 and 104491246; keccak OTWO `0x2dadc8d7...`, TreasuryV2 `0x3c9a6804...` | unchanged; dossier hash not reproducible from runtime keccak |
| OTWO supply / excess | 66,002,886,987 / 851,710 | 66,002,886,987 / 851,710 | unchanged |
| payoutFor(212927) / price | 851,708 / 2500 | 851,708 / 2500 | unchanged |
| AVAX exit output | 0.0927571277051557 AVAX | 0.091960007171885377 AVAX | −0.000797 AVAX from pair reserve drift |
| Gross profit | 0.092264804 AVAX (~$0.511 @ $5.54) | 0.091467684 AVAX (**$0.5149** @ on-chain $5.6289) | −0.000797 AVAX; USD ~same |
| Net after gas | $0.35–$0.39 @ 20–25 gwei | $0.383 @ 20.35 gwei; $0.353 @ 25 gwei; breakeven 79.47 gwei | confirmed |
| ETH treasury bridge | excluded | ETH→AVAX 0.01 ETH costs $0.436 (fees $0.098 + L1 gas $0.338), > gross | all-in negative from ETH treasury |
| Flashloan | not required | wMEMO/OTWO zero lender balances; Aave WAVAX 10.15M (5 bps), Balancer 1,548.52 WAVAX (0 bps); 432000 s lock prevents same-tx repay | atomic flashloan impossible; on-chain capital dust |
| Sibling bonds | gOHM/LP 1×, old V1 dead | `isRewardManager=false` for gOHM/LP/old; only bond 0x350c and DistributorV2 are managers; Distributor reverts | confirmed |

- **Dossier error:** the dossier treats the attacker as already funded on Avalanche and calls this net ~$0.35–0.39. From the mandatory Ethereum treasury route, the one-way bridge cost ($0.436) exceeds the entire gross ($0.515) and net ($0.353); there is no economical path to fund or repatriate. The dossier also overstates that "capital is dust": on-chain AVAX capital is tiny (~0.024 AVAX ≈ $0.14), but fixed bridge minimum/fees dominate.

## 2. Cross-chain funding and repatriation (ETH treasury)

- **ETH → Avalanche (AVAX gas token):** LI.FI aggregator route (`evidence/bridge_quotes.json`): 0.01 ETH → **2.80631514 AVAX** ($16.0241) via LayerSwap; fees $0.098 + L1 gas $0.338 = **$0.436 total loss** (2.7% of amount). Fallback: Stargate/LayerZero AVAX pool or CEX ETH→AVAX withdrawal (fixed withdrawal fee + KYC), or swap ETH→USDC on Ethereum then Across/Stargate USDC→Avalanche and swap USDC→AVAX on Trader Joe WAVAX/USDC pair `0xf4003f4e...`. Gas token is AVAX; there is no way to acquire AVAX for less than the ~$0.44 fixed cost at this size.
- **Avalanche → ETH:** LI.FI AVAX→native ETH quote at 0.01 and 0.1 AVAX returned HTTP 404 on 2026-12-31 (**UNVERIFIED for direct AVAX→ETH**). Fallback: swap AVAX→USDC on Trader Joe WAVAX/USDC, bridge USDC Avalanche→Ethereum via LI.FI/Across/Stargate (fixed fee + gas), or CEX AVAX→ETH (KYC, fixed withdrawal). Because gross is $0.515 and the funding leg alone is $0.436, no exit route can make this positive.
- **Net repatriated value:** **negative** (gross $0.515 − gas ~$0.132-$0.147 − funding bridge $0.436 − any exit cost <0). Even with zero bridge cost, net at 25 gwei is $0.353 < $5.

## 3. Private mempool / front-running

- Avalanche C-Chain has **no documented Flashbots Protect or MEV Blocker bundle relay**. Use your own/dedicated node or private RPC endpoint via `PRIVATE_RPC_URL` and submit the deposit as a single atomic tx. `broadcast/submit.sh` is guarded and uses `PRIVATE_RPC_URL` when set.
- Copycat analysis: the only contested resource is the shared `excessReserves=851,710`. A searcher seeing a pending deposit can front-run with its own deposit and drain the excess first, causing our `mintRewards` to revert. The tx is atomic and cannot be partially stolen, but the opportunity can be sniped. With a max gross of $0.52 this is not worth defending; NO-GO.

## 4. Flashloan feasibility

Mandatory hypotheses tested with live balances (`evidence/flashloan_lenders.json`) and fork negative controls:

1. **Atomic flashloan of required asset:** **IMPOSSIBLE.** wMEMO and OTWO have zero Aave V3 / Balancer / UniV3 pools or balances (`wMEMO.balanceOf(AaveV3Pool)=0`, `BalancerVault=0`; OTWO both 0; Uniswap V3 wMEMO/WAVAX fee 100/500/3000/10000 pools all `0x0`). Aave V3 Avalanche has 10,154,324.18 WAVAX liquidity at 5 bps (`FLASHLOAN_PREMIUM_TOTAL=5`); Balancer Vault has 1,548.52 WAVAX at 0 bps (`getFlashLoanFeePercentage=0`). Even if WAVAX is flash-borrowed to buy 212,927e9 wMEMO, the bond payout is locked for `vesting=432000 s` (5 days); `redeem` before vesting cannot release OTWO, so no same-tx repayment path exists.
2. **Acquisition-only flashloan:** **IMPOSSIBLE** for the same reason — the acquired wMEMO is deposited and the OTWO payout is locked in `bondInfo` for 5 days; borrowing just enough for wMEMO cannot be repaid from exit proceeds in the same transaction.
3. **LP/receipt/PT token flashloan:** **NOT APPLICABLE** — the bond's principle is plain wMEMO; no LP/receipt/PT token is involved or borrowable.
4. **Flashloan + collateralized loop:** **NOT APPLICABLE** — no collateralized lending/borrowing venue for wMEMO/OTWO on Avalanche (Aave reserves absent), and the 5-day vesting prevents an atomic loop.
5. **Cross-chain / non-atomic substitute:** Best route is own-capital non-atomic: on-chain capital is dust (`0.000492323571558795 AVAX` wMEMO + ~0.0234 AVAX gas ≈ **$0.14** at 20.35 gwei), but bridging that from ETH costs ~$0.44 (LI.FI quote above), exceeding gross $0.515 and net $0.353. Economically impossible from the ETH treasury.
- **Final determination:** **impossible for atomic flashloan** (5-day vesting lock + zero wMEMO/OTWO lender liquidity); **capital dust on-chain** (~$0.14, flashloan unnecessary) but **negative all-in after ETH bridge**. Recorded in verdict: `flashloan_feasible=false`, `flashloan_fee_usd=0`.

## 5. Minimum capital and loopability

- **On-chain minimum:** 0.000492323571558795 AVAX wMEMO purchase + ~0.02340 AVAX gas at 20.35 gwei (1,151,022 gas incl. 9×21k intrinsic and 50k calldata buffer) = 0.02389 AVAX ≈ **$0.1345**; at 25 gwei 0.02924 AVAX ≈ $0.1646. Fits the $500 wallet budget trivially but is **all-in negative** after the ~$0.44 bridge/fixed cost from Ethereum.
- **$500 budget:** fits on-chain, but irrelevant to the NO-GO. Effective ETH-treasury funding minimum per LI.FI quote is 0.01 ETH ($16.15) plus $0.294 L1 gas, whose fee/round-trip loss exceeds the entire extractable value.
- **Loopability:** **not loopable.** The hard cap is `TreasuryV2.excessReserves = 851,710` raw OTWO. `payoutFor(212927)=851,708` leaves 2 raw; `payoutFor(212928)=851,712 > excess` reverts (fork-proven). After the single deposit, excess=2 and no other reward manager can replenish it: gOHM/LP/old bonds `isRewardManager=false`; DistributorV2's next reward 99,004,330 raw > excess so `distribute()`/`rebase()` revert. Deposits into 0x350c itself burn excess. Loops = 0 (one-shot only), profit per loop ≤$0.52 gross, no decay curve beyond zero.

## 6. Maximum profit and siblings

- **Optimized size against live state:** the maximum clean deposit is `value=212,927` raw OTWO → wMEMO `212,927,000,000,000` raw (0.000212927 wMEMO) → payout **851,708 raw OTWO** (not 851,710 because payout=4×value and value must be integer; 851,710/4=212,927.5). Fresh fork exit: 851,708 OTWO → 144,547,635,731,972 raw gOHM → 91,960,007,171,885,377 wei WAVAX = 0.091960007 AVAX; minus 0.000492324 AVAX purchase = **0.091467684 AVAX gross** ($0.5149). Net after ~1.15M gas at 20.35/25 gwei: **$0.383 / $0.353**. Break-even gas price = 0.091467684 / 1,151,022 = **79.47 gwei**. Max net before bridge **$0.383** (at basefee); max gross $0.515.
- **Sibling table:**

| Target | Chain | Address | TVL/liquidity or cap | Estimated extractable | Status | Evidence |
|---|---|---|---|---|---|---|
| wMEMO bond 0x350c5a | Avalanche | `0x350c5aEe79679E239f670ca1A5E695C78329979b` | excess 851,710 raw OTWO; payout cap 851,708 | $0.515 gross / $0.383 net (max) | **ACTIVE** but <$5 & bridge-negative | raw_reads_o2.json; fork_test.log |
| gOHM sibling bond | Avalanche | `0x1f309b4834F02dEFAF52BE3b74D086324899De8e` | 1× payout; isRewardManager false | $0 | dead for excess | raw_reads_o2.json |
| LP sibling bond | Avalanche | `0x35e6506d19eeae0c1564ea3fba7749c53f34aa21` | 1× payout; isRewardManager false | $0 | dead for excess | raw_reads_o2.json |
| Old wMEMO bond | Avalanche | `0x0b789992b27a5D11F861bA541Bb6844DF08839c7` | TreasuryV1; role false; V1 not OTWO vault | $0 | dead | fork negative controls |
| DistributorV2 | Avalanche | `0x740C516AEbF23D3A4A3D743275F9EBf25585f92F` | next reward 99,004,330 raw > excess 851,710 | $0 | reverts distribute/rebase | fork negative controls |
| Other chains | — | OTWO/bond | no code on Optimism/Base/BSC; Ethereum/Polygon RPC checks 403/401 UNVERIFIED | $0 | no known deployment | siblings_extra.json |

- **What caps total:** 851,710 raw OTWO excess in TreasuryV2 (not `maxPayout=1,320,057,739`, which is 2% supply). No other bond can mint against excess; Distributor is blocked by its own reward size. Overlap: only EX-427 in `pocs/INDEX.csv`; no prior EX-01..EX-416 report matches these addresses/protocol (grep).

## 7. Timing, locks and maturity

- **Best execution window:** none economically; if it were executed, deposit anytime while excess=851,710 and `isRewardManager` true; gas should be ≤79 gwei.
- **Lock:** `bondInfo.vesting=432000 s` (5 days). Deposit at fresh pin ts 1798676556 → redeem earliest **1799108557 = 2027-01-05T00:22:37Z**. Any `redeem` before vesting pays only vested fraction (0 at t0); cannot shorten (no transferable bond receipt, no early-exit function in 0x350c source).
- **Dated calendar:** T0 2026-12-31T00:22:36Z deposit (0.0005 AVAX wMEMO) → 432,001 s vest → 2027-01-05T00:22:37Z redeem + swaps → AVAX exit; bridge back to ETH negative. Gate depends on no one else draining excess first.
- Explorer: https://snowtrace.io/address/0x350c5aEe79679E239f670ca1A5E695C78329979b

## 8. Risk assessment

| Risk | Likelihood | Impact | Mitigation | Residual |
|---|---|---|---|---|
| Market: absolute value capped at 851,710 raw OTWO (~$0.515 gross) and gOHM/WAVAX pair reserves drift (fresh gross 0.09147 vs dossier 0.09226 AVAX) | H | H | Forgo; arithmetic shows max <$5 even at zero gas | H |
| Smart contract: another actor drains excess first (`mintRewards` reverts) or bond/reward-manager config changes | M | H | Monitor `excessReserves`/`isRewardManager`; atomic deposit; still no value worth defending | H |
| Execution: gas above break-even 79.5 gwei or RPC/calldata overhead | M | H | Pinned basefee 20.35 gwei, gas 1.15M; at 25 gwei net $0.353; above 79.5 gwei loss | M |
| Bridge: ETH→AVAX LI.FI/LayerSwap fee $0.098 + L1 gas $0.338 = $0.436 > gross $0.515; repatriation route UNVERIFIED (404) | H | H | Do not execute; even zero-cost AV→ETH funding leaves net $0.35<$5 | H |
| MEV/front-running: copycat sees deposit and drains excess first; no Flashbots/MEV Blocker relay on Avalanche | M | M | Own/private RPC, single atomic tx; NO-GO makes moot | L |
| Counterparty/admin: deployer EOA owns bond/Treasury; can pause/change policy (no pause found, but owner can `pushManagement`/set terms); distributor next reward 99M raw | L | M | Verified at pin; no privileged dependence in path; NO-GO | L |
| Token behavior: OTWO 9 dec, wMEMO 18 dec; no fee-on-transfer/blacklist found; OTWO vault=TreasuryV2 | L | L | Fork-tested exact transfer/swap; code verified | L |
| Regulatory/legal: reserve-currency token on Avalanche, no KYC in route; tiny value | L | L | No execution; not a securities action at this size | L |

- **Worst-case loss:** on-chain ~$0.14 capital + gas (~$0.13), or ~$0.44 if funded from Ethereum without recovering; if deposit succeeds and exit pair stalls, wMEMO spent (~$0.003) and gas (~$0.13) lost, bond payout can be redeemed later. No leverage/flashloan loss.

## 9. Execution package

- `broadcast/script/O2Ops.s.sol` — Foundry script, `vm.startBroadcast(vm.envUint("PRIVATE_KEY"))`, `ACTION=DEPOSIT` / `ACTION=REDEEM`, chainId 43114 assertion, preflight checks (reward manager, excess≥851,708, payoutFor, price, vesting). `broadcast/README.md` has copy-paste commands, env var names (`RPC_URL`, `PRIVATE_KEY`, `ACTION`, `SIM_WARP_TS`, `SIM_FUND`, `BROADCAST`, `CONFIRM_BROADCAST`), addresses, expected output, abort conditions, explorer links, private-mempool route and rollback.
- `broadcast/run.sh` — dry-run by default (`forge script ... --fork-block-number 104491246 --skip-simulation`); live requires `BROADCAST=yes` + `CONFIRM_BROADCAST=I_UNDERSTAND_EX427_IS_NO_GO`, refuses SIM_WARP_TS/SIM_FUND.
- `broadcast/submit.sh` — guarded single-tx helper via `PRIVATE_RPC_URL` if set.
- `broadcast/unsigned_txs.json` — unsigned templates (placeholder `0x000...bEEF`, operator must regenerate via script; never signed by agent).
- `broadcast/foundry.toml` — solc 0.8.26 viaIR; out/cache in `/tmp`.
- **Simulation/fork evidence:** `evidence/fork/fork_test.log` (fresh fork 3 tests pass); `evidence/broadcast_dryrun_o2.log` (script dry-run exit 0, trace: buy wMEMO 212,927e9, mintRewards 851,708, excess→2).
- **Rollback/exit plan:** if deposit reverts no state change; if deposit lands, payout 851,708 is fixed to depositor and redeems after 432000 s; if exit pair moves, swap via router/other pair or hold dust. Loss bounded at purchase+gas (~$0.14). Never submit on public mempool without private/own RPC due to excess snipe.

## 10. Verdict and reasoning

**NO-GO / no_go.** Decisive verified blockers:
1. Hard cap `TreasuryV2.excessReserves = 851,710` raw OTWO → max clean payout 851,708 raw OTWO; fresh fork gross only **0.091467684 AVAX = $0.5149**, net after gas **$0.353–$0.383**, below the $5 threshold. `payoutFor(212928)` reverts over cap; no other reward manager can replenish excess.
2. ETH treasury route: live LI.FI ETH→AVAX quote costs **$0.436** (fees $0.098 + L1 gas $0.338) on 0.01 ETH, greater than the entire gross $0.515 and net $0.353; direct AVAX→ETH route quote returned 404 (UNVERIFIED), so repatriation cannot be assumed free. Even with zero bridge, net still <$5.
3. 5-day vesting lock (432,000 s) and one-shot drain; not loopable. Atomic flashloan impossible (5-day lock; zero wMEMO/OTWO lender liquidity); on-chain capital is dust but bridge cost dominates.
- **What would change the verdict:** a large new OTWO deposit into TreasuryV2/excessReserves > ~$5/price × 4 while 0x350c remains 4× mis-scaled (e.g. excess ≥ ~17M raw OTWO at current OTWO price) with gas ≤79 gwei and a cheap ETH↔AVAX route; or another sibling bond discovered with same 4× scale and >$5 cap. None holds at block 104491246.
- **Residual caveats:** dossier codehash values don't match runtime keccak (runtime bytes match across pins); direct AVAX→ETH quoted route UNVERIFIED (LI.FI 404); multiplication of values uses on-chain WAVAX/USDC $5.6289 vs LI.FI implied $5.71 (gross still <$0.53 either way).

## 11. Evidence index

- `evidence/pin_block.json` — fresh Avalanche block 104491246 header (hash, timestamp, baseFee).
- `evidence/raw_reads_o2.json` — 170+ raw `eth_call` reads at block 104491246, decoded selectors, balances, terms, payoutFor, pair reserves, Aave/Balancer balances, code bytes/keccak, dossier-pin code comparison, gas price.
- `evidence/economics_o2.json` — exact prices, profit, gas, net, breakeven gas.
- `evidence/dossier_pin_vs_fresh.json` — dossier-vs-live difference table.
- `evidence/bridge_quotes.json` — LI.FI quotes (ETH→AVAX 0.01/0.05, AVAX→ETH 404, plus Omicron routes).
- `evidence/flashloan_lenders.json` — Aave V3/Balancer/Uniswap V3 lender balances and fee bps, all flashloan hypotheses.
- `evidence/siblings_overlap.json`, `evidence/siblings_extra.json` — sibling bonds, other-chain checks, duplicate/overlap check.
- `evidence/source/O2Bond_wMEMO.sol`, `O2TreasuryV2.sol`, `O2Token.sol`, `O2Staking.sol`, `O2DistributorV2.sol` — verified source fetched from explorer.
- `evidence/fork/O2Fresh.t.sol`, `foundry.toml`, `fork_test.log` — fresh-pin fork proof (3 tests pass, exploit + over-cap revert + negative controls).
- `evidence/broadcast_dryrun_o2.log` — guarded broadcast dry-run exit 0 at pin 104491246.
- **UNVERIFIED:** direct AVAX→native ETH crash/exit quote (LI.FI HTTP 404 for 0.01 and 0.1 AVAX); Ethereum/Polygon other-chain bytecode checks returned HTTP 403/401 (dossier recon says Avalanche-only deployment).
