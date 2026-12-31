# EX-418 — XANA — Ethereum

**Verdict:** NO-GO · **Category:** no_go
**Confidence:** HIGH · **State checked at:** 2026-12-31T00:28:47Z / Ethereum block 26746693 (0xd5e7379f95031ebca9a7674535c9ca8125763a062fa1e37c4cb68fb7b59f04a9)
**Dossier:** `extractables/conditional/EX-418-xana-wxeta-reinit.md` · **Broadcast package:** `broadcast/`

## 0. TL;DR

The bug is real and still live: `WXETA.initialize(uint256 max)` in facet
`0x3802a712d24EABCFD825FC4dd508aBc01E75753e` checks `require(!s.initialized)` but never sets
`s.initialized = true`. Through `WXetaDiamond` `0xf9670d8720b8b2150c380452328a53D243A3cbf2`
(selector `0xfe4b84df` is mapped live), any unprivileged address can call `initialize` repeatedly,
become `authorized`, set `_maxSupply = type(uint256).max`, and `mint` unlimited free WXETA.
At fresh pin 26746693 the only exit is the official Uniswap V2 WXETA/USDT pair
`0x36f650cE22C00308c0DE01915a7d86e8EB2ACFCf` holding **35,432 raw USDT = 0.035432 USDT** (WXETA
reserve stale at 2.828e32 raw vs actual 37,286,211.33 WXETA; `sync()` fixes it). The fresh fork
executes the whole path atomically and drains **35,430 raw USDT = $0.035395** (2 raw left).
That is 141× below the $5 GO floor, and live gas makes it worse: deployment gas 340,462 ×
663,774,934 wei = **$0.362816**; USDT→ETH exit ~150k gas = **$0.159848**; total cost **$0.522682**
→ **net −$0.487287**. Even at zero gas gross $0.0354 < $5; at the dossier pin's lower gas price
net is still −$0.1202. Not loopable and no latent on-chain venue (BSC sibling patched; bridge
initialized/authorized-only/dormant with 0 WXETA). **Verdict NO-GO (`no_go`); expected net now
−$0.487287; maximum gross $0.035395.**

## 1. Dossier re-derivation against live state

- **Protocol / chain:** XANA, Ethereum mainnet chain id 1. `WXetaDiamond` / WXETA token
  `0xf9670d8720b8b2150c380452328a53D243A3cbf2` (7,967 B, runtime keccak
  `0x885c34d6cabf87d84266da5a37bf763e246846713c273fbb8c0cbe49e3f558b0`), facet
  `0x3802a712d24EABCFD825FC4dd508aBc01E75753e` (3,904 B, keccak
  `0x430aec76de64371bed028a2da7aa84a9d45c05b6a92e03723188b0573f0f31f3`), official
  Uniswap V2 pair `0x36f650cE22C00308c0DE01915a7d86e8EB2ACFCf` (token0 USDT
  `0xdAC17F958D2ee523a2206206994597C13D831ec7`, token1 WXETA).
- **Fresh pin:** block **26746693** (2026-12-31T00:28:47Z), hash
  `0xd5e7379f95031ebca9a7674535c9ca8125763a062fa1e37c4cb68fb7b59f04a9`, baseFee 663,774,924
  wei, `eth_gasPrice` 663,774,934 wei (`evidence/raw_eth_state_pin.json`). Dossier pin was
  26745097 (2026-12-30T19:07:47Z); +1,596 blocks (~5.3 h).
- **Deployed source/behavior:** Etherscan-verified source for the facet
  (`evidence/source_wxe_facet_etherscan.json`) shows:
  `function initialize(uint256 max) public { WXETASTORAGE storage s = getWXETAStorage();
  require(!s.initialized, "WXETA: already initialized"); s._maxSupply = max; s.owner = msg.sender;
  s.authorized[msg.sender] = true; s.name = "Wrapped Xeta"; s.symbol = "WXETA"; s.decimals = 18; }`
  — no write to `s.initialized`. Live diamond `facets()` maps `0xfe4b84df` to the facet
  (`diamond.facetAddress.initialize = 0x3802...753e`); `eth_call initialize(type(uint256).max)`
  from `0x...dEaD` returns `0x` (success); `eth_call mint(0x...dEaD, 1e18)` reverts
  `WXETA: not authorized`.
