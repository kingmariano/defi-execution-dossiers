# EX-248 — Aevo Options (legacy Ribbon/Aevo Gamma) — Ethereum

**Verdict:** NO-GO · **Category:** no_go
**Confidence:** HIGH · **State checked at:** 2026-12-30T04:44:11Z / Ethereum block 26740814 (hash `0xca6001333b264df21bf053f26a61fc0c2ab8d045c3a181408a9d5d9e004f9215`)
**Dossier:** `extractables/executable_now/EX-248-aevo-options-ribbon-gamma-oracle.md` · **Broadcast package:** `broadcast/`

## 0. TL;DR

The legacy Ribbon/Aevo Gamma oracle + permissionless Whitelist + permissionless OtokenFactory path is **still live** on Ethereum at fresh block 26,740,814 (`Controller.systemFullyPaused=false`, `systemPartiallyPaused=false`), and a fork test drains the entire shared USDC stored balance. **However, the maximum extractable value is only 0.847765 USDC gross** and **≈$0.645 net** after live gas (0.05836 gwei × 2,256,932 gas = $0.2027 at ETH $1,539.05): **below $5 even at zero gas** (0.8478 < 5). It is a one-shot, non-loopable residual, and a competitor (`0xFA4e...`) has already set up the identical drain with oToken `0x462C...` at blocks 26,740,087-26,740,094 for the same next expiry (`1798617600`, 2026-12-30T08:00:00Z).
The larger nominal latent assets (WBTC 0.00232316, wstETH 0.0073518, SAMB 2000 + 300) are **only ≈$297 nominal, not $5,548** (the dossier mis-scaled SAMB by 100×) and are **gated** behind bot-only ManualPricers (fork-confirmed reverts for every permissionless replacement/setExpiry attempt). **NO-GO.**

## 1. Dossier re-derivation against live state

- Chain/Ethereum mainnet (chain id 1). Fresh pin **block 26,740,814**, timestamp `1798605851` = `2026-12-30T04:44:11Z`, hash `0xca600133...f9215`; dossier pin was block 26,725,085. Raw reads: `evidence/eth_live_state.json`, `evidence/eth_support_reads.json`, `evidence/eth_logs_since_pin.json`.
- Deployed code is unchanged between dossier pin and fresh pin (same runtime bytecode hashes): Controller proxy 1,173 B `0x06189715...c8dbed` (impl `0x80e7f451...c4c43`); MarginPool 5,689 B `0x9d898af5...e746b`; Oracle 7,523 B `0xf5051947...f2f77bc8`; Whitelist 6,152 B `0xcbb54258...3ade8d`; OtokenFactory 6,909 B `0x11b50e4a...e8e1fd`; MarginCalculator 17,179 B `0xc79e385d...c5d43b`.
- Live bug path (verified source, `evidence/source_excerpts.md`):
  1. `Oracle.setAssetPricer` has no owner check for asset with `assetPricer==0` and `stablePrice==0` (source excerpt).
  2. `Whitelist.whitelistProduct`/`whitelistCollateral` are permissionless given positive oracle prices.
  3. `OtokenFactory.createOtoken` is permissionless for a whitelisted product, expiry > now aligned 08:00 UTC, and auto-whitelists the new oToken.
  4. Attacker pricer sets arbitrary expiry price after expiry; `Controller._redeem` requires `isDisputePeriodOver` for underlying, strike and collateral (each true once stored price exists and 1-block dispute over for a new pricer with disputePeriod 0), then `MarginPool.transferToUser` pays from the shared `assetBalance` mapping.
