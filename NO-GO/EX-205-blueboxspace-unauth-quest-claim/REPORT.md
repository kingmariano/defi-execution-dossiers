# EX-205 — BlueBoxSpace — Bitkub (KUB)

**Verdict:** NO-GO · **Category:** no_go
**Confidence:** HIGH · **State checked at:** 2026-12-24T20:30:14Z (Bitkub chain 96 block 38168446, hash `0x40ab2781ae7b26c8ca3c1bca9fc1a7d80e72ba1aa4ab1a206375f046ef2c0194`)
**Dossier:** `extractables/executable_now/EX-205-blueboxspace-unauth-quest-claim.md` · **Broadcast package:** `broadcast/`

## 0. TL;DR

The legacy `Bluebox_Quest_Claim` at `0x69b12B2A719bD665d68f7c5a04d8399ABD682184` still has the unauthenticated `claimQuestReward(uint256,uint256)` path live at block 38,168,446: any EOA can pay the 0.001 KUB fee and take the full 0.01 KUB quest pool (quest `1767860296035`).
The bug is real and fork-executed, but the entire prize is **0.01 KUB = $0.00432** gross. After 0.001 KUB fee + 243,189 gas at 30 gwei, **net = +0.00170433 KUB ≈ +$0.000737** (fork actual; 239,587 estimate gives $0.000782). That is ~6,780× below the $5 GO threshold; no bridge/CEX exit can be economic on $0.0043. **NO-GO.**

## 1. Dossier re-derivation against live state

- Chain: Bitkub mainnet, chain id **96** (verified `eth_chainId` = `0x60`). Fresh state read at block **38168446** (timestamp 1798144214 / 2026-12-24T20:30:14Z). The dossier pin block 38147300 cannot be replayed on the public RPC (`missing trie node` for historical state), so all live values below are from the fresh pin; the deployed code hash at fresh matches the wave-27 cluster hash `0x970566bde4243b464fc3f9a8004b6630d3d1f69ad76fd5a4418aee03c45af27d`.
- Deployed code: 6,519 bytes, keccak `0x970566bde4243b464fc3f9a8004b6630d3d1f69ad76fd5a4418aee03c45af27d` (`live_state_rpc.json`). No proxy; direct contract.
- Live calls (fresh block):
  - `paused()` = false (`0x0`); `owner()` = `0x8F38d5D994351146e9f190c1e36AF7C7C3690Ab2`; `treasuryWallet()` = `0x9c20b110dE2eDB194Af998f147662d6bdc237003`.
  - `getQuestPoolBalance(1767860296035)` = `10000000000000000` (0.01 KUB); winners = 0; `hasAvailableSlots` = true; `hasUserClaimed(quest, 0x…dEaD)` = false.
  - Second quest `2428631483`: pool = 0, winners = 2 (exhausted).
  - Contract native balance = `0x3b363eba41aaac` = 0.016666666666666668 KUB (0.01 KUB prize pool + 0.006666666666666668 retained fees — only the 0.01 pool is claimable).
- Reachability simulation: `eth_call` from `0x…dEaD` with value `1000000000000000` and reward `10000000000000000` succeeds (`0x`); `eth_estimateGas` = `0x3a7e3` = **239,587**; zero-fee call reverts `0xe6b65893` (`InsufficientFee`); reward above pool reverts `0x3270436b` (`InsufficientRewardPool`). Fork execution at block 38,168,446 from an unlocked test EOA succeeds with `gasUsed = 0x3b5f5` = **243,189**, status `0x1`.
- Fork before/after (`evidence/fork_run.log`): attacker 1.0 → 1.00170433 KUB; quest contract 0.016666666666666668 → 0.007000000000000002 KUB; treasury 0.000315 → 0.000981666666666666 KUB (+0.000666666666666666 = 2/3 fee); pool 0.01 → 0; `hasUserClaimed` false → true; not paused.
- No pause/upgrade/allowlist appeared. `v2` contract `0x3aCa…` rejects an empty signature (reverts without selector data).
- Difference table:

