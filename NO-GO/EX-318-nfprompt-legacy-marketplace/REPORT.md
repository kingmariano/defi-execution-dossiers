# EX-318 — NFPrompt — BSC

**Verdict:** NO-GO · **Category:** no_go
**Confidence:** HIGH · **State checked at:** 2026-12-30T01:40:05Z / BSC block 142281351 (hash `0xb46dd01afc551d0ebc7cafc11d27504b65200d3ee7a2a5f94910c53ee917707b`)
**Dossier:** `extractables/executable_now/EX-318-nfprompt-legacy-marketplace.md` · **Broadcast package:** `broadcast/`

## 0. TL;DR

The legacy NftMarketplace v0 at `0x203B859Fc25E3b2A4E051B7524C7EC9733eA29E4` is still live and
vulnerable at a fresh BSC pin: `marketStatus=true` (storage slot3 bit160 = 1), fee 250, beneficiary
Safe `0x9071...`, admin Safe `0x2589...`; `listItem` has no `msg.sender == seller` check and still
allows spoofing for token 8 (`0x2F5c...ed7b`) and token 10 (`0xcF22...bFa1`) whose owners still
have `isApprovedForAll(owner, 0x203b) == true`. A fresh fork at block 142281351 reproduces the
Safe-warming bypass and steals both NFTs for 1 wei each (deploy 638,562 gas; batch-2 attack
348,725 gas; ~$0.0235 gas at 0.05 gwei and BNB $456.26).

**But there is no realizable exit:** NFPrompt announced it is winding down (all AI models
suspended); NFP is down 99.5% year-over-year ($0.000115) after Binance/KuCoin delistings; the
only observable "comparable" is a stale unsold 0.01 BNB ask (token 7 on patched `0x2239`) and
other stale asks 0.03–0.06 BNB on the current v2 marketplace remain unfilled; no observable bid
or buyer exists. Per the brief, an asset with no observable exit has realizable value **$0**.
**Expected net now = $0.00; maximum realizable = $0.00; NO-GO (`no_go`).** The paper 2-token ask
would be ~$9.13 before gas, but that is not cash.

## 1. Dossier re-derivation against live state

Evidence: `evidence/live_state_parsed.json`, `evidence/raw_rpc_codes_storage.json`,
`evidence/eth_call_results.json`, `evidence/nft_storage_reads.json`,
`evidence/fork_test_fresh.log`, `evidence/source_and_bytecode_notes.md`.

- **Chain / pin:** BSC mainnet chain ID 56; fresh pinned block **142281351**
  (2026-12-30T01:40:05Z, hash `0xb46dd0...7707b`), read via `https://bsc.publicnode.com`;
  latest at check 142281353, later head 142292771. NFT storage variables re-read at latest and
  identical (supply counter unchanged).
- **Deployed code unchanged:** legacy `0x203b` = 7,656 bytes, codehash `0xa33926bf...ea37525`;
  patched `0x2239` = 10,166 bytes, `0xa6c92067...0ad97`; paused `0xfb8c` = 8,010 bytes,
  `0x4adf20d2...5db43`; NFT `0x4cb6` = 14,401 bytes, `0x3dca2f9e...a4a474`; all match dossier.
- **Live bug path:** legacy `0x203b.listItem(nft, seller, tokenId, price)` checks
  `seller == ownerOf(tokenId)` and `isApprovedForAll(seller, address(this))` but does not require
  `msg.sender == seller`. `buyItem` pays royalty/beneficiary/seller then
  `safeTransferFrom(listedItem.seller, msg.sender, tokenId)`. The beneficiary Safe is paid via a
  2300-gas transfer, so the attacker must warm `masterCopy()` and `getThreshold()` first.
- **Fresh fork proof (`fork_test_fresh.log`, block 142281351):**
  - `test_exploit_tokens_8_10_batch_fresh` PASS: both NFTs transferred to owner; gas 348,725.
  - `test_exploit_token8_fresh` PASS: gas 210,634.
  - `test_deploy_gas_fresh`: deploy attacker 638,562 gas.
  - `test_control_patched_reverts_fresh` PASS: patched `0x2239` reverts `Not Token Owner`.
  - `test_control_unapproved_reverts_fresh` PASS: token 1 (unapproved) rejected by `0x203b`.