- Live state at pin:
  - MarginPool USDC `getStoredBalance=847,765` units (0.847765 USDC), actual ERC-20 balance `847,865` units (100-unit unaccounted excess is **not** withdrawable because `transferToUser` SafeMath-subtracts `assetBalance`); WETH 1,841,620 wei dust; APE 138,208,633,789 wei dust; WBTC 232,316 sats; wstETH 7,351,799,290,237,699 wei; SAMB1 2,000.000000000019839160e18; SAMB2 300.000000000046140334e18.
  - Controller `systemFullyPaused=false`, `systemPartiallyPaused=false`, `callRestricted=true`, fees 0, full/partial pausers zero, owner Safe `0x43a43D...`.
  - Oracle pricers: WETH→ChainlinkPricer `0x4A35...`, APE→UniswapPricer `0x3e7D...`, WBTC→ManualPricer `0xFC98...` (bot EOA `0x482b8c...`), wstETH→ManualPricer `0x00E8...` (same bot), SAMB1/2→ManualPricers `0xa1b7...`/`0x32bC...` (bot Safe `0x7fE588...`, 2/4). Only ChainlinkPricer and UniswapPricer are whitelisted; ManualPricers are not whitelisted. ChainlinkPricer only has WETH aggregator set; UniswapPricer has no WBTC/wstETH pool.
  - Live expiry state for next 4 expiries: `isDisputePeriodOver(WBTC/wstETH/SAMB/WETH/APE, expiry)=false`, `getExpiryPrice=0` (no stored collateral prices). ManualPricer last expiry timestamps are old (WBTC/wstETH 1765526400 = Dec 2025; SAMB 2025).
- Fork proof at block 26,740,814 (`evidence/fork_aevo_fresh_26740814.log`, 3 tests PASS):
  - `test_exploit_usdc_live`: max payout 847,766 units (all stored + 1 micro-USDC margin), **net attacker +847,765 units = 0.847765 USDC**; test gas 2,235,932; gasMint 500,616; gasRedeem 182,885.
  - `test_state_and_gating`: `setAssetPricer(WBTC, ChainlinkPricer/UniswapPricer/other ManualPricer)` all revert; `ManualPricer.setExpiryPriceInOracle` reverts for attacker; `ChainlinkPricer.getPrice(WBTC)` and `UniswapPricer.getPrice(WBTC)` revert; competitor state present.
  - `test_wbtc_collateral_blocked`: even with attacker underlying expiry price finalized, `controller.canSettleAssets(mockUnderlying, USDC, WBTC, expiry)=false` because WBTC collateral has no expiry price; `canSettleAssets(..., USDC, USDC, expiry)=true`.
- Difference table (dossier vs live):

| Item | Dossier (block 26725085) | Live (block 26740814) | Reconciliation |
|---|---|---|---|
| MarginPool stored USDC | 847,764 units | 847,765 units | Competitor deposited 1 micro-USDC at block 26740094 (tx `0x99f56f6d...`); `TransferToPool` event +1. Actual 847,865 includes 100 unaccounted units capped out by stored accounting. |
| Max USDC payout / net | payout 847,700, net +847,699 | payout 847,766, net **+847,765** | PoC left 65 units; full stored drain possible. |
| Gas price / ETH price | 0.046276264 gwei / $1,576.365 | 0.058357531 gwei / $1,539.05 | Gas cost $0.202707 (2,256,932 gas incl. extra tx base) vs dossier $0.16175. |
| Net after gas | +$0.685947 | **+$0.645058** | Gross 0.847765 − gas 0.202707; breakeven ~0.2441 gwei. |
| SAMB latent USD | $5,052 + $252.27 | **$50.52 + $2.5227** | Dossier mis-scaled SAMB oracle price by 100×: SAMB1 price 2,526,000/1e8 = $0.02526; SAMB2 840,900/1e8 = $0.008409. |
| Total latent residual | ~$5,548 | **≈$297.0 nominal** (WBTC $214.75 + wstETH $29.19 + SAMB $53.04) | Corrected SAMB; still gated. |
| MarginPool code size | 3,541 B | 5,689 B, codehash unchanged oldpin vs freshpin | Dossier snapshot field wrong/other metric; deployed bytecode identical at 26,725,085 and 26,740,814. |
| Competitor activity | only 9 Dec 2026 WETH/APE prior exploit | **new actor `0xFA4e1215C3a2D87c7B7A4846917edB724a634E2e`** registered rETH pricer `0xefbb9eaa...` at 26740087, whitelisted product and created oToken `0x462C21260a1e68A333fc10164C35c8B6Dd381E4b` at 26740088-26740089, deposited 1 micro-USDC and minted 1e8 oTokens at 26740094; expiry 1798617600 | Live logs since dossier pin (`evidence/eth_logs_since_pin.json`); this competitor holds the same stored-balance claim for the next expiry. |
| Aevo L2 core (chain 2999) | closed-source proxies, no unprivileged path, ~$10.87M USDC etc. | Not re-audited in this pass; no claim made; not part of Ethereum Gamma path | **UNVERIFIED** closed-source L2 core; verdict rests on Ethereum path. |

