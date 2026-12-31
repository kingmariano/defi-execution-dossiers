# EX-410 — Revoluzion — BSC

**Verdict:** GO · **Category:** maturity_gated
**Confidence:** HIGH · **State checked at:** 2026-12-30T05:28:51Z / BSC block **142,311,845** (hash `0x60497b26b72f6a0cb21ddcf3f1ea06efd8a9a8f125e1b43145a3821412bc8f4c`)
**Dossier:** `extractables/conditional/EX-410-revoluzion-rds-predictable-rng.md` · **Broadcast package:** `broadcast/`

## 0. TL;DR

`RevoluzionRDS` has a deterministic, publicly-computable "randomness" generator: `RandomNumberGenerator.getRandomNumber` hashes the public `keyHash` and the public `keccak256(idLottery, currentTicketId)`, and `userInitiateLotteryFinalize` is callable by anyone. Both live BSC lotteries are expired `Open` rounds with dormant pools: **12.017873679796658107 BUSD** (round 9) and **4.757405400000000001 USDT** (round 4). Finalize the expired rounds, buy six bracket-covering tickets for the predictable next-round number, wait the mandatory **86,400 s** lottery duration, finalize, and claim all six brackets.

Fresh fork at block **142,311,845** (2026-12-30T05:28:51Z) reproduces the full sequence: BUSD net **+8.779449822686381056 BUSD**, USDT net **+4.65676303254 USDT** (gross net **$13.4129** at live prices). After L1 gas, bridges, ticket swap and exit costs (**≈$1.07**), **expected all-in net ≈ $12.34** from the ETH treasury, **min capital ≈ $7.63** (well under $500). It is one-shot per pool and time-gated by 1 day; **GO, maturity_gated**, maturity = execution timestamp + 86,400 s (earliest 2026-12-31T05:40Z if kicked off 2026-12-30T05:40Z). Primary execution risk is the **last-buyer race** (any ticket after yours changes `currentTicketId` and the predicted number); use a private BSC RPC and buy in the final blocks before `endTime`.

## 1. Dossier re-derivation against live state

**Deployed code and live state at fresh pin 142,311,845** (raw calls `evidence/raw_reads_bsc.json`, header `evidence/pin_block.json`, verified sources saved in `evidence/source/rds_busd.sol` and `rds_usdt.sol`):

- `RevoluzionRDS` BUSD `0xD4D1966740Dce06C0d1ca5C542e134BFB14062c8`: 18,980 B, codehash `0x2d669da8e51be24bd3b64a482f297324a953e07a484f2f4becd6e65a27186c94`; solc 0.8.19 verified; `lotteryToken=BUSD`, `randomGenerator=0x43dA1e5efb255e6323Ba2C17F57304A434d25071`.
- `RandomNumberGenerator` BUSD `0x43dA1e5efb255e6323Ba2C17F57304A434d25071`: 3,117 B, codehash `0xf19185642d77a25a7416b54c1129449a0bcbdc493209cf3beac6b47da94ac9ee`; `keyHash()=0x1909f7d3020a2dbdcce0b3fe7fb6df3be5261950f463f6831d859a7ea367f05f`, `latestLotteryId=8`, `randomResult=1,171,120`.
- `RevoluzionRDS` USDT `0x2e1C15023B53B2e9C3d22ee7f3AB4Fa33a10d369`: 23,191 B, codehash `0x95b346a2dedb6431865dd36f135c571f942901bf317f76604d4e65c1c1853ffc`; solc 0.8.25 verified; `lotteryToken=USDT`, `randomGenerator=0x35133F6cC40c9A0eEA87DA2B170b10C5E7e919ff`.
- `RandomNumberGenerator` USDT `0x35133F6cC40c9A0eEA87DA2B170b10C5E7e919ff`: 2,503 B, codehash `0x5c546496b92e41cb48cb87c7a6f2de190eb5d7c4ca0d98a94df7b3e2dd7a7014`; `keyHash()=0xb8e5ee154332fbef1fc309ba324eecdfe4df42100d3d589b548a799f7b263481`.

