# EX-138 — Punk.Coffee — BNB Smart Chain (BSC)

**Verdict:** NO-GO · **Category:** no_go
**Confidence:** HIGH · **State checked at:** 2026-12-24T20:51:47Z / block 141283748 (fork proof at block 141283298)
**Dossier:** `extractables/conditional/EX-138-punk.coffee-staleclaim.md` · **Broadcast package:** `broadcast/`

## 0. TL;DR

- The duplicate-payout bug is **real and live** on BSC at fresh pin **141283748** (fork
  proof at **141283298**): market #41 `0xbF47883c111f42E5709651aFA1c027503Ec0B237` uses
  current implementation `0x5164352870eAb3076e92afCcce7F3526a2a14A5e` (beacon
  `0x0d5D...a157`); pre-upgrade holder `0x8eA73656A890F600d1116028B29CfA9ba2AC169f` (EOA,
  no code) already claimed under legacy impl `0xc33C...` but still holds **5e18 winning
  shares**; market holds **18.247816901408450705 USDT** and a second claim pays
  **5.575880281690140845 USDT**.
- **Permissionless expected net now = $0.** The only party that can move/claim those shares
  is the stale holder: attacker `safeTransferFrom(STALE,...)` reverts, `claimWinnings` with no
  shares reverts, `claimWinningsFor` is ACLManager-gated (`Caller is not a router`), and the
  holder's `hasUserClaimed=true` does **not** prevent the holder from reclaiming directly
  (fork-proven) — but that still requires the holder's signature. No attacker path exists.
- **Conditional maximum** from this one market is **5.57588 USDT gross** if the holder
  cooperates/transfers shares (or claims and pays attacker). Even then a single-market
  payout is just above $5 before any holder compensation, gas, BSC bridge/CEX fees, and
  cannot be executed by us; `expected_profit_now_usd=0`, `max_profit_usd=5.58` conditional.
- **Dossier nuance corrected:** dossier said a fresh address was required because
  `hasUserClaimed` is keyed by address. Live fork shows current `claimWinnings()` does not
  enforce `hasUserClaimed`; the stale holder can call `claimWinnings()` directly (and a fresh
  address route also works). Both remain holder-signature gated; no permissionless path.
- Decisive blocker: **stale holder 0x8eA7... is the only actor who can trigger the duplicate
  payout; it is an EOA with no public code/approval that lets an attacker move its shares.**

## 1. Dossier re-derivation against live state

- **Chain/market:** BSC chain id 56. Market proxy `0xbF47883c111f42E5709651aFA1c027503Ec0B237`,
  runtime 332 bytes (keccak `0x5ea3c07f...c04cc8ce2`), beacon
  `0x0d5D1685c82E933fF0cB50454B2E10b32e40a157` (`implementation()` at archive block 71685204 =
  legacy `0xc33CF3279620564a01dEFE195E27916707C67216`; at 141000539 and fresh pins =
  current `0x5164352870eAb3076e92afCcce7F3526a2a14A5e`, runtime 23873 B keccak
  `0xb5c73920...be5f0e92a9`; upgrade block 71685205). Raw reads in
  `evidence/live_state.json` and `evidence/archive_pin_reads.json`.
- **Bug path in deployed code:** decompiled current impl (`evidence/decompiled_summary.md`)
  has `claimWinnings()=0xb401faf1` resolving `winningOutcome=1`, checking resolved/not
  aborted/not disputed/public notice, requiring winning-share balance > 0, burning
  `msg.sender`'s shares, and transferring `winningPool * balance / totalSharesByOutcome`
  USDT. Legacy impl did not burn shares; it set `hasUserClaimed` and paid, leaving shares.
  Current impl does not check `hasUserClaimed`; therefore either the same holder calls again
  or transfers shares to a fresh address which claims again. `claimWinningsFor(address)` is
  gated by ACLManager `0xb1a04194d627116203041f05cb599f9902601f4e`.
