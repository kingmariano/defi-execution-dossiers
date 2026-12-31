# EX-13 — P2PB2B / GovernorPACT — Ethereum + BSC

**Verdict:** NO-GO · **Category:** `no_go`
**Confidence:** HIGH · **State checked at:** 2026-12-22T00:25:00Z (ETH pin 26,682,326 / BSC pin 140,736,110; re-confirmed ETH 26,682,522 at 01:03Z and BSC fork 140,739,226)
**Dossier:** `extractables/conditional/EX-13-p2pb2b-governance-flash-vote.md` · **Broadcast package:** `broadcast/`

## 0. TL;DR

The GovernorPACT same-block flash-vote bug is **real and still present** on deployed bytecode (identical code hash on Ethereum and BSC): `_propose()` sets `startBlock = block.number` and `_castVote(proposer, id, true)` reads `getPriorVotes(proposer, block.number)`, so same-block flash-swapped PACT counts toward quorum and remains in `proposal.forVotes` after repayment. The dossier's headline economics do **not** survive live state:

- **Ethereum 60,000,000 PACT treasury** (TeamPool 50M + BasePool 10M, paper ~$88,969 at the stale DEX print) is **not acquirable**: the default proposal needs 1.3M PACT prior-block threshold and 5.2M PACT quorum, while **all ETH DEX PACT liquidity is 48,805.54 PACT** (44,703.80 PactSwap + 4,101.75 UniswapV2) and there is no PACT lending/flash market. Even if 5.2M PACT were magically bought at the DEX print ($7,710.68), selling 60M PACT into all ETH DEX liquidity returns at most ~$72.31 gross → **net ≈ −$7,638** before gas. P2PB2B's website still serves a June-2023 maintenance page; no live CEX/OTC route is observable.
- **BSC residual cycle** is live and reproduced on fork at block 140,739,226: threshold `2,903,601.409 PACT` bought with 0.03 WBNB, 7.6M PACT flash-swapped from the PactSwap pair, proposal 12 recorded **forVotes 10,503,601.409 PACT ≥ quorum 9,958,271.4**, drained **1 PACT + 0.001 BNB**, sold PACT back. Full-cycle net after deployment+gas = **+0.000447257 BNB ≈ $0.20** (one-shot, before any ETH↔BSC bridge cost). This is below the **$5** NO-GO threshold and non-loopable.

**Net USD now: +$0.20 on BSC (before bridge; after any cross-chain bridge ≤$0.20 and likely negative). Max net: $0.20. Minimum on-chain capital: ~$13.29 (0.03 BNB + gas); all-in from ETH treasury ~$14.29 with bridge allowance. Decisive blocker: profit <$5, plus ETH treasury cannot be acquired/exit economically.** NO-GO.

## 1. Dossier re-derivation against live state

### Contracts and code identity
All runtime code sizes and keccak hashes were read at the pinned blocks (`evidence/live_reads_raw.json`):

| Role | Address (same ETH/BSC) | Runtime size | Code hash (ETH = BSC) |
|---|---|---:|---|
| GovernorPACT | `0x13c674c7F56232592c19E5fBBa345b8D3A9DC99f` | 12,609 B | `0x4bbf21fabf59d5c1745535e90413927417d80f4dde97a885564c0cccf0bd7b7c` |
| PACT token | `0x66e7CE35578A37209d01F99F3d2fF271f981F581` | 9,202 B | `0xbc5cf1635e7a0970ff9e6d2a75fce6e1e226a7c9698057876c29e4e94842e916` |
| TeamPoolPACT | `0x3d16dF5a174D86F036ba31f43292C2496BB764Ac` | 2,636 B | `0xa3049c747c8920db3626a753e27d3b7bb690d5df273c762b03fc3f1c61334bb2` |
| PactBasePool | ETH `0x67b8a88106A225903974ba70FA8DfB2eEe5b1d63` / BSC `0x8704F0CF62F86426fc6a640DaAeCc065a609a5Fa` | 6,466 B | `0x224f2f3dec5302ab3e5e8056c940bdc0d2db5bc5748ea48a6f0efb1bb99465e1` |
| PACT pair | ETH `0x78A84Be0fdA4FC6c94F2e927F417432eF9F53882` / BSC `0x645C3f33b357b5E67D546a10715C90C562556090` | 8,925 B | `0xcb6e27157e3b…` (same code) |

Deployer `0x780DCED4BE7d863a8713F592f945E4c19F74A2f0` remains at ETH nonce **61** and BSC nonce **142** (dormant; last known activity 2021 per dossier). No proxy/upgrade/pause exists on GovernorPACT.

