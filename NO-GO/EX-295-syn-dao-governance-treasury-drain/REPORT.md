# EX-295 — Syn DAO — Arc mainnet

**Verdict:** NO-GO · **Category:** `no_go`
**Confidence:** HIGH · **State checked at:** 2026-12-30T01:58:16Z / Arc block `39005436`
**Dossier:** `extractables/conditional/EX-295-syn-dao-governance-treasury-drain.md` · **Broadcast package:** `broadcast/`

## 0. TL;DR

The zero-threshold Governor + public `Treasury.releaseMilestone` path is live and re-proven on a fresh fork at Arc block `39005436` against the deployed old bytecode. But the entire reachable prize is **330,000 micro-USDC = 0.33 USDC gross**; Arc gas for the 4-step path is **0.02732 USDC**, leaving **0.3027 USDC** before bridge costs (~0.25 USDC after a CCTP round-trip estimate). That is **$4.70 below the $5 GO threshold**, requires ~2.00 days of waiting (`votingDuration` 120 s + `executionDelay` 172,800 s), and is **not repeatable** (Treasury empties; 0.33 native USDC and 0.11 EURC are unreachable; all 10 Crowdfund escrows are empty). **Verdict: NO-GO (`no_go`).**

## 1. Dossier re-derivation against live state

- **Chain / pin:** Arc mainnet, chain id **5042**, block **39005436**, hash `0xcff5ba164d5db16fbe50ffafc2c31f56f3deaa33b6a6365f8c28006a95a0c6c4`, timestamp `1798595896` = **2026-12-30T01:58:16Z**; 313,547 blocks (~43.5 h) after dossier pin 38691889. Block time ~0.5 s; base fee 20 gwei constant; gas token native USDC (18 decimals).
- **Deployed code unchanged:**
  - `SynArcTreasury` `0x8205e9782Fe54fD2aaD895b436B695db169F3d7B`: 21,478 B `0x6b06011165c3ad6dc4ce0ca7bde92ca134d4f0e3a456486bb921657bde315551` (dossier `0x6b0601116…`).
  - `SynArcGovernor` `0x4f76Fc6a76b16F58826739aC8EeCf7067FDE0025`: 7,742 B `0xb2c0cdede8b1a3d91675c5298fbbc2d1e3390f427939859937efc4dc525e23bd`.
  - `SynArcToken` `0x8f4b429794ABa4607d177b100Cc5e481D22d0ad4`: 7,967 B `0xba8cc34e9dbb509adbfc37e7a24cdcc0e2e4dfa40761993c5f4d2102269cbe87`.
- **Deployed-source verification:** public repo `kellycryptos/SynArc` shallow clone shows deployed behavior matches pre-audit commit **adf10cc** (parent of hardening commit `c208996` and later `d8a882d`, which are **not** on Arc mainnet). Evidence: `evidence/SynArcTreasury_deployed_commit_adf10cc.sol`, `SynArcGovernor_deployed_commit_adf10cc.sol`, `source_verification.json`. Deployed Treasury bytecode contains `getProposalExecutionData(uint256)` selector `0x9573c73d`, `releaseMilestone(...)` selector `0x3204c813`, and old literal `Three-way…`; fork trace shows `releaseMilestone` calling `Governor.getProposalExecutionData(171)` and `USDC.transfer(attacker,330000)`.
- **Bug path in deployed code:**
  - `SynArcGovernor.propose(...)` has no proposal threshold, no quorum, accepts arbitrary `votingDuration`; snapshotBlock = block.number − 1; with 10 sARC delegated, `castVote(id,1)` records 10e18 forVotes.
  - `Governor.state` returns `Succeeded` (4) when `block.timestamp >= endTime + executionDelay` and simple majority (`forVotes > againstVotes`) since impact 330,000 ≤ largeWithdrawalThreshold 50,000,000.
  - Old `Treasury._evaluateMatch` falls back to `Governor.getProposalExecutionData(proposalId)` when no registered order exists; `orderRecipient = executionTarget`, `orderAmount = treasuryImpactValue`, `orderDocHash = keccak256(bytes(deliverableURI))`; `receiptMatched` accepts supplied documentHash equal to that public hash; `humanRequired = amount > 50e6 && !humanApproved` false; `releaseMilestone` has no caller restriction below 50 USDC and transfers `usdcToken` (`0x3600…`) to recipient.
  - `releaseMilestone` sets `executedReleases[releaseKey]=true` and `proposalReleased[proposalId]=true`, decrements `usdcBalance`, leaving no repeatable path without new deposits.
