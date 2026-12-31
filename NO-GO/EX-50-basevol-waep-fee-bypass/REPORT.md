# EX-50 — BaseVol — Base mainnet

**Verdict:** NO-GO · **Category:** `no_go`
**Confidence:** HIGH · **State checked at:** 2026-12-22T00:26:15Z (Base block 73544000)
**Dossier:** `extractables/conditional/EX-50-basevol-waep-fee-bypass.md` · **Broadcast package:** `broadcast/`

## 0. TL;DR

The WAEP/fresh-controller performance-fee bypass still exists in the live deployed
`VaultCoreFacet` (`0x34d0...`) / `SettlementFacet` (`0x31B2...`): `requestRedeem` accepts
an arbitrary controller, and settlement computes a 20% performance fee from
`userPerformanceData[controller]`; a never-deposited controller has `waep=0` → fee 0
(historical pin-47M fork reproduced 49.1568 USDC avoided on 1,000 shares). But at live
block **73,544,000** the Under101 vault has not settled since epoch **359**
(2026-06-26T08:01:13Z; **178.68 days / 179 epochs ago**). `onRoundSettled` is
`onlyKeeper`, the keeper `0x38B3...` is an EOA, and even the keeper's `eth_call` reverts
with `StrategyLiquidityRequestFailed: Withdraw from ClearingHouse failed` because
ClearingHouse holds 243.95 USDC against 1,287.71 USDC recorded for Under101's
BaseVolManager (4 BVMs total claims 2,475.88 USDC). Calling `requestRedeem` burns
shares into an unprocessable request; the only value is **holder-only fee avoidance**
(24.66 USDC on PoC holder, 740.86 USDC on owner Safe = 765.52 USDC known two; not
attacker-extractable), no shares are permissionlessly acquirable (no DEX pools; deposit
minting requires settlement). **Expected attacker net now = $0; max = $0. NO-GO.**

## 1. Dossier re-derivation against live state

**Pinned block:** Base mainnet block **73,544,000** (hash
`0xc98da3ea3da63d03fffb54ee390070d69f79e4ef72992e88b10084ba166657ca`, timestamp
`1797899175` = 2026-12-22T00:26:15Z, baseFeePerGas `5,005,697` wei = 0.005006 gwei,
gasLimit 40,000,000; chain ID 8453; live head 73,552,704 during packaging,
`evidence/liveness.json`).

**Addresses / code (live at pin, `evidence/code_hashes.*`, `evidence/rpc_reads.json`):**

| Role | Address | Live evidence |
|---|---|---|
| Under101 vault diamond | `0x82b394c5d4eaC1b9755Eb33bF70AD6D08B2d59f4` | codehash `0x8de949b3e3ec176202b419bb2191e5a49c7f6267725c1a55dd8381681fe7a0ad`; `totalSupply=16,754,000,892`; `totalAssets=18,819,760,401`; `convertToAssets(1e6)=1,123,299`; `paused=false`; `entryCost=0`; `exitCost=1,000,000`; `performanceFee=0.2e18`; `managementFee=0.02e18`; `hurdleRate=0` |
| VaultCoreFacet | `0x34d0639958d6ba009f6C870A2BC7c94217045E45` | codehash `0x6feaf736...c1cfb`; verified source downloaded (`evidence/VaultCoreFacet_0x34d0.sol`) |
| SettlementFacet | `0x31B2BF6215Cd0bf4764B64dc6ECf87c3392861d8` | codehash `0x56a4e0af...9b6b`; verified source (`evidence/SettlementFacet_0x31b2.sol`) |
| Dossier-listed facets | Genesis core `0x38bBe286...`/settle `0xc000...`; HighVol `0x03C7...`/`0x0A6C...`; 99Over `0x083F...`/`0xb91a...`; Under101 `0x34d0...`/`0x31B2...` | all four vaults still use the dossier's VaultCoreFacet/SettlementFacet addresses; live Under101 diamond has 9 facets including newer View/Admin/Init facets (`evidence/facets.txt`) |
| USDC | `0x833589fCD6eDb6E08f4c7C32D4f71b54bdA02913` | vault idle 4.934415 USDC; feeRecipient `0x842B...` 0.000132 USDC; ClearingHouse 243.948749 USDC |
| Strategy (Under101) | `0x0033AC4970eE02a5085Cfe4801cB28438b9F8735` | EIP-1967 impl `0xc1c847...` GenesisStrategy; withdrawable BaseVol 1,287.713378 USDC; Morpho assets 17,527.112608 USDC; total AUM 18,814.84 USDC; operator = keeper EOA |
| ClearingHouse | `0xa57c9bD31d58b487A2934A4b74C00BA7Ae89646C` | impl `0xc8697d...`; USDC balance 243.948749; userBalances(BVM `0xe912...`) 1,287.713378; sum 4 BVM userBalances 2,475.882504; BVM not in `getOperators()` |
| BaseVol Core / epoch | `0x5B2eA3A959b525f95F80F29C0C52Cd9cC925DB74` | `currentEpoch()=538` for all 4 vaults |
| Keeper EOA | `0x38B3Ed1018AEf0590D0fBf54a2fe3C2c78F99e5a` | empty code, sole keeper on all 4 vaults |