- **Live state at pin (raw):** `totalSupply = maxSupply = 24,678,961,927.661346107663821659
  WXETA (24678961927661346107663821659)`; diamond `owner() = 0xccfe064d2f51e83b99c666c33091abdbe81344d8`;
  `authorized(0x...dEaD) = false`; `balanceOf(owner) = 24,628,745,323.624532560794226181 WXETA`;
  `balanceOf(pair) = 37,286,211.329561673435415 WXETA`; `balanceOf(bridge) = 0`;
  pair `getReserves() = (35432, 282845800487836574098610623557445, 1726854323)`;
  pair USDT balance = 35,432 raw; pair WXETA balance 37,286,211,329,561,673,435,415,000 raw.
- **Fresh fork proof (`evidence/forge_fresh_fork.log`):** 5/5 PASS. `test_pinned_state` matches
  code hashes/sizes, facet mapping, owner, supplies, reserves, balances. `test_exploit_reinitialize_mint_and_drain_usdt`
  PASS (gas 392,130): initialize → authorized true → mint 1e30 → `pair.sync()` → transfer 1e30
  → `swap` → attacker USDT 35,430 raw, pair left 2 raw. `test_drainer_constructor_atomic` PASS
  (gas 321,501): one-tx constructor drains 35,430 raw USDT. Negative controls:
  `test_negative_mint_without_init_reverts` PASS (`WXETA: not authorized`),
  `test_negative_bsc_sibling_selector_removed` PASS (BSC `facetAddress(0xfe4b84df)=0`;
  initialize reverts `DiamondBase: no facet found for function signature`).
- **Script dry-run (`evidence/broadcast_dryrun.log`):** preflight passes; DRY-RUN attacker USDT
  gain raw 35,430; pair USDT remaining raw 2; Forge estimates 340,462 gas, base fee 0.6884 gwei,
  max fee 1.3769 gwei, required 0.000468787 ETH (~$0.753 at $1605.45) — at the pin's live
  gasPrice 0.6638 gwei the cost is $0.3628.

### Dossier vs live reconciliation (`evidence/dossier_reconciliation.json`)

**Codehash error in dossier:** every hash in the dossier's `key_codehashes.json` (and the facet
hash quoted in the dossier table, `0xb7478e25...aea8ec`) does **not** match the live deployed
bytecode. Live keccak of `eth_getCode` at both dossier pin 26745097 and fresh pin 26746693:

| Contract | Dossier hash | Live hash (pin + latest) | Size |
|---|---|---|---|
| WXetaDiamond | `0xa83546ff...9fab72` | `0x885c34d6cabf87d84266da5a37bf763e246846713c273fbb8c0cbe49e3f558b0` | 7,967 B (matches) |
| WXETA facet | `0xb7478e25...aea8ec` | `0x430aec76de64371bed028a2da7aa84a9d45c05b6a92e03723188b0573f0f31f3` | 3,904 B (matches) |
| WXETA/USDT pair | `0x8b5db55f...ba63b4` | `0x5b83bdbcc56b2e630f2807bbadd2b0c21619108066b92a58de081261089e9ce5` | 11,293 B (matches) |
| XanaBridgeDiamond | `0xba5dcc4b...c6f9ae` | `0x49431a4a59152d3f26a0ea75574b96faf77dcf09cb0d0267be32e905042f4d0d` | 7,967 B (matches) |
| XANABridgeFacet | `0x16bad8e3...c933f215` | `0x228d8b8a71a3bb20038b1c82d2d5d35453b80d518f86c28e588bfefda22e105a` | 3,450 B (matches) |