- **Live state at pin 141283748:** `getMarketInfo` = question "Will BNB/USDT on BINANCE <
  $784.3441?" endTime 1761840025, resolved=true, aborted=false, winning outcome 1;
  `winningPool=39,588,750,000,000,000,000` wei (39.58875 USDT); `totalSharesByOutcome(1)=
  35,500,000,000,000,000,000`; `creatorFeeAmount=405,000,000,000,000,000`; market USDT
  balance **18,247,816,901,408,450,705** wei; `hasUserClaimed(STALE)=true`;
  `balanceOf(STALE,1)=5,000,000,000,000,000,000`; `STALE` runtime code 0 bytes (EOA),
  nonce 380, BNB 0.0001843757; `getClaimableWinnings(STALE)=5,575,880,281,690,140,845`
  (and same for legitimate holder `0x5000...`); `STALE` already holds 0.414081974 USDT
  from the legacy claim.
- **Fork proof (`evidence/fork_test.log`, `evidence/PunkFork.t.sol`):**
  - `test_stale_claim_reproduces` PASS: prank STALE transfers 5e18 to fresh; fresh claims
    **5,575,880,281,690,140,845 USDT**; market balance drops from `18,247,816,901,408,450,705`
    to `12,671,936,619,718,309,860`; shares burned; second claim reverts.
  - `test_stale_direct_claim_succeeds_without_transfer` PASS: STALE directly claims another
    **5,575,880,281,690,140,845 USDT**, shares burn to 0.
  - Negative controls PASS: attacker `safeTransferFrom(STALE->attacker,5e18)` reverts;
    attacker `claimWinnings()` with no shares reverts; attacker `claimWinningsFor(STALE)`
    reverts. So no permissionless path.
- **Difference table:**

| Dossier claim | Live observation @141283748 / fork @141283298 | Difference / impact |
|---|---|---|
| Beacon impl at 71685204 = `0xc33C...`; current `0x5164...` | Verified via archive: impl at 71685204 = `0xc33C...`; at 141000539 and fresh = `0x5164...` | Correct |
| STALE already claimed legacy, still holds 5e18 shares | `hasUserClaimed(STALE)=true`, `balanceOf(STALE,1)=5e18`, code empty | Correct |
| Market USDT balance 18.247816901408450705; payout 5.575880281690140845 | Exact same live and fork | Correct |
| Fresh address required because hasUserClaimed keyed by address | Current `claimWinnings()` does not enforce hasUserClaimed; STALE can also reclaim directly (fork-proven); fresh route also works | Nuance corrected: both routes require stale holder signature; no permissionless path |
| Market #845 aborted has 2000 USDT balance / same refund bug analog | Code absent at upgrade block 71685205 (`0x`), present at 80,000,000 (332-byte BeaconProxy) | Market #845 was deployed post-upgrade under new impl; **not** a pre-upgrade stale market |
| Dossier verdict EXTRACTABLE conditional | Permissionless max $0; holder-only conditional gross 5.57588 USDT | NO-GO blocker beyond economics: requires holder action; single-market gross barely >$5 and cannot be accessed by attacker |

## 2. Cross-chain funding and repatriation (ETH treasury)

- **ETH → BSC:** there is no canonical Arbitrum-style rollup bridge for BSC. Primary route:
  CEX Binance — deposit ETH/ERC20 on Ethereum, withdraw BNB BEP20 or USDT BEP20 to BSC;
  KYC required, off-chain fee/time/minimum **UNVERIFIED**. Fallback: Stargate/LayerZero,
  Orbiter/Relay; live quote APIs in session failed (Relay `POST /quote` HTTP 429 without API
  key; Across `/api/suggested-fees` HTTP 404) → exact bridge quote **UNVERIFIED**.
- **Gas token acquisition:** BNB is gas on BSC; obtain via CEX/withdraw or swap USDT→WBNB on
  PancakeSwap V2 pair `0x16b9a82891338f9bA80E2d6970FDDa79D1eb0dAE` (router
  `0x10ED43C718714eb63d5aA57B78B54704E256024E`); live reserves at pin
  `6,203,709.08 USDT` / `13,543.67 WBNB` (implied BNB $458.14 vs Chainlink $457.632).
