# EX-170 — Musical Chairs — Arbitrum One

**Verdict:** NO-GO · **Category:** `no_go`
**Confidence:** HIGH · **State checked at:** 2026-12-24T21:55:29Z / pinned block **536405237** (`0xd56f069519d609413d017d17aa9477a1b94598e38e4573f97151f1d57eab48f8`, timestamp 1798149329)
**Dossier:** `extractables/conditional/EX-170-musical-chairs-stale-stake-refund.md` · **Broadcast package:** `broadcast/`

## 0. TL;DR

- **Live bug confirmed, but not extractable by the user wallet:** `MusicalChairsGameV5.requestRefund(115)` pays the global `stakeAmount = 0.0022 ETH` while game 115's depositor paid `0.0007 ETH`; no per-game stake snapshot exists. However the call is **actor-gated** to the registered depositor `0xFb08b0319953ECD7Ab209476F0222fcd34F3AFca` (`depositedPlayers[msg.sender] == true`). Fresh fork test at block 536405237 confirms any other caller reverts `NoDepositFoundForRefund()` (`0xbb8a5fa2`) and `permissionlessTimeoutRefund(115)` reverts `GameAlreadyEnded()` (`0x919142bc`).
- **Even if the depositor key were controlled, the economics fail the $5 floor:** gross over-refund is `0.0015 ETH` = **$2.3211** at Chainlink ETH/USD `$1,547.39284921` (pin); all-in net over the historical deposit after Arbitrum gas, L1 data fee, Across forward fee, Ethereum L1 funding gas, and Across return fee is **$2.2629**. The live depositor balance (`304,773,000,000 wei`) is also below the conservative max-fee gas estimate (`4,691,646,187,866 wei`), so a ~`4.387e12 wei` top-up is needed even for that actor.
- **Expected net now to the user's wallet = $0.00** (cannot satisfy `depositedPlayers[msg.sender]`); max theoretical if the depositor key were controlled = **$2.26**.
- **Minimum new working capital** from the Ethereum treasury = `0.00035 ETH` funding + `0.00001384 ETH` L1 gas = **$0.56** (plus the live depositor needs a ~$0.0068 gas top-up). The historical `0.0007 ETH` ($1.08) deposit is already sunk/locked and is returned as part of the refund.
- **NO-GO reason:** actor-gated to a specific third-party depositor address and, even for that actor, all-in net `$2.26 < $5`; no permissionless path exists and game 115 is the only cancelled/failed game with `depositCount > 0`.

## 1. Dossier re-derivation against live state

- **Protocol / chain / addresses:** Musical Chairs (`MusicalChairsGameV5`) on Arbitrum One (`chainid 42161`). Proxy `0xEDA164585a5FF8c53c48907bD102A1B593bd17eF` (170-byte ERC1967 proxy, keccak `0x864cc9ad53b338b82da1f7cab85ab0b3d5c8861acb422b6fec63cf36234f36a6`); EIP-1967 implementation slot `0x360894a1...d382bbc` = `0xf19893332d51481733de86363b0e9e9070a2a55b` (code size 20,077 bytes, keccak `0x9fee8f6aa4ae9e2060015692c56d85cc8156dd603a41a84cccdc99984b6a689e`), verified source `MusicalChairsGameV5` (solc 0.8.24) in `evidence/verified_sources/`. Live code unchanged from the dossier's verified source.
- **Fresh state at pin 536405237 (raw calls in `evidence/live_state_pin.json`):**
  - `stakeAmount() = 2,200,000,000,000,000` wei (0.0022 ETH); `platformCommissionBps() = 300`; `nextGameIdToCreate() = 139`; `owner() = 0xD0fe7416Dd4Fa719fB104894644F9C3586660325`; `backendAddress() = 0x85a6FaF0Ae7f9464267E1461Bc290024D807F886`; `accumulatedCommission() = 756,000,000,000,003` wei.
  - `getGameInfo(115)`: id 115, state **Cancelled (2)**, players `[0xEa9F0AEB72F04229EB36D05fb8a0904DD1C2Abc4, 0xF9AAdC976D2D3506Cb0482B14716fb143C58319e, 0xFb08b0319953ECD7Ab209476F0222fcd34F3AFca]`, `depositCount = 1`, `createdAt = 1776025009`, `endedAt = 1776025191`, loser `0x0`.
  - `getPlayerDepositStatus(115, 0xFb08...) = true`; `refundClaimed(115, 0xFb08...) = false`; attacker-equivalent `getPlayerDepositStatus(115, 0xA11C...) = false`.
  - Proxy balance `= 5,379,833,333,333,336 wei` (0.005379833333333336 ETH); depositor balance `= 304,773,000,000 wei`.
