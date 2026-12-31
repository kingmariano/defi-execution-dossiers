# EX-81 — Pear DAO (PEX) — BNB Smart Chain

**Verdict:** NO-GO · **Category:** no_go
**Confidence:** HIGH · **State checked at:** 2026-12-22T01:28:40Z / BSC block **140744900**
**Dossier:** `extractables/executable_now/EX-81-pear-dao-rebase-liquidity-sandwich.md` · **Broadcast package:** `broadcast/`

## 0. TL;DR

- **Bug is real, unchanged and atomic.** Pear `Vault` proxy `0x263e0910…` runs implementation `0xdb7e22a4…`. `rebase()` is public and only checks `now >= config["rebaseTime"]`; live `rebaseTime = 1,680,393,600` (Apr-2023) versus block timestamp `1,797,902,920`, so anyone can trigger `_adjustLiquidity()`. It reads the PEX/WBNB pair's spot balances and calls `router.addLiquidity(..., 0, 0, Vault, now)`, adding Vault WBNB + Mine PEX at the manipulated spot ratio with zero minimums.
- **Live state at pinned BSC block 140744900 is byte-for-byte the same relevant state as the dossier pin 140709602:** pair `71.358187686110894143 WBNB / 16,305,096.972152709681349553 PEX`, Vault `82.496981332158535595 WBNB`, Mine `137,132,863.358723232551427650 PEX`, Mine→Vault allowance `3,985,604.750259591297040394 PEX`, Vault proxy/impl code hashes unchanged. `rebase()` simulation succeeds; fork tests reproduce the dossier PoC exactly.
- **Re-derived optimum (fork, block 140744900):** sell `X = 3,487,284.981892253910316606 PEX` → `Vault.rebase()` pulls `3,985,604.750259591296805911 PEX` from Mine and spends `11.842861224118586996 WBNB`, minting LP to Vault → buy back with `12.546928802189532540 WBNB` → attacker ends with **+90,880.147392781482824541 PEX**. The dossier's 3.4M test reproduces exactly (`+85,029.864414096946121863 PEX`). Profit slice sold to WBNB = `0.371722222219643499 WBNB` = **$163.49** at live BNB $439.82; after BSC gas (~$0.025) and Relay BSC→ETH (~$0.37 fee/impact) + gas-funding bridge fee (~$0.11), **max net to ETH treasury ≈ $162.50** (spot PEX valuation of the same profit would be $174.93 before exit slippage).
- **Decisive blockers (NO-GO):** (1) **Capital gate:** absolute break-even needs `852,790 PEX` (~$1,641); clearing $5 net after all costs needs `1,156,406 PEX` (**$2,226.05**, shortfall **$1,726.05** vs the $500 wallet budget); max extraction needs `3,487,285 PEX` (**$6,712.66** all-in). (2) **Required PEX inventory is not acquirable permissionlessly through a DEX/bridge at scale:** the only material PEX pool is the target pair itself ($60.7k reserve); buying 1.14M–3.49M PEX from it raises pair WBNB above Vault WBNB and breaks the rebase precondition, and a full WBNB-only buy→manipulate→sell simulation is loss-making (best **-0.001217 BNB** over 0.25–30 BNB spend grid). Other PEX pools hold <$1.11; Aave V3 BSC Pool / Balancer V2 Vault hold 0 PEX; no active CEX listing was verified. Only an existing PEX holder or a private OTC seller can execute.
- **Flashloans are impossible:** no external PEX lender/liquidity; same-pair Pancake V2 flash swap cannot nest `rebase()` because `pair.mint` is locked (fork reverts `Pancake: LOCKED`). **Not loopable:** one-shot; max cycle consumes the Mine allowance to 234,483 wei and leaves pair WBNB 83.20 > Vault WBNB 70.65.
- **What flips a NO-GO:** if the executor already holds ≥1,156,406 PEX (or sources it OTC at ≤ pair spot without touching the pool) — then **GO `capital_gated`**, min capital ~$2,226.05 for ~$5 net or ~$6,712.66 for max **$162.50 net**; alternatively a genuine third-party PEX flash lender with fee < profit would make it atomic/zero-capital (none exists).

## 1. Dossier re-derivation against live state

**Pinned block:** BSC **140744900** (`0x86398c4`), hash `0x2ed86b9b7e79138625cae9e8755e0c02993c91599f79005373d4733d102f3127`, parent `0xd5c6933fe7085eecbe3361ac2482c8b3ce2cd5f4da193305f72675974661c030`, timestamp `1797902920` (**2026-12-22 01:28:40 UTC**). Raw state reads saved in `evidence/bsc_live_rpc_reads.json` at that block (`eth_call`/`eth_getStorageAt`/`eth_getCode` with explicit block `0x86398c4`), header raw in `evidence/bsc_pinned_block_header.json`, code hashes in `evidence/bsc_code_hashes.json`.