Sizes, verified source, live `initialize`/`mint` behavior and fork results confirm the
vulnerable code is unchanged; the dossier hashes are irreproducible and must not be used for
preflight (our script pins the live hashes).

Other reconciliation:

| Item | Dossier | Live at 26746693 | Difference |
|---|---|---|---|
| totalSupply / maxSupply | 24678961927661346107663821659 both | same | match |
| pair reserves / balances | (35432, 282845800487836574098610623557445); pair WXETA 37286211329561673435415000 | identical | match |
| exploit output | 35,430 raw USDT | 35,430 raw USDT (2 raw left) | match |
| gas | 383,975 gas; gas price 197,555,527 wei; $0.11812 at ETH $1556.61 | direct fork 392,130; constructor 321,501 test / 340,462 script est; gasPrice 663,774,934 wei; ETH $1605.45; attack $0.36282 + exit $0.15985 | gas price 3.36× higher; net −$0.487 vs −$0.08269 |
| WXETA price/exit | dust pair; no other exit | pair 35,432 raw USDT; no other DEX pool (factory scans + DexScreener null + GeckoTerminal only this pair) | match |
| bridge last activity | Dec 2024 | Etherscan txlist last functional release 2024-12-23; ownership transfer/accept 2025-02-10/12; no deposit/release after Dec 2024 | admin ownership tx Feb 2025; functional activity still ended Dec 2024 |
| bridge security | initialized, release onlyAuthorized | live initialize reverts `already initialized`; wxeta = diamond; WXETA balance 0; minDeposit 100 WXETA, maxDeposit 100,125 WXETA | match |
| owner WXETA | 24,628,745,323.624535 | 24,628,745,323.624532560794226181 | tiny rounding/dust difference |
| BSC sibling | same facet code; selector absent; totalSupply 991,509,760.4211457; pair 0.076517 BUSD | facet hash `0x430a...` identical; `facetAddress(0xfe4b84df)=0`; initialize reverts no facet; totalSupply 991,509,760.421145584402383696; BUSD reserve 76,517,291,542,469,853 raw = 0.076517291542469853 | match |
| Economics | net −$0.08269 | gross $0.035395; net −$0.487287 fresh (−$0.12018 at dossier gas price) | dossier omitted USDT→ETH exit swap cost and used lower gas price |

**Dossier corrections:** (1) all codehashes in `key_codehashes.json`/prose are wrong; live
hashes are in the table above and pinned in the script. (2) Bridge had ownership txs in Feb 2025
after Dec 2024 functional activity. (3) Net at fresh gas/exit is −$0.487, not −$0.083. The
bug, addresses, supply/reserve values, BSC patch and dust-liquidity conclusion are confirmed.

## 2. Cross-chain funding and repatriation (ETH treasury)

- **ETH → target chain:** Ethereum mainnet **is** the treasury chain. No bridge is needed or
  used; gas is native ETH on Ethereum. If treasury funds were on another chain, bridge to
  Ethereum via canonical/Relay (fee > entire $0.0354 gross; not economical). Gas-token
  acquisition is trivial (native ETH on mainnet).
- **Target chain → ETH:** profit is USDT on Ethereum already. To convert to ETH: swap USDT →
  WETH via the deep Uniswap V3 **WETH/USDT 0.05%** pool
  `0x11b815efB8f581194ae79006d24E0d814B7697F6` (live at pin: token0 WETH, token1 USDT, fee 500,
  liquidity 1.1411e18, balances **7,923,848.117597 USDT / 4,276.930930007056660227 WETH**),
  then unwrap WETH to native ETH. 5 bps pool fee on $0.035395 = $0.0000177; estimated swap+unwrap
  gas 150,000 × 663,774,934 wei = 99,566,240,100,000 wei = **$0.159848** (pool price impact
  <0.01 bps). **Total exit cost $0.159866 > $0.035395 gross**; net after exit is negative.
  Fallback: keep USDT as treasury asset (already Ethereum, canonical stablecoin) or swap via
  Curve/1inch; gas still > value. No bridge contract involved.
