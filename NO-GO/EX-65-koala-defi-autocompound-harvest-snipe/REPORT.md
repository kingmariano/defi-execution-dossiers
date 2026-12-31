# EX-65 — Koala Defi — BNB Smart Chain

**Verdict:** NO-GO · **Category:** no_go
**Confidence:** HIGH (live state + fork proof + economics) · **State checked at:** 2026-12-22T01:25:35Z (fresh pin block 140741893; latest recheck 140744489)
**Dossier:** `extractables/executable_now/EX-65-koala-defi-autocompound-harvest-snipe.md` · **Broadcast package:** `broadcast/`

## 0. TL;DR

`NALISAutoCompound.deposit()` mints shares at `balanceOf()` before `_earn()` triggers `MasterChef.deposit(0, balance, ...)`, which pays the vault's **1,382.1102025752 NALIS** pending reward into the vault *after* the new depositor's shares are priced at stale 1.0 PPS. A fresh EOA can deposit NALIS, immediately `withdrawAll()` at the inflated PPS to capture a pro-rata slice of that pending reward, and sell back to BUSD.

The bug is still live at BSC block **140744489** (2026-12-22T01:25:35Z): `pendingNalis(0, 0xF7FAd1...) = 1,382,110,202,575,200,000,000` wei, `balanceOf() = totalShares() = 4,900e18`, runtime code hash unchanged `0x83cb6166...a9e407`. Fork proof at pin 140741893: 6.2 BUSD → 36,222.2584 NALIS → withdraw 37,439.6807 NALIS → **gross BUSD profit 0.181820618118821950 BUSD ($0.1818)**; gas 1,249,438 × 0.05 gwei = 0.000062472 BNB = **$0.0275**; **expected net now ≈ $0.1543**. Absolute live-liquidity cap (all 1,382.11 NALIS sold into the pair, pre-held NALIS route, minimal gas) is **≈ $0.2135 net**.

All-in minimum capital is **$6.23** (6.2 BUSD working capital + BNB gas; principal returned in the same sequence), which fits the $500 budget, and no flashloan is needed (atomic contract flashloans are impossible due to `notContract`). **NO-GO — `no_go`:** the verified extraction is real but one-shot and its expected net **$0.154** (maximum **$0.214**) is far below the campaign's **$5** minimum-profit threshold, with no loop (`nalisPerBlock = 0`).

## 1. Dossier re-derivation against live state

- **Protocol/chain:** Koala Defi (`koala-defi`), BNB Smart Chain (chain id 56). Addresses verified live:
  - `NALISAutoCompound` vault (target): `0xF7FAd1cd5744e0a4c041761A9fa81b1C6F81F6Cd` (runtime 10,760 bytes, keccak `0x83cb61666d26f942fb8bd2f50d41be452ac552d12d11def06afd4252f0a9e407` at dossier pin 140700000, fresh pin 140741893 and latest 140744489).
  - MasterChef: `0x7b3cA828e189739660310B47fC89B3a3e8A0E564` (keccak `0x9de38c0d898950de8565826220e81a4b3d36696f693928140f285be8d6d7cdfa`).
  - NALIS: `0xB2EbAa0aD65e9c888008bF10646016f7FcDd73C3` (18 decimals; `burnRateTax()=0`); BUSD: `0xe9e7CEA3DedcA5984780Bafc599bD69ADd087D56`.
  - ApeSwap NALIS/BUSD pair: `0x138ACb44F9f2e4E7F3bbcB7BBb1a268068dC202C` (token0=Nalis, token1=BUSD). ApeSwap router `0xcF0feBd3f17CEf5b47b0cD257aCf6025c5BFf3b7` (factory `0x0841BD0B734E4F5853f0dD8d7Ea041c241fb0Da6`).
  - Empty second vault: `0xe48b8FB0cDDA4e42346e5e4B402bF538c1Cad5CA` (`totalShares=0`, `balanceOf()=0`, `pendingNalis=0`).
