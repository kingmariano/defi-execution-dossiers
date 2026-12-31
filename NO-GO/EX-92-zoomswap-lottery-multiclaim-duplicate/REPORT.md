# EX-92 — ZoomSwap — IoTeX

**Verdict:** NO-GO · **Category:** no_go
**Confidence:** HIGH · **State checked at:** 2026-12-24T20:35:57Z / IoTeX block 55811633
**Dossier:** `extractables/conditional/EX-92-zoomswap-lottery-multiclaim-duplicate.md` · **Broadcast package:** `broadcast/`

## 0. TL;DR

- The `multiClaim(uint256[])` duplicate-ticket bug is **real and live**: at fresh pin block
  **55811633** the lottery holds **17,670.029868639837521 ZM** and ticket 527 (owner
  `0xe8d5cd…`, unclaimed, reward 440.7083333315705 ZM) succeeds with `k=40` duplicates and
  reverts with `k=41`; 119 unclaimed winning tickets across 39 owners remain unchanged.
- **Decisive blocker — not permissionless:** every `multiClaim` entry checks
  `msg.sender == lotteryNFT.ownerOf(ticketId)`. All **39 owners are EOAs** (0 contracts), all
  119 winning tickets have `getApproved == 0`, `drawed()==1` makes `buy`/`multiBuy` revert,
  and there is no public ticket market/transfer path. A fresh wallet reverts `not from owner`.
- **Live value is ~half the dossier:** ZM live price is **$0.00078315** (not $0.00156355,
  which is ~2.0× stale). DEX exit into the 0.30% ZM/WIOTX pair for the maximum single-owner
  drain (17,669.3774 ZM) returns 5,080.7021 WIOTX = **$13.73 gross**; after gas, the
  conservative 500-IOTX ioTube outbound fee ($1.35) and destination ETH gas ($0.16), max net
  is **≈$12.20**. Dossier's "$27.56" is wrong.
- **For an external attacker without a winning ticket, expected net now = $0** (impossible to
  acquire ticket; nothing can be claimed by our wallet). Min on-chain capital if one already
  owns a ticket is 0.851084 IOTX ≈ **$0.0023** gas; flashloan is neither usable nor needed
  (the missing asset is ERC-721 ownership, not fungible capital). **NO-GO**.

## 1. Dossier re-derivation against live state

- **Chain / pin:** IoTeX mainnet chain id **4689**. Dossier pin **55761766**
  (`0x352db66`, hash `0x346b24d3c0652ff673a45c9e69c9f096c3738498c09795817b63a8c418c0321d`,
  ts 1798018475). Fresh pin **55811633** (`0x80dfe911aa9cadade5a55218a89167aaeb14d6bad2280a4d455a81631252299a`,
  ts 1798144557 = 2026-12-24T20:35:57Z), +49,867 blocks / +126,082 s. Re-reads at 55810774,
  55810915, 55811596 and 55811671 were identical.
- **Contracts / code hashes (fresh block):**
  - Lottery `ERC1967Proxy` `0x743eAE3D00CA22d62276D245689f8a11257265a7`: 2,141 B,
    keccak `0xfc1ea81db44e2de921b958dc92da921a18968ff3f3465bd475fb86dd1af03986`.
  - EIP-1967 slot `0x3608…2bbc` = implementation
    `0xa68d79fa5a3eb754e037cb70d39a082fdda080bc` (13,545 B, keccak
    `0x4fa157161adf06c9369344d26d6144a02daa19d52b9b0d3a435c7eb727ee2712`).
    Selectors `multiClaim` (`0x4ed73d28`), `getRewardView` (`0xd411b0fa`) and `claimReward`
    (`0xae169a50`) are present in the live implementation runtime.
  - Ticket NFT `0x68F4a9DC347A4325f15de0827591490AdD811b9a`: 9,568 B, keccak
    `0xa6dbf07009dba9689692859ed9cee9ce179efd39a3f861c9392d62edd08ae807`,
    `totalSupply()=3658`. ZM `0xf87aED04889a1dd0159d9C22B0D57b345Ab16dDD`: 4,567 B,
    keccak `0xfbdce04316b2e8580f64a69d4df8f1154ff92d371d4d57ad4942df32e9dea59e`.
  - Dossier-block bytecode comparison is **UNVERIFIED** because Babel public RPC prunes history
    beyond 3,000 blocks (`eth_getCode` at 55761766 returns history-pruned); the live EIP-1967
    slot equals the dossier-reported impl and every live state field matches.
