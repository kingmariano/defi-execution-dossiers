# EX-389 Chikn Farm — stale-activeFarm repeatable WORM claim (NO-GO package)

**Verdict: NO-GO / no_go.** The state-inconsistency bug is real, unprivileged, and fork-proven at fresh Avalanche
state, but it is economically dead at current WORM price/liquidity: each claim pays **50 WORM = $0.00001378**
(best exit route) while costing **$0.014944** (batch-optimistic 133,786 gas at 20.00000015 gwei, AVAX $5.58495)
=> **net -$0.014930 per claim**. The entire 632,324,065.431 WORM held by the four farms can realize at most
**$32.17** after AMM price impact yet requires 12,646,482 claims and **$188,986** gas. Cumulative profit is
monotonically decreasing; it never reaches $5. This package is complete for reproducibility/audit; do not broadcast
expecting profit.

## What the bug is

In the four live Chikn farms (`farmingWormLP_V1`, `farmingFeedDualRewardsLP_V1`, `farmingFertDualRewardsLP_V1`,
`farmingWormDualRewardsLP_V1`), `claimReward()` checks `activeFarm[msg.sender]`:
- If `activeFarm == 0`: it adds `baseFarm.rewardDebt` and resets `baseFarm` via `_updateNoFarmStaking`.
- If `activeFarm != 0` and `FARMLAND.ownerOf(activeFarm) == msg.sender`: it resets `stakedFarm[id]`.
- If `activeFarm != 0` and `FARMLAND.ownerOf(activeFarm) != msg.sender` (stale branch): it resets nothing and
  still calls `_payRewards(msg.sender, projection)`.
`wormClaimableView` uses `baseFarm[msg.sender].sinceTs` and the base cap `wormSiloByFarmSize(0) = 50e18 WORM` in
that branch, so after one priming cycle every `claimReward()` pays 50 WORM again and the projection stays 50e18
until the farm's WORM balance is exhausted. `withdraw()` calls `claimReward()` first and returns the staked LP.

## Files

- `test/ChiknFreshFork.t.sol` — fresh-pin fork proof: buys a listed Farmland via `buyToken`, activates on all four
  farms, transfers it away, stakes LP, repeats 10 claims per farm (40 calls = 2000 WORM), withdraws LP; negative
  controls (public mint reverts max supply; non-owner transfer reverts; normal base path resets); rate scaling.
- `script/Exploit.s.sol` — guarded Forge script with `vm.startBroadcast(PRIVATE_KEY)`, `STEP=prime|stake|claim|withdraw`,
  preflight checks (forSale/price, activeFarm stale, projection > 0, LP balance, chainId 43114).
- `tx_unsigned.json` — unsigned tx templates for prime/stake/claim/withdraw.
- `run.sh` — default `--dry-run` forks the latest-3 Avalanche block and runs the test; `--broadcast` requires
  `CONFIRM_BROADCAST=YES` + env key.
- `submit.sh` — guarded wrapper (default dry-run; refuses broadcast without explicit env confirmation).
- `foundry.toml` — Foundry config; `lib/forge-std/` is vendored test-only dependency (not listed in verdict.files).
- `../evidence/` — raw reads, fork log, listings scan, calculations, bridge quotes, reconciliation, siblings.

## Exact commands

Dry-run (no key needed, no tx sent; auto pins Avalanche latest-3):

```bash
bash run.sh --dry-run
```

Expected: `5 passed; 0 failed` with `buyToken_id: 5000`, `buyToken_gas: 126887`,
`total_worm_gained_40calls: 2000000000000000000000`, `totalSupply/maxSupply: 5000`,
`normal_path_negative_control: PASS`, and claimed/preview projection `50000000000000000000`.

Broadcast (only if deliberately overriding NO-GO; keys from env only). Run steps in order:
```bash
export CONFIRM_BROADCAST=YES
export PRIVATE_KEY=<from your secret env, never commit>
export PRIVATE_RPC_URL=<Avalanche C-Chain RPC / own node>
export FARM_ADDRESS=0x93c4F221Fb34483b6CA823B5DA40552bFb01c76B   # wormDual example
export FARM_ID=645                 # any active forSale listing; 645 is 0.5 AVAX
export SECOND_ADDRESS=<second address you control>
export MAX_NFT_PRICE_WEI=500000000000000000
export LP_AMOUNT=<LP wei>          # e.g. 10% of wormAvaxJLP = 4088699044594615776933
export CLAIMS=10
STEP=prime    bash submit.sh --broadcast   # buy Farmland, activate, transfer away
STEP=stake    bash submit.sh --broadcast   # approve LP + staking while activeFarm is stale
# wait seconds-minutes for the 50e18 WORM cap (see rates below)
STEP=claim    bash submit.sh --broadcast   # CLAIMS repeats of claimReward()
STEP=withdraw bash submit.sh --broadcast   # recover LP principal
```
Forge script simulation without sending (needs CONFIRM_BROADCAST=YES + PRIVATE_KEY in env):
`forge script script/Exploit.s.sol:Exploit --rpc-url "$PRIVATE_RPC_URL" -vvvv` (omit `--broadcast`).