- **Bug path in deployed code (`MusicalChairs.sol` verified source, `requestRefund`):** checks only `game.state == Cancelled || Failed`, `refundClaimed[gameId][msg.sender] == false`, `game.depositedPlayers[msg.sender] == true`; sets flags, decrements `depositCount`, then `(bool sent,) = msg.sender.call{value: stakeAmount}("")`. It never records per-game/per-deposit stake, so the **current** global `stakeAmount` (0.0022 ETH) is paid on a 0.0007 ETH deposit. `permissionlessTimeoutRefund` has the same global-stake bug but requires the caller to be a deposited player and a non-terminal game; game 115 is Cancelled so it reverts `GameAlreadyEnded()`. `initializeV5()` is publicly callable (`version 4`) but empty (`reinitializer(5)` with empty body); fork test shows balance/state unaffected.
- **Historical verification (`evidence/live_state_pin.json`, `evidence/dossier_pin_compare.json`):**
  - Deposit `GameDeposit(115, 0xFb08..., 700000000000000)` verified at block 451,828,477 (`0x1aee5afd`), tx `0xf660d9c64ab6c51f5e7b044572f7f56af5df46efd1f1e94e8748d727d8af8f4e`, value `0x27ca57357c000` = 0.0007 ETH.
  - Cancellation tx `0xe4d1fac68b15b9d47b121dc6cf839b75145bd135dcdb032a4021a9544b04209f` verified at block 451,829,168 (`0x1aee5db0`) from backend `0x85a6...`.
  - All four `StakeAmountSet` logs verified at exact dossier blocks: 369,320,523 (`0.05 -> 0.025`), 386,454,320 (`0.025 -> 0.002`), 420,906,724 (`0.002 -> 0.0007`), 460,974,504 (`0.0007 -> 0.0022`). Game 115 was created/ended in the 0.0007 era.
- **Dossier differences reconciled:**

| Item | Dossier claim | Fresh live observation (pin 536405237) | Assessment |
|---|---|---|---|
| Implementation address | `0xF19893332D51481733DEd86363b0e9e9070a2A55B` (41 hex chars, invalid) | `0xf19893332d51481733de86363b0e9e9070a2a55b` (40 hex chars from slot) | Dossier typo; code/behavior matches source |
| `stakeAmount` | 0.0022 ETH | `2,200,000,000,000,000` wei | Match |
| Proxy balance | `5,379,833,333,333,336` | same | Match |
| Game 115 | Cancelled, depositCount 1, depositor true/refundClaimed false | same | Match |
| Actor restriction | only registered depositor can claim; arbitrary caller reverts | fork-proven: attacker `requestRefund` reverts `0xbb8a5fa2`, `permissionlessTimeoutRefund` reverts `0x919142bc`, depositor `eth_call` succeeds | Match |
| Historical deposit/stake changes | 0.0007 deposit; four stake changes | all logs/txs verified at exact blocks | Match |
| ETH/USD | $1,519.03 | **$1,547.39284921** (Chainlink `0x639Fe6ab55C921f74e7fac1ee960C0B6293ba612`) | Price/time difference; gross over-refund $2.3211 vs dossier $2.28 |
| Net economics | ~$2.27 net | **$2.2629 net over historical deposit** after all current costs | Similar; below $5 |
| Depositor gas | Not mentioned; gas estimated ~$0.0055 | depositor balance `304,773,000,000` wei < conservative max-fee gas estimate `4,691,646,187,866` wei (115,866 gas × 0.040492001 gwei); shortfall ~`4.387e12` wei | **Dossier omission**; top-up required even for depositor |
| Other chains | Ethereum & Base zero value | Ethereum proxy `0x7c01a2a7...` balance 0 at block 26703132; Base proxy `0xEDA...` balance 0 at block 74799733 | Match; no extraction |

