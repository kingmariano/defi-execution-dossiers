# EX-299 — Bright Union (StargateBusArrivalNexusMutual) — Ethereum mainnet

**Verdict:** GO · **Category:** executable_within_budget
**Confidence:** HIGH · **State checked at:** 2026-12-30T01:30:47Z / Ethereum block 26,739,852
**Dossier:** `extractables/executable_now/EX-299-bright-union-stargate-zapcover.md` · **Broadcast package:** `broadcast/`

## 0. TL;DR

`StargateBusArrivalNexusMutual` at `0xA051854e145aDB9260CEC885333d9916135C6bA6` still exposes
public, unauthenticated `zapCover(bytes32,bytes,(uint40,bool,uint256)[])` and still holds
**14.137981 USDC**. The documented allocation to staking pool 22 now reverts
(`PriceExceedsMaxPremiumInAsset()` for the four product-97 GUIDs; the other four are
`ProductDeprecated()`), but the same stale GUID `0xb016…d8c56` succeeds through **staking
pool 1** at the fresh pin. A tuned atomic exploit extracts **14.134423 USDC net of LP
mechanics** (arrival drained to 0) before gas; at live gas price 0.0551 gwei (gas ≈ $0.63)
the expected net now is **$13.51** (or **$13.48** if converted to WETH via Uniswap V2).
Minimum capital is **~$0.64** (gas plus a 0.00001 ETH seed that is refunded inside the tx).
No lock; single transaction; **GO**.

## 1. Dossier re-derivation against live state

- Target: `0xA051854e145aDB9260CEC885333d9916135C6bA6` (Ethereum, chain id 1).
  Live code hash `0x557bf3c1d44df2a4efd0ae4edaeb7e54bda13690128e0fcdc630c2155c8657dd`,
  code size 12,076 bytes (matches dossier verified source). No upgrade proxy, no pause.
- Live USDC balance at block 26,739,852: **14,137,981** micro-USDC (14.137981 USDC).
  ETH balance 0. Arrival holds no USDT/DAI/WETH/WNXM/NXM/BRIGHT (all 0 in `evidence/bright_live_state.json`).
- Root path in deployed code: `zapCover(_guid,_swapData,allocations)` has no access control;
  `coverAmounts(_swapData)` returns attacker-chosen `(asset, priceWithFee)`;
  `IERC20(asset).approve(distributor, priceWithFee)` then
  `distributor.buyCover(buyParams[_guid], allocations, _swapData)`. `NexusDistributor._buyWNXM`
  reads the attacker `swapData` tuple `(path, poolFees, exchangeVersion, priceInNXM, asset,
  amountOut, maxInForSwap, priceWithFee)`, transfers `priceWithFee` from the arrival contract,
  swaps through the chosen Uniswap V2 adapter, unwraps wNXM and buys the stored cover.
  `zapCover` deletes `buyParams[_guid]` after success.
- All eight unmatched stale GUIDs (23 `ZipCoverReceive` logs minus 15 `ZapCover` logs,
  0 `CancelCover`; decoded from Etherscan logs) still exist at the pin:

| GUID | product | amount | maxPremiumInAsset | pool-22 attempt @ pin | pool-1 attempt |
|---|---:|---:|---:|---|---|
| `0x0e33…5c91f1` | 97 | 1e9 | 32176109589041095 | revert `0x4cbb7cda` `PriceExceedsMaxPremiumInAsset()` | not needed |
| `0x08ec…43d62d00` | 97 | 1e9 | 32176109589041095 | revert `0x4cbb7cda` | not needed |
| `0xcba7…7dc2fd7` | 97 | 1e9 | 32157369863013696 | revert `0x4cbb7cda` | not needed |
| `0xb016…aa5d8c56` | 97 | 1e9 | 38247780821917807 | revert `0x4cbb7cda` | **SUCCESS, arrival drained to 0** |
| `0x2307…d5a66cc` | 11 | 1.6e9 | 64408438356164383 | revert `0x4d033b2c` `ProductDeprecated()` | n/a |
| `0x218f…8843dd8` | 246 | 1e9 | 51756780821917807 | revert `0x4d033b2c` | n/a |
| `0x4ddf…3ad319328` | 245 | 2e9 | 23457452054794520 | revert `0x4d033b2c` | n/a |
| `0xf458…270e4618` | 245 | 2e9 | 23462136986301369 | revert `0x4d033b2c` | n/a |

  At the pin, product 97's computed premium is ~0.0575 NXM (trace and fork test), above the
  stored max premiums for pool 22; pool 1 (a valid allowed product-97 staking pool with
  different pricing/weight) makes `buyCover` pass. This was proven with `BrightRejectAll`
  (all 8 reject under pool 22) and `BrightPools` (pool 1 succeeds).