### Bug path in deployed code (source matches verified recon)
`AbstractGovernor.sol`:
- `_propose()` (lines ~180–241): threshold check uses `_token.getPriorVotes(_msgSender(), block.number - 1) > proposalThreshold(votingSettingsId)`; then `uint startBlock = block.number; ... _castVote(newProposal.proposer, newProposal.id, true);`
- `_castVote()` (lines ~359–377): `uint256 votes = _token.getPriorVotes(voter, proposal.startBlock);` — because `startBlock == block.number`, a PACT balance/checkpoint received earlier in the same transaction/block is included. `proposal.forVotes` stores that number; repaying the flash loan later in the same tx only overwrites the current-block checkpoint, not `forVotes`.
- Secondary bug still present: `execute()` skips `proposal.executed = true` when `isMultiExecutable` (lines ~243–263); no live unexpired succeeded multi-executable proposal exists (all ETH proposals 1–3 are Executed; BSC proposals 4–9 are Canceled/Expired; 10–11 Executed; none are multiExecutable).

### Live state reads (raw in `evidence/live_reads_raw.json`)
Pinned **ETH block 26,682,326** (hash `0xc76d86c8…63220a`, timestamp 1797899015): `_proposalCount = 3`; `totalSupply = 130,000,000 PACT`; voting settings 0 = `(true, 17280, 86400, 10, 25, 100)`, threshold 0 = `1,300,000 PACT`, quorum 0 = `5,200,000 PACT`; settings 1/2 threshold `6,500,000`, quorum `26,000,000`. Allowed targets = `[GovernorPACT, PACT, PactSwapFactory, PactBasePool, FarmPACT, PactSwapRouter]` (**TeamPool not allowed**). TeamPool PACT = `50,000,000e18`; BasePool PACT = `10,000,000e18`; PACT pair reserves = `44,703.795349559278527145 PACT / 66.287854 USDT`; TeamPool owner = GovernorPACT; `getPriorVotes(GovernorPACT, pin-1) = 50,000,000 PACT`; `getPriorVotes(deployer, pin-1) = 39,802,706.36 PACT`; TeamPool releases all four `12.5M` buckets are unlocked.

Pinned **BSC block 140,736,110** (hash `0x486acc5f…4bf83f`, timestamp 1797898964): `_proposalCount = 11`; `totalSupply = 248,956,784.999999999999471558 PACT`; settings 0 = `(true, 64800, 324000, 10, 25, 100)`, threshold 0 = `2,489,567.849999999999994715 PACT`, quorum 0 = `9,958,271.399999999999978862 PACT`; allowed targets = six ETH targets **plus TeamPool**; TeamPool PACT = **0**; BasePool PACT = **1e18 (1 PACT)**, BasePool native balance = **1e15 (0.001 BNB)**; BasePool governance = GovernorPACT; `_oracleAddress = 0xB6d797D92aD03524f75a06Ef9e7E0101290a4FF3` (malicious constant-price oracle from historical proposal 6); BSC pair reserves = `38,145,985.858938983087550401 PACT / 0.363031825105238879 WBNB`; `getPriorVotes(GovernorPACT, pin-1) = 0`; TeamPool owner = GovernorPACT.

### Is the bug still present / reachable?
Yes. Both chains are live, contracts unchanged, threshold/quorum/status readable, and the BSC fork test at block 140,739,226 executed the flash-type proposal:
- `buyPact(0.03 BNB)` → `2,903,601.409026115320760022 PACT` delegated; `getPriorVotes(attacker, N) > threshold`.
- Flash-swapped **7,600,000 PACT** from pair `0x645C…`; inside callback `createDefaultPropose` succeeded; **forVotes = 10,503,601.409026115320760022 PACT ≥ 9,958,271.4**; remaining PACT balance after repayment `2,880,732.803208662963688808`.
- After simulated voting period (`vm.store` on proposal 12 `endBlock` only; no code change), `state = 3 (Succeeded)`; `execute()` + `changeEthToToken(1 wei)` drained `1e18 PACT wei` and `999999999999999 BNB wei`; `sellAllPact()` unwound to BNB. See `evidence/fork_bsc_full_cycle.log`.

ETH negative controls at block 26,682,520 (`evidence/fork_eth_negative_controls.log`): **PASS** — total DEX PACT `48,805.542132273459246020 < 1,300,000`; flash-swap of 1.3M PACT reverts; zero-vote `createDefaultPropose` reverts; TeamPool not allowed; TeamPool 50M / BasePool 10M intact; Governor has 50M delegated votes.

### Difference table