| Role | Address | Live at block 140744900 |
|---|---|---|
| Vault proxy | `0x263e0910C8c1B77B80CB9947B0FAC3735a6FEf4C` | runtime 1,585 B, keccak `0x176485793f40092648fb991f7d45554db35ba9dec9c81f745f44e80423816622`; EIP-1967 admin slot `0x33B229e7AAb22D9A75C0594c10Ca95E0a6ba1965` (same as `governor()`), impl slot `0xdb7e22a4…` |
| Vault impl | `0xdb7e22a47e90b41c1742b096c640419cc6b78472` | runtime 6,776 B, keccak `0xd7d8d01da46a4b99878cf40158eb7236a2f509f643c70ff42a6e8cd0b572f105` — matches dossier |
| DOTC proxy / impl | `0x8996Da635aFabd360fbABB80e7Be5028324B8323` / `0x72e15bfe…` | `dotc()` = DOTC; `getConfig` returns `rewardToken=PEX`, `pairTokenA=WBNB`, `swapFactory=0xcA143Ce…`, `swapRouter=0x10ED43C7…`, `mine=0xe85231a4…` |
| PEX token | `0x6a0b66710567b6beb81A71F7e9466450a91a384b` | `PEAR DAO`/`PEX`/18dp, totalSupply `1,000,000,000 PEX`, minter EOA `0x148d96c4…` |
| Mine proxy / impl | `0xe85231a4Eaa69169c1DDE01dDDD933087aa0C272` / `0x65e7110c…` | `137,132,863.358723232551427650 PEX`; allowance to Vault `3,985,604.750259591297040394 PEX` |
| PEX/WBNB pair | `0x5ca96E8bDe0Bc587DaC9e02422Fd205b1102DAa4` | `getReserves()`: `16,305,096.972152709681349553 PEX` / `71.358187686110894143 WBNB`, last-swap ts `1,797,274,811`; total LP `32,383.423223132006321062`; Vault LP `29,890.002590393404498544` |
| Router | `0x10ED43C718714eb63d5aA57B78B54704E256024E` | Pancake V2 router, runtime keccak `0x69aef35d…` |
| Other PEX pools | ApeSwap `0x93FDbdBcc26E800F674C726DD72028efBaB4615E`; Cake/PEX `0x1b64933a1e399a5b7e848f9cf361ca902f0ca0c3` | reserves tiny: 144.3986 PEX / 0.000637 WBNB and 282.284 PEX / 0.4099 CAKE (Gecko reserve $0.69 / $1.11) |

**Exact bug path in deployed source** (`evidence/source_vault.sol`, verified `vault.sol`, solc 0.6.12):
- `function rebase() public { uint time = config[_rebaseTime_]; if(now < time) return; config[_rebaseTime_] = time.add(period); _adjustLiquidity(); }` — no caller restriction, no pause, `rebaseTime` configurable only by governance but currently `1680393600` (`0x6428c580`), ~1.175e8 s stale.
- `_adjustLiquidity()` reads `curBal = IERC20(tokenA).balanceOf(pair)` and `tknBal = IERC20(rewardToken).balanceOf(pair)`, computes `curTgt = (IERC20(WBNB).balanceOf(vault)+curBal)*lpCurMaxRatio/1e18` (=50%), `needTkn = tknBal*curTgt/curBal - tknBal` capped by `tknTgt - tknBal`, then `_addLiquidity(curTgt-curBal, needTkn)`.
- `_addLiquidity()` transfers `needTkn` PEX from `Mine` via existing allowance, approves router, and calls `router.addLiquidity(WBNB, PEX, value, amount, 0, 0, Vault, now)` — **both minimums zero**, no TWAP, no fair-ratio check.
- Vault config at pin: `rebasePeriod=28800`, `lpTknMaxRatio=1e17` (10%), `lpCurMaxRatio=5e17` (50%), `factorPrice20=1.1e18`. `eth_call` `rebase()` from `0x…bEEF` at block 140744900 returns success (`0x`); state change proven on fork: direct call spends `5.569396823023820726 WBNB` and pulls `1,272,587.746696343381822086 PEX` from Mine, minting LP to Vault and paying caller nothing.

**What changed since dossier pin (140709602)?** Nothing in the vulnerable state: pair reserves, Vault WBNB, Mine PEX, allowance, Vault WBNB/LP, `rebaseTime`, and code hashes are identical across the 35,298-block gap. Pair last swap was `1797274811` (before the dossier pin; no swaps since). Fork tests at block 140744900 pass 7/7 (`evidence/fork_test_output.log`): live-state match; direct-rebase-caller-gets-nothing; no-rebase round trip loses; 250k PEX (<$500) loses; same-pair flash-swap rebase reverts `Pancake: LOCKED`; 3.4M PoC exact; max optimized + realized slice.

**Difference table**

