# EX-311 — JustBet (WINREscrow) — Arbitrum One

**Verdict:** NO-GO · **Category:** no_go
**Confidence:** MEDIUM (contract bug, live state and fork reproduction are HIGH-confidence; the decisive blocker is that the required own-leaf Merkle proof is only held by the off-chain JustBet/WINR backend and no permissionless proof source was found, but an operator could theoretically supply one on request)
**State checked at:** 2026-12-30T01:38:03Z / Arbitrum block 537910031 (`0x0e31acb301e737c19e98a160f674dd4b1047b048edbc27281a3820e3f0c8c6b0`; later dry-run recheck at currentEpoch 63150)
**Dossier:** `extractables/conditional/EX-311-justbet-emergencywithdraw-replay.md` · **Broadcast package:** `broadcast/`

## 0. TL;DR

- **Bug is real and still live (fork-proven 6/6 at block 537910031).** `WINREscrow.emergencyWithdraw(amount, epoch, proof)` at `0xD75a51364440dAF83B78B9888D2b8F28eaC0D280` (impl `0x3a343bf868bebfde7fbeac8fda2e4dccef419dfe`, 9,611 B, code keccak `0x119e…d366`) accepts any historical nonzero epoch root (`epoch <= currentEpoch`) and tracks claims only per `(user, epoch)`, so the same leaf can be claimed for multiple epochs or after a normal withdrawal. Escrow holds **33,212,456.016377967898021884 WINR** at pin (33,110,573.52 WINR in a later recheck): nominal **$24,924** at WINR $0.00075045.
- **Decisive NO-GO blocker — proof not permissionlessly obtainable.** The leaf is `keccak256(bytes.concat(keccak256(abi.encode(msg.sender, amount, epoch))))`; only `merkleRoots[epoch]` is on-chain. The sibling path lives only in the off-chain snapshot backend. The deployed JustBet frontend has **no `emergencyWithdraw` ABI/selector** (`0xbc1b101b` absent from 63 JS chunks), no emergency/recover/proof page (sitemap 66 URLs; probes 404), no public proof API, and there are **zero all-time `EmergencyWithdrawal` logs** (Etherscan: “No records found”; RPC last 60k blocks: 0). Terms advertise emergency withdrawal as a feature, but no mechanism to obtain a proof exists publicly; the PoC only reproduces the contract bug by impersonating the settler (`vm.prank(settler)`) and posting a **single-leaf root** with an **empty proof**, which the real attacker cannot do. The settler is `onlySettler`/off-chain; it cannot be forced.
- **Economics (theoretical only, if a proof existed):** within the $500 budget, buy 640,947.689 WINR for 500 USDC.e (live Kyber quote, 2.86% cost), wait for 2 epochs containing the leaf, claim 2× B, sell 1,281,895 WINR on Kyber → **928.02 USDC.e**, gross net **+$428.02** before ~$0.10 gas/bridge; min theoretical capital **~$10.24** for a $10 slice (+$9.33 net). Dossier's headline max **$21,446.93 is wrong even nominally and ~4× wrong realizable**: selling the entire 33.21M WINR escrow via live Kyber aggregator yields only **$5,398.46 USDC.e** (78.3% exit-liquidity haircut vs $24,924 mid). **Realizable expected net now = $0** because no proof exists.
- **Why NO-GO, not maturity_gated/triggerable:** this is not a wait; the trigger requires off-chain settler inclusion **plus** an operator-held Merkle proof that cannot be derived or forced on-chain. Per the brief (“no_go when a victim/privileged action is required and cannot be forced”), this is NO-GO. If a legitimate proof publication API/emergency procedure is confirmed live, it would flip to a `triggerable_conditional` candidate (~$428 within budget at k=2; ~$4,898 budget-constrained full-escrow drain over ~52 epochs, or ~$5,399 exit ceiling with a smaller slice over more epochs).
- **Overlap:** `EX-382-winr-protocol-emergencywithdraw-replay` is the same deployed contract and same root cause (wave 51, pin 537569847; its dossier explicitly asks the parent to deduplicate against EX-311). The same proof blocker applies to both; the parent should not create a duplicate GO. No prior EX-01…EX-223 report overlaps.