| Dossier claim | Live observation | Difference / verdict impact |
|---|---|---|
| BSC run at block 140,577,700; PoC net ≈ +$0.33 after gas | Fork at pin 140,736,110 / fork 140,739,226: same bug; full cycle incl. deploy gas net **+0.000447257 BNB ≈ $0.20** (BNB $440.77) | Still positive but smaller; **<$5 threshold**, one-shot. Dossier mis-sized round-trip slippage/flash fee; exact fork result authoritative. |
| BSC pair 38.27M PACT / 0.362 WBNB at dossier pin | Live 38,145,985.8589 PACT / 0.363031825 WBNB at 140,736,110 (same at 140,739,226) | ~124k PACT / 0.001 WBNB trade occurred; order of magnitude unchanged; net still $0.20. |
| BSC BasePool 1 PACT + 0.001 BNB; TeamPool 0 | Unchanged (1e18 PACT, 1e15 BNB, TeamPool 0) | No one drained it; residual remains. |
| ETH TeamPool 50M / BasePool 10M intact; PACT/USDT pair 44,703.795 / 66.287854 | Unchanged at 26,682,326 (and 26,682,520); TeamPool owner=Governor; TeamPool not allowed | Confirmed. |
| ETH attack needs ~$7,710 for 5.2M PACT at $0.0014828 print plus 1.3M threshold; "can sell most after proposal" | **Cannot acquire on-chain**: total ETH DEX PACT is 48,805.54 (<1.3M threshold, <5.2M quorum); no PACT lender/flash source; P2PB2B site is a 2023 maintenance page; even at print, 5.2M costs $7,710.68 while 60M PACT DEX exit returns ≤$72.31 gross | Dossier's "capital gate" understates a **hard liquidity/exit gate**; ETH net if acquired at print ≈ −$7,638. |
| Dossier says "PACT/USDT pair holds 66.29 USDT; DEX-realizable only ~$50–70 net" | Confirmed and quantified: PactSwap 66.24 + UniswapV2 6.07 = **$72.31 gross upper bound** for 60M PACT (before 0.3% fees/slippage) | Reinforces NO-GO. |
| No ETH liquidation of TeamPool without second proposal | Confirmed: TeamPool not allowed target; one default proposal could self-call `addAllowedTarget`/`setGovernance`/nested `createFastPropose` (Governor has 50M delegated votes), so 1 default proposal (17280 blocks ≈57.6h) + 1 fast proposal (240 blocks ≈48min) = ~58.4h total; still needs 5.2M PACT held | Timing gate >24h; capital/liquidity gate decisive. |
| Deployer dormant, 39.8M delegated votes could veto | Still nonce 61 ETH / 142 BSC; `getPriorVotes(deployer, pin-1) = 39,802,706.36 PACT` from custody `0x03fe…`; no on-chain activity observed | Whale veto risk remains unresolvable; live whale can outvote 5.2M during 57.6h public voting. |

## 2. Cross-chain funding and repatriation (ETH treasury)

**Ethereum native path (treasury chain, no bridge):** No ETH→chain or chain→ETH conversion is needed for the on-chain side. The blocker is PACT acquisition: to create a default ETH proposal need `>1.3M PACT` at block N−1 and `≥5.2M PACT` at block N (quorum); to create a fast proposal need `>6.5M` prior and `≥26M` quorum. Buying on ETH DEX is impossible at size: total PACT in ETH DEX = 48,805.54 (`PactSwap` 44,703.80 + `UniswapV2` 4,101.75), and no lending/liquidity pool supplies PACT. If an off-chain/OTC seller could provide 5.2M PACT at the print price, cost = `5,200,000 × 0.00148282385 = $7,710.68` + gas (~$0.15 for ~2M gas at 0.052–0.08 gwei) > $500 budget (shortfall **$7,210.68**). Exit: selling the 60M extracted PACT into both ETH DEX pools returns at most `66.287854×60M/(44,703.795+60M) + 6.071999×60M/(4,101.747+60M) ≈ $66.24 + $6.07 = $72.31` gross before 0.3% fees; convert USDT→ETH on Uniswap V3/Curve costs ~$0.05–0.30. Net at best **≈ −$7,638** even if PACT were acquired at print; with **no on-chain acquisition source** and P2PB2B still serving a 2023 maintenance page (`https://p2pb2b.com/`, HTTP 200, 8,614 bytes, `Date.UTC(2023,05,30)` maintenance template; `evidence/bridge_exit_checks.json`), the path is not executable.

**ETH → BSC (for the residual BSC cycle):**
- Primary: Stargate V2 (LayerZero) USDC pool, Ethereum USDC → BSC USDC; then swap ~$0.50–1.00 to BNB on PancakeSwap V2 Router `0x10ED43C718714eb63d5aA57B78B54704E256024E` to obtain gas token and the 0.03 BNB buy principal. Estimated protocol + gas fee ~$0.10–1.00 (exact live quote **UNVERIFIED**), time 1–5 min, min ~$1–5; failure modes: bridge/oracle pause, USDC depeg, slippage, route liquidity. Fallback: Binance CEX deposit ETH → withdraw BNB on BEP20 (KYC, 5–15 min, min withdrawal ~0.005–0.01 BNB).
- **BSC → ETH:** sell drained 0.001 BNB → USDC on PancakeSwap V2 (0.25%), bridge BSC USDC → Ethereum USDC via Stargate V2, optionally USDC→ETH; fees 0.25% + bridge ~$0.10–1.00 + Ethereum gas exceed the $0.44 BNB drain in most cases; minimum bridge/dust limits may reject ~$0.44. Fallback: Binance CEX BNB BEP20 deposit → ETH ERC20 withdrawal (KYC/min) or retain BNB on BSC.
- **Net repatriated value:** on-chain BSC cycle net `+$0.197`; subtract any bridge/CEX cost (≥$0.10–1.00 round-trip) → **≤ $0.20 and likely negative**; do not bridge dust for this cycle.