| Dossier claim | Live observation at block 140744900 | Difference / assessment |
|---|---|---|
| Pin 140709602; state values listed | Identical reserves/Vault WBNB/Mine balance/allowance; new pin 140744900 (block timestamp 1797902920) | No state drift; bug still live. Pair last swap unchanged at 1797274811. |
| PoC at X=3.4M: +85,029.864414096946121863 PEX, Vault 11.71287668 WBNB, Mine 3.9072M PEX | Fork reproduces exact `85029864414096946121863` wei PEX, `11712876680981102174` WBNB, `3907204552071404818735211` PEX | Exact match. |
| PoC profit ≈ 0.3721 WBNB ≈ **$163.6** at snapshot price | Profit is in PEX; selling the 85,029.864 profit slice after the cycle yields only `0.348596454038027091 WBNB` = **$153.32** at live BNB $439.82 (before bridge/gas); net to ETH ≈ **$152.5**. At optimized X=3,487,284.98 PEX, profit is 90,880.147 PEX → `0.371722222219643499 WBNB` = **$163.49**; net to ETH **$162.50** | Dossier valued PEX profit at spot without exit slippage. Re-derived USD is lower by ~6.6% for spot-to-WBNB exit; max PEX amount is higher by 6.88%. |
| Capital gate `~1.5M–3.48M PEX` | Absolute break-even X = `852,790 PEX` (~$1,641); $5 net after bridge/gas X = `1,156,406 PEX` ($2,226.05); allowance-capped max X = `3,487,284.98 PEX` ($6,712.66 all-in) | Dossier's lower bound is slightly conservative for raw POSITIVE PEX profit; minimum viable USD capital is $2,226.05, still far above $500. |
| "Any PEX holder/whale (or an off-pair lender/CEX withdrawal) can execute" | No PEX flash lender; other pools <$1.11; Aave V3 BSC Pool/Balancer Vault PEX balance 0; no active CEX listing verified; buying inventory from the target pair breaks the precondition and full WBNB-only simulation loses (best -0.001217 BNB) | Dossier's "any holder/whale" is true only for pre-existing inventory or private OTC; **token not acquirable through DEX/bridge at sane size** — decisive NO-GO per campaign brief. |
| No permissionless PEX flash lender; sandwich is one-shot | Confirmed: same-pair flash swap reverts `Pancake: LOCKED`; max cycle exhausts allowance (234,483 wei left) and flips pair WBNB 83.20 > Vault WBNB 70.65; 2-cycle grid search finds no feasible positive second cycle | Confirmed; one-shot, not loopable. |
| Legacy Pear vaults residual | Legacy Vault proxy `0xbb736d0d…` has same runtime code hash but only ~5.11 PEX + 0.0003 WBNB + tiny LP at pin; legacy DOTC/Bank/staking balances are dust (~0.001–$0.01) | No material sibling; not worth separate execution. |
| Dossier said no prior rebase consumption | Live allowance remains full `3,985,604.750259591297040394`; Vault WBNB unchanged; pair reserves unchanged | Confirmed no intervening rebase/exploit at pin. |

**Is the bug still present/reachable?** Yes: deployed code hashes match; `rebase()` callable permissionlessly; `rebase()` eth_call simulation at pin succeeds; fork test executes the full sandwich. No pause or guard found. Vault admin/governor is Gnosis Safe `0x33B229…` (from `evidence/bsc_live_rpc_reads.json`).

## 2. Cross-chain funding and repatriation (ETH treasury)

Live prices used: **BNB $439.82312595**, **ETH $1478.01**, **ARB $0.10258577**, **USDC $0.999884** (DefiLlama coins API, 2026-12-22 ~01:37Z, saved `evidence/prices_liquidity.json`). Pair-implied PEX price = `BNB × 71.358187686 / 16,305,096.972` = **$0.0019248571**. GeckoTerminal separately showed PEX ≈ $0.00320 with its older quote price; the pair-implied value is used for internal consistency with WBNB exit. Live bridge quote raw JSON: `evidence/bridge_quotes.json`.

**ETH → BSC (gas-token acquisition):**
- **Primary — Relay intent bridge (api.relay.link), native ETH → native BNB.** Live quote: `0.01 ETH ($14.782) → 0.033355920884617597 BNB ($14.672)`, fee `$0.110094` (relayer/gas, ~0.74% for $14.78), estimated time **1 s**, minimum output `0.0326888 BNB`; quote route deposit contract `0x4cd00e387622c35bddb9b4c962c136462338bc31` on Ethereum. Failure modes: solver unfilled/quote expiry/refund delay, intent contract risk, source-chain gas spike. Fallback: Binance CEX ETH/USDT → BEP20 BNB withdrawal (KYC; network fee/confirmations per live Binance schedule; ~minutes), or bridge USDC via Stargate V2/LayerZero then swap to BNB (not live-quoted here; UNVERIFIED).
- **Gas needed on BSC:** `eth_gasPrice` at pin = `50,000,000 wei` (0.05 gwei); helper deploy + approve + execute fork path measured 1,126,748 gas → ~0.000056 BNB (~$0.025). Keep ~0.001–0.005 BNB for variance. Funding 0.01 ETH via Relay leaves ~0.033 BNB working gas; the $0.110 bridge fee is counted as cost.

**BSC → ETH (repatriation of profit):**
- Profit is realized as WBNB. After the atomic sandwich, sell the profit slice (`0.371722222219643499 PEX`-profit equivalent) on the same Pancake router → `0.371722222219643499 WBNB`; unwrap WBNB→BNB (`withdraw()` ~30k gas), then bridge.
- **Primary — Relay native BNB → native ETH.** Live quote for exactly `0.371722222219643499 BNB ($163.506 at quote) → 0.110037605359645408 ETH ($162.658 at quote)`, relayer fee `0.00083403457417502 BNB` ($0.3669) + gas `0.000002319 BNB` ($0.001), **estimated time 4 s**, minimum output `0.1078368532524525 ETH`, total impact -0.51%. Failure modes: solver liquidity/quote expiry/refund, source confirmation; fallback: Binance CEX BNB BEP20 deposit → ETH ERC20 withdrawal (~10–60 min, KYC/trade ~0.1% + withdrawal fee), or Stargate V2 BSC→Ethereum WBNB→WETH (UNVERIFIED live quote), or hold BNB/USDT on BSC if treasury accepts.
- **Net repatriated value:** `0.110037605359645408 ETH × $1478.01 = $162.64` output; minus BSC gas $0.0248 and ETH→BSC gas-funding bridge fee $0.11 = **≈$162.50 net to ETH treasury** at optimized max. If the user already holds BNB for gas, net ≈$162.61. This assumes the executor already controls the PEX principal; the principal itself is not priced as a cost but remains the executor's PEX inventory (not converted). Liquidating principal back to WBNB would incur the huge pool price impact and is not the profit model.

