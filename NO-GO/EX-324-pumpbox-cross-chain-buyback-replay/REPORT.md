# EX-324 — PumpBox — Base/Robinhood Chain

**Verdict:** NO-GO · **Category:** no_go
**Confidence:** MEDIUM · **State checked at:** 2026-12-30T03:24:37Z (Base block 77,053,507 / Robinhood Chain block 149,515,562)
**Dossier:** `extractables/conditional/EX-324-pumpbox-cross-chain-buyback-replay.md` · **Broadcast package:** `broadcast/`

## 0. TL;DR

The deployed PumpBoxCheckout on Base (8453) and Robinhood Chain (4663) still share the same
`oracleSigner` (`0xEa81317c5138E21771e40d7E9fdC3dAe1eAcca55`) and still verify `buyback()`
signatures over an undomained `keccak256(abi.encode(req)).toEthSignedMessageHash()` digest
with per-contract nonce maps. The historical Base signature is still cryptographically valid
(expires 2027-01-02T18:14:43Z) and a fresh fork test at RH block 149,515,562 reproduces the
payout **with mocked NFT ownership**. However, at live state the signed `tokenId=36286` does
not exist on Robinhood Chain (totalSupply 11,204, max tokenId 11,316; `ownerOf(36286)` reverts)
nor on Base (burned), so the historical signature cannot execute. A fresh quote requires the
authenticated PumpBox API (both estimate and sign return 401 without a wallet-signed session),
and live RH sell-side acquisition consists of only 14 active orders priced $100–$8,000 whose
Base counterparts have upper-bound buyback values of $1.791–$18.54 (9/14 Base tokens burned),
i.e. the best live margin is **-$97.48**. **Expected net now: $0. Max realizable now: $0.**
Live buyback reserves are 2,223.155052 USDC (Base) + 2,575.040002 **USDG** (RH, not USDC) =
4,798.195054 total; the dossier's 5,822.815054 USDC and USDC-on-RH labels are stale/wrong.

## 1. Dossier re-derivation against live state

**Protocol / contracts / chain**

| Chain | Contract | Address | Live state at pin |
|---|---|---|---|
| Base 8453 | Checkout proxy (ERC1967) | `0x64FEeB41A17Dd29b9BAF6d45Ca2d359aE55d8C68` | impl slot `0xdc52eef607ceee56c300047052784b6f5fcbaa52`; paused=false; `nextRequestId=36297`; 20,108-byte impl |
| Base 8453 | PumpBoxNFT proxy | `0x7243922475050cb4Db84b0157d101D41eDd85E62` | totalSupply 943; tokenId range first=1, last=36,343; ownerOf(36286) reverts |
| Base 8453 | USDC | `0x833589fCD6eDb6E08f4C7C32D4f71b54bdA02913` | symbol USDC, decimals 6; Checkout balance 4,355.315052 USDC |
| Robinhood 4663 | Checkout proxy | `0x641c14BB5DeBE0a5e22546f48292c388e42459db` | impl slot `0xe586c74bb2fc800ded48d875509e15c80582c62b`; paused=false; `nextRequestId=1720`; 20,108-byte impl |
| Robinhood 4663 | PumpBoxNFT proxy | `0x43fC8ac2D05a116dcAD5D57Be98F8E06b3d7f882` | totalSupply 11,204; first tokenId 91, last 11,316; ownerOf(36286) reverts |
| Robinhood 4663 | Payment token | `0x5fc5360D0400a0Fd4f2af552ADD042D716F1d168` | symbol **USDG** ("Global Dollar"), decimals 6; Checkout balance 3,071.430002 USDG |

Pinned raw block hashes: Base `0xf46f263ff96e9f36586293e7641fc6d7ac0c0b8cdd58055a38cf4a2eb587b0ae`
(ts 1798601077 = 2026-12-30T03:24:37Z); RH `0x976caa1030739a5594c439aba33f6fb10edf09632fe883b91fdf74eaf20ebbe2`
(same ts). Gas prices at pin: Base 0.006 gwei, RH 0.020008 gwei. Full raw reads:
`evidence/live_state_raw.json`.

**Bug path in verified deployed source**