- **Pinned blocks:** dossier pin **140700000** hash `0xedc96240...74624` (2026-12-21T19:51:46Z); fresh pin **140741893** hash `0xa22269ad...4c922f` (2026-12-22T01:06:07Z); latest recheck **140744489** hash `0x40c489df...4720db` (2026-12-22T01:25:35Z). Raw headers in `evidence/blocks.json`.
- **Exact bug path in the deployed/verified source** (`evidence/source_excerpts.txt`, `evidence/source_excerpts_masterchef.txt`):
  1. `deposit(uint256 _amount) external whenNotPaused notContract`: `pool = balanceOf()` reads MasterChef `userInfo(0,vault).amount` (4,900 NALIS) + vault token balance (0), **excluding** the 1,382.11 NALIS pending in MasterChef.
  2. `safeTransferFrom` pulls new NALIS; shares are minted `currentShares = _amount * totalShares / pool` → at 1.0 PPS stale price.
  3. `_earn()` calls `MasterChef.deposit(0, bal, BURN_ADDRESS, false)`. MasterChef at line 366 calls `payOrLockupPendingNalis(0,false)` **before** crediting `_amount`; this transfers the vault's 1,382.1102025752 pending NALIS to the vault. The pre-computed `bal` (deposit amount) is then staked; the harvested pending NALIS stays as idle `available()`.
  4. `withdrawAll()` → `withdraw(shares)` computes `currentAmount = balanceOf() * _shares / totalShares` using post-harvest `balanceOf() = 4,900 + deposit + 1,382.11`, paying the new depositor a pro-rata slice of the pre-existing reward; existing holders absorb the loss.
  5. The attacker sells NALIS back to BUSD on the ApeSwap pair.
  - Guards: only `notContract` (`!isContract(msg.sender) && msg.sender == tx.origin`) requires ordinary EOA transactions (cannot be wrapped atomically in a contract), and `whenNotPaused` (vault is not paused; fork proof passes). No owner/governance/signature/victim action needed.
- **Live state reads** (raw JSON in `evidence/live_rpc_reads_pin.json` and `live_rpc_reads_latest.json`):
  - `pendingNalis(0,vault)`: `1382110202575200000000` (`eth_call` raw at pin and latest).
  - `balanceOf()`: `4900000000000000000000`; `totalShares()`: `4900000000000000000000`; `available()`: `0`; `getPricePerFullShare()`: `1000000000000000000`.
  - `MasterChef.nalisPerBlock()`: `0`; `userInfo(0,vault).amount`: `4900000000000000000000`.
  - `nalis.balanceOf(MasterChef)`: `6839188753152584703081858`; `nalis.balanceOf(vault)`: `0`; `burnRateTax()`: `0`.
  - Pair reserves at pin/latest: `7,171,324.933465134945687266 NALIS / 1,218.840658541322602728 BUSD` (reserves updated at timestamp 1797892762). BNB/BUSD pair `0x58F8...Dc16`: `7,901.418155304357378781 WBNB / 3,478,006.687805619227600912 BUSD` → BNB ≈ **$440.20**. `eth_gasPrice` = 50,000,000 wei (0.05 gwei).
  - **Bug still present? Yes; path reachable? Yes.** Fresh fork test `test_live_positive_busd_620` PASS (`evidence/fork_tests.log`): exact 0.181820618118821950 BUSD gross, `pendingNalis` after deposit = 0, vault balance after = 5,064.687939137332334739 NALIS, holder loss = 1,217.422263437867665261 NALIS = attacker NALIS profit.
- **Independent negative controls (fork-proven, same deployed bytecode):**
  1. `test_neg_harvest_first_removes_opportunity`: call `harvest()` first → pending becomes 0 (caller call fee 3.455275506438 NALIS); subsequent 42,600 NALIS deposit/withdraw returns 42,599.999999999999999999 NALIS (≤ principal, no gain). Proves profit requires the stale pre-harvest share price.
  2. `test_neg_contract_deposit_reverts`: helper contract calling `deposit` reverts `contract not allowed` (`notContract`).
  3. `test_neg_zero_shares_withdraw_reverts`: `withdraw(0)` reverts `Nothing to withdraw`.

**Difference table: dossier claim vs live observation**

| Item | Dossier said (pin 140700000) | Live observation (pin 140741893 / latest 140744489) | Difference |
|---|---|---|---|
| Vault code hash | deployed at 140700000 | `0x83cb6166...a9e407` at 140700000, 140741893, 140744489 | unchanged; still vulnerable |
| Pending reward | 1,382.1102025752 NALIS | `1382110202575200000000` wei at fresh pin and latest | identical; unharvested |
| Vault `balanceOf()` / `totalShares()` | 4,900 / 4,900 NALIS | `4900e18` / `4900e18` at fresh pin and latest | identical |
| NALIS/BUSD reserves | 7,166,410.536 / 1,219.667710 BUSD | 7,171,324.933 / 1,218.840659 BUSD | +4,914 NALIS / −0.827 BUSD vs dossier |
| BNB price | ≈438.23 BUSD | ≈440.20 BUSD (BNB/BUSD pair) | +0.45% |
| Gas price | 0.05 gwei | 50,000,000 wei = 0.05 gwei | unchanged |
| 6.2 BUSD round-trip gross | 0.182068765130932248 BUSD | 0.181820618118821950 BUSD | −0.000248 BUSD due to reserve drift |
| Gas / net | 1.2M gas ≈ $0.0263; net ≈ $0.1558 | 1,249,438 gas = 0.000062472 BNB = $0.0275; net **$0.1543** | net −$0.0015; same conclusion |
| Absolute cap | 1,382.11 NALIS ≈ $0.2352 | 1,382.11 NALIS sell quote 0.234389 BUSD gross; max net ≈**$0.2135** after minimal direct-route gas | dossier omitted sell impact/minimal gas nuance; cap remains ~$0.21–0.23 |
| Direct-NALIS route (X=42,600) | +1,239.534623783232 NALIS | identical `1239534623783232000000` wei | unchanged |
| Siblings | legacy locker residual 3.5882 NALIS underfunded; second vault empty | confirmed second vault empty; MasterChef nalisPerBlock=0; Polygon MC nalisPerBlock=0; locker balance 3.588197 NALIS / totalLock 143.106876 | confirms no additive sibling |
| Dossier economic conclusion | "tiny but positive net" EXTRACTABLE | live bug real, gross positive, but **expected net $0.154 / max $0.214 < $5 threshold**, one-shot | **NO-GO (economic threshold)** |