## 2. Cross-chain funding and repatriation (ETH treasury)

- Target chain **is Ethereum**. Treasury asset USDC (`0xA0b86991...eB48`) is already on Ethereum; **no bridge, no swap, and no cross-chain funding is required**. Gas token is native ETH, supplied by the attacker EOA (0.000132 ETH ≈ $0.203 at live gas).
- Exit liquidity: USDC is canonical Ethereum treasury cash; Uniswap V3 USDC/WETH pool `0x88e6A0c2dDD26FEEb64F039a2c41296FcB3f5640` holds **9,037,357.721384 USDC** and **31,376.024390 WETH** at pin (slot0/liquidity live in `evidence/eth_support_reads.json`); a 0.85 USDC swap is immaterial versus depth (0.05% fee ≈ $0.0004) but gas exceeds value so hold USDC directly. No bridge minimum/fixed fee applies.
- Fallbacks if a user is starting off-chain/another chain: bridge USDC to Ethereum via canonical Circle CCTP or an L1 bridge; this adds ≥$0.05–$1+ fixed cost and cannot improve a $0.65 gross opportunity. **Net repatriated value = $0.645058** (same-chain).

## 3. Private mempool / front-running

- Ethereum mainnet: use **Flashbots Protect RPC** `REDACTED` or **MEV Blocker** `https://rpc.mevblocker.io` (or bloXroute/Merkle/Titan) and submit with `forge script ... --broadcast --rpc-url "$PRIVATE_RPC_URL"` or `cast send --rpc-url "$PRIVATE_RPC_URL" --private-key "$PRIVATE_KEY" ...`. Never send this permissionless drain to the public mempool.
- Copycat analysis: the path is fully permissionless and public; a searcher can copy the setup/redeem calls. Worse, competitor `0xFA4e...` already has a live oToken `0x462C...` and pricer for the exact next expiry `1798617600`; at expiry any actor can set their own expiry price for their own new underlying and redeem first from the shared USDC balance. Ordering/atomicity: the setup tx is atomic, but the expiry price and redeem are two blocks apart (dispute finality) and rentable by front-running. Worst-case loss if front-run: gas already spent (~$0.20) + 1 micro-USDC margin; no principal beyond dust.

## 4. Flashloan feasibility