## 3. Private mempool / front-running

**Ethereum (if an ETH path existed):** use **Flashbots Protect RPC** (`REDACTED`), **MEV Blocker** (`https://rpc.mevblocker.io`) or **bloXroute** as `RPC_URL`; private single tx via `cast send --rpc-url "$PRIVATE_RPC"` / `forge script ... --rpc-url "$PRIVATE_RPC" --broadcast`, or atomic bundle via Flashbots Relay `eth_sendBundle` to `https://relay.flashbots.net` (also Titan/bloXroute builders). Public mempool would let a searcher copy the proposal or the 5.2M PACT acquisition. A copycat needs the same prior-block threshold (1.3M PACT) and quorum (5.2M), so cannot steal your proposal after creation, but the dormant deployer `0x780d` holding 39.8M delegated votes can vote against during the 57.6h voting period; private submission only hides the proposal until included, not the 2.4-day vote. No private-mempool mitigation exists for the whale veto.

**BSC (residual cycle):** BSC has no canonical private mempool; public RPC submission is validator-visible/front-runnable. Name exact route: **bloXroute BSC BDN private RPC** (env `BLOXROUTE_BSC_RPC`, keyed URL never written to files) or NodeReal/48Club private bundle endpoint; example `cast send "$ATTACKER_ADDRESS" --data ... --private-key "$PRIVATE_KEY" --rpc-url "$BLOXROUTE_BSC_RPC"`. Copycat analysis: threshold buy at N−1 is visible; a copycat can buy PACT too and race to create a competing proposal at N (proposal id increments), but cannot steal the BasePool drain because `msg.sender` in the proposal is you; you only need one qualifying proposal with forVotes ≥ quorum. The 7.6M PACT flash swap is atomic with proposal creation and cannot be sandwiched profitably except at the AMM 0.3% fee. Use private orderflow to reduce sniping/MEV; expected gain is too small to pay meaningful tips.

## 4. Flashloan feasibility

| Hypothesis | Provider / asset / amount / fee | Result |
|---|---|---|
| Atomic flashloan of PACT on ETH (full 5.2M quorum + 1.3M threshold) | No PACT market on Aave V3 / Balancer V2 / Uniswap V3 / Morpho / Euler; only PACT pools are PactSwap pair (44,703.8 PACT) and UniswapV2 pair (4,101.75 PACT); max 48,805.5 PACT | **Impossible**: fork flash-swap of 1.3M PACT reverts (`evidence/fork_eth_negative_controls.log`); total DEX liquidity is 0.94% of quorum and 3.75% of threshold; even full pool < threshold. |
| Acquisition-only flashloan on ETH | Buy 1.3M/5.2M PACT with flash USDT/WETH and repay by selling PACT | **Impossible**: buying 1.3M PACT from pools holding 48.8k cannot fill; attempting moves price to infinity and reverts on reserve; no external PACT supply. |
| LP/receipt/PT token flashloan | PactSwap/Uniswap LP tokens; no PACT receipt/PT market | **Not applicable / insufficient**: LP tokens represent the same 48.8k PACT liquidity; no lending market for these LP tokens; no flash lender. |
| Collateralized loop | Deposit borrowed PACT as collateral to borrow more PACT | **Impossible**: no PACT lending market or oracle-listed collateral; cannot loop. |
| Non-atomic ETH substitute | OTC/CEX acquire 5.2M PACT across blocks, hold prior-block threshold | **Capital + availability gated**: $7,710.68 at DEX print > $500; P2PB2B maintenance since 2023; exit $72.31 max → net −$7,638. No verified OTC counterparty. |
| **BSC flash swap (pair `0x645C…`)** | PactSwap V2 pair flash swap **7,600,000 PACT**, fee 0.3% = **22,869.6058 PACT** (≈$0.0959 at $4.1948e-6/PACT); repay **7,622,869.6058 PACT** in same tx; plus prior-block buy of **2.9036M PACT with 0.03 WBNB** | **Feasible and fork-proven** at block 140,739,226: recorded forVotes 10,503,601.409 PACT ≥ quorum; net cycle +$0.197 after deploy+gas. Not atomic due prior-block threshold requirement; non-atomic buy is required. Also insufficient economics (<$5) → NO-GO. |

## 5. Minimum capital and loopability