## 2. Cross-chain funding and repatriation (ETH treasury)

Ethereum mainnet (chain id 1) is the treasury chain. **Live Across suggested-fees quotes** are saved in `evidence/bridge_quotes_across.json` (queried 2026-12-22T01:28Z).

- **ETH → BSC (funding + gas token):**
  - **Primary route:** Across V3 SpokePool Ethereum `0x5c7BCd6E7De5423a257D81B442095A1a6ced35C5` → BSC SpokePool `0x4e8E101924eDE233C13e2D8622DC8aED2872d505`. Deposit native ETH; receive WETH/pegged-ETH `0x2170Ed0880ac9A755fd29B2688956BD959F933F8` on BSC. Live quote for **0.005 ETH**: fee `2,221,427,205,652` wei ≈ **$0.0033**, output `4,997,778,572,794,348` wei, estimated fill **2 s**, `isAmountTooLow=false`. **Minimum:** 0.00001 ETH quote is rejected HTTP 400 `AMOUNT_TOO_LOW`; use ≥ ~0.001 ETH or CEX for a gas seed.
  - **Gas-token acquisition:** Across delivers pegged WETH (`0x2170...`), not native BNB. Swap part of it to WBNB `0xbb4CdB9CBd36B01d1cBaEBF2De08d9173bc095c` via PancakeSwap router `0x10ED43C718714eb63d5aA57B78B54704E256024E`, then `WBNB.withdraw()` to native BNB for gas. Working capital BUSD can be obtained by swapping the same bridged WETH to BUSD on PancakeSwap/ApeSwap. Fallback: CEX (Binance) withdrawal of BNB/BUSD directly to BSC (KYC, withdrawal fee/time) or Stargate/LayerZero route.
- **BSC → ETH (repatriation of profit):**
  - Profit asset is BUSD (or BNB dust). Swap BUSD → WETH (`0x2170...`) via PancakeSwap/ApeSwap, then across BSC SpokePool `0x4e8E...d505` → Ethereum `0x5c7BCd6E7De5423a257D81B442095A1a6ced35C5`.
  - Live quote for **0.01 WETH**: fee `10,715,167,433,786` wei ≈ 0.107% of notional, output `9,989,284,832,566,214` wei, fill **8 s**. **Tiny-profit blocker:** the same route for **0.0002 WETH (~$0.30)** returns HTTP 400 `AMOUNT_TOO_LOW`; single-run EX-65 net is ≈$0.15, below practical bridge minimum after swap/slippage. Fallbacks: (a) accumulate BUSD/BNB on BSC until ≥ economic bridge minimum (~0.01 WETH) then bridge once; (b) CEX deposit BUSD/BNB on Binance and withdraw ETH/USDT to Ethereum (fee/KYC); (c) hold on BSC and swap/bridge later.
  - **Net repatriated value after all costs:** single-run gross $0.1818 − gas $0.0275 = $0.1543 on BSC; bridging the ~$0.15 profit alone is uneconomic (AMOUNT_TOO_LOW/swap costs ≥ profit). If treasury must be Ethereum and funds start there, cross-chain round-trip fees (>$0.30 minimum + CEX fees) also exceed the entire profit. This further reinforces NO-GO; it does not create a positive path.

## 3. Private mempool / front-running

- **BSC EVM private route (named, live-checked):** bloXroute Protect RPC **`https://bsc.rpc.blxrbdn.com`** (chain id 56 confirmed live; default in `run.sh`/`submit.sh`), alternatives **48Club** `https://privacy.bsc-rpc.com` or personal `https://{prefix}.rpc.48.club`, and **PancakeSwap MEV Guard** `https://bscrpc.pancakeswap.finance`. These route transactions privately to builders/validators rather than the public mempool. Flashbots Protect/MEV Blocker are not BSC routes.
- **Submission command:** `RPC_URL="<BSC read RPC>" PRIVATE_RPC_URL="https://bsc.rpc.blxrbdn.com" CONFIRM_BROADCAST=YES PRIVATE_KEY="$PRIVATE_KEY" ./submit.sh --send`. `run.sh --broadcast` also accepts `PRIVATE_RPC_URL` and enforces chain id/state/code checks. There is no native same-block bundle requirement at this size, but the critical `deposit` tx must be private.
- **Copycat/front-run analysis:** the pending reward and vault state are public. Any searcher observing a public `deposit` calldata can front-run with an ordinary EOA (same `notContract` eligibility) to trigger harvest and mint stale-price shares first, taking the 1,382 NALIS reward; the victim's `deposit` then mints at the updated PPS. A rational standalone `harvest()` only earns 0.25% call fee = 3.455 NALIS ≈ $0.0006 (< gas), so harvest-only front-running is unlikely; a competing sniping depositor is the real copycat threat, though the $0.18 absolute prize is small versus gas/attention. Because `notContract` forces EOA txs (approve, swap, deposit, withdraw, swap), the sequence cannot be wrapped atomically in a contract; use private relay and submit deposit→withdraw back-to-back immediately. Public mempool is not recommended.