**Live bug path (verified source in evidence):**
1. `VaultCoreFacet.requestRedeem(shares, controller, owner)` (lines 208–246): burns
   `shares` from `owner`, records `userEpochRedeemShares[controller][epoch]`, adds
   `controller` to `epochRedeemUsers[epoch]`. No constraint that `controller == owner`
   or that controller has performance history.
2. `SettlementFacet._autoProcessUserRedeem(user = controller, epoch)` calls
   `_calculateAndChargePerformanceFee(user, claimableShares, roundData.sharePrice)`.
3. Live `SettlementFacet._calculateAndChargePerformanceFee` (lines 644–682): if
   `userData.waep == 0 || currentSharePrice <= userData.waep`, returns 0; for a fresh
   controller `waep=0` → performance fee 0; only the fixed 1 USDC exit cost is charged,
   full gross minus 1 USDC is transferred to `controller`.
4. Secondary defect still present in live VaultCoreFacet `_calculateAndChargePerformanceFee`
   (line ~976): `userData.totalShares = s.balances[user] - withdrawShares` can underflow
   for full manual redeem; DoS only, not needed for bypass.

**Live state reads (raw `evidence/rpc_reads.json`, block 73544000):**
- `getCurrentEpoch()=538`; `roundData(538)` = all zero, `isSettled=false`.
- `roundData(359)` `sharePrice=1,079,694`, `isSettled=true`, timestamp `1,782,460,873`
  (2026-06-26T08:01:13Z). `settlement_history.json` scans epochs 350–538 for all four
  vaults: max settled epoch Under101/Genesis/99Over = **359**, HighVol = **360**
  (2026-06-27T08:01:05Z); **zero settlements in epochs 361–538** (178 epochs).
- Holder `0x2Dd22Fe17994341a2021442B293CF3bEc2b7C12a`: shares `1,000,000,000` (1,000),
  WAEP `1,000,000` (1.0 USDC), lastUpdate 1767168083. At live price 1.123299 USDC:
  gross `1,123.299` USDC; unrealized profit `123.299` USDC; normal 20% performance fee
  **24.6598 USDC**; bypass net `1,122.299` USDC vs control net `1,097.6392` USDC.
- Largest holder `0xfc48F475E7296c9e645311B85F8F2bcb64BD8fbd` (owner Safe):
  shares `12,645,178,694` (12,645.178694; 75.48% of supply), WAEP `830,356`
  (0.830356 USDC); unrealized profit `3,704.3166` USDC; performance fee at risk
  **740.8633 USDC**.
- `onRoundSettled(538)` from arbitrary `0x...bEEF` → revert `SettlementFacet: Only keeper`.
- `onRoundSettled(538)` from keeper EOA `0x38B3...` → revert
  `StrategyLiquidityRequestFailed: Withdraw from ClearingHouse failed`.
- Direct `strategy.withdrawAllStrategyAssetsForSettlement()` from vault → revert
  `Withdraw from ClearingHouse failed`.
- ClearingHouse USDC 243.948749 vs Under101 BVM claim 1,287.713378 → shortfall
  **1,043.764629 USDC** (4 BVM claims 2,475.882504 → shortfall 2,231.933755).

**Fork evidence:**
- Live fork block **73,544,000** (`evidence/live_fork_test.log`, 3/3 pass):
  - `requestRedeem(1e9, FRESH, HOLDER)` succeeds (request epoch 538, shares burned,
    pending fresh 1e9, claimable fresh 0, fresh WAEP 0, fresh USDC 0).
  - negative controls: non-keeper settle reverts Only keeper; keeper settle reverts
    `StrategyLiquidityRequestFailed: Withdraw from ClearingHouse failed`; direct strategy
    withdraw reverts `Withdraw from ClearingHouse failed`; CH USDC < BVM claim.