- **ETH path all-in minimum:** 5.2M PACT × $0.00148282385 = **$7,710.68** (threshold 1.3M is covered by holding the 5.2M quorum from N−1) + gas ~2M gas × 0.052–0.080 gwei × $1,479–1,487 ≈ **$0.15** + no bridge (Ethereum native) + no flash fee (no lender) + lock: threshold must be held across ≥1 block boundary (≈12s); profit claim locked behind 17,280-block default voting (~57.6h) + 240-block nested fast proposal (~48min) if using nested self-call (Governor has 50M delegated votes). **Total ≥ $7,710.83 > $500; shortfall $7,210.83.** And on-chain liquidity cannot supply 5.2M PACT at any price; selling 60M back yields ≤$72.31 → expected net ≈ −$7,638.
- **BSC residual path all-in minimum (on BSC):** 0.03 WBNB = **$13.22** (at $440.77) + deployment+gas `3,032,839 × 0.05 gwei = 0.000151642 BNB = $0.0668` + flash fee included in round-trip PACT loss = **$13.29** on BSC. From ETH treasury add ETH→BSC bridge (~$0.10–1.00) → **≈$13.39–14.29**, fits **$500**. But expected net **+$0.20**, below $5, and one-shot.
- **Loopability:** **not loopable (loops = 0)**. BSC BasePool holds exactly 1 PACT + 0.001 BNB; after one successful proposal/drain it is zero, no second target value (TeamPool 0, FarmPACT 0.7407 PACT ≈ $3e-6, Router incentivesPool=0, Factory holdings none). Repeating requires another governor-controlled balance, none exists. ETH path would be one-shot per target too: proposal A could add TeamPool/drain BasePool (one-time); proposal B drains TeamPool (one-time); no recurring revenue. Stop condition: BasePool PACT/BNB zero after drain; no profit left. Decay: none needed; binding constraint is **fixed one-shot value < $5**, not capital or time.

## 6. Maximum profit and siblings

**Optimized current-state extraction:**
- BSC max net = **$0.197** (fork 140,739,226; gas 3,032,839 at 0.05 gwei; BNB $440.77). Components: drain 0.001 BNB ($0.4408) + 1 PACT ($0.000004), minus buy/sell round-trip + flash fee loss 0.000401 BNB ($0.1768) = $0.264 before gas; minus gas/deploy $0.0668 = $0.197. Add cross-chain bridge cost → ≤$0.197 and likely negative.
- ETH max **realizable** net = **≤ $0** (path not executable; if 5.2M PACT could be bought at print, net −$7,638.37 before gas; paper value $88,969.43 is not realizable into $72.31 of DEX liquidity).

**Sibling / target table**

| Target | Chain | Address | TVL / liquidity | Est. extractable (net) | Status / evidence |
|---|---|---|---:|---:|---|
| GovernorPACT → BasePool (1 PACT + 0.001 BNB) | BSC | `0x8704F0CF…09a5Fa` | 1 PACT + 0.001 BNB | **+$0.20** (fork-measured, one-shot) | Live, executable, <$5 → NO-GO; `fork_bsc_full_cycle.log` |
| GovernorPACT → TeamPool (50M PACT) | ETH | `0x3d16dF5a…764Ac` | 50,000,000 PACT ($74,142 paper) | unreachable; DEX exit max ~$66 of 60M total | Not allowed target; needs 5.2M PACT acquisition; `live_reads_raw.json` |
| GovernorPACT → BasePool (10M PACT) | ETH | `0x67b8a881…1d63` | 10,000,000 PACT ($14,828 paper) | unreachable; DEX exit max ~$72.31 for all 60M | Allowed target but acquisition impossible; TeamPool 50M not allowed |
| GovernorPACT → TeamPool | BSC | `0x3d16…` | 0 PACT | $0 | Drained historically by proposal 11 |
| FarmPACT | BSC | `0xe4b8a7E0…Ce4C8c` | 0.7407 PACT | ~$0.000003; no sweep function | Not material; no governance withdraw |
| FarmPACT | ETH | `0x00062F4e…8C8Ea` | 0 PACT | $0 | — |
| PactSwap PACT/WBNB pair | BSC | `0x645C…6090` | 38.146M PACT / 0.3630 WBNB (~$320) | AMM liquidity, not profit; flash-swap source | Used in PoC; 0.3% fee |
| PactSwap PACT/USDT pair | ETH | `0x78A84b…3882` | 44,703.8 PACT / 66.29 USDT | max ~$66.24 gross exit for 60M | Exit cap; `bridge_exit_checks.json` |
| UniswapV2 PACT/USDT pair | ETH | `0x2350bA30…653c` | 4,101.75 PACT / 6.072 USDT | max ~$6.07 gross exit | Exhaustive factory scan: no PACT/USDC/SUSHI pairs; WETH pair dust |
| PACT token owner privileges (mint cap 1B, burnByBridge) | ETH/BSC | owner `0x780d…` | 39.8M delegated votes via custody | not unprivileged; excluded | Owner EOA not Governor; governance cannot reach it |
| Historical BSC proposals 6–11 / TeamPool drain | BSC | GovernorPACT | 50M PACT historically drained to `0x59e416…` | already exploited | Live state confirms proposal 10/11 executed, TeamPool 0, `0x59e416…` balance 0 |

