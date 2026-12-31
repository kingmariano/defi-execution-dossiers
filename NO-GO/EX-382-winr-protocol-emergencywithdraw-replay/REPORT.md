# EX-382 — WINR Protocol (WINREscrow) — Arbitrum One

**Verdict:** NO-GO · **Category:** no_go
**Confidence:** MEDIUM (contract bug, live state and fork reproduction are HIGH-confidence; the decisive
blocker is that the own-leaf Merkle proof exists only in the off-chain WINR/JustBet snapshot backend
and no permissionless proof source exists, although an operator could theoretically publish one)
**State checked at:** 2026-12-30T04:54:15Z / Arbitrum block **537950211**
(`0xb665cc319f48e8fc5c4b16681cbe6cf1a89d34541e7cfa8c0da50b43d706db6c`)
**Dossier:** `extractables/conditional/EX-382-winr-protocol-emergencywithdraw-replay.md` ·
**Broadcast package:** `broadcast/`

## 0. TL;DR

- **The replay bug is real and still live at the fresh pin (6/6 fork tests PASS).**
  `WINREscrow.emergencyWithdraw(amount, epoch, proof)` at
  `0xD75a51364440dAF83B78B9888D2b8F28eaC0D280` (impl `0x3a343bf868bebfde7fbeac8fda2e4dccef419dfe`,
  9,611 B, code keccak `0x119e01b5…c2d366`) accepts any historical nonzero epoch root and only marks
  `emergencyWithdrawn[msg.sender][epoch]`, so one leaf can be claimed for many epochs or after a normal
  settlement withdrawal. Escrow holds **32,760,026.807913168704981057 WINR** at pin (nominal
  **$24,585** at WINR $0.00075045).
- **Decisive NO-GO blocker — own-leaf Merkle proof is not permissionlessly obtainable.** Leaf is
  `keccak256(bytes.concat(keccak256(abi.encode(msg.sender, amount, epoch))))`; only roots are on-chain.
  Fresh checks: 66/66 frontend JS chunks lack selector `0xbc1b101b`; sitemap 120 URLs and routes
  `/emergency`, `/recover`, `/proof`, `/merkle`, `/verify`, `/withdraw`, `/api/*` all 404; last 60,000
  blocks of escrow logs contain only 58 `Settled` + 1 `Deposited` and **0 `EmergencyWithdrawal`**. The
  settler (`onlySettler` EOA `0x308a0f4Fd17a4c4d4c0f57796F5eD73F1Ce50bFA`) cannot be forced. The PoC
  only succeeds because it uses `vm.prank(settler)` to post a single-leaf root with empty proof.
- **Economics (theoretical only, if a proof existed):** at the $500 budget, $499.76 buys 640,640 WINR;
  51 epoch claims (~3.6 h at ~4.25 min/epoch) permit ~32.67M WINR sold via Kyber for ~$5,399.5
  USDC.e; **max theoretical net ~$4,898.56** before proof/risk. Full escrow exit is only
  **$5,398.57 USDC.e** vs $24,585 mid (**78.0% exit-liquidity haircut**). A tested minimum all-in slice of
  **$6.24** ($6 buy + $0.24 costs) nets **$5.51**; the linear >=$5 threshold is ~$5.7 all-in, so
  $6.24 is a conservative tested floor. **Expected net now = $0**
  and `max_profit_usd` is theoretical only because the proof blocker makes the trigger unreachable.
- **Duplicate:** this is the same deployed WINREscrow and root cause as **EX-311 JustBet** (wave 42).
  Parent must deduplicate; both share the same proof blocker and must not produce a duplicate GO.
- No broadcast/sign/transfer was performed; worst-case loss if the NO-GO is ignored and B is deposited
  is up to the full deposited B + gas/bridge (~$500+).

## 1. Dossier re-derivation against live state