Etherscan V2 verified source for both implementations is identical
`PumpBoxCheckout` solc 0.8.28 (`evidence/etherscan_source_base.json`,
`etherscan_source_rh.json`, `PumpBoxCheckout_impl_source.sol`). Deployed bytecode is 20,108
bytes on both chains; the two bytecodes differ in only 40 bytes (two 20-byte embedded
addresses, consistent with the chain-specific payment token), and `keccak256` is
`0x4c7a8e83...` (Base) vs `0x51f39cea...` (RH). The audited function at
`PumpBoxCheckout_impl_source.sol:472-499` is live:

```solidity
if (req.authorizedSeller != msg.sender) revert NotAuthorized();
if (block.timestamp > req.expirationTimestamp) revert BuybackExpired();
if (buybackUsedNonces[req.nonce]) revert BuybackNonceUsed();
if (buybackFundBalance < req.buybackPrice) revert BuybackFundInsufficient();
if (IERC721(address(nft)).ownerOf(req.tokenId) != msg.sender) revert BuybackNotTokenOwner();
bytes32 msgHash = keccak256(abi.encode(req)).toEthSignedMessageHash();
if (msgHash.recover(signature) != oracleSigner) revert InvalidSignature();
buybackUsedNonces[req.nonce] = true;
buybackFundBalance -= req.buybackPrice;
nft.burnToken(req.tokenId);
usdc.safeTransfer(msg.sender, req.buybackPrice);
```

No `chainId`, `address(this)`, EIP-712 domain, or item/series check exists. Live
`oracleSigner()` is identical on both chains. The historical Base tx
`0x80f7e18ba747fe11f08084bf28f19ffea380b13fce6622c6e3d608d78b795ec0` (status 0x1, block
75,592,544, gasUsed 134,480) carries the exact request/signature verified by ecrecover against
both live `oracleSigner()` values and against digest
`keccak256(abi.encode(req)).toEthSignedMessageHash()`; historical nonce is consumed on Base
(true) and unused on RH (false).

**Fresh fork proof**

`broadcast/test/ReplayFreshFork.t.sol` at RH block 149,515,562: **4/4 PASS**
(`evidence/fork_replay_fresh.log`):
1. `test_oracleSignatureIsValidAndSameSignerOnBothChains` PASS — ecrecover == live RH signer,
   not expired at pin, nonce unused, fund >= 1.58.
2. `test_historicalReplayRevertsBecauseTokenNotMintedOnRH` PASS — real state reverts at
   `ownerOf(36286)` (ERC721NonexistentToken selector `0x7e273289`, id 36286).
3. `test_historicalReplayRevertsWhenSellerDoesNotOwnToken` PASS — wrong-owner gate holds.
4. `test_historicalReplayWithModeledOwnershipPaysAndConsumesNonce` PASS — with only
   `ownerOf/burnToken` mocked, real checkout code pays +1.58 USDG, decrements fund and
   consumes nonce. This proves the on-chain bug but also proves the missing precondition is
   real.

**Dossier difference table**

| Dossier claim (pin 76315446 / 148292661) | Live observation (pin 77053507 / 149515562) | Difference |
|---|---|---|
| Base buybackFundBalance 2,734.675052 USDC | 2,223.155052 USDC | -511.520000 USDC consumed/withdrawn |
| RH buybackFundBalance 3,088.140002 "USDC" | 2,575.040002 **USDG** | -513.100000 units; token symbol is USDG, not USDC |
| Base Checkout token balance 4,856.845052 | 4,355.315052 USDC | -501.530000; escrow 2,132.160000 |
| RH Checkout token balance 3,584.530002 | 3,071.430002 USDG | -513.100000; escrow 496.390000 |
| Combined buyback reserves 5,822.815054 USDC | 4,798.195054 (USDC+USDG) | Dossier overstates by 1,024.620000 and conflates USDG with USDC |
| Base nextRequestId 36,288 | 36,297 | +9 |
| RH nextRequestId 670 | 1,720 | +1,050 |
| Base NFT totalSupply 926 | 943 | +17 |
| RH NFT totalSupply 969; "max tokenId ~1071" | 11,204; first 91, last 11,316 | +10,235 supply; tokenId 36286 still absent |
| "158 overlapping tokenIds exist" | Not re-enumerated (11,204 IDs); live active RH listings checked instead | 158 is a stale pin count, not a live executable set |
| Historical signature valid at RH block 148292661 | Valid signature/signer/expiry at RH 149,515,562; tokenId 36286 absent on both chains | On-chain digest still replayable only with token 36286; unusable live |
| "Normal user quote" trigger assumed reachable | `/api/box/buyback/estimate` and `/api/box/buyback/sign` both 401 unauth; require wallet-signed Bearer auth | Quote backend unverified without signing |
| "Per replay profit = price − acquisition cost" up to 5,822.82 drain | Best live RH listing margin -$97.48 upper bound; existing Base counterpart margin ≤ -$298.21 | No positive live permissionless pair |