- **All-in numbers (`evidence/economics.json`):** gross 35,430 raw = 0.035430 USDT × $0.999 =
  **$0.03539457**; attack deployment gas 340,462 × 663,774,934 wei = 225,990,141,579,508 wei =
  **$0.36281559**; exit gas estimate **$0.15984849**; pool fee **$0.00001770**; total cost
  **$0.52268178**; **net −$0.48728721**. At the dossier pin gas price 197,555,527 wei: attack
  $0.107983 + exit $0.047575 + fee $0.000018 → **net −$0.120181** (still negative). At zero gas
  gross $0.0354 is still 141× below the $5 floor.

## 3. Private mempool / front-running

Ethereum mainnet has a public mempool; never broadcast this to a public RPC. The package's
`run.sh --broadcast` defaults to **Flashbots Protect `REDACTED`**
(`PRIVATE_MEMPOOL_RPC` override). Exact submission options:

- Flashbots Protect: `forge script script/XetaExploit.s.sol:XetaExploit --rpc-url REDACTED --broadcast -vv`
  (variants `REDACTED/fast` — shares with all builders; `?hint=hash` max privacy).
- MEV Blocker: `https://rpc.mevblocker.io` (or `/fast`, `/noreverts`, `/fullprivacy`).
- bloXroute Protect: `https://eth-protect.rpc.blxrbdn.com`; Titan/Merkle builders via their
  RPCs. Never use `https://ethereum-rpc.publicnode.com` for broadcast.

Copycat analysis: `initialize` is permissionless and **repeatable** — it never sets the flag and
does not clear prior `authorized` entries. A searcher who sees the transaction can initialize
themselves, become authorized, mint, sync and drain the 35,430 raw USDT first. The atomic
constructor still leaves a first-caller race for the pair's USDT; value at risk is only $0.035,
worst-case loss is gas (~$0.36–$0.75), and preflight aborts if the pair USDT is already 0.

## 4. Flashloan feasibility

Evidence: `evidence/flashloan_hypotheses.json`, live reads in `evidence/raw_eth_state_pin.json`,
fork log.

- **Required principal:** **zero token principal.** The attacker mints WXETA free via the bug;
  only native ETH gas is required (~$0.36 attack, ~$0.52 with exit). Gas is charged upfront from
  the sender's ETH balance and cannot be flashloaned/repaid atomically; borrowing USDT cannot
  increase the pair's 0.035432 USDT exit cap.
- **Hypothesis 1 — atomic flashloan of required asset:** required asset is gas/WXETA; no lender
  needed. Live probes at pin: Aave V3 Ethereum Pool `0x87870Bca3F3fD6335C3F4ce8392D69350B4fa4E2`
  `getConfiguration(WXETA) = 0` (no WXETA reserve); `FLASHLOAN_PREMIUM_TOTAL() = 5` bps;
  Balancer V2 Vault `0xBA12222222228d8Ba445958a75a0704d566BF2C8` WXETA balance **0** (USDT
  balance 75,434.309441); Morpho Blue `0xBBBBBbbBBb9cC5e90e3b3Af64bdAF62C37EEFFCb` WXETA balance
  **0** (USDT 40,412,072.898327). No WXETA flashloan inventory exists, and WXETA is free to
  mint anyway, so even if an inventory existed it would not add value.
- **Hypothesis 2 — acquisition-only flashloan:** nothing must be acquired (free mint; pair sync
  is permissionless); no borrowed asset needed. Borrowing WETH/USDT to pay gas is impossible
  (gas upfront; repayment would leave deficit).
- **Hypothesis 3 — LP/receipt/PT token flashloan:** not applicable. No receipt/PT token is
  staked; pair LP token has no lending market and cannot exceed the 35,432 raw USDT reserve.
- **Hypothesis 4 — flashloan + collateralized loop:** not applicable. WXETA has no Aave reserve,
  no Balancer/Morpho inventory, and no market/oracle; unlimited mint would collapse any
  collateral value. No loop/collateral path.