- **Live state at pin:** `Treasury.usdcBalance=330000`; actual `USDC.balanceOf(Treasury)=330000`; `paused=false`; `humanReviewThreshold=50000000`; `minConfidenceScore=80`; `withdrawalCount=0`; `withdrawalDelay=86400`; `payeeChangeCooldown=172800`; `Governor.proposalCount=170`; `executionDelay=172800`; `largeWithdrawalThreshold=50000000`; `largeWithdrawalVotingThreshold=66`; token totalSupply 15,000,000 sARC; deployer nonce 184 (unchanged, no new deployments); `Governor.state(170)=3` (Defeated), `state(171)` reverts "Proposal does not exist".
- **Fork reproduction:** `evidence/fork_test_arc_39005436.log` — `forge test --fork-url <Arc RPC> --fork-block-number 39005436 -vvvv` 1/1 PASS. Trace (`evidence/fork_trace_arc_39005436.log`) uses live Token/Governor/Treasury bytecode at new pin; only Arc's custom USDC precompile is etched to a minimal ERC20 to seed the exact 330,000 balance (as in dossier; Arc precompile opcode not executable in revm).
- **Faucet live probe (read-only/validated):** `GET https://www.syndaopro.xyz/api/faucet?wallet=0x…F00d&network=mainnet` → `{"eligible":true,"network":"mainnet","amount":10}`; source route GET is read-only. `POST` with invalid `walletAddress:"0x"` returns HTTP 500 `{"error":"Address \"0x\" is invalid."}` — it passes the private-key config check (`DEPLOYER_PRIVATE_KEY||AGENT_PRIVATE_KEY||FAUCET_PRIVATE_KEY`) and fails only at address encoding before any write; proves a faucet signer is configured. **No valid faucet POST was executed by this audit** (would move 10 sARC); on-chain precedent: 73 holders at exactly 10 sARC, 71 deployer + 25 holder 10-sARC transfers in dossier logs.

### Dossier claim vs live observation

| Item | Dossier said (block 38691889, 2026-12-28T06:25:22Z) | Live at block 39005436 (2026-12-30T01:58:16Z) | Difference |
|---|---|---|---|
| Block | 38691889 | 39005436 | +313,547 blocks (~43.5 h at ~0.5 s/block) |
| Treasury `usdcBalance` / actual USDC | 330,000 / 330,000 | **330,000 / 330,000** | Unchanged |
| Treasury `paused` / thresholds | false / 50e6 / 80 | false / 50e6 / 80 | Unchanged |
| Governor `proposalCount` / `executionDelay` | 170 / 172800 | 170 / 172800 | Unchanged; no proposals created since |
| Deployer nonce | 184 | 184 | No new contracts/lineage changes |
| Code sizes/hashes | Treasury 21478 `6b0601116…`, Governor 7742 `b2c0cdede…`, Token 7967 `ba8cc34e…` | Exact full hashes match | Unchanged |
| Reachable assets | 0.33 USDC; 0.11 EURC unreachable; native 0.33 not mentioned | USDC 0.33; EURC mainnet 0.11 with configured `eurcToken` code size 0, `eurcBalance=0`; **Treasury native balance 0.33 USDC trapped** (no native transfer path); 10 escrows all 0 | Dossier correct; native 0.33 is also trapped, not extractable |
| Gas estimate | ~0.04 USDC | Fork trace calls 1,282,097 + 84,000 tx base = 1,366,097 gas × 20 gwei = **0.02732 USDC** | Dossier slightly overstated gas; net 0.3027 before bridge instead of ~0.29 |
| Net | ~0.29 USDC | **0.3027 USDC before bridge**, ~0.25 after ~0.05 bridge/gas estimate | Still 4.70 USD short of $5 |
| Faucet | live GET eligible, invalid POST proves key configured | Same live responses reproduced; valid claim not executed (no funds moved) | Consistent; faucet key could be rotated/stopped by operator at any time |
| Timing | 120 s + 172800 s (~2 days) | Same; from T0 2026-12-30T02:08:16Z → executable 2027-01-01T02:10:16Z | Consistent |

