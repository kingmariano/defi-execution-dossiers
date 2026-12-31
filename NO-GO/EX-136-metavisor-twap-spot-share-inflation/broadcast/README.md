# EX-136 — Metavisor TWAP/spot share inflation — Polygon — NO-GO audit package

**Verdict: NO-GO / `no_go`.** This package is complete and guarded so the path is auditable
and reproducible, but it must **not** be broadcast for profit: live fork execution at the
pinned state yields only **0.773030 USDC gross** (`~$0.77`), and after Polygon gas, funding
bridge, and USDC→ETH repatriation the all-in net is **$0.6534** (leftover POL marked to
market: $0.6799). The GO bar is `>= $5`; the absolute mathematical ceiling before any
manipulation cost is **$1.267** (`51.739092 USDC idle × (k−1)/k`, `k < 1.0251`), so no size
or loop can reach $5 or even $2 net. No broadcast unless you explicitly set
`CONFIRM_BROADCAST=YES_I_UNDERSTAND_BROADCAST`.

## Bug path exercised by the package

Polygon vault clone `0x0c01151D4c9A35bd1A0B6De554fB6d04dc5984db` (implementation
`0x9617Ec98f57586b44a7EF0c6ac25C61988597C18`, linked helper
`0x498f869cdfa59076c11fed54212bcd30ababe6d2`, verified solc 0.8.19 viaIR-200 runtime hashes
match deployed bytecode):

1. `deposit()` and `withdraw()` are guarded by `validateTwap()`, which only requires the
   Uniswap V3 **spot** price to be within `priceThreshold = 10250 / 10000` (±2.5%) of the
   60-second TWAP.
2. `computeShares()` values the deposit and existing reserves using the raw
   `pool.slot0()` tick, not the TWAP. Moving spot upward inside the ±2.5% band inflates the
   value credited to a large token0 (WPOL) deposit, minting too many shares and letting the
   depositor withdraw part of the vault's idle token1 (USDC) reserve.
3. `MetavisorAttacker` executes atomically inside a Balancer V2 zero-fee flash loan:
   borrow `805,000 WPOL` + `400 USDC`; move spot up ~2.49% (factor `1.012380` on
   `sqrtPriceX96`; spot/TWAP ratio ~1.0249 ≤ 1.025); `deposit(800,000 WPOL, 0, 0, 0)`;
   restore spot to `sqrt0`; `withdraw(shares, false, 0, 0)`; buy back the small WPOL
   shortfall; repay Balancer; forward USDC profit to owner.

At pinned Polygon block **`99628950`** (`0xd3c4671bde2a0c6b2606b2991e2c8ba07ca019826c776e0c28043d5c1c530b37`,
timestamp `1798148958`), fresh fork execution:
- `sqrtPriceX96 = 18830979847126455609140`, tick `-305063`, 60s TWAP tick `-305063`
  (tickCumulatives difference `-18,303,780`), `getVaultStatus = [34,627,837,554,368,968,671
  WPOL raw, 0, 0, 0, 228,056,305,241,889]`, idle USDC `51,739,092` raw ($51.739092), idle WPOL
  dust `128,191` raw; `totalSupply = 93,110,496`; `vaultSpec(registry) = (150, 15, 60, 10250)`.