- **Hypothesis 5 — cross-chain / non-atomic variant:** exploit is already atomic in one
  constructor tx. BSC sibling `0x05c2dD9cf547C6cCCF91245346E6E1BC9926cae7` has identical
  diamond/facet bytecode (`0x885c...` / `0x430a...`) but selector `0xfe4b84df` is **not mapped**
  (`facetAddress=0`; initialize reverts `DiamondBase: no facet found`) and its pair
  `0xf5a32e5e54a771b9d3c853143db74449b721c03b` holds only 0.076517 BUSD (10,722.97 WXETA /
  0.0765172915 BUSD). Ethereum `XanaBridgeDiamond` `0x86108e...b181` is initialized (re-init
  reverts `already initialized`), holds **0 WXETA**, `wxeta()` points to the diamond, `release`
  is `onlyAuthorized`; last functional deposit/release was 2024-12-23 (Etherscan txlist; ownership
  transfer/accept Feb 2025). No bridge/relayer on-chain route.

**Final determination: unnecessary (zero token principal; gas-only) and impossible for gas to
be flashloaned atomically.** `verdict.json`: `flashloan_feasible=false`, fee $0.

## 5. Minimum capital and loopability

- **Minimum capital:** **$0.522682** all-in (attack gas $0.362816 + USDT→ETH exit gas $0.159848
  + pool fee $0.000018), zero token principal; fits under the $500 wallet budget. Attack-only
  execution requires $0.362816 ETH; Forge max-fee estimate requires $0.753. At dossier gas price
  total ~$0.1556.
- **Loopability: NOT loopable / no time-accruing stream.** Binding constraint is the pair's
  35,432 raw USDT reserve, which the swap drains to 2 raw in one tx (`swap(35430,0)`). Repeated
  `initialize`/`mint` calls mint more worthless WXETA but there is no USDT left to exit and no
  other venue. No epochs, rewards, referrals, vesting, compounding or reinvestment. Cumulative
  profit is capped at **$0.035395 gross** forever; net after gas is negative. Break-even requires
  USDT gross > gas; at fresh gas $0.5227, that would require ≥ $0.5227 in the pair (14.8× current
  liquidity); reaching $5 requires pair/liquidity USDT ≥ ~$5.52 (plus gas), which does not exist.
  No maturity date; immediate one-shot.

## 6. Maximum profit and siblings

- **Optimized size:** mint 1e30 WXETA (enough to push pair ratio arbitrarily), `sync()`, transfer
  all to pair, `swap(amountOut,0)` where `amountOut = (1e30*997*r0)/(r1*1000 + 1e30*997)`. With
  post-sync r0=35,432, r1=37,286,211,329,561,673,435,415,000, integer formula yields **35,430
  raw USDT** (2 raw remains due to V2 invariant). Larger mint cannot exceed r0-2. Max gross
  **$0.03539457**; max net after gas **−$0.487287**; realizable value is $0.0354 gross, zero
  net economic profit.
- **Exit venues scan (`evidence/exit_venues_onchain.json`, `exit_liquidity_dexscreener.json`,
  `exit_liquidity_geckoterminal.json`):** only pair `0x36f6...cFcf` (Uniswap V2 USDT). No
  Uniswap V2 pair against WETH/USDC/DAI/WBTC or Sushi/Shiba pairs; no Uniswap V3 pool in any of
  5 quote assets × 4 fee tiers (100/500/3000/10000). DexScreener `pairs=null`; GeckoTerminal
  returns only the same WXETA/USDT pair. USDT→ETH exit pool is deep (7.92M USDT / 4,276.9 WETH),
  but the amount is dust.
- **Sibling table (`evidence/siblings_overlap.json`, `evidence/multichain_code_scan.json`):**

