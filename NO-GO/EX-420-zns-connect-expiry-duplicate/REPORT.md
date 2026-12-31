# EX-420 — ZNS Connect — Base

**Verdict:** NO-GO · **Category:** no_go
**Confidence:** MEDIUM · **State checked at:** 2026-12-31T00:28:34Z / Base block **77432694** (`0x3bfd965d6f32c3b1aeb138e5a4ae11637a38f2c06dc6390728b6fbec9add4a42`, gasPrice 0.007502774 gwei)
**Dossier:** `extractables/conditional/EX-420-zns-connect-expiry-duplicate.md` · **Broadcast package:** `broadcast/`

## 0. TL;DR

`ZNSRegistry.checkDomainStatus` maps `expirationDate == block.timestamp` to `AVAILABLE` (enum 0)
because it has only `>` (REGISTERED) and `<` (EXPIRED) branches. At the **exact expiry second**,
`registerDomains` mints a duplicate ERC-721, overwrites `domainLookup[name]`, and hijacks canonical
resolution while the victim retains the old token; a fresh fork at block **77432694** reproduces
this for `t.boss` (token 3085) at `1803242789` = **2027-02-21T20:46:29Z** (new token 3492 to
attacker; `exp-1` and `exp+1` revert; victim renewal cannot restore canonical mapping). **But the
economic exit is absent:** Element's collection page shows only a **0.002 ETH floor listing ask**
(~$3.23), **0.2% listed**, **24h sales "-"**, **24h volume "-"**, **total volume "-"**; no observable
bid or order-book demand for 1-char `.boss` names. Registration costs **0.001763341067285382 ETH
= $2.846** at live Base Chainlink ETH/USD $1,614.05 + ~$0.02–0.03 gas; even an instant sale at the
0.002 ETH ask after 7% marketplace+royalty fees nets **~$0.124/name** (all 4 active names ~$0.49
< $5). **Realizable value now = $0; expected net now = $0; NO-GO (`no_go`).** What would flip:
an observable bid/buyer paying ≥ **~0.00525 ETH (~$8.47)** net per name after fees.

## 1. Dossier re-derivation against live state

Evidence: `evidence/raw_rpc_base_part1.json`, `evidence/raw_rpc_base_part2.json`,
`evidence/live_state_base_77432694.json`, `evidence/code_hashes.json`,
`evidence/fork_test.log`, `evidence/base_blocks_timestamps.json`.

- **Chain/pin:** Base mainnet chain id **8453**, fresh pin **77432694**, hash
  `0x3bfd965d6f32c3b1aeb138e5a4ae11637a38f2c06dc6390728b6fbec9add4a42`, timestamp **1798676914**
  = **2026-12-31T00:28:34Z**. Dossier pin was 77334484 (timestamp 1798657272, ~5.46 h / 98,210
  blocks earlier; ~4.83 blocks/sec).
- **Code hashes (unchanged at fresh pin):** ZNSRegistry `0x55B867a955e4384bcAc03eF7F2E492F68016C152`
  24,072 B keccak `0x444965db2b1dfc76097e91b976baba5c0e577cccdb2d6a070bf25593dda4fc10`;
  ZNSOracle `0xc11eE6C94A86e18481d9206c29ECDd3B40C59898` 2,330 B `0xb9aa094d887eed9fc01f2cc366d6a3bf1206b1afac74c95dc7546b386b138f69`;
  ZNSGiftCard `0xFb2Cd41a8aeC89EFBb19575C6c48d872cE97A0A5` 12,217 B
  `0x8dc91411f2a60bd15478efe1bd7a753fb7c723f48d69eca429f1ea7946ab2401`.
