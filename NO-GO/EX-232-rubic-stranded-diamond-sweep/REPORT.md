# EX-232 — Rubic — Hemi/Metis/Scroll/Manta/Taiko/Linea/Berachain/Flare/PulseChain/Polygon zkEVM

**Verdict:** NO-GO · **Category:** no_go
**Confidence:** HIGH · **State checked at:** 2026-12-30T02:10:00Z
**Dossier:** `extractables/executable_now/EX-232-rubic-stranded-diamond-sweep.md` · **Broadcast package:** `broadcast/`

## 0. TL;DR

- The Rubic diamond sweep bug is **real and still live**: all 10 value-bearing chains have identical diamond codehash `0x7afba65d…9695`, same owner `0x00009cc2…eE8e`, same zero-fee public integrator record `[true,0,0,0,0]`, and exactly the same stranded balances at fresh pins as at the dossier pins. Fresh `eth_call` sweeps succeed for 18 ERC-20 lots + Pulse native 1100 PLS; fresh fork test at Hemi 6060654 and Metis 23707052 PASS 3/3 including the integrator control.
- **Economics fail the $5 floor before any bridge:** exit-adjusted gross is **$2.1770** (nominal upper bound $2.8059); fresh on-chain gas is **$0.1373** (Linea gas alone $0.1148 > Linea gross $0.0352, so skip Linea). Optimal local net excluding Linea = **$2.1193**; nominal upper-bound net = **$2.7482**. Both are below $5 by ≥$2.25.
- **Repatriation kills it:** each of 10 chains requires native gas-token funding and a swap/bridge back to the ETH treasury; fixed bridge/L1-claim/CEX costs (≥$0.50–$2 per chain) exceed every chain's gross except Hemi, and exceed total gross. All-in ETH-treasury realizable value ≈ **$0** (negative if funding/claim gas counted).
- Flashloan **unnecessary**: required principal is exactly 0 wei/tokens; the facet only checks `balanceOf(diamond) >= amount` and never pulls from the caller. No loop: one-time stranded pot, zero after sweep.
- Dossier's $2.164 net is not reproducible as an all-in number: Flare nominal is $0.8103 vs DEX exit $0.1814; Linea gas at fresh 0.48 gwei is $0.1148 not $0.0193; even the corrected pre-bridge net $2.1193 is far below $5. **NO-GO.**

## 1. Dossier re-derivation against live state

- **Deployed code:** on all 10 chains the diamond runtime is 5,176 B with keccak `0x7afba65d50d1e86a7cb1d11a317d23bc9a6f720f014ca8b3accf2e0a222d9695` (unchanged), `owner()` = `0x00009cc27c811a3E0FdD2Fd737afCc721B67eE8e` (unchanged). Diamonds: Hemi `0xDEDC96a5…3BB228`; Metis/Scroll/Manta/Taiko/Linea/Berachain/Flare `0xAf14797C…edBA1`; PulseChain/Polygon zkEVM `0x6AA981bF…E8d3`.
- **Bug path (deployed source):** `LibAsset._depositAndAccrueTokenFee` checks only `IERC20(asset).balanceOf(address(this)) >= amount`; the old `getERC20proxy().transferFrom(...)` is commented out (`src/Libraries/LibAsset.sol:185`). Calling `TransferWithBytesFacet.startBridgeTokensViaTransferWithBytes` (`0xe1731ba9`) or `TransferFacet.startBridgeTokensViaTransfer` (`0x8a2ef6e2`) directly on the diamond with `sendingAssetId` = stranded token, `minAmount` = amount, `bridgeData.integrator = 0x51c276f1392E87D4De6203BdD80c83f5F62724d4`, `receiver/refundee/destination = attacker`, `destinationChainId = 1`, `hasSourceSwaps=false`, `hasDestinationCall=false` passes the balance check and transfers the diamond's existing tokens. Flare/Pulse use `GenericSwapFacet.swapTokensGeneric` (`0xb3474174`) to spend the diamond's tokens/native via allowlisted router/WPLS.
- **Live fresh reads (raw JSON `evidence/live_fresh_reads.json`, summary `evidence/pins.json`):** fresh pins Hemi 6060654 (`0x41ebeb…`), Metis 23707052, Scroll 37384098, Manta 10437061, Taiko 15974785, Linea 33034439, Bera 30789928, Flare 77987466, Pulse 28435168, zkEVM 33391890 (chain head frozen; timestamp 2026-07-03T15:55:44Z). `integratorToFeeInfo(0x51c2…)` raw 5-word response = word0=1, words1–4=0 on all 10.
- **Balances unchanged:** every raw balance equals the dossier pin (Hemi 929425/48001; Metis 167894837870416/28445; Scroll 128280653835318870/14/98; Manta 212067; Taiko 65362/110280; Linea 73; Bera 25167276323150; Flare 362993585756078/139051/113234; Pulse 1100e18 native + 524309664862199824 DAI; zkEVM 2573063530977260451 ATF + 1252400652370781237 stMATIC). Nobody has swept.
- **Reachability:** fresh `eth_call` from `0x…bEEF` succeeds for 18/19 ERC-20 lots + Pulse native; zkEVM ATF fresh `eth_call` timed out on the public RPC (UNVERIFIED fresh, same frozen block/code as prior fork PASS); zkEVM stMATIC succeeded. Fresh fork test (`evidence/fork_fresh.log`) at Hemi 6060654/Metis 23707052: 3/3 PASS (both tokens, WETH/mUSDT, negative control with integrator `address(1)` reverts and leaves balance intact). No pause/upgrade/role gate found.