- **Approvals live:** token 8 owner `0x2F5c3C5f...ed7b`, `isApprovedForAll(.,0x203b)=true`;
  token 10 owner `0xcF22A710...bFa1`, approved `true`. Both have no listing on `0x203b` or v2.
  First 20 tokens sampled: only 8 and 10 approved to `0x203b`.
- **State/guards:** `marketStatus=true`; beneficiary/admin unchanged; NFT `mintSwitch=true`,
  `defaultRoyalty=true`, `royaltyNumerator=500`, admin `0x2589...`; token supply counter
  `3,349,896` (slot9 `0x331d88`). No pause on legacy; admin Safe 2/3 could pause but has not.
- **Exit / listings live:** v2 marketplace listings for tokens 1–5 and 9 are active
  (`available=true`) at 0.05/0.05/0.03/0.05/0.06/0.05 BNB from the original owners; patched
  legacy token 7 is active at 0.01 BNB from owner `0xbaeeb4...`; all are asks, not sales. No
  observable bid/order exists; NFPrompt is wind-down. See `evidence/listing_samples.json`,
  `evidence/nfp_market.json`, `evidence/web_evidence.md`.

**Difference table**

| Dossier claim | Live observation at block 142281351 | Difference / correction |
|---|---|---|
| Legacy `0x203b` codehash `0xa33926bf...ea37525`, marketStatus true | Same codehash; slot3 `...01<admin>` => status 1; fee 250; beneficiary Safe `0x9071...` | None |
| Victim token 8 owner `0x2F5c...`, token 10 owner `0xcF22...`, approvals true | Same owners and approvals true | None |
| Patched `0x2239` rejects spoof | eth_call reverts `Not Token Owner`; fork control rejects | None |
| PoC attack gas 447,145 (522,547 incl deploy); net 0.0099776 BNB (~$4.55) per NFT at 0.01 BNB and BNB $456.13 | Fork: deploy 638,562 + token8 210,634 = 849,196 gas; batch2 348,725; gas ~$0.0235; paper 0.01 BNB = $4.5626/token at BNB $456.26 | Dossier gas estimate differs by contract/test; net is paper ask value, **not a sale**. Realizable $0 due no exit. |
| "Lowest active comparable listing 0.01 BNB (0x2239 token 7)" as value evidence | Token 7 is still an active ask at 0.01 BNB from same owner; current v2 asks 0.03–0.06 BNB also unfilled | A stale ask is not a trade; actual exit liquidity is zero |
| "Path repeatable across residual approvals ... aggregate value larger" | Confirmed at least 2; full approval count not exhaustively enumerated (supply 3,349,896, public log range limit); any additional approvals still have no observable buyer | Aggregate paper value does not change $0 realizable; exact full count UNVERIFIED (non-material) |
| Source `NftMarketplace.sol` has `msg.sender == seller` check | Saved source matches patched `0x2239` (contains `require(msg.sender == seller)`); legacy `0x203b` behavior proved directly from deployed bytecode via fork/eth_call | Source file is patched version, not legacy; live fork is authoritative |

## 2. Cross-chain funding and repatriation (ETH treasury)

Evidence: `evidence/bridge_fees_binance.json`, `evidence/calculations.json`.

- **ETH -> BSC:** Binance route (live public network table): deposit ETH/USDT on Ethereum,
  convert to BNB, withdraw BNB on BSC — `withdrawFee=0.00001 BNB` (~$0.0046),
  `withdrawMin=0.0001 BNB` (~$0.0456), 1 confirmation, deposit/withdraw enabled. On-chain gas
  needs ~0.00005 BNB (~$0.023). Fallback: Symbiosis/Relay/Stargate USDT BSC bridge then
  PancakeSwap USDT/BNB; bridge quote UNVERIFIED (fixed cost likely >$0.30).