## 3. Private mempool / front-running

- **BSC is EVM with a public mempool and validator builders.** Private route: **bloXroute BSC Protect RPC** `https://bsc.rpc.blxrbdn.com` (docs: routes tx privately to block proposers/builders, 48Club/blockrazor/jetbldr options; auth/API key may be required and was not tested — UNVERIFIED availability) or **48Club/Puissant private transaction**. Submission command from `broadcast/`: `CONFIRM_BROADCAST=YES PRIVATE_RPC_URL=https://bsc.rpc.blxrbdn.com ./run.sh --broadcast` (env names only; Forge script sends through `PRIVATE_RPC_URL` with `--slow`). Never submit the atomic helper call to the public BSC mempool without acknowledging front-run risk.
- **Copycat/front-run analysis:** The helper executes sell → `rebase()` → buy-back atomically, so a searcher cannot insert between steps or steal intermediate WBNB. However (a) a competing PEX holder can replicate the atomic tx or call `Vault.rebase()` first, consuming ~1.27M PEX of the 3.9856M allowance and changing pair/Vault state; (b) public mempool observers can race with same-block gas priority if they hold PEX; (c) a copycat calling `rebase()` alone gets nothing but spoils value for everyone, so private submission and preflight are important. Because the required inventory is scarce and no external market exists, the realistic copycat set is existing PEX holders/whales; still, private route required.
- **Result if front-run:** state session is one-shot; if another tx lands first, our helper's `NO_PROFIT` guard reverts atomically, costing only gas (~$0.03) and bridge funding fees if already spent; PEX inventory remains with caller.

## 4. Flashloan feasibility

| Hypothesis | Provider / interface / asset / amount / fee | Proof / result |
|---|---|---|
| Atomic flashloan of PEX to sell | No Aave V3/Balancer/Uniswap V3/Morpho/Euler BSC PEX market; Aave V3 BSC Pool (`0x6807dc92…`) PEX balance = 0, Balancer V2 Vault (`0xBA1222…`) PEX balance = 0; PEX total supply 1B, only 16.3M in main pair, 2.42M staked in StakingPool, 431.8k in BuyerStaking | **Impossible / no lender.** Exhaustive list of every BSC lender `UNVERIFIED`, but no external PEX liquidity exists to borrow. |
| Same-pair Pancake V2 flash swap | Borrow PEX from `0x5ca96e…` via `swap(0, X, to, data)` and call `rebase()` in callback | **Reverts `Pancake: LOCKED`** (fork test `test_negative_same_pair_flashswap_rebase_reverts`): pair lock blocks nested `swap`/`mint`; `Vault._addLiquidity` calls `router.addLiquidity` → `pair.mint`. Also borrowing PEX removes PEX from pair (wrong price direction). |
| Acquisition-only flashloan (borrow WBNB → buy PEX from pair) | Borrow WBNB, buy PEX, run sandwich | **Not profitable / breaks precondition.** Buying PEX raises pair WBNB; full fork/Decimal grid over 0.25–30 BNB buys and 0–100% resale gives best net **-0.001217 BNB**; if pair WBNB rises above Vault WBNB, `curTgt <= curBal` and `rebase()` adds nothing. |
| LP/receipt/PT-token flashloan | Vault/Pair LP, StakingPool 2.42M PEX shares | **Absent**: no LP/PEX receipt lending or flash market; StakingPool holds user-staked PEX with only user `withdraw`; cannot borrow. |
| Flashloan + collateralised loop / non-atomic borrow | Borrow PEX or WBNB against collateral from BSC lender, or OTC borrow | **No PEX market/collateral market.** Non-atomic WBNB borrowing does not solve inventory; non-atomic PEX borrow requires a counterparty/lender (not permissionless). Profit at max is one-shot; no loop to repay capital over time. |
| **Verdict** | — | **Impossible** for atomic PEX flashloan; **unnecessary** for capital (gas is dust) but **capital/inventory gate remains**. No flashloan fee applies because none is feasible. |

## 5. Minimum capital and loopability

All-in minimum capital includes PEX principal at pair-implied spot + BSC gas + ETH→BSC gas-funding bridge fee + exit bridge cost/slippage; no flashloan fee (unavailable). Arithmetic saved in `evidence/calculations.json`.