1. **Atomic flashloan of required asset — unnecessary (capital is dust).** Required principal is the 1 micro-USDC vault margin = **$0.000001**, not the pool's payout. Live provider check: Aave V3 Pool `0x87870Bca3F3fD6335C3F4ce8392D69350B4fa4E2` on Ethereum has `FLASHLOAN_PREMIUM_TOTAL()=5` bps (0.05%), `FLASHLOAN_PREMIUM_TO_PROTOCOL()=10000`, and **221.507772 USDC** liquidity at pin (`evidence/eth_support_reads.json`). Borrowing 1 micro-USDC requires fee `1e-6 * 0.0005 = 5e-11 USDC` and repayment `1.00005e-6 USDC` — technically feasible via `flashLoanSimple(USDC,1e-6,...)` in the same tx, but (a) the fee/gas overhead exceeds any benefit on a $0.000001 margin, (b) **gas must be paid in ETH and cannot be flashloaned**, and (c) the setup/redeem spans two transactions/blocks (expiry wait + 1-block dispute), so an atomic flashloan cannot span the required time anyway. Numbers prove unnecessary, not needed.
2. **Acquisition-only flashloan — unnecessary.** No token/position needs to be acquired: the only external token is 1 micro-USDC (can be transferred/acquired for <$0.00001); attacker deploys mock asset + pricer inside the setup tx. Gas is ETH-only.
3. **LP/receipt/PT token flashloan — not applicable.** The exploit does not use any LP/receipt/PT token; the new oToken is minted by the attacker's own vault with 1 micro-USDC; oToken cannot be flash-minted without collateral.
4. **Flashloan + collateralized loop — not applicable.** One-shot shared residual drain; after payout stored USDC = 0; there is no collateral/yield loop. Loop repeats against 0 balance and cannot repay a loan.
5. **Cross-chain / non-atomic variant — not applicable.** Target is Ethereum mainnet and the only non-atomic part is the wait to the 08:00 UTC expiry; no flashloan spans it. Best funding is the user's own 1 micro-USDC + ~0.000132 ETH gas.
- **Final determination: unnecessary** (capital is dust under $500; required margin $0.000001, gas $0.2027; Aave V3 USDC fee 5e-11 USDC if ever borrowed). `flashloan_feasible=false`, `flashloan_provider="none needed (margin $0.000001 + ETH gas $0.2027; Aave V3 USDC fee 5 bps on 1 micro-USDC = 5e-11 USDC, atomic flashloan cannot span expiry wait)"`, `flashloan_fee_usd=0`.

## 5. Minimum capital and loopability

- All-in minimum: **1 micro-USDC margin ($0.000001)** + **gas 2,256,932 × 58,357,531 wei = 0.0001317 ETH = $0.202707** (ETH $1,539.05) = **$0.202708**. Fits the $500 budget by a factor of ~2,500. No bridge/swap/flashloan fee (same-chain Ethereum). If starting with zero USDC, acquiring 1 micro-USDC costs <$0.001 plus any DEX/transfer gas.
- Loopability: **not loopable, loops=0.** Binding constraint is the fixed 0.847765 USDC stored balance, which is fully consumed in one redemption. Repeating against stored=0 reverts on SafeMath subtraction. There is no time-accruing stream: any future value requires a third party to donate/deposit USDC or a ManualPricer bot/Safe to publish expiry prices for the gated WBTC/wstETH/SAMB balances (not permissionless). Cumulative profit is a single point: 0.847765 gross minus gas; never reaches $5 at any loop count (and the residual is gone after one drain).

## 6. Maximum profit and siblings

- Optimized size: entire stored USDC balance after 1 micro-USDC deposit = 847,766 units payout; attacker net **847,765 units = 0.847765 USDC** gross (fork-measured, gas 2,235,932). Net at live pinned gas **$0.645058**. Max net if gas → 0 is $0.847765 — still <$5. Breakeven gas price: **0.2441 gwei**; live gas 0.05836 gwei, base fee 0.05889 gwei (positive now, negative above ~0.244 gwei).
- Sibling / residual table (live at pin):

