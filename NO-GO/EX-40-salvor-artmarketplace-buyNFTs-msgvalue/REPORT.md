# EX-40 — Salvor (ArtMarketplace buyNFTs msg.value reuse) — Avalanche C-Chain

**Verdict:** NO-GO · **Category:** `no_go`
**Confidence:** HIGH (live contract/state/bug and economic blocker verified) · **State checked at:** 2026-12-22T00:55:53Z / pinned block `103755700` (block ts 2026-12-22T00:32:29Z)
**Dossier:** `extractables/executable_now/EX-40-salvor-artmarketplace-buyNFTs-msgvalue.md` · **Broadcast package:** `broadcast/`

## 0. TL;DR

- **Bug live and unchanged:** `ArtMarketplace` proxy `0x64813357113500b9829Fd47956E6fa58EbB56f66` (impl `0x3B56...`, paused=false) still holds **`0.08754 AVAX`** (`87,540,000,000,000,000 wei`). `buyNFTs` reuses one `msg.value` across each `buyNFT`, each of which pays `listedNFT.price` out of the contract balance. Live ChunkMunkz listings tokenIds 70/184 are active at `0.143 AVAX`; pool floor cap `0.1859 AVAX`.
- **Numbers now:** contract loss capped at `D = 0.08754 AVAX` (`$0.500526` at on-chain AVAX `$5.71768`). For k=2 self-listed NFTs at `P=D=0.08754 AVAX`, attacker A+B net before gas = `0.7P = 0.061278 AVAX` (`$0.3504`); gas `1,893,444` × `7.5 nAVAX` = `0.01420083 AVAX` (`$0.0812`); **best-case on-chain net after gas `0.047077 AVAX = $0.269`**. Theoretical max even with unlimited NFTs (k→∞) is `0.85D = $0.4254` before gas.
- **Capital:** `0.37354 AVAX` principal (2 NFTs `0.286` + buyer `P 0.08754`) + `0.01420 AVAX` gas = **`0.38774 AVAX = $2.217`** — fits `$500`, but `$0.286` is NFT inventory whose resale is unverified; cash flow if NFTs are not resold is **`-0.224722 AVAX` (`-$1.285`) plus two NFTs**.
- **Repatriation:** Li.Fi/Layerswap quote for `0.061278 AVAX` → `0.00018358 ETH` (`$0.273`, fees `0.01381 AVAX` + send gas `0.00493 AVAX`, ~25s). Net after gas `$0.269` becomes ~`$0.21` before destination gas; round-trip funding+bridge costs more than gross profit.
- **NO-GO because `$0.269 < $5` even before bridge, theoretical max `$0.425 < $5`, and cross-chain fees erase the dust.** No malicious/copycat reason — the bug is real but economically dust; flip only if contract balance grows to > ~`1.27 AVAX` (or a sibling with larger balance appears) and NFT resale liquidity exists.

## 1. Dossier re-derivation against live state

- **Chain / pins:** Avalanche C-Chain chainId `43114`; dossier pin `103721411`; live pin **`103755700`** (ts `2026-12-22T00:32:29Z`, baseFee `7.5 nAVAX`, gasPrice `7,500,000,150 wei`). Delta +34,289 blocks (~11 h). Read-only keyless RPC `https://api.avax.network/ext/bc/C/rpc`.
- **Code unchanged (dossier pin vs live pin, `evidence/code_hash_pin_comparison.json`):**
  | Contract | Address | Size | keccak256 (both pins) |
  |---|---|---|---|
  | ArtMarketplace proxy | `0x64813357113500b9829Fd47956E6fa58EbB56f66` | 2,112 B | `0x6bec2bf64f7e824109f6ed55f77dd7665801d6195e461666ad6a5342a9f6daf5` |
  | ArtMarketplace impl | `0x3B56C9985CE06934109d4F60c47377F31C389eEB` | 24,504 B | `0xdb0806ed799c551e5d18325f2173fb8a186c89b6188c6445ff8c97454ab68e7e` |
  | PaymentManager proxy | `0xd106ec6e81E9B7F5Bd33A6091A3c3e45B6183dc3` | 2,141 B | `0xfc1ea81db44e2de921b958dc92da921a18968ff3f3465bd475fb86dd1af03986` |
  | PaymentManager impl | `0x0b43046401a5ba5f20213e6a413299500d71163b` | 10,106 B | `0x470d9a8b0352c1c228851fba537a75bf1e3135ea7cd06f28e33e6bb18866b2ad` |
  | ChunkMunkz pool | `0x544995dc5A744cAfC646517F5ae813C61F023873` | 7,581 B | `0x207756939250c3a35101819d9b466b34d289a02876bfd53451c19cbe6087e507` |