### Dossier-vs-live difference table

| Item | Dossier (block 26,727,707) | Live (block 26,739,852) | Difference / note |
|---|---|---|---|
| Arrival USDC | 14.137981 | 14.137981 | unchanged |
| Code hash/size | verified source, 12,076 bytes | `0x557b…57dd`, 12,076 bytes | unchanged |
| Exploit allocation | poolId 22, `coverAmountInAsset=1000370939` | poolId 22 reverts `PriceExceedsMaxPremiumInAsset`; **poolId 1 succeeds** | Dossier's exact path is now stale; exploit is still live via valid pool 1. Critical dossier correction. |
| Profit | 14.123354 USDC (loss 0.014627 due seed/fees) | **14.134423 USDC** (loss 0.003558 = Uniswap protocol fee only) | Tuned pair reserves `rATK1=501504549119503618` make router consume all 14,137,981 USDC; no leftover. |
| Gas | 7,741,753 gas, base 0.164 gwei, ~$2.0 | test gas 7,348,730 (+21k intrinsic); gas price 0.0551 gwei; **$0.627** | live base fee 0.0439 gwei; much cheaper now |
| Flashloan | not tested (used 14 USDC own LP) | not necessary; capital is dust (<$1) | proof in §4 |
| Other stale GUIDs | 7 remain | 7 remain but all revert at pool 22 (4 premium/deprecated) and arrival balance becomes 0 after one drain | no second drain until refill |

## 2. Cross-chain funding and repatriation (ETH treasury)

- Profit asset is **native Ethereum USDC** on the treasury chain; no bridge is required to
  repatriate. ETH is only needed for gas. Required wallet balance at broadcast: gas
  (~7.37M gas at 0.0551 gwei = 0.000406 ETH ≈ $0.63 at Chainlink ETH/USD $1,539.5811854 at pin)
  plus `msg.value = 0.00001 ETH` ($0.0154), of which ~0.000000000652 ETH is spent to buy the
  1 micro-USDC seed and 1 wei for the wNXM seed; the rest is refunded inside the constructor.
  There is no cross-chain bridge, no bridge minimum, and no target-chain gas-token acquisition.
- **Repatriation to ETH (optional)**: Uniswap V2 USDC/WETH `getAmountsOut(14,134,423)` =
  0.009162111128699553 WETH at pin = $14.1058; converting the 14.134423 USDC profit to WETH
  therefore costs ~$0.029 (0.3% V2 fee/slippage), giving ~$13.48 after gas. Unexecuted swap
  fallback: Uniswap V3 0.05% USDC/WETH pool (lower fee) or 1inch/0x; keep USDC as canonical
  cash if no ETH conversion is needed. Failure modes: Uniswap V2 pair is deep (USDC/WETH
  reserves live), no bridge counterparty risk.
- **Fallback route**: hold USDC; if a CEX off-ramp is desired, USDC on Ethereum is directly
  supported by all major CEXs. No wrapped/bridge asset is created by this exploit.

## 3. Private mempool / front-running

- **Exact private route (Ethereum):** submit via Flashbots Protect `REDACTED`
  or MEV Blocker `https://rpc.mevblocker.io`; `submit.sh` uses `$PRIVATE_RPC_URL` for
  `forge script --broadcast`. Do not use a public mempool: the upstream call is a public
  permissionless `zapCover` with a public stale GUID, so any searcher who sees the pending tx
  can copy the calldata/parameters (or deploy the same exploit) and drain the 14.137981 USDC
  first. The exploit is a constructor-only atomic transaction (nothing can be sandwiched
  between seed creation, `zapCover` and LP burn), so once included no further state change is
  possible; the only loss if a copycat lands first is the ~$0.63 gas of a reverted constructor
  (see §8). Builder censorship risk: low because the tx is tiny and pays normal priority fee;
  use a second private relay (MEV Blocker) if Flashbots censors/does not include.

## 4. Flashloan feasibility