## 2. Cross-chain funding and repatriation (ETH treasury)

- **ETH → Base:** canonical Base bridge/portal (deposit ~3 min per Base docs) or Relay/Across
  (seconds); gas token ETH; Base USDC is Circle USDC. Fallback: CEX/Base bridge.
- **ETH → Robinhood Chain:** canonical Arbitrum Nitro bridge via L1 Delayed Inbox
  `0x1A07cc4BD17E0118BdB54D70990D2158AbAD7a2D` / Bridge `0xDf8755334ce7A73cCF6b581C02eA649AE3E864b3`
  (deposit ~10 min, moves ETH/ERC-20s, retryable ticket). Documented fast routes: Relay,
  Across, Stargate/LayerZero OFT, Chainlink CCIP/Transporter, LiFi/0x (seconds–minutes,
  third-party validator risk). Gas token is ETH.
- **Robinhood Chain → ETH:** canonical Arbitrum withdrawal is ~7-day challenge period then an
  L1 Outbox claim (`0xf0ce991ea4A0d2400A4AB49b20ae333f6Dce3DE9`), with L1 gas. Fast exit via
  Relay/Across/Stargate/LiFi if they support USDG; exact USDG liquidity/quote is **UNVERIFIED**.
  Fallback: swap USDG on RH to a canonical bridged asset supported by a fast bridge, or use
  canonical bridge (7-day lock). Payment token on RH is USDG (Global Dollar), not USDC; a
  USDG depeg/issuer gate is an extra risk.
- **Net repatriated:** for the only live acquisition path, paying $100 for RH token 1186 yields
  at most ~$2.52 quote and fixed bridge/relay fees ≥ ~$0.10–$2, so net is deeply negative;
  canonical withdrawal also locks for 7 days. No positive net repatriation path exists.

## 3. Private mempool / front-running

- **Robinhood Chain:** no public mempool. Robinhood Chain is an Arbitrum Nitro rollup with a
  single centralized sequencer; transactions are ordered on arrival/priority and the
  sequencer feed is the earliest public view (after ordering). Submit directly to the
  sequencer RPC (`https://rpc.mainnet.chain.robinhood.com`) or a colocated RPC. There is no
  Flashbots/MEV-Booster relay on RH. The call is one atomic tx gated by `msg.sender` and
  `authorizedSeller`, so a copycat cannot reuse the signature from another address.
- **Base:** Base docs state there is no public peer-to-peer mempool; nodes do not gossip
  pending transactions and forward to the sequencer, which orders by priority fee. Flashbots
  Protect/MEV Blocker do not publish Base support; do not assume a private relay. Atomicity
  plus seller-bound signature limits theft; a copycat could only race with its own quote/token.
- **Copycat analysis:** the signature binds `authorizedSeller`; only that wallet can execute.
  A searcher seeing a fresh quote cannot redirect payout. If the attacker/public exposes an
  acquisition tx for the paired NFT, a faster buyer could front-run the NFT purchase; direct
  sequencer submission and atomic buy+redeem (if marketplace/buyback combined) mitigate.
  Worst-case ordering loss is gas + failed acquisition, not signature theft.

## 4. Flashloan feasibility

Hypotheses tested with exact live numbers:

1. **Atomic flashloan of required asset (USDG/USDC):** not needed. `buyback()` requires no
   upfront stablecoin principal; it pays `req.buybackPrice` out after burning the NFT. The
   only capital requirement is the paired RH NFT + gas. No flashloan fee is incurred ($0).
2. **Acquisition-only flashloan:** borrowing USDG to buy the RH NFT could be repaid from the
   payout, but only if a positive-margin pair existed. Live best RH listing is $100 for token
   1186 whose Base buyback upper bound is $2.52 → shortfall -$97.48 before flashloan fee; no
   flashloan fixes negative margin.
3. **LP/receipt/PT token flashloan:** not applicable — there is no LP/receipt token; the
   required token is an ERC-721. No NFT flashloan/lending market was found on RH; even if one
   existed it could not fix negative margin.
4. **Flashloan + collateralized loop:** no lending loop; `buyback()` burns the NFT and pays
   cash. No Aave/Balancer/Morpho dependency; RH has no verified lending venue relevant here.