- **Bug path (live):** `multiClaim(uint256[])` loops `i=0..n-1`: checks
  `ownerOf(ids[i])==msg.sender`, `!claimInfo[ids[i]]`, adds `getRewardView(ids[i])` to
  `totalReward`; only after the loop calls `lotteryNFT.multiClaimReward(ids)` (sets
  `claimInfo[id]=true`) and transfers `totalReward` ZM. Duplicate entries are never deduped
  before the sum. Fresh pinned `eth_call` proves: `multiClaim([527×40])` from owner
  `0xe8d5cd…` → success (`0x`), `[527×41]` → `execution reverted: ERC20: transfer amount
  exceeds balance`; `debug_traceCall` with `[527,527]` shows one ZM transfer of
  **881,416,666,663,141,000,000 wei = 2×440.7083333315705 ZM**. Negative controls:
  `multiClaim([527])` and `[527×40]` from `0x…bEEF` revert `not from owner`;
  `claimReward(527)` from `0x…bEEF` also reverts `not from owner`; `multiBuy`/`buy` from funded
  admin `0xD67b…` revert (drawed/ended round). `estimateGas(k=40)=851,084`,
  `estimateGas(k=1)=138,192`, `estimateGas(k=2)=156,392`.
- **Live state:** `issueIndex()=113`, `drawed()=1`, `drawingPhase()=0`,
  `totalAmount()=31,862,861,317,256,487,505`, `totalAddresses()=1`, `adminAddress()=0xD67b…`,
  `owner()=0xF1Fe…`. `ZM.balanceOf(lottery) = 17670029868639837598721` wei =
  **17,670.029868639837521 ZM**. Scan of all 119 dossier winners (totalSupply unchanged 3658)
  shows **119 unclaimed / 0 claimed since dossier**, all owners/rewards match, aggregate
  legitimate unclaimed reward **6,514.29945247875 ZM**, 39 owners all with code size 0 (EOAs).
  Max single-owner extraction (owner `0x6fe8…` with tickets 1455/1468/1470/1471/1474/1489,
  unbounded duplicate knapsack) is **17,669.377425947304454632 ZM = 99.9963%** of lottery
  balance; ticket 527 max is 17,628.33333326282 ZM (k=40); ticket 2302 k=100 = 17,637.71175 ZM.

### Difference table (dossier vs live)

| Item | Dossier claim | Fresh live observation | Difference / note |
|---|---|---|---|
| Pin block | 55761766 | 55811633 (+49,867 blocks) | State fields unchanged |
| Lottery ZM balance | 17,670.029868639837521 ZM | same | 0 change |
| Unclaimed winning tickets/owners | 119 / 39 | 119 / 39, all EOAs, 0 claimed | same; 0 getApproved |
| ZM price (DefiLlama) | $0.0015635467365157979 @ ts 1798013285 | **$0.0007831530** @ ts 1798142872; pair spot ~0.290 WIOTX × $0.002702 = $0.000783 | Dossier ~2.0× too high; ZM price fell ~50% |
| Max nominal value | $27.56 (17,628.33 ZM) | **$13.6968 gross DEX exit** for ticket 527; **$13.7285** for whole-lottery single-owner max; nominal $13.8378 | Dossier omitted price move and exit slippage/fees |
| Max net after bridge/gas | not computed; "net ≈ $27.56" | **≈$12.20** (500-IOTX ioTube fee) or $13.53 (0.1% fee) | Dossier assumed no exit/bridge cost |
| Gas k=40 | "0.000851 IOTX ≈ $0.0022" | **0.851084 IOTX ≈ $0.002300** (851,084 × 1e12 wei) | IOTX decimal label off 1,000×; USD ~right |
| Ticket accessibility | "any holder or transferee can execute; transferable ERC-721" | all 39 owners EOAs, 0 approvals, buy/multiBuy revert, no market/transfer path | Dossier missed that ticket ownership is a privileged role |
| k=2 trace amount | narrative says 58,069,803,920,813,720,000 wei = 2×440.7083 ZM | trace = **881,416,666,663,141,000,000 wei = 2×440.7083 ZM** | Dossier narrative number is wrong (its own PoC log has 881.4167) |