- **Deployed bug path (verified source `ArtMarketplace_flat.sol` solc 0.8.16; `evidence/verified_source_excerpts.md`):**
  - `buyNFTs(address[] pools, uint256[] ids) external payable` loops `buyNFT(pools[i], ids[i])`; each `buyNFT` checks `require(msg.value >= listedNFT.price)` against the same original `msg.value` and calls `IPaymentManager(payout).payout{value: listedNFT.price}(seller,...)`, which pulls `listedNFT.price` from ArtMarketplace's own AVAX balance.
  - `depositNFT` requires `ownerOf(tokenId)==msg.sender` and `_price <= allowableMaxPrice = floor * (10000 + floorPriceIncreasePercentage)/10000`, and accepts `_freeIndex` inactive node slots.
- **Live raw state (`evidence/live_state_avax.json`):**
  - `AM.balance=87,540,000,000,000,000 wei`; `paused()=false`; `owner()=0x5fc60df02F92627eAc69952F85d05A5B3479f77C`; `paymentManager()=0xd106...`; proxy EIP-1967 impl `0x3b56...`, admin `0x5b4b...`.
  - `pools(ChunkMunkz)`: `initialFloorPrice=150,000,000,000,000,000` (0.15 AVAX), `activeNodeCount=27`, `floorPriceIncreasePercentage=3000`, `commissionPercentage=1000`, `floorPriceNodeIndex=59`, `lockDuration=172800`.
  - `nodes(pool,59)`: tokenId 231, price `143,000,000,000,000,000` -> live floor `0.143 AVAX`; `allowableMaxPrice=0.1859 AVAX`. Slots `node 0` and `node 1` both inactive.
  - `listedNFTs(pool,70)`: seller `0x2962...fC44`, price 0.143 AVAX, commission 1000, nodeIndex 2, isRewardable true; `listedNFTs(pool,184)`: seller `0xb607...Bab1`, price 0.143 AVAX, commission 1000, nodeIndex 14, isRewardable true; `ownerOf(70)=ownerOf(184)=AM`.
  - PaymentManager: `paused=false`, `veARTPercentage=10000`, `veARTAddress=0x72b73fa1569dF9fF1aE9b29CD5b164Af6c02EbaA`, `companyWallet=0xfa11...50d2`, `collectionRoyalties(pool)` disabled; `royaltyInfo(70/184, 0.143e18)` = receiver `0xAe9cda1d8EE9718Be130aE545019496ae1413258`, amount `0.00715 AVAX` (5.0%).
- **Fork proof at live pin (`evidence/fork_test.log`, block 103755700):** 5/5 PASS:
  - `test_positive_buyNFTs_reuse_freshPin`: buys 70/184 at 0.143, deposits at P=D, calls `buyNFTs{value:D}`, seller gain `148,818,000,000,000,000 wei` (1.7P), buyer delta `-87,540,000,000,000,000`, loop profit `61,278,000,000,000,000 wei`, AM balance `0`.
  - `test_positive_atomic_executor_freshPin`: single helper contract deployment succeeds; AM balance 0; recipient gets both NFTs + `148,818,000,000,000,000 wei`; gas approx 1.59M in test / script estimate 1,893,444.
  - Independent negative controls: single `buyNFT` self-trade net `-13,131,000,000,000,000 wei` (pays 15% commission+royalty) and AM balance unchanged at D (no reuse); `buyNFTs` with `msg.value=P-1` reverts `"Incorrect payment amount"`; self-listing at `P=0.10 AVAX > D` makes second payout revert (solvency bound `(k-1)P<=D`), AM balance untouched.