## 1. Dossier re-derivation against live state

- **Deployment (fresh pin block 537910031):** proxy `0xD75a51364440dAF83B78B9888D2b8F28eaC0D280` (163 B, keccak `0x31b47bc8…0953`); EIP-1967 impl slot = `0x3a343bf868bebfde7fbeac8fda2e4dccef419dfe`; impl code **9,611 B**, keccak **`0x119e01b57db4a5359797e096d50dac25dd8a1826a32d522d022bc88e9bc2d366`** — exact match to dossier. Verified source (Etherscan v2, v0.8.28) confirms `emergencyWithdraw` code and `IWINREscrow` event/interface. `paused() = false`; `timelockDelay = 86,400 s`; `owner() = adminWallet() = 0xD4b702B51F531B50db1cDDfe85270619FE46a571` (EOA; no code); `settler() = 0x308a0f4Fd17a4c4d4c0f57796F5eD73F1Ce50bFA` (EOA); `bankroll() = 0x5eD22F7693fea5A0B45dB31771aa94E941b6df8a`; `winr() = 0xD77B108d4f6cefaa0Cae9506A934e825BEccA46E`; `pendingAdminEarmark=0`; `bankrollShareBps=5000`.
- **Live state:** `currentEpoch = 63136`; escrow WINR balance raw
  **33,212,456,016,377,967,898,021,884** = **33,212,456.016377967898021884 WINR**; bankroll WINR
  446,373,706.242638824519791825; WINR decimals 18; supply exact max. 45 of 46 sampled roots
  (epochs 63091–63136) are nonzero (the latest root 63136 = `0x64235f26…64792b`); 59 `Settled` logs and
  1 `Deposited` log in the last 60,000 blocks; `EmergencyWithdrawal` logs in last 60k = **0** and
  all-time Etherscan logs = **“No records found”**. In a later dry-run recheck (after pin), currentEpoch
  was 63150 and escrow balance 33,110,573.5217 WINR, still with the vulnerable impl/root/pause state
  (`evidence/live_state_pin.json`, `evidence/broadcast_dryrun.log`).
- **Exact bug path (verified source + fork):** `emergencyWithdraw(amount, epoch, proof)`:
  `require(amount != 0)`, `if (epoch > currentEpoch) revert InvalidEpoch()`, `root = merkleRoots[epoch]`,
  `if (root == 0) revert NoMerkleRoot()`, `if (emergencyWithdrawn[msg.sender][epoch]) revert AlreadyWithdrawn()`,
  `leaf = keccak256(bytes.concat(keccak256(abi.encode(msg.sender, amount, epoch))))`,
  `MerkleProof.verify(proof, root, leaf)`, set `emergencyWithdrawn[msg.sender][epoch]=true`,
  `winr.safeTransfer(msg.sender, amount)`. No latest-epoch restriction, no cumulative claim, no pause
  guard, and no delay. `settle(...)` (onlySettler) increments `currentEpoch`, stores root, pays recipients
  (`WithdrawalFailed` if transfer fails), splits bankroll/admin. USDEscrow (`0xFA08…D38`, impl
  `0x7aa3dda…9051`, code keccak `0x91c272dd…e236`) is the hardened fork (usd currentEpoch 27993,
  snapshotEpoch 27947) and is not vulnerable.
- **Fresh fork proof (`evidence/fork_test_fresh.sol`, `evidence/fork_test_fresh.log`, block 537910031, 6/6 pass):**
  - `test_fresh_state_at_pin_537910031` — epoch=63136, paused=false, timelock=86400, escrow balance exact, owner/settler/roots active.
  - `test_doubleClaimAcrossEpochs_reproduction` — with `B = 640,947.689316435835440718 WINR`, deposit B, impersonate settler to post single-leaf roots e1/e2, claim twice; attacker receives 2B; escrow net drain B (confirming the per-epoch bug, but only with settler-forged roots).
  - `test_staleRootAfterNormalWithdrawal_reproduction` — deposit 500,000 WINR, root e1, normal `settle` pays 500,000, stale `emergencyWithdraw` pays another 500,000.
  - `test_sameEpochReplayBlocked` — same epoch replay reverts `AlreadyWithdrawn`.
  - `test_negativeControl_liveRootEmptyProofRejected` — bare empty-proof call against the real live root epoch 63136 reverts (no public proof).
  - `test_negativeControl_badProofRejected` — wrong sibling proof reverts `InvalidProof`.