5. **Cross-chain / non-atomic variant:** the only way to obtain a fresh quote is the off-chain
   authenticated API (401 unauthenticated; wallet-signed auth required). The paired NFT must
   be acquired on RH across blocks/bridge; a flashloan cannot span blocks or chains. Non-atomic
   funding route is bridge ETH/USDG to RH (canonical ~10 min or Relay/Across) and buy a listed
   pair — which is negative-margin. Historical signature needs tokenId 36286 absent on RH.
6. **Final determination:** **flashloan_not_needed / not helpful** (`flashloan_feasible=false`,
   provider `none`, fee `$0`). Capital is not dust (~$100 for cheapest RH listing), but no
   positive-margin pair exists; flashloan availability is irrelevant to the blocker.

## 5. Minimum capital and loopability

- **Minimum capital:** on-chain minimum for the only live acquisition route is the cheapest
  RH active order $100.00 + RH/Base gas <$0.01 + bridge funding ~$0.10–$0.50 (estimate;
  live bridge quote UNVERIFIED) = set **$100.10** (well under $500, but negative EV). The
  theoretical historical-signature path needs RH token 36286 (non-existent, not acquirable);
  fresh quote path requires wallet auth + a paired token; Base acquisition adds cost/pp.
- **Under $500?** Yes, the cheapest live order fits, but expected profit is negative
  (-$97.48 upper bound). No positive capital size exists: all 14 RH listings are negative.
- **Loopability:** not loopable in any profitable sense. Each replay needs a distinct signed
  request (distinct nonce/tokenId) and burns a distinct RH NFT. There is no repeatable stream
  without acquiring more paired RH tokens; live supply for sale is 14 overpriced listings and
  sequential mints do not align with an owned Base token under the normal owned-token quote
  flow. `loopable=false`, loops 0, no maturity.

## 6. Maximum profit and siblings

- **Live optimized extraction:** $0 realizable. Across all 14 live RH active orders, best
  upper-bound gross margin = **-$97.48** (ordering: 1186 $100 cost vs $2.52 max Base quote).
  For pairs whose Base NFT still exists, best margin = -$298.209 (368 $300 cost vs $1.791
  Daily Normal quote). For the 6 Base active orders (cheapest $2), none has an RH counterpart
  (`ownerOf` on RH reverts for all six tokenIds 3323/3804/4156/4157/4468/2407), and none is
  listed on RH.
- **Theoretical ceiling:** sum of live buyback reserves is 4,798.195054 (Base 2,223.155052
  USDC + RH 2,575.040002 USDG). This is not extractable permissionlessly at live state; the
  dossier's $5,822.82 figure is stale and mislabels USDG as USDC. Actually only Base 2,223.16
  USDC + RH 2,575.04 USDG are buyback-payable; pending escrow (2,132.16 Base + 496.39 RH =
  2,628.55) is not payable through `buyback` (bounded by `buybackFundBalance`).
- **Sibling table**

| Target | Chain | Address | TVL/liquidity | Est. extractable | Status | Evidence |
|---|---|---|---|---|---|---|
| PumpBoxCheckout v2 (historical sig) | RH 4663 | `0x641c14BB...59db` | buyback 2,575.040002 USDG | $0 (token 36286 absent) | live bug, no paired token | `live_state_raw.json`, `fork_replay_fresh.log` |
| PumpBoxCheckout v2 | Base 8453 | `0x64FEeB41...8C68` | buyback 2,223.155052 USDC | $0 (nonce used on Base; fresh quote needed) | live bug, same signer | `live_state_raw.json` |
| PumpBoxNFT / Marketplace RH | RH 4663 | `0x43fC...`, `0x4F7a...` | 11,204 supply; 14 active orders $100–$8,000 | $0 (all margins -$97.48 or worse) | illiquid / negative | `api_probe_raw.json`, `rh_listing_pairing_analysis.json` |
| Base legacy v1 family | Base 8453 | `0x5561.../0xCF62.../0xdB2F...` | 0 balances/supply per dossier | $0 | dormant, not re-exploited | dossier address map |
| Other PumpBox chains/factories | — | none found | — | $0 | no additional deployment | address map, GitHub/frontend |