| Item | Dossier claim | Live observation (block 38,168,446) | Difference |
|---|---:|---:|---|
| Code cluster / address | `0x69b1…`, verified live | Same code hash `0x970566…`, 6,519 bytes | None |
| Quest pool | 0.01 KUB | 0.01 KUB | None |
| Contract balance | 0.016666666666666668 KUB | 0.016666666666666668 KUB | None |
| Gas estimate | 239,587 | 239,587 (`0x3a7e3`); fork actual 243,189 | +3,602 gas on fork execution |
| Gas price | 30 gwei | 30 gwei (`0x6fc23ac00`) | None |
| KUB price | $0.422902505 | $0.432296833 (DefiLlama/CoinGecko, 2026-12-24) | +2.2% |
| Net USD | $0.000766 | $0.000737 fork actual / $0.000782 estimate | −$0.000029 (gas actual + price) |
| Dossier pin block | 38147300 | Historical state unavailable; fresh pin 38168446 used | Public RPC state pruning; no dossier value contradicted |

The dossier's bug description and accounting are accurate; only the tiny live quote/gas drift differs.

## 2. Cross-chain funding and repatriation (ETH treasury)

- **ETH → KUB:** official **KUB Bridge** (`https://bridge.kubchain.com/en`, docs `https://docs.kubchain.com/tools/token-bridge`) supports Ethereum→KUB (also BNB Smart Chain, JFIN Chain). Assets: native KUB/KKUB or K-tokens (e.g., USDT→KUSDT then DEX swap to KUB for gas). Documented arrival ~**5–10 min**; bridge fee is variable/displayed (the KUB-side interface snippet shows 0.0 KUB gas fee; Ethereum source gas + any bridge fee still apply). Minimum not documented — UI check required. Fallback: **Bitkub CEX** (KYC/THB) withdrawal of KUB to chain 96.
- **KUB → ETH:** reverse KUB Bridge KUB/KKUB→Ethereum (~5–10 min, variable/displayed bridge fee + Ethereum claim gas), or Bitkub CEX withdrawal to THB/ETH. Both fixed/gas costs are orders of magnitude above the entire 0.01 KUB ($0.0043) prize.
- **Gas-token acquisition:** KUB is the native gas token; it must arrive from Ethereum bridge/CEX or be swapped from KUSDT on a KUB DEX. To execute the claim an address needs only 0.001 KUB msg.value + ~0.0073 KUB gas = **0.00830 KUB ≈ $0.00359**; the reward is paid in native KUB in the same tx.
- **Net repatriated value:** even if the attacker starts with KUB already on chain, harvesting **0.001704 KUB** and bridging back costs more than the balance (any fixed bridge/CEX minimum or Ethereum claim gas > $0.01); net repatriated value is effectively **$0.00**.

## 3. Private mempool / front-running

- No Flashbots Protect / MEV Blocker / bloXroute / builder private relay verified for Bitkub chain 96. Transactions go to the public/legacy mempool via RPC (`--legacy`, no EIP-1559).
- Copycat: the calldata is fully public and any EOA can call `claimQuestReward(1767860296035, 0.01 KUB)` first; the victim's tx then reverts `InsufficientRewardPool` (`0x3270436b`) after paying gas. Loss is capped at the 0.01 KUB ($0.0043) reward plus gas.
- Mitigation: if ever used, submit via a self-hosted Bitkub node/direct RPC rather than a shared endpoint; at this value the risk is not worth mitigating.

## 4. Flashloan feasibility

The required asset is native KUB and the capital is sub-cent dust. Every hypothesis was checked with numbers:

1. **Atomic flashloan of KUB:** no lender exists on chain. Code at canonical Aave V3 Pool (Ethereum/Avalanche addresses), Aave V2 LendingPool, Balancer V2 Vault, Uniswap V3 Factory, Morpho Blue and Euler addresses all returned `0x` (zero code) at latest chain state (`evidence/market_providers_routes_raw.json`). Native KUB is not an ERC-20 and cannot be flashloaned directly; no wrapped-KUB lending pool exists. **Infeasible/vacuous.**
2. **Acquisition-only flashloan:** irrelevant — only 0.00830 KUB ($0.0036) is needed to cover fee+gas and the claim repays 0.01 KUB in the same transaction.
3. **LP/receipt/PT token flashloan:** no LP/receipt/PT asset is involved; the claim is native KUB and requires no stake. N/A.
4. **Flashloan + collateralized loop:** no lending market, no collateral requirement; N/A.
5. **Cross-chain/non-atomic variant:** transaction is single-block atomic; no bridge round-trip needed because capital is $0.0036 (well under the $500 budget).
6. **Determination: unnecessary (capital is dust, $0.0036).** Recorded `flashloan_feasible=false`, provider `none`, fee `$0`.

## 5. Minimum capital and loopability