### Dossier vs live differences
| Dossier claim | Fresh live | Difference/reconciliation |
|---|---|---|
| 10 pins Hemi 6045405…zkEVM 33391890 | Fresh pins through 2026-12-30; zkEVM still 33391890 | Same code/owner/balances; zkEVM head frozen since 2026-07-03 (dossier did not note halt) |
| Gross $2.2064, gas $0.0423, net $2.1641 | Exit-adjusted gross $2.1770; nominal gross $2.8059; gas $0.1373 | Flare nominal $0.8103 vs DEX exit $0.1814; Linea gas $0.1148 (0.48 gwei) vs $0.0193; net all 10 $2.0397, optimal skip Linea $2.1193 |
| Flare 48.6004 WFLR quote | Fresh USDC.e quote 31.8600 WFLR; WETH/USDT fresh timed out (UNVERIFIED); dossier total used = $0.1814 | Exit ~78% below nominal; still <$5 |
| ATF price $0.05035 | No fresh DefiLlama price; dossier mark carried UNVERIFIED | If ATF=$0, total still ~$2.0 |
| Pulse PLS $4.1077e-6 | WPLS $4.8967e-6 fresh | Dust; total unchanged conclusion |
| Verdict EXTRACTABLE | Decisive: gross< $5, bridges/repatriation negative | **NO-GO** |

## 2. Cross-chain funding and repatriation (ETH treasury)

- **ETH → target chain:** Hemi canonical bridge (bridge.hemi.network, ETH, minutes; fallback Relay/LiFi/CEX); Metis Andromeda bridge (bridge.metis.io, ETH/METIS; fallback Relay/Stargate); Scroll native bridge (scroll.io/bridge, ETH ~20–30 min; fallback Across/Relay); Manta Pacific bridge (bridge.manta.network, ETH; fallback Relay/Stargate); Taiko official bridge (bridge.taiko.xyz, ETH; fallback Relay); Linea official bridge (bridge.linea.build, ETH; fallback Relay/Across); Berachain bridge/beacon deposit (hub.berachain.com, ETH/BERA; fallback Relay/Stargate); Flare has no verified native ETH bridge — use LayerZero/Stargate or CEX (exact contract UNVERIFIED); PulseChain Bridge (bridge.pulsechain.com, ETH→PLS; fallback CEX/Relay); Polygon zkEVM bridge (portal.polygon.technology, ETH; chain halted since 2026-07-03 so withdrawal is problematic). Fixed L1 gas/fees are ≥$0.50–$2 per route. Gas tokens: HEMI, METIS, BERA, FLR, PLS, or ETH (Scroll/Manta/Taiko/Linea/zkEVM use ETH; Berachain uses BERA).
- **Target → ETH:** swap each token to ETH/USDC on the chain DEX (Flare allowlisted router `0x4a1E5A90…` to WFLR; Pulse swap to WPLS/DAI; others chain DEX), then bridge back through the same canonical bridge (withdrawal + L1 claim gas) or Relay/Stargate; fallback CEX. Many bridges enforce minimum amounts >$1 and return AMOUNT_TOO_LOW for $0.006–$0.98 lots; canonical L1 claim gas ($0.5–$2) alone exceeds every chain's gross except Hemi and exceeds total $2.18. CEX fixed fees >$1.
- **Gas-token acquisition:** bridge/buy native gas token from ETH; needed amounts are $0.0000006 (Hemi) to $0.115 (Linea), but funding leg fixed cost > all but Hemi. If a wallet already has dust gas on all 10 chains, on-chain gas is $0.1373; even then pre-bridge net $2.0397 (optimal skip Linea $2.1193) is <$5 and no ETH-treasury exit is economical.
- **Net repatriated value:** ≈$0 (negative after fixed bridge/claim costs). This is a second independent NO-GO blocker.