| Target / asset | Chain / address | TVL / stored | Est. extractable now | Status / evidence |
|---|---|---:|---:|---|
| MarginPool USDC | Ethereum `0x3c212A...10bE` | 847,765 units stored (847,865 actual) | $0.847765 gross / $0.645058 net | **Live**; fork PASS; competitor `0xFA4e...` also set up; NO-GO <$5 |
| MarginPool WETH | same | 1,841,620 wei (1.84e-12 WETH) | <$0.00000001 | Permissionless Chainlink expiry path exists but dust |
| MarginPool APE | same | 138,208,633,789 wei (1.38e-7 APE) | <$0.00000001 | Permissionless Uniswap expiry path exists but dust |
| MarginPool WBTC | same | 232,316 sats = 0.00232316 WBTC ($214.75) | $0 nominal realizable | **Gated**: ManualPricer `0xFC98...`, bot EOA `0x482b8c...`; all replacement/setExpiry attempts revert (fork) |
| MarginPool wstETH | same | 7,351,799,290,237,699 wei ($29.19) | $0 nominal realizable | **Gated**: ManualPricer `0x00E8...`, same bot EOA |
| MarginPool SAMB1 | same | 2,000.000000000019839160 SAMB ($50.52 at $0.02526) | $0 nominal realizable | **Gated**: ManualPricer `0xa1b7...`, bot Safe `0x7fE5...` (2/4); dossier value 100× overstated |
| MarginPool SAMB2 | same | 300.000000000046140334 SAMB ($2.5227 at $0.008409) | $0 nominal realizable | **Gated**: ManualPricer `0x32bC...`, same Safe; dossier 100× overstated |
| Legacy Ribbon vaults (e.g. 0x2575...) | Ethereum | 375.29 WETH etc. claims | $0 via this path | Bricked/insolvent: MarginPool lacks locked collateral; `closeRound` reverts (dossier finding, not attacker-extractable here) |
| Aevo L2 core (chain 2999) | Aevo | ~10.87M USDC etc. | Not claimed | Different closed-source UUPS surface; keeper/owner gated per dossier; **UNVERIFIED** in this pass |
| New Ribbon/Opyn Gamma v2 | Ethereum `0x4ccc/0x5934/0x789c` per dossier | n/a | $0 via this bug | Owner-gated Oracle, separate deployment (not this legacy stack) |

- **Cap on total family extractable now: $0.847765 gross / $0.645058 net**; latent nominal $297 is not realizable without a bot/owner action. Duplicate/overlap check: `pocs/INDEX.csv` (416 rows) has only EX-248 for Aevo/Ribbon/Gamma; prior 223 EX reports contain no Aevo/Ribbon/Old-Gamma oracle report; no duplicate GO.

## 7. Timing, locks and maturity