- **Atomic flashloan of the required asset:** not needed. Required temporary assets are
  1 micro-USDC (seed) and 3 wei wNXM, bought inside the constructor for ~$0.000001 total
  (`getAmountsIn(1,[WETH,USDC])` at pin = 652,120,592 wei; `getAmountsIn(3,[WETH,WNXM])` = 1 wei).
  A hypothetical flash loan of 14 USDC would be feasible (deep Uniswap V2 pair / Aave V3 /
  Balancer), but adds a fee (~0.05–0.3%) and callback complexity for a seed that is already
  dust and recovered in the same tx — **unnecessary (capital is dust)**.
- **Acquisition-only flashloan:** unnecessary for the same reason; the entire exploit is one
  atomic constructor call funded by <$0.01 of seeds.
- **LP/receipt/PT token flashloan:** not applicable; no LP/receipt token is required as input;
  the exploit creates its own LP and burns it in-tx.
- **Flashloan + collateralized loop:** not applicable; there is no collateralised position.
- **Cross-chain / non-atomic substitute:** not applicable; all operations are on Ethereum
  mainnet and atomic. Final determination: **not needed / capital is dust ($0.64 all-in)**.
  No false "impossible" claim; exact seed costs are in `evidence/calculations.json`.

## 5. Minimum capital and loopability

- **All-in minimum capital:** `gas (7,386,352 gas × 55,101,086 wei = 0.000406996 ETH =
  $0.6266) + temporary 0.00001 ETH msg.value ($0.0154, mostly refunded) = $0.642`. The
  actual seed spend is 652,120,593 wei (~$0.0010). **Fits the $500 budget by >700×.**
- **Loopability:** false. One constructor tx drains the single live balance once; the seven
  other stale GUIDs either revert for product 97 premium cap or are deprecated/dust, and the
  consumed GUID is deleted (`buyParams.owner == 0` after drain). If the owner/relayers later
  refill the arrival contract (new `lzCompose`), the remaining stale GUIDs could be re-screened,
  but there is no repeatable loop today. Binding constraint = arrival balance ($14.137981)
  and GUID validity; profit per loop = $14.134423 gross; loops = 1; stop condition = arrival
  USDC == 0. Max profit is single-shot.

## 6. Maximum profit and siblings

- **Optimized size:** the whole arrival balance 14,137,981 USDC. Tuned reserves:
  pair1 = 1 micro-USDC + 501,504,549,119,503,618 ATK; pair2 = 1e18 ATK + 3 wei wNXM.
  Router amountIn for exactOutput(1 wei wNXM) = exactly 14,137,981 USDC (all of it), leaving
  no USDC in the NexusDistributor/treasury (old PoC left ~$0.0075 and paid more LP fee).
  Fork result: arrival_after = 0; attacker receives 14,134,424 micro-USDC; net profit after
  1 micro seed = **14.134423 USDC**. Uniswap V2 protocol fee retained 3,558 micro-USDC
  (0.0252% of trade) — the only value loss.
- **Maximum net now:** 14.134423 USDC − $0.6266 gas − ~$0.000001 seed = **$13.5078**
  (holding native USDC). If swapped to WETH at the live Uniswap V2 quote, $13.4792.
- **Caps:** capped by arrival USDC balance 14.137981 and exit depth (Uniswap V2 USDC/WETH
  reserves live; 14 USDC is dust). No price impact concern.

| Sibling target | Chain / address | Live USDC / liquidity | Est. extractable | Status | Evidence |
|---|---|---:|---:|---|---|
| Target arrival | Ethereum `0xA051…6bA6` | 14.137981 USDC | $13.51 net | **GO**, poolId 1, GUID `0xb016…` | `evidence/bright_live_state.json` |
| Stored-swap arrival | Base `0x758d…919b` | 19,987 micro-USDC (0.019987) | <$0.02 | not viable; no public arbitrary swapData | `evidence/siblings_live.json` |
| Stored-swap arrival | Base `0x317b…6875` | 79,948 micro-USDC (0.079948) | <$0.08 | not viable; no public arbitrary swapData | `evidence/siblings_live.json` |
| Base arrival | Base `0xe8a7…b8fe` | dossier 0.119994 USDC; live RPC 429 -> UNVERIFIED | <$0.12 | low-value dust / unverified | `evidence/siblings_live.json` |
| Minimal lzCompose arrival | Arbitrum `0xf57a…525d` | 199,994 micro-USDC (0.199994) | <$0.20 | atomic lzCompose only, no public drain | `evidence/siblings_live.json` |
| StargateCoverReceiver | Arbitrum `0xcd9a…2234` | 1,199,937 micro-USDC (1.199937) | <$1.20 | lzCompose-only receiver, no public withdraw | `evidence/siblings_live.json` |
| Arbitrum arrival variant | Arbitrum `0xc8c3…4ce2` | dossier 0.019999 USDC; address invalid length in lineage | <$0.02 | UNVERIFIED low-value dust | `evidence/siblings_live.json` |