Caps on total: (1) **liquidity/exit** — $72.31 ETH DEX USDT max; (2) **acquisition** — 48,805 PACT total DEX; (3) **one-shot BSC residual** $0.441; (4) **bridge** — dust pushes net below zero. Duplicate check: grep of `extractables/` and `pocs/INDEX.csv` shows only EX-13 covers P2PB2B/PACT/GovernorPACT (EX-14 is Fomo3D, unrelated); no other EX overlaps these contracts.

## 7. Timing, locks and maturity

- **Gates:** (a) prior-block threshold: must hold >1.3M PACT (ETH) / >2.4896M PACT (BSC) at block N−1 before `createDefaultPropose` at block N; permissionless, just buy in an earlier block; (b) proposal voting period: ETH default **17,280 blocks × 12s = 57.6h (~2.4d)**; BSC default **64,800 blocks × 0.45s = 8.1h** (measured recent BSC block interval 0.45s from headers 140,741,029 vs 140,742,029: 450s/1000 blocks); (c) ETH nested fast proposal (4 actions allowed; 240 blocks ×12s = 0.8h) can execute TeamPool withdraw after the default proposal passes because GovernorPACT already has 50M delegated votes; total ETH ~58.4h.
- **Can trigger permissionlessly?** Yes, creating the proposal is permissionless; but no way to shorten ETH default 57.6h without already holding 6.5M prior votes +26M quorum for fast; no bypass. BSC 8.1h cannot be shortened. **Funds not locked >24h:** PACT threshold/quorum can be sold after proposal creation (recorded votes persist); profit/action claim is gated by voting period (>24h on ETH, 8.1h on BSC). Dossier's "3-day" estimate overstates ETH slightly (real 2.4d at 12s blocks) and BSC hugely (8.1h vs 3d at 0.45s blocks).
- **Ways to shorten:** ETH: create default proposal whose action self-calls `GovernorPACT.addAllowedTarget(TeamPool)` + `GovernorPACT.createFastPropose([...TeamPool.withdraw...])`; nested proposal auto-votes Governor's 50M delegated votes, passes in 240 blocks (48 min). BSC: only fixed 64,800 blocks; cannot shorten. Secondary market/early exit not available for proposal rights.
- **Dated calendar (theoretical, NOT recommended due NO-GO):**
  - T0 `2026-12-22T00:25Z`: acquire 5.2M PACT (ETH impossible on-chain) / for BSC buy 0.03 BNB PACT in block N−1.
  - T0 + 1 block (~12s ETH / 0.45s BSC): `createDefaultPropose` at N with flash-swap quorum; record forVotes.
  - ETH default end ≈ `2026-12-24T10:01Z` (17,280 blocks); execute proposal A (`addAllowedTarget` + `createFastPropose`); nested fast end ≈ `2026-12-24T10:49Z`; execute proposal B (`TeamPool.withdraw` 4 × 12.5M to attacker). BSC end ≈ `2026-12-22T08:31Z` (64,800 × 0.45s = 8.1h); execute/swap/sell.
  - Exit: ETH DEX sale of 60M PACT ≈ $72.31 gross / net −$7,638 (after $7,710.68 acquisition + gas); BSC sale/sell PACT same block after execute, net $0.20; bridge back to ETH adds cost.
  - Maturity >24h applies to ETH path (~2.43 days); BSC residual <24h (~8.1h). Both NO-GO.

## 8. Risk assessment