- **BSC -> ETH:** BNB -> USDT on PancakeSwap (0.25% pool + ~$0.02 gas), then Binance withdraw
  USDT on Ethereum (`fee=0.4 USDT`, `min=5 USDT`, 6 conf) or withdraw ETH (`fee=0.00015 ETH`
  ≈ $0.23, `min=0.001 ETH`); fallback bridge USDT BSC->Ethereum (quote UNVERIFIED).
- **Gas token acquisition:** BNB is native on BSC; obtained directly from the Binance BNB
  withdrawal above (or PancakeSwap USDT->BNB).
- **Net repatriated value:** **$0.00** — no NFT exit; only an out-of-pocket gas/funding loss
  (~$0.023 gas + ~$0.05 funding minimum). If a verified private buyer existed at 0.01 BNB/token,
  gross 2-token proceeds $9.13 minus ~$0.023 gas = $9.10 before bridge/repatriation; still not
  backed by any observable market.

## 3. Private mempool / front-running

- **BSC has a public mempool** and validator/MEV competition; never submit this tx to a public
  RPC. Exact private routes: **bloXroute BSC** protected/private relay (`https://bsc.rpc.blxrbdn.com`
  with API auth; `blxr_tx` or protected RPC), **BlockRazor** BSC validator private relay
  (`https://bsc.blockrazor.xyz`), or **your own full node / validator peer** submitting direct
  `eth_sendRawTransaction`. `run.sh --broadcast` requires `PRIVATE_RPC_URL` and refuses
  `bsc-dataseed`/`publicnode`.
- **Copycat analysis:** the attack is a single atomic `listItem` + `buyItem` pair inside the
  attacker contract, but calldata/contract creation is visible in a public mempool. A searcher
  seeing it can copy the same `listItem`/`buyItem` calls for token 8/10 with higher gas and steal
  the NFTs (front-run). Mitigation: private relay only; keep `TOKEN_IDS` not advertised. Worst
  case if front-run: only gas lost (~$0.02); attacker contract never receives the NFT. If the
  copycat merely outbids same tx, value goes to copycat.

## 4. Flashloan feasibility

Evidence: `evidence/calculations.json`, `evidence/fork_test_fresh.log`.

1. **Atomic flashloan of required asset (BNB/WBNB):** unnecessary — required purchase price is
   **1 wei per NFT** (`2 wei` total for tokens 8 and 10) and gas is ~0.0000515 BNB (1,029,287
   gas at 0.05 gwei = $0.02348). Exact total on-chain capital = 2 wei + 0.0000515 BNB ≈ $0.0235,
   dust under the $500 budget. Borrowing even 1 wei from any lender would add repayment/fee
   complexity for zero benefit; no atomic lender needed.
2. **Acquisition-only flashloan:** not applicable — the NFTs are acquired via the 1-wei
   `buyItem`; no token/position purchase capital is required; BNB gas is dust under budget.
3. **LP/receipt/PT token flashloan:** not applicable — no LP/receipt/PT token exists or is
   needed; the exploit touches only ERC-721 approvals and 1 wei BNB.
4. **Flashloan + collateralized loop:** not applicable — no lending market/collateral loop; the
   operation is a one-shot atomic spoof. There is no repeatable stream (after tokens 8/10 are
   transferred, their approvals no longer help the attacker; any other approved token requires
   another token ID but no lending loop).
5. **Cross-chain / non-atomic variant:** not needed for atomicity — the exploit executes in one
   BSC tx; cross-chain funding only supplies ~$0.05 BNB and is a funding step, not a loan.
6. **Final determination:** **unnecessary (capital is dust)**. `flashloan_feasible=false`,
   `flashloan_provider="none — 2 wei purchase price + ~0.0000515 BNB gas (~$0.0235) dust; no
   lender/borrow needed"`, `flashloan_fee_usd=0`.

## 5. Minimum capital and loopability

- **All-in minimum:** on BSC, 2 wei purchase + ~1,029,287 gas × 0.05 gwei =
  `0.0000515 BNB` = **$0.0235**; plus a BNB balance for the deploy + attack tx. Binance BNB-BEP20
  withdrawal min 0.0001 BNB ($0.0456) + fee 0.00001 BNB ($0.0046) = **$0.050** minimum funding
  from an empty BSC wallet; add small L1 deposit/trade cost if coming from ETH (~$0.01–$0.50
  depending on route). Fits the $500 budget with >$499 headroom. Exact BNB could be held
  already: then min on-chain ~$0.0235.