- **Dossier difference table:**

| Item | Dossier claim (pin 537399000) | Fresh live pin 537910031 | Difference / impact |
|---|---:|---:|---|
| Proxy impl / code keccak | `0x3a343b…` / `0x119e…d366` | identical | bug unchanged, no upgrade/fix |
| Escrow WINR balance | 31,442,506.251880715411456744 WINR | **33,212,456.016377967898021884 WINR** | +1,769,949.76 WINR (+$1,328 nominal at $0.00075); more funds present but same blocker |
| `currentEpoch` | 62662 | **63136** (later recheck 63150) | +474 epochs; roots still posted |
| Nonzero roots | 14/28 sampled 62635–62662 | **45/46 sampled 63091–63136** | root production still active (~4.25 min/epoch) |
| WINR price | ~$0.0006821 | **$0.00075045** (GeckoTerminal/CoinGecko) | +10% |
| `paused` / owner / settler / timelock | false / `0xD4b7…` / `0x308a…` / 86,400 | identical | unchanged |
| Max extraction headline | 31.44M WINR ≈ **$21,446.93** | nominal 33.21M ≈ $24,924; **realizable DEX exit 33.21M WINR = $5,398.46 USDC.e (78.3% haircut)** | dossier counted NAV as cash and ignored exit depth |
| Proof availability | “advertised emergency-withdrawal feature supplies proof” / PoC uses empty proof with single-leaf root | terms advertise feature only; **no frontend selector/UI/route, no public API/proof file, 0 on-chain EmergencyWithdrawal logs**; PoC requires `vm.prank(settler)` to choose root/tree | dossier's trigger is not permissionless; PoC does not test real proof acquisition |
| `B = 1M WINR` PoC economics | $682.10 net on 2 claims | 1M WINR buy costs ~$775–780 (above $500 budget); at $500 budget B=640,947.69 → k=2 net **+$428.02** before gas/bridge | dossier ignored buy-side acquisition slippage/fees and budget |

## 2. Cross-chain funding and repatriation (ETH treasury)

- **ETH -> Arbitrum:** deBridge DLN live quote chain 1 → 42161 native ETH (request 0.005 ETH):
  `srcChainTokenIn.amount = 0.005029335649838662 ETH` (includes 0.0000293 ETH opex; ~$0.011),
  destination **0.0049960008 ETH** (~$7.71 at ETH $1544); execution seconds; fallback canonical Arbitrum
  bridge (L1→L2 ~minutes) or CEX ETH withdrawal (KYC/fees UNVERIFIED). Arbitrum native ETH is the gas
  token; no separate gas swap. For buying WINR you can use native Arbitrum ETH -> WETH/WINR pool or swap
  ETH/USDC to USDC.e; the Kyber quotes below use USDC.e (Arbitrum bridged USDC `0xFF970A…CC8`).
- **Arbitrum -> ETH (profit repatriation):** deBridge DLN 42161 → 1 native ETH (request 0.005 ETH):
  `srcAmount 0.005036050410761762 ETH` → **0.0049960008 ETH** (~$0.011 fee). For USDC.e exit, deBridge
  quote 5 USDC.e request: srcAmount **5.057511 USDC.e** → **0.003266325985747954 ETH** ($5.032 at
  $1544; ~$0.030 bridge/opex). Fallbacks: canonical Arbitrum bridge withdrawal (~7 days), CEX
  USDC/ETH deposit (KYC), or swap USDC.e→WETH on Uniswap/Curve then Uniswap to USDC-ETH. Quote raw in
  `evidence/bridge_quotes.json`.
- **Fallback failure modes:** quotes expire/solver liquidity, bridge contract/validator risk, wrapped
  asset handling; for a ~$428–$5,399 exit the fixed costs are small (<0.5%), not the blocker. If proof
  were absent, no exit is attempted; the only capital at risk is whatever B was deposited.