- Historical fork block **47,000,000** independently rerun from scratch
  (`evidence/historical_pin47000000.log`, Tenderly archive; 2/2 pass):
  holder 1,000 shares WAEP 1.0, price 1.245784; gross 1,245.784 USDC; control
  performance fee 49.1568 USDC (fee recipient delta 50.1568 incl. exit); bypass fee 0
  (fee recipient delta 1.0 exit only); net to fresh controller 1,244.784 USDC;
  avoided fee **49.1568 USDC**. (This proves the code defect historically; live state
  has moved on and settlement is frozen.)

**Difference table (dossier vs live):**

| Claim | Dossier (block 47,000,000 unless noted) | Live (block 73,544,000) | Difference |
|---|---|---|---|
| Vault totalSupply / totalAssets / price | 17,207,602,765 / 21,436,963,258 / 1.245784 | 16,754,000,892 / 18,819,760,401 / 1.123299 | supply -2.64%, assets -12.2%, price -9.83% |
| Current epoch | 340 | 538 | +198 epochs |
| Last settled epoch | not stated (settlement worked in PoC) | Under101/Genesis/99Over 359 (2026-06-26), HighVol 360 (2026-06-27) | **settlement frozen 178.68 days, 179-epoch gap** |
| PoC holder shares/WAEP | 1,000 / 1.0 | 1,000 / 1.0 (unchanged) | same |
| Avoided perf fee on PoC holder | 49.1568 USDC | 24.6598 USDC if settled at live price | -49.86% due lower NAV |
| Largest holder 0xfc48 shares/WAEP | 12,645,178,694 / 0.830356 | same; fee at risk 740.8633 USDC at live price | price lower → fee-at-risk 1,050.63→740.86 |
| Fee recipient USDC | measured fresh | 0.000132 USDC | no fees paid since freeze |
| Dossier note at block 73.4M "settlement reverts because CH USDC below userBalances" | mentioned | confirmed: CH USDC 243.95 vs 1,287.71 Under101 claim; revert string exact | confirms hard blocker; now 178.7 days stale |
| Live facets | listed 4 VaultCore + 4 Settlement facets | Under101 core 0x34d0 & settle 0x31B2 still match dossier; new View/Admin/Init facets added | core bug logic unchanged |
| Historical bypass | fork at 47M (1000 fuzz runs) | independently reran 2/2 pass at 47M | confirmed |
| Price / gas | pin 47M | ETH $1,482.08 at Base pin; baseFee 0.005006 gwei; USDC $0.999818 | n/a |

## 2. Cross-chain funding and repatriation (ETH treasury)

Treasury chain = Ethereum mainnet (1); target = Base (8453). Quotes are live Across
API responses at `quoteBlock` Ethereum 26682440 (`evidence/bridge_quotes.json`).

**ETH → Base (gas token and capital):**
- Across v3 SpokePool Ethereum `0x5c7BCd6E7De5423a257D81B442095A1a6ced35C5` → Base
  `0x09aea4b2242abC8bb4BB78D537A67a245A7bEC64` (native ETH):
  - 0.01 ETH: fee `0.000002863168 ETH` (0.0286%), output `0.009997136832 ETH`,
    estimated fill **2 s**, min deposit `0.000336693535 ETH` (~$0.50), max instant
    ~190.60 ETH.
  - 0.1 ETH: fee `0.000011450668 ETH` (0.01145%), output `0.099988549332 ETH`, fill 2 s.
  - At ETH $1,482.08, fee on 0.01 ETH = $0.00424.
  - Across API rejected USDC on Ethereum origin (`"Unsupported token on given origin
    chain"`); bridge native ETH then optionally swap on Base.
- Fallback canonical Base/OP Stack bridge: L1StandardBridge
  `0x3154Cf16ccdb4C6d922629664174b904d80F2C35` → L2StandardBridge
  `0x4200000000000000000000000000000000000010` / CrossDomainMessenger
  `0x4200000000000000000000000000000000000007`; L1→L2 deposit time ~minutes, fee =
  L1 gas; contract code confirmed live on both chains. Deposit caps UNVERIFIED.
- Fallback CEX (e.g., Coinbase) withdrawal: KYC/custody/regulatory risk, minutes–hours.

**Gas-token acquisition on Base:** bridge native ETH (min ~0.0003367 ETH ≈ $0.50);
Base gas at pin = 0.005006 gwei → 100k gas ≈ 0.0000005006 ETH ≈ **$0.00074**; no
faucet or stablecoin swap needed.

**Base → Ethereum (profit repatriation):**
- Across v3 USDC Base `0x09aea4...` → Ethereum `0x5c7BCd...`, USDC
  `0x833589...`:
  - 1,000 USDC: fee `0.118495 USDC` (0.01185%), output `999.881505 USDC`, estimated
    fill **7 s**, min deposit `0.500134 USDC`, max instant `555,159.735 USDC`.
  - 1 USDC: fee `0.018117 USDC` (1.81% fixed gas component), output `0.981883 USDC`,
    min deposit 0.500134 USDC.
  - On Ethereum swap USDC→WETH/ETH via Uniswap V3 fee 0.05%/0.3% (~$0.02–0.05 gas at
    pinned 0.0666 gwei).