- **Loopability:** `loopable=false`, `loops=0`. Binding constraint: **no exit/buyer** for
  NFPrompt NFTs, not capital. If one ignored exit, there are only 2 confirmed approved tokens
  (plus unknown extra approvals); each token can be stolen once; after transfer the victim's
  approval remains true for the marketplace but the attacker owns the token; no repeat/time
  accrual. Stop condition: no buyer / no observable exit. Cumulative profit is $0 regardless of
  token count (realizable), so no loop reaches $5.

## 6. Maximum profit and siblings

- **Optimized size:** all confirmed approved tokens (2) can be stolen in one tx for 2 wei + gas;
  no market depth to sell into. **Maximum realizable extractable value = $0.00**. Paper ask value
  at 0.01 BNB × 2 = `$9.1252`; after gas $9.1017 paper — but there is no buyer, so this is not
  cash. The historical 0.01 BNB token-7 ask and 0.03–0.06 BNB asks have remained unfilled.
- **Liquidity/exit cap:** zero observed bids/orders; project wind-down; NFP token at $0.000115
  (1y -99.5%, 24h volume ~$5.8k). Even if the entire 3.35M supply were approved, exit depth is
  $0; max realizable cannot exceed $0 without an external buyer.
- **Sibling / overlap table**

| Target | Chain | Address | TVL / liquidity | Estimated extractable | Status | Evidence |
|---|---|---|---|---|---|---|
| Legacy NftMarketplace v0 (primary) | BSC | `0x203B859Fc25E3b2A4E051B7524C7EC9733eA29E4` | 0 BNB; 2 confirmed approved NFTs; no observable NFT bids | $0 realizable (paper 2×0.01 BNB = $9.13) | LIVE, fork-proven | live_state_parsed.json; fork_test_fresh.log |
| Legacy v1 paused | BSC | `0xfb8cd07ab53b18834491f5ce276e62725c0199cb` | marketStatus=false (slot3 `...00...`) | $0 | paused/non-extractable | raw_rpc_codes_storage.json |
| Legacy v2 patched | BSC | `0x2239cd9e6487ce40A74d589647Ed395f5c2092a1` | marketStatus=true; spoof reverts `Not Token Owner` | $0 | patched | fork control |
| Current marketplace v2 proxy | BSC | `0x27b0F2B249D48a0f48ae874646267872Dc209EDe` | active asks 0.03–0.06 BNB, no observable sales/bids | $0 | current family; not legacy v0; spoof behavior not re-tested | listing_samples.json |
| opBNB current proxy/impl | opBNB | `0x29d2655c...D929` / `0x4d277eb9...a335` | not re-read this pass | $0 (dossier non-extractable) | UNVERIFIED sibling | dossier addresses |
| Other NFPrompt contracts (NftHelper/Purchase/Auction/etc.) | BSC | dossier inventory | no `listItem` spoof path claimed | $0 | not vulnerable to this bug | addresses/nfprompt.json |

- **Duplicates/overlap:** `pocs/INDEX.csv` has only EX-318 for NFPrompt; no prior EX report or
  other dossier targets `0x203b`/NFPrompt (grep across 416 INDEX rows + 239 reports found only
  incidental raw data hits). Not a duplicate of any other GO.

## 7. Timing, locks and maturity

- **Gate:** none. `marketStatus=1`, approvals live now, no lock/epoch/oracle/victim action.
  Best execution window is immediate (while admin Safe has not paused and approvals remain).
  Can the admin pause? Safe 2/3 `0x2589...` can call `modifyMarketStatus(false)`; no evidence of
  pending pause; risk only.
- **Locks >24h:** none (`maturity_days=0`, `maturity_date=""`). Proceeds (if any buyer) are
  immediate; there is no lock. No way to shorten/bypass needed.
- **Dated calendar:** T0 = now (2026-12-30) preflight/dry-run → same tx deploy+list+buy (atomic)
  → immediate NFT ownership → exit requires an external buyer (none observable); no gate date.
  Because exit does not exist, waiting does not improve economics.