- **Chain / contract:** Arbitrum One chain id 42161. Proxy `0xD75a51364440dAF83B78B9888D2b8F28eaC0D280`
  is 163 B, keccak `0x31b47bc80c136e3f86784c3ee17655eb845023779a749aede1c7deedf2b00953`; EIP-1967 impl
  slot = `0x3a343bf868bebfde7fbeac8fda2e4dccef419dfe`; impl code 9,611 B, keccak
  `0x119e01b57db4a5359797e096d50dac25dd8a1826a32d522d022bc88e9bc2d366` — exact match to dossier.
  Etherscan v2 verified source (`WINREscrow`, compiler 0.8.28) confirms the function and event.
- **Fresh live reads at block 537950211** (`evidence/live_state_pin.json`): `currentEpoch=63175`;
  `paused=false`; `timelockDelay=86400`; `owner=adminWallet=0xD4b702B51F531B50db1cDDfe85270619FE46a571`
  (EOA); `settler=0x308a0f4Fd17a4c4d4c0f57796F5eD73F1Ce50bFA` (EOA); `winr=0xD77B…A46E`;
  `bankroll=0x5eD22F7693fea5A0B45dB31771aa94E941b6df8a`; `pendingAdminEarmark=0`;
  `bankrollShareBps=5000`. WINR decimals 18; total supply raw
  `852358221421757935917209189` (exact max supply). Escrow WINR raw
  `32760026807913168704981057` = **32,760,026.807913168704981057 WINR**; bankroll WINR raw
  `446826135451103623712832652` = 446,826,135.4511036. USDEscrow hardened fork impl
  `0x7aa3dda153769e52ea08c194a57041fb9e8e9051`, keccak `0x91c272dd…41e236`, USD epoch 28030 /
  snapshotEpoch 27947, paused=false. All **51/51** sampled roots 63125–63175 are nonzero; latest root
  63175 = `0xbb1ad0f4000d7d6eb650c47dfe7b68430f1f721870b2648ff9064307b7abcfe0`.
- **Exact vulnerable code (verified source, `evidence/impl_emergencyWithdraw_excerpt.txt`):**
  `emergencyWithdraw(amount, epoch, proof)` checks `amount != 0`, `epoch <= currentEpoch`, root nonzero,
  `!emergencyWithdrawn[msg.sender][epoch]`, verifies `MerkleProof(proof, merkleRoots[epoch], leaf)` with
  `leaf = keccak256(bytes.concat(keccak256(abi.encode(msg.sender, amount, epoch))))`, sets only
  `emergencyWithdrawn[msg.sender][epoch]=true`, then `winr.safeTransfer(msg.sender, amount)`. There is
  no latest-epoch restriction, no cumulative claim mapping, no expiry, and no `whenNotPaused`.
  `settle()` is `onlySettler whenNotPaused nonReentrant` and increments `currentEpoch` then stores the
  root; settlement and proof generation are off-chain/privileged.
- **Fresh fork proof (`evidence/fork_test_fresh.sol`, `evidence/fork_test_fresh.log`, block 537950211,
  6/6 PASS):** fresh pin assertions; double-claim across two epochs (`B=640,947.6893 WINR`, escrow net
  -B); stale-root after normal settlement withdrawal; same-epoch replay reverts; bad proof reverts;
  live-root epoch-63175 empty-proof call reverts. **Negative control:** the same test cannot succeed
  against a real live root without a proof; the two positive tests require `vm.prank(settler)` to
  fabricate single-leaf roots.
- **Dossier difference table:**

| Item | Dossier claim (pin 537569847) | Fresh live pin 537950211 | Difference / impact |
|---|---:|---:|---|
| Proxy impl / impl hash | `0x3a343b…` / `0x119e…d366` | identical | bug unchanged, no upgrade/fix |
| Escrow WINR | 31,858,911.025898689390015967 | **32,760,026.807913168704981057** | +901,115.78 WINR (+~$676 nominal); more funds, same blocker |
| `currentEpoch` | 62820 | **63175** | +355 epochs; roots still active |
| Nonzero roots | 21/40 sampled 62781–62818 | **51/51 sampled 63125–63175** | continuous epoch production (~4.25 min/epoch) |
| WINR price | $0.0006621953 | **$0.0007504462** (DefiLlama) | +13.3%; nominal escrow $24,585 |
| Escrow realizable exit | dossier headline $21,096.82 (NAV as cash) | **$5,398.57 USDC.e** for full escrow (Kyber) | 78.0% liquidity haircut; dossier counted mid as cash |
| Proof availability | "advertised emergency-withdrawal flow supplies proof"; PoC uses single-leaf root posted by `vm.prank(settler)` | **no public proof UI/API/selector/route; zero all-time EmergencyWithdrawal events** | dossier's trigger is not permissionless; PoC cheats the root/ proof step |
| B=1M WINR economics | ~$662 net on 2 claims | 1M WINR costs ~$780 (> $500 budget); $500 slice k=2 nets $427.78 | dossier ignored buy-side slippage/fees and budget |