## 2. Cross-chain funding and repatriation (ETH treasury)

- **ETH → IoTeX (gas/funding):** treasury is on Ethereum; to obtain IoTeX gas (IOTX) use ioTube
  (`bridge.iotex.io`): swap ETH → CIOTX (`0x9F90B457Dea25eF802E38D470ddA7343691D8FE1` on
  Ethereum, per IoTeX docs), bridge CIOTX Ethereum→IoTeX (witness verification ~2–5 min,
  inbound fee historically 0 / 0.1% service charge), receive WIOTX (`0xa0074488…9d03`) on
  IoTeX and unwrap to native IOTX. Alternative: CEX withdrawal of IOTX to IoTeX mainnet
  (KYC, withdrawal fee, ~minutes). Route contracts for the current ioTube v7 deployment and
  live minimums are **UNVERIFIED** (old repo docs list older contracts; bridge frontend/API not
  available to quote); historical inbound fee 0 IOTX + ETH source gas.
- **IoTeX → ETH (profit):** claim yields ZM on IoTeX. Sell 17,670.03 ZM through ZoomSwap
  Router `0x147cdae2bf7e809b9789ad0765899c06b361c5ce` on the ZM/WIOTX pair
  `0x3396d2ec0dd33e6a86bd201208aec8415b0b2991` (0.30% fee; reserves at pin 55811596:
  608,150.109350193325348931 WIOTX / 2,091,028.611194123134590844 ZM) → **5,080.8881 WIOTX**,
  unwrap WIOTX → IOTX (1:1), bridge via ioTube IoTeX→Ethereum or CEX. Conservative outbound
  fee historically **500 IOTX = $1.3510** (2023 community/README; whitepaper 2025 cites flat
  0.1% service charge → $0.0137) plus destination Ethereum unlock gas (~422,525 gas ×
  0.247 gwei base fee = 0.0001045 ETH ≈ $0.160 at ETH $1,530; at 5 gwei ≈ $0.108? Actually
  422,525×5 gwei=0.0021126 ETH≈$3.23). ioTube had a reported **February 2026 Ethereum-side
  exploit (~$4.4M / ~410M CIOTX)** — a material bridge risk for a $13.7 size.
- **Fallback:** sell ZM → WIOTX → IOTX, then sell/withdraw IOTX via a CEX (Binance/Coinbase
  venues) or bridge IoTeX→BSC (historical 15–20 IOTX) and swap to ETH/USDT; or hold ZM on
  IoTeX. Net repatriated value at current state: **≈$12.20** max (500-IOTX fee), **≈$13.53**
  under 0.1% fee, before any CEX spread/withdrawal; single ticket 527 net ≈$12.18.
- **Gas-token acquisition:** fresh wallet needs IOTX for 0.851084 IOTX gas (~$0.0023);
  acquiring it from ETH via bridge/CEX has fixed overhead > the gas value, another reason the
  $12 gross is fragile for a non-holder. A real ticket owner likely already has gas.

## 3. Private mempool / front-running

- **IoTeX has no known Flashbots/MEV-Protect/bloXroute/Titan/Merkle relay or private bundle
  endpoint**; it is Roll-DPoS with ~2.5 s instant-finality blocks and a public mempool/RPC.