## 2. Cross-chain funding and repatriation (ETH treasury)

- **ETH → Arc:** Circle **CCTP v2 burn-and-mint native USDC** from Ethereum (domain 0) to Arc (domain 26). Arc's native gas token is USDC, so the bridged USDC both funds the ~0.027 USDC gas and is the profit asset. Standard CCTP transfer has no protocol fee (optional fast-transfer fee applies only if fast chosen); ~15–20 min attestation/finality; Ethereum approve+burn gas ≈ **$0.01–0.05** at live ~0.04–0.05 gwei; practical working balance ~1 USDC (no protocol minimum verified). Fallback: third-party USDC bridge to Arc (e.g., listings at garc.app / basedprotocol.net) or pre-fund an Arc wallet; no verified CEX Arc withdrawal route found.
- **Arc → ETH:** CCTP v2 burn native USDC on Arc (domain 26) → mint on Ethereum (domain 0); ~15–20 min; standard fee 0; Arc burn gas ~0.01 USDC; Ethereum mint gas ~$0.01; optional Uniswap V3 USDC→WETH/ETH (~0.05% fee + gas) to hold ETH, or keep USDC on Ethereum (canonical treasury asset). Fallback: keep USDC on Arc as treasury asset, or CEX if listed.
- **Gas-token acquisition:** no separate gas token — bridged native USDC pays Arc gas. If the attacker already holds Arc USDC, no bridge is needed (min capital ~0.03 USDC gas).
- **Net repatriated value:** 0.33 gross − 0.0273 Arc gas − ~0.05 estimated bridge+ETH gas (round-trip, not a live quote) ≈ **$0.25 USDC**, clearly <$5. Even with **zero** bridge fee/gas, net is 0.3027 USDC.

## 3. Private mempool / front-running

- **Arc mainnet has no established private mempool/MEV relay identified** (no Flashbots-style relay documented for chain 5042). Mitigation: submit via your own direct Arc RPC/own node; the plan is public for ~2 days, and the only value transfer is the final `releaseMilestone`.
- **Copycat analysis:** `releaseMilestone` pays the proposal's `executionTarget` (set to attacker in the proposal), not `msg.sender`. A copycat or front-runner calling `releaseMilestone` with the same proposal/docHash/invoiceHash can only transfer 0.33 USDC **to the attacker** and would mark the release executed (saving attacker gas). A third party cannot redirect the payee: `requestPayeeChange` at old commit `adf10cc` requires `msg.sender == governor || owner || currentTarget` (currentTarget = attacker after proposal is Succeeded), and `overridePayeeChange` is `onlyGovernorOrOwner`. The real front-run risk is the **owner pausing** the Treasury during the 2-day delay (`owner=0xE819…` EOA), not value theft.
- **Ordering/slippage:** no swap/exit slippage; amount is exact fixed micro-USDC. No private bundle needed; if the owner does not pause and a copycat executes, attacker still receives the USDC.

## 4. Flashloan feasibility (all hypotheses)