- **Duplicate/overlap check:** `EX-324` is the only PumpBox entry in all 416 `pocs/INDEX.csv`
  dossiers; no prior EX-01..EX-323 report targets PumpBox or these addresses. Bug class
  (undomained signature) overlaps with EX-102 Fixes FRC20 signature replay, but target and
  chain are distinct — no duplicate GO. This dossier itself is unique.

## 7. Timing, locks and maturity

- **Historical signature expiry:** 1798913683 = 2027-01-02T18:14:43Z; at base pin 1798601077
  (2026-12-30T03:24:37Z) it has 313,806 s ≈ 3.63 days left. Expiry is irrelevant while token
  36286 is absent.
- **Gate:** requires (a) an oracle-signed `BuybackRequest` from the authenticated PumpBox
  backend for a tokenId the attacker can obtain on RH, and (b) ownership of that exact
  tokenId on the target chain. Neither can be manufactured permissionlessly from the current
  live state: quote API requires wallet-signed auth (401 without), and RH paired-token
  acquisition is limited to 14 overpriced listings / sequential mints (IDs 11,317+ cannot
  retroactively own matching Base IDs under the normal owned-token quote path).
- **Locks:** no attacker funds locked by the contract itself. Any canonical RH→ETH withdrawal
  would lock for ~7 days; fast bridge avoids lock with third-party risk. No maturity date
  because no positive path (`maturity_days=0`).
- **Calendar:** T0 = 2026-12-30T03:24:37Z live check → no viable gate/manufacture → no
  execution. If a fresh quote + paired RH token were somehow obtained before 2027-01-02,
  execution would be same-block atomic; but no such token exists live.

## 8. Risk assessment

| Risk | Likelihood | Impact | Mitigation | Residual |
|---|---|---|---|---|
| Smart contract: UUPS upgrade/pause/admin withdraw of buyback fund | M | H | Verify `paused=false`/impl slot/code hash before each tx; admin is 2-of-2 Safe on Base/RH | M |
| Market: RH NFT acquisition illiquidity; $100+ listings vs ≤$18.54 Base buyback | H | H | Checked all 14 live RH orders and Base owners/metadata; no positive pair exists | H |
| Execution: RPC/nonce/ordering failure, token absent | M | M | Forked preflight + on-chain abort checks; fork test 4/4 | L |
| MEV/front-running: copycat racing paired-NFT purchase; signature stealing | L | M | Signature bound to `authorizedSeller`; atomic call; direct sequencer RPC; no public mempool | L |
| Bridge: RH canonical 7-day withdrawal / fast-bridge counterparty failure; USDG not USDC | M | M | Use canonical bridge for large value; test small transfer; verify USDG issuer/route | M |
| Regulatory/legal: RH/US jurisdictions, USDG issuer/stablecoin treatment, NFT/game rules | L | M | Legal review; avoid restricted jurisdictions; small size | M |
| Counterparty: oracle signer EOA can rotate/refuse quotes; admin Safe can pause/withdraw | M | H | Live signer/slot checks; no bypass if oracle stops signing; execute quickly | M |
| Token behavior: USDG depeg/blacklist/bridge liquidity; NFT burn/mint roles | M | M | Swap/redeem quickly; canonical bridge; verified 6 decimals and symbol | M |

- **Worst-case loss:** if attempting the cheapest live listing, pay $100.00 for RH token 1186
  and receive at most $2.52 quote → loss ≥ $97.48 plus gas/bridge (~$98–$102). A failed
  transaction with no token only loses gas (<$0.01 on Base/RH at current 0.006–0.020 gwei).
  No principal is locked by the contract; bridge worst case is a stuck 7-day canonical
  withdrawal or fast-bridge counterparty loss (bounded by bridged amount).

## 9. Execution package

- `broadcast/README.md` — commands, addresses, abort conditions, private-mempool route,
  cross-chain funding, rollback/exit.
- `broadcast/foundry.toml` — solc 0.8.28, cancun.
- `broadcast/test/ReplayFreshFork.t.sol` — 4 fresh-pin tests (signer/expiry; real-state
  revert due absent token; wrong-owner revert; modeled-ownership payout/nonce).
- `broadcast/script/Replay.s.sol` — guarded replay script; defaults to historical request;
  reads `SELLER`, optional `REQ_TOKEN_ID/REQ_PRICE/REQ_EXP/REQ_NONCE/REQ_SIGNATURE`;
  reads `PRIVATE_KEY` only when `CONFIRM_BROADCAST=YES`; aborts on chainId/seller/expiry/
  nonce/fund/owner mismatch. Default dry-run logs `PREFLIGHT_FAILED` and sends nothing.