- **Mitigation:** `multiClaim` is a single atomic transaction; the contract enforces
  `msg.sender == ownerOf(ticket)` for every entry, so no other wallet can call on the ticket
  or copycat the payout. If we owned a ticket, there is no front-running theft vector against
  our claim; only the ticket owner can claim. `broadcast/submit.sh` therefore requires an
  explicit `IOTEX_NO_PRIVATE_RELAY_ACK=YES` (or a `PRIVATE_RPC_URL`) before broadcast.
- Copycat analysis: a searcher seeing a pending claim cannot execute it (not owner), cannot
  change `msg.sender`; best they can do is watch. The only ordering risk is if the actual
  owner transfers the ERC-721 and a watcher races the transfer, which is not a claim exploit.

## 4. Flashloan feasibility

1. **Atomic flashloan of the required asset:** the required asset is **ERC-721 ticket
   ownership** (119 winning tickets held by EOAs), not a fungible token. No IoTeX NFT-lending/
   borrow market exists for ZoomSwap lottery tickets (0 approvals, no marketplace), and ERC-721
   flashloans are unavailable; even a hypothetical fungible flashloan of ZM/IOTX does not
   satisfy `ownerOf(msg.sender) == msg.sender`. **Impossible** as a funding route; no provider/
   asset/amount/fee applies (flashloan_fee_usd=0).
2. **Acquisition-only flashloan:** borrowing ZM/IOTX to buy a ticket fails because
   `buy`/`multiBuy` revert at `drawed()==1`/issue 113 even from a funded admin address; no
   secondary ticket market exists, and all ticket `getApproved` are zero. **Impossible.**
3. **LP / receipt / PT token flashloan:** ZM/WIOTX LP tokens, SmartChef staking receipts and
   MasterChef shares exist (18 SmartChef pools hold ~1.13M ZM), but none grant `ownerOf` a
   lottery ticket; no receipt token for the lottery. **Not applicable.**
4. **Flashloan + collateralized loop:** no IoTeX lender accepts the ticket NFT as collateral;
   no looping path; **not applicable** (and claim requires only 0.851 IOTX gas, no principal).
5. **Cross-chain / non-atomic variant:** ticket ownership cannot be created cross-chain; it can
   only move by the current owner's signed ERC-721 transfer or an admin reset. A transfer is
   not permissionless and cannot be forced; a future round requires buying new tickets and a
   new draw (chance, not this bug). **No permissionless non-atomic substitute.**
6. **Final determination: impossible** (missing asset is ticket ownership, not capital; claim
   itself is gas-only 0.851084 IOTX ≈ $0.0023). `flashloan_feasible=false`,
   `flashloan_provider="not applicable: requires ERC-721 ticket ownership held by 39 EOAs; no NFT flashloan/lending or buy path (drawed=1)"`,
   `flashloan_fee_usd=0`.

## 5. Minimum capital and loopability

- **If you already own an unclaimed winning ticket:** principal 0; claim gas 851,084 ×
  1e12 wei = **0.851084 IOTX ≈ $0.00230** at IOTX $0.002702; no approval; no token
  acquisition; payout is direct ZM transfer. Max single-ticket extraction ticket 527 k=40 =
  17,628.33 ZM → 5,068.9985 WIOTX = $13.6968 gross; minus gas/bridge 500 IOTX/dest gas ≈
  **$12.18 net**.
- **For an external attacker without a ticket:** capital is irrelevant because the ticket is
  not purchasable (no market; buys revert) and ownership cannot be flash-borrowed. Minimum
  capital **$0.0023** on-chain only; any fresh-wallet ETH→IoTeX funding overhead (bridge/
  CEX fixed cost) is larger than the whole exploit value.