| Target | Chain | Address | TVL / liquidity | Est. extractable | Status / evidence |
|---|---|---|---|---|---|
| WXetaDiamond + facet (this finding) | Ethereum | 0xf9670d...cbf2 / 0x3802a7...753e | 35,432 raw USDT ($0.0354) official pair | $0.035395 gross | LIVE unprivileged reinit/mint; one-shot dust; raw_eth_state_pin.json, fork log |
| BSC WXetaDiamond (same facet code) | BSC | 0x05c2dD...cae7; pair 0xf5a32e...c03b | totalSupply 991,509,760.42114558 WXETA; pair 10,722.97 WXETA / 0.076517 BUSD | $0.0764 gross but unreachable | PATCHED: selector 0xfe4b84df unmapped; initialize reverts; pair dust |
| XanaBridgeDiamond / facet | Ethereum | 0x86108e...b181 / 0x15b368...c222 | 0 WXETA held; initialized | $0 | initialize reverts already initialized; release onlyAuthorized; last functional deposit/release 2024-12-23; ownership Feb 2025 |
| XETA BridgeLock / Safes / vestings | Avalanche | BridgeLock 0xd0e27F...; Safe 0xBa4b...; Safe 0x23D1...; XetaVesting 0x214585... | BridgeLock 663,246,694.72 XETA; Safe 1.01B XETA; Safe 6.24M XETA; vesting 4.875B old XETA (legacy 0x248040...) | $0 | No WXETA reinit; owner/threshold gated release/withdraw; legacy token separate; no unprivileged path found |
| Same WXetaDiamond/facet addresses on other EVM chains | Base/Arb/Optimism/Polygon/Avax/Fantom | 0xf9670d... / 0x3802... | 0 code | $0 | not deployed (multichain_code_scan.json) |
| Duplicate/overlap check | all | 435 pocs/INDEX.csv + 416 prior EX reports | n/a | $0 | only EX-418 matches XANA/WXETA; no prior EX-* report overlap; do not double-count |

**Cap:** pair USDT reserve $0.0354; no other market; BSC patched; bridge inactive/authorized-only;
gas exceeds value. No sibling GO.

## 7. Timing, locks and maturity

No gate, oracle, epoch, keeper, victim or locked funds: `initialize`→`mint`→`sync`→`transfer`→
`swap` executes atomically in one deployment/block at any time. `initialize` can be called
repeatedly; even if another caller re-initializes first, `authorized[attacker]` would not persist
unless attacker calls initialize themselves, which always succeeds while the facet is mapped.
No maturity/lock (>24h) exists; maturity date **N/A**. Only owner/upgrade action (`diamondCut`
to replace facet or remove selector) could fix it; owner `0xccfe...44d8` (Ownable diamond) has not
done so; preflight aborts if selector mapping/codehash/pair liquidity changes. T0 execution
calendar: single tx, confirmed next block; immediate exit USDT→ETH (uneconomic).

## 8. Risk assessment

| Risk | Likelihood | Impact | Mitigation | Residual |
|---|---|---|---|---|
| Smart contract: owner diamondCut removes facet/selector or pauses; source upgrade | L | H | Preflight checks code sizes/hashes and `facetAddress(0xfe4b84df)==FACET`; execute quickly | Owner can patch before inclusion; tx reverts, gas lost |
| Market/exit: USDT pair drained by copycat or reserves move; only $0.0354 exists | H | H | Preflight `USDT.balanceOf(pair)>0`; atomic constructor; private mempool | Copycat drains 35,430 raw USDT first; attacker loses gas |
| Execution: RPC timeout/nonce/gas spike; Forge max-fee 1.38 gwei doubles gas cost | M | L | Dry-run simulation; private RPC; gas cost capped by reverting tx; NO-GO avoids spend | Gas loss $0.36–$0.75 if attempted |
| MEV/front-running: permissionless repeatable initialize seen in public mempool | H | H | Flashbots Protect / MEV Blocker / bloXroute private submission; single atomic tx | Builder/relay trust; copycat can still call initialize first |
| Bridge: Xana bridge relayer dormant; any reactivation is off-chain authorized-only | L | M | Bridge initialized and holds 0 WXETA; no on-chain release path; re-init reverts | External relayer reactivation would be a new, unverified venue |
| Regulatory/legal: exploiting token bug, unilateral mint/burn, CEX listing unknown | L | M | Read-only package; user legal review; no KYC on-chain | Off-chain CEX deposit could be frozen; not an executable on-chain exit |
| Counterparty/admin: diamond owner 0xccfe... can replace facets or call owner functions; WXETA owner key | L | H | Preflight hashes/facet mapping; owner is not needed by attack; monitor | Admin patch front-runs tx |
| Token behavior: unbounded mint/burn; stale pair reserve1 (2.828e32) vs actual 37.29M | M | L | Attack calls `pair.sync()` first; verified source; WXETA standard 18 decimals | `sync()` is permissionless; any actor can reset reserves (does not add value) |