- Fallback: swap USDC→ETH on Base then bridge ETH via Across (0.01145% at 0.1 ETH,
  2 s); canonical Base withdrawal via L2StandardBridge → OptimismPortal Ethereum
  `0x49048044D57e1C92A77f79988d21Fa8fAF74E97e` requires prove + **7-day** challenge
  (time-locked >24h, gas-only fee); CEX withdrawal.

**Net repatriated value:** attacker expected profit **$0** (no extractable value).
Illustratively, for the $765.52 known holder-only fee amount: Across fee ~$0.09 +
Ethereum swap fee/slippage ~$0.38 + gas ~$0.02 → net ≈ **$764.9–765.0** in ~minutes.
Bridge cost does not create a GO because the holder position is not attacker-owned.
Full details: `evidence/funding_exit_routes.md`.

## 3. Private mempool / front-running

- **Base (EVM L2):** Base is an OP Stack chain with a centralized sequencer and **no
  public mempool**. Direct sequencer RPC `https://mainnet.base.org` is the default
  `BROADCAST_RPC_URL` in `broadcast/run.sh` (`cast send --rpc-url
  https://mainnet.base.org ...` or `forge script --broadcast`). Flashbots Protect and
  MEV Blocker are Ethereum-mainnet services; no documented Base private bundle endpoint
  is used. Mitigation: submit directly to the sequencer/own node/private RPC provider,
  single atomic tx, no public mempool; sequencer still observes ordering, but there is
  no public pending-tx copycat surface. Base tx ordering is by sequencer priority fee.
- **Copycat analysis:** `requestRedeem(shares, controller, owner)` requires
  `msg.sender == owner` or `operators[owner][msg.sender]`; a third party cannot submit
  it for a victim's shares. A searcher seeing a pending tx cannot change `controller`
  (it is in the signed calldata). No profitable atomic steal exists; the action is a
  single owner-signed call and settlement is keeper-only.
- **Non-EVM:** n/a (Base is EVM).

## 4. Flashloan feasibility

| Hypothesis | Result / reasoning |
|---|---|
| Atomic flashloan of required asset | **Impossible**: required asset is vault shares with low WAEP; even if shares could be borrowed, `requestRedeem` burns them immediately and `onRoundSettled` is a separate `onlyKeeper` tx (not atomic). Burned borrowed shares cannot be repaid; no lender lists `gVAULT-under101`. |
| Acquisition-only flashloan (USDC→shares) | **Impossible**: `requestDeposit` just records an epoch request; shares are minted only in keeper `onRoundSettled`, which is frozen/keeper-only. Flashloan cannot be repaid atomically; 179-epoch freeze makes it unviable. |
| LP/receipt/PT token flashloan | **Not applicable/impossible**: vault share is an ERC-20 gVAULT-under101, not an LP/receipt/PT listed on Aave/Balancer/Morpho/Euler; no flashloan pool for it. |
| Flashloan + collateralized loop | **Impossible**: no lending market/collateral factor for these shares; no way to borrow against them; settlement frozen; loop cannot be atomic. |
| Non-atomic substitute | Own-capital deposit → wait keeper settlement (inactive 178.7 days; Under101 settlement reverts on CH shortfall) → requestRedeem with fresh controller → wait second keeper settlement. Not feasible now; even if restored, profit is only avoiding 20% fee on own future NAV gains, not theft. |

**Verdict:** `flashloan_feasible=false`, provider "", fee $0. No flashloan can make at
live state because the settlement trigger is unavailable and the position is holder-only.

## 5. Minimum capital and loopability

- **All-in minimum capital:**
  - Existing-holder path (only holder can call): exit cost 1.000000 USDC deducted from
    redemption + gas `requestRedeem` estimate 195,915 × 0.005006 gwei =
    0.000000981 ETH ≈ **$0.0015** + Base→ETH bridge ~$0.018 fixed for small amount →
    **~$1.02** all-in (position value is not new capital). Fits $500, but **not
    attacker-accessible**.
  - External-attacker attempt: since `totalSupply != 0`, `MINIMUM_FIRST_DEPOSIT=1000e6`
    is NOT triggered (only applies when `totalSupply == 0`); user deposit limit
    300,000 USDC minus current assets, vault limit 1,000,000 minus 18,819.76 = 981,180
    USDC. Minimum economic attempt ~1 USDC deposit + 1 USDC exit cost + ~$0.0015 gas +
    min ETH bridge float ~$0.50 (recoverable) + bridge fees ~$0.01 → **~$2.01**
    irrecoverable-under-frozen-state; fits $500 (no shortfall).
  - **Binding constraint is not capital:** it is (a) holder-only authorization for
    existing low-WAEP shares, (b) no permissionless share acquisition (deposit mint
    requires frozen settlement; no DEX pool for shares), and (c) keeper-only frozen
    `onRoundSettled`.
