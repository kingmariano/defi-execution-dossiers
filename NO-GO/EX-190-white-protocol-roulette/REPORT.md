# EX-190 — White Protocol — opBNB

**Verdict:** NO-GO · **Category:** no_go
**Confidence:** HIGH · **State checked at:** 2026-12-24T22:42:50Z (fresh opBNB block `220139468`, hash `0x560b926544273604590318e951c19f536d951f8c3bded0db86b2f0493a4a7165`, timestamp `2026-12-24T22:36:37Z`)
**Dossier:** `extractables/executable_now/EX-190-white-protocol-roulette.md` · **Broadcast package:** `broadcast/`

## 0. TL;DR

The deployed White Protocol USDT roulette (`0x1e9a…4792`) still derives the winning choice from `keccak256(abi.encodePacked(block.timestamp, block.prevrandao, msg.sender))` inside the same permissionless `spinRoulette()` transaction, so an attacker helper computes its outcome in the transaction, bets the 1e-10 USDT minimum on that outcome, settles, and claims the pool — extracting the pending 1.17 USDT owner bet and contract excess. At fresh block `220139468` the game holds **1.1448 USDT**; fresh `eth_call` state-override execution of the real runtime proves outcome 1 captures 1.1115 USDT (net) and outcome 2 captures the full 1.1448 USDT (net). After CubiSwap exit and gas, **expected net now (outcome 1 typical) = $1.115; max (outcome 2) = $1.149**; minimum capital = **$0.00042**. Flashloan is technically feasible via Pancake V3 but unnecessary (own stake 1e-10 USDT + gas dust). One-shot, not loopable. Every token and native balance across all 27 White deployer contracts sums to only **~$2.525 < $5**, so even the most generous protocol-wide ceiling misses the $5 GO bar. **NO-GO.**

## 1. Dossier re-derivation against live state

- **Target contract:** `0x1e9a3601C468c4605a319e90E3A6f6d264d14792` on opBNB (chain 204). Fresh runtime code size **15,718 bytes**, keccak256 codehash **`0x946fb7fe079b6a6e0cf55efd90706b013f8e33d282de61a8ca56f89df359ecc4`** — identical to dossier. Source is unverified on explorer; selectors/behavior re-derived from deployed bytecode (`evidence/selectors_1e9a.txt`) and exact `eth_call` execution of the live runtime with state overrides.
- **Format:** `spinRoulette()` selector `0x1f39e14b`, `bet(uint256,uint8)` `0xc437a0cd`, `claimReward()` `0xb88a802f`, `pendingRewards(address)` `0x31d7a262`, `bettingToken()` `0x43425e88`, `stakingContract()` `0xee99205c`, `owner()` `0x8da5cb5b`, `jackpot()` `0x6b31ee01`, `minRequiredAmount()` `0x8b4ac988`, `betCount()` `0xcf094497`, `totalRoundsPlayed()` `0x191ae8ad`. No owner/keeper gate on `bet`, `spinRoulette`, or `claimReward`.
- **Fresh live state at block 220139468** (`evidence/fresh_state.json`):
  - `bettingToken = 0x9e5AAC1Ba1a2e6aEd6b32689DFcF62A509Ca96f3` (USDT, 18 decimals, balance slot 0 verified by storage slot check at fresh pin: slot `keccak(game,0)` = 1,144,800,000,000,000,000 == `balanceOf(game)`).
  - `balanceOf(game) = 1.1448 USDT`; `jackpot = 0.0333 USDT`; `minRequiredAmount = 100,000,000 wei (1e-10 USDT)`; `betCount = 1`; `totalRoundsPlayed = 3`; `owner = 0xfced4534a34b6563064d4d03f517e1c8de872636`; `stakingContract = 0xefc170513c4026771279d453ef57ceeb66881929`.
  - `bets(0)` decoded = owner `0xFCED…2636`, amount **1.17 USDT**, choice **0**. `pendingRewards(owner)=0`; `totalWinnings(owner)=2.052 USDT`.