1. **Atomic flashloan of required asset: IMPOSSIBLE for the exploit path.** The required inputs are (a) 10 sARC from an off-chain faucet (free, no on-chain lender/DEX for sARC identified) and (b) ~0.027 USDC gas. The exploit is structurally **multi-transaction/multi-block**: delegate must precede propose by ≥1 block (snapshot `block.number-1`), and execution requires `block.timestamp >= endTime + 172800 s` — an atomic flashloan cannot span blocks/time, and there is no verified Aave/Balancer/Uniswap lender for sARC on Arc to flash-borrow in any case. Atomic USDC gas flashloan is irrelevant and not verified on Arc.
2. **Acquisition-only flashloan: UNNECESSARY (capital is dust).** sARC is acquired free from the public faucet (10 sARC/24h; suffices because vote weight only needs >0 and `state` only requires forVotes>againstVotes). Required gas is 0.0273 USDC; funding from an ETH treasury is ~1 USDC via CCTP. Far below the $500 budget.
3. **LP / receipt / PT token flashloan: NOT APPLICABLE.** sARC is a plain ERC20Votes governance token; there is no LP/receipt/PT token used in the path, and no sARC DEX/lending pool was found on Arc.
4. **Flashloan + collateralized loop: NOT APPLICABLE.** No sARC lending/collateral market identified on Arc; no leverage benefit on a fixed 0.33 USDC treasury payout; a 2-day loan would require collateral and interest far exceeding 0.30 USDC.
5. **Cross-chain / non-atomic variant: REQUIRED (only feasible mode).** Best funding route: bridge ~1 USDC via Circle CCTP v2 (Ethereum→Arc domain 26) for gas, claim free 10 sARC, then stage 1/2/3 over ~2.0 days. Alternative if already on Arc: no bridge, use existing USDC dust.
6. **Final determination:** **impossible** to make atomic (multi-block governance timelock) and **unnecessary** (capital dust); no flashloan can improve a $0.33 capped payout. `verdict.json`: `flashloan_feasible=false`, `flashloan_provider=""`, `flashloan_fee_usd=0`.

## 5. Minimum capital and loopability

- **All-in minimum:** Arc gas 0.02732 USDC (4 tx × 21k base + 1,282,097 call gas at 20 gwei) + ~1 USDC CCTP working balance if funding from Ethereum + ~$0.02 Ethereum gas ≈ **$1.05** (or $0.03 if already funded on Arc). Fits **$500** easily. No principal/lock, no flashloan fee.
- **Loopability:** **not loopable**. `releaseMilestone` marks `executedReleases[key]=true` and `proposalReleased[proposalId]=true` and decrements `usdcBalance` to 0; there is no other reachable USDC in Treasury or the 10 empty Crowdfund escrows; another run requires new USDC deposits. Faucet sARC has no DEX/liquidity (no saleable market identified) and is only governance weight. Binding constraint: **gross hard cap 0.33 USDC** and one-shot; zero viable loops (`loopable=false`, `loops=0`).

## 6. Maximum profit and siblings