- **BSC → ETH:** sell USDT→BNB on PancakeSwap V2 (or transfer USDT BEP20 to Binance) and
  withdraw ETH/USDT ERC20 on Ethereum; fees/minimum **UNVERIFIED** (CEX/off-chain). Fallback
  Stargate/LayerZero/Relay quote UNVERIFIED. At $5.58 payout, bridge/CEX fees and holder
  coordination reduce economics below $5; single-market gross is not enough to scale.
- **Net repatriated value:** BSC gas at pin `50,000,000 wei` (0.05 gwei), ~300k gas =
  `0.000015 BNB` = `$0.00686`; conditional 5.57588028 USDT gross minus gas = 5.5690158 USDT
  on BSC before any holder payment/bridge/CEX fee (below $5 after any realistic cross-chain
  or holder payment). Permissionless net = **$0**.

## 3. Private mempool / front-running

- **BSC has no Flashbots-style private mempool**; transactions propagate to public validators
  / RPC nodes. Exact submission: `RPC_URL=https://bsc-dataseed.binance.org` via `broadcast/run.sh`;
  mitigation: back-to-back holder transfer and fresh claim in same block window, direct/own
  node or private RPC if available, exact gas, low value reduces copycat incentive. No private
  relay endpoint is claimed (UNVERIFIED if any exists).
- **Copycat analysis:** the stale state is publicly readable, but a copycat cannot claim
  without controlling the share owner/signing a transfer from STALE. If the holder sends
  shares to an attacker-chosen fresh address, only that fresh address can claim; a copycat
  cannot steal the shares mid-transfer without a competing transaction from STALE (holder
  only). For direct holder reclaim, only STALE can call. The main social risk is holder
  double-dealing; our package cannot force holder action.

## 4. Flashloan feasibility

1. **Atomic flashloan of required asset: IMPOSSIBLE / not applicable.** The required
   "asset" to trigger the duplicate payout is the ERC1155 outcome-share position
   (`balanceOf(STALE,1)=5e18`) held by EOA `0x8eA7...`; it is not an ERC20 and cannot be
   flash-borrowed from Aave/Balancer/Uniswap/Pancake. No ERC3156 lender or ERC1155 flash
   source exists for these shares; there is no market/pool holding stale shares to borrow.
   An attacker with zero shares cannot call `claimWinnings` (fork negative control PASS).
2. **Acquisition-only flashloan:** borrowing USDT/BNB to buy shares cannot work: no observed
   on-chain AMM/order book with open sell orders for market outcome ERC1155 shares, and any
   purchase from the stale holder still requires the holder to sign a transfer/sell order.
   Flash-borrowing USDT only supplies collateral, not transfer authority over STALE's shares.
3. **LP/receipt/PT token flashloan:** not applicable — there is no LP/receipt/PT token for
   this resolved prediction-market ERC1155 outcome; token is non-fungible market position
   with total shares 35.5e18 and no AMM.
4. **Flashloan + collateralized loop:** impossible for the same reason: no collateralized
   market accepts these outcome shares after resolution and no loop exists; position is a
   one-time 5e18 claim right, and purchase requires third-party holder action.
5. **Cross-chain / non-atomic variant:** non-atomic acquisition would require off-chain
   coordination/payment to holder `0x8eA7...` (EOA), not permissionless and not broadcastable
   by us; exact holder identity/private key unavailable. Best non-atomic funding is simply
   paying the holder if they cooperate (UNVERIFIED willingness); still only 5.57588 USDT gross.
- **Final determination:** `flashloan_feasible=false`; `flashloan_provider="none (stale
  ERC1155 shares held by EOA 0x8eA7; no ERC20 flashloan can move them)"`; `flashloan_fee_usd=0`.
  No flashloan is needed for BSC gas (~$0.01), and no flashloan can solve the access blocker.