## 8. Risk assessment

| Risk | Likelihood | Impact | Mitigation | Residual |
|---|---|---|---|---|
| Smart contract: admin Safe pauses `0x203b` (`modifyMarketStatus(false)`) or approvals revoked before tx | L | H | Re-run preflight (`marketStatus`, approvals, `listItem` eth_call) immediately before broadcast; private atomic tx | If paused/revoked tx reverts; gas loss only |
| Smart contract: Safe beneficiary 2300-gas payout reverts if warming wrong/absent | M | H | Contract warms `masterCopy()` + `getThreshold()` as proved; fork test passes | Gas loss if implementation changes |
| Market: no buyer / bid for NFPrompt NFTs; stale asks never fill | H | H | Do not count paper ask; verdict NO-GO; only execute with verified private buyer | Realizable $0; NFTs may be unsellable |
| Market: NFT value / floor falls further; NFP wind-down | H | M | Treat value as 0; no inventory risk if not executed | Already $0 count |
| Execution: gas spike / RPC failure / nonce ordering on BSC | L | L | 0.05 gwei live; use private relay/own node; preflight chain id/codehash; simulate fork | Gas <$0.1 |
| MEV/front-running: copycat sees listItem/buyItem in public mempool and steals tokens 8/10 | M | H | Private BSC relay/validator route only; `run.sh` refuses public RPC; atomic contract call | If front-run, only gas lost (~$0.02) |
| Bridge: ETH<->BSC route delayed/failed or CEX withdrawal disabled | L | L | Live Binance BNB-BEP20 enabled; fallback Symbiosis/Stargate USDT then PancakeSwap; amounts dust | Loss of small funding/gas; no principal |
| Regulatory/legal: stealing NFTs / market manipulation, jurisdiction/sanctions | M | H | Do not execute; this is a security finding/audit reproduction; consult counsel; no KYC/allowlist gate on chain but legal risk remains | Legal exposure if used for gain |
| Counterparty/admin: Safe admin/upgrade keys, marketplace pause; NFPrompt off-chain platform gone | M | L | Re-check storage/codehash; no reliance on off-chain service for vector; exit already $0 | If paused before tx, tx reverts |
| Token behavior: ERC-721 safe transfer / receiver checks / royalty rejection | L | L | Attacker contract implements receiver; fork test proves transfer and 1 wei payout; use `transferFrom` to EOA | Minimal; revert if nonstandard token |

- **Worst-case loss:** if executed and no buyer: gas+funding ~$0.05–$0.10 (assuming BNB already
  or via Binance withdrawal); no principal at risk beyond 2 wei + gas. If front-run: gas only.
  If user mistakenly buys a stolen NFT from a copycat? out of scope; max on-chain loss for this
  package is <$0.10; opportunity/legal risk not monetary.

## 9. Execution package

- Files in `broadcast/`: `README.md` (commands/env/addresses/abort/cross-chain/private route),
  `run.sh` (guarded preflight + dry-run fork test; broadcast double-gated), `submit.sh`
  (broadcast wrapper), `foundry.toml`, `src/EX318Attacker.sol` (Safe warming +
  listItem/buyItem + transfer to owner), `script/EX318Attack.s.sol` (`PRIVATE_KEY` from env,
  `TOKEN_IDS` default 8,10, `vm.startBroadcast`), `test/EX318Fresh.t.sol` (pinned fork proof +
  patched/unapproved controls), `unsigned_txs.json` (unsigned deploy/attack templates).
- **Exact commands:** see `broadcast/README.md`; dry-run:
  `RPC_URL="<BSC RPC>" ./run.sh --dry-run`; broadcast requires `PRIVATE_KEY`,
  `PRIVATE_RPC_URL`, `CONFIRM_BROADCAST=YES_I_UNDERSTAND_EX318`,
  `ACKNOWLEDGE_NO_GO=YES_I_UNDERSTAND_EX318_NO_MARKET`.
