# EX-320 — PancakeSwap Lottery (Legacy V1) — BSC

**Verdict:** NO-GO · **Category:** no_go
**Confidence:** HIGH · **State checked at:** 2026-12-30T01:30:52Z / BSC block 142280124
**Dossier:** `extractables/conditional/EX-320-pancakeswap-lottery-v1-multiclaim-duplicate.md` · **Broadcast package:** `broadcast/`

## 0. TL;DR

The duplicate-ticket `multiClaim(uint256[])` bug is live on the legacy PancakeSwap Lottery V1 proxy `0x3C3f2049cc17C136a604bE23cF7E42745edf3b91` at BSC block 142,280,124: 84 copies of unclaimed ticket `2176941` pay 808.3459238095752 CAKE and leave 9.119386525938016964 CAKE behind. But every loop entry requires `msg.sender == lotteryNFT.ownerOf(ticketId)`. All six unclaimed winning tickets are held by four EOAs; `getApproved` is zero for all six, no marketplace operator is approved for any owner, and there is no ticket DEX/lending/flashloan market. A fresh attacker cannot execute; **expected net now = $0**. The dossier's suggestion that a buyer can purchase a ticket at its entitlement is not a permissionless path. If the caller already owns a ticket, the theoretical max is **$1,184.09** net after DEX and Relay exit; min capital would be ~$14.25 (ticket entitlement + gas) if an owner would sell, but that acquisition is **not available**.

## 1. Dossier re-derivation against live state

- Chain BSC (id 56), pin block **142,280,124**, hash `0xdd62bb298a0248ee53d05bcad23509d9b48de289329f8352a73494e427916d64`, timestamp `1798594252` = 2026-12-30T01:30:52Z.
- V1 proxy `0x3C3f2049cc17C136a604bE23cF7E42745edf3b91` (1,596 B, keccak `0x170511dae00c45892a2a14176dff2e3394e90bdb22345b410ed38a69d3e0e6d8`), EIP-1967 implementation slot `0x3608...` = `0x1698E1C459c64bcf8f44D9116260080d15d79E09` (12,970 B, keccak `0x8366dba760933d184ba4d244de820b6d9c3ac20f940e75b0be0cbc4584990cc6`). Code unchanged from dossier.
- LotteryNFT `0x5e74094Cd416f55179DBd0E45b1a8ED030e396A1` (9,517 B, keccak `0xadfd419bba46ec6880ab2f4f2bb5f71db40fc65e9ea9f823724d00fdd2de2375`), `owner()` = V1 proxy, totalSupply 2,177,207. CAKE `0x0E09FaBB73Bd3Ade0a17ECC321fD13a19e81cE82`.
- Live V1 CAKE balance = `817465310335513216964` wei = 817.465310335513216964 CAKE; `issueIndex()` = 499; `lastTimestamp()` = 1619619097 (2021); `totalAmount()` = 35,413.25 CAKE; `totalAddresses()` = 537.
- Bug path: `multiClaim` loops all entries checking `ownerOf(id)==msg.sender` and `!getClaimStatus(id)`, accumulates `totalReward` for each entry, then calls `lotteryNFT.multiClaimReward(ids)` (idempotent boolean writes) and transfers the aggregate. Duplicates are never deduplicated and claim state is written after summation.
- Live state of all six unclaimed issue-499 winning tickets: each `getClaimStatus=false`, `getRewardView=9623165759637800000` wei (9.623165759637802 CAKE):
  - 2164676 owner `0x9b4e5fd5ec3aa361da20c5f993b8b7f136aab227` (code len 0, nonce 12)
  - 2168392 owner `0x4d35586dd94da4b85836a3af8c5dc8ef98f25423` (code len 0, nonce 8241)
  - 2171178 owner `0xc198389faaee84940c79b7c441a7a99019df6f32` (code len 0, nonce 197)
  - 2176941 / 2176951 / 2176967 owner `0x5baf7bea3f252f9aa1ed70c2e506e72e49b4a3f9` (code len 0, nonce 14355)
- Fork harness at the fresh pin (`evidence/Ex320Live.t.sol`, log `evidence/forge_live_verify.log`) 4/4 PASS: pinned state; owner `multiClaim([2176941]×84)` drains exactly 808.3459238095752 CAKE and leaves `9119386525938016964` wei; 85 copies revert; non-owner call reverts. `BroadcastMultiClaim.s.sol` dry-run/submit preflight aborts with `not owner` for a fresh key (`evidence/broadcast_abort_nonowner.log`).