- **Bug path in deployed code (verified source):** `checkDomainStatus(tokenId)` returns AVAILABLE if
  all fields zero; REGISTERED if `owner != 0 && expirationDate > block.timestamp`; EXPIRED if
  `owner != 0 && expirationDate < block.timestamp`; **no branch for equality**, so populated entry at
  `expirationDate == block.timestamp` falls through to enum default 0 (AVAILABLE). `registerDomains`
  rejects only REGISTERED (`AlreadyRegistered`) and EXPIRED (`DomainExpiredButNotBurned`); it computes
  flat `priceToRegister(len)` and calls `mintDomains`, which mints a new id and sets
  `domainLookup[domainName] = newRecordId` without burning the old token. `burnExpiredDomains`
  enforces the intended 30-day grace (`expirationDate + 30 days > block.timestamp` reverts
  `DomainIn30dayPeriod`), proving the equality path bypasses the grace period.
- **Live state at pin:**
  - `name="ZNS Connect"`, `symbol=".boss"`, `tld="boss"`, `tokenID=3492`, `paused=false`,
    `oracle=0xc11e…9898`, `giftCard=0xFb2C…0A5`, registry ETH balance `867749419953596 wei`.
  - `priceToRegister(1..5/10)` all return **1,763,341,067,285,382 wei** (0.001763341067285382 ETH);
    `priceToRenew(1)=0x00a335e423d80be1`; ZNS oracle `priceToUSD()=2155e18` ($2,155/ETH).
  - Roles: deployer EOA `0x2C020c499FE84438724A028EA937D55C159A4990` has DEFAULT_ADMIN_ROLE=true and
    MAINTAINER_ROLE=true; attacker has both false.
  - **Active 1-char names (4, all status REGISTERED):** `j` tok 2845 owner
    `0x12b581d51C95aD0Bb8824e31cE588df0429a5c0c` exp 1803169099 (2027-02-21T00:18:19Z); `t` tok 3085
    owner `0x7d477EA91aBc560c1E5f36821C140B96cADa766e` exp 1803242789 (2027-02-21T20:46:29Z); `h`
    tok 3190 owner `0x63A3BB359Ec36656B0D1c242099483110CAAC839` exp 1803390175
    (2027-02-23T13:42:55Z); `7` tok 3230 owner `0x286438884Aadabd18058edA12EFE3FDFf840eFf3`
    exp 1803470441 (2027-02-24T12:00:41Z). Same four/expiries as dossier.
  - 17 historical 1-char tokens are EXPIRED (status 2) and cannot be registered until maintainer
    burns them post-30-day grace; 15 labels never registered.
- **Fresh fork proof (6/6 PASS at block 77432694, `evidence/fork_test.log`):**
  - `test_boundary_exact_expiry_takeover`: warp to 1803242789; `checkDomainStatus(3085)=0`;
    `registerDomains(["t"], value 1763341067285382)` succeeds; `domainLookup("t")=3492`;
    `ownerOf(3492)=attacker`; `ownerOf(3085)=victim`; `registryLookupByName("t").owner=attacker`;
    gas used **466,736**.
  - `test_expiry_minus_one_reverts` and `test_expiry_plus_one_reverts`: PASS.
  - `test_duplicate_survives_victim_renewal`: after victim renews old token at exp+1, old token
    REGISTERED again but canonical `registryLookupByName("t").owner` remains attacker; PASS.
  - `test_unprivileged_admin_reverts_and_lender_balances`: unprivileged `adminWithdraw`/`pause`
    revert; PASS.
- **Timestamp reachability:** sampled blocks 77432665–77432694 span 29 blocks / 6 seconds =
  **4.83 blocks/sec**, with timestamps repeated ~5 blocks per second (`evidence/base_blocks_timestamps.json`,
  e.g. 1798676909×5, 1798676910×5, 1798676911×5, 1798676912×5, 1798676913×5). The exact expiry second
  will appear in ~5 Base blocks, so the equality block is reachable; a missed second becomes EXPIRED
  and is frozen until maintainer burn after grace.

### Difference table (dossier vs fresh live)