### Difference table (dossier vs live)
| Item | Dossier claim | Live at block 103755700 | Difference / note |
|---|---|---|---|
| AM balance | `0.08754 AVAX` | identical `87,540,000,000,000,000 wei` | no exploit / no change |
| pauseflag / impl / owner | false / `0x3B56...` / `0x5fc6...` | identical | no upgrade/pause |
| Listings 70/184 | active 0.143 AVAX, node slots 0/1 free | identical (sellers 0x2962.../0xb607..., prices 0.143, rewardable true, owner AM, slots 0/1 inactive) | unchanged |
| Pool floor/max | floor 0.143, max 0.1859 | identical (node 59 price 0.143; inc 3000) | unchanged |
| Commission/royalty | 10% commission to VeArt, 5% royalty, 85% seller | identical (`veARTPercentage=10000`, commission 1000, royaltyInfo 5%) | unchanged |
| Dossier net after gas | `~0.0485 AVAX` / `~$0.28` using 1.70M gas at 7.5 nAVAX | `0.047077 AVAX` / **`$0.269`** using 1,893,444 gas (fresh dry-run) at 7.5 nAVAX | same order; gas 11% higher because atomic executor deploys seller+executor; still dust `< $5` |
| Capital treatment | "0.286 AVAX inventory retained as NFTs" | all-in on-chain capital `0.38774 AVAX = $2.217`; cash flow if NFTs not resold `-0.224722 AVAX (-$1.285)` + 2 NFTs | highlight inventory/resale risk, not free capital |
| Repatriation | not netted in dossier | Li.Fi quote burns ~22%: `0.061278 AVAX -> 0.00018358 ETH ($0.273)`; net after gas `$0.269 -> ~$0.21` | decisive extra cost; still ineligible `< $5` |

## 2. Cross-chain funding and repatriation (ETH treasury)

- **ETH → Avalanche (funding):** treasury ETH on Ethereum mainnet. Best live quote at ~00:42 UTC (Li.Fi aggregator → Layerswap, raw in `evidence/lifi_quotes_raw.json`): `0.003 ETH` (`~$4.46`) → `0.77494972 AVAX`, min `0.76707547 AVAX`, fee costs `0.0000075 ETH` + `0.00001324 ETH` + send gas `0.00003640 ETH` (`~$0.085` total), ~16s. Required on Avalanche: `0.37354 AVAX` principal + `0.01420 AVAX` gas = `0.38774 AVAX` (`$2.217`); so `0.003 ETH` quote covers it. Fallback: Avalanche Bridge/Core `ETH→WETH→AVAX` (contract bridge, requires Ethereum approval/gas + Avalanche claim gas; exact live fee `UNVERIFIED` but fixed cost > $0.05); CEX fallback (KYC/sanctions, withdrawal minimum/fee, delay; not recommended).
- **Avalanche → ETH (repatriation):** Li.Fi/Layerswap quote for gross `0.061278 AVAX` → `0.00018358 ETH` (`$0.273` at ETH $1,486.57), min `0.00018175 ETH`; fee costs `0.000153195 AVAX` + `0.01365785 AVAX`, send gas `0.00493 AVAX`, ~25s. After applying same route to on-chain net `0.047077 AVAX`, proceeds ≈ `$0.21` before destination gas. Fallbacks: Core Avalanche Bridge AVAX → WETH on Ethereum (claim needs Ethereum gas; contract/counterparty risk; exact fee UNVERIFIED); swap AVAX→USDC on Trader Joe + CCTP USDC Avalanche→Ethereum + Ethereum swap (multi gas/approval/fee, minimum economical size > $0.30); CEX (KYC + withdrawal min/fee > value). **Every route leaves net after all costs far below `$5` and generally negative for the capital round-trip.**
- **Gas-token acquisition:** AVAX is native gas on Avalanche C-Chain; acquire via the ETH→AVAX route above (needs only ~0.014–0.028 AVAX for gas plus principal 0.37354 AVAX) or hold seed AVAX. Fallback swap ETH→AVAX on a central exchange or bridge.
- **Net repatriated value:** best-case on-chain net after gas `0.047077 AVAX` = `$0.269` before bridge; after Li.Fi quote/bridge ≈ `$0.21` (before Ethereum destination gas/withdrawal), i.e. **<$5 and below any sane gas/effort threshold**; if NFTs not resold, net cash flow is negative.

