# EX-59 — Nsure (nETH share inflation) — Ethereum mainnet

**Verdict:** GO · **Category:** `maturity_gated`
**Confidence:** MEDIUM · **State checked at:** 2026-12-22T01:02:47Z / Ethereum block **26682521** (hash `0x0311223db99e3f39fbca270baea0a5dfe54f3456ee63a92b680b3c6cab75ebb2`)
**Dossier:** `extractables/conditional/EX-59-nsure-neth-share-inflation.md` · **Broadcast package:** `broadcast/`

## 0. TL;DR

- `CapitalConverter.calculateMintAmount()` still prices nETH at `deposit * totalSupply / oldBalance`. Because `convert()` is payable, `smartBalance()` includes `msg.value`; `initialBalance = smartBalance - deposit` equals the **prior** 2,440-wei balance. A **17-wei** deposit mints `692.032820924554048697 nETH` (16 wei mints only `651.325 nETH`), enough to fill the remaining **682.642290828713010419 nETH** of the 100,000 nETH `CapitalStake` capacity and capture `0.68264229%` of emissions.
- Live pinned state (block **26682521**, 2026-12-22T01:02:47Z) is unchanged from the dossier pin 26680382: converter `totalSupply=99,327.063709171286989581 nETH`, `smartBalance=2,440 wei`, `paused=false`; CapitalStake pool `amount=99,317.357709171286989581 nETH`, `capacityMax=100,000e18`, `userCapacityMax=10,000e18`, `nsurePerBlock=1.8e18`, `totalAllocPoint=1000`, `paused=false`, `canDeposit=true`. Ten external worker contracts already hold 99.3% of the pool; their ~188,659 NSURE pending is not accessible to us.
- Fork-proven on live state: 17 wei → 692.0328 nETH → stake 682.6423 nETH; after 1 year / 2,628,000 blocks `claim(0)` yields **32,291.710925361440244861 NSURE**. Selling into the live Uniswap V2 NSURE/WETH pair returns **0.008114080651647591 ETH = $12.0042** at Chainlink ETH/USD $1,479.4314. Measured setup+claim+sell gas `756,424` at pinned base fee 83.626 Mwei = **$0.09358**, so **1-year expected net = $11.9106**.
- Minimum capital: **17 wei + ~$0.045 setup gas** (all-in ~$0.094 including claim/sell), far below the $500 budget; no flashloan is needed (capital is dust). Immediate claim = 0 NSURE (gas-only loss); net turns positive after **2.85 days**, exceeds $5 after **154.9 days** (**2027-05-25T22:03:14Z**), and 1-year maturity is **2027-12-22T01:02:47Z**. Cumulative max to NSURE max-supply cap: **176,356.28 NSURE / $64.92 net** over ~5.46 years (by 2032-06-06).
- **GO `maturity_gated`** (confidence MEDIUM due 1-year horizon/owner/price dependence): live share-inflation bug, real positive net above $5 at a dated maturity, no privileged role/victim, no bridge needed. Dossier's qualitative and quantitative claims are re-derived and correct; only adjustment is net-after-gas ($11.91 vs dossier's ~$12.07 gross at a slightly different price) and explicit recognition that accrual/liquidity takes time.

## 1. Dossier re-derivation against live state

- **Chain / pin:** Ethereum mainnet, chain id 1. Live pin **26682521** (`0x0311223d...75ebb2`, timestamp `1797901367` = **2026-12-22T01:02:47Z**, baseFeePerGas `0x4fc08f9` = **83,626,233 wei = 0.083626233 gwei**, gasLimit 59,941,408). Dossier pin 26680382; delta **2,139 blocks** (~7.1 h). Fork tests and raw calls pinned at 26682521; latest head during collection 26,682,665 (`evidence/raw_rpc_reads.json`).
- **Addresses / code (live, matches dossier):**