| Item | Dossier (block 77334484) | Live at block 77432694 | Difference |
|---|---|---|---|
| Base pin/timestamp | 77334484 / 1798657272 | 77432694 / 1798676914 (2026-12-31T00:28:34Z) | +98,210 blocks (~5.46h at 4.83 blk/s) |
| Code hashes / addresses | Base registry `46c5a7c0…`, oracle/ gift | same runtime sizes/codehashes; registry keccak `0x444965db…` | unchanged |
| tokenID | 3492 | 3492 | none (no new mints) |
| 4 active 1-char names/expiries | j/t/h/7 same expiries/owners | identical | none |
| Registration price | $3.80 at oracle $2,155/ETH | 0.001763341067285382 ETH; **$2.846 at live Base Chainlink ETH/USD $1,614.05** (ZNS oracle $2,155 is 33.5% above market) | dossier USD cost overstated ~33% vs market; on-chain ETH fee unchanged |
| Economic exit | “$24 historical reference; exact floor not independently quoted; if sells <$3.81 loses fee” | Element live: floor **listing ask 0.002 ETH (~$3.23)**, 0.2% listed, **24h sales "-"**, 24h volume "-", total volume "-"; 7% fees → ~$0.124 net/name; no bid | **No realizable exit / demand; realizable value $0** |
| Profit claim ~$20.20/name from $24 reference | not live | floor 0.002 ETH; required sale price for $5 net after fees **0.00525 ETH (~$8.47)** | dossier's historical price not supported by live market |

Bug still present, path reachable, no pause/upgrade: **yes** (fork 6/6 PASS).

## 2. Cross-chain funding and repatriation (ETH treasury)

Evidence: `evidence/bridge_routes.json`, `evidence/economics.json`.

- **ETH → Base:** base treasury is ETH on Ethereum mainnet. Primary route: canonical Base bridge
  (`OptimismPortalProxy 0x49048044D57e1C92A77f79988d21Fa8fAF74E97e` / L1StandardBridge `depositETH`)
  or Relay/LI.FI; ~$3 needed (0.001763 ETH registration + ~$0.02 gas). Bridge deposit ~1–3 min;
  L1 gas ~$0.05–0.30; exact live Relay/LI.FI quote UNVERIFIED. Fallback: Stargate/Across, or CEX
  ETH withdrawal to Base (KYC/minimum). Gas token on Base is native ETH.
- **Base → Ethereum:** no profitable proceeds exist (realizable $0); any residual ETH would go via
  canonical Base→Ethereum L2StandardBridge `0x4200000000000000000000000000000000000010` (7-day
  challenge) or Relay/LI.FI/CEX (minutes, fee). Any exit cost exceeds the ~$0.12/name modeled net.
- **Net repatriated value:** **$0** (no exit; all-in cost ~$2.88/name sunk).

## 3. Private mempool / front-running

- Base is an OP-stack L2 with a centralized sequencer; **no public Ethereum-style pending-tx mempool**.
  Submit directly to the official sequencer RPC (`BASE_RPC_URL`) or a private route such as
  `https://base.merkle.io` / own node; `submit.sh` supports `BROADCAST_RPC_URL`. There is no
  Flashbots Protect on Base; if using a public RPC, the sequencer orders txs and there is no
  public front-run mempool like L1, though priority fee helps inclusion.
- **Copycat/race:** the label/expiry is public; a competing searcher could submit the same
  `registerDomains` for the same 1-char name in the expiry second. Because the output has **no cash
  exit/bid**, racing is economically pointless; if a buyer existed, use a private route/priority fee
  and target one of ~5 blocks with timestamp == expiry. Burn the old token? Not needed. Worst-case
  loss if front-run/revert = gas only (~$0.02–0.03); registration fee only spent if tx lands first.

## 4. Flashloan feasibility

Evidence: `evidence/flashloan_analysis.json`.