## 3. Private mempool / front-running

- **Avalanche C-Chain:** **no canonical Flashbots-Protect/MEV-Blocker-style public private-mempool RPC verified**; transactions go through C-Chain mempool/validators. Package uses a **single atomic deployment tx** (`SalvorExecutor` constructor) so no multi-tx partial state exists to be sandwiched; submit via direct RPC, own Avalanche node, or trusted validator/API endpoint. No private-mempool provider can be named/verified for AVAX; label exact sequencer private endpoint `UNVERIFIED`.
- **Copycat/front-run analysis:** state/listings are public; a watcher seeing the executor deployment bytecode in public mempool could copy the call (still requires 0.37354 AVAX capital and the same two live listings). Because the only value is ~`$0.27` and the contract balance caps loss at `D`, copying is economically irrational; atomic tx + low value is adequate mitigation. `buyNFTs` itself is nonReentrant per item; no reentrancy path exploited.
- **Non-EVM:** not applicable.

## 4. Flashloan feasibility

- **Verdict: flashloan unnecessary (capital is dust `$2.22`, fits $500); `flashloan_feasible=false`, fee `$0`.**
- Hypotheses tested:
  1. **Atomic flashloan of required asset:** If attacker already owns 2 eligible NFTs and only lacks payment `P`, Aave V3 Avalanche `WAVAX` (reserve `0xB31f66AA3C1e785363F0875A1B74E27b85FD66c7`) flashloan of `P=0.08754 AVAX` via `flashLoanSimple` at 0.05% premium = `0.00004377 AVAX` (`$0.00025`). Seller contract receives `1.7P`; sweep to buyer; repay `P+fee`; net `0.7P - fee - gas`. Interface/fee math exact, but **not fork-proven** (Aave V3 Avalanche reserve liquidity not queried because unnecessary); adds contract complexity and still requires 2 NFT inventory (`0.286 AVAX`). 
  2. **Acquisition-only flashloan:** Borrow `0.37354 AVAX`, buy 2 NFTs, deposit, call `buyNFTs`, receive `1.7P=0.148818 AVAX`, but still hold 2 NFTs (worth `0.286` only if resold) and must repay `0.37354+fee` same tx -> cannot repay atomically without NFT resale liquidity (no NFT DEX); non-atomic requires own capital. Unnecessary.
  3. **LP/receipt/PT token flashloan:** no LP/receipt/PT/collateral token required or produced. N/A.
  4. **Collateralized loop:** no borrow/yield loop; borrowing against collateral costs > gas with max gross `$0.43`. N/A.
  5. **Non-atomic substitute:** two EOA addresses (seller/buyer) sequential txs works with own capital (proof: fork test positive `test_positive_buyNFTs_reuse_freshPin`), but is front-runnable and needs two keys; atomic executor uses one key. No flashloan.

## 5. Minimum capital and loopability

- **All-in minimum (on Avalanche):** principal `0.37354 AVAX` (2 × 0.143 NFT acquisition + 0.08754 buyer msg.value) + gas `0.01420083 AVAX` (1,893,444 × 7.5 nAVAX) + bridge/slippage 0 if already on Avalanche = `0.38774083 AVAX` = **`$2.217`**. Funding from ETH adds ~`$0.05–0.10` quote fees; still far below `$500`. **Shortfall vs $500: $0**.
- **If NFTs not resold:** cash flow = `-0.224722 AVAX` (`-$1.285`) + two ChunkMunkz NFTs; capital is tied in inventory until resale. Worst-case if NFTs resale to zero value: lose `0.286 AVAX` inventory + gas `0.0142 AVAX` = `0.3002 AVAX` ≈ **`$1.716`** (plus bridge if attempted).
- **Loopability:** **not loopable** (`loopable=false`), one-shot (`loops=1`). Binding constraint `(k-1)P <= D` and `AM.balance` becomes `0` after first drain. Profit per loop `0.061278 AVAX` gross / `0.047077 AVAX` after gas; cumulative same; decay = no further balance; stop condition AM balance 0. Any future AVAX overpayment/donation to ArtMarketplace could reopen a tiny loop but is not present now.