## 5. Minimum capital and loopability

- **Minimum capital:** no principal is required if the stale holder donates/cooperates;
  BSC gas for two txs (~300k gas at 50,000,000 wei) = `0.000015 BNB` = **`$0.0069`**;
  cross-chain funding ETH→BNB adds ~$0.1–1+ UNVERIFIED bridge/CEX fees if not already on BSC.
  Under $500 budget, but irrelevant because no permissionless trigger. If purchasing shares
  from holder, payment is off-chain/negotiated and must keep total below 5.57588 USDT; no
  public price exists.
- **Loopability:** not loopable (`loopable=false`, `loops=0`): each market/stale holder is a
  one-shot entitlement; selling/burning shares on claim prevents second claim of those shares;
  each additional market requires that market's stale holder cooperation. No compound loop.

## 6. Maximum profit and siblings

- **Maximum profit:** permissionless **$0**. Conditional verified single-market gross
  **5.575880281690140845 USDT** (5e18 shares * 39.58875 USDT / 35.5e18); market cash cap
  18.247816901408450705 USDT; after BSC gas ~$0.0069 → 5.5690158 USDT, before holder payment,
  bridge/CEX fees and any China/KYC friction; below $5 after realistic costs/holder cut.
- **Sibling table** (`evidence/siblings_dupes.json`):

| Target | Chain | Address | TVL/liquidity | Est. extractable | Status | Evidence |
|---|---|---|---|---|---|---|
| Market 41 outcome 1 | BSC | `0xbF47883c...0B237` | 18.2478 USDT market balance; stale holder 5e18 shares | 0 permissionless; 5.57588 USDT conditional | LIVE fork-proven | `live_state.json`, `fork_test.log` |
| Market 845 aborted | BSC | `0x4465D78a...A8B` | 2000 USDT balance; total shares 2000e18 | 0 via legacy bug: created post-upgrade (code 0x at 71685205; 332 B at 80M) | LIVE but NOT legacy | archive reads |
| Other pre-upgrade markets | BSC | factory `0xF7262C7e...4D` | marketCount 885; dossier 296 resolved/11 aborted pre-upgrade | holder-gated per market; total UNVERIFIED | same family holder-gated | dossier/factory read |
| Legacy vs current impl | BSC | beacon `0x0d5D...a157` | upgrade at 71685205 | root cause burns vs non-burn | confirmed | archive reads |

- **Overlap/dupes:** `pocs/INDEX.csv` line 139 only EX-138 for Punk.Coffee; no prior
  execution report found for Punk.Coffee. Overlap with EX-138 only; unrelated prediction
  markets not duplicated.

## 7. Timing, locks and maturity

- **Gate:** requires the stale pre-upgrade holder `0x8eA7...` to act (transfer or direct
  reclaim); no permissionless trigger exists. The market is already resolved with public
  notice ended (resolved 2025), so there is no wait for resolution.
- **Timing:** any time before market USDT is drained by other claimers (market currently 18.25
  USDT; other legitimate unclaimed shares exist, e.g. `0x5000...` has 5.57588 USDT claimable;
  solvency is already insufficient if all legitimate winners claim, so waiting reduces
  available cash). No way for attacker to force holder action.
- **Locks:** none (`maturity_days=0`, `maturity_date=""`); bridge repatriation adds
  bridge/CEX delay UNVERIFIED. Calendar: only after holder cooperation → transfer → fresh
  claim (same block) → swap USDT→BNB/USDT → bridge/CEX to ETH treasury.

## 8. Risk assessment