1. **Atomic flashloan of required asset (ETH/WETH):** lenders exist but repayment is **impossible**.
   Live lenders at pin: **Balancer V2 Vault** `0xBA12222222228d8Ba445958a75a0704d566BF2C8` holds
   **19.698337700988775624 WETH**, `getProtocolFeesCollector().getFlashLoanFeePercentage() = 0` (0 bps
   fee), interface `flashLoan(IFlashLoanRecipient, IERC20[] tokens, uint256[] amounts, bytes)`.
   **Aave V3 Base Pool** `0xA238Dd80C259a72e81d7e4664a9801593F98d1c5` WETH aToken
   `0xd4a0e0b9149bcee3c920d2e00b5de09138fd8bb7` holds **20,983.397088234826 WETH**,
   `FLASHLOAN_PREMIUM_TOTAL()=5` (0.05% = 0.0000008817 WETH on 0.001763341 WETH). Borrowing
   0.001763341 WETH, unwrapping to ETH and calling `registerDomains` produces an **ERC-721 name
   NFT**, not ETH/WETH; there is no same-tx buyer/atomic marketplace settlement for this registry
   (Element floor is an off-chain signed listing ask with no bid/order book; no same-tx cash inflow).
   Repayment of principal + fee therefore cannot be made from the exploit output. Also the
   exact-expiry gate is **51.99–55.48 days away**, so a single-tx flashloan cannot wait for it.
2. **Acquisition-only flashloan:** borrow 0.001763 WETH to pay the fee leaves a WETH debt due in the
   same tx with only an NFT; no exit to repay. Capital is dust ($2.88) → self-funding trivial.
3. **LP/receipt/PT token flashloan:** **not applicable** — output is ERC-721 domain NFT (registry
   0x55B8…), no LP/receipt/PT token exists for name control, and the NFT has no lending/flash market.
4. **Flashloan + collateralized loop:** **not applicable** — no lender accepts ZNS name NFTs as
   collateral; no yield/revenue stream to service debt.
5. **Cross-chain / non-atomic variant:** target is Base; funding is ~$3 ETH via bridge/treasury;
   exact expiry requires waiting 51.99–55.48 days, so atomic impossible; best non-atomic funding is
   own ~$2.88 dust from ETH treasury.
6. **Final determination:** **impossible atomically** (non-fungible output, no same-tx exit/bid,
   plus >51-day exact-expiry time gate) and **unnecessary** (capital $2.88 << $500).
   `flashloan_feasible=false`, `flashloan_fee_usd=0`.

## 5. Minimum capital and loopability

- **All-in cost per name:** registration **0.001763341067285382 ETH** = **$2.846128** at Base
  Chainlink ETH/USD **$1,614.0542** (at pin feed `0x71041dddad3595F9CEd3DcCFBe3D1F4b0a16Bb70`,
  answer 161405420000, ts 1798676781; ZNS oracle $2,155 gives $3.80); gas measured 466,736 gas ×
  7,502,774 wei = 3,501,814,725,664 wei = $0.00565 L2 + L1 data fee upper bound ≤ $0.012;
  conservative total gas **$0.0323** (0.00002 ETH) → **all-in $2.878 per name**. Fits $500 easily.
- **4 active 1-char names:** 4 × ~$2.878 = **$11.51** all-in, but expiries are separate timestamps
  (4 separate txs).
- **Loopability:** **not a stream** — one-shot per expiry. You could attack many names across many
  expiries (all lengths cost the same flat 0.001763 ETH; thousands of active names expire over time)
  but every name must be sold; at the 0.002 ETH floor with 7% fees net is ~$0.124 each, so covering
  $5 needs ~40 successful sales to buyers — **no bids/24h volume exist**. Cumulative net at $0 exit:
  −$2.878 × N per name; no break-even without buyers. `loopable=false, loops=0`. Binding constraint:
  **no exit/demand**, not capital or timing.

## 6. Maximum profit and siblings

- **Optimized size / max extractable:** one name at expiry yields at most name control; **no
  observable exit**, realizable **$0**. Best-case if a buyer instantly paid the floor ask 0.002 ETH
  (with 7% fees) = **$0.1237 net/name** after cost+gas; even with 0% fees = **$0.3497/name**; all 4
  active 1-char names at separate expiries = **~$0.49** with fees (~$1.40 no fees) — below $5 and
  unsupported by actual demand/volume. Required sale price for $5 net single name: **0.0052485 ETH
  (~$8.47)** after 7% fees (0.004881 ETH ~$7.88 with no fees). Market risk: victim can renew before
  expiry (moves target); maintainer can `protectDomains`/pause/burn/upgrade.