| Role | Address | Runtime size / keccak256 (pin 26682521) | Dossier match |
|---|---|---:|---|
| CapitalConverter (nETH) | `0xa6b658Ce4b1CDb4E7d8f97dFFB549B8688CAFb84` | 8,374 / `0x5058798da3116059c7b3cad4fc48d99d2e0856b0e40738c56335ed5e987dbdbc` | exact |
| CapitalStake | `0xB98eD9800fCD2982d26Cf0E4a6B53C96bbeff6A6` | 11,780 / `0x9863b432950b62cf9e53a526b4ebd4780f3b5b990219ee2fc961ed99a5a8671e` | exact |
| NSURE token | `0x20945cA1df56D237fD40036d47E866C7DcCD2114` | 8,376 / `0xf40d8cea5ff6c726055f811df99d5cba08ac54c0322006de3d38cab3c7379e64` | exact |
| Uniswap V2 NSURE/WETH pair | `0xed196f5f01e8c99eF4c6d77B83CCaF629032A8f2` | 11,293 / `0x5b83bdbcc56b2e630f2807bbadd2b0c21619108066b92a58de081261089e9ce5` | DEX exit (live) |
| Uniswap V2 Router02 | `0x7a250d5630B4cF539739dF2C5dAcb4c659F2488D` | 21,943 / `0xa324bc7db3d091b6f1a2d526e48a9c7039e03b3cc35f7d44b15ac7a1544c11d2` | exit route |

- **Exact bug path in deployed code (verified source in dossier wave artifacts + bytecode unchanged):**
  - `CapitalConverter.calculateMintAmount(_depositAmount)`:
    `if (totalSupply() != 0) { initialBalance = smartBalance().sub(_depositAmount); return _depositAmount * totalSupply() / initialBalance; }`
    In `convert()` (payable), `smartBalance()` reads `address(this).balance` **after** `msg.value` is credited, so `initialBalance = (oldBalance + deposit) - deposit = oldBalance = 2,440 wei`. `convert()` checks only `_amount > 0`, `_amount <= maxConvert (10,000e18)`, `_amount == msg.value`; no minimum share price, no solvency/backing check, no pause when unbacked.
  - `CapitalStake.deposit(0, amount)` is permissionless when unpaused/canDeposit; checks `user.amount + amount <= userCapacityMax(0)=10,000e18` and `pool.amount + amount <= capacityMax(0)=100,000e18`; `updatePool` mints `nsurePerBlock * deltaBlocks * allocPoint / totalAllocPoint` = 1.8 NSURE/block to the pool and credits `accNsurePerShare` pro-rata to nETH balance/supply.
  - At live state `remaining = 100,000e18 - 99,317.357709171286989581e18 = 682.642290828713010419e18`. Minimal deposit `ceil(remaining * 2,440 / 99,327.063709171286989581e18) = 17 wei`; `floor(17 * 99,327.063709...e18 / 2,440) = 692.032820924554048697e18 >= remaining`; 16 wei gives `651.325007928992045833e18 < remaining`.
  - After deposit, attacker `user.amount = 682.642290828713010419e18`, pool `amount = 100,000e18`, attacker share `0.00682642290828713` (0.68264229%). Future reward = `1.8 NSURE/block * 0.00682642290828713`; 1 year (2,628,000 blocks) = **32,291.71092536144 NSURE** (exact contract floor result from fork: `32291710925361440244861` raw).
- **Live state reads (raw `evidence/raw_rpc_reads.json` at block 26682521):**
  - Converter: `totalSupply=99,327.063709171286989581 nETH` (`99327063709171286989581`), `smartBalance=2,440 wei`, `paused=false`, `maxConvert=10,000e18`, owner Safe `0x1995...`, operator Safe.
  - CapitalStake: `poolInfo(0)` = amount `99,317.357709171286989581 nETH`, lpToken converter, allocPoint 1000, lastRewardBlock `26,615,884`, accNsurePerShare `225,845,374,708,985,380`, pending `10.13e18`; capacityMax `100,000e18`, userCapacityMax `10,000e18`, nsurePerBlock `1.8e18`, totalAllocPoint 1000, poolLength 1, paused false, canDeposit true, owner EOA `0x7023a32108539A024Ca17aFaB0F5B90f8770bcCd`, signer `0x04aE9200C02d598EDF2801C3E3850431d57CD707`.
  - Balances: CapitalStake holds `99,317.357709171286989581 nETH` and `16,765,500.667856574434 NSURE`; NSURE totalSupply `74,045,691.83` / maxSupply `100,000,000`; converter held ETH 2,440 wei.
  - Uniswap V2 pair: token0 NSURE `20,533,069.456389636375159512`, token1 WETH `5.183073899312929793` (WETH side ≈ $7,664.7), reserves timestamp 1797822995.
  - Chainlink ETH/USD `0x5f4eC3Df...` at pin: answer `147,943,141,913` (`$1,479.43141913`), updatedAt `1797901264`.