- **Preflight checks/abort:** chain id 56; codehashes legacy/patched/NFT; slot2 beneficiary/fee;
  slot3 marketStatus; per-token owner + approval + legacy listItem eth_call succeeds + patched
  reverts; fork test passes; broadcast refuses public RPC. Expected dry-run output is in
  `evidence/broadcast_dryrun.log`.
- **Simulation/fork evidence:** `evidence/fork_test_fresh.log` and
  `evidence/broadcast_dryrun.log`.
- **Private-mempool command:** use bloXroute BSC/BlockRazor/own node as `PRIVATE_RPC_URL`;
  `run.sh` runs `forge script ... --rpc-url "$PRIVATE_RPC_URL" --broadcast`.
- **Rollback/exit plan:** if attack tx reverts, no state change; if deploy lands but attack
  fails, only gas spent and `sweepBNB()` recovers trapped dust; if stolen, NFTs remain in owner
  EOA and must be sold to a real buyer or returned; no on-chain unwind. Do not list into dead
  order book expecting fill.

## 10. Verdict and reasoning

**NO-GO (`no_go`), confidence HIGH.** The bug is live and fork-proven at fresh block 142281351
(two confirmed victims; Safe warming works; patched control reverts), and gas/minimum capital is
dust (~$0.0235 / $0.050 funding), so this is **not** a false positive or state change. The
decisive blocker is **no realizable exit liquidity**: NFPrompt is wound down, NFP trades at
$0.000115 (-99.5% 1y), active asks 0.01–0.06 BNB are stale and unfilled, and there is no
observable bid/buyer for NFPMT tokens. Realizable value = $0; expected net now = $0.00;
maximum realizable = $0.00; the dossier's $4.55 per NFT is a stale-ask mark, not cash. What would
change the verdict: a verified private buyer/order at a real price for token 8/10 (e.g., a
signed order or funded bid) yielding ≥$5 net after gas/bridge; none exists now. Residual caveats:
full approval set not exhaustively enumerated (non-material at $0 exit); opBNB siblings not
re-read this pass; admin can pause legacy at any time.

## 11. Evidence index

- `evidence/live_state_parsed.json` — parsed fresh state at block 142281351: code hashes, storage
  decode (marketStatus/fee/beneficiary/admin), approvals token 8/10, sample listings, gas/prices.
- `evidence/raw_rpc_codes_storage.json` — raw `eth_getCode` for 7 target addresses and raw
  storage slots 0–7 for legacy/patched/paused at pin, plus code hashes.
- `evidence/eth_call_results.json` — raw eth_call results: ownerOf, isApprovedForAll, listings,
  listItem legacy success / patched `Not Token Owner`, Safe `masterCopy`/threshold.
- `evidence/listing_samples.json` — decoded active asks on v2 and patched legacy (tokens 1–10).
- `evidence/nft_storage_reads.json` — raw NFT storage slots 0–15 (supply 3,349,896, admin).
- `evidence/approvals_first20.json` — approval scan of tokens 1–20 at latest block; only 8 and 10 approved.
- `evidence/fork_test_fresh.log` — Foundry fresh-block fork exploit + controls + gas.
- `evidence/broadcast_dryrun.log` — guarded `run.sh --dry-run` preflight + fork test output.
- `evidence/calculations.json` — gas arithmetic, paper ask value vs realizable $0, minimum capital.
- `evidence/bridge_fees_binance.json` — live Binance network fees/minima for ETH/BSC/USDT/BNB.
- `evidence/prices.json` — CoinGecko BNB/ETH/TON prices at check.
- `evidence/nfp_market.json` — NFPrompt market data (price, cap, volume, 1y -99.5%).
- `evidence/web_evidence.md` — NFPrompt wind-down notice, Binance/KuCoin delistings, OKX/Element
  collection status, marketplace caveat.
- `evidence/source_and_bytecode_notes.md` — legacy vs patched source/bytecode reconciliation.
- `evidence/UNVERIFIED.md` — full approval count, legacy BNB balance, v2 spoof retest, opBNB
  siblings, bridge quote, off-chain buyer — each with exact blocker and non-materiality.
- `broadcast/*`, `verdict.json`, `REPORT.md` — package files (all listed in verdict.files).