## 2. Cross-chain funding and repatriation (ETH treasury)

- **ETH → Arbitrum:** fresh deBridge DLN quote (chain 1 → 42161 native ETH, request 0.005 ETH):
  `srcChainTokenIn.amount = 0.005029107028765196 ETH` (includes ~0.0000291 ETH opex ≈ $0.045),
  destination `0.0049960008 ETH` (~$7.71 at ETH $1541.96); execution seconds. Native Arbitrum ETH is gas
  token; no separate gas swap needed. Fallback: canonical Arbitrum bridge L1→L2 (~minutes) or CEX ETH
  withdrawal (KYC/fees UNVERIFIED).
- **Arbitrum → ETH (repatriation):** fresh deBridge DLN quote 42161 USDC.e → 1 native ETH: request
  5 USDC.e requires `src 5.054405 USDC.e` → `0.003226543489933841 ETH` (~$4.98); request 500 USDC.e
  requires `src 500.055747 USDC.e` → `0.322780920911007036 ETH` (~$497.86). Fees are ~$0.055 fixed and
  small at $500 size; fallback canonical Arbitrum bridge withdrawal (~7 days), CEX deposit (KYC), or
  swap USDC.e→WETH→ETH on Uniswap/Curve.
- **Gas-token acquisition:** Arbitrum native ETH is the gas token; deBridge delivers native ETH
  directly. Worst-case funding failure mode: solver liquidity/quote expiry, bridge validator/contract
  risk, wrapped-asset accounting. Fixed bridge/gas cost used in economics is **$0.24 round-trip**
  (conservative; quotes support ~$0.10 bridge + ~$0.05–0.15 gas/L1 fee).
- **Net repatriated value:** only relevant if proof were available; theoretical $500 budget k=2 yields
  928.023203 USDC.e → ~$428 net before $0.24 costs (~$427.78). Current expected value is $0.

## 3. Private mempool / front-running

- **Arbitrum One** has a centralized sequencer and **no public pending-tx mempool**. There is no
  verified canonical Flashbots Protect/MEV Blocker Arbitrum endpoint (a test of
  `REDACTED/arbitrum` returned a mainnet-height block, not Arbitrum). Route: submit
  directly to the sequencer RPC `https://arb1.arbitrum.io/rpc` or a private/own Arbitrum RPC; if
  subscribed use bloXroute/Merkle Arbitrum private endpoint (UNVERIFIED); optionally use Timeboost
  express lane/priority fee. `cast publish`/`forge script --broadcast` via private RPC.
- **Copycat analysis:** the leaf commits to `msg.sender`, so a searcher copying your proof for another
  address fails `InvalidProof`; the root is public but the sibling path is not derivable from the root.
  A copycat also cannot reuse your proof from your address. The real risk is off-chain proof/censorship,
  not MEV; worst-case loss if MEV/copycat is zero beyond your own tx reversion/gas.

## 4. Flashloan feasibility