## 3. Private mempool / front-running

- No Flashbots Protect/MEV Blocker relay runs on these 10 chains. Submit through the chain sequencer/direct RPC (`RPC_URL` env; private/sequencer endpoint where available): Hemi L2 sequencer, Metis sequencer, Scroll sequencer, Manta OP-stack sequencer, Taiko based-rollup proposers (public sequencing), Linea sequencer, Berachain/Flare/PulseChain validator RPC, zkEVM sequencer (halted). Public RPC exposes pending tx; use a private endpoint if one is available.
- Copycat analysis: calldata is public and permissionless; any observer can replay the same sweep call and take that chain's pot first. No approval/allowance is exposed. Bound loss = current pot per chain ($0.006–$0.977; total $2.177 exit-adjusted). Because the entire opportunity is below $5, front-running only converts a non-GO into a smaller non-GO; still, never broadcast on a public pending pool if you intend to race for a larger future balance.

## 4. Flashloan feasibility

Exact arithmetic: required upfront principal = **0 wei and 0 tokens**; `msg.value = 0`; `amount` equals the diamond's own `balanceOf`, not a transferFrom from caller. Fresh eth_calls and fresh fork test from zero-balance `0x…bEEF` prove that. Full hypothesis table in `evidence/flashloan_analysis.md`:

1. **Atomic flashloan of required asset:** not needed and value-destructive. Borrow required = 0; any loan X incurs fee f>0 and repayment X+f in same tx, with no acquisition to repay from except the already-swept tokens. Exact: principal $0, flashloan fee $0; net = gross − gas. No lender invented; no provider call made because no borrow exists.
2. **Acquisition-only flashloan:** not applicable/not needed: attacker acquires no token/position; all value is already in diamond custody. Borrow=0.
3. **LP/receipt/PT token flashloan:** not applicable: no LP/receipt/PT token is required or staked.
4. **Flashloan + collateralized loop:** not applicable: no yield/loop; each diamond balance is one-time stranded dust; after sweep = 0; looping cannot mint balance.
5. **Cross-chain/non-atomic substitute:** none needed: each sweep is atomic single-tx per chain; only funding gas and repatriating proceeds are cross-chain, and fixed fees exceed value.
- **Final determination:** unnecessary — capital is exactly $0, flashloan_fee_usd $0; verified by fresh `eth_call` + fork.

## 5. Minimum capital and loopability

- **All-in minimum capital:** operating gas at fresh prices = $0.1373 for all 10 chains (Linea $0.1148; all others $0.0225). Optimal execution skips Linea → gas $0.0225. Cross-chain gas-token funding adds fixed costs ≥$0.50–$2 per chain (~$5–$20 total), pushing all-in capital above $5; still far below $500. `min_capital_usd` = $0.14 (on-chain gas; funding extra noted).
- Fits $500? Yes (no shortfall), but profit is negative after funding/repatriation.
- **Loopability:** not loopable. One-time stranded diamond balances; after sweep balance=0; new accidental transfers are not a guaranteed stream/yield/epoch. Binding constraint = current stranded balances. `loops=0`, `loopable=false`, stop after one sweep per token; no decay/cumulative curve because no repeatable source.

## 6. Maximum profit and siblings