## Live state at fresh pins

Dossier pin was 104357259; fresh state reads were made at Avalanche block **104427415** (hash
`0x35ca2d0661bf8518bd4f7c9be03be5c86804c6736c283d67dafaf09d99d1750a`, timestamp
2026-12-30T05:23:03Z), full listings scan at blocks 104427885-104427901, and the fork proof at block
**104428169** (hash `0xf56427c9c07646e0cb5704eba167e08d750cd446eb4d81d529eef1cdd94a08de`, timestamp
2026-12-30T05:36:35Z). Code is unchanged: SHA3-256 of fresh runtime code equals the dossier snapshot hash for
all four farms, WORM token, JLP pairs and Farmland proxy (dossier used SHA3-256, not keccak256).

| Farm | LP token | WORM balance (wei) | LP 100% rate (WORM/s) | cap time at 100% LP | cap time at 1% LP |
|---|---|---|---:|---:|---:|
| `0x85fdcA3741395B7F9faa70Bf7cc40f4AC89127FF` wormLP | eggAvaxJLP `0x3052...7ec7` | 521,997,199.594242864653061401e18 | 20.0438 | 2.4945 s | 249.5 s |
| `0xA268bb74031aa9De6E8cfca89709884646eb938f` feedDual | feedAvaxJLP `0x0170...dD0` | 53,386,878.393114073197472095e18 | 0.49428 | 101.16 s | 10,115.8 s |
| `0x8a9a93D2deA7DEc5340DE4CdAFffb57a398E488b` fertDual | fertAvaxJLP `0x3B90...3E5` | 21,041,787.672608582567496764e18 | 1.37568 | 36.35 s | 3,634.6 s |
| `0x93c4F221Fb34483b6CA823B5DA40552bFb01c76B` wormDual | wormAvaxJLP `0x1086...78b` | 35,898,199.771055448103201797e18 | 1.62975 | 30.68 s | 3,068.0 s |

Total WORM at risk: **632,324,065.431020968521232057 WORM** (unchanged from dossier). WORM totalSupply
2,214,859,681.137394109521251773. `farmingWormLP_V1` also holds 205 USDC (205,000,000 units) guarded by
`authorized`/Owner; `addAuthorized`/`removeAuthorized`/`transferOwnership`/`renounceOwnership` from an attacker all
revert `Ownable: caller is not the owner`, and `claimReward` pays WORM only.

### Permissionless Farmland acquisition (corrects dossier)

`Farmland` is a fixed 5,000 supply ERC-721 (`totalSupply() = maxSupply() = 5000`; `mint()` reverts "max supply") and
implements public fixed-price listings: owner calls `setPriceForSale(id, price, true)`; anyone calls
`buyToken(id)` with `msg.value >= price` (6% royalty paid out of `msg.value`). A full `lands(1..5000)` scan at blocks
104427885-104427901 found **667 active listings**, min price **0.5 AVAX** (ids 645 size20 and 2079 size50; 47 <= 1
AVAX; cheapest size120 1.39 AVAX id 2721/4729). The fresh fork at pin 104428169 bought id 5000 for 2 AVAX with
`buyToken(5000)` (gas 126,887) and used it to trigger all four farms with no privileged call and no victim.

## Exit liquidity and exact economics (summary; see ../evidence/calculations.json)

- Pools: WORM/WAVAX pair `0x10866fE002e9fcFD3f9Be92B6521Cdb4A9f8378b` (token0 WORM, token1 WAVAX) reserves
  352,025,024.364287279306122592 WORM / 8.975131917643289256 WAVAX; WORM/EGG pair
  `0xe028262199Eff4584Bcb728fa2c6e9d7A6E775E0` reserves 14.760330043926462096 EGG / 5,532.237084595977449814
  WORM; EGG/WAVAX pair `0x3052a75dfD7A9D9B0F81E510E01d3Fe80A9e7ec7` reserves 51,953,550.810131489094283690 EGG /
  975.683067767928747021 WAVAX. AVAX/USD Chainlink = $5.58495445 at pin 104427415. WORM spot = $1.4239e-7 via
  WAVAX, $2.7984e-7 via EGG.