| Hypothesis | Provider / live check at pin | Exact math / result |
|---|---|---|
| 1. Atomic flashloan of required asset | Camelot V3 pool `0xc35AA1cEc34E02A8acc3E5f79c22BE364823094c` holds **48,982,596.85 WINR** / 5,652.05 USDC.e; Uniswap V3 `0xEe9Bf1d1e23784067bd7b0B3496f865038B766Eb` holds **4,905,838.58 WINR** / 0 USDC.e; Balancer V2 Vault `0xBA12222222228d8Ba445958a75a0704d566BF2C8` holds only **528.244 WINR** / 123,967.11 USDC.e; Aave V3 Arbitrum has no WINR reserve. | Even with sufficient WINR inventory, the claim needs a **future off-chain `settle()` epoch root** (58 Settled logs in last 60k blocks; ~4.25 min/epoch) plus **backend-issued own-leaf proof**. `settle` is `onlySettler`. State cannot advance within one tx/block; atomic flashloan repayment is impossible. **Impossible atomically.** |
| 2. Acquisition-only flashloan | Borrow USDC.e (e.g. Aave V3/Balancer) → Kyber buy 640,947.69 WINR for $500 → deposit → wait epochs/proof → claim → sell → repay. | $500 B k=2 sells for 928.023203 USDC.e (+$427.78 net before $0.24); but USD/WINR must be held across future epochs and proof issuance; same-tx repayment impossible. **Impossible atomically.** |
| 3. LP / receipt / PT token flashloan | Escrow has no LP/receipt/PT token; WINRBankroll shares are separate and non-transferable as a leaf proof. | **Not applicable.** |
| 4. Flashloan + collateralized loop | No lending market values an escrow balance or `(user,epoch)` proof as collateral; no WINR borrow loop. | **Not feasible.** |
| 5. Cross-chain / non-atomic variant | Fund own B via deBridge ETH→Arb (0.005 ETH quote: src 0.005029107 ETH → 0.0049960008 ETH) or own USDC.e; hold across k epochs; claim; sell; repatriate via deBridge USDC.e→ETH. | **Non-atomic only**, own capital; proof blocker remains. |
| 6. Final determination | `flashloan_feasible=false`, provider `""`, fee `$0`. | **Impossible atomically (multi-epoch `onlySettler` root + off-chain Merkle proof); non-atomic own capital ~$6.24 theoretical; NO-GO due proof.** |

## 5. Minimum capital and loopability

- **Actual all-in capital now: not deployable.** No proof exists, so depositing B only risks principal;
  expected profit now **$0**. Worst-case loss if ignoring NO-GO and depositing $500: ~**$500.24**
  (buy + gas/bridge) with no on-chain rescue except cooperative off-chain normal withdrawal.
- **Theoretical minimum capital if a proof existed:** $6 USDC.e buy → 7,831.4389 WINR (Kyber quote);
  k=2 claims 15,662.8778 WINR → 11.747517 USDC.e; gross **+$5.7475**; minus ~$0.24 gas/bridge =
  **+$5.51** net. A lower $5.6 buy slice nets ~$5.13 after costs, so $6.24 all-in is the conservative
  tested minimum slice (linear >=$5 threshold ~$5.7; under $500). A $10 slice nets ~$9.33; $50 → +$47.19; $100 →
  +$93.55; $250 → +$226.40; $500 → +$427.78.
- **Loopability (theoretical only):** binding constraint is **proof availability**, not capital. Each
  additional epoch root containing leaf gives another B claim at ~4.25 min/epoch; with $500 B
  (640,947.69 WINR), draining 32.76M escrow requires ~51 successful epoch claims (leaving ~71.7k WINR)
  ≈ 3.6 h and yields ~$5,399 exit; without proof the loop count is **0**. No decay curve can be
  executed; loop profit per epoch is B WINR times price impact on exit; stop condition = escrow balance
  < B or proof unavailable/root fixed. Not permissionless.

## 6. Maximum profit and siblings

- **Live-liquidity-capped max (theoretical if proofs available):** full escrow 32,760,026.8 WINR sold
  via Kyber → **5,398.566824 USDC.e** (nominal mid $24,585; **78.04% haircut**). Budget-capped
  (`$499.76 buy + $0.24 costs`): 51 claims ~32.67M WINR → ~$5,399.5 output minus $499.76 initial and
  $0.24 costs = **~$4,898.56 theoretical max** (`verdict.max_profit_usd`). **Expected net now = $0**
  because proof is unavailable.
- **Size table (fresh Kyber quotes, `evidence/kyber_exit_quotes.json`):**