- **Duplicates/overlaps:** `pocs/INDEX.csv` has only EX-299 for Bright Union; no EX-01…EX-223
  report targets Bright Union. Known batch overlap checks (EX-400/401 vs EX-51, EX-371 vs
  EX-150) do not concern this target. Bright residual assets (55.19M BRIGHT vesting, old
  Insurace position controller, NexusDistributor NXM) are owner/beneficiary-gated or revert
  per dossier source review and are not re-audited as part of this GO.

## 7. Timing, locks and maturity

- **No lock / no time gate.** Best execution window is immediately at the fresh pin;
  state is live at block 26,739,852 (USDC 14,137,981; buyParams valid; pool 1 quote works).
  The trigger is the stale `buyParams` for GUID `0xb016…`, callable by anyone.
- **Dated calendar:** T0 (now, 2026-12-30): preflight reads → private tx submission
  (Flashbots Protect/MEV Blocker) → same-block arrival drain → USDC arrives at deployer.
  Optional T0+~1 block: swap USDC→WETH on Uniswap V3/V2 if ETH desired.
- **Race/decay:** state can change if Bright owner calls `withdraw`/`cancelCover` (owner-only)
  or another actor drains arrival/consumes GUID first. No permissionless way to stop or
  preempt that except broadcasting promptly/privately. We re-read arrival USDC at latest
  block 26,740,528 during this session and it was still 14,137,981.

## 8. Risk assessment

| Risk | Likelihood | Impact | Mitigation | Residual |
|---|---|---|---|---|
| Smart contract: `zapCover`/buyCover reverts at execution (premium/pool change) | M | L | Fork-test exact GUID + poolId 1 at pin; abort if dry-run profit <$5 or `buyParams`/owner changed; tx atomic reverts costs only gas | low, ~$0.63 loss |
| Market: USDC/$ parity, Uniswap pair depth | L | L | USDC is native mainnet, deep; size is $14; optional ETH conversion at live quote | minimal |
| Execution: gas spike/base fee >0.6 gwei, nonce/RPC failure | M | M | Fee cap in tx template; abort if gas >~$9 net threshold; resubmit via alternate private RPC | net could fall below $5 at ~0.66 gwei |
| MEV/front-running: copycat drains arrival from public mempool | M | H | Use Flashbots Protect/MEV Blocker private submission; constructor is atomic; copycat can only cause revert/gas loss | gas loss only |
| Bridge risk | L | L | No bridge required; profit on Ethereum | none |
| Regulatory/legal: permissionless exploit, sanctions/venue | L | L | Permissionless on-chain contract, no KYC; user responsibility for jurisdiction | low |
| Counterparty/admin: Bright owner calls `withdraw`/`cancelCover` or upgrades/fixes | L | H | Execute promptly; monitor arrival balance; abort if balance/owner changed | state could be withdrawn before broadcast |
| Token behavior: USDC blacklist/pause | L | L | USDC standard; sender/receiver not blacklisted; transaction is single atomic; no exotic token | minimal |
| Oracle/cover dependency: premium changes with Nexus pricing | M | M | Verified poolId 1 at pin; abort if live simulation differs; alternative pool scan can be rerun | medium if delayed |

- **Worst-case loss:** gas for a reverted constructor tx ≈ **$0.63** (plus at most the
  refunded 0.00001 ETH msg.value if tx reverts after partial? constructor revert rolls back
  value; only gas is lost). No principal or LP is left at risk. Not counting upside, the
  maximum loss is ~$0.65 + Ethereum gas variance.

## 9. Execution package

- `broadcast/README.md` — addresses, env vars, commands, abort conditions, private-mempool route.
- `broadcast/src/BrightZapExploit.sol` — single-tx constructor exploit; uses Uniswap V2
  router to buy 1 micro-USDC + 3 wei wNXM, creates tuned pairs, calls `zapCover` with GUID
  `0xb016…` and poolId 1, burns LPs, sends all USDC/ETH to deployer.