- **Is the path reachable?** Code/bug is live and unchanged, but **only** the historical depositor `0xFb08...` can call `requestRefund(115)`. The proxy is also already insolvent against nominal unclaimed liabilities (unclaimed winnings games 97/116/120 ~0.00592 ETH vs balance 0.00538 ETH), so a race with other claimants can make the call revert `ETHRefundFailed()`; no arbitrary attacker path exists.

## 2. Cross-chain funding and repatriation (ETH treasury)

- **ETH → Arbitrum (gas/funding only):** Across V3 SpokePool `0x5c7BCd6E7De5423a257D81B442095A1a6ced35C5` (Ethereum) native ETH `depositV3` → destination SpokePool `0xe35e9842fceaCA96570B734083f4a58e8F7C5f2A` (Arbitrum). Fresh quote (`evidence/cross_chain_quotes_arbitrum.json`): input `0.00035 ETH`, fee `4,477,750,130,518 wei` (~$0.00693), output `0.000345522249869482 ETH`, estimated fill ~2 s, `minDeposit 0.000322557753965847 ETH`, `isAmountTooLow=false`.
- **Ethereum L1 funding tx gas:** 150,000 gas × mainnet gas snapshot `92,266,843 wei` (block 26703129) = `13,840,026,450,000 wei` (~$0.02142).
- **Arbitrum → Ethereum (repatriation of refund):** Across Arbitrum SpokePool `0xe35e9842fceaCA96570B734083f4a58e8F7C5f2A` native ETH → Ethereum SpokePool `0x5c7BCd6E7De5423a257D81B442095A1a6ced35C5`. Exact fresh quote for bridging `0.002540454463273702 ETH`: fee `14,214,567,695,956 wei` (~$0.0220), output `0.002526239895577746 ETH`, fill ~6 s, `minDeposit 0.000322557753965847 ETH`.
- **Gas token:** Arbitrum's native gas token is ETH, so no swap is needed.
- **Fallbacks:** Relay bridge router `0x4cd00e387622c35bddb9b4c962c136462338bc31`; canonical Arbitrum Delayed Inbox `0x4Dbd4fc535Ac27206064B68FfCf827b0A60BAb3f` (~10 min, L1 gas only); or CEX Arbitrum ETH withdrawal. For return: Relay, keep ETH on Arbitrum, CEX withdrawal, or canonical 7-day Outbox.
- **Net repatriated value:** gross over-refund `$2.321089`; total all-in costs `37,623,990,464,340 wei` = `$0.058219` (mainnet gas $0.02142 + Across forward $0.00693 + Arb gas $0.00789 + Across return $0.02199). **Net over historical deposit = `$2.2629`**; net total returned to treasury (including the existing 0.0007 ETH deposit) = `$3.346045`. Minimum new working capital from ETH treasury = `0.00036384 ETH` = **$0.5630** (0.00035 funding + 0.00001384 L1 gas), far below the $500 budget.

## 3. Private mempool / front-running

- **Arbitrum One has no public mempool**; transactions are ordered by the centralized Arbitrum sequencer (FIFO). Flashbots Protect / MEV Blocker do not serve Arbitrum. Private options: own/private Arbitrum RPC, bloXroute Protect for Arbitrum if subscribed (`PRIVATE_RPC_URL`), or direct raw-tx submission to the sequencer endpoint:
  ```bash
  cast publish --rpc-url https://arb1-sequencer.arbitrum.io/rpc "$SIGNED_TX"
  ```
  Standard `RPC_URL` submission also goes to the sequencer, not a gossip mempool.
- **Copycat/front-run analysis:** The call is actor-gated to one address (`0xFb08...`), so a searcher cannot copy the call and claim the refund; any competing call from another address reverts. The only ordering risk is a race with the depositor itself or another legitimate claimant (owner/backend/other games) draining the proxy's `0.0053798 ETH` balance first; that would make `requestRefund(115)` revert with no state change (gas-only loss). Because value is only $2.26 and there is no public mempool, MEV extraction risk is negligible.

## 4. Flashloan feasibility

All hypotheses tested with exact live reads (`evidence/flashloan_evidence.json`, `evidence/live_state_pin.json`):