- **Path still reachable:** yes — converter and CapitalStake unpaused, `canDeposit=true`, codehashes unchanged, capacity not full, no upgrade/pause/guard added. Fork `test_pinned_state`, `test_live_exploit_1yr_claim_and_sale`, `test_negative_controls_16wei_and_admin`, `test_negative_control_roundtrip_no_profit` all PASS at block 26682521 (`evidence/fork_test.log`).
- **Difference table (dossier vs live):**

| Claim | Dossier (pin 26680382) | Live (pin 26682521) | Difference |
|---|---:|---:|---|
| Converter totalSupply / smartBalance | 99,327.063709171286989581 nETH / 2,440 wei | same | unchanged (2,139 blocks later) |
| CapitalStake pool amount / remaining | 99,317.357709171286989581 / 682.642290828713010419 nETH | same | unchanged |
| Capacity / user cap / nsurePerBlock | 100,000 / 10,000 nETH / 1.8 NSURE | same | unchanged |
| Min deposit for remaining | 17 wei | 17 wei (16 wei mints 651.325 < remaining) | confirmed |
| 1-yr NSURE from warp | 32,291.71092536144 | 32,291.710925361440244861 | exact |
| NSURE price reference | $0.00037369984 | DefiLlama $0.00037340895; V2 spot $0.0003732 (ETH $1,479.43) | −0.08% / on-chain consistent |
| 1-yr USD gross | $12.07 (dossier, price×NSURE) | 0.008114080651647591 ETH = **$12.0042** | −$0.066 due price/on-chain sale |
| Gas cost | omitted from net (~"17 wei cost") | **$0.09358** measured (756,424 gas at 83.626 Mwei) | net **$11.9106** |
| Worker NSURE pending | 184,810.627 at old pin | 188,659.327 (10 workers; NSURE balance 0; already claimed/forwarded) | +3,848.7 accrued; external |
| Polygon posture | 1:1 nETH/nUSDC; NsureMint 3,374.985; rewards fail silently | live Polygon block 99465068: nETH 21,985.1201 == MATIC 21,985.1201; nUSDC 978.667466 == USDC 978.667466; NsureMint 3,374.9858; CS NSURE 59,293.8164; fresh pending 0 | unchanged; no path |

## 2. Cross-chain funding and repatriation (ETH treasury)

Treasury chain = target chain = **Ethereum mainnet (chain id 1)**; **no bridge required** in either direction.