## 3. Private mempool / front-running

- **Arbitrum One:** centralized sequencer, no public pending-tx mempool; transactions are ordered at
  the sequencer (FIFO/PGA/Timeboost). There is **no verified canonical Flashbots Protect or MEV Blocker
  Arbitrum relay**; a test of `REDACTED/arbitrum` returned an Ethereum-height block, not
  Arbitrum, so treat it as mainnet-only. Best route: submit via your own/private Arbitrum RPC or the
  sequencer RPC (`https://arb1.arbitrum.io/rpc`; optional `cast publish` raw tx), or bloXroute/Merkle
  Arbitrum private endpoint if subscribed (UNVERIFIED). Add a priority fee if needed.
- **Copycat:** Merkle leaf includes `msg.sender`, so a searcher cannot reuse your proof to claim to
  their address. A copycat with the same proof but different address fails `MerkleProof.verify`.
  Copying the calldata from a public feed only reveals a leaf for your address; no direct theft. The
  real issue is proof acquisition from the operator, not MEV. Root posting is settler-only; if a root
  is posted and proof exists, anyone with that exact address/proof can race only against another tx from
  your own key; use a private RPC for clean inclusion.

## 4. Flashloan feasibility

| Hypothesis | Live check / exact math | Result |
|---|---|---|
| 1. Atomic flashloan of required asset | Required asset is WINR (or USDC to buy it) held across **at least one future snapshot epoch**: 59 `Settled` events in 60,000 blocks (~4.25 min average); `settle` is `onlySettler` (off-chain EOA), and the own-leaf proof comes from the off-chain tree. Even if a lender exists (Camelot V3 pool `0xc35a…` holds **48,982,596.847 WINR** + 5,652 USDC.e; Uniswap V3 pool `0xEe9B…` holds **4,905,838.578 WINR**; Balancer V2 Vault holds only **528.244 WINR** — far below 640,947.7), the root/proof cannot exist in the same tx. Atomic repayment is impossible. | **Impossible (multi-epoch + off-chain proof).** |
| 2. Acquisition-only flashloan | Borrow USDC/WINR, buy/deposit B, repay from exit in same tx? No exit until a settler posts a future root and proof is issued; cannot repay atomically. Same for flash-swap from Camelot pool (`algebraSwapCallback`). | **Impossible (time/off-chain gate).** |
| 3. LP / receipt / PT token flashloan | Escrow has no LP/receipt/PT token. WINRBankroll shares/token pools cannot substitute for the escrow leaf; balance proof is per `(msg.sender, amount, epoch)`. | **Not applicable.** |
| 4. Flashloan + collateralized loop | No lending market lists WINR escrow balances as collateral; no WINR borrow/collateral loop; Balancer Vault WINR balance 528.244 too small. | **Not feasible.** |
| 5. Cross-chain / non-atomic variant | Capital B must be held across k epochs (~4.25 min each; k=2 ≈8.5 min) and proof obtained; ETH→Arbitrum funding exists (deBridge 0.005 ETH quote above) and USDC→WINR buy via Camelot shortfall? no — buy is possible; but proof blocker remains. Best non-atomic funding: bridge / own USDC.e, buy B, deposit; still NO-GO because proof is unavailable. | **Non-atomic only; own capital needed; proof blocker.** |
| 6. Final determination | `flashloan_feasible = false`, provider `""`, fee `0`. Reason: atomic flashloan is **impossible** because the claim requires a future settler-posted root/off-chain proof; additionally the only trigger is unavailable. | **Impossible (multi-epoch/off-chain).** |

## 5. Minimum capital and loopability

- **Actual all-in capital now: not deployable.** Because no proof is obtainable, expected realizable
  profit is **$0**; attempting the trade without a proof risks the full deposited B (plus gas/bridge).
  Worst-case loss if one deposits B=500 USDC.e: ~$500.24 (B + bridge/gas), with no on-chain recovery
  except a cooperative off-chain normal withdrawal.