Live round state:
- BUSD round 9: status Open(1), start 1744470698, end 1744557098 (Apr 2025), ticket price 1 BUSD, discount divisor 500, breakdown `[200,400,900,1500,2500,4500]`, treasury fee 1000 (10%), first ticket 14, `amountCollected=11.572160274921458101 BUSD`, currentTicketId **17** (3 tickets), contract balance **12.017873679796658107 BUSD**, duration **86400 s**, pendingInjectionNextLottery 0.
- USDT round 4: status Open(1), start 1745952806, end 1746039206, ticket price 0.1 USDT, discount divisor 1000, breakdown `[100,400,1000,1500,2500,4500]`, treasury fee 100 (1%), first ticket 51, `amountCollected=4.7574054 USDT`, currentTicketId **51** (0 tickets), contract balance **4.757405400000000001 USDT**, duration **86400 s**.

**Bug path in deployed code** (verified source):
```solidity
function getRandomNumber(uint256 theSeed) external {              // no access control
    latestRequestId = keccak256(abi.encodePacked(keyHash, theSeed));
    randomResult = uint32(0.001 gwei + (uint256(latestRequestId) % 0.001 gwei));
    latestLotteryId = ILottery(lottery).viewCurrentLotteryId();
}
// _closeLottery(id):
randomGenerator.getRandomNumber(uint256(keccak256(abi.encodePacked(idLottery, currentTicketId))));
```
`keyHash` is public, and `idLottery`, `currentTicketId` are public state. `userInitiateLotteryFinalize(id)` is unauthenticated; it closes, draws and opens the next round. `buyTickets`/`claimTickets` carry `notContract` (`!_isContract(msg.sender)` and `msg.sender == tx.origin`), so execution must be from an EOA (exactly simulated with `prank(ATTACKER, ATTACKER)`). Limits: `buyTickets` requires `block.timestamp < endTime`; `_closeLottery` requires `block.timestamp > endTime`; `lotteryDuration=86400` fixed in state; MIN/MAX lottery length 120 s / 7 d + 5 min; `maxNumberTicketsPerBuyOrClaim=100`.

**Fresh fork proof** (`evidence/fork/fork_test.log`, 4/4 PASS):
- BUSD: finalize round 9 → final `1,598,257`, round 10 `amountCollected=10.414944247429312287 BUSD`; predicted final for ticket id 17+6=23 is **1,215,116**; tickets `[1000026,1000216,1006116,1025116,1315116,1215116]` cost **5.94 BUSD**; after warp `endTime=1798694931` finalize round 10 draws `1,215,116`; payout **14.719449822686381056 BUSD**; net **+8.779449822686381056 BUSD**; pool after 0.445713404875200011 BUSD (old stranded residual).
- USDT: finalize round 4 → final `1,753,496`, round 5 `amountCollected=4.709831346 USDT`; predicted final for id 51+6=57 is **1,222,698**; tickets `[1000008,1000798,1003698,1032698,1322698,1222698]` cost **0.597 USDT**; finalize draws `1,222,698`; payout **5.25376303254 USDT**; net **+4.65676303254 USDT**; pool after 1 wei.
- Negative controls: contract caller `buyTickets` reverts (`notContract`), and buying after `endTime` reverts (`RDS has over`).

**Dossier vs live difference table**

| Dossier claim | Fresh live observation (block 142,311,845) | Difference |
|---|---|---|
| Pin block 142,231,916, ts 1798572555 | Pin 142,311,845, ts 1798608531 = 2026-12-30T05:28:51Z | +79,929 blocks; state unchanged (same rounds, ids, balances, keyHashes) |
| BUSD round 9 / ticket id 17 / pool 12.017873679796658107 | Identical | none |
| USDT round 4 / ticket id 51 / pool 4.757405400000000001 | Identical | none |
| Predicted finals 1,215,116 (BUSD), 1,222,698 (USDT) | Identical | none |
| USDT attacker net `4.656763032540000001` (dossier log/table) | Fresh fork net **4.65676303254** (payout 5.25376303254 − cost 0.597); contract retains 1 wei | Dossier overstated by 1 wei (1e-18 USDT); immaterial |
| Combined gross net $13.4073; gas < $0.14; "no bridging needed" | Gross net $13.4129 at live prices; **all-in from ETH treasury $12.34** after L1 gas $0.561, inbound $0.084, ticket swap $0.035, BSC gas $0.157, exit $0.238 | Dossier omitted ETH→BSC funding/repatriation costs (~$1.07) |
| Dossier gas estimate ~3M gas/leg (test incl. overhead) | Measured exploit calls: 2,444,911 gas BUSD, 2,554,684 gas USDT; all-in budget 6.81M including approvals, swaps, exit bridge | Dossier rough; all-in gas still only $0.157 on BSC |
| "No flashloan needed" | Confirmed: $6.54 ticket principal dust; atomic flashloan impossible (24h + EOA-only) | Agree, with proof in §4 |