- **Loopability:** **not loopable**, `loops=0`. Each cycle would require two keeper
  settlements (deposit mint and redeem settlement) plus 1 USDC exit cost; not atomic;
  keeper inactive 178.7 days; Under101 settlement hard-reverts. Profit per loop would
  be only 20% of own NAV gain (never protocol theft); decay = none because no loops can
  execute; stop condition = settlement never occurs. No `$500` capital shortfall to
  state because capital cannot unlock the gate.

## 6. Maximum profit and siblings

**Optimized size / live arithmetic:** attacker-extractable now = **$0**. Holder-only
fee avoidance at live price 1.123299 USDC (block 73544000):
- `0x2Dd22...`: `(1.123299 − 1.0) × 1,000 = 123.299` profit; × 20% = **24.6598 USDC**
  avoided; bypass net `1,122.299`, control net `1,097.6392` (exit cost 1 both).
- `0xfc48...` (owner Safe): `(1.123299 − 0.830356) × 12,645.178694 = 3,704.3166`
  profit; × 20% = **740.8633 USDC** avoided.
- Known two-holder total at risk/avoidable = **765.5231 USDC**; full portfolio
  aggregate UNVERIFIED (dossier's 1,119.8134 at pin 47M not re-enumerated; see
  `evidence/UNVERIFIED.md`). None of this is attacker-extractable without owner
  authorization or an exploitable share acquisition + settlement.

**Sibling / duplicate table:**

| Target | Chain | Address | TVL / totalAssets | Price / last settled | Est. extractable (attacker) | Status | Evidence |
|---|---|---|---|---|---|---|---|
| Under101 vault | Base | `0x82b394c5d4eaC1b9755Eb33bF70AD6D08B2d59f4` | 18,819.7604 USDC | 1.123299 / epoch 359 (2026-06-26) | $0 (holder-only 24.66 on PoC holder; 740.86 owner Safe) | settlement reverts even for keeper; frozen | live fork + rpc_reads |
| Genesis vault | Base | `0xf1BE2622fd0f34d520Ab31019A4ad054a2c4B1e0` | 4,179.8670 USDC | 0.803352 / epoch 359 | $0 | same facets; keeper settle reverts CH withdrawal | pin scan, rpc_reads |
| HighVol vault | Base | `0x052E7d7FBb4Cf3BE81a4fFC182BcC0FD802417Ae` | 5,233.8359 USDC | 0.749570 / epoch 360 (2026-06-27) | $0 | same facets; keeper `eth_call` succeeds (CH claim 12.37 < 243.95) but keeper EOA inactive 179 epochs; onlyKeeper | pin scan, rpc_reads |
| 99Over vault | Base | `0xe34E510B1ef2e97911a646F120bD0dA2CA4ac0ff` | 8,152.6291 USDC | 0.736764 / epoch 359 | $0 | same facets; keeper settle reverts CH withdrawal | pin scan, rpc_reads |
| Legacy `Multi Morpho Vault Test` | Base | `0xcc94423a...` | 10.006872 USDC | n/a | $0 | no unprivileged drain found per dossier; not same facet bug | addresses/basevol.json |
| Duplicate check other EX | — | EX-01..EX-83 | — | — | none | only EX-50 references BaseVol/WAEP | grep extractables/pocs |

**What caps total:** no permissionless attacker capture; holder-only fee leakage capped
by holders' unrealized profit × 20%; frozen settlement prevents realization even for
holders; bridge/exit costs are small relative to holder fee but irrelevant to attacker.

## 7. Timing, locks and maturity

- **Gate:** keeper calls `onRoundSettled(epoch)` after a round settles in BaseVol;
  `onlyKeeper` (modifier checks `s.keepers` list = `[0x38B3...]` only). Not
  permissionless and cannot be manufactured by an attacker.
- **Next occurrence:** none scheduled/observed. Last settled epochs: 359 (Under101,
  Genesis, 99Over) at 2026-06-26T08:01:03–13Z; HighVol 360 at 2026-06-27T08:01:05Z.
  Current epoch 538; 178 epochs with no settlement. At live block, keeper call succeeds
  only on HighVol (and only keeper can send it); reverts on the other three due
  ClearingHouse shortfall/withdrawal failure. Keeper EOA liveness unknown (off-chain).