- **Theoretical minimum capital if a proof existed:** buy $10 USDC.e → **13,050.4738 WINR** (Kyber,
  out value $9.94, fee/impact ~0.58%); k=2 sell 26,100.95 WINR → **19.5706 USDC.e**; gross profit
  **+$9.57**; minus Arbitrum buy/sell gas ~$0.03 and bridge funding ~$0.05–0.1 → **~$9.33–9.5 net**.
  Minimum all-in ~**$10.24** (10 USDC.e + ~$0.24 gas/bridge), under $500. At $500 budget: B=640,947.689
  WINR; k=2 claims 1,281,895.379 WINR; sell → 928.022939 USDC.e; gross net **+$428.02**; after ~$0.10
  gas/bridge **~$427.8**.
- **Loopability / epochs:** no atomic loop; each additional epoch with the leaf gives another B claim
  (bounded by escrow balance and proof availability). With $500 B=640,947.69 WINR, draining the
  33,212,456 WINR escrow needs **52 epoch claims** (~3.7 h at 4.25 min/epoch) and yields gross exit
  ~$5,399.9, net ~**$4,898** after initial $500 and gas/bridge. With a $10 B, ~2,545 epochs (~7.5 days)
  approaches the same $5,399.9 exit ceiling with only ~$10 cost; not practical and still proof-gated.
  Binding constraint = proof availability (not capital or time).

## 6. Maximum profit and siblings

- **Live-liquidity-capped maximum (theoretical, if proofs were available):** selling the entire escrow
  balance 33,212,456 WINR via the live Kyber aggregator quote (route across Camelot/USDC.e, Uniswap/WETH,
  Camelot 0xaA6d…, plus small pools) gives **~$5,399.9 USDC.e** vs nominal mid-price $24,924 — **78.3%
  haircut**. Budget-constrained (~$500 capital, 52 epochs) net ≈ **$4,898**; theoretical exit ceiling
  with tiny B/long epochs ≈ $5,399. **`max_profit_usd` in verdict.json is the budget-constrained full-escrow
  net $4,898.0 (theoretical only; not realizable without proof).** Actual expected net now = **$0**.
- **Size quotes (live Kyber, `evidence/kyber_exit_quotes.json`):**

| Trade | Input | Output | Net (before gas/bridge) |
|---|---:|---:|---:|
| Buy WINR | 10 USDC.e | 13,050.47 WINR | — |
| Sell k=2 2× B | 26,100.95 WINR | 19.5706 USDC.e | **+$9.57** |
| Buy WINR | 50 USDC.e | 65,156.31 WINR | — |
| Sell k=2 2× B | 130,312.61 WINR | 97.4253 USDC.e | **+$47.43** |
| Buy WINR | 500 USDC.e | 640,947.689 WINR | — |
| Sell k=2 2× B | 1,281,895.38 WINR | 928.0229 USDC.e | **+$428.02** |
| Sell full escrow | 33,209,726 WINR (escrow 33,212,456) | **5,398.46 USDC.e** (≈$5,399.9) | nominal $24,924 → 78.3% liquidity haircut |

- **Sibling / duplicate table:**

| Target | Chain | Address | TVL / liquidity | Est. extractable | Status | Evidence |
|---|---|---|---:|---:|---|---|
| JustBet WINREscrow (EX-311) | Arbitrum | `0xD75a…D280` impl `0x3a343…9DFE` | 33,212,456 WINR escrow; exit $5,399.9 USDC.e | $0 realizable (proof blocker); theoretical $4,898 budget / $5,399 exit | **live vulnerable; NO-GO trigger** | this report; fresh pin 537910031 |
| **EX-382 WINR Protocol** (duplicate) | Arbitrum | same `0xD75a…D280` / same impl | 31,858,911 WINR at its pin 537569847 | same | **same root cause/duplicate; parent should deduplicate** | `extractables/conditional/EX-382-winr-protocol-emergencywithdraw-replay.md`; pocs/INDEX |
| USDEscrow (hardened fork) | Arbitrum | `0xFA08…D38` impl `0x7aa3dda…9051` | 4,944 USDC | $0 | fixed: snapshotEpoch, cumulative `emergencyClaimed`, 3-day delay | dossier + live impl hash |
| WINRBankroll | Arbitrum | `0x5eD2…8a` | 446,373,706 WINR | $0 | share accounting reconciles; no unprivileged drain found in dossier | live balance |
| WINR token | Arbitrum | `0xD77B…A46E` | max supply; MINTER_ROLE | $0 | standard ERC20, mint gated | live |
| Legacy staking / OFT / LP | Arbitrum | `0x248D…`, `0x7fBA…`, `0x9e18…`, `0x373E…`, `0xD833…` | ~26.65M + 197.75k + 2.5M WINR + ~1,073 USDC | $0 identified | no equal-or-higher unprivileged path found; unverified sources residual | dossier/wave51 |
| Other chains | — | — | — | — | WINR is Arbitrum-native; no sibling escrow deployment found | address discovery |