Bug still present? Yes — code hashes unchanged, rounds still Open/expired, keyHashes/owners unchanged, no pause. Path reachable: yes (fork 4/4 PASS at fresh pin).

## 2. Cross-chain funding and repatriation (ETH treasury)

- **ETH → BSC BNB (gas + ticket capital):** live LI.FI quote (2026-12-30T05:45:22Z, raw in `evidence/bridge_quotes.json`): **0.0045 ETH → 0.015192685399490708 BNB**, tool Relay depository (source tx to LI.FI Diamond `0x1231DEB6f5749EF6cE6943a275A1D3E7486F4EaE` on Ethereum, chain 1), L1 gas estimate 0.000357047623008 ETH (~$0.56), execution ~1 s; total input-side fees ≈$0.064 incl. LI.FI 0.25% ($0.0177) and relayer service. Fallback: LayerSwap via LI.FI 0.005 ETH → 0.01703601 BNB (~24 s; quote in `bridge_quotes.json`) or CEX withdrawal BNB (KYC). Minimum bridging: 0.0043 ETH quote yields 0.0145183 BNB (insufficient for gas buffer); 0.0045 ETH chosen as executable min.
- **On BSC:** swap BNB to exact ticket capital on PancakeSwap V2 Router `0x10ED43C718714eb63d5aA57B78B54704E256024E` / Factory `0xcA143Ce32Fe78f1f7019d7d551a6402fC5350c73`: `getAmountsIn(5.94 BUSD) = 0.012955026573111119 BNB`; `getAmountsIn(0.597 USDT) = 0.001302303594685955 BNB`; total **0.014257330167797074 BNB**. Pairs: BUSD/WBNB `0x58F876857a02D6762E0101bb5C46A8c1ED44Dc16` (~7,729 WBNB / 3.55M BUSD), USDT/WBNB `0x16b9a82891338f9bA80E2D6970FddA79D1eb0daE` (~6.21M USDT / 13,517 WBNB). Slippage/fee loss ≈0.5% (~$0.035 total).
- **BSC gas:** gas price 50,000,000 wei (0.05 gwei), baseFee 0; measured exploit 4,999,595 gas + intrinsic/approvals/swaps/exit-bridge budget 1,808,000 gas = **6,807,595 gas → 0.00034037975 BNB ($0.157)**. A 10× gas spike costs <$1.6 and leaves net >$10.
- **BSC → Ethereum (repatriation of proceeds):** raw quotes in `evidence/bridge_quotes.json`: BUSD gross 14.719449822686381056 → **0.0092436 ETH** via LI.FI LayerSwap (~27 s; fees ≈$0.174 incl. LiFi+LayerSwap; BSC gas 0.00002915 BNB); USDT gross 5.25376303254 → **0.003289033744710548 ETH** via LI.FI Near Intents (~44 s; alternative Relay USDT route quoted ~4–5 s). Combined ETH out **0.012532633744710548 ETH ≈ $19.699**; total exit loss ≈$0.238. Fallback: swap profits to WBNB on PancakeSwap and bridge via Relay/Near; or swap to USDT and Relay USDT→Ethereum USDT, then swap to ETH (adds L1 swap gas).
- **Net repatriated value:** gross stable payout value $19.9368; all-in costs $1.0745; net **$12.3384** including residual 0.000594975 BNB ($0.274) left on BSC; ETH-only realized net **$12.065**. Expected net at maturity **$12.34** (optimized funding leaves no residual; conservative executable 0.0045 ETH quote leaves residual BNB). Gas token (BNB) is acquired automatically by the LiFi/Relay route.

## 3. Private mempool / front-running

BSC has a public P2P mempool and competing MEV builders. Exact private routes:
- 48Club Privacy RPC `https://privacy.bsc-rpc.com` (public, chain 56); builder endpoint `https://puissant-builder.48.club/` with `eth_sendPrivateTransaction` (raw signed tx) or `eth_sendBundle`. Use via `PRIVATE_RPC_URL=https://privacy.bsc-rpc.com ./run.sh --broadcast`.
- PancakeSwap MEV Guard `https://bscrpc.pancakeswap.finance` (free private submission).
- bloXroute Protect BSC `https://bsc.rpc.blxrbdn.com` (or Cloud API `bsc_private_tx` with your own key; parameter `mev_builders=48club,blockrazor,...`).