## 4. Flashloan feasibility

- **Atomic flashloan of BUSD/NALIS:** **impossible** for any standard receiver-contract lender (Aave V3 BSC, Balancer V2, Uniswap V3, PancakeSwap V2/V3, Morpho/Euler) because the borrower callback executes `deposit`/`withdraw` as a contract (`msg.sender = receiver contract`, `isContract(msg.sender)=true`); `notContract` reverts `contract not allowed`/`proxy contract not allowed`. Even a hypothetical EOA-direct lender would still require repayment and adds no value. Capital is tiny ($6.2), so no lender is needed.
- **Acquisition-only flashloan:** **unnecessary**; 6.2 BUSD is returned in the same sequence. If a flashloan fee were applied it would reduce net (Aave V3 BSC BUSD fee 0.05% on 6.2 BUSD = 0.0031 BUSD ≈ $0.0031, ~2% of gross); and the receiver contract cannot call `deposit`.
- **LP/receipt/PT token flashloan:** N/A; the exploit needs NALIS, not vault shares/LP/receipt tokens; the ApeSwap pair LP token is not used or needed.
- **Flashloan + collateralized loop:** N/A; no lending market, collateral, or debt position; one-shot share-price mispricing only.
- **Non-atomic substitute:** best funding is the attacker's own BUSD (6.2 BUSD) on an EOA; buy NALIS → approve vault → deposit (triggers harvest) → `withdrawAll()` → approve router → sell NALIS. BNB gas is held/acquired as above.
- **Verdict:** **unnecessary (capital $6.2 fits $500; flashloan fee would only hurt), and atomic contract flashloan impossible due `notContract`.** Fork proof uses own capital at pin 140741893.

## 5. Minimum capital and loopability

- **All-in minimum:**
  - Principal/token acquisition: **6.2 BUSD** (≈ $6.20; returned in the same sequence; buys 36,222.2576 NALIS at pin via ApeSwap quote, then sells back 37,439.6807 NALIS). Slippage and 0.2% ApeSwap fee twice are already reflected in realized gross.
  - Gas: 7 EOA txs (approve BUSD, buy swap, approve NALIS, deposit, withdrawAll, approve NALIS, sell swap); conservative Forge fork gas **1,249,438** at 0.05 gwei = 0.000062472 BNB = **$0.0275** at BNB $440.20. (Dossier estimated 1.2M gas; actual test gas confirms ~1.249M.)
  - Flashloan fee $0; bridge fee $0 if already on BSC (cross-chain funding adds ≥ ~$0.30 min/bridge or CEX fee, see §2); lock $0.
  - **Total all-in minimum = $6.23** (6.2 BUSD + $0.0275 gas) — **fits $500** with ~80x headroom. Principal is returned immediately; the capital gate is not binding.
- **Loopability:** **not loopable / one-shot (loops = 0)**. Binding constraint: `MasterChef.pendingNalis(0, vault) = 1,382.1102025752 NALIS` and `nalisPerBlock = 0`; the first `deposit()` harvests all pending into the vault (`pendingNalis` becomes 0), and there is no emission to accrue new rewards. Per-loop net = $0.1543; cumulative max = $0.1543 (optimized) / silent cap $0.2135; decay = 100% after the single deposit; stop condition: `pendingNalis(0,vault) == 0` (or `nalisPerBlock` re-enabled by governance, not present now). Attempting repeated deposits after harvest yields ≤ principal (negative control `test_neg_harvest_first_removes_opportunity`).
- **Sensitivity:** BUSD route gross 0.18182 BUSD; net turns negative when gas price exceeds ~0.33 gwei at current BNB price (break-even ≈ gross / 1,249,438 gas × BNB price). Direct-NALIS route tolerates ~0.6–0.7 gwei but requires already holding NALIS. At current 0.05 gwei net is positive but tiny.

## 6. Maximum profit and siblings