- All-in minimum capital: 0.001 KUB msg.value + 243,189 gas × 30 gwei (0.00729567 KUB) = **0.00829567 KUB ≈ $0.003586** (assuming starting KUB must be acquired/bridged; gas itself is paid in KUB). Even using estimate gas 239,587: 0.00818761 KUB ≈ $0.003539. Well under the $500 wallet budget.
- Profit at live state: gross 0.01 KUB ($0.00432297) − fee 0.001 KUB ($0.00043230) − gas 0.00729567 KUB ($0.00315390) = **0.00170433 KUB = $0.00073678**.
- Loopability: **not loopable.** The single funded v1 quest is drained to 0 in one call; the other quest pool is 0 with 2 winners; only retained fee dust (0.006666666666666668 KUB) remains in the contract and is not claimable via `claimQuestReward` (reverts `InsufficientRewardPool`). One address can claim each quest once; multiple addresses add no value because the pool is already 0 after the first call.
- Binding constraint: reward pool size (0.01 KUB). Break-even gas price = `0.009 KUB / 243,189` = **37.0 gwei**; current gas 30 gwei, so at >37 gwei even gross is negative.

## 6. Maximum profit and siblings

- Optimized max profit = **$0.000737** (all 0.01 KUB minus fee/gas; single transaction; cannot exceed 0.01 KUB). There is no size/loop optimization beyond taking the full pool in one call.
- Sibling / same-family live state at block 38,168,446:

| Target | Address | Live balance / state | Estimated extractable | Status | Evidence |
|---|---|---:|---:|---|---|
| BlueBox legacy quest v1 | `0x69b12B2A719bD665d68f7c5a04d8399ABD682184` | 0.0166667 KUB; pool 0.01 KUB | 0.001704 KUB ($0.000737) | Vulnerable, live, single-shot | `live_state_rpc.json`, `fork_run.log` |
| BlueBoxQuest v2 signed claim | `0x3aCa000d5fBC7790bA2dbfDD9270a94186CF01Ca` | 0.6074 KUB; `paused()`=false | 0 (EIP-712 signature required; empty sig reverts) | Not exploitable | `live_state_rpc.json` |
| BlueBox staking | `0x84a800F9e44E0b48b4055e45EbE42710e37e216F` | 0.2 KUB | 0 (non-staker unstake reverts; staker-only) | Not exploitable unprivileged | wave-27 evidence + dossier |
| BlueBox marketplace | `0x173a92973701431a7A5FD10BaB641C4981642664` | 0.11 KUB | 0 (paused; owner-only withdrawFees) | Not exploitable | wave-27 dossier/lineage |
| BlueBox pool | `0x53bcC6BF7b1345828777027027f94EB9a7075f99` | 0 KUB; role-gated | 0 | No active deposits | wave-27 lineage |
| BlueBoxQuest new | `0x0BB8f37633566b9F3f9d81A48c4F2Daf0963BD6d` | 0 KUB | 0 (signature-gated) | Not exploitable | `live_state_rpc.json` |
| Other chains | none | — | — | Only Bitkub deployment cluster found | wave-27 address discovery |

- The same deployer EOA `0x8F38…` deployed 47 contracts on chain 96 only; no other funded v1 quest exists.

## 7. Timing, locks and maturity

- No timing gate, lock, epoch or oracle: `claimQuestReward` is callable immediately in a single transaction at the current block; only precondition is the active 0.01 KUB pool.
- Dated calendar: **T0 now** preflight (`paused()==false`, pool ≥0.01 KUB, unclaimed) → single tx claim → immediate KUB balance increase → no maturity/exit wait.
- There is no lock >24 h and no way/need to shorten anything. Execution window is open until the owner funds more, pauses, or a copycat claims it.

## 8. Risk assessment

| Risk | Likelihood | Impact | Mitigation | Residual |
|---|---|---|---|---|
| Smart contract/admin: owner can pause/withdraw/alter legacy state before claim | L | H | Preflight `paused()` and pool check; single-tx | Path can disappear; sub-cent value |
| Gas/execution: gas price >37.0 gwei makes net negative; legacy tx failure | M | H | Use `--legacy`, 30 gwei observed, gas limit 300k; fork-tested with `paris` | Lose ~0.0083 KUB ($0.0036) |
| MEV/front-run: public mempool copycat calls same quest first → `InsufficientRewardPool` | H | M | Direct/self-hosted RPC; or skip | Reward lost, gas spent (~$0.0036) |
| Market/cross-chain: KUB price drift; bridge/CEX fixed fee/min > $0.0043 prize | H | H | Do not bridge for this size; treat as dust | No economic exit |
| Bridge/counterparty: KUB Bridge contract/delay or Bitkub CEX KYC/jurisdiction | M | H | Avoid; no trustless alternative verified | Funds delayed/stuck |
| Token/native behavior: native KUB has no token contract; chain halt/PoSA validator liveness | L | M | Direct RPC + verify receipt | Tx delay |
| Regulatory/legal: CEX cash-out needs KYC (Thai exchange) | M | L | None needed at sub-cent size | Cannot cash out economically |