| Risk | Likelihood | Impact | Mitigation | Residual |
|---|---|---|---|---|
| Smart contract: revert/pause/upgrade/hidden guard | L (no proxy/pause; verified code; fork passes; PACT owner is `0x780d`, not Governor; Governor has no pause) | H (could brick path if deployer alters PACT/ecosystem ownership) | Re-read code hash/state before any tx; dry-run every phase | M (deployer `0x780d` can burnByBridge/mint PACT; dormant) |
| Market: PACT price/slippage/liquidity | H (ETH DEX only 48.8k PACT; BSC pair $320) | H (ETH path loses $7.6k; BSC residual $0.44) | Do not attempt ETH; BSC only $0.44 one-shot | H (liquidity/severe loss) |
| Execution: gas/RPC/nonce/failed bridge | M (gas spikes, RPC 429, BSC finality; fee errors) | M for BSC (~$13 loss); H for ETH ($7.7k) | Chain-id checks, dry-run, private RPC, confirm env, abort on revert | M |
| MEV/front-running/copycats/whale veto | H (public mempool; deployer 39.8M votes on ETH can defeat any ETH proposal; BSC threshold copycats) | H on ETH (veto/proposal defeat); L on BSC (residual $0.44) | Flashbots Protect/MEV Blocker on ETH; bloXroute BDN on BSC; vote-window monitoring; do not submit publicly | H (whale veto cannot be mitigated) |
| Bridge: contract risk/delay/wrapped asset/counterparty | M (Stargate/LayerZero or CEX dependency; fees > residual) | M (could lose $13 principal or delay) | Use canonical bridge/CEX, small test, fallback CEX; skip bridging for $0.44 residual | M |
| Regulatory/legal: jurisdiction/sanctions/KYC/securities | M (P2PB2B exchange status unknown/maintenance; PACT exchange token; CEX KYC) | M/L (legal/operational; PACT transferability not restricted on-chain) | Do not rely on CEX/OTC; no sanctions exposure observed on-chain; legal review before any OTC | M |
| Counterparty: admin keys/upgradeability/off-chain signer/keeper | M (deployer EOA controls PACT and many ecosystem contracts; P2PB2B off-chain ledger; GovernorPACT self-governed) | H on ETH (deployer whale veto/mint; off-chain P2PB2B nonfunctional) | Avoid off-chain dependence; verify owner state; cannot remove deployer privileges | H (deployer key risk unresolved) |
| Token behavior: transfer restrictions/tax/fee-on-transfer/blacklist | L (PACT standard ERC20 with delegate; no transfer fee observed; owner burnByBridge can burn arbitrary holders) | M (owner could burn PACT) | Verify allowance/balance; owner dormant; monitor | M |
| One-shot/no-loop capital decay | H (BasePool drained after one; ETH one-time) | H (no repeat; expected $0.20) | Do not allocate >$0.20; NO-GO | H |

**Worst-case loss:** BSC residual route: deploy/buy/propose failure or bridge failure loses ~**$13.29–14.29** (0.03 BNB + gas; plus bridge cost) with no upside beyond $0.20; if ETH path attempted with 5.2M PACT (if somehow sourced) worst case loses **~$7,710.83** + gas/bridge and cannot exit >~$72.31, i.e. **~$7,638** loss, plus 39.8M-vote veto. Gas-only failed tx cost ~$0.07–0.15 per attempt.

## 9. Execution package

Files: `broadcast/README.md`, `broadcast/run.sh`, `broadcast/submit.sh`, `broadcast/foundry.toml`, `broadcast/Attacker.sol`, `broadcast/Exploit.s.sol`, `broadcast/unsigned_tx.json`.

- **Exact commands:** see `broadcast/README.md`. Default is `PHASE=... ./run.sh --dry-run` (Foundry simulation, no `--broadcast`). Live broadcast requires `CONFIRM_EXECUTE=yes ACK_BELOW_5USD=yes ./run.sh --broadcast`; chain-id check enforces 56; phases `DEPLOY_BUY` → (1 block) → `PROPOSE` → (64,800 blocks, ~8.1h) → `EXECUTE` → `SELL`.
- **Env vars (names only):** `RPC_URL`, `PRIVATE_KEY`, `PHASE`, `ATTACKER_ADDRESS`, `BUY_WBNB_WEI`, `CONFIRM_EXECUTE`, `ACK_BELOW_5USD`. No key/URL with key appears in files.
- **Preflight checks / expected output:** `run.sh` prints chain id, BasePool PACT `1000000000000000000`, BasePool BNB `1000000000000000`, Governor proposal count `11`; script emits `Preflight` and reverts on chain !=56, missing phase/attacker env, wrong threshold, or broadcast without `ACK_BELOW_5USD=yes`. Expected dry-run: finds current state; expected live fork output in `evidence/fork_bsc_full_cycle.log` (forVotes 10,503,601.409; drained 1 PACT + 0.001 BNB; net +$0.197 after deploy+gas).
- **Abort conditions:** chain id !=56; missing `CONFIRM_EXECUTE+ACK_BELOW_5USD` for broadcast; sender lacks ≥0.03 BNB+gas; `getPriorVotes(attacker, block.number-1) <= 2,489,567.849 PACT` (wait 1 block); BasePool PACT/BNB depleted or governance/targets changed; proposal count changed; proposal state != Succeeded; any revert in dry-run.
- **Simulation/fork evidence:** `evidence/fork_bsc_full_cycle.log` (block 140,739,226; full cycle with VM-only endBlock time-skip), `evidence/fork_eth_negative_controls.log` (block 26,682,520), `evidence/live_reads_raw.json` (pins 26,682,326 / 140,736,110). `P2PB2BLive.t.sol` / `P2PB2BETHLive.t.sol` are the exact harnesses.
- **Private-mempool submission command (BSC):** set `RPC_URL="$BLOXROUTE_BSC_RPC"` (bloXroute BSC BDN, env only) and run `PHASE=PROPOSE ./run.sh --broadcast` (or `cast send ... --rpc-url "$BLOXROUTE_BSC_RPC"`); never submit phase 2 to a public BSC RPC if avoidable.
- **Rollback/exit plan:** if `DEPLOY_BUY` succeeds but `PROPOSE` fails, sell PACT back (recover ~98.7–99.7% of 0.03 BNB, net loss ~$0.1–0.3) and stop. If `PROPOSE` lands, the recorded forVotes persists even after PACT is sold; wait 64,800 blocks and call `EXECUTE` (permissionless); if execute fails, retry/abandon (no state loss). If `EXECUTE` drains, call `SELL` to recover BNB; if `SELL` fails, PACT remains sellable in attacker contract. No leverage/liquidation path.