- Fresh fork `MetavisorAttacker` attack: **profit `773,030` USDC raw**, gas `1,843,056`
  total (deploy `1,127,567` + attack `715,489`). Sweep table (USDC raw):
  D=1,000 → 240,670; 3,826 → 559,676; 5,000 → 601,721; 10,000 → 683,390; 20,000 → 722,326;
  50,000 → 750,098; 100,000 → 764,482; 300,000 → 766,142; 800,000 → 773,030 (optimal within
  Balancer's 869,208.88 WPOL live balance). Evidence: `../evidence/fork_sweep_fresh.log`,
  `../evidence/attacker_contract_fork.log`.

## Addresses and live-state pins

| Item | Value |
|---|---|
| Chain | Polygon (chain ID 137) |
| Vault (EIP-1167 clone) | `0x0c01151D4c9A35bd1A0B6De554fB6d04dc5984db` (45 bytes, codehash `0xa79495b160aca0c95f11cfd8cd59ddedb83b6dad7a213e9691d818da553f7efc`) |
| Vault implementation / vaultMaster | `0x9617Ec98f57586b44a7EF0c6ac25C61988597C18` (20,637 B, `0x8d0387b1068e435408c8131ef1420cf4a3464d26aa4efca4354ce6a5b0e9faae`) |
| UniswapInteractionHelper (library) | `0x498f869cdfa59076c11fed54212bcd30ababe6d2` (2,670 B, `0xd6c31af944ac65b8da64e177145e4b29067afbb6ece9e292b8ec7827e26be6f9`) |
| Registry | `0x25f47fEF4D6471a8b9Cb93197E1bdAa4a256EE23` (owner `0xb133FE8a5184C5e8d897b38d5F60dFD789a27f12`; `openDeploy=false`, `openRescale=false`, `swapPercentage=5000`, feeNumerator 2000) |
| Uniswap V3 pool | `0xA374094527e1673A86dE625aa59517c5dE346d32` (WPOL/USDC.e 500 = 0.05%), codehash `0x230caddacc60e8bb7a5efebd2d7589022adfecd4b86140fae1835eb7ba8cedca` |
| WPOL (token0) | `0x0d500B1d8E8eF31E21C99d1Db9A6444d3ADf1270` (18 dec, symbol WPOL) |
| USDC.e (token1) | `0x2791Bca1f2de4661ED88A30C99A7a9449Aa84174` (6 dec, symbol USDC) |
| Balancer V2 Vault (flash lender) | `0xBA12222222228d8Ba445958a75a0704d566BF2C8` (0% flash fee; live WPOL `869,208.875644342079599832`, USDC `399,523.482214`) |
| Aave V3 Polygon Pool (checked, not used) | `0x794a61358D6845594F94dc1DB02A252b5b4814aD` (5 bps premium; aWPOL underlying `28,308,031.973041716541249952`, aUSDC `1,727,880.582658`) |
| Aave Data Provider | `0x69FA688f1Dc47d4B5D8029D5a35FB7a548310654` |

Fresh evidence: `../evidence/live_state_ex136.json` (raw calls at block 99628950),
`../evidence/compile_equivalence.json`, `../evidence/verified_source_snippets.json`.

## Required environment (names only; never commit values)

```bash
export RPC_URL="<Polygon RPC; use a protected/private RPC for audit simulation>"
export PRIVATE_KEY="<broadcaster key; env only>"
```

No keys/key-bearing URLs are stored in this folder. Scripts print only preflight values.

## Commands (from `broadcast/`)

Dry-run / simulation (default; no transaction sent; Foundry 1.10.1; for exact reproduction
run against an archive RPC pinned at block `99628950`; current-state dry-run will revert if
pool/TWAP moved and is an abort):

```bash
RPC_URL="$POLYGON_RPC" PRIVATE_KEY="$PRIVATE_KEY" ./run.sh
```

Broadcast (ONLY explicit confirmation; NOT recommended / NO-GO economics):

```bash
CONFIRM_BROADCAST=YES_I_UNDERSTAND_BROADCAST RPC_URL="$POLYGON_PRIVATE_RPC" PRIVATE_KEY="$PRIVATE_KEY" ./submit.sh
```

Unsigned raw transactions: `unsigned_tx_deploy.json` (chainId 137, creation bytecode matching
freshly compiled `src/MetavisorAttacker.sol`, gas `0x155cc0`, maxFee 400 gwei) and
`unsigned_tx_attack.json` (call `attack()` selector `0x9e5faafc`, gas `0xdbba0`, maxFee
400 gwei; `to` placeholder = deployed attacker address). Sign only on your own machine.

## Preflight checks / abort conditions (enforced by `run.sh`)

Aborts before broadcast if:
1. `cast chain-id` ≠ 137.
2. Implementation, helper, or pool runtime codehash differs from the recorded hashes.
3. Balancer V2 Vault WPOL balance < `805,000e18` or USDC balance < `400e6` (flash liquidity
   insufficient for the 800,000 WPOL optimal size).
4. `registry.vaultSpec(vault)` no longer has `priceThreshold = 10250` (or call fails).
5. Vault idle USDC balance < `50,000,000` raw (~$50; baseline `51,739,092`; profit drops if
   idle reserve was swept).
6. `--broadcast` without `CONFIRM_BROADCAST=YES_I_UNDERSTAND_BROADCAST`.

If any check fails, do not bypass; re-run live-state analysis. The attack itself is atomic:
if `validateTwap` fails after the manipulation or any swap/withdraw step reverts, the entire
flash loan transaction reverts with no state change.

## Expected output / explorer links

- Deploy tx: `MetavisorAttacker` at nonce N; `attack()` tx at nonce N+1 emits
  `Profit(USDC, 773030)` at the pinned state; owner (broadcaster EOA) receives
  `0.773030 USDC` (6 decimals) on Polygon. Gas total ~1,843,056 at 276 gwei ≈ `0.5087 POL`
  (~$0.0292) at the pinned gas price; it is **not** profitable enough to be a GO: net after
  bridge/funding is `$0.6534`.
- Explorer: vault `https://polygonscan.com/address/0x0c01151D4c9A35bd1A0B6De554fB6d04dc5984db`,
  pool `https://polygonscan.com/address/0xA374094527e1673A86dE625aa59517c5dE346d32`,
  Balancer `https://polygonscan.com/address/0xBA12222222228d8Ba445958a75a0704d566BF2C8`.

## Cross-chain funding / exit (ETH treasury)

- **ETH → Polygon gas:** Relay v2 native ETH `0.0001 ETH` (chain 1) → native POL (chain 137)
  `2.167380243997989178 POL` (min `2.062262302164086703 POL`), impact `$0.0321`, ~1 s; live
  quote in `../evidence/bridge_quotes_relay.json` (`eth_0001_to_poly_native` key is amount
  1e14 wei = 0.0001 ETH). Polygon gas consumes `0.5086836406797404 POL`; leftover
  `1.6586966033182486 POL` returns via Relay to `0.000043829494410067 ETH` (min
  `0.000041677466234532 ETH`, impact `$0.0267`, ~4.5 s; `../evidence/relay_leftover_pol_quote.json`).
  Fallback: keep leftover POL as gas; or CEX/bridge POL→ETH.
- **Polygon profit → Ethereum:** primary Relay v2 `0.773030 USDC.e` (Polygon
  `0x2791...4174`) → native ETH `0.000475819847136588 ETH` (min
  `0.000455454757679142 ETH`, fee+impact `$0.0284`, ~4 s; value `$0.7448` at ETH $1565.30).
  Fallback: Relay to Ethereum USDC `0.731572 USDC` (min `0.700261`, impact `$0.0415`, ~4 s)
  then unwrap/swap; or keep USDC on Polygon. USDC.e is the canonical bridged USDC with deep
  Curve/Uniswap liquidity and Relay support.
- **All-in net now:** exit ETH `$0.74480` − funding input `$0.15653` + leftover POL→ETH
  `$0.06861` − origin funding tx gas `$0.00351` = **`$0.65338`** (leftover POL marked to
  market: `$0.6799`). Min capital `$0.1600` (funding input + origin gas), ≤ $500. Full
  arithmetic in `../evidence/calculations_ex136.json`.

## Private mempool / ordering

- **Polygon PoS:** no canonical permissionless Flashbots-protect relay; submit through a
  protected RPC (e.g. bloXroute Polygon protected endpoint / dRPC protected / your own
  node) set as `RPC_URL`. Do not submit to a public mempool: the attack transaction is
  atomic inside the Balancer flash loan and the two-tx package (deploy + attack) has a
  visible attacker address between txs, though `attack()` is `onlyOwner` so a copycat cannot
  call it; they could copy the vulnerability with their own contract. Because expected net
  is only ~$0.65, competition/copycat risk is economically irrational.
- The single `attack()` tx bundles manipulation + deposit + restore + withdraw + repay;
  copycat cannot interleave inside it. Worst-case loss if front-run/blocked: gas for a
  reverted tx (`0.5087 POL` ≈ `$0.029`) plus funding bridge fee (~$0.032), bounded <$0.10;
  flash principal is atomic and never at risk.

## Rollback / exit plan

- `attack()` atomicity: any failure reverts all pool/vault/Balancer state; no partial
  deposit or loan remains. No approvals remain to third parties (WPOL approval is to the
  vault for deposit; fallback WPOL buyback is via pool callback; contract ends with zero
  tokens).
- If the deploy tx succeeds and attack reverts, the attacker contract is owned by the
  broadcaster and holds no tokens; simply abandon it (loss = deploy gas only) or retry at a
  fresh pool state only after re-quoting.
- If attack succeeds, transfer the USDC profit to the `USDC→ETH` Relay flow as in
  `../evidence/bridge_quotes_relay.json`; do not leave funds in the attacker contract (it
  forwards all USDC profit to `owner` in the same tx).
- **Recommendation: NO-GO — do not broadcast for economic extraction.** The package remains
  for auditability/negative-control reproduction.