- **ETH → target chain:** none required; native ETH is treasury capital and gas token. Fallback if treasury is off-Ethereum: bridge to Ethereum (canonical/CEX/Across) — not needed/priced.
- **Gas-token acquisition:** native ETH; pinned base fee `83,626,233 wei` (0.083626 gwei). Measured conservative gas (includes 21k intrinsic/tx): setup `convert 97,028 + approve 49,209 + deposit 157,646 + 63,000 = 366,883`; 1-yr `claim 147,080`; `approve NSURE + swap` `242,461`; total **756,424 gas** = `63,256,889,670,792 wei` = **$0.09358** at Chainlink ETH $1,479.4314.
- **Profit asset exit (NSURE → WETH/ETH):**
  - Only DEX liquidity found: **Uniswap V2 NSURE/WETH pair** `0xed196f5f01e8c99eF4c6d77B83CCaF629032A8f2` (20,533,069.456 NSURE / 5.183074 WETH; Sushi V2 and Uniswap V3 fee tiers 500/3000/10000 return zero pool).
  - Route: approve Uniswap V2 Router02 `0x7a250d5630B4cF539739dF2C5dAcb4c659F2488D` → `swapExactTokensForETH(amount, minOut, [NSURE,WETH], receiver, deadline)`; router unwraps WETH to native ETH. 0.3% LP fee + constant-product impact included; fork test output for 32,291.71092536144 NSURE = **0.008114080651647591 ETH** = **$12.0042** at pinned ETH/Chainlink. Max cumulative 176,356.28 NSURE → **0.044006468886437260 ETH** = **$65.1046** gross.
  - Time: instant next block; minimum: none (pool live); fallback: no other on-chain NSURE pools found; CEX/OTC unverified; script default slippage 1% (`SLIPPAGE_BPS=100`).
- **Net repatriated value:** 1-year **$12.0042 − $0.0936 gas = $11.9106**; max cumulative **$65.1046 − $0.1846 gas = $64.9200**. Details `evidence/funding_exit_routes.md`.

## 3. Private mempool / front-running

- **EVM private route:** Ethereum mainnet; default `BROADCAST_RPC_URL=REDACTED` (**Flashbots Protect**). Alternative **MEV Blocker** `https://rpc.mevblocker.io`. For atomic setup, submit the three setup calls via `eth_sendBundle` to `https://relay.flashbots.net` (or Flashbots Protect bundle); exact commands are in `broadcast/README.md`.
- **Copycat analysis:** The attack is a one-shot residual-capacity fill. Any searcher seeing `convert(17)` + `deposit(0, 682.642...e18)` in a public mempool can copy it with a higher tip and fill the last 682.642 nETH first, taking the 0.68264229% NSURE stream. Private submission / atomic bundle prevents pending-tx visibility. After deposit, `claim(0)` pays only `msg.sender` (`userInfo[0][msg.sender]`), so copycat cannot steal accrued rewards; no victim/privileged signature exists. Tip default 0 on Flashbots Protect; private flow makes copycat risk low if followed.
- **Non-EVM:** n/a (Ethereum is EVM).

## 4. Flashloan feasibility

| Hypothesis | Provider / asset / math | Verdict |
|---|---|---|
| Atomic flashloan of required capital | Required principal is **17 wei** (not 682 nETH); Aave V3/Balancer V2/Uniswap V3/Morpho/Euler can lend ETH, but gas to borrow/repay exceeds 17 wei by orders of magnitude; no flashloan needed | **Unnecessary (capital dust)** |
| Acquisition-only flashloan | Buying NSURE is not required to set up; profit is newly minted NSURE after block accrual | N/A / unnecessary |
| LP / receipt / PT token flashloan | nETH is not listed on Aave/Balancer/Morpho/Euler; no lending/borrow market; CapitalStake itself holds nETH but only its own users can withdraw after signer `unstake` | **Not possible** |
| Flashloan + collateralized loop | No nETH lending market / collateral factor; capital already dust | **Not possible / not applicable** |
| Non-atomic substitute | Own 17 wei setup; wait blocks for NSURE accrual; claim/sell separately (non-atomic because `claim` reward accrual needs elapsed blocks) | **Feasible non-atomic; flashloan unnecessary** |

`flashloan_feasible=false`, `flashloan_provider=""`, `flashloan_fee_usd=0`. Fork proof at 26682521 used 17 wei own capital, not a flashloan.

## 5. Minimum capital and loopability