- **Sibling table:**

| Target | Chain | Address | TVL/liquidity | Est. extractable | Status | Evidence |
|---|---|---|---|---|---|---|
| Base `.boss` 1-char j/t/h/7 | Base 8453 | registry `0x55B8…c152`, tokens 2845/3085/3190/3230 | Element floor listing 0.002 ETH; 24h sales/volume none; 0.2% listed | $0 realizable (~$0.12/name if floor bid existed) | REGISTERED, expiries 2027-02-21..24; exact-expiry bug live | `live_state_base_77432694.json`, `marketplace_evidence.json`, `fork_test.log` |
| Base expired/other names | Base | same registry | same flat 0.001763 ETH cost, 0 exit | $0 | 17 1-char EXPIRED (need maintainer burn +30d); 15 unregistered | `live_state_base_77432694.json` |
| BSC active `.cz` registry | BSC 56 | `0x7E2cf06f092c9f5CF5972eF021635b6c8e1c5bb2` | 0.00220022 BNB ($2.00 at oracle $909/BNB) | $0 | live, same logic, open, tokenID 6133; no demand/exit verified | `siblings_overlap.json` |
| Polygon active `.poly` registry | Polygon 137 | `0x8cCd9C0A9c084412416a85FD748c7f1e9b86442d` | 21.739 POL ($15 at oracle $0.69) | $0 | live, same logic, open, tokenID 1619; higher cost + no exit | `siblings_overlap.json` |
| Other 18 chains from recon | various | see `addresses/zns-connect.json` | not live re-queried this wave | $0 | same family, no marketplace demand noted | recon map |
| Overlap | — | — | — | — | only EX-420 in `pocs/INDEX.csv`; no prior EX-01..EX-416 report matches; EX-408 Namoshi different chain/contract/mechanism and also NO-GO no exit | grep + `siblings_overlap.json` |

- **Cap:** no buyer/order book; realizable capped at $0. **Overlap:** no duplicate; distinct from EX-408 (Namoshi, Citrea).

## 7. Timing, locks and maturity

- **Gate:** exact integer `block.timestamp == expirationDate` (equality). Four active 1-char
  boundaries: `j` **2027-02-21T00:18:19Z** (51.99 d from pin), `t` **2027-02-21T20:46:29Z**
  (52.85 d), `h` **2027-02-23T13:42:55Z** (54.55 d), `7` **2027-02-24T12:00:41Z** (55.48 d).
  Permissionless: anyone can call `registerDomains` at that timestamp; no oracle/keeper. Can target
  be manufactured? **No** — cannot warp Base time or force expiry; if victim renews before expiry,
  expiration shifts and attacker must retry at new boundary. Missed second → EXPIRED until maintainer
  burns after 30-day grace (not permissionless).
- **Locks >24h:** no funds locked; gate is 52+ days to expiry. No way to shorten/bypass exact
  timestamp; only wait.
- **Dated calendar (if it were economically viable):** T0 2026-12-31 00:28Z → wait 51.99 d →
  2027-02-21T00:18:19Z submit register in a block with timestamp==1803169099 for `j` (cost
  ~$2.88) → immediately own duplicate/canonical name → attempt resale on Element/OpenSea: **no
  observable buy order/volume**; at floor ask 0.002 ETH net ~$0.124 → no path to $5; **do not execute**.

## 8. Risk assessment