- **Optimized size:** only amount that can be released is `Treasury.usdcBalance = 330,000` micro-USDC (proposal amount must exactly match `treasuryImpactValue` and live `usdcBalance`; above 50 USDC would require reviewer/supermajority and there isn't more than 0.33). Gross **0.33 USDC**; gas 0.02732; max net **0.3027 USDC** before bridge (~0.25 after estimated bridge). Shortfall to $5: **$4.70**.
- **Unreachable balances:** 0.33 native USDC at Treasury (old `SynArcTreasury` has no receive/fallback/native transfer/sweep; only ERC20 `safeTransfer`), 110,000 micro-EURC (0.11 EURC) at mainnet EURC `0xBef5…` (immutable `eurcToken` pointer is testnet `0x89b5…` with zero code; `eurcBalance=0`; `releaseMilestone` transfers only `usdcToken`), 10 SynArcCrowdfund escrows (all 0 native/USDC/sARC/EURC at pin), sARC faucet tokens (no DEX market found).
- **Siblings / overlaps:**

| Target | Chain | Address | TVL / balance | Estimated extractable | Status | Evidence |
|---|---|---|---|---|---|---|
| SynArcTreasury USDC | Arc 5042 | `0x8205e9782Fe54fD2aaD895b436B695db169F3d7B` | 0.33 USDC + 0.33 native USDC trapped | **$0.30 net** (0.33 gross − 0.027 gas) | Live, old unhardened code, fork PASS | live_state, fork_test, calculations |
| SynArc Tester (EURC 0.11) | Arc 5042 | EURC `0xbef5…`; configured `eurcToken` `0x89b5…` | 0.11 EURC | **$0** | Unreachable: configured pointer has no code; eurcBalance 0; release only USDC | live_state, negative_controls |
| SynArcCrowdfund escrows ×10 | Arc 5042 | `0x99955b…` etc (lineage) | 0 | $0 | All 10 accounts zero native/USDC/sARC/EURC | extra_reads |
| Upstream fixed SynArcTreasury/Governor | repo commit c208996/d8a882d (not deployed) | n/a | n/a | $0 | Fixed source replaces Governor fallback with registeredOrders + Unauthorized gate; not live on mainnet | source_verification |
| SynArc testnet deployments | Arc testnet | same repo deployments | testnet tokens | $0 | No mainnet value; no sibling mainnet deployment (deployer nonce still 184) | live_state deployer_nonce |
| Duplicate check | — | `pocs/INDEX.csv` has only EX-295 for Syn DAO; grep of all execution reports found no prior Syn DAO/SynArc report | — | — | No duplicate/overlap | pocs/INDEX.csv, reports grep |

- **What caps total:** 330,000 micro-USDC Treasury balance (hard cap), no other reachable assets, owner pause, faucet key availability.

## 7. Timing, locks and maturity

- **Gate sequence:** (1) faucet claim 10 sARC (off-chain, no wait beyond server); (2) `delegate` in block N; (3) `propose` + `castVote` in block ≥ N+1 (snapshot); (4) wait `executionDelay=172,800 s` + voting duration; (5) `releaseMilestone` once `state(id)==4 (Succeeded)`. `votingDuration` is attacker-chosen; minimal 120 s used in PoC/script (could be shorter >0 but block time ~0.5 s; still executionDelay dominates).
- **Lock >24 h:** yes, **~2.004 days** from start; exact maturity assuming start T0 = pin + 10 min = **2026-12-30T02:08:16Z**:
  - T0 2026-12-30T02:08:16Z — stage 1 delegate (or stage 1 earlier).
  - 2026-12-30T02:09:16Z — stage 2 propose (120 s voting) + castVote; snapshot sees 10 sARC from prior block.
  - 2026-12-30T02:10:16Z — voting ends; `state = Queued` until `endTime + 172800 s`.
  - **2027-01-01T02:10:16Z** — proposal becomes `Succeeded`; release executable.
  - **2027-01-01T02:14:16Z** — planned release with ~4 min block/buffer margin.
- **Shorten/bypass:** none found. `executionDelay=172800` is set in deployed Governor constructor/storage; no setter; direct `releaseMilestone` calls `Governor.state` which enforces `block.timestamp >= endTime + executionDelay`. Alternative `Governor.execute` + `executeWithdrawal` adds 86,400 s delay after Succeeded (longer). No secondary market or early exit exists.
- **Best execution window:** execute stage 3 immediately after Succeeded; during the 2 days the owner EOA can pause (`Treasury.pause()` onlyOwner) or the faucet operator can rotate keys/stop faucet before stage 2.

## 8. Risk assessment

| Risk | Likelihood | Impact | Mitigation | Residual |
|---|---|---|---|---|
| Smart contract: old Treasury uses unreviewed pre-audit code, any transaction revert | L | L | Fork-tested at fresh pin; script preflight checks bytecode/state/thresholds/hashes; revert costs gas only | 0.33 USDC at stake; low |
| Smart contract: owner upgrades/changes governor? Old Treasury `setGovernor` onlyOwner; owner can pause | M | H | Execute stage 3 immediately at maturity; preflight checks `paused==false` | Owner EOA `0xE819…` can pause during the 2-day delay, ending path; no way to force unpause |
| Smart contract: Faucet signer missing/rotated or cooldown changes | M | H | Live GET eligible + invalid POST proves key; claim before starting; on-chain precedent 96 transfers | Operator can stop/limit faucet at any time (off-chain dependency) |
| Market: USDC depeg / EURC irrelevant | L | L | 0.33 USDC stablecoin; no swap needed until repatriation | Minimal |
| Execution: Arc RPC 429/rate limits; 0.5 s block timing; nonce management | M | L | Use own RPC/retry; 3 separated stages with status checks; small gas buffer | Tx retry/fee waste ≤0.03 USDC |
| MEV / front-running: copycat executes release or owner pause | M | L | Copycat can only pay fixed `executionTarget` (attacker); no private relay on Arc; own node recommended | Owner pause is real; copycat harmless |
| Bridge: CCTP v2 attestation delay/failure; bridge contract risk | L | L | Standard CCTP burn-and-mint, fallback third-party bridge or keep USDC on Arc/Ethereum; bridge only ~1 USDC | 1 USDC at risk; fee/time estimate not live-quoted |
| Regulatory/legal: USDC/EURC issuer controls; exploit of DAO | L | L | Tiny amount, no KYC/allowlist in SynArc contracts; consider local law | Sanctions/regulatory policy could block USDC transfer in extreme case |
| Counterparty/admin: deployer EOA owns Token/Treasury and faucet; single point of control | H | H | No admin function needed by attacker; monitor state; stage quickly | Owner can pause or blacklist? No blacklist in Token; pause only Treasury |
| Token behavior: sARC ERC20Votes transfer standard; faucet gives exactly 10 sARC; snapshot weight requires self-delegation prior block | L | L | Script requires balance ≥10e18 and `getPastVotes(block.number-1)≥10e18`; fork-proven | None observed |

- **Worst-case loss:** bounded by working capital ~**$1.05** if bridged 1 USDC and path paused after funding (1 USDC remains yours on Arc/Ethereum, not lost, minus ~0.03 gas); at-risk gas/fees ~**$0.08** per attempt (0.027 USDC Arc gas + ~$0.02 Ethereum gas + ~0.01 return gas). No principal/collateral is locked; no liquidation exposure.

## 9. Execution package

- `broadcast/script/SynDaoDrain.s.sol` — staged Foundry script (`STAGE=1|2|3`): stage 1 `delegate`; stage 2 live reads `usdcBalance`, requires snapshot votes, calls `propose` + `castVote(1)`; stage 3 verifies `state(id)==4`, exact recipient/amount/hash, calls `releaseMilestone`.
- `broadcast/submit.sh` / `run.sh` — default dry-run; `--broadcast` requires `CONFIRM_BROADCAST=YES`; chain id 5042 and `Treasury.paused()==false` preflight; reads keys only from env; never prints keys; optional `PRIVATE_RPC_URL`.
- `broadcast/unsigned_txs.json` — 4 unsigned transaction templates (delegate, propose, castVote, releaseMilestone) with calldata + off-chain faucet steps; no keys/signatures.
- `broadcast/foundry.toml` + vendored `lib/forge-std/` — compiles with solc 0.8.30 (`forge build` passed; log in evidence/negative_controls note).
- `broadcast/README.md` — exact commands/env/abort conditions/explorer links/timing/rollback.
- **Commands:** see README; `STAGE=1 ./submit.sh --dry-run`, then `STAGE=1 CONFIRM_BROADCAST=YES ./submit.sh --broadcast`, etc.; stage 3 requires `PROPOSAL_ID`.
- **Simulation evidence:** `evidence/fork_test_arc_39005436.log` and `fork_trace_arc_39005436.log` (actual deployed bytecode at fresh pin; PASS).
- **Rollback/exit:** stages independent; if paused before stage 3, stop and reclaim/keep USDC; no approvals/locks left after stage 3; transfer out via CCTP or keep USDC.

## 10. Verdict and reasoning

**NO-GO (`no_go`).** Decisive verified blockers:
1. **Hard gross cap 0.33 USDC < $5:** `Treasury.usdcBalance = 330,000` micro-USDC and actual USDC balance = 330,000 at fresh pin block 39005436; only this amount is reachable. Net 0.3027 USDC before bridge, ~0.25 after; shortfall to $5 = **$4.70**. All other balances (0.33 native USDC at Treasury, 0.11 EURC at mainnet EURC, 10 Crowdfund escrows) are unreachable/empty.
2. **Not loopable:** one release drains the Treasury to 0; `proposalReleased`/`executedReleases` guard prevents repeats; no repeatable stream exists.
3. **2-day lock and owner/faucet dependencies:** minimum ~2.004 days to maturity (2027-01-01T02:14:16Z if started 2026-12-30T02:08:16Z); owner EOA can pause during the wait; faucet is an off-chain HTTP signer whose key could rotate. Even if it executes perfectly, payout is <$1.
4. **Flashloan does not apply:** atomic impossible due multi-block governance delay; capital is dust (~$1.05 from ETH treasury) and sARC is free from faucet.

**What would change the verdict:** if the same Treasury (or another live old-code SynArc Treasury) accumulates **≥ ~$5.30 USDC** reachable below the 50 USDC human-review threshold (or a reviewer path is available), the same 4-step path would become economically viable (still maturity-gated ~2 days; category `maturity_gated`), assuming faucet still issues 10 sARC and owner does not pause. No such balance exists now.

**Residual caveats for parent:** bridge fee/time for CCTP is docs-derived, not a live quote (but even zero bridge cost leaves $0.303 <$5); faucet valid POST not executed to avoid moving funds (key presence proven by invalid-POST error path + live GET + on-chain precedent); public repo old source behavioral match confirmed by live fork trace and bytecode selectors.

## 11. Evidence index

- `evidence/live_state_arc_39005436.json` — pinned block header, code sizes/hashes, Treasury/Governor/Token reads, USDC/EURC balances, raw call results.
- `evidence/block_header_arc_39005436.json` — raw `eth_getBlockByNumber` response.
- `evidence/extra_reads_arc_39005436.json` — all 10 Crowdfund escrow balances, attacker USDC/decimals, deployer nonce, bytecode selector checks.
- `evidence/faucet_probe.json` — live GET eligibility + invalid POST key check (no valid claim executed).
- `evidence/fork_test_arc_39005436.log`, `evidence/fork_trace_arc_39005436.log` — fresh fork PASS + full call trace with per-function gas.
- `evidence/calculations.json` — exact gross/net/gas, timing calendar, bridge route costs, shortfall.
- `evidence/SynArcTreasury_deployed_commit_adf10cc.sol`, `evidence/SynArcGovernor_deployed_commit_adf10cc.sol` — deployed pre-audit source (commit adf10cc).
- `evidence/source_verification.json` — code hashes, selectors, fixed-vs-deployed diff summary.
- `evidence/negative_controls.json` — EURC dead pointer, native USDC trapped, empty escrows, proposal 171 absent, non-repeatability.
- `broadcast/` — guarded staged scripts, unsigned tx JSON, README.
- **UNVERIFIED:** live CCTP fee/minimum quote and exact attestation time (docs-based estimate; immaterial: zero bridge cost still <$5); valid faucet claim (intentionally not executed; key presence probed via invalid POST); fresh Moonbeam/other-chain effects not relevant.