- **All-in minimum capital:** principal **17 wei** (≈ $0) + setup gas **$0.0454** + later claim gas **$0.0182** + approve/sell gas **$0.0300** = **$0.0936** all-in ($0.045 setup upfront). Fits the **$500** budget with **no shortfall** (99.98% unused).
- **Loopability:** **not repeatable in capital terms (`loopable=false`, `loops=1` one-shot fill)**. Binding constraint is the **100,000 nETH pool capacity**: one 17-wei fill consumes the last 682.642290828713010419 nETH and makes every further `deposit` revert (`exceed the total limit`); **99.317% of capacity is already held by 10 external workers** whose positions cannot be taken/withdrawn unprivileged. Claims are periodic harvests of the same position, not new capital loops.
- **Profit per loop / cumulative / decay / stop:**
  - Loop 1 (setup): cost $0.0454, immediate pending 0; after 2.85 days net >0; after 154.9 days accumulated gross > gas+$5 (**2027-05-25T22:03:14Z**); at 1 year gross $12.0042, net **$11.9106**.
  - Cumulative max until max supply: 176,356.28 NSURE = **$64.9200 net** over ~5.46 years (~1993 days; maxSupply cap freeze if no claim for >14.42M blocks).
  - Decay: none while NSURE emission stays 1.8/block and NSURE price ≥ pinned; if owner sets reward 0/pauses or NSURE price collapses below gas, stop. Stop condition: `pendingNsure * NSURE price <= claim+swap gas` or pool/owner changed.

## 6. Maximum profit and siblings

- **Optimized size:** cannot exceed remaining 682.642290828713010419 nETH capacity; deposit size 17 wei is minimal. Minting extra nETH with larger deposit is useless because `exit()` pays `shares * smartBalance / totalSupply` and smartBalance is only 2,440 wei (fork: 1,000 wei roundtrip loses 1 wei; 17 wei setup can exit only ~17-18 wei dust). No way to reduce pool.amount or claim workers' 99.317% position.
- **Live-liquidity-capped max:**
  - 1-year: 32,291.71092536144 NSURE → **0.008114080651647591 ETH** = **$12.0042 gross / $11.9106 net** after $0.0936 gas.
  - Full remaining max-supply cap: 176,356.27764242067 NSURE → **0.044006468886437260 ETH** = **$65.1046 gross / $64.9200 net** (conservative 6 claims gas $0.1846). Uniswap V2 pair depth (~$7,665 WETH side) caps multi-million NSURE exits, not the 176k max; price impact already included in constant-product output.
  - Arithmetic: share = `682,642,290,828,713,010,419 / 100,000e18 = 0.00682642290828713`; 1 yr reward = `2,628,000 * 1.8 * share = 32,291.71092536144` NSURE; sale output from V2 reserves `rN=20,533,069.456389636375159512`, `rW=5.183073899312929793` with 0.3% fee = `0.008114080651647591 ETH`; × $1,479.43141913 = $12.0042.
- **Sibling / duplicate table:**

| Target | Chain | Address | TVL / live balance | Estimated extractable | Status | Evidence |
|---|---|---|---|---:|---|---|
| Nsure Ethereum converter + CapitalStake (primary) | Ethereum | `0xa6b658...AFb84` / `0xB98eD9...f6A6` | converter ETH 2,440 wei + 99,327 nETH supply; pool 99,317 nETH; 16.77M NSURE in CS | **$11.91 (1 yr) / $64.92 max** | live, unpaused; residual capacity 682.642 nETH; fork PASS | fork_test.log, raw_rpc_reads.json |
| 10 attacker worker contracts | Ethereum | `0xe83db6...`, `0xa452a3...`, `0xa4c487...`, `0xa09ecc...`, `0xf6b986...`, `0xb00868...`, `0xed1677...`, `0x711a8e...`, `0xd6183f...`, `0xa4174b...` | 99,317.3577 nETH staked (99.317% pool); NSURE balances 0; pending sum **188,659.327 NSURE** (~$70.5) | $0 to unprivileged attacker | external positions; claim only by msg.sender; worker source/ownership not reversed | raw_rpc_reads.json |
| Polygon nETH converter / CapitalStake | Polygon | `0x05F958...ffC1` / `0x3c438C...1Fb76` | 21,985.1201 nETH == 21,985.1201 MATIC (1:1); pool 21,934.12 nETH; NsureMint only 3,374.985 NSURE vs 962,181 reward | $0 | `mint` returns false silently; acc frozen; no fresh rewards; bank 1:1 | polygon_checks.json |
| Polygon nUSDC converter / pool1 | Polygon | `0x96FE3b...6242` / `0x3c438C...` | 978.667466 nUSDC == 978.667466 USDC; pool 978.462882 nUSDC | $0 | 1:1 backed; mint insufficient; fresh pending 0 | polygon_checks.json |
| Ethereum Underwriting / Treasury / Surplus / ClaimPurchaseMint / MerkleDistributor | Ethereum | `0x1a66...`, `0xfd0D...`, `0x80E7...`, `0x200d...`, `0x6627...` | WETH/NSURE balances (dossier) | $0 | admin/signer/merkle gated; no unprivileged drain | dossier + raw_rpc_reads |
| Duplicate / overlap check | — | EX-01..EX-83 | — | — | only EX-59 references Nsure/CapitalConverter/CapitalStake; EX-68 match is unrelated substring; no duplicate | `grep extractables pocs` |