| Case | X (PEX) | Principal @ $0.001924857 | + gas/funding/exit costs | All-in capital | Net to ETH USD | vs $500 |
|---|---:|---:|---:|---:|---:|---|
| Absolute break-even | 852,790.29 | $1,641.50 | ~$0.39–0.50 | **$1,641.99** | ~$0.00 | **shortfall $1,142** |
| Minimum for ≥$5 net | 1,156,405.79 | $2,226.05 | ~$0.4 | **$2,226.05** | **≈$5.00** | **shortfall $1,726** |
| Dossier PoC X=3.4M | 3,400,000 | $6,544.51 | ~$0.5 | $6,545 | **≈$152.5** (realized) | shortfall $6,045 |
| **Optimized max** | **3,487,284.98** | **$6,712.53** | gas $0.0248 + funding $0.1101 | **$6,712.66** | **≈$162.50** | **shortfall $6,212.66** |
| Under-$500 control | 250,000 | $481.21 | — | ≤$500 | **loss -930.4727 PEX (~-$1.79)** before fees | unprofitable |

- **Fits $500?** **No.** No size reachable with $500 clears even the break-even point; the cheapest profitable size needs ~$1,642 and ≥$5 net needs $2,226. Under-$500 fork control: X=250,000 PEX → `attackerEnd - attackerStart = -930.472734412000208308 PEX` (fork log `test_negative_under_500_budget_unprofitable`). That is a decisive budget shortfall.
- **Token acquisition cost:** if PEX were purchasable at pair spot, principal is as above; in reality buying from the pair is not viable (see §4/§6) — external holder/OTC required. No lockup; principal is held as PEX inventory.
- **Loopability:** **false; loops = 0 (one-shot)**. Binding constraints: (1) Mine allowance `3,985,604.750259591297040394 PEX` is consumed almost completely by the max cycle (only 234,483 wei remains); (2) after the cycle pair WBNB = `83.201048910229481139` > Vault WBNB = `70.654120108040325057`, so `curTgt <= curBal` and a direct second `rebase()` adds nothing; (3) a 2-cycle grid search over X1/X2 up to inventory found **no feasible positive second cycle**. Stop condition: single execution; do not retry after a third party consumes allowance or after pair state shifts.

## 6. Maximum profit and siblings

- **Optimizer:** for X PEX sold, `outW = rW·(0.9975X)/(rP+0.9975X)`; Vault adds `needW=(vW+rW')/2-rW'` and `needTkn = rP'·(needW/rW')` (capped by allowance); buy-back `outP = (rP'+needTkn)·0.9975·outW/(rW'+needW + 0.9975·outW)`. Profit = `outP - X`; maximum occurs at the allowance boundary `needTkn = 3,985,604.750259591297040394 PEX`, i.e. **X = 3,487,284.981892253910316606 PEX → +90,880.147392781482824541 PEX** (`evidence/calculations.json`; fork logs). Profit function values from model/fork: X=1M → +1,158.66 PEX; X=2M → +19,548.1; X=3M → +60,994.5; X=3.4M → +85,029.864; X=3.487285M → +90,880.147. X>~3,487,285 PEX reverts in `Mine.transferFrom` because `needTkn > allowance`.
- **Realizable profit vs spot:** spot value of 90,880.147 PEX at pair $0.001924857 = **$174.93**. Selling only the profit slice into the post-cycle pool yields `0.371722222219643499 WBNB` = **$163.49**; after BSC gas and round-trip bridge funding = **$162.50** net to ETH. The remaining X principal PEX stays in the attacker's inventory and is not counted as profit. If the attacker must liquidate all X+profit PEX, slippage on 3.49M PEX against the ~20.2M PEX pool is severe and principal loses value; that is why PEX inventory must be pre-held/OTC, not bought and dumped.
- **Caps:** Mine allowance (3.9856M PEX) caps Vault PEX contribution; Vault WBNB 82.50 caps WBNB side; pair exit depth ~$60.7k caps profit slice exit; no flashloan/loop scaling.
- **Sibling / duplicate table:**

| Target | Chain | Address | TVL / liquidity | Estimated extractable | Status | Evidence |
|---|---|---|---:|---:|---|---|
| **Pear DAO Vault (target)** | BSC | `0x263e0910…` / impl `0xdb7e22a4…` | Vault 82.497 WBNB + 1,588.35 PEX + 29,890 LP; Mine allowance 3.9856M PEX | max 90,880.147 PEX = $162.50 net | live vulnerable; NO-GO due capital/inventory | `evidence/bsc_live_rpc_reads.json`, `calculations.json` |
| Legacy Pear Vault | BSC | `0xbb736d0d3a8841c7ce999313889ee40067533b71` | 5.11 PEX + 0.0003 WBNB + 6.078e14 LP | <$0.01 | legacy residual; same code hash, no material allowance | dossier lineage / `addresses/pear-dao.json` |
| Legacy Pear DOTC/Bank/staking (`0x5fafea86…`, `0xdd0b278b…`, `0x9c41c4b6…`, etc.) | BSC | various | dust (≤120 PEX or ≤$0.001 stablecoins) | <$0.25 total at spot, no allowance path identified | legacy residual | `addresses/pear-dao.json`, `pear_creations_state.json` |
| PEX/WBNB ApeSwap | BSC | `0x93FDbdBcc26E800F674C726DD72028efBaB4615E` | $0.69 | 0 (too shallow; no Vault hook) | dust | `evidence/pex_markets_geckoterminal.json`, raw reads |
| Cake/PEX / PEX-USDT / PEX-BUSD | BSC | `0x1b6493…`, `0xf06916…`, `0xed98c8…` | $1.11 / $0.00085 / $0.00035 | 0 | dust | GeckoTerminal snapshot |
| Other chains | any | none | PEX deployed only on BSC per DefiLlama/lineage (chain id 56) | 0 | no cross-chain siblings | `addresses/pear-dao.json`, DefiLlama protocol JSON |