- **Optimized size:** balances are fixed; no trade-size optimization. Exit-adjusted per chain (fresh): Hemi $0.9772, Metis $0.2867, Scroll $0.0566, Manta $0.2120, Taiko $0.1755, Linea $0.0352 − gas $0.1148 = **−$0.0796 (skip)**, Berachain $0.0387, Flare $0.1814 (DEX exit), Pulse $0.0061, zkEVM $0.2076 (ATF price UNVERIFIED; even zeroed total remains <$5). Total exit-adjusted gross $2.1770, gas $0.1373, net all 10 $2.0397; optimal skip Linea net **$2.1193**. Nominal-mark upper bound skipping Linea net **$2.7482**. All below $5.
- **Sibling table (freshly re-verified):** see `evidence/siblings_duplicates.md`. Same diamond codehash across 47 live deployments; 10 value-bearing chains re-checked (balances/codehash/owner/integrator above). Other chains excluded by dossier scan (mainnet dust ~$0.039, Base <$0.001, Optimism 0, others 0/1-wei). Mainnet ERC20Proxy holds ~$4 accidental tokens but no public sweep path.
- **Duplicates:** `pocs/INDEX.csv` has only EX-232 for Rubic; no prior Rubic report in EX-01..EX-223. EX-220 Guave is analogous stranded-router sweep (different target; NO-GO), not duplicate.
- **Cap:** current 10-chain balances; no mint/emission; total capped at ≤$2.75 nominal.

## 7. Timing, locks and maturity

- No oracle/epoch/keeper/victim gate; path is permissionless now at every fresh pin. Best window = any block before another actor sweeps; no timing edge.
- Locks: none on-chain (transfers/atomic calls settle immediately). Bridge funding/repatriation would add delays (canonical withdrawals 7 days on Arbitrum-like routes; Scroll/Linea finalization hours; Relay seconds) but is uneconomic. No maturity date; `maturity_days=0`.
- Dated calendar: T0 (now) fresh reads/preflight → T0+1 block sweep on each chosen chain → T0+minutes swap to canonical asset → bridge/CEX repatriation (unprofitable; abort). No wait-for-gate strategy.

## 8. Risk assessment

| Risk | Likelihood | Impact | Mitigation | Residual |
|---|---|---|---|---|
| Smart contract: diamond cut/upgrade or facet removed before tx | L | H | Preflight codehash, owner, facet selector/eth_call immediately before broadcast; abort mismatch | Owner can upgrade; low likelihood, total loss at risk |
| Smart contract: balance already swept / changed | M | L | Read balanceOf(diamond) == amount_raw in preflight; abort if 0/changed | Copycat or user sweep |
| Market/exit: token price or DEX exit discount (Flare 78% below nominal; ATF illiquid) | H | M | Use DEX getAmountsOut/exit quotes; skip tokens where exit<gas; count ATF at $0 sensitivity | Realized value lower than nominal; still <$5 |
| Execution: gas spike/L1 data fee, RPC timeout, wrong chain | M | M | Fresh eth_gasPrice/chain-id checks; skip Linea (gas>gross); retry public RPC; dry-run first | zkEVM ATF eth_call timeout; chain frozen |
| MEV/front-running: copycat replays public calldata | M | M | Private sequencer endpoint where available; atomic single tx; bound loss ≤ pot $0.006–$0.977 | No private relay on most chains |
| Bridge/cross-chain: funding fixed fees, minimums, claim gas, frozen zkEVM | H | H | Do not bridge dust; route table verified; fallback CEX/Relay; abort if fee≥gross | Decisive: ETH-treasury net ≤$0 |
| Regulatory/legal: sanctions/KYC/token restrictions | L | M | DEX-only sales; no CEX if dust; record-keeping; legal review if material | Low for dust |
| Counterparty/admin: owner rescue/upgrade, token issuer freeze/blacklist (sETHFI/ATF/stMATIC) | M | H | Execute only current on-chain state; preflight allowances/blacklists via eth_call; no dependence on issuer after sweep | Admin/issuer can change state or block transfer |
| Token behavior: non-standard ERC-20/return values | L | M | Tested exact eth_call/fork per token; TransferWithBytes appends 0x00 ignored by standard tokens; skip tokens that revert | ATF fresh RPC timeout unverified |

- **Worst-case loss:** gas spent on reverted/failed sweeps at fresh prices = $0.0000006–$0.115 per chain (total $0.1373) plus any ETH bridged for gas tokens and stuck on frozen zkEVM or non-repatriable chains (~$5–$20 all-in if attempting all routes). No principal/approval at risk; no flashloan liability. Upside capped at $2.12 local / $2.75 nominal.

## 9. Execution package