**Cap on total:** remaining nETH pool capacity (682.642/100,000 = 0.68264229%) and NSURE max supply (25.95M remaining after 119,946.6 setup mint); exit DEX WETH depth ~$7,665.

## 7. Timing, locks and maturity

- **Gate:** none external; `convert` and `deposit` are permissionless now. Reward accrual is block-based (`nsurePerBlock=1.8e18`, 12 s block target); claim can be called at any block after deposit. No owner/keeper/victim needed.
- **Next events:** setup immediate at T0; pending accrues linearly 0.012287561 NSURE/block (`~88.47 NSURE/day`).
  - Net positive after **2.85 days** (T0 + ~2.85d, 2026-12-24T21:20Z).
  - Net > $5 after **154.9 days** → **2027-05-25T22:03:14Z**.
  - 1-year maturity target **2027-12-22T01:02:47Z** (32,291.71 NSURE, net $11.91).
  - Remaining max-supply cap reached after ~14,352,423 blocks (~5.46 yr) → **2032-06-06T10:27:24Z** (max $64.92); needs periodic claims to avoid mint >remaining supply returning false.
- **Locks >24h:** No principal lock (17 wei), but **rewards are time-vested**; to realize >$5 net you must wait ~155 days and 1-year horizon for the headline $11.91. Cannot shorten/bypass: no warp on mainnet; no secondary market for reward claim; no borrow/transfer of reward debt; CapitalStake `unstake` requires signer EIP-712 signature and 14-day `pendingDuration` for principal (irrelevant to 17 wei; claim needs no unstake). Smaller claims can be done daily after gas breakeven.
- **Dated calendar:** T0 2026-12-22T01:02Z setup (17 wei convert/approve/deposit) → T0+2.85d net >0 → T0+154.9d >$5 → 2027-12-22 claim/sell (or earlier partial) → same-day NSURE→WETH→ETH via Uniswap V2 → Ethereum treasury; no bridge. Max horizon 2032-06-06 if waiting emission cap and claiming periodically.

## 8. Risk assessment