| Trade | Input | Output | Net after $0.24 costs (if proofs) |
|---|---:|---:|---:|
| buy $6 / sell 2x | 6 USDC.e | 11.747517 USDC.e | +$5.51 |
| buy $10 / sell 2x | 10 USDC.e | 19.570600 USDC.e | +$9.33 |
| buy $50 / sell 2x | 50 USDC.e | 97.425344 USDC.e | +$47.19 |
| buy $500 / sell 2x | 500 USDC.e | 928.023203 USDC.e | +$427.78 |
| sell full escrow | 32,760,026.8079 WINR | **5,398.566824 USDC.e** | exit ceiling ~$5,398.57 |

- **Sibling / duplicate table:**

| Target | Chain | Address | TVL / liquidity | Est. extractable | Status | Evidence |
|---|---|---|---:|---:|---|---|
| JustBet/WINR WINREscrow (EX-311, **duplicate**) | Arbitrum | `0xD75a…D280`, same impl `0x3a343…9DFE` | 32.76M WINR escrow; full exit $5,398.57 | $0 realizable; $4,898.56 theoretical | **same contract/root cause; parent deduplicate** | `extractables/.../EX-311-…md`, `EX-311` report, pocs/INDEX EX-311 |
| EX-382 WINR Protocol (this) | Arbitrum | same proxy/impl | same | $0 now | live vulnerable; NO-GO proof | this report; pin 537950211 |
| USDEscrow hardened fork | Arbitrum | `0xFA08…D38` / impl `0x7aa3…9051` | 4,944 USDC; hardened | $0 | fixed: snapshotEpoch + cumulative emergencyClaimed + 3-day delay | live_state_pin |
| WINRBankroll | Arbitrum | `0x5eD2…8af` | 446.83M WINR | $0 | accounting reconciles; no equal/higher unpriv path found | live_state_pin |
| WINR token / legacy staking/OFT | Arbitrum | `0xD77B…A46E`; `0x248D…`, `0x7fBA…`, `0x9e18…` | max supply; ~26.9M legacy + 2.5M OFT | $0 identified | token mint gated; legacy sources unverified residual | dossier + live |
| Other chains | — | — | — | — | DefiLlama `winr-protocol` only Arbitrum; no sibling escrow | DefiLlama protocol `chains=['Arbitrum']` |

- **Duplicates / overlap:** `pocs/INDEX.csv` has EX-311 (JustBet, wave 42) and EX-382 (WINR Protocol,
  wave 51) referencing the same deployed WINREscrow proxy and root cause; EX-382 dossier itself asks
  parent to deduplicate. Prior EX-01…EX-223 reports contain no other WINREscrow report (only EX-311);
  no independent GO should be created.

## 7. Timing, locks and maturity

- **Gate:** `settle(merkleRoot,toBankroll,toAdmin,recipients,amounts)` is `onlySettler`; settler EOA
  `0x308a…0bFA` posts future roots (~4.25 min average; 58 Settled logs in 60k blocks; roots 51/51
  nonzero). Attacker must (a) deposit B and appear in a future snapshot root, and (b) obtain the
  sibling Merkle proof from the off-chain backend. Neither can be manufactured permissionlessly.
- **Locks >24h:** none for the on-chain claim itself once proof exists (k=2 needs ~8.5 min); **but**
  proof acquisition is not a time lock — it is a permission/off-chain gate with no public process.
  Maturity_days=0 / maturity_date="" because no proof path exists; if operator cooperation were
  granted, T0→deposit→next 2 epochs (~8.5 min)→claim→sell/bridge would complete same day.
- **Dated calendar (hypothetical only):** T0 2026-12-30T04:54:15Z pin / fund ETH→Arb seconds; buy/deposit
  B; wait two nonzero roots (~8–10 min); obtain proofs; call `emergencyWithdraw(B,e1,p1)` and
  `(B,e2,p2)`; sell via Kyber; bridge USDC.e→ETH (~seconds to 1 min). **Actual calendar stops at T0: do
  not deposit without verified proof.**

## 8. Risk assessment