| Risk | Likelihood | Impact | Mitigation | Residual |
|---|---|---|---|---|
| Smart contract: owner/admin upgrades, pauses, `protectDomains`, burns, changes oracle/pricing | M | H | Preflight codehash/roles/paused/status; deployer EOA `0x2c02…4990` has admin+maintainer, no timelock; abort on mismatch | Owner can protect target or pause before expiry |
| Smart contract: exact timestamp missed / victim renews before expiry / `registerDomains` reverts | M | L | Base ~4.83 blk/s gives ~5 blocks per second; submit in expiry second via direct/private RPC; re-target on victim renewal; loss only gas (~$0.03) | A block producer could skip/reorder; one-second race |
| Market/liquidity: **no observable bid/buyer**; Element floor is listing ask 0.002 ETH, 24h sales/volume "-" | H | H | Count only observable bids; none exists → realizable $0; NO-GO; only revisit with documented buyer ≥~0.00525 ETH net/name | Private OTC buyer could exist but UNVERIFIED/uncounted |
| Market: registration fee USD cost changes with ETH; ZNS oracle stale ($2,155 vs market $1,614) | M | L | Live price read in preflight; fee 0.001763 ETH (~$2.85 market); flat for all lengths | Fee still tiny vs $500 |
| Execution: wrong chain/RPC, gas spike, nonce, failed tx at boundary | L | L | run.sh chain-id 8453/codehash/paused checks; submit boundary window guard; gas <$0.05 | Minimal |
| MEV/front-run: competitor/copycat registers same name at expiry | L | L | Centralized Base sequencer/no public mempool; private/direct RPC + priority fee; no cash exit makes race pointless | Copycat can take name; loss gas only |
| Bridge/funding: canonical Base bridge/Relay delay or failure; exact quote UNVERIFIED | M | L | Need only ~$3; fallback Relay/LI.FI/Stargate/CEX; residual stays on Base if bridge back uneconomic | Small dust loss |
| Regulatory/legal: hijacking third-party name / extortion / trademark; marketplace terms/KYC | H | H | NO-GO; do not broadcast without lawful buyer/legal advice; only registered name control at expiry | High: unauthorized takeover may be unlawful |
| Counterparty: admin/maintainer EOA centralized; Element marketplace off-chain settlement | M | M | Monitor roles/paused; no admin shortcut found from attacker; use only observable on-chain/off-chain bids | Admin can freeze/undo via protectDomains |
| Token behavior: ERC-721 dynamic metadata / malformed UTF-8 pricing bug not used; native ETH fee | L | L | Fork-tested exact 1-char registration; use standard ASCII label; value paid in native ETH | Standard ERC-721 quirks only |

- **Worst-case loss:** per name **$2.88** (registration $2.846 + gas ~$0.032); four names **~$11.51**; if tx reverts only gas (~$0.03). No locked funds, no principal beyond the fee. No upside unless a real buyer above ~$8.47 net exists.

## 9. Execution package

- **Files:** `broadcast/README.md`, `broadcast/foundry.toml`, `broadcast/src/EX420Expiry.s.sol`,
  `broadcast/test/EX420Fork.t.sol`, `broadcast/run.sh`, `broadcast/submit.sh`,
  `broadcast/unsigned_txs.json`; vendored `broadcast/lib/forge-std/` unlisted. Evidence in `evidence/`.
- **Exact commands/env (names only):**
  ```bash
  cd execution-campaign/reports/EX-420-zns-connect-expiry-duplicate/broadcast
  BASE_RPC_URL="<Base RPC>" ./run.sh --preflight
  BASE_RPC_URL="<Base RPC>" ./run.sh --dry-run          # fork at block 77432694; warps to expiry locally
  # NO-GO broadcast (do not run without verified buyer > cost+$5):
  export PRIVATE_KEY="<from env/keystore>"
  export CONFIRM_BROADCAST=YES_I_UNDERSTAND_EX420
  export ACKNOWLEDGE_NO_GO=YES_I_UNDERSTAND_EX420_NO_MARKET
  export BROADCAST_RPC_URL="<Base private/direct RPC>"
  BASE_RPC_URL="<Base RPC>" LABEL=t TARGET_TOKEN_ID=3085 ./submit.sh
  ```
- **Preflight/abort conditions:** chain id 8453; registry/oracle/gift codehash match pin; paused
  false; target REGISTERED (status 1); `priceToRegister(1)==1763341067285382`; broadcast requires
  `CONFIRM_BROADCAST=YES_I_UNDERSTAND_EX420` and `ACKNOWLEDGE_NO_GO=YES_I_UNDERSTAND_EX420_NO_MARKET`;
  script requires `block.timestamp <= expiry` and `expiry - block.timestamp <= 5s` (env
  `BOUNDARY_WINDOW`); `submit.sh` checks current unix within 120s before expiry.