- **Duplicates:** pocs/INDEX has EX-311 (wave 42 JustBet) and EX-382 (wave 51 WINR Protocol) referencing the same deployed proxy/implementation/root cause; EX-382's dossier explicitly calls itself a duplicate and asks the parent to deduplicate. No EX-01…EX-223 report covers it. We record this overlap and recommend a single deduplicated entry; our proof blocker applies to both.

## 7. Timing, locks and maturity

- **Gate:** routine settler `settle(merkleRoot, toBankroll, toAdmin, recipients, amounts)` — only the
  off-chain settler EOA `0x308a…0bFA` can post roots, incrementing `currentEpoch` and setting
  `merkleRoots[epoch]`. Live cadence: 59 settles in last 60,000 blocks (~4.25 min/epoch; roots 45/46
  nonzero 63091–63136). The attacker must (a) deposit B and appear in a future snapshot root and
  (b) obtain the sibling Merkle path for leaf `(attacker,B,epoch)` from the backend. Neither step can
  be manufactured permissionlessly on-chain; the proof step is the hard blocker (no public proof
  source; 0 historical `EmergencyWithdrawal` events).
- **Dated calendar (hypothetical if a proof were provided):** T0 `2026-12-30T01:38:03Z` pin, fund
  ETH→Arbitrum ~seconds; buy B WINR / deposit; wait ~1–2 settle epochs (~4.3–8.6 min) for two nonzero
  roots containing the leaf; obtain proofs; call `emergencyWithdraw(B,e1,p1)` and `(B,e2,p2)` in two
  txs; sell claimed WINR via Kyber (seconds); bridge USDC.e→ETH via deBridge (~seconds to ~1 min). Same
  day; no >24h lock. But without proof the calendar stops at step 1 (do not deposit).
- **Shorten/bypass:** no way to force settler root posting or get a proof permissionlessly; cannot
  compute the sibling path from the root alone (Merkle preimage/hash security). Owner upgrade requires
  scheduleUpgrade + 24h timelock; pause does not stop `emergencyWithdraw`, but fixing requires owner.

## 8. Risk assessment

| Risk | Likelihood | Impact | Mitigation | Residual |
|---|---|---|---|---|
| Proof availability (decisive): no permissionless own-leaf Merkle proof | **H** | **H** | Do not deposit; script aborts `NO_PROOF_SUPPLIED`; only proceed if operator publishes a verifiable proof API/tree and proof checks against root | **NO-GO**; operator can withhold/deny proof indefinitely |
| Smart contract: `emergencyWithdraw` missing cumulative/latest guard | H (confirmed) | H (direct escrow drain) | Do not execute; if ever fixed, bug gone | Live vulnerable until owner upgrade |
| Counterparty/admin: owner can upgrade after 24h (`scheduleUpgrade`/`upgradeToAndCall`) or settler disappears | M | H | Owner is EOA; monitor ActionScheduled/Upgraded; if fixed, abandon | 24h timelock only; pause does not stop emergencyWithdraw |
| Market/exit liquidity: 33.2M WINR only realizes $5,399 USDC.e (78.3% haircut) | H | H | Size to $500 slice (~$428 k=2); quote via Kyber live; bridge small USDC | Thin pools (~$42.8k Camelot + $5.2k Uni); price impact/ slippage |
| Execution: RPC/gas/nonce failure after deposit | M | M | Preflight `run.sh` dry-run, gas headroom, private RPC | Deposit can remain as off-chain casino balance; no proof = no on-chain rescue |
| MEV/front-run | L | L | Leaf bound to `msg.sender`; copycat cannot reuse proof; private sequencer RPC | Competitor with same address/key only; no proof theft |
| Bridge failure (deBridge/ETH-USDC.e conversion) | L | M | Fallback canonical Arbitrum bridge (~7d) or CEX; small amounts | Delay/fee ~$0.03–0.1 |
| Regulatory/legal: online casino/gambling, KYC/geo restrictions, ToS | M | M | Read-only audit; no play/deposit in this work; if executing any off-chain account, check jurisdiction/ToS; no US persons? | Platform can freeze off-chain account; not on-chain bug |
| Token behavior: WINR standard ERC20/18 decimals, snapshot leaf 18-decimal units | L | L | Verified token code/supply; amount raw 1e18 units | None material |
| Worst-case loss | — | — | If user ignores NO-GO and deposits B without proof: lose up to **B + gas + bridge** (~$500.24 for $500 B); principal may be recoverable only via cooperative normal withdrawal | Avoid entirely; do not broadcast without proof |