## 10. Verdict and reasoning

**NO-GO.** Decisive verified numbers:
1. **ETH 60M PACT treasury is not economically extractable and cannot be acquired:** all ETH DEX PACT liquidity = **48,805.54 PACT** (<1.3M threshold, <5.2M quorum). At the live DEX print `$0.00148282385/PACT`, 5.2M PACT costs **$7,710.68** (>$500; shortfall $7,210.68), while selling 60M PACT into all ETH DEX pools returns at most **$72.31** gross → net **−$7,638**. P2PB2B serves a 2023 maintenance page; no verified CEX/OTC exit.
2. **Only live executable cycle is BSC residual:** fork at block 140,739,226 proves full bug (forVotes 10,503,601.409 ≥ quorum) and drains 1 PACT + 0.001 BNB; full-cycle net after deploy+gas = **+$0.197** (BNB $440.77), below **$5**, one-shot, non-loopable; any ETH↔BSC bridge cost makes it ≤$0.20 or negative.

**What would change the verdict:** an actually funded, verifiable acquisition path for ≥5.2M PACT at ≤ ~$0.0015/PACT plus a verifiable exit for ≥60M PACT at ≥ $7,711 + gas + $5 (e.g., P2PB2B API/OTC live order book depth or new on-chain liquidity/market maker), with the 39.8M-vote deployer whale not vetoing; or a new governor-controlled target holding >$5 realizable value with the same flash-vote bug on a liquid asset. Re-open if PACT gets listed/liquid again or governor ownership/allowed targets change. Residual caveats: deployer `0x780d` retains PACT owner powers (mint cap/burnByBridge) and 39.8M delegated ETH votes; P2PB2B off-chain status unknown; bridge quote UNVERIFIED; old archive pin not re-run (see §11).

## 11. Evidence index

- `evidence/live_reads_raw.json` — raw JSON-RPC `eth_getCode`/`eth_getBalance`/`eth_call` at ETH block **26,682,326** and BSC block **140,736,110** (29 calls per chain; includes raw results, selectors, calldata; block header raw).
- `evidence/pinned_blocks.json` — pinned block numbers/hashes/timestamps/chain ids/system fees; fork pins 140,739,226 (BSC) and 26,682,520 (ETH).
- `evidence/calculations.json` — exact prices, reserves, acquisition/exit arithmetic, BSC fork net, min capital.
- `evidence/bridge_exit_checks.json` — ETH/BSC routes, fees/time/min/fallbacks, gas token, P2PB2B maintenance page check, DEX exit caps.
- `evidence/fork_bsc_full_cycle.log` — Foundry fork test `test_live_bsc_cycle_fastforward_store` at block 140,739,226: buy threshold, 7.6M flash-swap, proposal 12 forVotes 10,503,601.409, Succeeded, execute/drain 1 PACT + 0.001 BNB, sell, gas 3,032,839, net after gas +447,256,826,547,196 wei (~$0.197). VM-only `vm.store` of proposal `endBlock` to simulate voting elapsed; all contract calls/state real.
- `evidence/fork_eth_negative_controls.log` — Foundry fork test at block 26,682,520: 48,805.54 total DEX PACT; 1.3M flash-swap reverts; zero-vote propose reverts; TeamPool not allowed; TeamPool 50M/BasePool 10M intact; Governor 50M votes.
- `evidence/P2PB2BLive.t.sol`, `evidence/P2PB2BETHLive.t.sol` — exact harness sources.
- **UNVERIFIED blockers** (also in `evidence/unverified.json`):
  - `P2PB2B` off-chain order-book/OTC bid depth: site returns maintenance page dated 2023-06-30; no public API/order book reachable without credentials. Exact blocker: no authenticated API; could not verify any CEX liquidity.
  - Exact live ETH↔BSC bridge quote: no unauthenticated quote API queried; route fee ranges not a signed quote. Not decisive because on-chain BSC net already $0.197 < $5.
  - Historical dossier pins 140,577,700 / 26,676,316 not re-forked: public RPC archive requires a paid token (HTTP 403/429); instead historical proposals 1–11/1–3 and current deployed code hashes were read live, and fresh live forks at 140,739,226 / 26,682,520 were executed.
  - Deployer 0x780d whale-veto future behavior: cannot verify future off-chain action; only current nonce/dormant state and historical non-participation are evidenced.