- `broadcast/tx_historical_replay_rh_unsigned.json` — unsigned calldata tx (selector
  `0xe1ffe2b3`; matches `recon/buyback_tx_input.txt`) for auditability; will revert because
  tokenId 36286 is absent.
- `broadcast/run.sh` / `broadcast/submit.sh` — dry-run and guarded broadcast wrappers.

Exact dry-run command (env names only; no keys needed):

```bash
cd execution-campaign/reports/EX-324-pumpbox-cross-chain-buyback-replay/broadcast
export RH_RPC_URL="https://rpc.mainnet.chain.robinhood.com"
export FORK_BLOCK=149515562
./run.sh
```

Expected: 4/4 tests PASS; script logs `PREFLIGHT_FAILED: aborting without sending buyback()`
with `tokenOwned false`, `owner 0x0`, fund 2575040002, nonce used false, expired false.
Broadcast requires `CONFIRM_BROADCAST=YES`, `SELLER`, `PRIVATE_KEY`, `RH_RPC_URL` in env;
`submit.sh` never echoes keys. Explorer links and rollback plan are in `broadcast/README.md`.
Evidence path: `evidence/fork_replay_fresh.log`, `evidence/dry_run_script.log`.

## 10. Verdict and reasoning

**NO-GO.** Decisive verified blockers:

1. The only concrete signature (historical Base tx) is bound to tokenId **36286**, which is
   not minted on Robinhood Chain (`ownerOf` reverts; totalSupply 11,204 / max tokenId 11,316)
   and burned on Base. Fork test on real state reverts; payout works only with a mock.
2. Fresh quote path is not reproducible: both PumpBox buyback endpoints return **401
   "missing authorization header"**; they require a wallet-signed session. The backend's
   ownership-check policy for `sign` is **UNVERIFIED** (we did not sign).
3. No profitable permissionless paired-token acquisition exists live: 14 RH active orders at
   $100–$8,000 vs Base buyback upper bound $1.791–$18.54 (9/14 Base tokens burned); best live
   margin **-$97.48**. Base's 6 cheap listings have no RH counterparts (ownerOf reverts).
4. Live reserves corrected to 2,223.155052 USDC (Base) + 2,575.040002 USDG (RH) = 4,798.195054,
   not 5,822.815054 USDC; the payment token on RH is USDG, not USDC.

What would flip the verdict: a fresh authenticated oracle quote for a tokenId whose paired RH
NFT can be acquired below the quote (including backend acceptance of an unowned Base tokenId
paired with a predictable next-mint RH tokenId), with net after acquisition/gas/bridge ≥ $5.
No such live permissionless target was found. Residual caveat: the off-chain quote API and
USDG bridge route are UNVERIFIED because testing requires wallet signing and live bridge quote.

## 11. Evidence index

- `evidence/live_state_raw.json` — raw eth_call/eth_getCode/eth_getStorageAt at Base block
  77,053,507 and RH block 149,515,562 with block headers/timestamps, balances, signer, paused,
  nextRequestId, nonces, ownerOf(36286), totalSupply, token symbols/decimals.
- `evidence/etherscan_source_base.json`, `etherscan_source_rh.json` — Etherscan V2 verified
  source/ABI; `evidence/PumpBoxCheckout_impl_source.sol` — decompiled exact source of
  `buyback()`; `evidence/codehash_and_calldata_check.json` — code lengths, 40-byte impl diff,
  selector/calldata match.
- `evidence/historical_tx_base.json` — historical Base tx/receipt (status 1, gasUsed 134,480).
- `evidence/fork_replay_fresh.log` — 4/4 forge tests at RH 149,515,562.
- `evidence/dry_run_script.log` — guarded script dry-run preflight failure.
- `evidence/api_probe_raw.json` — `/api/chains`, 401 estimate/sign, 14 RH + 6 Base active
  orders, series tiers, captured 2026-12-30.
- `evidence/rh_listing_pairing_analysis.json` — per-RH-listing Base existence/metadata/
  upper-bound buyback and margin; Base-listing RH counterpart checks.
- **UNVERIFIED:** PumpBox authenticated `/api/box/buyback/sign` exact quote output and
  ownership validation; USDG fast-bridge route/quote; live bridge USDG→ETH fee; overlap count
  of all paired tokenIds not re-enumerated (not needed because live active acquisition was
  exhaustively checked).