- **Locks >24h / maturity:** no scheduled maturity date. Funds/shares are not locked by
  a timer but **indefinitely gated** by frozen keeper settlement (178.68 days already
  elapsed). `maturity_days=0`, `maturity_date=""` (none set; cannot compute a future
  keeper date). Ways to shorten/bypass:
  - Secondary market: none found — Uniswap V3 Base factory and Aerodrome factory return
    zero pools for gVAULT-under101 vs USDC/WETH across fee tiers.
  - Early exit/redeem without settlement: `redeem`/`withdraw` only process settled
    epochs; current epoch request is unclaimable (fork: claimable=0). No cancel.
  - Borrow/transfer receipt: PT/receipt not applicable; ERC-20 share transfer possible
    but no buyer/market; deposit mint also requires keeper settlement.
  - Privileged only: owner/admin Safe could fix ClearingHouse liquidity/operator wiring
    or upgrade facets; keeper could resume settlement; neither is attacker-controllable.
- **Dated calendar:**
  - T0 (2026-12-22T00:26Z): current state — NO-GO; do not submit `requestRedeem`
    (burns shares into stuck request).
  - Conditional if admin/keeper repairs ClearingHouse & resumes settlement (date
    unknown, requires privileged action): T_fix → keeper settles epochs → holder calls
    `requestRedeem(shares, FRESH_CONTROLLER, owner)` → keeper `onRoundSettled(epoch)`
    (epoch-based daily; batch processes up to 50 users) → fresh controller receives
    gross − 1 USDC exit cost (no 20% fee) → Base→Ethereum Across USDC ~7 s → swap
    USDC→ETH. If no fix, request stays unsettled forever; no maturity date exists.

## 8. Risk assessment

| Risk | Likelihood | Impact | Mitigation | Residual |
|---|---|---|---|---|
| Smart contract: frozen settlement / hidden guard | **H (observed)** | **H (shares burn into stuck request)** | preflight checks keeper `eth_call` and codehash; script defaults dry-run and double-gates broadcast; do not broadcast | live Under101/Genesis/99Over hard-revert; HighVol keeper-only/inactive 179 epochs |
| Smart contract: upgrade/facet change | M | H | codehash checks in run.sh; facets verified live; owner/admin Safes 2/3 | owner/admin can upgrade/fix; user should re-check before any conditional action |
| Market: share price/NAV/performance fee | M | M | live price 1.123299; holder-only fee 24.66/740.86; no DEX exit for shares | NAV can fall → fee at risk shrinks; cannot sell shares |
| Market: USDC/USDM peg, exit liquidity | L | L | USDC $0.999818 Chainlink; Across 1k USDC quote; Uniswap V3 depth | small slippage; not attacker profit |
| Execution: burns shares irreversibly | **H if broadcast** | **H** | docs/README explicitly say do not broadcast; `ACKNOWLEDGE_NO_GO` + `CONFIRM_BROADCAST` gates | no cancel in contract; request stuck until keeper settles |
| Execution: gas/RPC/nonce | L | L | Base gas ~$0.00074/100k; dry-run; direct sequencer; chain-id check | failed tx wastes dust gas |
| MEV/front-running/copycat | L | L | Base no public mempool, direct sequencer; owner/operator gate prevents third-party requestRedeem | sequencer sees tx; no profitable copy |
| Bridge: Across/canonical | L | L | quotes saved; 2–7 s Across; canonical 7-day fallback; low value | bridge/relayer risk small; canonical >24h delay |
| Regulatory/legal | L | M | fee avoidance is protocol-revenue leakage on own shares; not third-party theft; no KYC on-chain; could be contractual/legal dispute with protocol | legal/counterparty risk dominates over any holder gain |
| Counterparty: keeper/admin/owner Safe | **H (dependency)** | **H** | only privileged keeper/admin can fix settlement; owner Safe holds 75.48% shares; no attacker control | off-chain keeper absent, admin liquidity shortfall; cannot rely on victim/keeper |

**Worst-case loss (including gas/bridge, not only upside):**
- Holder broadcasting `requestRedeem` now: shares burned, claimable 0 until keeper
  settles. Worst-case lost value = full position: PoC holder 1,000 shares × 1.123299 =
  **1,123.299 USDC**; owner Safe 12,645.178694 shares × 1.123299 = **14,204.3166 USDC**.
  Gas for request at pin 195,915 × 0.005006 gwei = 0.000000981 ETH ≈ **$0.0015**; bridge
  round-trip fees ~$0.02–0.50 (min float) if attempting repatriation. If settlement
  never restores, entire position is stranded.