Worst-case loss: 0.0083 KUB ≈ **$0.0036** (fee + gas) if the call reverts/front-runs; no principal lock.

## 9. Execution package

- `broadcast/script/Claim.s.sol` — Foundry script: requires chain id 96, not paused, pool ≥0.01 KUB; reads `PRIVATE_KEY` via `vm.envUint` only when `CONFIRM_BROADCAST=EX-205-CLAIM`; dry-run path uses `vm.deal`+`vm.prank` on a disposable simulation address and **does not call `startBroadcast`**.
- `broadcast/foundry.toml` — solc 0.8.20, `evm_version = "paris"` (KUB rejects PUSH0; legacy tx).
- `broadcast/unsigned_tx.json` — unsigned legacy tx params (`to=0x69b1…`, `value=1e15`, `gasPrice=30 gwei`, `gasLimit=300000`, calldata selector `0x26f98d2f`).
- `broadcast/run.sh` — **default dry-run** (`forge script … -vvvv`, no `--broadcast`); tested: exit 0, simulated claim paid 0.01 KUB to `0x…bEEF`, treasury 0.000666666666666666 KUB, log in `evidence/dryrun_broadcast.log`.
- `broadcast/submit.sh` — refuses unless `CONFIRM_BROADCAST=EX-205-CLAIM` and `PRIVATE_KEY` exported; runs preflight then `forge script … --legacy --broadcast`; no key in any file/command line (read via env in script).
- Exact commands:
  ```bash
  ./run.sh
  export RPC_URL="https://rpc.bitkubchain.io"
  export PRIVATE_KEY="<set only in env>"
  export CONFIRM_BROADCAST="EX-205-CLAIM"
  ./submit.sh
  ```
- Abort conditions: wrong chain; paused; pool <0.01 KUB; caller already claimed; gas price >37 gwei (script does not hard-abort on gas but README/economics require checking). Private-mempool route: none verified on Bitkub; use direct node.
- Rollback/exit: single atomic call; on revert only gas lost; on success KUB is native in sender (no approvals/locks). No broadcast was performed by this agent.

## 10. Verdict and reasoning

**NO-GO — category `no_go`.** Decisive verified blockers:
1. Live net is **$0.000737**, below the $5 threshold by **$4.999263**; the entire prize pool is only 0.01 KUB ($0.00432) and cannot be enlarged without the protocol owner funding new pools.
2. Any cross-chain funding/repatriation (KUB Bridge/CEX) costs more than the gross $0.0043 reward, so net realizable USD is effectively $0.
3. The only other funded BlueBox contracts are signature-gated, staker-only, or paused; no sibling pool yields >$5.

What would flip it: the owner deploying/funding a new legacy unauth v1 quest with ≥ ~11.6 KUB at $0.432/KUB and no copycat, or a live quest pool >$5 gross with a zero-cost exit. Confidence HIGH.

## 11. Evidence index

- `evidence/live_state_rpc.json` — raw JSON-RPC for chain id, blocks, code/balance, `paused`, `owner`, quest pools/claims, successful/over-pool/no-fee simulations, gas estimate.
- `evidence/fork_run.log` — Bitkub fork at block 38168446: executed claim tx (gas 243,189, tx `0x38c8…`), before/after balances, negative controls.
- `evidence/calculations.json` — exact KUB/USD arithmetic, break-even gas, min capital, shortfall.
- `evidence/market_providers_routes_raw.json` — KUB/ETH price raw APIs, provider code checks at latest, route summary.
- `evidence/dryrun_broadcast.log` — successful dry-run of broadcast script.
- `evidence/duplicate_overlap_check.txt` — searched all 223 `pocs/INDEX.csv`, extractables and prior reports; only same dossier entry, no duplicate/overlap EX.
- `UNVERIFIED`: historical dossier block 38147300 state (public RPC missing trie node); live fresh pin and fork prove current path. KUB Bridge exact current fee/minimum is UI-displayed and not machine-readable (docs state 5–10 min; fee variable/0.0 KUB gas fee snippet); irrelevant because any positive fee exceeds the $0.0043 gross.