| Risk | Likelihood | Impact | Mitigation | Residual |
|---|---|---|---|---|
| Proof availability: no permissionless own-leaf Merkle proof (decisive) | H | H | Do not deposit; script aborts NO_PROOF_SUPPLIED; proceed only if operator publishes verifiable proof against live root | **NO-GO**; operator can withhold indefinitely |
| Smart contract: `emergencyWithdraw` accepts any historical root, per-(user,epoch) only | H (confirmed) | H | Fork-proven; only owner upgrade fixes (24h timelock), pause does not stop emergencyWithdraw | Live vulnerable until upgrade |
| Counterparty/admin: owner EOA can upgrade after 24h; settler can stop roots/withhold proofs | M | H | Monitor ActionScheduled/Upgraded and roots; no permissionless override | Owner single EOA; 24h timelock only |
| Market/exit: full 32.76M WINR exits only $5,398.57 (78.04% haircut) | H | H | Size to <=$500 slice and live Kyber quote; bridge small USDC.e | Thin Camelot/Uni pools; price impact/decay |
| Execution/RPC/gas failure after deposit; principal stuck as off-chain balance | M | M | Dry-run preflight, private RPC, gas headroom | Cooperative normal withdrawal only; no on-chain rescue |
| MEV/front-run/copycat | L | L | Leaf bound to msg.sender; private/own Arbitrum RPC; Timeboost/priority fee | Cannot reuse proof from another address; proof theft not possible |
| Bridge failure (deBridge ETH/Arbitrum/USDC.e) | L | M | Fallback canonical Arbitrum bridge (~7 days) or CEX deposit; small ticket | Delay/fees ~$0.05–0.11 |
| Regulatory/legal: online casino/gambling, KYC/geo/ToS | M | M | Read-only audit; no play/deposit; check jurisdiction/ToS if ever executing | Platform can freeze account; not an on-chain bug |
| Token behavior: WINR standard ERC-20 18 decimals, supply at max/mint gated | L | L | Verified token reads; leaf units raw 1e18 | None material |
| Worst-case loss if NO-GO ignored: deposited B + gas/bridge (~$500.24 for $500 B), locked/off-chain balance | M | H | Do not broadcast; default dry-run; abort without proof | Avoid entirely |

## 9. Execution package

- **Files:** `broadcast/README.md`; `broadcast/run.sh` (chain-id check 42161; dry-run default;
  `--broadcast` requires `CONFIRM_BROADCAST=YES_I_UNDERSTAND` and `PRIVATE_KEY` env); `broadcast/submit.sh`;
  `broadcast/foundry.toml` (solc 0.8.28/via_ir, artifacts under /tmp); `broadcast/script/EmergencyWithdraw.s.sol`
  (reads `ATTACKER`, `AMOUNT_WEI`, `EPOCH`, optional `PROOF_HEX`, `BROADCAST_MODE`; emits `Preflight`;
  aborts on wrong chain/epoch/root/already-withdrawn/insufficient balance/missing proof; dry-run uses
  `vm.prank(ATTACKER)`, broadcast uses `vm.startBroadcast(PRIVATE_KEY)` only when gated);
  `broadcast/unsigned_tx_template.json` (placeholder proof `[]`; **not broadcastable**).
- **Exact commands (env names only):**
  `cd execution-campaign/reports/EX-382-winr-protocol-emergencywithdraw-replay/broadcast && RPC_URL="https://arb1.arbitrum.io/rpc" ATTACKER="<your address>" AMOUNT_WEI="640947689316435835440718" EPOCH="63175" bash run.sh`
  Expected (`evidence/broadcast_dryrun.log`): `Preflight(... currentEpoch: 63180, requestedEpoch: 63175, root: 0xbb1ad0f4…, paused: false, escrowWinrBalance: 32,732,646.851043168704981057, proofBytes: 0)` then `ABORT: NO_PROOF_SUPPLIED`.
- **Preflight / abort conditions:** wrong chain (must be 42161); epoch > currentEpoch; zero root;
  already withdrawn; escrow balance < amount; proof absent/malformed/wrong (MerkleProof revert); missing
  `CONFIRM_BROADCAST` or `PRIVATE_KEY` in broadcast mode. Simulation/fork evidence:
  `evidence/fork_test_fresh.log` (6/6 at block 537950211) and `evidence/broadcast_dryrun.log`.