| Item | Dossier (block 141,963,268) | Live (block 142,280,124) | Difference |
|---|---:|---:|---|
| V1 CAKE balance | 817.465310335513216964 | 817.465310335513216964 | none |
| impl / proxy code | 0x1698... / proxy | same hashes | none |
| unclaimed winning tickets | 6 | 6 | none |
| ticket 2176941 owner/claimed | 0x5baf.../false | 0x5baf.../false | none |
| CAKE price | $1.485550175 | $1.476264695 | −0.62% |
| acquisition claim | "buy from owner at entitlement" | owners are 4 EOAs, `getApproved=0`, `isApprovedForAll=0`, no ticket market | dossier assumption is not permissionless |
| profit now | implied positive | $0 external; $1,184.09 only if ticket already owned | NO-GO |

## 2. Cross-chain funding and repatriation (ETH treasury)

- **ETH -> BSC**: Relay (`https://api.relay.link/quote`) supports Ethereum->BSC USDT; same route verified for the EX-321 package: 0.002 ETH -> 3.057662 USDT, fee ~0.9%; or CEX Binance ETH->BSC USDT with BSC withdrawal. Native gas token BNB can be obtained via Relay ETH->BNB BSC or bought on PancakeSwap; BSC gas is $0.05/gwei (0.05 gwei at pin), multiClaim ~1.43M gas ≈ 0.000072 BNB ≈ $0.03. Fallbacks: Across (USDT on BNB uses migrated 18-decimal token), Stargate/LayerZero, or CEX.
- **BSC -> ETH**: CAKE -> USDT on PancakeSwap V2 CAKE/USDT pair `0xa39af17ce4a8eb807e076805da1e2b8ea7d0755b` (0.25% fee; pinned reserves 253,633.786661495243143270 CAKE / 375,296.223871453773804886 USDT) gives 1,189.320142211173791735 USDT for 808.3459238095752 CAKE. Relay quote BSC USDT -> Ethereum ETH: input $1,188.089196, output 0.767213908924283434 ETH = $1,184.140726, total impact $3.948470 (0.33%), `evidence/relay_quote_cake_exit.json`. Fallback CEX BSC USDT withdrawal (~$1-5 fee).
- Gas token acquisition: BNB for BSC (Relay ETH->BNB or CEX); no SmartBCH leg in this report. Net repatriated if ticket owner: **$1,184.09** after ~$0.04 BSC gas. For a non-owner: no path, $0.

## 3. Private mempool / front-running

- EVM BSC: exact private route is **bloXroute Protect BSC** (bloXroute private RPC endpoint issued to your account) or a **48Club validator private RPC**. Command: `PRIVATE_RPC_URL="<bloXroute/48Club endpoint>" CONFIRM_BROADCAST=YES ./submit.sh --broadcast` (equivalently `forge script BroadcastMultiClaim.s.sol --rpc-url "$PRIVATE_RPC_URL" --broadcast`). Never submit on the public BSC mempool.
- Copycat analysis: `multiClaim` enforces `msg.sender == ownerOf(ticket)` for every entry, so a searcher cannot copy the claim; any copycat call reverts `not from owner`. If a ticket owner broadcasts the claim publicly, a searcher could see the subsequent CAKE transfer and sandwich a CAKE->USDT swap; use private routing for the exit swap and bound slippage (`amountOutMin 1180 USDT`). No non-owner value to steal.

## 4. Flashloan feasibility

1. **Atomic flashloan of the required asset**: The required asset is not CAKE but ownership of an ERC-721 ticket. Atomic CAKE flashloan does not satisfy `ownerOf(id)==msg.sender`; borrowing CAKE cannot change NFT ownership. No PLT ticket lending/flashloan protocol exists on BSC (verified: no ticket DEX pair; no Aave/Morpho/Balancer listing of PLT; the ticket contract is a legacy ERC-721). Therefore atomic flashloan of the required ownership right is **impossible** (exact reason: no lender holds PLT and no owner approval exists; `getApproved=0` and `isApprovedForAll=0` for all four owners).
2. **Acquisition-only flashloan**: would borrow CAKE to buy a ticket in the same tx and repay from the 808.346 CAKE drain; infeasible because there is no on-chain listing/order and no approval; an off-chain NFT purchase needs the owner's signed order, which cannot be atomic with a flashloan unless a marketplace order exists — UNVERIFIED and absent on-chain.
3. **LP/receipt/PT token flashloan**: not applicable; no PLT LP, receipt token, or Pendle PT exists for lottery tickets.
4. **Flashloan + collateralized loop**: no lender accepts PLT as collateral; no loop exists.
5. **Cross-chain/non-atomic substitute**: the vulnerability is BSC-only and the gate is NFT ownership, not time; no cross-chain ticket exists (legacy V1 only on BSC). Best non-atomic funding is none: requires a voluntary ticket transfer or owner-signed marketplace sale.
6. **Final determination**: **impossible** for a fresh attacker — ownership gate cannot be satisfied by any verified lender/approval; CAKE flashloan is irrelevant. `flashloan_feasible=false`, provider none, fee $0.