## 6. Maximum profit and siblings

- **Optimized size:** for k NFTs self-listed at uniform P with one msg.value, max feasible `P=D/(k-1)`, attacker net `(0.85k-1)P = (0.85k-1)D/(k-1)`. Table:
  | k | P (AVAX) | attacker net before gas (AVAX) | USD |
  |---|---|---|---|
  | 2 (live practical) | 0.08754 | 0.061278 | $0.35037 |
  | 3 | 0.04377 | 0.0678435 | $0.38791 |
  | 4 | 0.02918 | 0.070032 | $0.40042 |
  | 5 | 0.021885 | 0.07112625 | $0.40668 |
  | 10 | 0.00972667 | 0.072950 | $0.41710 |
  | 50 | 0.00178653 | 0.074141 | $0.42391 |
  | ∞ | →0 | 0.074409 (0.85D) | **$0.42545** (theoretical max before gas) |
  k=2 is practical optimum; extra k requires more NFTs/inventory for <$0.08 gross gain.
- **Cap:** ArtMarketplace contract balance `D=0.08754 AVAX` (`$0.5005` contract loss); attacker net after gas at k=2 **`$0.269`**; after bridge ≈`$0.21`; even theoretical max `$0.425` < `$5`.
- **Sibling / duplicate table (live at block 103755700, `evidence/sibling_scan_avax.json`):**
  | Target | Chain | Address | TVL/live native | Estimated extractable | Status | Evidence |
  |---|---|---|---|---|---|---|
  | ArtMarketplace (target) | Avalanche | `0x6481...` | 0.08754 AVAX | $0.269 net after gas; $0.425 theoretical max | **live bug, NO-GO economic** | live_state/fork |
  | Other proxy using impl `0x3b56...` | Avalanche | none | — | $0 | none deployed | 203 addresses scanned; only `0x6481...` |
  | AssetManager | Avalanche | `0xab4fe2...` | 8,601.401 AVAX | $0 unprivileged | privileged/owner; no same bug | sibling scan / prior source audit |
  | VeArt | Avalanche | `0x72b73f...` | 1,801.084 AVAX + ART | $0 unprivileged | protocol treasury/owner; no same bug | sibling scan |
  | Marketplace V1 | Avalanche | `0xa9fb0a...` | 145.8599 AVAX | $0 | paused=true, user bidding-wallet escrow; withdraw own only | sibling scan / prior audit |
  | OfferPools (proxy 0xd864) | Avalanche | `0xd86456...` | 37.32 AVAX + 35,056 ART | $0 | offer escrow; per-token decrement; no msg.value reuse | sibling scan / source grep |
  | AuctionMarketplace | Avalanche | `0xa5128f...` | 3.30 AVAX | $0 | active bids escrow; bid/refund accounting; no batch msg.value | sibling scan |
  | PaymentManager | Avalanche | `0xd106ec...` | 0.7878 AVAX | $0 | whitelisted payout only; no direct unprivileged drain | sibling scan |
  | ListingPool / Ignite exchanges | Avalanche | `0xf65e...` / `0x3c26...` / `0x6dfb...` | 0.51 AVX / 338+77 wei | $0 | maker/escrow; no same bug | sibling scan |
- **Duplicate/overlap check:** searched `extractables/`, `pocs/INDEX.csv`, existing reports for Salvor/ArtMarketplace; only EX-40 targets Salvor. EX-32 (Arena SocialFi, Avalanche) is a different protocol/address (reentrancy old proxy), not overlapping. Dossier's SalvorOperator weak-RNG not included (low value, no direct drain).

## 7. Timing, locks and maturity