- **Optimized size / current-state cap:** Using live reserves `R_N=7,171,324.933465134945687266 NALIS`, `R_B=1,218.840658541322602728 BUSD`, ApeSwap fee 0.2% (`998/1000`), pending `P=1,382.1102025752`, vault `V=4,900`:
  - Buy `B` BUSD → `x = B·0.998·R_N/(R_B+B·0.998)` NALIS (new reserves `R_B'=R_B+B`, `R_N'=R_N−x`).
  - Shares minted at stale 1.0 PPS = `x`; after harvest, withdraw gives `y = x·(V+x+P)/(V+x)` NALIS; profit NALIS = `x·P/(V+x)`.
  - Sell `y` NALIS → `B_out = y·0.998·R_B'/(R_N'+y·0.998)`.
  - At **B = 6.2 BUSD**: `x=36,222.2584245896977364659`, `y=37,439.6806880275654017279`, `B_out=6.381820618118821950 BUSD`, gross **0.181820618118821950 BUSD**. Grid optimum ≈ **6.1934 BUSD** with gross **0.1818206425 BUSD** (difference < 3e-8 BUSD). Fork test at B=6.2 gives exact `busd_profit_wei=181820618118821950`.
  - **Absolute cap** = full pending reward `P` if attacker already holds enough NALIS (X→∞ profit→P): selling 1,382.1102025752 NALIS into current reserves gives `0.234388997477812693 BUSD` gross; minus minimal direct-route gas (test direct route 779,871 + ~170k sell/approve ≈ 950,000 gas = $0.0209) = **≈$0.2135 net**. With X=42,600 NALIS, profit is 1,239.534623783232 NALIS → sell quote 0.210214 BUSD gross → ~$0.1893 net after ~$0.0209 gas. All paths < $5.
- **Sibling table (live checks at fresh pin 140741893; evidence `evidence/sibling_scan.json`):**

| Target | Chain | Address | TVL / live state | Estimated extractable | Status / evidence |
|---|---|---|---|---|---|
| **NALISAutoCompound (target)** | BSC | `0xF7FAd1cd5744e0a4c041761A9fa81b1C6F81F6Cd` | pending `1,382.1102025752 NALIS`; vault 4,900 NALIS; pair exit 1,218.84 BUSD | gross **$0.1818** @6.2 BUSD; max cap gross **$0.2344** / net **$0.2135** | **Live & fork-proven**; EOA `notContract`; one-shot; target |
| Second NALISAutoCompound | BSC | `0xe48b8FB0cDDA4e42346e5e4B402bF538c1Cad5CA` | `totalShares=0`, `balanceOf=0`, `available=0`, `pendingNalis=0` | $0 | empty; no value |
| BSC MasterChef pool 0 (NALIS) | BSC | `0x7b3cA828e189739660310B47fC89B3a3e8A0E564` | `poolLength=12`, `nalisPerBlock=0`, `totalLockedUpRewards=565.152258 NALIS`, NALIS balance 6,839,188.75 | 0 direct (only debt/pending for stakers; audited round-trip fuzz delta ≤0) | standard MasterChef; no new emissions; no unprivileged direct drain |
| Polygon NALIS ecosystem | Polygon | MC `0xf6948f00...1019`, pNALIS `0x04f2...29A9` | `nalisPerBlock=0`; pNALIS totalSupply 46,890,343.84; no NALISAutoCompound in verified source set | $0 | dossier round-trip fuzz on Polygon MC/TheBush delta ≤0; no AutoCompound sibling |
| Legacy NALISLockerDistribution | BSC | `0xABCe974eF3385A07bBa8298E9bE55fA05e207471` | NALIS balance `3.588197002110540474`; totalLock `143.106876 NALIS` (underfunded) | ≈$0.00061 (holder-only old lock; fresh EOA cannot use) | excluded; not attacker-accessible |
| Other Koala families (TheBush, Referral, Wheel, Bingo, IKO, KoalaMarket, Bridge) | BSC/Polygon | dossier audited | no other unprivileged extraction | $0 | wave_13 audit + fuzz; venue admin paths privileged |
| Duplicate/overlap | — | — | no other EX dossier/report targets Koala Defi | — | `pocs/INDEX.csv` only EX-65; EX-66 is Aperture LM |

- **Cap:** live pending rewards `1,382.1102025752 NALIS` and ApeSwap exit liquidity (~1,218.84 BUSD reserve). Even selling the entire pending reward yields only ~$0.234 gross; no liquidity/exit/bridge path can raise this. No sibling adds material value.

## 7. Timing, locks and maturity