| Risk | Likelihood | Impact | Mitigation | Residual |
|---|---|---|---|---|
| Smart contract: implementation upgrade fixes/removes claim path or pauses market | L | H | Preflight beacon implementation/codehash; act quickly if ever holder cooperates | Upgrade may happen before holder acts |
| Smart contract: market insolvent — other legitimate claimers drain USDT before duplicate claim | H | M | Check market USDT balance ≥ claimable; claim immediately if holder cooperates | Market already under-collateralized for all remaining valid claims; payout can fail if drained |
| Counterparty/victim dependency: stale holder 0x8eA7 EOA refuses/does not act or demands > payout | H | H | No permissionless mitigation; OTC negotiation only, UNVERIFIED; cannot force transfer | Decisive blocker: no holder signature means $0 |
| Execution: wrong fresh signer/has no shares; transfer to wrong recipient; tx ordering | M | M | Preflight `balanceOf(fresh,1)>0`, `hasUserClaimed(fresh)==false`; same-block sequence; guarded scripts | Failed tx gas only; shares stranded if wrong recipient |
| MEV/front-running: public BSC mempool observes holder transfer; copycat cannot claim without recipient key, but holder could be socially front-run | L | L | Choose fresh recipient private key, submit claim immediately; no public pre-announcement | BSC validators public; no private mempool verified |
| Bridge/CEX: ETH↔BSC funding/repatriation fees, KYC, withdrawal freeze, minimum | H | M | Prefer existing BSC balance; fallback PancakeSwap/liquidity bridge; quote UNVERIFIED | Single-market 5.58 USDT too small to absorb $1+ bridge/CEX costs |
| Token behavior: USDT BSC 18 decimals / possible blacklist or fee changes; market USDT balance | L | M | Verify decimals=18, token balance; use official USDT; no fee-on-transfer observed | Tether admin/blacklist risk |
| Regulatory/legal: prediction-market participation, KYC/sanctions if CEX used | M | M | On-chain only (self-custody), legal review; no CEX if avoidable | Jurisdiction restrictions |
| Smart contract: `claimWinningsFor` / router path misused by attacker | L | H | Tested: attacker call reverts ACLManager; only holder/authorized router can invoke | Router/ACL admin upgrade risk |
| Market/price: USDT peg/slippage on exit to ETH | L | L | Swap USDT→WBNB/USDC on deep PancakeSwap pair; quote reserves 6.2M USDT / 13.5k WBNB | Small price/peg risk |

- **Worst-case loss:** permissionless path = $0 expected, but a naive attacker sending
  transactions gets only gas loss (~$0.007) and cannot lose principal unless they pay a holder
  off-chain for shares (then can lose full negotiated payment if holder double-spends/market
  drained). Worst-case conditional loss = paid price to holder + gas + bridge/CEX fees.

## 9. Execution package

- **Files:** `broadcast/README.md` (NO-GO holder-gated warnings, commands, addresses, abort
  conditions), `broadcast/run.sh` (dry-run default; `--broadcast`/`--holder-transfer` need
  explicit confirmation+keys), `broadcast/submit.sh` (guarded wrapper, defaults to dry-run),
  `broadcast/script/PunkCooperative.s.sol` (`ClaimFresh` + `TransferStale` scripts; dry-run
  pranks STALE locally; broadcast requires appropriate env key and preflight),
  `broadcast/unsigned_txs.json` (two unsigned transactions/calldata), `broadcast/foundry.toml`,
  `broadcast/remappings.txt`, vendored `broadcast/lib/forge-std/` (unlisted).