- **Duplicate/overlap check:** grep of `extractables/`, `pocs/INDEX.csv`, and other `execution-campaign/reports/` found no other EX dossier/report targeting Pear DAO, PEX, Vault `0x263e0910…`, or pair `0x5ca96e…`. Only EX-81 covers this bug.

## 7. Timing, locks and maturity

- **Gate:** `Vault.rebase()` gate is only `now >= config["rebaseTime"]`; `rebaseTime=1,680,393,600` is 117,509,320 s ≈ 1,360 days ≈ 3.72 years in the past relative to pinned timestamp 1,797,902,920. The trigger is **permissionless and immediate** — no oracle/epoch/wait. No lock: the entire sandwich is atomic in one BSC block; no >24h maturity.
- **How to be first / race:** any caller can call `rebase()` or swap the pool; there is no on-chain reservation. Snapshot at 140744900 unchanged, but state could move at any block. Strategy: pre-position PEX inventory outside the pair (not acquirable permissionlessly), run code-hash/allowance/reserve preflight immediately before broadcast, submit atomically via BSC private route, verify `rebaseTime` still stale and Mine allowance ≥ expected consumption.
- **Dated calendar (T0 = 2026-12-22 01:28 UTC pin):**
  - T0: preflight state (`rebaseTime`, Vault/pair/Mine/allowance, code hashes); fund BNB gas via Relay ETH→BSC (~1 s + Ethereum tx); acquire/pre-position PEX inventory if holder/OTC (no DEX route at scale).
  - T0 + minutes: broadcast atomic `PearSandwich.execute(X)` via bloXroute BSC Protect/48Club (single tx: sell PEX → `Vault.rebase()` → buy back PEX → transfer profit; `NO_PROFIT` guard).
  - T0 + same/following block: sell profit slice PEX→WBNB, unwrap WBNB→BNB, Relay BNB→ETH (~4 s quote time; ~minutes including confirmations).
  - Maturity: none (`maturity_days=0`, `maturity_date=""`). No secondary/early-exit mechanism needed; no lock extension. If gate were somehow re-gated by governance, impossible to shorten; not current.

## 8. Risk assessment

| Risk | Likelihood | Impact | Mitigation | Residual |
|---|---|---|---|---|
| Smart contract: Vault implementation upgrade/pause/hidden guard or Mine allowance change before execution | L | H | Re-run code hash + admin/config/allowance preflight; atomic helper reverts if profit ≤0; live Safe/admin unchanged at pin | Governance Safe could act; not controllable; loss bounded to gas + inventory illiquidity |
| Market: PEX/WBNB price/slippage/exit; selling profit slice moves pool | M | M | Fork/calculator models exact exit; use pair-implied price; sell only profit slice (≤0.6% of pool) not principal; `NO_PROFIT` guard | Actual fill slippage/MEV can reduce $163.49 gross; still net positive if execution succeeds |
| Token/inventory: required 1.14M–3.49M PEX not acquirable via DEX without breaking precondition; OTC/whale availability unverified; PEX illiquid | H | H | Do not buy from target pair; only execute with already-held/OTC PEX; treat as blocker | **Decisive NO-GO**; if forced to liquidate inventory back to pair, slippage loss ~$1,192+ (spot $6,713 → ~$5,520 WBNB at max) |
| Execution: wrong chain, gas/RPC/nonce/key error, BSC reorg, approval left, helper deployment failure | L | L/M | `run.sh` chain-id 56 check, code-hash check, balance preflight, dry-run default, confirmation env gate, atomic helper; no keys in files | Gas loss ~$0.025–$0.5; if approval lands but execute fails, PEX stays with caller; revoke approval |
| MEV/front-running/copycat: searcher/whale calls `rebase()` first or replicates sandwich; public mempool exposed | M | M | Private bloXroute BSC Protect/48Club route; atomic helper prevents intermediate stealing; preflight immediately before tx; `NO_PROFIT` revert | Endpoint auth/availability UNVERIFIED; third party can still consume allowance in same block first; gas loss only |
| Bridge: Relay solver failure/quote expiry/refund/contract risk; funding BNB price/fee; CEX fallback KYC/freeze | L/M | L/M | Small $0.01 ETH and ~0.37 BNB transfer test; live quotes; fallback Binance CEX / Stargate V2 (UNVERIFIED); keep BNB on BSC if needed | ~$0.48 round-trip fees; worst-case bridge delay/failed fill; profit net reduced |
| Regulatory/legal: token/inventory acquisition, market manipulation characterization, KYC/AML/sanctions, tax | L/M | M | Permissionless on-chain contracts; no KYC on BSC; operate only in permitted jurisdiction; review tax/legal treatment of sandwich/rebase; do not use sanctioned addresses | Legal characterization of manipulative liquidity-add extraction uncertain; user compliance responsibility |
| Counterparty/admin: Vault governor/admin Safe `0x33B229…` upgrades/changes config; PEX minter EOA could mint; Mine/StakingPool admin | L | H | Live admin slot/governor checked; no upgrade pending; monitor before execution; do not rely on future state | Admin could change `rebaseTime`, allowance, implementation; would flip NO-GO to fixed |
| Token behavior: PEX standard ERC20 (18dp) but minter EOA and thin liquidity; LP mint share risk; no fee-on-transfer observed in fork | L | M | Fork verified balance deltas exactly; source reviewed; round-trip uses standard router | Minter/whale could alter market; thin exit means principal not liquid |