- Gate: the next 08:00 UTC expiry `1798617600` = **2026-12-30T08:00:00Z** (11,749 s = 3.26 h after pin), then one block for dispute finality (`isDisputePeriodOver` requires `now > storedTimestamp + 0` because new pricer disputePeriod=0). The setup (pricer/whitelist/oToken/vault) can be done now; expiry cannot be accelerated because OtokenFactory requires `expiry.sub(28800) % 86400 == 0` (08:00 UTC alignment) and `expiry > now`. Gate is permissionless to set once expired (the attacker's own pricer calls `Oracle.setExpiryPrice`), but the competitor already holds a parallel oToken for the same expiry and can race the redeem.
- No lock >24 h; `maturity_days = 0.1360` (~3.26 h including 1 block); `maturity_date = 2026-12-30T08:00:00Z` (+~12 s dispute block). Dated calendar: T0 2026-12-30T04:44:11Z (pin) → setup tx now → 2026-12-30T08:00:00Z expiry → setExpiry tx → next block redeem → USDC immediately (no bridge). No way to shorten/bypass the 08:00 boundary; waiting does not grow the residual except third-party deposits.

## 8. Risk assessment

| Risk | Likelihood | Impact | Mitigation | Residual |
|---|---|---|---|---|
| Smart contract (owner Safe pauses/blacks out oToken/upgrades Controller/Oracle; fixed path) | M | H | Preflight reads paused flags, code hashes, pricer state; fork proof at fresh pin | Owner Safe `0x43a43D...` can pause/blacklist at any time; no attacker privilege |
| Market / oracle (ETH price, gas spike, USDC depeg/freeze) | M | H | Breakeven gas 0.244 gwei; at live 0.058 gwei net $0.645; gas spike >4× flips negative | At >0.244 gwei net negative; USDC issuer can freeze USDC |
| Execution (RPC/nonce/two-phase expiry tx failure; competitor race) | H | M | Dry-run default, preflight, retry `redeem` if expiry price set; helper atomic per phase | Competitor `0xFA4e...` already set up for same expiry; may redeem first |
| MEV / front-running (permissionless copycats, public mempool) | H | H | Flashbots Protect/MEV Blocker private tx; never public mempool; setup atomic | Copycat can copy setup/redeem or competitor wins race; loss limited to gas + micro-USDC |
| Bridge (none; same-chain Ethereum; L1 congestion/gas) | L | M | No bridge needed; hold USDC; L1 gas budget | L1 gas spike only; no bridge counterparty |
| Regulatory/legal (permissionless drain of shared pool; jurisdiction) | M | H | Read-only NO-GO package; do not execute; legal review | Could be viewed as theft; not executed |
| Counterparty/admin (Safe owners, ManualPricer bot/Safe, Aevo L2 owner) | M | H | Only gates latent residual; can wake bots/whitelist pricers to unlock $297 (then reassess) | Latent residual relies on third-party bot/owner |
| Token behavior (USDC blacklist/freeze, dust balances, non-standard tokens) | L | M | Live canonical USDC; token balance queries; cap payout by stored | Frozen USDC unclaimable; dust not worth gas |
| Gating / timing (WBTC/wstETH/SAMB expiry prices unavailable) | H | M (latent) | Fork-proven `setAssetPricer`/`getPrice`/`setExpiryPrice` reverts; `canSettleAssets` false | Only owner/bot action unlocks; not permissionless now |

- **Worst-case loss:** helper setup/redeem tx reverts or gas spike → gas only **$0.20** (plus 1 micro-USDC margin if pull succeeded before revert; atomic setup revert returns it) = **≤$0.21**; no principal exposure. If the user bridges from another chain, add bridge fixed costs (≥$0.05–$1), making loss larger than the maximum gain. At gas >0.244 gwei the positive case becomes a loss of gas minus $0.848; never risk >$0.21 locally.

## 9. Execution package

- Files in `broadcast/`: `README.md`, `foundry.toml`, `run.sh`, `submit.sh`, `src/AevoUsdcDrain.sol`, `script/AevoDrainScript.s.sol`, `tx_unsigned.json`. No keys/secrets/key-bearing URLs. `src` implements setup→setExpiry→redeem with a hard `storedUSDC >= 5,000,000` NO-GO guard and `onlyOwner`; script modes `PREFLIGHT|SETUP|SET_EXPIRY|REDEEM`; dry-run default reads state without reading `PRIVATE_KEY`.
- Exact commands (env names only): `cd execution-campaign/reports/EX-248-aevo-options-ribbon-gamma-oracle/broadcast && export RPC_URL="<your RPC>" && bash run.sh` (dry-run). Broadcast only after state change the user accepts: `CONFIRM_BROADCAST=YES_I_UNDERSTAND_EX248_NO_GO PRIVATE_KEY=<env> RPC_URL=<private RPC> EX248_MODE=SETUP bash submit.sh`, then `SET_EXPIRY`, then next block `REDEEM`. No literal key appears in any file.
- Preflight/expected output: `chain=1 storedUSDC=847765 actualUSDC=847865 fullyPaused=false WBTCpricer=0xFC98...`; script prints `EX-248 NO-GO: stored USDC 0.847765 < $5; SETUP guard reverts at current state`. Dry-run log: `evidence/broadcast_dryrun.log`. Fork evidence: `evidence/fork_aevo_fresh_26740814.log` (3 tests PASS).
- Abort conditions: chain != 1; Controller paused (full/partial); stored USDC < 5,000,000 units guard; wrong confirm; missing key/RPC; code hash/pricer state changed. Explorer: https://etherscan.io/address/0x3c212A044760DE5a529B3Ba59363ddeCcc2210bE
- Private-mempool submission command: `forge script script/AevoDrainScript.s.sol:AevoDrainScript --rpc-url "$PRIVATE_RPC_URL" --broadcast` with Flashbots Protect `REDACTED` or MEV Blocker; or `cast send --rpc-url "$PRIVATE_RPC_URL" --private-key "$PRIVATE_KEY" <helper> "redeem()"`. 
- Rollback/exit plan: each phase is atomic; failed tx reverts its state change (setup returns pulled micro-USDC); after expiry+1 owner can `rescue` stray tokens; successful redeem sends USDC to owner (no swap/bridge needed).

## 10. Verdict and reasoning

**NO-GO (`no_go`, confidence HIGH).** Decisive verified blocker: **maximum extractable gross is 0.847765 USDC ($0.8478), below the $5 threshold even at zero gas**; at live pinned gas 0.05836 gwei the net is **$0.645058**, and above 0.2441 gwei it is negative. The only larger latent balances total **~$297 nominal** (WBTC + wstETH + SAMB; dossier's $5,548 is a 100× SAMB scaling error) and are **gated** by bot-only ManualPricers: fork tests prove every permissionless `setAssetPricer(WBTC, whitelistedPricer)` and `ManualPricer.setExpiryPriceInOracle` call reverts, and the whitelisted Chainlink/Uniswap pricers cannot price WBTC/wstETH (`getPrice` reverts). A competitor already set up the same next-expiry USDC drain (`0xFA4e...`, oToken `0x462C...`), further reducing any chance of capturing the residual. The path is one-shot, non-loopable, and capital is dust.
What would flip the verdict: (a) MarginPool stored USDC grows materially (≥~$5.5 at live gas/ETH price, i.e. ≥5.5e6 units) and remains permissionless-drainable; or (b) a ManualPricer bot/Safe publishes expiry prices for WBTC/wstETH/SAMB, or the owner whitelists a generic pricer that prices them, unlocking ~$297 nominal (then re-run economics with exit depth/price impact; WBTC/wstETH have real markets); or (c) a new permissionless path to price WBTC/wstETH/SAMB collateral appears. Residual caveats: Aevo L2 core closed-source review is **UNVERIFIED** and not used for this verdict; prior Dec 2026 exploit is historical input; competitor's pricer behavior at expiry was not predicted.

## 11. Evidence index

- `evidence/eth_live_state.json` — raw eth_call/eth_getCode at block 26740814 (block hash, gas price, MarginPool stored/actual for 7 assets, Controller flags/fees/pausers, Oracle pricers/prices/whitelist/periods/expiry state, Chainlink/Uniswap mappings, ManualPricer bots, Whitelist collaterals/products, code hashes).
- `evidence/eth_logs_since_pin.json` — Etherscan logs from block 26725085 to 26740814: competitor's PricerUpdated/ProductWhitelisted/OtokenCreated/Controller events/MarginPool TransferToPool (+1 micro-USDC at tx `0x99f56f6d...`), plus prior exploit tx receipt.
- `evidence/eth_support_reads.json` — old-pin vs fresh-pin stored USDC (847764→847765), code hashes identical, Aave V3 `FLASHLOAN_PREMIUM_TOTAL=5`, 221.507772 USDC pool balance, Uniswap V3 USDC/WETH pool balances, Chainlink ETH/USD 1539.05.
- `evidence/fork_aevo_fresh_26740814.log` + `evidence/fork_AevoFresh.t.sol` — 3/3 fork tests PASS (live USDC drain +847,765 units, all gating reverts, WBTC collateral settlement blocked).
- `evidence/calculations.json`, `evidence/reconciliation.json`, `evidence/source_excerpts.md`, `evidence/broadcast_dryrun.log`.
- **UNVERIFIED:** Aevo L2 chain 2999 closed-source core was not forked/re-audited in this pass (no path claimed); prior exploit transaction historical values were not independently re-derived beyond receipt status; competitor `0xFA4e...` future action at expiry cannot be predicted.