**Worst-case loss:** gas only — $0.3628 at pin gasPrice (attack deploy) or $0.7526 at Forge
max-fee estimate; no principal at risk (zero token principal; constructor atomic reverts on any
failure so no USDT/WXETA state persists). If direct-call steps 3–5 are split across txs, a
front-runner can steal the pair's $0.035 USDT; the preferred constructor avoids this. No bridge
or locked collateral exposure.

## 9. Execution package

Files under `broadcast/`:

- `script/XetaExploit.s.sol` — `XetaDrainer` atomic constructor (initialize → mint 1e30 →
  pair.sync → transfer → swap to deployer EOA) + `XetaExploit` Foundry script with preflight
  (chain 1, code sizes/hashes `0x885c...` / `0x430a...`, facet mapping, pair tokens, pair USDT>0,
  totalSupply==maxSupply). Live branch uses `vm.startBroadcast(PRIVATE_KEY)`; dry-run uses
  `vm.startBroadcast(attacker)` with `vm.deal` only.
- `test/WXetaFreshFork.t.sol` — five fork tests PASS: pinned state, direct exploit (35,430 raw
  USDT), atomic constructor, mint-before-init revert, BSC sibling selector absence.
- `run.sh` / `submit.sh` — default `--dry-run`; `--broadcast` requires `CONFIRM_BROADCAST=YES`
  and `PRIVATE_KEY`, chain-id 1 check, default broadcast RPC Flashbots Protect
  `REDACTED` (override `PRIVATE_MEMPOOL_RPC`).
- `unsigned_txs.json` — unsigned 5-step direct-call calldata (preferred path is constructor).
- `README.md` — commands, env names, addresses, explorer links, abort conditions, rollback.
- `lib/forge-std/` — vendored unmodified Foundry library (not authored; unlisted).

Exact commands:

```bash
cd execution-campaign/reports/EX-418-xana-wxeta-reinit/broadcast
ETH_RPC=https://ethereum-rpc.publicnode.com FORK_BLOCK=26746693 ./run.sh --dry-run
# Fork test needs archive-capable RPC for the pin (use env ETH_RPC):
# ETH_RPC="<ethereum archive rpc>" BSC_RPC=https://bsc-rpc.publicnode.com PINNED_BLOCK=26746693 \
#   forge test --match-path test/WXetaFreshFork.t.sol -vv
# Broadcast only after explicit decision (NO-GO):
# export PRIVATE_KEY (env only), CONFIRM_BROADCAST=YES; ./submit.sh
```

Preflight/abort: wrong chain, diamond/facet code size or hash mismatch, facet selector not mapped
to facet, pair token order changed, pair USDT == 0 (already drained), totalSupply != maxSupply,
broadcast attacker ETH balance 0; constructor requires valid `amountOut < reserve0`. Private
mempool submission via `PRIVATE_MEMPOOL_RPC` (default Flashbots Protect
`REDACTED`; alternatives MEV Blocker `https://rpc.mevblocker.io`, bloXroute
`https://eth-protect.rpc.blxrbdn.com`). Rollback: constructor is atomic — any revert leaves no
minted WXETA and no moved USDT; only gas is lost. Do not execute the direct-call steps 3–5
separately. Exit USDT→ETH via Uniswap V3 pool `0x11b8...97F6` (uneconomic).