| Risk | Likelihood | Impact | Mitigation | Residual |
|---|---|---|---|---|
| Smart contract: converter/CS pause, upgrade, or code change | L | M | run.sh checks codehashes, paused=false, canDeposit=true, capacity; abort on mismatch | Owner EOA/Safe could pause/change; code verified immutable (EOAs/Safe can call setters) |
| Smart contract: capacity filled by copycat/front-run | M if public mempool | H to this path | Private Flashbots Protect/MEV Blocker/atomic bundle; preflight remaining>0 | Searcher could still see/RTB; if filled, deposit reverts; lose setup gas ~$0.045 |
| Smart contract: NSURE max supply / mint returns false | L within 1 yr | M | 1-yr 4.73M NSURE << 25.95M remaining; periodic claims; stop if lastRewardBlock stale >14.4M blocks | Long-horizon max path needs periodic updates |
| Market: NSURE price collapse / thin V2 pool | M over 1 yr | H | Live V2 pair $7.7k WETH side; sell only 0.157% of reserve at 1yr; 1% slippage cap; monitor price before claim/sell | NSURE could become worthless/delisted; 1-yr net could be <$5 |
| Market: ETH/gas price spike | L | L | Gas $0.094 at 0.0836 gwei; 10× gas still ~$0.94 << $12 | negligible |
| Execution: RPC/nonce/key/buy tx fail | L | L | Dry-run + preflight + private RPC; key only env; no keys in files | setup gas ~$0.045 if fail |
| MEV/front-running: copycat fills residual capacity | M | H | Private mempool route specified; atomic bundle option; do not use public RPC (run.sh blocks non-private) | Private relay/sequencer ordering risk; tip competition |
| Bridge: none needed | L | L | Ethereum native; no bridge; fallback none needed | none |
| Regulatory/legal | L | L | Permissionless on-chain yield claim on public DeFi; no KYC/allowlist; 17 wei dust | token/securities/legal status unverified |
| Counterparty: owner EOA `0x7023...` can updateBlockReward/switchDeposit/pause | M over 1 yr | H | Check paused/reward/capacity before setup and at claim; claim early if reward changes; small 1-yr horizon | Owner may zero rewards; lose gas only |

**Worst-case loss including gas:** setup gas **$0.0454** + 17 wei; if owner pauses/zeroes rewards after setup, 1-year claim fails/no rewards → lose **≤$0.045**; if claim succeeds but NSURE unsellable → hold NSURE, lose ~$0.063 gas total; if sell reverts → ~$0.03 gas; worst-case all-in **~$0.10** (plus optional 0 priority fee). No large principal at risk.

## 9. Execution package

- Files: `broadcast/README.md`, `broadcast/run.sh`, `broadcast/submit.sh`, `broadcast/foundry.toml`, `broadcast/script/EX59Nsure.s.sol`, `broadcast/tx.json`, `broadcast/calldata.txt`. Evidence: `evidence/pinned_block_26682521.json`, `raw_rpc_reads.json`, `polygon_checks.json`, `code_hashes.json`, `fork_test_source.sol`, `fork_test.log`, `calculations.json`, `price_sources.json`, `negative_controls.json`, `funding_exit_routes.md`, `UNVERIFIED.md`.
- Exact commands/env names are in `broadcast/README.md`; copy-pasteable flow:
  `export RPC_URL="<full-ethereum-read-rpc>"`; `export ATTACKER_ADDRESS="<your-address>"`; `./run.sh --dry-run --stage setup`; then broadcast with `PRIVATE_KEY`, `CONFIRM_BROADCAST=YES_I_UNDERSTAND`, optional `BROADCAST_RPC_URL=REDACTED`; later `--stage claim` and `--stage sell`.
- Preflight checks/abort conditions: chain id 1; codehash matches; paused false/canDeposit true; smartBalance>0; capacity remaining>0; computed 17-wei deposit mints ≥remaining; claim pending>0; sell balance>0; broadcast private RPC + confirmation gate.
- Expected output: `min_deposit_wei=17`, `expected_minted_neth=692032820924554048697`, `share_ppm=6826`; fork log shows 1-yr claim `32291710925361440244861` NSURE and swap `8114080651647591` wei ETH. Simulation evidence: `evidence/fork_test.log` / `fork_test_source.sol`; dry-run tested against publicnode at block ~26,682,693.
- Private-mempool submission: `RPC_URL=... BROADCAST_RPC_URL=REDACTED CONFIRM_BROADCAST=YES_I_UNDERSTAND ./run.sh --broadcast --stage setup`; alternate `BROADCAST_RPC_URL=https://rpc.mevblocker.io`; raw `cast send` commands in README.
- Rollback/exit: if convert lands but approve/deposit fails, retry while capacity remains; exit nETH after next block returns ~17 wei dust only (no material loss); if capacity filled, setup reverts; claimed NSURE can be sold via router or held; revoke approvals if desired.

## 10. Verdict and reasoning