Copycat/front-run analysis: the exploit is public and deterministic, but the only profitable ticket set depends on the **final** `currentTicketId` just before `endTime`. A searcher who sees your `buyTickets` can buy 6 tickets after yours (changing `currentTicketId`) and steal the rollover; alternatively an unauthorised taker can call `userInitiateLotteryFinalize` first (this only starts the clock and does not steal). Mitigation: submit the 6+6 `buyTickets` in the final 1–2 blocks before each round's `endTime` via private RPC/builder, keep predicted numbers off public channels, then finalize immediately after `endTime`; `OP=finalize` aborts if `currentTicketId != 23 / 57`. Because both rounds have been dormant since Apr 2025 and pools are ~$13, economic copycat risk is low but non-zero; worst-case loss ≈$7.6 (tickets + gas/bridge).

## 4. Flashloan feasibility

All hypotheses tested with exact live state and fork negative controls:

1. **Atomic flashloan of required asset (BUSD/USDT):** **impossible**. The path requires two state-changing phases separated by **86,400 s** (`buyTickets` requires `block.timestamp < endTime`; `_closeLottery` requires `block.timestamp > endTime`; `endTime = finalize_timestamp + lotteryDuration=86400`), so no single transaction can borrow and repay. Additionally `buyTickets` and `claimTickets` are `notContract` (`!_isContract(msg.sender)` **and** `msg.sender == tx.origin`); any flashloan receiver contract calling them reverts (fork negative control `test_negative_control_contractBuyer_reverts` PASS, revert data len 100 = `"Contract not allowed"`). Even an EIP-7702 delegated EOA has `extcodesize > 0` and fails `_isContract`. No provider/asset/amount/fee matters because the EOA-only + multi-block gate is absolute; BSC lenders (Aave V3/Balancer etc.) cannot bridge it.
2. **Acquisition-only flashloan:** not applicable/feasible for same reasons: borrowing 5.94 BUSD + 0.597 USDT (~$6.54) and repaying from claim proceeds requires holding the debt across 24 h; no undercollateralized 24 h lender exists, and contract callers are blocked by `notContract`. Capital is dust ($6.54) versus $500 budget.
3. **LP/receipt/PT token flashloan:** not applicable — tickets are internal `mapping(uint256 => Ticket)` entries, non-transferable and non-tokenized; no LP/receipt/PT token represents a ticket position.
4. **Flashloan + collateralized loop:** not applicable — no lending market accepts RDS ticket claims as collateral; the one-day, EOA-only constraints remain; net fee leakage from looping self-funded tickets is negative (each extra self-ticket returns only 90% BUSD / 99% USDT).
5. **Cross-chain / non-atomic variant:** this is the only funding route; own capital from ETH treasury bridged to BNB and swapped to BUSD/USDT (`$7.63` all-in) — evaluated in §2. Best non-atomic funding is exactly this live LI.FI/Relay quote; no flashloan needed.
6. **Final determination:** **unnecessary** — required working capital is $6.54 in stables plus ~$1.09 gas/bridge = **$7.63 << $500**; atomic flashloan is impossible (24 h gate + EOA-only). Recorded: `flashloan_feasible=false`, fee $0.

## 5. Minimum capital and loopability

- **All-in minimum capital:** 0.0045 ETH bridged ($7.067 at $1,571.83/ETH) + Ethereum L1 deposit gas 0.000357047623008 ETH ($0.561) = **$7.63** at the pinned quote (0.0048570476 ETH). Fits the $500 budget with >60× headroom. Optimized exact funding (~0.004324 ETH + L1 gas) is ~$7.36; executable quoted 0.0045 ETH route is $7.63.
- **Costs:** L1 gas $0.561; inbound bridge/fee spread $0.084; BNB→ticket swap loss $0.035; BSC gas $0.157; exit bridge/fee $0.238 → **$1.074** total. Gross net $13.413 → **net $12.338**.
- **Loopability:** **not loopable** (0 repeat loops). Both RDS contracts are one-shot: after you claim all 6 brackets, `pendingInjectionNextLottery = 0` and round 11/6 opens with zero rollover; buying your own tickets in a fresh round loses the 10% BUSD / 1% USDT treasury fee (negative EV). The two pools execute in parallel in the same 1-day window (one BUSD leg, one USDT leg), counted once. Binding constraint: **time (86,400 s lottery duration)** and **last-buyer ordering**; capital is not binding.
- **Decay/stop:** none; profit is fixed by pool balances. If a third party buys tickets in round 10/5 after you, stop and do not expect payout from mismatched tickets; worst-case loss ≤ ticket cost + gas/bridge ≈$7.6.