## 9. Execution package

- **Files:** `broadcast/README.md`; `broadcast/run.sh` (dry-run default; chain-id check; `--broadcast`
  requires `CONFIRM_BROADCAST` + `PRIVATE_KEY` env); `broadcast/submit.sh`; `broadcast/foundry.toml`
  (solc 0.8.28, via_ir, artifacts to /tmp); `broadcast/script/EmergencyWithdraw.s.sol` (Foundry script:
  reads ATTACKER/AMOUNT_WEI/EPOCH/PROOF_HEX from env, emits `Preflight`, checks chain/root/epoch/balance/
  not-withdrawn, aborts if proof absent, otherwise `vm.prank` dry-run or `vm.startBroadcast(pk)` when
  `BROADCAST_MODE=YES`); `broadcast/unsigned_tx_template.json` (placeholder calldata; proof `[]`).
- **Exact commands:** see `broadcast/README.md`. Dry-run:
  `cd execution-campaign/reports/EX-311-justbet-emergencywithdraw-replay/broadcast && RPC_URL="https://arb1.arbitrum.io/rpc" ATTACKER="<your-address>" AMOUNT_WEI="1000000000000000000" EPOCH="63136" bash run.sh`
  Expected: `Preflight(... currentEpoch: 63150, requestedEpoch: 63136, root: 0x64235f…, paused: false,
  escrowWinrBalance: 33,110,573.52…, proofBytes: 0)` then `Revert ABORT: NO_PROOF_SUPPLIED ...`.
  Saved in `evidence/broadcast_dryrun.log`. The script never signs in dry-run; broadcast requires
  `CONFIRM_BROADCAST=YES_I_UNDERSTAND`, `PRIVATE_KEY`, `PROOF_HEX`, and `run.sh --broadcast`.
- **Simulation/fork evidence:** `evidence/fork_test_fresh.log` (6/6 tests at block 537910031, including
  double-claim and stale-root reproductions, same-epoch/bad-proof/live-root negative controls);
  `evidence/broadcast_dryrun.log` (preflight at later live epoch 63150 + no-proof abort).
- **Explorer links / preflight / abort conditions / private mempool / rollback:** in `broadcast/README.md`.
  Abort if wrong chain, epoch > current, root zero, already withdrawn, escrow insufficient, proof
  missing/invalid, or broadcast confirmation missing. No rollback; do not deposit without a verified
  proof; if a proof ever appears, validate dry-run then sell via Kyber quote and bridge via deBridge.

## 10. Verdict and reasoning

- **NO-GO — `no_go`.** The contract bug is live (impl hash unchanged, fork-proven double-claim/stale-root
  at block 537910031, escrow 33.21M WINR), but the attack cannot be initiated permissionlessly: the
  Merkle leaf is bound to `msg.sender`, only roots are on-chain, the sibling path is held off-chain, the
  deployed site has no emergency-withdraw selector/UI/proof endpoint, and there are zero all-time
  `EmergencyWithdrawal` logs. The settler is `onlySettler` and root/proof production is off-chain. Per
  the campaign brief, a path requiring a privileged/off-chain action that cannot be forced is NO-GO.