- Per claim: 50 WORM sold via WORM/EGG -> EGG/WAVAX yields 2.46805e-6 WAVAX = **$0.000013784** (direct
  WORM/WAVAX only $0.000007098). Gas: single claim exec 141,011-153,058; 10-call batch avg 133,786-144,139 (fresh
  fork at pin 104428169); gas price 20.00000015 gwei => batch-optimistic cost **$0.014944**; standalone includes
  21,000 intrinsic => $0.018096. **Net per claim -$0.014930** (batch) / -$0.018096 (single).
- Break-even WORM price = $0.00029888/WORM = **1,068x** current via EGG / 2,099x via WAVAX.
- Max realizable exit for all 632,324,065.431 WORM (price-impact optimized split across both pools): **5.75938
  WAVAX = $32.166** (not the $90-$177 spot mark; the WORM/WAVAX pool only holds 8.975 WAVAX).
- Full drain needs 12,646,482 calls; gas 1.6919e12 units = 33,845 AVAX = **$188,986** => net **-$188,954**.
- Min capital: cheapest NFT 0.5 AVAX ($2.79) + wormDual LP for 5-min cap (10.23% LP = $10.25) + setup gas
  (~$0.096) + ETH->AVAX LiFi LayerSwap fee $0.087 + L1 send gas $0.193 = **~$13.42** (under $500). If you accept
  longer waits, LP capital can be dust; if you want <1 min, wormDual 100% LP ~$100 or faster farms need more.
- Cross-chain (ETH treasury): LiFi quote 0.01 ETH -> AVAX via LayerSwap: from $15.6952 to $15.6017, fees $0.0392
  fixed + $0.04787 LayerSwap (0.31%), L1 send gas $0.1931 (178,090 gas), ~16 s; fallback official Avalanche
  Bridge or CEX AVAX withdrawal (fee UNVERIFIED). AVAX -> ETH via LiFi gasZipBridge 0.5 AVAX ($2.7850) ->
  $2.7102, fixed fee $0.0070, gas $0.0151, ~8 s; fallback official Avalanche Bridge / CEX.

## Explorer links

- Avalanche: `https://snowtrace.io/address/<address>` or `https://avascan.net/address/<address>`

## Abort conditions

- chainId must be 43114; `CONFIRM_BROADCAST=YES` required; `STEP` must be known.
- `prime`: `lands(id).forSale` must be true, price <= `MAX_NFT_PRICE_WEI`, caller not owner; after buy `ownerOf ==
  attacker`; after transfer `ownerOf == SECOND_ADDRESS`. Abort if any listing price changes.
- `stake`: `activeFarm(attacker) != 0` and `ownerOf(activeFarm) != attacker` (stale state must be primed);
  `LP balance >= LP_AMOUNT`; abort if approve/staking fails.
- `claim`: `wormClaimableView(attacker) > 0`; abort if 0 (wait until 50e18 cap); abort if farm WORM balance is 0;
  abort if gas price/AVAX price makes net worse than -$0.01 (always is).
- `withdraw`: LP amount <= staked; abort if farm LP balance insufficient.
- Worst-case loss: Farmland NFT price 0.5 AVAX ($2.79) plus LP round-trip fees/slippage (~2-5% at small size,
  ~$0.3-$1) plus gas (~$0.2) plus bridge costs (~$0.28) => ~$4-$6; if you bought a larger listing or sized LP for
  fast cap, up to ~$15-$30. If the exploit fails after buying the NFT, resell via `setPriceForSale` (from the
  current NFT owner, including SECOND_ADDRESS) at a loss; LP principal is recoverable via `withdraw` then removing
  liquidity.
- Copycat/ordering: Avalanche C-Chain has no Flashbots-style private relay; txs enter the validator mempool.
  Mitigation: direct own-node RPC (`PRIVATE_RPC_URL`), batch claims in one helper contract, and dynamic listing
  selection (667 forSale NFTs). A copycat cannot redirect your `claimReward()` WORM payout, but can drain shared
  farm WORM first (dust anyway) or buy the specific listed NFT first (use another listing).
- Note: do not broadcast this package for profit: NO-GO because per-call net is -$0.01493 and max exit is $32.17
  versus $188,986 gas for full drain; cumulative net never reaches $5.