- **Best execution window:** immediately; there is **no gate** (no oracle/epoch/report/NAV/keeper/liquidation/victim). The opportunity is live one-shot state; first `deposit`/`harvest` consumes it. Be first by submitting via private relay immediately after preflight; no permissionless trigger needs manufacturing because the state is already armed.
- **Locks >24 h:** none. `withdrawFeePeriod=0`, `withdrawFee=0`, `performanceFee=0`; deposit and withdraw complete in the same block/sequence; maturity **0 days**.
- **Dated calendar (UTC):**
  - `2026-12-22T01:06:07Z` (fresh pin block 140741893): state verified; fork exploit PASS; fork negative controls PASS.
  - `2026-12-22T01:25:35Z` (latest recheck block 140744489): pending/state unchanged; still unharvested.
  - `T0 + 0–5 min`: `./run.sh --dry-run` with archive fork RPC; verify chain 56, vault code hash, `pendingNalis > 0`, pair quote; fund EOA with ~6.2 BUSD + ~0.001 BNB.
  - `T0 + ~5 min`: `CONFIRM_BROADCAST=YES PRIVATE_KEY="$PRIVATE_KEY" ./submit.sh --send` via bloXroute Protect/48Club/Pancake MEV Guard; approve+buy+deposit critical sequence included; inclusion next blocks (~3 s each).
  - `T0 + same sequence`: `deposit` harvests pending → `withdrawAll` → sell NALIS → BUSD returned to EOA; immediately check `pendingNalis(0,vault)==0`.
  - `T0 + 1 day+`: no lock/maturity; one-shot complete; only revisit if governance re-enables NALIS emissions or a new pending pool is found. Even if the run is skipped, profit remains <$5 at current state.

## 8. Risk assessment

| Risk | Likelihood | Impact | Mitigation | Residual |
|---|---|---|---|---|
| Smart contract: `deposit`/`withdrawAll` logic differs under live state, pause, or rounding | L | M | Fork-proven at fresh pin on deployed bytecode; run.sh checks vault code hash `0x83cb...e407`, pending>0, chain 56; negative controls prove stale-price dependency | Low; rounding 1 wei observed in negative control, immaterial |
| Smart contract: `notContract` blocks contract wallets/multisigs; admin pause/upgrade | M (sender type) / L (admin) | M | Require plain EOA; no proxy/upgrade in source; code hash preflight; paused() false in fork | Low; smart-account users cannot run package |
| Market: NALIS/BUSD price or reserves move; slippage; BUSD depeg | M | M | Script uses live reserves and `MIN_BUSD_OUT_WEI=6.36 BUSD`; realized fork quote; exit is 37.4k NALIS vs 7.17M reserve (~0.5% impact); BUSD=$1 assumption | Low-Medium; if BUSD depegs, USD net shrinks |
| Execution: 7 sequential EOA txs; nonce/order/RPC failure; broadcast state drift between simulation and inclusion | M | M | Guarded run.sh/submit.sh preflight; private relay; `withdrawAll` on-chain; abort on state/code/minOut; bundle/back-to-back submission | Low-Medium; if buy lands but deposit fails, sell NALIS back at ~$0.15 loss |
| MEV/front-running: competing EOA snipes stale deposit first, or victim/keeper harvests | H if public / M private | H (opportunity lost) | Mandatory private relay (bloXroute/48Club/Pancake MEV Guard); no public mempool; `notContract` blocks contract atomic front-run but not EOA copycats; small absolute prize reduces incentive | Medium; opportunity consumed permanently on first harvest, loss only gas ~$0.0275 |
| Bridge: cross-chain funding/repatriation delay, minimum, wrapped-asset, counterparty | M | M | If operating on BSC pre-funded, no bridge; Across supports both routes; live quotes saved; CEX fallback; single-run profit below bridge minimum so do not bridge dust | Medium if treasury on Ethereum; repatriation uneconomic at $0.15 |
| Regulatory/legal: exploit/MEV, sanctions, CEX KYC/off-ramp, jurisdiction | L | M | Self-custody EOA; no KYC on-chain; user responsible for jurisdiction/legal review; software only interacts with public permissionless contracts | Medium legal uncertainty; user decision |
| Counterparty: Koala admin/owner could harvest or change fees/emissions before inclusion | L | H | No privileged action required for exploit; admin could call `harvest()`/pause if watching; monitor preflight and submit promptly; code-hash check detects upgrade (none present) | Low; one-shot race only |
| Sibling/unverified: hidden larger NALIS pending pool or polygon sibling | L | L | MasterChef `nalisPerBlock=0`; second vault empty; Polygon MC `nalisPerBlock=0`; only target vault has value; sibling scan documented | UNVERIFIED exhaustive staker scan outside audited families; no evidence of larger pool |

- **Worst-case loss:** If running on BSC with own 6.2 BUSD: gas ≈ **$0.0275** if txs revert before swap; if buy swap lands and deposit/withdraw fails, sell NALIS back and lose ApeSwap fee + ~0.5% price impact ≈ **$0.12–0.15** plus gas; if the NALIS pair loses all liquidity while holding bought NALIS, worst-case capital at risk is **≈$6.23** (all-in). No flashloan fee, no protocol lock, no bridge if pre-funded on BSC. Cross-chain funding adds bridge/CEX fees ≥ $0.30–2 and could exceed the entire profit.

## 9. Execution package