- **Gate:** none external (no oracle/epoch/keeper/victim). Live prerequisite is current state: `AM.balance==D`, listings 70/184 active, slots 0/1 free, not paused. Can execute permissionlessly now atomically.
- **Best window:** while listings 70/184 remain and AM balance = D; any user could buy those listings first (market race), owner could pause/emergencyWithdrawNFT or top-up/change commission. Owner has not paused at pin.
- **Locks >24 h:** none; `maturity_days=0`, `maturity_date=""`. Profit realization requires NFT resale, but that is market exit timing not protocol lock.
- **Dated calendar (UTC):**
  - `T0 2026-12-22 00:55` — state preflight, verify AM balance D/listings/floor.
  - `T0+1 min` — dry-run fork at pin 103755700 (expected 1,893,444 gas, 0.0284 max-fee / 0.0142 AVAX at base fee).
  - `T0+5 min` — if ignoring NO-GO: fund AVAX (0.388 AVAX) + atomic broadcast; otherwise **do not broadcast**.
  - `T0+~2s` — Avalanche C-Chain finality-ish inclusion; AM balance 0; deployer owns 2 NFTs, receives 1.7P.
  - `T0+1 h…days` — resell 2 NFTs (floor 0.143 AVAX each last on-chain; external buyer required), bridge proceeds (~$0.21) to ETH; no lock.

## 8. Risk assessment

| Risk | Likelihood | Impact | Mitigation | Residual |
|---|---|---|---|---|
| Smart contract: AM balance/paused/listings/floor change before tx | M | H | Constructor preflight exact checks (D, paused, seller/price/rewardable, floor cap, free slots); atomic revert; package aborts if changed | If changed after dry-run tx reverts; gas lost ~$0.08 |
| Market: NFT resale illiquidity / floor drop; need sell 2 NFTs to realize cash | H | M | Treat 0.286 AVAX as inventory; only flag profit after resale; NO-GO verdict already | High likelihood of negative cash flow if held; worst-case lose ~$1.72 (inventory+gas) |
| Market: AVAX price move | M | L | Profit dust; USD at $5.7177; even +50% still <$5 | Negligible |
| Execution: gas/RPC/nonce/key handling | L | L | Dry-run, chain-id gate, confirmation env, key only env; atomic single tx | Low |
| MEV/front-run/copycat | M | L | Atomic constructor; no private mempool on Avalanche; low value makes copy irrational | Low but public mempool copy possible; no value |
| Bridge: fee/delay/contract/counterparty | H | M | LiFi quote shows ~22% cost; fallback Core/CCTP/CEX; NO-GO | Net after bridge ~$0.21, fees > profit; bridge contract risk |
| Regulatory/legal: CEX fallback KYC/sanctions, NFT sale | L | L | Avoid CEX; own wallet/DeFi only; standard NFT transfer | Low; user jurisdiction compliance |
| Counterparty/admin: proxy owner pause/upgrade/commission/royalty/veArt config | M | L | Preflight `paused=false`; proxy impl checked; owner privileged can front-run; low value | Could zero out dust; no capital beyond $2.22 |
| Token behavior: ChunkMunkz ERC721 transfer/hook | L | L | Deployed standard ERC721, fork proof; receiver hooks implemented in helper | Low |
| Worst-case loss | — | — | Gas `$0.081` if NFTs resold at cost; if NFTs worthless and not resold, `0.3002 AVAX` ≈ `$1.716`; plus bridge if attempted; no principal loss beyond inventory | Bounded small, still no upside >$5 |

## 9. Execution package