- **Exact commands:**
  - Dry-run (no key): `cd broadcast && export RPC_URL=https://bsc-dataseed.binance.org &&
    ./run.sh --dry-run` → expected logs `dry_run_market_usdt_before 18247816901408450705`,
    `dry_run_paid_usdt_wei 5575880281690140845`, `dry_run_market_usdt_after
    12671936619718309860` (captured in `evidence/broadcast_dryrun.log`).
  - Holder transfer (requires holder's own key; we do NOT have it):
    `STALE_HOLDER_PRIVATE_KEY=... RECIPIENT=<fresh> CONFIRM_BROADCAST=YES ./run.sh --holder-transfer`.
  - Fresh claim broadcast (NO-GO, only after shares received):
    `PRIVATE_KEY=<fresh key> CONFIRM_BROADCAST=YES ./submit.sh`.
- **Preflight/abort conditions:** chain id 56; beacon implementation `0x5164...`; market
  resolved/not aborted/winning outcome 1; `hasUserClaimed(STALE)` true; `balanceOf(STALE,1)==5e18`;
  fresh signer has shares and not claimed; sufficient USDT balance; any mismatch reverts.
- **Simulation/fork evidence:** `evidence/fork_test.log` (5 tests PASS at block 141283298),
  `evidence/PunkFork.t.sol`, `evidence/broadcast_dryrun.log`, raw reads in `live_state.json`.
- **Private mempool/rollback:** no private mempool verified on BSC; submit direct; if holder
  transfer lands but fresh claim fails, shares sit at fresh address (holder/attacker can
  retry claim; no burn until success); if fresh claim succeeds, no rollback needed. If
  holder does not act, stop; no permissionless fallback.

## 10. Verdict and reasoning

- **NO-GO / `no_go`** — decisive blocker is **access/counterparty**: the only actor that can
  move the 5e18 stale winning shares is EOA `0x8eA73656A890F600d1116028B29CfA9ba2AC169f`
  (or an approved operator we do not control); attacker `safeTransferFrom` reverts,
  `claimWinnings` without shares reverts, `claimWinningsFor` is ACLManager-restricted.
  The dossier's "EXTRACTABLE conditional" required that holder action; no permissionless
  trigger was found (no victim-independent manufacture, no lender/flashloan can borrow
  ERC1155 shares, no public sale/AMM found).
- **Expected net now:** `$0` (permissionless); conditional single-market gross `5.57588 USDT`
  (net ~`5.569` on BSC before holder/bridge costs, below $5 after realistic holder/bridge).
- **Minimum capital:** `$0.0069` BSC gas (plus bridge/CEX funding if needed); under $500.
- **What would change verdict:** if a stale pre-upgrade holder had granted an approval/operator
  role to a public contract we could call, or we obtained the holder's cooperation/signature
  for a share transfer/claim and paid less than ~$0.5 so net exceeds $5 after bridge costs.
  Market #845 is not a sibling because created post-upgrade; all pre-upgrade markets remain
  holder-gated. If holder cooperates, single-market max gross 5.57588 USDT; scaling requires
  many separate holder agreements, not permissionless.
- **Residual caveats:** bridge/CEX quotes UNVERIFIED (Relay 429/Across 404); aggregate stale
  balance across all pre-upgrade markets UNVERIFIED; no broadcast/sign/transfer performed.

## 11. Evidence index

- `evidence/live_state.json` — fresh raw reads at block 141283748 (header, market state,
  stale holder share/claim status, USDT balance, beacon impl, code hashes, Chainlink BNB/USD,
  BSC gas price, stale account nonce/balance).
- `evidence/archive_pin_reads.json` — archive reads at 71685204 (legacy impl, pre-upgrade
  hasUserClaimed/balance) and 141000539 (dossier pin).
- `evidence/fork_test.log` — Full Foundry fork output 5/5 PASS at block 141283298.
- `evidence/PunkFork.t.sol` — fork harness (fresh transfer+claim, direct STALE claim,
  negative controls, state snapshot).
- `evidence/broadcast_dryrun.log` — `broadcast/run.sh --dry-run` output proving package works.
- `evidence/calculations.json` — all arithmetic: payout, market balance after, gas, minimum
  capital, sibling status.
- `evidence/bridge_routes.json` — ETH↔BSC exact routes/fees/time/min/fallbacks and gas token.
- `evidence/siblings_dupes.json` — sibling table and overlap check.
- `evidence/decompiled_summary.md` — current vs legacy impl selectors/behavior + fork proof.
- `evidence/unverified.md` — explicit UNVERIFIED items/blockers.
- `broadcast/` — `README.md`, `run.sh`, `submit.sh`, `script/PunkCooperative.s.sol`,
  `unsigned_txs.json`, `foundry.toml`, `remappings.txt` (vendored `lib/forge-std/` excluded
  from files list).