| Hypothesis | Provider / asset / live liquidity at pin | Fee | Result / exact math |
|---|---|---|---|
| 1. Atomic flashloan of required asset | Required asset = **none** (`requestRefund` is a zero-value call paying ETH to `msg.sender`). For reference: Aave V3 Pool `0x794a61358D6845594F94dc1DB02A252b5b4814aD` aWETH `0xe50fA9b3c56FfB159cB0FCA61F5c9D750e8128c8` holds `14,833,035,046,893,016,156,656` wei underlying WETH (14,833.035 WETH); Balancer V2 Vault `0xBA12222222228d8Ba445958a75a0704d566BF2C8` holds `107,208,212,911,496,962,441` wei WETH (107.208 WETH). | Aave `FLASHLOAN_PREMIUM_TOTAL = 5` (0.05%); Balancer 0 | **Unnecessary and cannot bypass actor gate.** No principal is borrowed; a flashloan contract calling `requestRefund(115)` has `depositedPlayers[contract] == false` and reverts. Fork test confirms attacker call reverts. Reference fee on 0.0022 ETH at Aave 5 bps would be `1.1e12 wei` ($0.0017); Balancer 0. |
| 2. Acquisition-only flashloan | No token/position is acquired; the caller's claim is the historical 0.0007 ETH deposit already recorded for `0xFb08...`. | N/A | Not applicable. |
| 3. LP / receipt / PT token flashloan | No LP/receipt/PT token exists for this native-ETH game denom; refund keyed by player address mapping. | N/A | Not applicable. |
| 4. Flashloan + collateralized loop | No collateral/debt loop; single refund per `(gameId, depositor)` via `refundClaimed` guard; game 115 is the only stale claim. | N/A | Not applicable; loops = 0. |
| 5. Cross-chain / non-atomic variant | Single Arbitrum call by depositor once gas is topped up; no time gate. | N/A | Not applicable; actor gate is address identity, not liquidity. |

**Final determination:** **unnecessary** (capital is dust: principal `0`, new working capital ~$0.56; gas ~$0.0078) **and actor-gated** (flashloan of any asset cannot satisfy `depositedPlayers[msg.sender]` for a different caller). `flashloan_feasible=false`, `flashloan_fee_usd=0`.

## 5. Minimum capital and loopability

- **All-in minimum capital from ETH treasury:** funding `0.00035 ETH` via Across (`350,000,000,000,000 wei`) + Ethereum L1 deposit gas `13,840,026,450,000 wei` = `363,840,026,450,000 wei` = `0.00036384002645 ETH` = **$0.5630** at $1,547.39/ETH. The live depositor balance `304,773,000,000 wei` is insufficient for the conservative max-fee gas estimate `4,691,646,187,866 wei`, so even if the depositor key is controlled, an additional ~`4.387e12 wei` ($0.0068) top-up is needed (part of the gas already included in the economic cost above). The historical `0.0007 ETH` deposit ($1.083) is already locked/sunk; it is included in the refund but is not new capital.
- **$500 budget:** fits easily (~$499.44 headroom for new capital). Capital is not the blocker; the actor gate and <$5 net are.
- **Loopability:** **none** (`loopable=false`, `loops=0`). The mapping `refundClaimed[gameId][msg.sender]` allows one refund per player per game; game 115 has `depositCount=1`. Live scan of all 138 created games at pin shows all 85 Cancelled + 1 Failed games other than game 115 have `depositCount=0`; the one Waiting game (33) has `depositCount=0`; the single Failed game has `depositCount=0`. No second claim or repeatable loop exists.

## 6. Maximum profit and siblings

- **Gross:** refund `0.0022 ETH` − historical deposit `0.0007 ETH` = `0.0015 ETH` = **$2.321089** at $1,547.39284921.
- **All-in net over historical deposit:** `0.0015 ETH` − costs `0.00003762399046434 ETH` (`37,623,990,464,340 wei` = $0.058219) = `0.001462399869127746 ETH` = **$2.262870** (floored to $2.26 in `verdict.json`).
- **Expected net now to the user:** **$0** because the user cannot satisfy the actor gate unless they control `0xFb08...` (unverifiable/assumed not; if they did, expected net would be $2.26). `max_profit_usd = 2.26` is the theoretical net if the depositor key is controlled.
- **Break-even:** for the depositor path to reach $5 net over the historical deposit requires ETH ≈ **$3,419** (costs roughly fixed in ETH); gross over-refund reaches $5 only at ETH ≈ $3,333. Neither is current.
- **Siblings / duplicate table (`evidence/siblings_and_duplicates.json`):**