- **Files (`broadcast/`):** `README.md`, `run.sh` (chain-id 43114, dry-run default, `CONFIRM_BROADCAST=YES_BROADCAST_EX-40` gate), `foundry.toml` (solc 0.8.26 via_ir), `src/SalvorExecutor.sol` (atomic executor + `SalvorSeller40`), `script/Exploit.s.sol` (`vm.startBroadcast`, reads `PRIVATE_KEY` only broadcast), `unsigned_tx.json` (unsigned deployment tx, chainId 43114, value 0.37354 AVAX, creation bytecode, gas_limit 2.1M).
- **Commands:** Dry-run: `RPC_URL=https://api.avax.network/ext/bc/C/rpc ./run.sh --dry-run`; Broadcast (guarded; NO-GO warning): set `PRIVATE_KEY`, `CONFIRM_BROADCAST=YES_BROADCAST_EX-40`, `./run.sh --broadcast`.
- **Preflight / expected output:** chain 43114; AM balance exact 0.08754 AVAX; paused false; listings 70/184 0.143 AVAX; floor cap; slots 0/1 free; dry-run outputs `Estimated total gas used for script: 1893444`, `SIMULATION COMPLETE`; post-state sender owns IDs 70/184, AM balance 0.
- **Simulation/fork evidence:** `evidence/fork_test.log`, `evidence/fork_test.t.sol` (5/5 PASS at pin 103755700 incl. 3 negative controls), `evidence/broadcast_dryrun.log`.
- **Private-mempool submission:** no canonical Avalanche private RPC; single atomic tx + direct/own-node RPC; exact command in README; do not split into multi-tx public mempool (sandwich/copy risk).
- **Rollback/exit if first tx lands but second fails:** no second tx — constructor atomic; if any internal call reverts, entire tx reverts (only gas lost). If tx lands, deployer receives both NFTs and all AVAX payout; no funds remain in helper/seller. If NFT resale fails, attacker holds two ChunkMunkz NFTs and is down ~0.224722 AVAX cash (plus gas).

## 10. Verdict and reasoning

- **NO-GO — `no_go`.**
- **Decisive numbers:** live contract balance `D=0.08754 AVAX` = `$0.5005`; attacker best practical net before gas `0.061278 AVAX` = `$0.3504`; gas `0.01420083 AVAX` = `$0.0812`; **net after gas `$0.269`**; net after best bridge quote ≈ `$0.21`; theoretical upper bound before gas `$0.4254`. All **`< $5`** threshold; requires `$2.217` capital plus NFT inventory resale risk; bridge/repatriation fees (~22% or fixed min) exceed/erase dust.
- **What would change the verdict:** ArtMarketplace (or a same-bug sibling) balance grows above **~`1.27 AVAX`** so `0.7D × $5.7177 - gas > $5` (or ~`1.4 AVAX` including bridge), with 2+ live eligible NFTs/resale liquidity and accessible cheap AVAX funding; OR AVAX price rises >~20× with same D (still needs NFT resale); OR gas/fees become zero and threshold still requires D>~1.25 AVAX. Owner pausing/withdrawing listings/upgrading kills it further (no revival).
- **Residual caveats for parent:** bug is genuine and live; only blocker is economics + inventory/repatriation; complete guarded broadcast package provided despite NO-GO.

## 11. Evidence index

- `evidence/live_state_avax.json` — pinned block header, chainId, gas, code hashes, EIP-1967 slots, raw eth_call results (`pools`, `nodes`, `listedNFTs`, `ownerOf`, `paused`, PaymentManager config, royaltyInfo, DEX reserves).
- `evidence/code_hash_pin_comparison.json` — code hashes identical at dossier pin 103721411 and live pin 103755700.
- `evidence/sibling_scan_avax.json` — 203 addresses live native balances/code sizes; only proxy using impl `0x3b56...` is target; other value holders/roles.
- `evidence/fork_test.log` + `evidence/fork_test.t.sol` — Foundry fork at block 103755700: 5/5 PASS incl. positive reuse, atomic executor, single-buy negative, insufficient-value revert, solvency revert.
- `evidence/broadcast_dryrun.log` — forge script dry-run at pin 103755700 (1,893,444 gas, no tx broadcast).
- `evidence/calculations.json` / `calculations.md` — exact arithmetic, k optimization table, capital, bridge.
- `evidence/lifi_quotes_raw.json` + `bridge_repatriation_check.json` — live cross-chain quotes (ETH↔AVAX) and fallback route analysis.
- `evidence/verified_source_excerpts.md` — verified ArtMarketplace/PaymentManager source snippets, live code hashes, commission/royalty config.
- `evidence/unverified_blockers.md` — UNVERIFIED items: exact bridge dynamic fees across alternatives, external ChunkMunkz resale liquidity/floor, unprivileged status of all 203 other contracts relies on prior audit + live balance/impl check, Aave V3 reserve not queried (unnecessary), Avalanche private-mempool absence.