- **Fresh simulation proof (block 220139468, timestamp 1798151797, prevrandao `0x02ee0102…0384`):** helper runtime (sha256 recorded in `fresh_state.json`) with computed outcome candidates:
  - outcome 1 helper `0x…00100002`, bet 1e8 wei, 1 USDT-funded override: `pendingRewards = 1.111500000095 USDT`, net gain `1.111499999995 USDT`; outcome 2 helper `0x…00100146`: `pendingRewards = 1.144800000096 USDT`, net gain `1.144799999996 USDT`.
  - Control outcome 0 helper `0x…00100000`: reverts `outcome0` (would collide/split with owner's choice 0). Control zero-USDT balance funded only with code: reverts `ERC20: transfer amount exceeds balance`. Fresh `outcomeFor` probe returned `(1, 1798151797, 1325142254250028372052540149647081337935326721039975234058904775700909130628)`, matching block timestamp/prevrandao and the precomputed candidate outcome.
- **Dossier difference table:**

| Dossier claim (block 219864658) | Fresh live observation (block 220139468) | Difference |
|---|---|---|
| codehash `946fb7fe…`, 15,718 bytes | identical | none |
| USDT balance 1.1448; jackpot 0.0333; min 1e8; pending bet 1.17 choice 0; betCount 1; rounds 3 | identical at fresh pin | none |
| outcome formula uses `block.difficulty` | compiled runtime uses `PREVRANDAO` (`0x44`); fresh probe confirms `block.prevrandao` = block mixHash | same EVM post-Merge opcode; no behavioral difference |
| pendingRewards 1.11150095 USDT at 1e-6 bet; "net +1.1115" | outcome1 at minbet 1e-10 = 1.1115 USDT; outcome2 = full 1.1448 USDT | dossier understated maximum by ~0.0333 USDT; threshold unchanged |
| 0x859c BNB roulette listed as same-primitive available sibling | direct attack reverts `No WhiteTokens staked` (min bet 0.01 BNB > 0.0009 BNB balance) | dossier overstated 0x859c; excluded from proven extraction |
| "all holdings ~" not in dossier; previous partial calc used $2.507 | fresh all-27-contract ceiling $2.525 at fresh prices | still < $5; WTE valued from live WTE/WBNB pool $0.0003915/WTE |

The bug is live, permissionless, and not paused/upgraded; codehash unchanged. Raw evidence: `evidence/fresh_state.json`, `evidence/negative_controls.md`, `evidence/UNVERIFIED.md`.

## 2. Cross-chain funding and repatriation (ETH treasury)

- **ETH → opBNB:** Ethereum ETH/USDT → BNB Smart Chain (BSC) via CEX (Binance/OKX) or bridge → BSC→opBNB deposit through the official L1StandardBridge on BSC `0x6df37de57D50eC5a0600510eB8F563F538BDc403` / L2StandardBridge predeploy `0x4200000000000000000000000000000000000010` (deposit direction normally minutes; BSC gas + opBNB gas). Gas token BNB is acquired on BSC/opBNB (CEX supports opBNB or bridge BNB); no separate gas-token wrap. Exact live CEX/bridge fee & minimum are **UNVERIFIED** (interfaces are JS/account-gated), but any fixed cross-chain leg costs ~$0.50–$5, which is comparable to or larger than the ~$1.15 gross.
- **opBNB → ETH:** on-chain exit first: USDT → WBNB via CubiSwap USDT/WBNB pair `0xcbC14e02f03a19D275eF62f05e5DEb963859462c` (fresh reserves **6.013005699 WBNB / 2770.081158 USDT**; 1.1448 USDT → ~0.002476 WBNB ≈ **$1.149** after assumed 0.30% fee; outcome1 1.1115 USDT → ~$1.116). Then repatriation: official opBNB→BSC withdrawal uses L2StandardBridge `0x420…0010`, BSC proof submission (`L1CrossDomainMessenger 0x09525eB7…`, `L1StandardBridge 0x6df37d…`, `L2OutputOracle 0x153CAB79…`) and a **7-day challenge period** (BSC claim gas ~$0.01 plus gas/fees), then BSC→Ethereum via CEX/bridge fixed cost; third-party bridge (zkBridge/rhino.fi ~5 min) or CEX deposit supports opBNB but fixed fee/min **UNVERIFIED** and likely ≥$1, comparable/exceeding $1.15 gross. Fallback: sell USDT on opBNB CEX withdrawal (Binance supports opBNB) then ETH; fixed minimum/fee still exceeds the position.
- **Gas/L1 data fee:** gasPrice 1,000,000 wei (0.001 gwei); measured deploy+attack gas 901,142 × 1e6 wei = 9.01142e-7 BNB; L1 fee `GasPriceOracle.getL1Fee(100 zero bytes)` fresh = **5,440,000,065 wei** (l1BaseFee 50,000,000 wei); total gas+L1 = **$0.00042** at fresh BNB $464.03. Even 10× calldata is <$0.00001 extra.
- **Net repatriated value after all bridge/swap costs:** USDT exit gives ~$1.149 max on opBNB; any ETH-treasury repatriation fixed fee/min ≥$1 consumes it, so net to ETH treasury is ~$0 or negative. The decisive economics are also below $5 even ignoring repatriation costs. Sources: `evidence/bridge_routes.json`, `evidence/exit_pairs.json`, `evidence/gas_l1_fee.json`.

## 3. Private mempool / front-running

- opBNB is a centralized-sequencer L2; **no Flashbots Protect / MEV Blocker / bloXroute / Merkle / Titan private relay was found for opBNB**. Submission is direct to the sequencer/RPC. Mitigation: low value, atomic single-tx attack; simulate immediately before sending (`eth_call` / `cast call` / Foundry dry-run) and use an own/private opBNB RPC if available.
- Copycat analysis: the helper contract computes its outcome from `block.timestamp`, `block.prevrandao`, and its own address inside the same transaction; a searcher seeing the tx cannot change the outcome choice or redirect `pendingRewards[helper]`. It could only censor/reorder via the sequencer; no value accrues to a copycat unless it races its own bet and spin in the same block, and any such race still requires choosing an outcome that beats the owner's pending bet. Worst-case loss from censorship/front-run is dust gas (~$0.00042) plus 1e-10 USDT stake.
- `private_mempool` verdict field: no private relay on opBNB; direct sequencer RPC, atomic single-tx helper, simulate immediately before submission.

## 4. Flashloan feasibility

| Hypothesis | Live test / numbers | Result |
|---|---|---|
| 1. Atomic flashloan of required asset (USDT) | PancakeSwap V3 USDT/WBNB pool `0xc4f981189558682f15f60513158b699354b30204` has code size 22,962, codehash `0xf53150…6fd6`, contains `flash()` selector `0x490e6cbc`, live USDT balance **2,640,242.796884841305108 USDT** at block 220139468. Fee tier 500 = 0.05%: borrowing 1e-10 USDT costs 5e-14 USDT, repayment 1.0005e-10 USDT, fee $5×10⁻¹⁴. Aave V3/Balancer V2/Morpho/Euler are absent from opBNB per DefiLlama protocol list; Venus/Kinza are present but not needed (own capital dust). | Technically feasible; **unnecessary** — required own USDT is 1e-10 USDT ($1e-10) and gas $0.00042. |
| 2. Acquisition-only flashloan | Attacker only needs 1e-10 USDT stake, obtainable as dust from own balance or a tiny DEX swap; no token acquisition loop; flash fee would exceed/round the 1e-10 stake. | Unnecessary. |
| 3. LP / receipt / PT token flashloan | No LP receipt/PT collateral involved; exploit is a direct game bet + spin + claim. | Not applicable. |
| 4. Flashloan + collateralized loop | No collateral/principal; one-shot drain of fixed contract balance; no loop. | Not applicable. |
| 5. Cross-chain / non-atomic substitute | Exploit is fully atomic on opBNB (helper deployment then a single `attack()` call; outcome computed in-tx). No cross-chain or multi-block dependency. | Not needed. |
| 6. Final determination | **Unnecessary** (capital dust <$0.0005); feasible lender exists (Pancake V3 fee 0.05%, 2,640,242.80 USDT) but flash fee is negligible and irrelevant to profit; no flashloan used. | `flashloan_feasible=false` as used, provider note Pancake V3 optional, fee $0. |

## 5. Minimum capital and loopability

- **All-in minimum capital:** required stake minimum `100,000,000 wei = 1e-10 USDT` (~$1e-10) + deploy/attack gas `901,142 gas × 1e6 wei = 9.01142e-7 BNB` ($0.000418) + L1 fee `5.44e9 wei` ($0.0000025) = **~$0.00042** total (assuming helper deployed fresh; if using a predeployed helper only attack gas ~542,834 gas ≈ $0.00025). Fits the $500 budget by huge margin. Requires a small BNB gas balance on opBNB (acquired as in §2; if funding from ETH, fixed bridge/CEX fee makes the whole exercise uneconomic but is not required for on-chain minimum).
- **Loopability:** **not loopable, 0 loops.** The game holds a fixed 1.1448 USDT; one successful attack drains it to the 0.0333 USDT jackpot and `betCount` state, with no refill mechanism. Even if the owner posts new pending bets later, that is a new state event, not a repeat loop; the sibling games are separate one-shot drains. Profit per loop: one-shot only; decay: after claim game balance ~0.0333 USDT (< min viable payout), stop condition triggered immediately.

## 6. Maximum profit and siblings

- **Optimized target extraction:** stake can be the minimum 1e8 wei; any larger stake reduces net (same pool capture minus stake). At the fresh pin, outcome 2 captures the entire 1.1448 USDT pool (`pendingRewards 1.144800000096 USDT`, net gain `1.144799999996 USDT`); the more probable outcome 1 captures `pendingRewards 1.111500000095 USDT` (net `1.111499999995 USDT`). Outcome 0 (~49.5% of addresses/blocks) reverts `outcome0` and costs only gas; attacker chooses helper address via CREATE/retry. Exit via CubiSwap USDT/WBNB: outcome 2 `1.1448 USDT -> ~0.002476 WBNB = $1.149` at fresh BNB $464.03 (pool-implied BNB $460.69/USDT; 0.30% fee assumption), minus gas $0.00042 → **max net $1.149**; outcome 1 net **$1.115**. Max extractable is capped by contract USDT balance, not exit liquidity (2,770 USDT pool reserve is >2,000× the trade).
- **Protocol-wide holdings upper bound at fresh pin** (all 27 White deployer contracts, including non-drainable staking/Alchemist/blocked balances; `fresh_state.json`, `calculations.json`):

| Asset | Total across 27 White contracts | Fresh price | USD |
|---|---:|---:|---:|
| USDT | 1.144800000000000011 | $0.9993 | $1.143999 |
| ETH (ERC20) | 0.000441600000000002 | $1,562.6614 | $0.690077 |
| BTCB | 0.000003800000000007 | $49,249.4136 | $0.187148 |
| WTE | 9.740100000000000002 | $0.0003915 (live WTE/WBNB pool 0.0006380849 WBNB / 756.2716 WTE) | $0.003813 |
| XVS | 0.000400000000000003 | $2.35658 | $0.000943 |
| BNB native | 0.001076215053763525 | $464.0305 | $0.499394 |
| CUBI | 0 | $0.00007093 | $0 |
| **Total ceiling** | — | — | **$2.525370** |

- **Sibling table:**

| Target | Chain / address | TVL / liquidity | Estimated extractable | Status / evidence |
|---|---|---|---|---|
| USDT roulette (target) | opBNB `0x1e9a3601…4792` | 1.1448 USDT ($1.1440) | max net $1.149 (outcome2); $1.115 (outcome1) | LIVE; fresh sims outcome1/2/revert; codehash unchanged |
| ETH roulette | opBNB `0xcc65d17e63eb67d0d1154c7bb467562cc632d66a` | 0.0004416 ETH ($0.6901) | outcome2 ~$0.690; outcome1 0.00043795 ETH | LIVE; fresh sim `fresh_state.json` |
| BTCB roulette | opBNB `0xbd8d9f50b5615374cd2997e5857369d8741a29de` | 0.0000038 BTCB ($0.1871) | outcome2 ~$0.187; outcome1 ~0.00000095 BTCB? sim `95000002` wei = 9.5e-11 BTCB | LIVE; fresh sim |
| XVS roulette | opBNB `0xaf911330b54a936d6cbd10103e1de6f16869d35b` | 0.0004 XVS ($0.00094) | outcome2 ~$0.00094 | LIVE; fresh sim |
| WTE roulette | opBNB `0xa573b10cc1feacb06bb7d7bb6d70c40ad77573dd` | 0.24 WTE ($0.000094) | outcome2 ~$0.000094 | LIVE; fresh sim |
| e651 BNB roulette | opBNB `0xe651302bc4cb39de7dd27b429ad91febfa428b86` | 0.000026 BNB ($0.0121) | ~0.000025996 BNB | Prior pin 220109988 direct AttackBNB sim outcome2 (runtime different for native BNB); live balance unchanged |
| 859c BNB roulette | opBNB `0x859c2c86fdde0bb99daaa06f4c91502f6ea86ba3` | 0.0009 BNB ($0.418) | $0 proven | Direct AttackBNB reverts `No WhiteTokens staked`; min bet 0.01 BNB; dossier overstated |
| Other families (Alchemist 0x3997/0x1c52/0xe0a5, etc.) | opBNB | native balances ≤0.00005 BNB each ($0.023 each) + tiny tokens | not individually proven; included in $2.525 ceiling | 0x0f4f/0x3997/0x1c52 etc.; owner/other paths; UNVERIFIED exhaustion |
| Duplicate/sibling check | All 223 dossiers / EX-01..EX-83 | — | — | Only EX-190 covers White Protocol; no overlap with EX-189 |

What caps total: at best all White contracts together hold **$2.525** (and most of that is non-drainable staking/blocked/other tokens), strictly below $5; target alone is $1.15. Exit liquidity caps target at its full balance.

## 7. Timing, locks and maturity

- **Gate:** none — permissionless functions callable immediately at any block. Outcome depends on `block.timestamp`, `block.prevrandao`, and helper address; the helper computes its own outcome in the same tx, so there is no oracle print, epoch, keeper, or victim action to wait for. For any block/helper address outcome 0 occurs with ~49.5% probability (collides with owner's choice 0 and reverts); simply deploy/use another helper address or retry next block; outcome 1 ~49.5%, outcome 2 ~0.5%. Expected attempts ≈ 2 costing dust gas only.
- **Dated calendar:** T0 (immediate) deploy `WhiteRouletteExploit(owner)` (or pick predeployed helper whose address outcome at current block is 1/2); T0 + ~1 block (~1–3 s opBNB) approve helper on USDT and call `attack(1e8, requiredOutcome=0)`; same tx spins, claims, sweeps USDT to owner; T0 + minutes optional USDT→WBNB swap on CubiSwap. No lock >24 h; `maturity_days=0`, `maturity_date=""`. No way/need to shorten; no lock at all.

## 8. Risk assessment

| Risk | Likelihood | Impact | Mitigation | Residual |
|---|---|---|---|---|
| Smart contract: game code changed/upgraded/paused by owner before tx, or balance drained by copycat | L | H | Preflight codehash `946fb7fe…`, game USDT balance >=1.1448e18, bettingToken USDT, minBet<=1e8; simulate attack immediately before broadcast; abort on mismatch | Owner `0xFCED…` can withdraw excess/change staking/owner paths; public mempool copycat possible but must race same state |
| Smart contract: helper reverts `outcome0` or wrong-choice/no rewards | M | L | Helper rejects outcome 0; choose helper address/retry next block (~49.5% success per attempt); pre-simulate `eth_call` with state override | Gas-only loss ~$0.00025 per failed attempt; no principal locked |
| Market/price: BNB/USDT/WTE/XVS moves or USDT depeg | L | L | Size is 1e-10 USDT stake and ~$1 claim; exit quote at fresh CubiSwap reserves; re-quote before broadcast | USDT could depeg; max loss is gas+1e-10 stake; profit changes by cents |
| Execution: gas price spike, RPC failure, L1 fee, nonce error | L | L | gasPrice 1e6 wei, L1 fee 5.44e9 wei; dry-run `eth_estimateGas`; keep BNB gas dust; retry safe because no lock | Wasted gas <$0.001 even at 10× gas |
| MEV/front-running: opBNB sequencer censorship/reordering/copycat | M | L | No private relay on opBNB; atomic in-tx outcome prevents reward redirection; simulate immediately and use own RPC if possible | Sequencer could censor tx; cost gas dust only |
| Bridge: ETH↔opBNB funding/repatriation fixed fee/min, 7-day official challenge | H | H | Do not bridge for $1 position; use existing opBNB BNB/USDT if any; if book profit on opBNB keep in BNB/USDT or use CEX withdrawal where fee/min allowed | Repatriation net ≤$0 after fixed costs; verdict already NO-GO |
| Regulatory/legal: gambling/roulette classification, jurisdiction restrictions on betting contracts | M | L | Tiny personal on-chain interaction; no KYC/custody; verify local law; no counterparty off-chain | Could be restricted in some jurisdictions; no funds at risk beyond dust |
| Counterparty/admin: White owner EOA keys/centralization (owner controls stakingContract/withdraw excess), game tokens are unverified bytecode | M | M | Preflight bytecode/selectors/storage; exact runtime simulation; no reliance on owner action; limited size | Admin can drain/upgrade game before execution; owner EOA holds 292,344 WTE off-contract (not reachable by this bug) |
| Token behavior: USDT/USDT pair unusual transfer/blacklist; WTE illiquid; helper transfer assumptions | L | M | USDT is standard live ERC20 opBNB (`0x9e5A…`, slot 0 verified, `transfer/transferFrom` worked in sim); sweep/rescue function; WTE only tiny | USDT blacklist could revert; loss gas only; WTE pool depth only 0.000638 WBNB (~$0.30) so WTE value effectively $0.004 |

**Worst-case loss:** on-chain execution with own dust: deploy+failed attack gas ~0.0000009 BNB (~$0.00042) + 1e-10 USDT stake (negligible), helper deployment recoverable contract; if user bridges from ETH to fund, fixed bridge/CEX fees (~$1–$5) can exceed the entire $1.15 profit — worst-case loss is those funding fees. No principal lock/collateral beyond dust.

## 9. Execution package

- Files: `broadcast/README.md`, `broadcast/foundry.toml`, `broadcast/src/WhiteRouletteExploit.sol`, `broadcast/script/EX190.s.sol`, `broadcast/run.sh` (dry-run default), `broadcast/submit.sh`, `broadcast/unsigned_tx.json`; evidence under `evidence/`.
- Dry-run command (no keys): `cd execution-campaign/reports/EX-190-white-protocol-roulette/broadcast && ./run.sh --dry-run`; optional `RPC_URL` (default public `https://opbnb-mainnet-rpc.bnbchain.org`); expected output: chain_id=204, block, game codehash `946fb7fe…`, game USDT balance `1144800000000000000`, bettingToken USDT, minRequiredAmount `100000000`, `DRY-RUN complete (no transaction signed or broadcast).`
- Broadcast (only with explicit env): `CONFIRM_BROADCAST=I_UNDERSTAND_SEND_OPBNB_TX`, `ACKNOWLEDGE_NO_GO=YES_I_UNDERSTAND_BELOW_5_USD`, `PRIVATE_KEY` from env, `STEP_CODE=1 ./submit.sh` to deploy helper, then `STEP_CODE=2 HELPER_ADDRESS=0x… BET_AMOUNT=100000000 REQUIRED_OUTCOME=0 ./submit.sh` (approves helper and calls `attack`). Keys never printed/written; no key-bearing URLs in files.
- Preflight aborts: wrong chain id, game codehash mismatch, USDT balance <1.1448e18, bettingToken mismatch, minRequiredAmount >1e8, missing env gates/key, step 2 without helper. Evidence dry-run log `evidence/dry_run_ex190.log`; fork/state-override simulations in `evidence/fresh_state.json` at block 220139468.
- Private mempool: no opBNB private relay found; direct sequencer submission; atomic helper computes outcome in-tx and sweeps to owner; simulate immediately pre-broadcast.
- Rollback/exit plan: if attack reverts `outcome0`/`No rewards`, helper persists for retry on later block or `rescue(token)`; if step 1 deploys but step 2 fails, no funds locked (only dust gas/allowance); revoke USDT approval with `approve(helper,0)` if desired; claimed USDT is swept to deployer in the same tx. No broadcast/sign/transfer performed by this campaign.

## 10. Verdict and reasoning

**NO-GO — category `no_go`.** The bug is live, permissionless, atomic, and proven on fresh opBNB state at block 220139468 (codehash unchanged); max target extraction is **$1.149 net** (outcome 2; outcome 1 typical **$1.115**) after CubiSwap exit and gas, and the entire protocol-wide contract holdings ceiling is **$2.525 < $5** (including non-drainable staking, blocked 0x859c, and Alchemist balances). Minimum capital is dust ($0.00042; fits $500) and no flashloan is needed (Pancake V3 USDT flash technically feasible at 0.05% with 2,640,242.80 USDT liquidity, but unnecessary). Not loopable (0 loops). Fixed ETH→opBNB funding and opBNB→ETH repatriation fees/minimums are ≥$1 and consume the position, so realizable ETH-treasury value is ≤$0. What would flip the verdict: a new large deposit into the game or another drainable White contract (>~$5 net on one target or aggregate after costs), or a White token/owner-asset drain path (none in deployed code). Residual caveat: opBNB public RPC prunes/varies historical state; fresh pin evidence and raw batch responses are saved, and exact ETH↔opBNB bridge/CEX fees remain UNVERIFIED but are not threshold-decisive.

## 11. Evidence index

- `evidence/fresh_state.json` — primary fresh pin `220139468` hash `0x560b…7165` timestamp `2026-12-24T22:36:37Z`: raw batched state reads (game getters/storage, USDT slot-0 checks, 27 contract code/native/token balances, 5 pools, flash pool, gas oracle), fresh `eth_call` state-override sims outcome1/2/0/zero-balance, sibling sims, runtime sha256.
- `evidence/fresh_prices.json` — fresh DefiLlama (`1798151827`) + CoinGecko (`1798151832`) prices.
- `evidence/calculations.json` — full arithmetic: target net/total, exit quotes, holdings ceiling $2.525370, flashloan math, loopability, dossier reconciliation.
- `evidence/flashloan_proof.json`, `evidence/pancake_v3_pool.json`, `evidence/exit_pairs.json`, `evidence/gas_l1_fee.json`, `evidence/bridge_routes.json`, `evidence/negative_controls.md`, `evidence/UNVERIFIED.md`.
- Prior-pin supporting evidence preserved: `live_state.json` (block 220107032 raw state), `extra_state.json`, `sim_main_attack.json` (220107829), `sim_siblings.json` (220109639), `sim_bnb.json` (220109988), `sim_outcome2_and_controls.json` (220108855), `sim_minbet.json`, `negative_zero_balance.json`, `selectors_1e9a.txt`, `protocols_opbnb.json`, `gecko.json`, `dexscreener.json`, `prices.json`, `dry_run_ex190.log`.
- UNVERIFIED blockers: exact live ETH↔opBNB CEX/bridge fee/minimum (interfaces JS/API-gated; any fixed fee ≥$1 vs $1.149 gross); 0x859c BNB variant requiring WTE staking (direct path reverts; not counted as proven; balance included in $2.525 ceiling); Alchemist 3-contract family not individually proven; unverified source code (behavior proven on deployed runtime bytecode); Venus/Kinza exact flash interfaces not individually called because capital is dust and Pancake V3 flash feasibility already shown. None can lift the ceiling above $5.