- **Fits $500?** On-chain cost yes (dust), but the blocking capital is not USD — it is
  ownership of one of 119 tickets/39 EOAs. Not loopable: one ticket can be claimed once per
  `claimInfo` flag (duplicates in one call can multiply payout up to that call's balance);
  after `multiClaim` sets `claimInfo[ticket]=true`, no second claim. Across all 39 owners,
  **loops=1 per ticket**, max total lottery ZM 17,670.03, cumulative max by a single owner
  17,669.3774 ZM (once), then lottery drained to dust; decay 99.996%; stop when ZM balance or
  selected duplicates exceed remaining balance (`k=41` reverts for ticket 527). No repeatable
  loop.

## 6. Maximum profit and siblings

- **Optimized live exit (arithmetic shown):** pair reserves at pin 55811596 and router
  `getAmountsOut` (0.30% fee implied exactly): for x ZM in, out = rW × 0.997x / (rZ + 0.997x)
  with rW=608,150.10935 WIOTX, rZ=2,091,028.61119 ZM. Results:
  - 17,628.33333326282 ZM (ticket 527 k=40) → **5,068.998505176104 WIOTX** = $13.69684.
  - 17,669.37742594730 ZM (owner `0x6fe8…` optimal duplicate/knapsack) →
    **5,080.70206764732 WIOTX** = **$13.72846** gross; nominal ZM mark = $13.83783.
  - 17,670.02986863984 ZM (entire lottery balance) → 5,080.88810546108 WIOTX = $13.7289
    gross (same max range).
  - Gas ~0.851–7.5M gas (0.851084 IOTX k=40; top-owner array ~349 entries estimated ~7.34M
    gas ≈ 7.34 IOTX ≈ $0.0198) + conservative bridge $1.3510 + dest ETH gas $0.1599 →
    **max net ≈$12.1977** (500-IOTX fee) / 0.1% fee alternative **≈$13.5350**.
  - Secondary ZM pools exist (19 pairs; largest BUSD-bsc/ZM ~14,268 BUSD-bsc / 18.25M ZM and
    many dust pairs) but cannot materially exceed this; BUSD-bsc price feeds conflict
    ($2.43 DefiLlama vs ~$1 implied by mimo $28.84k TVL), so we conservatively use the direct
    WIOTX exit. Dossier's $27.56 is ~2× overstated.
- **Sibling table (same bug / other lottery contracts / chains):**

| Target | Chain | Address | Liquidity / balance | Est. extractable | Status | Evidence |
|---|---|---|---|---|---|---|
| Active lottery multiClaim (119 tickets/39 EOA owners) | IoTeX | `0x743e…65a7` | 17,670.0299 ZM; DEX exit $13.73 | max $12.20 net for a holder; $0 for external | LIVE, owner-gated | `winners_live_scan.json`, `ownership_gate_and_controls.json` |
| Lottery proxy #2 (`issueIndex=3`, `drawed=0`) | IoTeX | `0xdb8bcc617816c009267a5ae4f7976bfd6d09a6b5` | 10 ZM (~$0.008) | $0 now (not drawn; no winning tickets) | LIVE but idle/dust | `siblings_live.json` |
| Standalone lottery v1 templates | IoTeX | `0xa7a6…3131` (4 ZM), `0xdb99…c372` (1 ZM drawed issue 0), `0x3c33…bfea` (0), `0xac9e…a122` (0) | ~5 ZM total | $0 (uninitialized / no tickets / dust) | UNINITIALIZED/dust | `siblings_live.json` |
| AirdropPool (ZM custodian, not lottery) | IoTeX | `0xdcbed…3d8` | 161,994.2189 ZM | $0 (no duplicate-claim entry point) | Not a sibling bug | dossier discovery / `siblings_live.json` |
| Other chains | — | — | — | $0 | `addresses/zoomswap.json` chains_claimed = `[iotex]` | no cross-chain sibling |

- **Overlap/duplicates:** `pocs/INDEX.csv` has only EX-92 for ZoomSwap; no prior EX-01…EX-83
  report mentions ZoomSwap/multiClaim/lottery; no overlap with other EX dossiers. Sibling
  value elsewhere is dust; active lottery is one-of-a-kind and owner-gated.

## 7. Timing, locks and maturity

- **No lock/maturity:** claim is immediate and atomic; no epoch/report/oracle gate; `drawed=1`
  and issue 113 is the current finished round, so the vulnerability is already available to
  the 39 current winning-ticket owners.
- **Can gate be manufactured?** No: `buy`/`multiBuy` are blocked while drawn/ended (verified
  revert from funded admin); admin reset/new round is privileged and only creates new random
  tickets; ticket transfer requires current owner's signature. No permissionless reset path.
- **Calendar:** T0 = fresh pin (check owner/claimInfo/reward/impl slot) → T0+~seconds:
  `multiClaim([ticket×k])` (one tx, instant finality ~2.5 s) → ~minutes: swap ZM→WIOTX on IoTeX
  → unwrap WIOTX→IOTX → ioTube/CEX bridge to ETH (~2–5 min + confirmations) → ETH treasury.
  If admin upgrades proxy at any T0, abort (impl slot check).
- **Expiry:** none; unclaimed winning tickets remain claimable until claimed or proxy upgrade
  changes logic; `claimInfo` persists.

## 8. Risk assessment

| Risk | Likelihood | Impact | Mitigation | Residual |
|---|---|---|---|---|
| Smart contract: proxy upgrade / pause / logic change before claim | L | H | Preflight EIP-1967 impl == `0xa68d79…`; re-read owner/claimInfo/reward; private broadcast; abort on slot change | L |
| Access gate: caller is not owner of one of 119 winning tickets (39 EOAs) | H | H (blocks exploit) | None permissionless; only current owner or OTC transfer; all 39 EOAs/no approvals/buy blocked | **H (decisive)** |
| Smart contract: `k` too high → ERC20 transfer exceeds balance, full revert | M | L | Script computes total = reward×COPIES and checks ≤ lottery ZM balance; k=40 works, k=41 reverts | L |
| Market: ZM price collapse / DEX slippage / thin exit (0.3% pair, ~$1.5k TVL side) | M | M | Sell ≤17,670 ZM into 2.09M ZM / 608k WIOTX pair; quotes show 0.8% impact; could split BUSD pool if price sane | M |
| MEV / front-running: copycat or ordering competition | L | L | IoTeX no private relay; owner-only check prevents copycat claim; single atomic tx; use own RPC if available | L |
| Execution / RPC / gas: wrong chain, nonce, stale RPC, insufficient IOTX gas | M | L | Chain-id 4689 gate, ownerOf/claimInfo preflight, gas estimate 851k, keep ≥1 IOTX; stop on revert | L |
| Bridge: ioTube fee/minimum/liquidity, Feb-2026 Ethereum-side exploit, destination gas | M | H (for $12) | Bridge only after sale; conservative 500-IOTX fee modeled; fallback CEX/BSC; for tiny size consider CEX or leave on IoTeX | M-H |
| Regulatory/legal: CEX KYC/sanctions/tax, token classification | L | M | Use compliant venue, self-custody, report income; on-chain exit available | L |
| Counterparty/admin: lottery owner/admin EOA can upgrade/reset/withdraw? | L | H | No admin key needed for exploit; monitor owner `0xF1Fe…`/admin `0xD67b…` and impl slot before claim; no pause observed | L |
| Token behavior: ZM standard 18-dec ERC20, no fee-on-transfer/blacklist observed | L | L | Verified `balanceOf`/`transfer` behavior in trace; `safeTransfer` reverts on insufficient balance only | L |

- **Worst-case loss:** for a real ticket owner, gas 0.851084 IOTX (~$0.0023) is lost only if
  tx reverts; if bridging the ~$13.7 gross through ioTube, a bridge failure/exploit could lose
  the full ~$13.7 plus fees (bridge risk dominates the tiny upside). For an external attacker
  trying anyway, the transaction reverts (`not from owner`) and loses only gas (~$0.0023);
  there is no path to lose principal because no ticket can be acquired.

## 9. Execution package

- `broadcast/BroadcastMultiClaim.s.sol` — Forge script: env `PRIVATE_KEY`, `TICKET_ID`
  (default 527), `COPIES` (default 40). Preflights chain id 4689, EIP-1967 impl
  `0xa68d79…`, `ownerOf(ticket)==caller`, `!claimInfo(ticket)`, `reward>0`,
  `reward*COPIES ≤ ZM.balanceOf(lottery)`; logs values; calls `multiClaim(ids)` via
  `vm.startBroadcast(pk)`. **Current state: only actual ticket owners can pass preflight.**
- `broadcast/submit.sh` / `run.sh` — default **dry-run**; broadcast requires
  `CONFIRM_BROADCAST=YES` plus (`PRIVATE_RPC_URL` or `IOTEX_NO_PRIVATE_RELAY_ACK=YES`),
  `PRIVATE_KEY`, `RPC_URL`; shell checks chain 4689, signer == ownerOf, unclaimed, reward×
  copies ≤ balance; never prints keys. `broadcast/unsigned_tx.json` has unsigned calldata
  templates for `multiClaim([527×40])` and `[527]`; `broadcast/foundry.toml` +
  `remappings.txt` + vendored `lib/forge-std/`.
- **Exact commands:** see `broadcast/README.md`. Dry-run:
  `PRIVATE_KEY=$PRIVATE_KEY RPC_URL=$RPC_URL TICKET_ID=527 COPIES=40 ./submit.sh --dry-run`
  (expected abort for non-owner: `ABORT: caller ... is not owner 0xe8d5cd...`; recorded in
  `evidence/preflight_abort.log`). Broadcast only after owning ticket:
  `CONFIRM_BROADCAST=YES IOTEX_NO_PRIVATE_RELAY_ACK=YES ./submit.sh --broadcast`.
- **Preflight / abort conditions:** wrong chain; impl slot changed; not owner; already claimed;
  non-winning reward 0; copies out of range; total > lottery ZM balance; shell errors on
  missing env. **Expected output (owner, k=40):** logs reward 440708333331570500000, total
  17628333333262820000000 ≤ balance 17670029868639837598721; simulation succeeds; broadcast
  emits `multiClaim` tx.
- **Private mempool:** no IoTeX private relay; atomic tx + explicit public-relay ack; if you
  have a private IoTeX node set `PRIVATE_RPC_URL` (submit.sh uses it and checks chain 4689).
- **Rollback/exit:** tx is atomic; failure reverts with no state change (`claimInfo` stays
  false), only gas spent; no approvals to revoke. On success, ZM is in your wallet; approve
  Router `0x147c…c5ce` and swap ZM→WIOTX then unwrap/bridge/CEX. If using `COPIES=1`, it is a
  normal single claim; you cannot re-claim the ticket afterward.

## 10. Verdict and reasoning

- **NO-GO (`no_go`), confidence HIGH.** The bug and state are verified live at pinned block
  55811633, and the exploit would work for one of the 39 current winning-ticket owners; but
  there is **no permissionless path for us**: every one of the 119 winning tickets is held by
  an EOA with no approvals, `buy`/`multiBuy` are reverted because the round is drawn
  (`drawed=1`, issue 113), and there is no ticket market or flashloan that grants ERC-721
  ownership. The dossier's claim that any holder/transferee can execute omits that the
  attacker must already be/obtain the owner's key.
- Even for a holder, live economics are half the dossier: ZM price is $0.000783 (not
  $0.001563), max DEX exit is 5,080.70 WIOTX = $13.73, gas 0.851 IOTX = $0.0023, bridge
  500 IOTX = $1.35 + dest gas $0.16 → **max net ≈$12.20**; still >$5 for a holder but tiny and
  dominated by bridge risk.
- **Decisive blockers (also in `verdict.json`):** (1) owner-only gate with 39 EOA owners / 0
  approvals / no acquisition (ticket transfer requires owner key; buy blocked; no market);
  (2) expected net now for an external attacker $0; (3) dossier price/profit overstated ~2×
  and gas IOTX label off 1000×; (4) bridge/bridge-hack risk & fixed fee large relative to $12;
  (5) no flashloan can supply ticket ownership. **What would flip:** becoming the owner of an
  unclaimed winning ticket (direct controlled wallet or voluntary transfer/purchase), or a
  permissionless ticket acquisition marketplace listing a winning ticket; even then cap is
  ~$12.2 and only if ticket price is near zero.
- **Residual caveats for parent:** fresh live values differ from dossier only by stale price
  and new block; active bug remains live; impl could be upgraded by owner `0xF1Fe…`; sibling
  proxy2/templates hold dust (10 ZM / 4 ZM / 1 ZM) and are not exploitable now; no overlap with
  other EX reports.

## 11. Evidence index

- `evidence/live_state_probe.json` — block 55810774 raw reads: proxy/impl/NFT/ZM code sizes
  & hashes, impl slot, issueIndex 113, drawed 1, drawingPhase 0, balance wei
  `17670029868639837598721` (17,670.029868639837521 ZM), totalSupply 3658, admin/owner.
- `evidence/winners_live_scan.json` — fresh pin 55810915 (hash `0x0c2cdc…`): scan of all 119
  dossier winners (119 unclaimed, 0 claimed, owners/rewards match), owner code sizes (39 EOAs),
  multiClaim k=1/40/41 owner and random controls, estimateGas, debug_traceCall k=2 transfer
  881,416,666,663,141,000,000 wei.
- `evidence/ownership_gate_and_controls.json` — pin 55811633: fresh code sizes/hashes, impl
  slot fresh, selector presence, `buy`/`multiBuy` reverts, random vs owner `multiClaim`/
  `claimReward`, gas 851,084 × 1e12 wei = 0.851084 IOTX, getApproved(527)=0; supplemental
  getApproved all 119 = 0 at 55811671. Dossier-block bytecode comparison marked UNVERIFIED
  (public RPC history pruned at >3,000 blocks).
- `evidence/zm_dex_pairs_live.json` + `zm_dex_pairs_decoded.json` — all 19 ZoomSwap factory
  ZM pairs at pin 55810884; WIOTX and BUSD reserves; 0.30% fee pair 0x3396.
- `evidence/zm_quotes_and_owner_opt.json` — router `getAmountsOut` quotes at pin, owner
  knapsack max extraction per owner (top 0x6fe8… 17,669.3774 ZM), IOTX/ZM price snapshots.
- `evidence/zm_exit_math.json` — pin 55811596 exact reserves, router quotes, implied 30 bps
  fee, exit values, prices; `evidence/calculations.json` — all arithmetic and dossier/live
  reconciliation; `evidence/siblings_live.json` — proxy2/templates/airdrop live balances.
- `evidence/broadcast_build.log`, `evidence/preflight_abort.log` — Forge compile success and
  non-owner dry-run abort (`caller ... is not owner ...`).
- `broadcast/` — `BroadcastMultiClaim.s.sol`, `submit.sh`, `run.sh`, `README.md`,
  `foundry.toml`, `remappings.txt`, `unsigned_tx.json`, vendored `lib/forge-std/` (unlisted).
- **UNVERIFIED:** ioTube current-version contract addresses/live minimums and dynamic fee
  (sources: historical README/community 500 IOTX outbound, 2025 whitepaper 0.1%; no API quote
  available); dossier-block bytecode comparison due Babel history pruning; exact gas for top
  owner array (~349 entries estimated, not measured); BUSD-bsc/USD price is inconsistent
  between feeds ($2.43 DefiLlama vs ~$1 mimo TVL) so excluded from valuation.