- External attacker depositing dust to attempt: worst case ~**$2.01** ($1 deposit +
  $1 exit cost + gas/bridge) lost/stuck; expected upside **$0**.
- Protocol/holder upside if repaired: 24.6598 USDC (PoC holder) / 740.8633 USDC (owner
  Safe), not attacker profit.

## 9. Execution package

Files under `broadcast/`:
- `script/EX50RequestRedeem.s.sol` — no-dependency Foundry script; reads
  `OWNER_ADDRESS`, `FRESH_CONTROLLER`, `SHARES` (default owner balance), `PRIVATE_KEY`
  (broadcast only), `DRY_RUN` (default 1); dry-run impersonates owner on local fork and
  calls `requestRedeem`; broadcast uses `vm.startBroadcast(pk)`.
- `run.sh` — preflight: chain id 8453, vault/facet codehash, current epoch unsettled,
  epoch 359 settled, share price/exit/perf fee, keeper `onRoundSettled` `eth_call`
  status, owner/fresh/shares validation; dry-run default; broadcast requires
  `CONFIRM_BROADCAST=YES_I_UNDERSTAND` and (when frozen)
  `ACKNOWLEDGE_NO_GO=YES_I_UNDERSTAND_SETTLEMENT_FROZEN`.
- `submit.sh` — wrapper to `run.sh --broadcast` with same gates.
- `tx.json` / `calldata.txt` — unsigned example `requestRedeem(1e9, 0x...bEEF,
  0x2Dd22...)` calldata, gas 195,915; warning NO-GO.
- `foundry.toml` — solc 0.8.24, cancun, via_ir.

Exact commands (from `broadcast/`):
```bash
export RPC_URL="<base-mainnet-rpc>"
export OWNER_ADDRESS="0x2Dd22Fe17994341a2021442B293CF3bEc2b7C12a"  # demo holder for read-only fork sim
export FRESH_CONTROLLER="0x000000000000000000000000000000000000bEEF"
export SHARES="1000000000"
./run.sh --dry-run
# DO NOT broadcast (NO-GO). Double-gated only:
export PRIVATE_KEY="<owner-key-env>"
export CONFIRM_BROADCAST="YES_I_UNDERSTAND"
export ACKNOWLEDGE_NO_GO="YES_I_UNDERSTAND_SETTLEMENT_FROZEN"
# ./run.sh --broadcast
```
Preflight expected output and abort conditions: `broadcast/README.md`.
Simulation evidence: `evidence/historical_pin47000000.log` (bug path at pin 47M),
`evidence/live_fork_test.log` + source (live requestRedeem succeeds but claimable 0;
keeper/non-keeper settlement reverts), `evidence/rpc_reads.json`.
Private-mempool submission command: Base has no public mempool; direct sequencer
`cast send --rpc-url https://mainnet.base.org --private-key "$PRIVATE_KEY"
0x82b394... "requestRedeem(uint256,address,address)" "$SHARES" "$FRESH_CONTROLLER"
"$OWNER_ADDRESS"` (guarded wrapper `./run.sh --broadcast`; do not run now).
Rollback/exit plan: **there is no rollback** — `requestRedeem` burns shares and has no
cancel; if broadcast, shares are stuck until keeper settles; recovery only if owner
controls `FRESH_CONTROLLER` and settlement is later repaired. If settlement is repaired
and fresh controller receives USDC, bridge to Ethereum via Across (0.01185% at 1k
USDC, ~7 s) and swap to ETH. Approvals not needed for requestRedeem.

## 10. Verdict and reasoning

**NO-GO (`no_go`).** Decisive facts:
- Live Under101 settlement frozen at epoch 359 since 2026-06-26T08:01:13Z
  (**178.68 days / 179 epochs**); `onRoundSettled` is `onlyKeeper` and **reverts even
  for the keeper** (`StrategyLiquidityRequestFailed: Withdraw from ClearingHouse
  failed`); ClearingHouse USDC 243.95 vs Under101 BVM claim 1,287.71 (shortfall
  1,043.76; 4 BVM claims 2,475.88). Genesis/99Over identical; HighVol keeper-callable
  but keeper EOA inactive 179 epochs.
- Attacker expected net now **$0**; max **$0**. Value is holder-only fee avoidance
  (24.6598 USDC PoC holder; 740.8633 USDC owner Safe; 765.5231 known two; aggregate
  UNVERIFIED). Attacker cannot acquire low-WAEP shares: no DEX pools for
  gVAULT-under101; deposit mint requires frozen settlement; `requestRedeem` requires
  owner/operator.