- Files: `broadcast/README.md` (exact commands/env/addresses/explorer links/abort/private route/rollback), `broadcast/unsigned_txs.json` (19 unsigned tx: 18 ERC-20 + Pulse native), `broadcast/foundry.toml`, `broadcast/script/SweepRubic.s.sol` (`vm.startBroadcast(pk)`, reads `PRIVATE_KEY`/`TARGET`/`CALLDATA`/`EXPECTED_CHAIN_ID`/`CONFIRM_BROADCAST` from env, refuses unless YES), `broadcast/run.sh` (default dry-run `cast call` no key; broadcast guarded), `broadcast/submit.sh` (requires CONFIRM_BROADCAST=YES). Evidence: `evidence/live_fresh_reads.json`, `evidence/pins.json`, `evidence/economics_fresh.json`, `evidence/fork_fresh.log`, `evidence/dossier_reconciliation.md`, `evidence/siblings_duplicates.md`, `evidence/flashloan_analysis.md`, `evidence/exit_liquidity_and_bridges.md`, `evidence/broadcast_dryrun.log`.
- Commands: see `broadcast/README.md`. Preflight checks chain id, codehash, owner, integrator record, exact token balance; `run.sh --dry-run` tested on Hemi USDC.e (`0x` success, log in `evidence/broadcast_dryrun.log`). Abort on any mismatch/revert; skip Linea.
- Simulation evidence: `evidence/fork_fresh.log` — 3/3 PASS at fresh pins; `evidence/live_fresh_reads.json` — per-chain raw eth_call results/calldata. Private-mempool submission: set `RPC_URL` to sequencer/private endpoint env, `CONFIRM_BROADCAST=YES`, run `submit.sh`; never put keys in files/CLI.
- Rollback/exit: each sweep is one atomic call; revert leaves state unchanged (only gas lost). If lands, tokens at broadcaster; no second tx to complete; exit via chain DEX → bridge/CEX, documented as uneconomic here.

## 10. Verdict and reasoning

**NO-GO** (`no_go`). Decisive numbers: exit-adjusted gross $2.1770 (nominal upper bound $2.8059); fresh gas $0.1373; optimal local net skipping Linea $2.1193 (nominal upper bound $2.7482) — below the $5 floor by ≥$2.25. Second independent blocker: 10-chain gas funding and repatriation fixed costs exceed total gross, so ETH-treasury realizable value ≈$0 (negative counting funding/claim gas). The bug is genuine and still live (fresh eth_calls + fork), but there is no economically viable extraction, no capital need (flashloan unnecessary, principal $0), no loop/time accrual, and no privileged gate to manufacture.
What would change the verdict: a material new accidental deposit into one of the diamonds (e.g., Hemi balance rising to >$5 after net exit/bridge, or a single chain holding >$5 liquid stable/ETH), or materially lower bridge/claim costs with a liquid token >$5. Dossier overstatement: net $2.164 assumed nominal prices and stale Linea gas; corrected pre-bridge net $2.1193 and all-in ≤$0. Residual caveats for parent: zkEVM chain head is frozen at 33391890 (ATF fresh eth_call timeout; prior fork same state), Flare fresh WETH/USDT getAmountsOut timed out (dossier pin quote used), ATF fresh price UNVERIFIED.

## 11. Evidence index

- `evidence/live_fresh_reads.json` — raw RPC block headers/hashes, code reads/hashes, owner, integratorToFeeInfo raw responses, token balances, per-token sweep eth_call calldata/results, fresh DefiLlama prices, fresh gas prices.
- `evidence/pins.json` — compact fresh pin summary per chain.
- `evidence/economics_fresh.json` — per-chain nominal/exit/gas/net arithmetic and totals.
- `evidence/fork_fresh.log` — fresh Foundry forks Hemi 6060654/Metis 23707052, 3/3 PASS incl. integrator negative control.
- `evidence/dossier_reconciliation.md`, `evidence/siblings_duplicates.md`, `evidence/flashloan_analysis.md`, `evidence/exit_liquidity_and_bridges.md`.
- `evidence/broadcast_dryrun.log` — read-only cast call dry-run output.
- UNVERIFIED: fresh Flare WETH/USDT `getAmountsOut` (public RPC timeout; live USDC.e quote obtained; dossier 48.6004 WFLR used), fresh zkEVM ATF `eth_call` timeout/simulation (same frozen block/code as prior PASS), fresh ATF price mark (dossier mark carried; price unavailable from DefiLlama). None changes the <$5 / non-repatriable blocker.