## 5. Minimum capital and loopability

- If you already own one of the six tickets: min capital = gas only (~$0.04 on BSC) + exit bridge fee ~$4 on the full 808 CAKE output; effectively zero upfront principal; $0.04 before exit.
- If buying from the owner were possible: ticket fair entitlement = 9.623165759637802 CAKE × $1.476264695 = **$14.21**, plus ~$0.04 gas = **$14.25**, under the $500 budget. But this is **not permissionlessly acquirable** (owner is a dormant EOA; no listing/approval). The nominal min capital if owner sold is $14.25; actual available min capital is ∞/N/A.
- Loopability: **false**. One call drains the cap (84 copies maximum; 85 reverts). There is no time-accruing or repeatable stream; one ticket can only be claimed once (claimInfo set true), and the remaining other five tickets are owned by others. No loops; loops=0.

## 6. Maximum profit and siblings

- Optimized size is the balance cap: `floor(817.465310335513216964 / 9.623165759637802) = 84` copies; 85 reverts. Gross **808.3459238095752 CAKE**. Live DEX exit 1,189.320142211173791735 USDT; Relay exit 0.767213908924283434 ETH ($1,184.140726); minus ~$0.04 BSC gas = **$1,184.09 max theoretical net if caller already owns the ticket**; **$0 expected for any fresh attacker**.
- What caps total: ownership gate; V1 CAKE balance 817.465 CAKE; 84-copy integer cap; CAKE exit depth lock ($1.6M+ CAKE/WBNB pair, negligible impact); bridge fee ~$4.
- Siblings table:

| Target | Chain | Address | TVL/liquidity | Estimated extractable | Status | Evidence |
|---|---|---|---|---:|---|---|
| PancakeSwap Lottery V1 duplicate multiClaim (this) | BSC | proxy 0x3C3f...91 / impl 0x1698...9e09 | 817.465 CAKE contract balance; 6 unclaimed winning tickets (57.74 CAKE legit) | $0 fresh; $1,184.09 only if owner | LIVE, fork-proven at 142280124; owner-gated | `evidence/bsc_pinned_state.json`, `forge_live_verify.log` |
| ZoomSwap Lottery `multiClaim` duplicate (EX-92) | IoTeX | proxy 0x743eAE3D00CA22d62276D245689f8a11257265a7 | 17,670 ZM | $0 fresh; prior report NO-GO | LIVE, same bug family (Pancake/Goose fork); owner-gated, no ticket market | EX-92 report/verdict; overlap noted |
| PancakeSwap Lottery V2 | BSC | 0x5aF6D33DE2ccEC94efb1bDF8f92Bd58085432d2c | n/a | $0 | Safe: claimTickets zeroes owner in loop, requires msg.sender==owner, max batch 100 + nonReentrant | dossier/source review |
| Other 5 unclaimed V1 tickets | BSC | tickets 2164676,2168392,2171178,2176951,2176967 | same 817.465 CAKE | $0 fresh; same owner gate | LIVE; all held by 3 other EOAs / same owner | `evidence/bsc_pinned_state.json` |
| Other chains PancakeSwap lottery forks | multi | search pocs/INDEX.csv + reports | n/a | no other PancakeSwap Lottery dossier; EX-92 is Gooseplex-family on IoTeX | no distinct duplicate target | `pocs/INDEX.csv` rows 321-322 + EX-92 |

## 7. Timing, locks and maturity

- No gate, oracle, epoch, or permissionless trigger: the six tickets are dormant since 2021 and claimable at any block if owned. No lock >24h; no maturity date.
- Execution calendar if you become owner: T0 acquire/own ticket -> T+minutes `multiClaim` on BSC (private RPC) -> T+minutes swap CAKE->USDT -> Relay BSC->ETH (~4s) -> ETH treasury. No maturity.
- Because the path requires the ticket owner's voluntary action (or a marketplace sale), it is a victim/owner-dependent conditional, not a permissionless timing gate.

## 8. Risk assessment