- **Worst-case loss (all costs, not only upside):** for a funded actor who already holds 3,487,285 PEX and fails to execute or must liquidate via the only pair, spot value `$6,712.53` vs actual one-shot sale into the pair ≈ `12.55 WBNB` = `$5,520` → **~$1,192 inventory/exit-slippage loss**, plus gas/bridge ~$0.5 and failed-tx gas; if holding the PEX principal, mark-to-market loss can continue. For the $500 budget actor, the package's preflight aborts and caps loss at gas/bridge attempts (~$0.5) unless they first buy PEX (then illiquidity/price loss up to the $500 spent). Upside max is only **$162.50 net**.

## 9. Execution package

Files (all under `broadcast/`):
- `README.md` — exact setup, env vars (names only), addresses, expected output, abort conditions, explorer/bridge/private-mempool routes, NO-GO warning.
- `run.sh` (executable) — guarded launcher: default dry-run; `--broadcast` requires `CONFIRM_BROADCAST=YES` and `PRIVATE_RPC_URL`; chain-id 56 checks on both RPCs; code-hash check; stale `rebaseTime` check; sender PEX balance preflight; invokes Forge script.
- `submit.sh` — wrapper to `run.sh`.
- `foundry.toml`, `src/PearSandwich.sol` — atomic helper (sell PEX → `Vault.rebase()` → buy back PEX; reverts `NO_PROFIT`; no admin/funds retained).
- `script/Execute.s.sol` — `vm.startBroadcast(pk)` script reading `PRIVATE_KEY`, `PEX_AMOUNT`, enforcing chain id 56, PEX balance and stale gate; deploys helper, approves exact amount, executes.
- `unsigned_txs.json` — unsigned transaction templates/calldata (deploy/approve/execute + direct `rebase()` reference) with placeholders; no keys.

Exact commands (copy-paste; env names only, never values):
```sh
cd execution-campaign/reports/EX-81-pear-dao-rebase-liquidity-sandwich/broadcast
export RPC_URL=<BSC read/archive RPC>            # chain id 56 checked
export PRIVATE_KEY=<your key via env>            # never commit/echo; key stays local
export PEX_AMOUNT=3487284981892253910316606      # wei; or 1156405792706894455622106 for ~$5 net / lower sizes
./run.sh                                        # dry-run simulation only
# live (only if you already hold PEX_AMOUNT; intentionally NO-GO for this campaign):
export CONFIRM_BROADCAST=YES
export PRIVATE_RPC_URL=https://bsc.rpc.blxrbdn.com   # bloXroute BSC Protect; auth may be required (UNVERIFIED)
./run.sh --broadcast
```
- **Preflight / expected output:** chain id 56; Vault proxy hash `0x1764…6622`, impl hash `0xd7d8…f105`; `rebaseTime <= now`; sender PEX balance ≥ `PEX_AMOUNT`. On dry-run, Forge simulates; expected successful execution emits `Executed(pexAmount, wbnbIntermediate, pexOut, profitPex)` and attacker PEX increases by ~90,880 PEX at max. With no PEX inventory, script aborts `INSUFFICIENT_PEX` (expected on live pin; evidence `evidence/run_sh_guard_abort.log` shows missing-env/wrong-chain aborts).
- **Abort conditions:** wrong chain id; code hash mismatch; `rebaseTime > now`; sender PEX balance < `PEX_AMOUNT`; Forge simulation reverts (`NO_PROFIT`, `INSUFFICIENT_PEX`, `PEX_TRANSFER_FROM`, `NO_WBNB_OUT`); private RPC chain id ≠56; any preflight state mismatch. Never force-broadcast after an abort.
- **Simulation/fork evidence:** `evidence/fork_test_output.log` (7/7 tests at block 140744900) and `evidence/broadcast_contract_fork.log` (helper contract 2/2 tests; exact profit `90880147392781482824541`; loss size reverts `NO_PROFIT`).
- **Private-mempool submission command:** `CONFIRM_BROADCAST=YES PRIVATE_RPC_URL=https://bsc.rpc.blxrbdn.com ./run.sh --broadcast` (or 48Club private endpoint); no public mempool submission.
- **Rollback/exit plan:** helper holds zero funds between calls; if deploy/approve lands but execute reverts, PEX remains in caller wallet, revoke approval to helper (`approve(0)`), reuse helper for a retry only after re-preflight; if execute succeeds, profit PEX is transferred to caller; sell profit slice / bridge back as §2. If bridge refund fails, fallback to CEX or hold BNB/WBNB.

## 10. Verdict and reasoning