- **Files:**
  - `broadcast/README.md` — exact commands, env names, addresses, expected output, abort conditions, explorer links, bridge/private routes.
  - `broadcast/run.sh` — preflight + dry-run default; `--broadcast` requires `CONFIRM_BROADCAST=YES`, `PRIVATE_KEY`, chain id 56, code hash/state checks; default private RPC `https://bsc.rpc.blxrbdn.com` (overridable `PRIVATE_RPC_URL`).
  - `broadcast/submit.sh` — private-mempool wrapper; dry-run unless `--send`; requires `CONFIRM_BROADCAST=YES`, `RPC_URL`, `PRIVATE_KEY`.
  - `broadcast/script/Exploit.s.sol` — 7-step EOA sequence (ApeSwap buy, approve, deposit, withdrawAll, approve, sell) with `SIMULATE_ONLY=1` fork dry-run mode (deals 6.2 BUSD to placeholder sender) and live broadcast mode.
  - `broadcast/unsigned_txs.json` — 7 unsigned tx templates with placeholder attacker `0x...BEEF`; regenerate with script for real EOA.
  - `broadcast/test/Exploit.t.sol` — fork positive tests + independent negative controls.
  - `broadcast/foundry.toml`, vendored `broadcast/lib/forge-std/` (not listed in verdict files).
- **Exact commands (copy-pasteable; env names only):**
  ```bash
  cd execution-campaign/reports/EX-65-koala-defi-autocompound-harvest-snipe/broadcast
  export RPC_URL="<BSC mainnet read RPC>"
  export FORK_RPC_URL="<BSC archive RPC for fork dry-run>"   # defaults to RPC_URL
  ./run.sh --dry-run
  # broadcast only after reviewing REPORT.md (NO-GO; not recommended economically):
  export CONFIRM_BROADCAST=YES
  export PRIVATE_KEY="<your funded plain EOA private key in your own shell>"
  export PRIVATE_RPC_URL="https://bsc.rpc.blxrbdn.com"   # or https://privacy.bsc-rpc.com / https://bscrpc.pancakeswap.finance
  ./submit.sh --send
  ```
- **Env var names only:** `RPC_URL`, `FORK_RPC_URL`, `PIN_BLOCK` (default 140741893), `SENDER_ADDRESS`, `CAPITAL_BUSD_WEI` (default `6200000000000000000`), `MIN_BUSD_OUT_WEI` (default `6360000000000000000`), `PRIVATE_KEY`, `PRIVATE_RPC_URL`, `CONFIRM_BROADCAST=YES`, `SIMULATE_ONLY` (set by run.sh).
- **Preflight checks (run.sh):** chain id 56; vault code hash `0x83cb61666d26f942fb8bd2f50d41be452ac552d12d11def06afd4252f0a9e407`; `pendingNalis(0,vault)>0`; `totalShares>0`; `balanceOf>=4900e18`; pair reserves printed. Broadcast adds: `CONFIRM_BROADCAST=YES`, `PRIVATE_KEY`, broadcaster RPC chain id 56, sender BUSD ≥ capital, sender BNB > 0, live pending > 0 and code hash on broadcaster RPC.
- **Expected output:** preflight `chain_id=56 ... pending_nalis_wei=1382110202575200000000 vault_balance_wei=4900000000000000000000 totalShares_wei=4900000000000000000000`; dry-run `Script ran successfully.` / `DRY-RUN complete` (`evidence/dry_run.log`, trace `evidence/dry_run_trace.log`); fork test output gross `busd_profit_wei=181820618118821950`, net ≈$0.1543 (`evidence/fork_tests.log`).
- **Abort conditions:** wrong chain id; vault code hash mismatch; pending=0 (already harvested); shares/balance changed; sender BUSD/BNB insufficient; `CONFIRM_BROADCAST != YES`; broadcast RPC chain id wrong; any script revert or final swap below `MIN_BUSD_OUT_WEI` (reverts atomically in that tx; earlier buy/approve remain, sell NALIS back manually).
- **Simulation/fork evidence:** `evidence/fork_tests.log` (5 tests, pin 140741893), `evidence/dry_run.log`, `evidence/dry_run_trace.log`, `evidence/live_rpc_reads_pin.json`, `evidence/live_rpc_reads_latest.json`.
- **Private-mempool submission command:** `RPC_URL="<BSC RPC>" PRIVATE_RPC_URL="https://bsc.rpc.blxrbdn.com" CONFIRM_BROADCAST=YES PRIVATE_KEY="$PRIVATE_KEY" ./submit.sh --send` (alternative `PRIVATE_RPC_URL=https://privacy.bsc-rpc.com` or `https://bscrpc.pancakeswap.finance`). Never send `deposit` to public mempool.
- **Rollback/exit plan:** if buy swap lands but deposit reverts (e.g., opportunity harvested first or `notContract` sender issue), attacker holds ~36,222 NALIS; approve/sell back to BUSD via router (loss ≈ swap fees + impact ~$0.12–0.15 + gas). If deposit succeeds but `withdrawAll`/sell reverts, shares/NALIS remain in EOA; call `withdrawAll()` then sell NALIS via router. No protocol-side lock; no contract deployed. If first tx lands and second fails, no funds are lost beyond market/gas; re-run preflight before retrying.