## 10. Verdict and reasoning

**NO-GO (`no_go`).** Decisive verified blockers:
1. **Hard <$5 cap:** only exit is the official pair with 35,432 raw USDT; maximum output 35,430
   raw = **$0.035395** (141× below $5). No other DEX pool/V3/Sushi/Curve/marketplace exit
   (factory scans, DexScreener, GeckoTerminal). Realizable USDT = $0.0354 gross; net negative.
2. **All-in net negative:** fresh deployment gas 340,462 × 663,774,934 wei = $0.362816;
   USDT→ETH exit ~$0.159866; **net −$0.487287**. Even at zero gas gross $0.0354 < $5; at the
   dossier pin gas price net is still −$0.1202.
3. **Not loopable/time-accruing:** pair USDT drains to 2 raw in one tx; repeated mints produce
   worthless WXETA with no exit; cumulative profit capped at $0.0354 forever; no epochs/rewards/
   vesting/referral.
4. **No latent live venue:** BSC sibling patched (selector unmapped, BUSD dust 0.0765); bridge
   initialized, 0 WXETA, release onlyAuthorized, last functional activity Dec 2024; no on-chain
   CEX/bridge route. Off-chain CEX listing status is UNVERIFIED and not executable on-chain.

What would change the verdict: new on-chain WXETA liquidity/exit venue with >~$0.52 USDT depth
(break-even vs fresh gas) or >~$5.52 for GO floor, or bridge relayer reactivation with real
payout liquidity; or owner upgrading/removing the vulnerable facet (fixes it, negative). Residual
caveat: verified source/codehashes are live-pinned; off-chain CEX/relayer external status not
verifiable on-chain.

## 11. Evidence index

- `evidence/raw_eth_state_pin.json` — raw pin 26746693 header/code/calls, BSC sibling state, prices.
- `evidence/collect_live_state.py` — reproducible read-only collector (env `ETH_RPC`, optional `PINNED_BLOCK`).
- `evidence/facet_runtime_code.hex` — runtime bytecode of WXETA facet.
- `evidence/source_wxe_facet_etherscan.json` — Etherscan-verified WXETA facet source (missing `s.initialized = true`).
- `evidence/exit_venues_onchain.json`, `evidence/exit_liquidity_dexscreener.json`,
  `evidence/exit_liquidity_geckoterminal.json`, `evidence/collect_exit_venues.py` — exit venue scan.
- `evidence/usdt_exit_probe.json` — Uniswap V3 WETH/USDT 0.05% pool live balances.
- `evidence/prices_defillama.json` — ETH $1605.4487, USDT $0.999 at pin.
- `evidence/etherscan_bridge_txlist.json`, `evidence/etherscan_diamond_txlist.json` — bridge/diamond history.
- `evidence/economics.json`, `evidence/calculate_economics.py` — full arithmetic.
- `evidence/forge_fresh_fork.log` — 5/5 fresh-fork tests PASS.
- `evidence/broadcast_dryrun.log` — script preflight/dry-run (USDT gain 35430, pair remaining 2; 340,462 gas estimate).
- `evidence/flashloan_hypotheses.json` — H1–H5 provider reads and determination.
- `evidence/negative_controls.json`, `evidence/multichain_code_scan.json`.
- `evidence/siblings_overlap.json`, `evidence/dossier_reconciliation.json`,
  `evidence/duplicate_overlap_check.json`, `evidence/unverified_notes.json`.
- **UNVERIFIED:** off-chain CEX listing/deposit acceptance (CoinGecko contract query `coin not
  found`; DexScreener no pairs); bridge relayer external status (on-chain bridge dormant with 0
  WXETA); exact gas next block and exact exit swap gas (estimates; both far below $5 and
  negative). Details in `evidence/unverified_notes.json`; none changes the NO-GO.