| Target | Chain | Address | TVL / live capacity | Estimated extractable (net) | Status / evidence |
|---|---|---|---|---:|---|
| Game 115 (target) | Arbitrum One | Proxy `0xEDA16458...17eF` | Contract balance 0.0053798 ETH; claim payout 0.0022 vs 0.0007 deposit | $2.26 if depositor key controlled; **$0 now for user** | live but actor-gated + <$5; `evidence/live_state_pin.json`, `fork_evidence.log` |
| Other cancelled/failed Arbitrum games | Arbitrum One | same proxy | 0 claimable deposits (depositCount=0 on all other ended games) | $0 | no stale path; 138-game scan in `siblings_and_duplicates.json` |
| Ethereum proxy | Ethereum | `0x7c01a2a7e9012a98760984f2715a4517ad2c549a` | balance 0 wei at block 26703132; nextGameId 1; stake 0.044 ETH | $0 | zero contract balance |
| Base proxy | Base | `0xEDA164585a5FF8c53c48907bD102A1B593bd17eF` | balance 0 wei at block 74799733; nextGameId 2; stake 0.005 ETH | $0 | zero contract balance |

- **Duplicate/overlap check:** `pocs/INDEX.csv` lists only EX-170 for Musical Chairs; grep of all other reports/verdicts and `extractables/` found no other Musical Chairs dossier/report. Unique.
- **Cap on total:** single depositor claim, one game, contract already under-collateralized vs nominal liabilities; no larger sibling.

## 7. Timing, locks and maturity

- **Gate:** actor key gate only (`msg.sender` must be `0xFb08...`); game 115 is already Cancelled (endedAt 1776025191) and refundClaimed=false. No oracle print, epoch, report, keeper, reward, liquidation, or time lock; no way to manufacture the actor identity permissionlessly. `permissionlessTimeoutRefund(115)` is permanently unavailable (game already Cancelled) and still requires `depositedPlayers[msg.sender]`.
- **Maturity:** 0 days; `maturity_date=""`; no funds locked beyond the already-historical deposit.
- **Execution calendar (if the depositor key were controlled and economics accepted):** T0 fund ~0.00035 ETH via Across (2 s) + mainnet gas; top up depositor ~4.4e12 wei; T0+minutes run dry-run, then broadcast `requestRefund(115)`; T0+6 s bridge 0.00254 ETH back via Across; done. If user does not control the depositor address, execution is impossible and the calendar is theoretical.

## 8. Risk assessment

| Risk | Likelihood | Impact | Mitigation | Residual risk |
|---|---|---|---|---|
| Smart contract: `requestRefund` path reverts (state changed, already claimed, insufficient balance/insolvency, hidden upgrade/pause) | M | H | Exact preflight of stakeAmount, game state, depositCount, deposited/refundClaimed, proxy balance, codehash/impl slot; fork test at fresh pin | Proxy balance (`0.00538 ETH`) is below nominal unclaimed liabilities (~0.00592 ETH); another claimant/owner withdrawal first makes refund revert (`ETHRefundFailed`), loss gas only |
| Smart contract: source/code mismatch or upgrade to fixed logic | L | H | Live codehash/size and EIP-1967 slot verified; verified source inspected; fork-run at pin | Owner could upgrade only after 7-day timelock; preflight catches changes |
| Market/price: ETH/USD moves, reducing USD net | M | M | Net computed at $1,547.39; gross $2.32 ceiling is far below $5; even at $1,800 gross is only ~$2.70 | ETH would need ~$3,333+ for gross over-refund to reach $5; not a go |
| Execution: gas spike, wrong chain, nonce/RPC failure, key handling | L | M | `block.chainid==42161`, env-only `PRIVATE_KEY`, dry-run default, explicit confirm gates, chain-walk logs; 115,866 gas estimate | Gas cost spikes still tiny vs $500 budget; wrong key aborts on sender check |
| MEV/front-run/copycat: searcher copies call or races claim | L | L | Actor gate means only `0xFb08...` can receive; no public Arbitrum mempool; sequencer submission; private RPC optional | Another legitimate claimant could race contract balance and cause revert; bounded gas loss |
| Bridge: Across quote expiry/fill failure, L1 gas spike, relayer risk | L | M | Fresh quotes captured; 0.00035 ETH > minDeposit 0.000322558; fallback Relay/canonical Delayed Inbox/CEX; keep funds on Arbitrum if return bridge fails | Bridge fee/time changes; funds remain on Arbitrum wallet if return fails |
| Regulatory/legal: exploiting a stale refund bug; sanctions/KYC; disclosure | L | M | Authorized research context; no broadcast from this package; operate in permitted jurisdiction; coordinate disclosure with Musical Chairs | Legal/compliance review remains user's responsibility |
| Counterparty/admin: owner (`0xD0fe...`) withdraws/upgrades, backend cancels/drains, owner key compromise | M | H | Preflight current balance/state; single atomic tx; no reliance on admin cooperation; check proxy balance just before broadcast | Owner already `executeEmergencyWithdrawal` deprecated in V5 (`reverts EmergencyWithdrawalDeprecated`); admin can still upgrade after timelock/other claims; proxy insolvency is main risk |
| Token behavior: native ETH call to depositor could revert if a contract receiver rejects ETH | L | M | Depositor is an EOA with EIP-7702 delegation code; fork test shows receive succeeds and balance increases | If delegating wallet changes to reverting receiver, call reverts; gas-only loss |
| Actor/key risk: user does not control `0xFb08...`; depositor key lost/compromised; top-up not funded | H | H | Documented blocker; sender require prevents accidental wrong-key broadcast; expected net for user set $0 | Decisive NO-GO blocker; cannot be fixed without that key |