- **GO · `maturity_gated`**, confidence MEDIUM. Decisive numbers: live block 26682521, converter `totalSupply=99,327.063709171286989581 nETH`, `smartBalance=2,440 wei`, remaining capacity `682.642290828713010419 nETH`; 17-wei deposit mints `692.032820924554048697 nETH` (16 wei fails); attacker share `0.68264229%`; 1-year claim `32,291.71092536144 NSURE`; live sale `0.008114080651647591 ETH = $12.0042`; gas `$0.09358`; **1-year net $11.9106**; **max net $64.9200** by 2032-06-06; min capital **$0.094** (17 wei + gas); not loopable (`loops=1` one-shot capacity fill); maturity **365 days / 2027-12-22T01:02:47Z** ($5 threshold 2027-05-25; net positive 2026-12-24). Bone fide live path, fork-proven, positive net > $5 at dated maturity, no privileged role/victim, no bridge drag.
- **What would flip to NO-GO:** residual capacity fills before setup (copycat/another actor); converter or CapitalStake paused / `canDeposit=false` / codehash changes; owner sets `nsurePerBlock=0` or pauses before sufficient accrual; NSURE price or V2 pool collapses so 1-year gross ≤ gas (or <$5 at chosen horizon); if user requires immediate cash, immediate claim yields 0 NSURE (gas-only loss). These are explicitly checked in preflight/pre-claim.
- **Residual caveats for parent:** 1-year horizon and MEDIUM confidence due owner EOA/Safe parameters and NSURE price/pool; dossier's $12.07 excludes gas and uses slightly different price; live on-chain sale is $12.004 gross/$11.91 net; Polygon path dead (silent mint shortfall); worker pending ~188,659 NSURE belongs to external contracts, not extractable. No broadcast/sign/transfer done; no keys stored.

## 11. Evidence index

| File | Contents / block |
|---|---|
| `evidence/pinned_block_26682521.json` | Raw Ethereum block header at pin 26682521 (hash, timestamp 1797901367, baseFee 83,626,233 wei, gasLimit) |
| `evidence/raw_rpc_reads.json` | RPC endpoint (public archive name only), chain id 1, pin, liveness blocks (latest 26,682,665), gas price, code hashes, raw eth_call results for converter/CS/NSURE/pair/Chainlink/workers |
| `evidence/polygon_checks.json` | Polygon block 99465068 raw state: nETH/nUSDC 1:1 backing, CapitalStake pools, NsureMint 3,374.985 NSURE, fresh pending 0, code hashes |
| `evidence/code_hashes.json` | Converter/CapitalStake/NSURE/pair/WETH/router runtime sizes/hashes and dossier match flags |
| `evidence/fork_test.log` / `evidence/fork_test_source.sol` | Live fork at 26682521: 4/4 PASS (setup 17 wei+1yr claim+sell; 16-wei/capacity/admin negative controls; roundtrip no ETH profit) |
| `evidence/calculations.json` | Exact share, emissions, sale output, gas, net, dates, max-supply cumulative |
| `evidence/price_sources.json` | DefiLlama snapshot (NSURE $0.00037340895, WETH $1,478.7689, USDG $1.000098), Chainlink ETH/USD decoded at pin, Uniswap V2 reserves/spot |
| `evidence/negative_controls.json` | Structured negative-control results from fork |
| `evidence/funding_exit_routes.md` | ETH treasury / gas token / NSURE→WETH exit with fees, times, minimums, fallbacks, net |
| `evidence/UNVERIFIED.md` | Future NSURE price/pool, owner intent, 12s block time assumption, emission-cap multi-claim, worker source, Polygon tx-level simulation, CEX exit, no broadcast |

**UNVERIFIED blockers:** future NSURE price/exit liquidity over 1–5.5 years; owner EOA/Safe future reward/pause changes; exact 12s/block timing; multi-claim max-supply path analytic (not full 5.46-year warp); worker contract source/ownership; Polygon tx-level updatePool simulation; CEX/OTC NSURE exit. None blocks the 1-year path at current state; all are monitored/mitigated as above.