- **Simulation evidence:** `evidence/fork_test.log` (6/6 PASS), `evidence/run_dryrun.log`
  (`dryrun_new_token_id 3492`, canonical owner attacker).
- **Private-mempool submission:** Base OP-stack sequencer; set `BROADCAST_RPC_URL` (own node or
  `https://base.merkle.io` / private route); no public L1-style mempool. Submit in the expiry second.
- **Rollback/exit plan:** if tx reverts at boundary, loss gas only; retry only if another active
  name boundary or victim renewal; if registered, you own canonical name but **no observable exit** —
  list on Element at ≥0.00525 ETH or abandon; worst case lose ~$2.88.

## 10. Verdict and reasoning

**NO-GO — `no_go` (confidence MEDIUM).** The on-chain bug is real, live, and fork-proven at fresh
Base block **77432694**: `checkDomainStatus` equality fallthrough lets anyone register a duplicate
1-char `.boss` name at its exact expiry and overwrite canonical `domainLookup` (earliest gate
`j` 2027-02-21T00:18:19Z, 51.99 d; `t` 2027-02-21T20:46:29Z; `h` 2027-02-23T13:42:55Z; `7`
2027-02-24T12:00:41Z). **Single blocking fact: no realizable exit.** Element shows floor listing
ask 0.002 ETH (~$3.23), 0.2% listed, 24h sales "-", 24h volume "-", total volume "-"; OpenSea
collection 404/invalid API; no observable bid/order for 1-char names. Registration costs $2.846
(market ETH $1,614.05; ZNS oracle $2,155 = $3.80) + ~$0.03 gas = **$2.878/name**; even an instant
sale at the ask after 7% fees nets **~$0.124/name** (all four ~$0.49 < $5); required sale price for
$5 net is **~0.00525 ETH (~$8.47)** per name, 2.6× the floor ask and with no buyers. Atomic
flashloan is impossible (non-fungible output/no same-tx exit + 52-day gate) and unnecessary ($2.88
dust). **What would flip the verdict:** an observable Element/OpenSea bid or verified buyer paying
≥~0.00525 ETH (~$8.47) net per name after fees (or a protocol-held/royalty cash stream claimable by
the NFT owner) — then it would become `maturity_gated` with the 2027-02-21..24 boundaries. Do not
broadcast this NO-GO package without such a buyer. Residual caveat for parent: Element offers API
required a key and token-3085 SSR asset was null; a private OTC buyer cannot be ruled out but is
UNVERIFIED and not counted.

## 11. Evidence index

- `evidence/live_state_base_77432694.json` — decoded pin state, roles, one-char scan, active targets.
- `evidence/raw_rpc_base_part1.json`, `evidence/raw_rpc_base_part2.json` — raw JSON-RPC calls/results.
- `evidence/code_hashes.json` — registry/oracle/gift keccak+size.
- `evidence/base_blocks_timestamps.json` — sampled Base block timestamps (4.83 blk/s, repeated seconds).
- `evidence/economics.json` — registration/gas/floor/fee arithmetic and required sale prices.
- `evidence/marketplace_evidence.json` — Element rendered floor/offer/volume data, OpenSea/ZNS docs.
- `evidence/flashloan_analysis.json` — Balancer/Aave Base WETH liquidity/fees and all hypotheses.
- `evidence/bridge_routes.json` — ETH→Base and Base→ETH routes, gas-token/fallbacks.
- `evidence/siblings_overlap.json` — Base active targets, BSC/Polygon live reads, other chains, overlap.
- `evidence/fork_test.log`, `evidence/run_dryrun.log` — fork/dry-run proof.
- `evidence/UNVERIFIED.md` — Element offers API/bid unobservable, OpenSea key invalid, other chains not all live-queried, future block schedule/bridge quotes/fees.