**Worst-case loss:** no principal is borrowed or locked. If the user funds `0.00035 ETH` (~$0.56 incl. L1 gas) and the call reverts (actor gate, insolvency, or gas top-up error), unrecoverable loss is bridge forward fee (~$0.0069) + L1 funding gas (~$0.0214) + Arbitrum gas (~$0.0078) ≈ **$0.036**; the remaining ~0.0003455 ETH stays in the Arbitrum wallet and can be bridged back (~$0.008–0.02) or held. The historical `0.0007 ETH` is not new capital.

## 9. Execution package

- **Files:** `broadcast/README.md`, `broadcast/run.sh`, `broadcast/submit.sh`, `broadcast/script/RequestRefund.s.sol`, `broadcast/unsigned_tx_template.json`, `broadcast/foundry.toml` (+ vendored `broadcast/lib/forge-std`, unlisted).
- **Exact commands:**
  - Dry-run (default, safe, no key): `cd broadcast && RPC_URL="<arb-rpc>" ./run.sh --dry-run`
  - Broadcast guard abort test: `RPC_URL="<arb-rpc>" ./run.sh --broadcast` → aborts requiring `CONFIRM_BROADCAST=YES`.
  - Guarded broadcast (only depositor key; NO-GO): `CONFIRM_BROADCAST=YES ALLOW_NOGO_BROADCAST=YES RPC_URL="<private-or-sequencer-rpc>" PRIVATE_KEY="<from-env-only>" ./run.sh --broadcast` (or `./submit.sh`). Key only from env; never written/echoed.
- **Preflight / abort conditions:** chainid 42161; sender == `0xFb08...`; `stakeAmount==0.0022 ETH`; game Cancelled/Failed; depositCount==1; deposited true; refundClaimed false; contract balance ≥ stake; broadcast requires sender balance ≥0.000006 ETH (live depositor has 0.0000003048 ETH, so top-up needed).
- **Expected output:** dry-run logs `expected refund (wei) 2200000000000000`, `net over-refund above 0.0007 ETH deposit (wei) 1500000000000000`; broadcast emits `RefundClaimed(115, 0xFb08..., 2200000000000000)` and transfers 0.0022 ETH.
- **Simulation/fork evidence:** `evidence/fork_evidence.log` (run of `evidence/EX170Fork.t.sol` at fork block 536405237; 3 tests pass: live state/actor gate reverts, depositor over-refund 0.0015 ETH, initializeV5 harmless) and `evidence/broadcast_dryrun.log` (Foundry script simulation at live RPC, no broadcast; gasLimit 115,866, estimated amount 0.000004691646 ETH).
- **Private-mempool submission command:** sign raw tx locally from `broadcast/unsigned_tx_template.json`, then `cast publish --rpc-url https://arb1-sequencer.arbitrum.io/rpc "$SIGNED_TX"` or use bloXroute Protect/own node via `RPC_URL`.
- **Rollback/exit plan:** single call; revert leaves state unchanged. After success, refund is native ETH in depositor wallet; bridge to Ethereum via Across SpokePool `0xe35e9842...` → `0x5c7BCd6E...` (quote ~0.002526 ETH out for 0.002540 ETH in) or keep on Arbitrum. No approvals/contracts left behind.