## 6. Maximum profit and siblings

- **Maximum extractable at current state:** fixed by RDS balances: BUSD `0.9 × 11.572160274921458101 − 0.1 × 5.94 = 8.779449822686381056 BUSD` and USDT `0.99 × 4.7574054 − 0.01 × 0.597 = 4.65676303254 USDT`; total gross net **$13.4129**; **max all-in net from ETH treasury $12.34** (one-shot; cannot capture the 0.4457 BUSD unaccounted BUSD residual or the 1 wei USDT dust — no public sweep). With pre-positioned BSC capital the net would be ~$13.25, but ETH-treasury package nets $12.34.
- **Sibling table** (`evidence/siblings_overlap.json`):

| Target | Chain | Address | Live value / state | Est. extractable | Status | Evidence |
|---|---|---|---|---|---|---|
| `RevoluzionRDS` BUSD | BSC | `0xD4D1966740Dce06C0d1ca5C542e134BFB14062c8` | 12.0179 BUSD; round 9 Open/expired; 3 tickets | +8.77945 BUSD ($8.76) | **Included** primary leg | raw_reads_bsc.json; fork PASS |
| `RevoluzionRDS` USDT | BSC | `0x2e1C15023B53B2e9C3d22ee7f3AB4Fa33a10d369` | 4.7574 USDT; round 4 Open/expired; 0 tickets | +4.65676 USDT ($4.65) | **Included** second leg | raw_reads_bsc.json; fork PASS |
| `RandomNumberGenerator` BUSD/USDT | BSC | `0x43dA1e5e…5071` / `0x35133F6…19ff` | public keyHash/result | root cause | Included | codehash + source |
| `DiamondDistributor` old | BSC | `0xA72a15369Fe9840a20c40F18b1695eF168fFFa77` | **0.340103398449431927 BUSD** (balance verified live; codehash `0x66fed0e0…`) | ≤$0.34 gross | Secondary dossier claim (`manualAddHolders` missing onlyOwner / claim double-count); **UNVERIFIED in this run**, not in headline | balance live; dossier notes |
| Other RDS/RNG | BSC / other | — | inventory has exactly 2 `RevoluzionRDS` + 2 RNG; 108 owner-57 creations none other lottery | $0 | No sibling | contract_inventory.json |
| Overlap | all 416 pocs / EX-01..EX-409 | — | no other dossier/report targets these addresses; EX-160/305/325 are unrelated protocols | — | No duplicate | pocs/INDEX.csv grep |

- **What caps total:** pool balances (fixed), 10%/1% treasury fee, 2 pools only, no other RDS deployments found. 108 client token creations by owner `0x57b2…` have no target custody.

## 7. Timing, locks and maturity

- **Gate:** round `endTime = block.timestamp_at_finalize + 86,400 s`. `lotteryDuration` is fixed at 86400 on both contracts (owner-only update function exists but live value is 86400 and owner dormant since Apr 2025). Cannot be shortened permissionlessly; no secondary market/early exit for tickets or pending rollover. No keeper/oracle/victim action needed; finalize is permissionless, and anyone can do it, so monitor and act promptly.
- **Exact maturity:** from execution timestamp **T0** of `userInitiateLotteryFinalize(9)` and `(4)`, `endTime = T0 + 86,400 s`; finalize/claim can occur at `block.timestamp > endTime` (earliest `T0 + 86,401 s`). For an earliest T0 of **2026-12-30T05:40:00Z**, earliest maturity is **2026-12-31T05:40:01Z**; maturity_days = **1.0**.
- **Dated calendar (example; exact dates shift with actual T0):**
  - **2026-12-30 ~05:40 UTC (T0):** bridge 0.0045 ETH → BNB (Relay ~1 s), swap to 5.94 BUSD + 0.597 USDT, call `OP=kickoff` (finalize rounds 9 & 4). Round 10/5 open; `endTime = 2026-12-31T05:40Z`.
  - **2026-12-30 05:45 → 2026-12-31 05:39 UTC:** waiting period; optionally place tickets at T0 (prediction valid only if no other buyer) or safer at the end.
  - **2026-12-31 ~05:39:30 UTC (last blocks before endTime):** `OP=buy` privately; be the last ticket id (23/57).
  - **2026-12-31 ~05:40:01 UTC:** `OP=finalize` immediately after endTime (asserts ticket id 23/57; draws 1,215,116 and 1,222,698).
  - **2026-12-31 ~05:41 UTC:** `OP=claim`; receive 14.71945 BUSD + 5.25376 USDT; swap/bridge to ETH via LI.FI (~30–45 s); funds back on Ethereum by **~05:45 UTC**. Total elapsed ≈1 day + ~5 min.