- `broadcast/script/Exploit.s.sol` — Forge script reading `PRIVATE_KEY`/`CONFIRM_BROADCAST`
  from env; broadcasts constructor from EOA.
- `broadcast/test/BrightZapExploit.t.sol` — dry-run fork test for block 26,739,852.
- `broadcast/tx_unsigned.json` — unsigned chainId-1 contract-creation template with creation
  bytecode, value 0.00001 ETH, gas 8,000,000, fee caps.
- `broadcast/run.sh`, `broadcast/submit.sh` — guarded wrappers: default dry-run; `--broadcast`
  requires explicit `CONFIRM_BROADCAST=YES` and `PRIVATE_KEY`/`PRIVATE_RPC_URL` from env.
- Exact commands:
  - `export RPC_URL=...; export BRIGHT_RPC="$RPC_URL"; export CONFIRM_BROADCAST=NO`
  - Dry run: `bash run.sh --dry-run` (expected `PASS`, `usdc_gain: 14134424`,
    `wnxm_gain: 1`, `arrival_after: 0`).
  - Broadcast: `export CONFIRM_BROADCAST=YES; export PRIVATE_KEY=...; export PRIVATE_RPC_URL=REDACTED; bash submit.sh`.
- Preflight: read arrival USDC = 14,137,981, buyParams owner = c6ac…, codehash unchanged;
  simulation should show net ≥ $5; abort on any change. Simulation evidence:
  `evidence/bright_exploit_final.log`, `evidence/bright_pools_pool1_success.log`,
  `evidence/bright_reject_all_pool22.log`.
- Rollback/exit: atomic constructor; revert leaves no state. On success USDC is already in
  the deployer wallet; swap to WETH via Uniswap V3/V2 if desired.

## 10. Verdict and reasoning

**GO — executable_within_budget.** Decisive numbers: arrival USDC 14.137981; attacker
receives 14.134424 USDC (net 14.134423 USDC after 1 micro seed); gas at pin $0.6266;
expected net now **$13.51** (USDC) / $13.48 (WETH); min capital **$0.64**; no lock,
single atomic tx. The dossier's poolId 22 path is now stale (`PriceExceedsMaxPremiumInAsset`),
but poolId 1 restores the exact same bug path with a live fork proof; this is a real
state change, not a false positive. What would flip to NO-GO: arrival USDC below ~$5.7
(before costs), pool-1 `buyCover` reverting, product 97 premium rising above max for pool 1,
or gas >~0.66 gwei (net <$5). Residual caveat: destination pool pricing may move with
Nexus staking state; always rerun the dry-run immediately before broadcasting.

## 11. Evidence index

- `evidence/pins.json` — raw block headers/chainId/gasPrice for Ethereum block 26,739,852
  and Kava block 24,177,607 (raw RPC JSON).
- `evidence/bright_live_state.json` — raw eth_getCode/eth_call results at pin: arrival code/
  size/hash, USDC balance, all 8 buyParams, all token balances, factory feeTo, pair reserves,
  router seed/getAmountsOut quotes, Chainlink ETH/USD; plus funding-test note.
- `evidence/bright_reject_all_pool22.log` — all 8 stale GUIDs revert at poolId 22 with
  `0x4cbb7cda` (×4) / `0x4d033b2c` (×4).
- `evidence/bright_pools_pool1_success.log` — poolId 1 succeeds; arrival_after 0.
- `evidence/bright_exploit_final.log` — final atomic constructor test: usdc_gain 14,134,424,
  arrival_after 0, gas 7,348,730.
- `evidence/calculations.json` — exact profit/gas/net/min-cap arithmetic.
- `evidence/siblings_live.json`, `evidence/siblings_overlap.json` — live Base/Arbitrum sibling
  balances/codes and overlap checks.
- `evidence/squid_funding_test.log` — Ethereum→Kava SquidRouter USDC funding route proof
  (not required for EX-299 profit, reused from sibling package evidence).
- `evidence/BrightRejectAll.t.sol` — source for the all-GUID rejection test.
- **UNVERIFIED:** live Base address `0xe8a7…b8fe` re-read returned HTTP 429 (dossier value
  0.119994 USDC); its economic relevance is <$0.12. Cross-chain delivery of any sibling is
  not claimed. No transaction was signed, broadcast, approved or moved during this work.