- **Private mempool:** Arbitrum sequencer/private RPC (`https://arb1.arbitrum.io/rpc` or own node);
  `cast publish`/`forge script --broadcast` with raw tx; no canonical Flashbots Arbitrum relay; ENV
  `PRIVATE_KEY` only.
- **Rollback/exit plan:** no on-chain rollback; `emergencyWithdraw` ignores `paused`. Do not deposit
  without verified proof; if deposited, only off-chain normal settlement withdrawal can recover; if
  real proof ever arrives, validate dry-run against root then sell/bridge per §2. Explorer links and
  addresses are in `broadcast/README.md`.

## 10. Verdict and reasoning

- **NO-GO — `no_go`.** Contract bug is live and fork-proven (impl hash unchanged, escrow 32.76M WINR,
  expiring/replay per-epoch claim), but the attack cannot be initiated permissionlessly: the leaf is
  bound to `msg.sender`, only roots exist on-chain, the sibling proof lives in the off-chain backend,
  the deployed site has no emergency-withdraw selector/UI/API, and all-time `EmergencyWithdrawal` logs
  are zero. The settler is `onlySettler` and cannot be forced. Per campaign brief, a trigger requiring
  an unforceable privileged/off-chain action is NO-GO.
- **Single blocking fact:** no obtainable valid own-leaf Merkle proof (plus settler inclusion).
  **What would flip it:** a public, verified proof retrieval for any user's leaf for a settled epoch
  (or operator API/emergency tree publication); then a proof-enabled dry-run would support a
  `triggerable_conditional` candidate (~$427.78 net at $500 k=2 within ~10 min; exit-capped ~$5,399;
  watch 78% exit haircut and duplicate EX-311).
- **Residual caveats:** off-chain proof policy is not observable on-chain (hence confidence MEDIUM);
  duplicate EX-311 must be reconciled by parent; dossier overstated proof availability and exit value
  and used 1M WINR PoC above budget. No secrets; no broadcast/sign/transfer/approve.

## 11. Evidence index

- `evidence/live_state_pin.json` — block 537950211 hash/timestamp 1798606455 (`2026-12-30T04:54:15Z`),
  code hashes (proxy/impl/USD impl/token), EIP-1967 slots, config calls, balances, 51 roots sampled,
  last-60k logs topic counts (58 Settled, 1 Deposited), lender/pool balances at pin.
- `evidence/fork_test_fresh.sol` / `evidence/fork_test_fresh.log` — fresh fork tests 6/6 PASS (double
  claim with pranked settler, stale-root, same-epoch block, bad-proof, live-root empty-proof).
- `evidence/impl_emergencyWithdraw_excerpt.txt` — verified source excerpt + events from Etherscan v2
  chainid 42161.
- `evidence/proof_surface_findings.json` — fresh site checks: 66 JS chunks lack selector `0xbc1b101b`;
  routes/API 404; sitemap 120 URLs no emergency/proof; FAQ text only; zero EmergencyWithdrawal logs.
- `evidence/kyber_exit_quotes.json` — fresh buy/sell Kyber routes ($5/$6/$7/$10/$50/$100/$250/$500/$1000
  buys, 2x sells, full escrow 32.76M WINR → 5,398.566824 USDC.e, 51xB quote).
- `evidence/bridge_quotes.json` — fresh deBridge DLN ETH→Arbitrum, Arbitrum→ETH, USDC.e→ETH 5/500.
- `evidence/economics_calculations.json` — pin values, dossier reconciliation, theoretical k=2/min
  capital/max $4,898.56, exit haircut 78.04%, flashloan hypothesis table, lender balances.
- `evidence/broadcast_dryrun.log` — guarded dry-run preflight at currentEpoch 63180/escrow 32,732,646.85
  WINR, abort `NO_PROOF_SUPPLIED`; no broadcast.
- **UNVERIFIED:** off-chain operator proof issuance policy/API (no public endpoint found); fallback
  bridge alternatives (Wormhole/Mayan/CEX); legacy staking/OFT contracts not re-audited beyond state
  check; `rpc.flashbots.net/arbitrum` behavior treated as non-Arbitrum. No keys/secrets; no broadcast.