## 8. Risk assessment

| Risk | Likelihood | Impact | Mitigation | Residual |
|---|---|---|---|---|
| Smart contract: owner/key changes `keyHash`/RNG or closes rounds before us | L | H | Preflight checks codehashes/keyHash/token/RNG; owner dormant since Apr 2025; `changeRandomGenerator` requires Claimable status; abort on mismatch | Low; owner EIP-7702 delegated EOA can still act |
| Smart contract: deployed code differs/upgraded | L | H | Verified source + bytecode hash per pin; run.sh rechecks all four codehashes before broadcast | Negligible |
| Execution: last-buyer race / third party buys after us (`currentTicketId` changes) | M | H | Buy privately in final 1–2 blocks before `endTime`; `OP=finalize` asserts id 23/57 and aborts; re-derive prediction from live ticketId; dormant rounds lower risk | Ticket cost at risk ≈$6.58 |
| MEV/front-running: copycat steals rollover or sandwiches BSC swaps | M | M | 48Club/PancakeSwap MEV Guard/bloXroute private RPC; slippage limits on PancakeSwap; final-block buy; keep prediction off public channels | Residual copycat risk; loss bounded |
| Market: BUSD/USDT depeg or exit price move | L | L | BUSD/USDT ≈$0.998–0.999; exit ~$19.9 across deep pools (>$1M each) + LI.FI exit; stable price risk < $0.1 | Low |
| Bridge: Relay/LayerSwap failure/delay or quote change | L | M | Live quotes saved; fallback LayerSwap 24 s / CEX; small ~$7.6 exposure; if failed before kickoff return funds | Fixed ~$0.3 round-trip cost |
| Execution: gas spike/RPC failure/wrong chain | L | L | BSC gas 0.05 gwei; 10× spike costs <$1.6; run.sh chain/code/state guards; keyless RPC fallback | Low |
| Counterparty: treasury/operator changes or drains | L | M | `userInitiateLotteryFinalize` is permissionless; treasury only gets coded fee; monitor pool balances before kickoff | Low |
| Token behavior: fee-on-transfer/nonstandard stablecoin | L | L | BUSD/USDT canonical Binance-Peg, 18 decimals, no fee-on-transfer observed; fork transfers exact | Negligible |
| Regulatory/legal: BSC lottery/gambling, sanctions, KYC | L | M | On-chain permissionless, small size; user should ensure jurisdiction permits; no CEX custody needed | Low–medium jurisdiction dependent |

**Worst-case loss:** ticket costs **5.94 BUSD + 0.597 USDT ≈ $6.58** (if competitor changes final number and tickets lose) + bridge/L1/gas **≈ $1.0** = **≈$7.6**, plus any residual BNB recoverable. Even if the entire position is lost, it is small. No principal lock beyond the 1-day wait and stablecoin value.

## 9. Execution package

Files in `broadcast/`: `README.md` (commands, addresses, expected outputs, abort conditions, private-mempool route, rollback), `run.sh` (dry-run default; guarded `--broadcast` requiring `CONFIRM_BROADCAST=YES` + `PRIVATE_KEY` + keyless RPC), `submit.sh` (guarded per-tx submitter), `unsigned_txs.json` (10 unsigned calldata templates for approve/kickoff/buy/finalize/claim on both legs), `script/RevoluzionRdsOps.s.sol` (Foundry script with fork simulation at pin + guarded stages), `foundry.toml`.