**NO-GO — `no_go`.** The bug is live and the atomic extraction is proven, but it is not executable from the campaign's ETH treasury/$500 budget and not permissionlessly acquirable:
1. **Budget/capital blocker:** minimum all-in capital for the smallest net-positive execution is ~$1,642 at absolute break-even; minimum for ≥$5 net after all costs is **$2,226.05** (X=`1,156,405.79 PEX`), and optimized max profit needs **$6,712.66** (X=`3,487,284.98 PEX`). Shortfall vs $500: **$1,726.05** minimum viable / **$6,212.66** max. Under-$500 fork control loses 930.47 PEX.
2. **Token/inventory acquirability blocker:** the only liquid PEX venue is the target pair itself; buying the required 1.14M–3.49M PEX raises pair WBNB above Vault WBNB, disabling `_adjustLiquidity`, and full WBNB-only buy→manipulate→sell simulation is negative (best -0.001217 BNB). Other DEX pools are dust (<$1.11); Aave/Balancer PEX balances are 0; no active CEX listing verified. Only existing PEX holders/OTC sellers can execute; that is not permissionless public-capital execution and matches the brief's explicit NO-GO condition ("token/asset not acquirable through a DEX/bridge at a sane price").
3. **Max extractable if inventory is already held:** **90,880.147 PEX** (`0.371722 WBNB` realized, **$162.50 net to ETH** after gas/bridge) — well above $5, so the finding is real and would be `capital_gated` **GO** for a holder with ≥~1.16M PEX; not a false positive. No loopability (one-shot; allowance bound).
4. **What flips the verdict:** (a) executor already holds ≥1,156,406 PEX (or obtains it OTC without touching the target pair at ≤$0.001925/PEX) → GO `capital_gated`, expected net $5 to **$162.50**; (b) a genuine third-party PEX flash lender appears with fee <~90,880 PEX profit and does not require the target pair → GO, atomic; (c) PEX gains a deep independent DEX/CEX market without changing target pair/Vault state (unlikely) → capital gate only; (d) Vault upgrade/pause or allowance consumption → bug fixed.
5. **Residual caveats for parent:** dossier profit ceased to be USD-realizable at spot; exact max is 3,487,284.98 PEX not 3.4M; package is complete and guarded even for NO-GO; all evidence at pinned block 140744900; no keys/secret values in files; private BSC RPC auth and bridge fills are UNVERIFIED off-chain steps.

## 11. Evidence index

| File | Content |
|---|---|
| `evidence/bsc_pinned_block_header.json` | Raw BSC block 140744900 header (hash `0x2ed86b9b…`, timestamp 1797902920). |
| `evidence/bsc_live_rpc_reads.json` | 67 raw RPC reads at block `0x86398c4`: chain id, code hashes, EIP-1967 slots, Vault/DOTC config, PEX balances/allowances, pair reserves, `rebase()` eth_call simulation, gas price. |
| `evidence/bsc_code_hashes.json` | Sizes/keccak256 for Vault proxy/impl, DOTC, PEX, pair, Mine, StakingPool, router, factory. |
| `evidence/source_vault.sol`, `evidence/source_pex_token.sol` | Verified Vault implementation source (`rebase`, `_adjustLiquidity`, `_addLiquidity`) and PEX ERC20 source. |
| `evidence/prices_liquidity.json` | DefiLlama prices (BNB $439.8231, ETH $1478.01, ARB $0.1025858, USDC $0.999884) at 2026-12-22 ~01:37Z. |
| `evidence/pex_markets_geckoterminal.json` | GeckoTerminal PEX pool list: main $60,685.87, Cake/PEX $1.106, ApeSwap $0.688, PEX/USDT $0.00085, PEX/BUSD $0.00035. |
| `evidence/bridge_quotes.json` | Relay live quotes ETH→BSC 0.01 ETH and BSC→ETH 0.371722 BNB (fees/time/minOut/route). |
| `evidence/calculations.json` | Exact optimizer, fork results, thresholds/break-even/min capital, bridge net, negative controls, token acquirability. |
| `evidence/PearLive.t.sol`, `evidence/fork_test_output.log` | Authored fork suite + output at BSC block 140744900 (7/7 pass; exact PoC reproduction, max, negative controls). |
| `evidence/BroadcastContractFork.t.sol`, `evidence/broadcast_contract_fork.log` | Broadcast helper contract fork proof (2/2 pass; atomic max profit; tiny-size `NO_PROFIT` revert). |
| `evidence/fork_commands.md` | Exact read-only fork commands and test-capital model note. |
| `evidence/broadcast_build.log`, `evidence/run_sh_guard_abort.log` | Forge build log and guarded launcher abort checks (missing env, wrong chain). |
| `evidence/unverified_blockers.md` | UNVERIFIED items: OTC/lender exhaustive search, BSC private RPC auth, bridge fills, race, multi-loop theorem, admin future action. |
| `broadcast/README.md`, `broadcast/run.sh`, `broadcast/submit.sh`, `broadcast/foundry.toml`, `broadcast/src/PearSandwich.sol`, `broadcast/script/Execute.s.sol`, `broadcast/unsigned_txs.json` | Complete guarded (NO-GO) broadcast package; no keys. |
| `verdict.json` | Exact 27-key machine-readable verdict. |