## 10. Verdict and reasoning

- **NO-GO (`no_go`).** Decisive blockers:
  1. **Actor-gated to a specific third-party depositor address** `0xFb08b0319953ECD7Ab209476F0222fcd34F3AFca`: arbitrary callers revert `NoDepositFoundForRefund()`; fork-verified; no permissionless path exists, and the only other stale-looking paths (`permissionlessTimeoutRefund`, `claimWinnings`, `depositStake`) all revert for an attacker.
  2. **Economics below the $5 floor even for the actor:** gross over-refund $2.3211; all-in net over the historical deposit **$2.2629** at fresh state/pin 536405237; gross needs ETH ≈$3,333 or net needs ETH ≈$3,419 to reach $5. The depositor also needs a ~4.39e12 wei gas top-up.
- **What would change the verdict:** (a) user proves control of `0xFb08...` (or the depositor cooperates), (b) over-refund value rises above ~$5 net (e.g., stake raised so `stakeAmount - 0.0007 ETH` > costs + ~$5 net; at current ETH that requires stake > ~0.0034 ETH) and (c) contract still solvent (`balance >= stakeAmount`) at execution. Without those, no GO category applies.
- **Residual caveats for parent:** dossier has an invalid 41-hex-char implementation address and omitted the depositor gas shortfall; fresh state otherwise matches dossier exactly. `expected_profit_now_usd=0` for the user; `max_profit_usd=2.26` reflects the theoretical depositor-controlled net.

## 11. Evidence index

- `evidence/live_state_pin.json` — raw RPC reads at fresh pin 536405237 (proxy code/hash, impl slot/code/hash, all state calls, balances, game115, ETH/USD Chainlink feed, Aave/Balancer lender balances, historical deposit tx/receipt/log, stake-change logs, 138-game scan, estimateGas). Dossier pin block header 536111000 also included.
- `evidence/dossier_pin_compare.json` — dossier claims vs fresh state; notes archive state at 536111000 unavailable on public RPC (pruned), all historical events verified by logs/receipts; explicit "claims found wrong".
- `evidence/EX170Fork.t.sol` + `evidence/fork_evidence.log` — fork test source and passing log at block 536405237 (3/3 pass; attacker reverts; depositor gets 0.0022 ETH vs 0.0007; initializeV5 harmless).
- `evidence/flashloan_evidence.json` — exact lender addresses/balances/fees at pin and hypothesis-by-hypothesis determination.
- `evidence/cross_chain_quotes_arbitrum.json` — raw Across API quotes (forward and exact return), mainnet gas snapshot, routes and fallbacks.
- `evidence/siblings_and_duplicates.json` — 138-game scan summary, Ethereum/Base fresh zero-balance reads, sibling table, duplicate-check results.
- `evidence/calculations.json` — exact wei/USD arithmetic for gross, costs, net, min capital, break-even.
- `evidence/broadcast_dryrun.log`, `evidence/broadcast_guard_abort.log`, `evidence/submit_guard_abort.log` — Foundry dry-run at fresh state and guard abort logs; no broadcast/sign occurred.
- `evidence/verified_source_metadata.json` + `evidence/verified_sources/` — Etherscan verified source metadata and source files for MusicalChairsGameV5 / proxy ABI, with fresh codehash verification.
- **UNVERIFIED / blockers:** (1) historical state `eth_call` at dossier pin 536111000 returned "historical state ... is not available" on public Arbitrum RPC; we used fresh pin 536405237 plus verified historical logs/receipts (not a blocker for fresh state). (2) Whether the user controls `0xFb08...` is not on-chain verifiable; assumed not, so expected net now is $0. No other unverified claims.
- **Safety confirmation:** no transaction was signed, broadcast, approved, or moved; all work was read-only/fork/simulation; no keys/secrets written; build/cache artifacts cleaned before final validation.