- **Single blocking fact:** no obtainable valid own-leaf Merkle proof (plus settler inclusion over
  off-chain epochs). **What would flip it:** public, verified proof-retrieval for any user's leaf for a
  settled epoch, or an operator/emergency-mode API publishing the snapshot tree and proofs; then a
  proof-enabled dry-run would likely justify a `triggerable_conditional` candidate (theoretical ~$428
  net at $500 k=2 within ~10 min, exit-capped ~$5,399 full escrow; downsize due thin DEX liquidity).
- **Residual caveats:** off-chain proof issuance policy is not observable from chain; cannot prove the
  operator would never supply a proof on request, hence confidence MEDIUM. Dossier misstated proof
  availability, overcounted exit value ($21,446 vs $5,398 realizable full exit), and used 1M WINR size
  above the $500 budget. Duplicate EX-382 must be reconciled; parent should not duplicate a GO.
  No broadcast/sign/transfer/approve was performed; no secrets in files.

## 11. Evidence index

- `evidence/live_state_pin.json` — block 537910031 header/hash/timestamp 1798594683 (`2026-12-30T01:38:03Z`), EIP-1967 slots, proxy/impl/USDEscrow code hashes, config reads (`currentEpoch=63136`, paused=false, timelock=86400, owner/settler/admin), escrow balance raw `33212456016377967898021884`, bankroll, 45/46 nonzero roots 63091–63136, last-60k `Settled`=59/`Deposited`=1/`EmergencyWithdrawal`=0.
- `evidence/proof_surface_findings.json` — terms quote, sitemap/route probes (404 for emergency/recover/proof/merkle/verify/withdraw), 63 frontend JS chunks checked with selector `0xbc1b101b` absent, `merkle` only in Ethereum RPC URL, API probes 404; all-time EmergencyWithdrawal no records.
- `evidence/etherscan_emergencyWithdrawal_alltime.json`, `evidence/etherscan_deposits_recent.json` — raw Etherscan v2 logs responses.
- `evidence/impl_emergencyWithdraw_excerpt.txt` — verified WinREscrow source excerpt for `emergencyWithdraw`.
- `evidence/fork_test_fresh.sol` / `evidence/fork_test_fresh.log` — fresh fork tests at block 537910031 (6/6 pass; double-claim, stale-root, same-epoch block, bad-proof, live-root empty-proof; pin assertions).
- `evidence/broadcast_dryrun.log` — guarded dry-run preflight at live epoch 63150, escrow 33,110,573.52 WINR, root 63136 nonzero, aborts `NO_PROOF_SUPPLIED`; no broadcast.
- `evidence/kyber_exit_quotes.json` — live KyberSwap Arbitrum route quotes: buys 10/50/100/250/500/1000 USDC.e→WINR; sells 640,947/1,000,000/1,281,895/2,000,000/33,209,726 WINR→USDC.e (33.21M → 5,398.463551 USDC.e; pools/routes/gas included).
- `evidence/bridge_quotes.json` — live deBridge DLN ETH→Arbitrum, Arbitrum→ETH, USDC.e→ETH quotes (raw).
- `evidence/economics_calculations.json` — pin numbers, dossier reconciliation, theoretical k=2/min-capital/full-exit economics, flashloan hypothesis table, lender/pool balances at pin (Balancer 528.244 WINR, Camelot 48,982,596.85 WINR, Uniswap 4,905,838.58 WINR), later dry-run recheck (epoch 63150, escrow 33,110,573.52 WINR), price snapshot. Latest live recheck values are also in `evidence/broadcast_dryrun.log`.
- **UNVERIFIED:** off-chain proof issuance policy/API (no public endpoint found); fallback bridge fees/times (Wormhole/Mayan/CEX); WINRBankroll/legacy contracts were not re-audited beyond dossier/state check; arbitrum `rpc.flashbots.net/arbitrum` endpoint behavior indicated non-Arbitrum height. No secrets/keys; no broadcast/sign/transfer.