## 10. Verdict and reasoning

**NO-GO — category `no_go`.** The vulnerability is real, live, and fork-proven at fresh BSC pin 140741893 (latest recheck 140744489): pending reward `1,382.1102025752 NALIS`, vault code unchanged, 6.2 BUSD round-trip yields **gross $0.18182**, gas $0.0275, **expected net now = $0.1543**; absolute live-liquidity cap net **≈$0.2135**. Minimum capital **$6.23 ≤ $500**; flashloan unnecessary and atomic contract flashloan impossible (`notContract`); one-shot/not loopable (`nalisPerBlock=0`); maturity 0 days.

- **Decisive blocker:** expected net **$0.154** (max **$0.214**) is far below the campaign's **$5** minimum-profit rule, and the opportunity is one-shot with no loop to compound it. The profit is also below economic cross-chain repatriation minimums from BSC to Ethereum (~$0.30/0.0002 WETH Across quote `AMOUNT_TOO_LOW`; 0.01 WETH route fee 0.107%).
- **What would flip NO-GO → GO (at least `executable_within_budget` if atomic/Eoa):** pending NALIS reward growing ~27x (≈38,400 NALIS at current $0.00017/NALIS, or NALIS price rising ~21–28x) so net >$5 after gas; governance re-enabling `nalisPerBlock>0` creating repeatable accrual (would need reassessment of loopability/decay); a larger hidden NALIS pending pool >~40k NALIS; or a cheaper/faster direct-NALIS edge with pre-held NALIS and fee rebates >$5 (still capped by pending reward). Currently none exist on-chain.
- **Residual caveats for parent:** (1) Dossier called this EXTRACTABLE with net $0.1558; our live net is $0.1543 (reserve drift + exact gas) and both are <$5 — verdict differs only on economic threshold, not bug existence. (2) `notContract` requires plain EOA; smart wallets/multisigs cannot run it. (3) Dossier's stated max $0.2352 is spot value before exit impact/gas; actual net ceiling ~$0.2135. (4) Cross-chain bridge quote live-checked via Across API; CEX fees not fetched (UNVERIFIED exact CEX fee). (5) No broadcast/sign performed; unsigned templates use placeholder attacker and pinned fork amounts; regenerate with script.

## 11. Evidence index

- `evidence/blocks.json` — raw block headers for dossier pin 140700000, fresh pin 140741893, latest recheck 140744489.
- `evidence/live_rpc_reads_pin.json`, `evidence/live_rpc_reads_latest.json` — raw `eth_call`/`eth_getCode` responses and decodes for vault, MasterChef, NALIS, ApeSwap pair, BNB/BUSD pair, chain id, gas price.
- `evidence/deployed_code.json` — runtime sizes/keccaks for AUTO/MC/NALIS/pair/second vault at dossier pin, fresh pin, latest.
- `evidence/fork_tests.log` — forge test at pin 140741893: 5 tests PASS (positive 6.2 BUSD gross `181820618118821950`; direct 42,600 NALIS profit `1239534623783232000000`; 3 negative controls; test gas 1,249,438).
- `evidence/dry_run.log`, `evidence/dry_run_trace.log` — guarded `./run.sh --dry-run` output and Forge `-vvvv` trace at pin.
- `evidence/negative_controls.json` — independent negative controls summary.
- `evidence/calculations.json` — full live numbers, gross/net/min-cap/max-cap/optimization/gas arithmetic.
- `evidence/sibling_scan.json` — live sibling checks and duplicate/overlap notes.
- `evidence/source_excerpts.txt`, `evidence/source_excerpts_masterchef.txt` — deployed-source excerpts (deposit/withdraw/_earn; MasterChef deposit/payOrLockupPendingNalis).
- `evidence/bridge_quotes_across.json`, `evidence/bridge_routes.json` — live Across suggested-fees quotes for ETH→BSC (0.005 ETH; 0.00001 too low) and BSC→ETH (0.01 WETH; 0.0002 too low), gas-token/fallback routes.
- `evidence/unverified.json` — `UNVERIFIED` items.
- **UNVERIFIED blockers:** (1) Exhaustive on-chain enumeration of every historical NALIS staker/user outside audited Koala families not repeated (blocker: full archive/indexer scan needed); mitigating `nalisPerBlock=0` + only target vault has value + second vault empty. (2) BUSD peg/USD not fetched from a market oracle; valued at $1 (blocker: stablecoin quote API not fetched). (3) CEX withdrawal fees/KYC not live-quoted (blocker: no CEX account/API; fallback route only). (4) Mainnet broadcast/private relay inclusion not performed (read-only rule).