Exact commands and env names are in `broadcast/README.md`. Preflight checks: chain 56, 4 target codehashes, keyHash/token/RNG, pool balances at pin, round statuses, ticket ids 23/57, finalNumber 1215116/1222698. Expected dry-run output: BUSD net `8779449822686381056`, USDT net `4656763032540000000`, predicted finals `1215116` / `1222698`. Simulation evidence: `evidence/fork/fork_test.log` (4/4 PASS) and `broadcast/run.sh` dry-run log in §11. Private-mempool submission: `PRIVATE_RPC_URL=https://privacy.bsc-rpc.com OP=buy ./run.sh --broadcast` or `submit.sh` with `ETH_SEND...` equivalent.

**Rollback/exit plan:** if kickoff lands and you abandon before buy, no on-chain rollback; swap any leftover BUSD/USDT/BNB back to BNB and bridge back via LI.FI (loss ≈ bridge/swap fees ~$0.35 + gas). If buy lands and final prediction is invalidated by a competitor, your tickets are sunk (~$6.58); do not send more capital; optionally finalize after endTime if nobody else does and claim any accidental lower-bracket win; otherwise write off. If only one leg is bought, the other can be skipped; finish or abandon independently. After claim, swap gross payouts to ETH using the quoted LI.FI routes; revoke max allowances to RDS contracts if desired.

## 10. Verdict and reasoning

**GO — `maturity_gated`.** The deterministic-RNG bug is live, verified in deployed code and fresh fork; both pools are intact and dormant. Fresh fork net: +8.77945 BUSD + 4.65676 USDT = **$13.4129 gross**, **$12.34 all-in net** from ETH treasury; min capital **$7.63** (<$500). **Maturity gate:** 86,400 s (1 day) from kickoff; earliest maturity **2026-12-31T05:40:01Z** for T0 2026-12-30T05:40Z. One-shot, not loopable. Primary residual risk: last-buyer race — use private BSC RPC and buy in the final blocks before endTime. Caveats for parent: dossier's $13.407 headline overstates net by ~$1.07 (omitted bridge/L1/exit costs) and USDT profit by 1 wei; corrected expected net **$12.34**; DEX/LiFi quotes are point-in-time and fixed costs vary modestly. Secondary DiamondDistributor (~0.34 BUSD) not verified/fork-tested and excluded.

## 11. Evidence index

- `evidence/pin_block.json` — BSC chain 56, pin 142,311,845, hash `0x60497b26…2bc8f4c`, timestamp 1798608531 (2026-12-30T05:28:51Z), gasPrice 50,000,000 wei, RPC response.
- `evidence/raw_reads_bsc.json` — 54 raw `eth_call`/code/balance responses at pin (both RDS, both RNG, BUSD/USDT) with decoded values.
- `evidence/source/rds_busd.sol`, `rds_usdt.sol`, `evidence/source_verification.json` — verified BscScan sources, compiler settings, sha256 and deployed codehashes.
- `evidence/fork/RevoluzionRdsFresh.t.sol`, `evidence/fork/foundry.toml`, `evidence/fork/fork_test.log` — fresh-pin fork PoC: 4/4 PASS, gas measurements, negative controls (contract caller revert, buy-after-end revert).
- `evidence/bridge_quotes.json` — raw LI.FI quotes: inbound ETH→BNB 0.0045/0.0043/0.005, exits BUSD/USDT gross→ETH and Relay alternative.
- `evidence/live_prices.json` — DefiLlama ETH/BNB/BUSD/USDT at timestamp 1798609522.
- `evidence/dex_exit_liquidity.json` — PancakeSwap V2 pairs, reserves, getAmountsIn/Out at pin.
- `evidence/economics.json` — full arithmetic: gross, each cost component, residual BNB, net $12.34 (ETH-only $12.065), min capital $7.63.
- `evidence/siblings_overlap.json` — sibling/overlap table and DiamondDistributor live balance.
- `broadcast/run.sh` dry-run result: `sim_pin_block 142311845`, `sim_busd_net_profit 8779449822686381056`, `sim_usdt_net_profit 4656763032540000000`, mode DRY_RUN_FORK_SIMULATION_ONLY_NO_BROADCAST.
- UNVERIFIED: DiamondDistributor secondary exploit path (not fork-tested; ≤$0.34 BUSD, excluded); exact future bridge quotes/gas at execution time (quotes saved from 2026-12-30T05:45Z; deterministic on-chain amounts unaffected).