- Minimum capital (if attempt) ~$2.01 fits $500, but capital is not the binding
  constraint; frozen/keeper-only settlement + holder-only position are.
- Flashloan impossible (atomic settlement separate/keeper-only; shares burn; no
  lending market). Not loopable (loops 0, no maturity date).

**Decisive blocker:** frozen, keeper-only settlement with ClearingHouse insolvency/
role failure, combined with holder-only attribution (no attacker-extractable value).
Calling `requestRedeem` now burns shares into an unprocessable request.

**What flips the verdict to GO:**
- Attacker GO: ClearingHouse/strategy repaired AND keeper actively settling AND a
  permissionless way to acquire low-WAEP shares at a discount before redemption (or a
  new bug giving attacker share ownership/allowance); plus the 20% fee avoidance on a
  position owned by attacker is value retention, not theft of third parties — would
  require campaign rule accepting self-owned fee retention, likely small.
- Holder GO (conditional): same repair/keeper resume; holder can avoid 24.66 USDC (or
  740.86 USDC owner Safe) at current price by naming a fresh controller; no capital
  gate beyond 1 USDC exit cost; still requires privileged keeper action to realize.
- If `onRoundSettled` becomes permissionless or keeper role is opened, or ClearingHouse
  is funded to cover BVM claims and keeper resumes, re-evaluate.

**Residual caveats for parent:** The dossier's bug is real and historically fork-proven
(we independently reran block 47M: 49.1568 USDC avoided); it is not a false positive.
But live state makes it non-executable and non-attacker-extractable. Live full holder
list aggregate UNVERIFIED due archive log API blocks. BaseVolManager implementation is
unverified; exact internal revert catch inferred from verified GenesisStrategy + string.
Package is complete and dry-run tested; no broadcast or keys used.

## 11. Evidence index

| File | Contents / block |
|---|---|
| `evidence/block_73544000.json` | raw Base block header at pinned block 73544000 |
| `evidence/liveness.json` | Base chain ID 8453, gas price, blocks 73543990–73544000 hashes/timestamps/baseFee |
| `evidence/rpc_reads.json` | raw pinned eth_calls: vault state/fees/roundData, holders/WAEP, strategy/CH balances, keeper/non-keeper settle reverts, Chainlink feeds |
| `evidence/code_hashes.json`, `evidence/code_hashes.txt` | vault/facet/strategy/ClearingHouse runtime hashes + sizes at pin |
| `evidence/facets.txt` | live diamond facets for all 4 vaults |
| `evidence/VaultCoreFacet_0x34d0.sol`, `evidence/SettlementFacet_0x31b2.sol`, `evidence/GenesisStrategy.sol`, `evidence/ClearingHouse.sol` | verified deployed source (Etherscan V2) proving bug + revert try/catch |
| `evidence/settlement_history.json` | epochs 350–538 scans: max settled Under101/Genesis/99Over=359, HighVol=360; none in 361–538 |
| `evidence/live_fork_test.log`, `evidence/live_fork_test_source.sol` | Base fork at 73544000: 3/3 pass — requestRedeem records unsettled request, negative controls non-keeper/keeper/strategy revert + CH shortfall |
| `evidence/historical_pin47000000.log` | independent rerun historical PoC at Base 47,000,000 (2/2 pass; bypass fee 0 vs control 49.1568 USDC) |
| `evidence/economics_calc.json` | live fee-at-risk math, dates/age, CH shortfalls, siblings, bridge summary |
| `evidence/bridge_quotes.json`, `evidence/price_sources.json` | raw Across quotes (ETH→Base, USDC Base→ETH) + Chainlink feeds at pin |
| `evidence/funding_exit_routes.md` | exact ETH↔Base routes, fees, time, minimums, fallbacks, gas token |
| `evidence/UNVERIFIED.md` | full holder enumeration blocker, BaseVolManager source, keeper intent, DEX scan, exact fee simulation, Base orderflow |

**UNVERIFIED blockers:** (1) full live holder list/aggregate fee at risk blocked by
archive `eth_getLogs` (publicnode token required, Etherscan free key no Base logs,
Blockscout Cloudflare, Alchemy quota); two holders verified directly; (2) BaseVolManager
impl `0x15ff...` unverified — internal catch path not source-verified, though observed
revert + CH shortfall verified; (3) keeper off-chain intent/liveness; (4) exhaustive DEX
check limited to Uniswap V3/Aerodrome factories (zero pools found); (5) exact live
epoch-538 fee execution not simulatable because settlement reverts (arithmetic +
historical pin proof); (6) Base sequencer MEV behavior not on-chain verifiable.