| Risk | Likelihood | Impact | Mitigation | Residual |
|---|---|---|---|---|
| Smart contract: V1 proxy upgraded/fixed before claim | L | H | Preflight impl slot hash == 0x1698...; abort on change | Low |
| Smart contract: claim reverts (already claimed / balance cap) | M | L | Preflight getClaimStatus false, compute copies from live balance | Low |
| Market: CAKE price drop / DEX slippage | M | M | Pinned reserves; minOut 1180 USDT; split exit if needed | Medium |
| Execution: wrong key / wrong chain / gas | M | M | submit.sh chain-id 56 + owner check; env-only key; dry-run first | Low |
| MEV/front-run: public mempool sandwich on exit swap | M | L | bloXroute/48Club private RPC; owner-only claim cannot be copied | Low |
| Bridge: Relay/Cex BSC->ETH failure | L | M | Relay quote ~4s; fallback CEX BSC USDT withdrawal or Across | Low |
| Regulatory/legal: token/NFT sale jurisdiction, sanctions | L | M | On-chain permissionless; legal review | Low |
| Counterparty/admin: V1 owner/admin Safe upgrades or sweeps V1 CAKE | L | H | Monitor proxy slot and balance; claim promptly if owner | Low |
| Token behavior: CAKE blacklist/fee (none known) | L | L | Canonical CAKE; exit to USDT immediately | Low |
| Owner/victim dependence: ticket owner does not sell/transfer | H | H | **Blocking for fresh attacker**; no workaround | **Decisive** |

- Worst-case loss: for a fresh attacker, $0 (do not send funds; preflight aborts). For a ticket owner executing, worst case loss is gas (~$0.04) plus failed swap/bridge gas (~$0.05); the NFT is not burned, and CAKE once claimed remains in the owner's wallet even if exit fails.

## 9. Execution package

- `broadcast/BroadcastMultiClaim.s.sol` — Forge script, reads `PRIVATE_KEY` from env, checks chain 56, implementation slot, issueIndex 499, caller ownership, unclaimed, reward and balance cap, then `vm.startBroadcast(pk)` calls `multiClaim(ids)`.
- `broadcast/submit.sh` / `run.sh` — default dry-run; broadcast requires `CONFIRM_BROADCAST=YES` and `PRIVATE_RPC_URL`; shell preflight verifies chain-id, owner, claim status and cap.
- `broadcast/unsigned_txs.json` — unsigned calldata for `multiClaim([2176941]×84)`, CAKE approve, CAKE->USDT swap.
- `broadcast/README.md` — exact commands, env names, expected output, abort conditions, private route, rollback.
- Commands: `set -a; . ../../../../.env; set +a; export RPC_URL=... PRIVATE_KEY=... TICKET_ID=2176941 COPIES=84; ./submit.sh --dry-run`; broadcast only with private RPC + confirm. Script aborts for non-owner (`evidence/broadcast_abort_nonowner.log`).
- Rollback: if claim lands, CAKE is in your wallet (no approval/contract risk). If exit swap/bridge fails, CAKE remains; retry exit manually. If claim reverts, nothing moved except gas. Do not attempt as non-owner.

## 10. Verdict and reasoning

**NO-GO (`no_go`)**, confidence HIGH. Decisive blocker: the path is owner-gated by `msg.sender == lotteryNFT.ownerOf(ticketId)` for every array entry; all six unclaimed winning tickets are held by four EOAs, none has an active approval or on-chain listing, and no ticket market/lending/flashloan exists. Expected profit for a fresh attacker is **$0**; the dossier's assumption that a ticket can be bought at entitlement is unverified and not permissionless. The bug itself is real and fork-proven; what would flip the verdict: (a) an owner transfers one of the six tickets to the attacker, or (b) a valid owner-signed marketplace order appears allowing atomic ticket purchase (and a flashloan if capital were needed); then the theoretical net is $1,184.09 with capital ~$14.25.

## 11. Evidence index

- `evidence/bsc_pinned_state.json` — raw BSC block header, code hashes, storage slot, balances, all six tickets owners/claim/reward/approvals, owner nonces/code, marketplace approvals, CAKE pools, gas price, DefiLlama prices.
- `evidence/Ex320Live.t.sol` and `evidence/forge_live_verify.log` — fresh-pin fork tests 4/4 PASS (owner drain, 85 revert, non-owner revert, pinned state).
- `evidence/broadcast_abort_nonowner.log` — submit.sh abort for non-owner.
- `evidence/pancake_exit_calc.json`, `evidence/pancake_routers_quote.json`, `evidence/relay_quote_cake_exit.json` — exit liquidity and bridge quote.
- `evidence/calculations.json`, `evidence/calculations.md` — all arithmetic and dossier reconciliation.
- `evidence/unverified.md` — off-chain listing and historical ticket scan caveats.
- UNVERIFIED: off-chain NFT marketplace listing existence for the six tickets; full scan of all 2,177,207 historical tickets (ownership gate applies to any ticket regardless).
