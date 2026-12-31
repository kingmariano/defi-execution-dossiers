# EX-293 — Sudo Inu — Ethereum mainnet

**Verdict:** NO-GO · **Category:** no_go
**Confidence:** HIGH · **State checked at:** 2026-12-30T01:28:35Z / Ethereum block 26739841
**Dossier:** `extractables/executable_now/EX-293-sudo-inu-scaled-reward-fake-pair.md` · **Broadcast package:** `broadcast/`

## 0. TL;DR

Both bugs are still live at a fresh Ethereum pin (block 26739841): `SudoInuLP_sell.onOwnershipTransfer`
still accepts an arbitrary fake LSSVMPair and mints unbacked LP against temporary ETH, and
`SnackShack` pool 4 (SCALED) still pays a fresh depositor ~9× the historical `accSnacksPerShare`
because `rewardDebt` uses the 1x multiplier while immediate `harvest` uses ~10x. At fresh block a
1.70 ETH attack harvests **15,066,811,183.704 SNACK** and swaps it to **0.0002070608 WETH**
(0.0002077403 WETH with 1.706 ETH), and we proved a **zero-fee Balancer V2 flashloan** of
1.70 WETH (Vault balance 1,215.50 WETH, fee 0) makes the attack capital-free on a fork.

Nevertheless this is **NO-GO**. Gross is only **$0.3188**, gas is **$0.1934** at the pinned base
fee (49.280824 gwei gas price used; 2,548,719 total tx gas incl. deployment), net **$0.1254**
(max **$0.1265** with 1.706 ETH). The absolute lifetime exit liquidity of both accessible SNACK
pools is **0.00307172 WETH = $4.729** at ETH $1,539.58 — below $5 even with infinite SNACK and
zero gas; the Uniswap V3 pool has zero active liquidity and returns 0 WETH in a fork swap. Emissions
(189.1M SNACK/day) are worth <$0.005/day and daily gas exceeds revenue. Dossier's claim that a
0.05% flashloan fee makes the attack capital-gated is wrong (Balancer V2 fee is 0), but the
<$5 blocker is decisive.

## 1. Dossier re-derivation against live state

- **Chain/addresses (Ethereum mainnet, chain id 1):** SnackShack `0x32E9BB1E0E03fdaC8131De202Be2f55AceDB349f`
  (15,066 B, codehash `0x7dd1e0ba23e403c39e69ac568628e7e27077549044a3bb6ac0147334bcc2b939`,
  unchanged), SudoInuLP sell `0x8B6c5715a7C97E7ADf6a605351dDbd299F4EADA9` (11,243 B, codehash
  `0xe44d61ddd4e6326231ca2196e625b1c9aa5d3af5b011a404d18b56dde2d1a5ae`, unchanged), sell
  controller `0x9734059E17dFBa0bF071D26d063960c977E21565` (6,939 B, codehash `0xf30dd3bc...e7f25`,
  unchanged), SNACK `0x93b743Fb12a2677adB13093f8eA8464A436DA008` (3,302 B, codehash
  `0x12192327ac48f4dd593962cb6a9fd3c3271cc0890c3ccaa92c381e078df16686`); SudoInu NFT
  `0xA78c124B4F7368adDE6a74D32eD9C369fe016F20`; fake pairs `0x13419...`/`0x5eCFe...` still 0 ETH.
- **Code/source:** GitHub `sudo-inu/contracts` commit `77a8330dc9a652f2bfce0b0c311383fc41206dc0`
  sources retrieved and saved (`evidence/SnackShack_source.sol`, `evidence/SudoInuLP_source.sol`);
  runtime codehashes at the fresh pin are byte-identical to the dossier pin where the dossier
  documented recompile equivalence (31-byte metadata hash only). Key lines: `SudoInuLP._deposit`
  uses `address(pair).balance` and trusts view returns; `SnackShack.deposit` computes `rewardDebt`
  with `_userMultiplier` before setting `depositTimestamp` (returns `MIN_REWARD_MULTIPLIER=1e12`),
  then `harvest` uses `MIN + (1-decay)^elapsed * 9e12` at elapsed=1 → fork-measured multiplier
  `9,999,915,528,520` (~10x); `updatePool` mints 10× snacksReward to MC for SCALED pools.
- **Live state at fresh pin 26739841 (timestamp 1798594115 = 2026-12-30T01:28:35Z):**
  - `SNACK.balanceOf(MC) = 22,232,611.085952735446045133 SNACK` (unchanged from dossier pin;
    nobody has called `massUpdatePools` yet).
  - Pool 4: `totalSupply=25,401,769,715,423,875,445` wei LP, `acc=974,521,043,019,362,042,077`,
    `lastRewardTimestamp=1,791,696,311`, `allocPoint=100`, `farmType=SCALED`; pool 3 SCALED alloc
    250; pools 0/1/2/5 STANDARD alloc 1000/150/150/1000; `totalAllocPoint=2650`;
    `snacksPerSecond=1e21`; `lpSell.totalSupply=5,080,353,943,084,775,089` all controller-held;
    `MC.snacksPerSecond=1e21`; all code/state unchanged except time.
  - Exit reserves: SNACK/WETH pair `0xe9e3...` = `191,235,891,195,806,196,705,204,764,865` SNACK /
    `2,798,348,314,598,049` wei WETH; XMON/SNACK pair `0x6cca...` = `6,158,777,124,956,373` wei
    XMON / `17,070,753,162,253,262,223,791,767` SNACK; XMON/WETH pair `0x4bac...` =
    `112,883,698,736,801,090,874` wei XMON / `5,025,971,055,829,144,888` wei WETH.
  - Chainlink ETH/USD at pin: `153,958,118,540 / 1e8 = $1,539.5811854` (round 1798592221).
    CoinGecko/DefiLlama: $1,548 / $1,547.3.
  - Balancer V2 Vault WETH balance `1,215.500077569 WETH`, `getFlashLoanFeePercentage()=0`;
    Aave V3 L1 `FLASHLOAN_PREMIUM_TOTAL=5` (5 bps). Uniswap V3 SNACK/WETH 1% pool
    `0xFedd...` has `liquidity()=0`, holds 267,257.107 SNACK + 0.001094929 WETH; fork swap of
    1,000,000 SNACK returns **0 WETH** (inaccessible liquidity).
- **Fresh fork results (Ethereum fork at block 26739841, `evidence/fork_fresh_pin.log`):**
  - `test_fresh_1_6`: 1.6 ETH → `snackOut 14180528172898224585744241386` (14,180,528,172.898
    SNACK), `wethOut 195686717920844` (0.000195687 WETH), `MC snack after 940583985357539470456520715`.
  - `test_fresh_1_70`: `snackOut 15066811183704363622353256473` (15,066,811,183.704 SNACK),
    `wethOut 207060824531375` (0.000207061 WETH), MC left 54,300,974.551 SNACK.
  - `test_fresh_1_71`: `TRANSFER_FAILED` (pending exceeds MC SNACK balance).
  - `test_v3_probe`: V3 liquidity 0 before/after; 1,000,000 SNACK swap → 0 WETH.
  - `test_flash_1_70` (Balancer V2 0-fee WETH flashloan): PASS; deployGas 1,509,558;
    attackGas 995,561; profit WETH 207,060,824,531,375; MC left 54,300,974.5514 SNACK.
  - `test_flash_1_706`: PASS; profit WETH 0.000207740 WETH; MC left 1,123,993.903 SNACK.
- **Dossier reconciliation table:**

| Claim | Dossier (block 26726676) | Live (block 26739841, 44.2 h later) | Difference / correction |
|---|---|---|---|
| MC SNACK before | 22,232,611.08595 | 22,232,611.08595 | unchanged; no one executed yet |
| MC SNACK after massUpdate | 14,772,823,252.595 | 15,121,112,158.256 | +2.35% elapsed time → slightly more accrued SNACK |
| 1.6 ETH harvest | 14,177,124,043.278 SNACK / 0.000196326 WETH | 14,180,528,172.898 SNACK / 0.000195687 WETH | fresh accrual; exact 997 fee vs PoC's 990 cushion; net still ~$0.10–$0.13 |
| Max claimable | ~14.177B (1.6 ETH) | 15.0668B at 1.70 ETH; 15.120B at 1.706 ETH | increased due to elapsed emissions; 1.71 ETH reverts |
| ETH price | $1,557.11 | Chainlink $1,539.58 (CoinGecko $1,548) | market movement |
| Gas price / threshold | 0.0608 gwei, break-even 0.083–0.089 gwei | baseFee 49.280824M wei (0.04928 gwei); live eth_gasPrice at read = 0x2e96b05 = 48,851,717 wei (0.04892 gwei); used max(baseFee, gasPrice) = 49,280,824 wei (0.04928 gwei) | gas component lower but profit still <$5 even at zero gas |
| Flashloan | "0.05% fee (0.0008 ETH) exceeds profit, capital-gated" | Balancer V2 0-fee flashloan of 1.70 WETH, Vault balance 1,215.50 WETH, fork PASS | **Dossier error:** checked only Aave-style 0.05%; Balancer V2 fee is 0 → capital not gated (gas-only $0.193 min capital) |
| Max exit value | gross ~$0.3057 at $1557, net ~$0.082 | gross $0.3188, gas $0.1934, net $0.1254; lifetime pool cap **$4.729** | corrected live; added all venues including V3 (0) |

## 2. Cross-chain funding and repatriation (ETH treasury)

- **ETH → target chain:** **not required.** Target is Ethereum mainnet (chain id 1), the treasury
  chain itself. No bridge, no bridge fee, no bridge time/minimum.
- **Target chain → ETH:** **not required.** Profit is WETH on Ethereum mainnet; unwrap via WETH
  `withdraw(uint256)` to native ETH if desired (or hold WETH). No bridge/swap fee; only Ethereum
  gas and internal DEX slippage already accounted in the fork outputs.
- **Gas-token acquisition:** native ETH on mainnet; ~0.000126 ETH (~$0.193) at pinned base fee
  (or ~$0.22 at 0.0537 gwei). No cross-chain gas funding needed.
- **Fallbacks:** none needed. Net repatriated value after all costs equals on-mainnet net
  **$0.1254** (1.70 ETH) / **$0.1265** (1.706 ETH) at pinned prices.

## 3. Private mempool / front-running

- **Ethereum mainnet private route:** **Flashbots Protect** RPC `REDACTED` or
  **MEV Blocker** `https://rpc.mevblocker.io`. Submission command:
  `RPC_URL=REDACTED ./run.sh --broadcast` (or
  `forge script script/Exploit.s.sol:Exploit --rpc-url "$PRIVATE_RPC" --broadcast --slow -vv`).
  Do **not** submit via a public mempool.
- **Copycat analysis:** `SudoInuLP.onOwnershipTransfer` is permissionless and the SnackShack
  deposit/harvest path is public. Anyone seeing the deposit/harvest calldata can deploy an
  identical fake pair contract and claim the same MC SNACK balance first (with a zero-fee flashloan
  if needed). With Flashbots Protect the tx goes to builders without public mempool gossip, reducing
  front-run risk; if the public mempool is used, a copycat can steal the SNACK claim and the
  attacker loses only gas if the whole atomic flashloan tx reverts, or loses the expected profit.
  Worst-case loss is gas (~$0.193) because the flashloan is atomic and no principal is committed.

## 4. Flashloan feasibility

1. **Atomic flashloan of required asset — FEASIBLE (Balancer V2, 0 fee):**
   - Required principal: **1.70 WETH** (or 1.706 WETH for maximum claim) to hold as native ETH
     while `onOwnershipTransfer` reads `address(pair).balance`. Provider: **Balancer V2 Vault**
     `0xBA12222222228d8Ba445958a75a0704d566BF2C8`, asset WETH
     `0xC02aaA39b223FE8D0A0e5C4F27eAD9083C756Cc2`.
   - Live proof at block 26739841: Vault WETH balance **1,215.500077569 WETH**; fee collector
     `0xce886865...9F` `getFlashLoanFeePercentage() = 0` (0 bps); fee amount `feeAmounts[0]=0`
     (fork log). Repayment path: unwrap WETH → ETH; call `onOwnershipTransfer`; wrap ETH back to
     WETH; repay 1.70 WETH by `transfer(VAULT, amounts[0])` before callback returns (Balancer
     checks Vault balance ≥ pre-loan balance); profit WETH remains with attacker.
   - Fork test `test_flash_1_70` / `test_flash_1_706` at block 26739841: **PASS**, profit
     `0.0002070608 WETH` / `0.0002077403 WETH`; fee 0. Net after gas **$0.1254 / $0.1265**.
   - Alternative providers tested: **Aave V3** `FLASHLOAN_PREMIUM_TOTAL=5` bps → fee 1.70×0.0005 =
     0.00085 ETH ≈ $1.31 > gross $0.32 → not viable. **Uniswap V3** 0.05% flash fee on 1.70 ETH =
     0.00085 WETH > gross → not viable (and WETH/USDC 0.05% pool has 31,396 WETH, but fee kills).
     Native-capital route requires holding 1.70 ETH ($2,626 > $500 budget, returned same tx).
2. **Acquisition-only flashloan:** Satisfied by the same Balancer WETH loan; no need to buy SNACK
   or LP. Borrow 1.70 WETH, repay 1.70 WETH same tx; profit is the residual WETH from SNACK swaps.
3. **LP/receipt/PT token flashloan:** Not applicable/not needed. SudoInuLP sell supply is only
   5.08 LP, all controller-held, no market/lender; the exploit mints new unbacked LP directly from
   the fake pair's temporary ETH balance. Borrowing LP would not help because deposit consumes the LP.
4. **Flashloan + collateralized loop:** Not applicable — no collateral/debt/loop exists in this
   farm; flashloan is a temporary ETH balance only, fully returned in the same call.
5. **Cross-chain/non-atomic variant:** Not applicable — single Ethereum mainnet atomic transaction;
   no bridge/messaging/victim action. Non-atomic variant would require owning 1.70 ETH capital
   (> $500) and is worse than the zero-fee flashloan.
6. **Final determination:** **feasible** (Balancer V2 Vault, WETH, 1.70 WETH, fee 0, repayment
   exact 1.70 WETH; net after fee = gross $0.319 less gas $0.193 = $0.125 net). Despite feasible
   flashloan, max profit remains <$5.

## 5. Minimum capital and loopability

- **All-in minimum capital (with flashloan):** principal $0 (flashloan 0 fee); gas
  = 2,548,719 total tx gas × 49.280824 gwei = **0.0001256 ETH ≈ $0.1934** (incl. contract
  deployment 1,509,558 EVM gas + initcode/calldata intrinsic; attack 995,561 EVM gas; using pinned
  base fee; at 0.0537 gwei gas it is ~$0.21). Fits $500. Without flashloan, minimum is
  **1.70 ETH = $2,626** returned same tx → would be `capital_gated` if profit were ≥$5.
- **Loopability:** **not a viable loop.** The one-shot accrued balance is claimable once (~$0.319
  gross, net ~$0.125). After `massUpdatePools`, emissions accrue at
  `1e21 * (2300 + 10*350) / 2650 = 2.188679e21 raw/sec = 2,188.68 SNACK/s = 189,101,886.79
  SNACK/day` to MasterChef. With current pool reserves, the first day's 189.1M SNACK is worth only
  **0.000002986 WETH ≈ $0.0046** (optimal split; pair 0 XMON is capacity-limited; pair 5 has
  191.2B SNACK reserve), while a fresh-contract harvest costs >$0.10–0.19 gas — daily loop is
  negative from day 1. Cumulative emissions-only curve (optimally swapping daily, zero gas best
  case) from `evidence/calculations.json`: day 1 $0.0046, day 30 ~$0.08, day 365 **$1.1745**;
  it asymptotically saturates at the pool reserve cap **$4.729** (<$5 at current ETH), requiring
  asymptotically infinite SNACK and hundreds/thousands of days (50% of pair5 alone needs ~1014
  days of emissions at 189.1M/day), with years of gas exceeding revenue. **loops = 0; loopable =
  false.**
- **Binding constraint:** total exit liquidity of SNACK pools (and low SNACK price), not capital
  or authorization.

## 6. Maximum profit and siblings

- **Optimized size against live liquidity:** max single-transaction claim is 15.120B SNACK
  (1.706 WETH; 1.71 reverts). Exact split optimization on live reserves: best is ~86% to
  SNACK/WETH pair and ~14% through XMON/SNACK→XMON/WETH (fork `wethOut` with 86% =
  0.0002070608 WETH at 1.70; 0.0002077403 WETH at 1.706). Gross max = 0.00020774 WETH =
  **$0.3198** at Chainlink ETH $1,539.58; gas $0.1934; **net max $0.1265** (1.70 net $0.1254).
- **Lifetime cap:** pair5 holds 0.002798348 WETH ($4.308) and the XMON path can at most return
  0.000273372 WETH ($0.421) from the entire 0.0061588 XMON reserve; total 0.003071721 WETH =
  **$4.729 < $5** at ETH $1,539.58 even with infinite SNACK, zero fees and zero gas. Other SNACK
  liquidity: Sushi XMON/SNACK pair `0xFcEB...` has 0.0000004197 XMON and 130.6 SNACK (dust; last
  swap 2022); Uniswap V3 1% pool `0xFedd...` has `liquidity()=0`, swap of 1M SNACK returns 0 WETH
  (tokens stuck/uncollectible); all other Uniswap/Sushi pairs with WETH/USDC/USDT/DAI/WBTC are zero.
- **Sibling table:**

| Target | Chain | Address | TVL / liquidity | Est. extractable | Status | Evidence |
|---|---|---|---|---|---|---|
| SnackShack SCALED pool 4 + SudoInuLP sell + fake pair path | Ethereum | MC `0x32E9...349f`, LP `0x8B6c...4eada9`, ctrl `0x9734...1565` | MC SNACK 22.23M pre-update → 15.121B claimable; pools 1.56 WETH-equiv total | **$0.1265 net max** (gross $0.3198) | LIVE bug; fork PASS; NO-GO <$5 | `evidence/live_state_eth.json`, `fork_fresh_pin.log`, `flashloan_fork_pin.log` |
| Existing fake pairs `0x13419...`, `0x5eCFe...` | Ethereum | in buy/sell controllers | 0 ETH, 0 NFTs; pairAmount 5.3315/5.08035 stale | $0 | already registered, empty; operator controlled | `evidence/live_state_eth.json` |
| Victim pair `0x09a22...` | Ethereum | owner `0xb0caa...` | 0.5000000000000003 ETH | $0 | transferApprovals to controller = false; not reachable | dossier + state |
| Pools 0/1/2/5 principal | Ethereum | DefaultController `0xa838...` | LP0 9,220.61, WXMINU 104, SNACK 2.286B, LP5 22,252.59 | $0 | standard accounting/withdraw guards; fuzz invariants hold; no fake-pair path found | dossier fuzz + fresh balances |
| Old SudoInuLP generations | Ethereum | `0xb716...`, `0x043e...`, etc. | totalSupply 0, empty | $0 | dead generation | addresses lineage |
| Uniswap V3 SNACK/WETH 1% | Ethereum | `0xFedd...24FF9` | 0.0010949 WETH + 267,257 SNACK; liquidity()=0 | $0 | swap returns 0 WETH (fork test) | `fork_fresh_pin.log`, `live_state_extra.json` |
| Sushi XMON/SNACK | Ethereum | `0xFcEB...01F2` | 0.0000004197 XMON / 130.6 SNACK (2022) | $0 | dust | `live_state_extra.json` |
| Other SNACK pairs (WETH/USDC/USDT/DAI/WBTC) & other chains | Ethereum/other | Uniswap/Sushi factories | none | $0 | no pair/deployment | factory reads `live_state_eth.json` |

- **Duplicate/overlap check:** `pocs/INDEX.csv` and all prior reports contain only EX-293 for Sudo
  Inu / SnackShack / `0x32e9...` / `0x8b6c...`; no other EX overlaps this target or fake-pair family.
  No duplicate GO.

## 7. Timing, locks and maturity

- **Gate:** none; `onOwnershipTransfer`, `massUpdatePools`, `deposit`, `harvest` are permissionless
  and all state is live at block 26739841. No oracle/epoch/victim/keeper required.
- **Best execution window:** immediately; deadline is competition — any copycat can claim the same
  15.121B SNACK balance by massUpdate+deposit+harvest. First mover gets the current accrued
  balance; after that only low-value emissions remain.
- **Locks >24h:** none; `maturity_days = 0`, `maturity_date = ""`. No funds locked after the
  atomic tx; flashloan repaid same tx.
- **Dated calendar:** T0 2026-12-30T01:28:35Z preflight/sim; T0+minutes single private tx
  (flashloan → fake pair mint → massUpdate → deposit → harvest → swaps → repay → profit WETH);
  T0+minutes optional WETH unwrap to ETH; no bridge/repatriation leg. If waiting for emissions: day 1
  adds ~0.0046 USD gross at ~$0.10+ gas → negative; break-even does not exist at current gas.

## 8. Risk assessment

| Risk | Likelihood | Impact | Mitigation | Residual |
|---|---|---|---|---|
| Smart contract: state changed (MC already harvested/massUpdated, inventory moved, code upgrade/owner action), pending > MC balance reverts `harvest` | M | H | Preflight codehashes/MC balance/pair reserves; contract checks `pending <= MC.balance`; atomic flashloan reverts all; dry-run immediately before broadcast; reduce FLASH_WETH if needed | gas loss only (~$0.19); state can move between sim and tx |
| Market/exit: SNACK liquidity thin (191B SNACK reserve vs 15B dump), XMON route slippage, ETH price/gas volatility; WETH exit value < $5 | H | H | Exact live reserve math and fork-tested swaps; optimal 86/14 split; accept NO-GO because gross $0.32 and lifetime cap $4.73 | high; realized <$0.13 |
| Execution: Ethereum base fee/priority spike makes net negative; RPC failure; deployment nonce/gas issue | H | M | Use pinned gas estimate; private RPC; abort if simulator profit <=0; gas-only risk with flashloan | net can go to $0/negative; current net only $0.125 |
| MEV/front-running: permissionless path visible in public mempool; copycat claims SNACK first; builder censorship | H | H | Flashbots Protect / MEV Blocker private submission; single atomic tx; preflight current MC balance; no public mempool | residual high if public; even best case profit <$5 |
| Bridge: not applicable (same-chain Ethereum mainnet WETH→ETH unwrap) | L | L | No bridge used; unwrap WETH natively | none |
| Regulatory/legal: exploiting live protocol; sanctions/KYC; disclosure | L | M | Authorized security research, permitted jurisdiction, coordinate disclosure; tiny value | low/medium |
| Counterparty/admin: owner EOA `0x21c0...` can call owner setters / set snacksPerSecond / transfer ownership; no pause found but owner could alter pools; MC holds SNACK | L | M | Preflight on-chain code/state; exploit is atomic and reads live state; no admin dependency | low |
| Token behavior: SNACK standard ERC20 (mint only owner MC, no fee/blacklist); pairs token orders fixed; XMON standard ERC20 | L | L | Code hashes and pair orders checked; fork swap succeeds at pinned state | low |

- **Worst-case loss:** with Balancer flashloan, gas only **~0.000126 ETH ≈ $0.19** per failed
  attempt (up to ~$0.25 at 0.06 gwei); no principal/loan fee at risk because the entire tx reverts
  atomically. Without flashloan, worst case is gas plus opportunity cost only — the 1.70 ETH is
  never transferred to a counterparty and is returned/held by the attacker (no principal loss).
  Do not count expected profit if a copycat or gas spike hits: net can be $0.

## 9. Execution package

- **Files:** `broadcast/README.md`, `broadcast/run.sh`, `broadcast/submit.sh`,
  `broadcast/foundry.toml`, `broadcast/script/Exploit.s.sol` (contains `SudoInuFlashAttack` and
  `Exploit` script), `broadcast/unsigned_txs.json` (deployment initcode + `start(1.70 ether, 8600)`
  calldata), vendored `broadcast/lib/forge-std/`.
- **Exact commands:**
  ```bash
  cd execution-campaign/reports/EX-293-sudo-inu-scaled-reward-fake-pair/broadcast
  export RPC_URL=<your Ethereum mainnet RPC>       # archive RPC for pinned dry-run; env only
  ./run.sh --dry-run 26739841                      # no key; simulates from SIMULATOR
  # Broadcast (guarded NO-GO override; use private RPC):
  export RPC_URL=REDACTED
  export CONFIRM_BROADCAST=YES CONFIRM_NO_GO_OVERRIDE=YES PRIVATE_KEY=...  # env only
  ./run.sh --broadcast
  ```
- **Env vars (names only):** `RPC_URL`, `SIMULATOR`, `CONFIRM_BROADCAST`,
  `CONFIRM_NO_GO_OVERRIDE`, `PRIVATE_KEY`.
- **Expected dry-run output:** `Preflight OK: chain=1 MC_SNACK=22232611085952735446045133
  Vault_WETH=1215120474843396731528 flashFee=0`, `DRYRUN_PROFIT_WETH 207060824531375`,
  `MC_SNACK_LEFT 54300974551400433847505628` (see `evidence/broadcast_dryrun.log`).
- **Preflight / abort conditions:** chain id !=1; any of four codehashes changed; MC SNACK balance 0;
  Balancer fee !=0; Vault WETH <1.70; any pair reserves zero; `pending <= MC balance` fails; broadcast
  without confirm/override/key. Guard abort log: `evidence/broadcast_guard_abort.log`.
- **Simulation/fork evidence:** `evidence/fork_fresh_pin.log` (fresh + V3 probe),
  `evidence/flashloan_fork_pin.log` (Balancer flashloan PASS), `evidence/FreshPin.t.sol`,
  `evidence/FlashLoan.t.sol`, `evidence/broadcast_dryrun.log`.
- **Private-mempool submission command:** `RPC_URL=REDACTED ./run.sh --broadcast`
  (or MEV Blocker `https://rpc.mevblocker.io`); direct `forge script script/Exploit.s.sol:Exploit
  --rpc-url "$PRIVATE_RPC" --broadcast --slow -vv`.
- **Rollback/exit plan:** atomic transaction; if any step reverts, flashloan is unwound and only
  gas is lost. If `pending > MC balance` abort/`TRANSFER_FAILED` occurs, rerun dry-run and reduce
  `FLASH_WETH` (1.60 → 1.50). If MC SNACK is zero (copycat), preflight aborts; do not retry.
  If attack succeeds, profit WETH is sent to sender; unwrap WETH to ETH if desired (`WETH.withdraw`).

## 10. Verdict and reasoning

- **NO-GO.** Decisive verified blockers:
  1. **Profit < $5 after all costs even with zero-fee flashloan:** gross max **$0.3198** (0.00020774
     WETH × $1,539.58), gas **$0.1934**, net max **$0.1265** (package 1.70 ETH: net **$0.1254**).
     Even if gas were zero, gross $0.32 < $5.
  2. **Hard exit-liquidity cap < $5:** total accessible SNACK exit reserves (SNACK/WETH 0.002798348
     WETH + XMON route 0.000273372 WETH) = 0.003071721 WETH = **$4.729 < $5** at ETH $1,539.58,
     even with infinite SNACK, zero fees and zero gas. Uniswap V3 pool has 0 active liquidity and
     swaps out 0 WETH; Sushi pair is dust; no other SNACK markets.
  3. **Time-accrual/emissions cannot rescue it:** 189.1M SNACK/day is worth ~$0.0046/day at current
     reserves, less than gas; 365-day best-case zero-gas cumulative is $1.17; reaching pair-5
     half-reserve alone takes ~1,014 days; total cap remains $4.73 < $5 (at current ETH).
- **Dossier errors corrected:** assumed only 0.05% flashloans (missed Balancer V2 0-fee flashloan,
  which is feasible and fork-proven); dossier's "capital-gated" caveat is wrong (min capital is
  gas-only ~$0.19), though verdict is unchanged because gross/net <$5. Dossier's gross/state numbers
  were from block 26726676; fresh block 26739841 has +2.3% accrued SNACK and lower ETH price.
- **What would flip the verdict:** a new deep SNACK market with >$5 real exit liquidity (e.g.,
  listings/adds >$5 liquidity or a redeem path), or a separate vulnerability draining staked LP
  principal/victim 0.5 ETH pair (not found; approval=false), or ETH rally far above ~$1,628 making
  the existing pool reserves worth >$5 while SNACK can be sourced in years — none realistic today.
- **Residual caveats for parent:** the path is real, live, and fork-proven; the package is complete
  for auditability, but no GO should be issued because the absolute pool-reserve cap is below $5
  at pinned ETH price and one-shot net is ~$0.125.

## 11. Evidence index

- `evidence/block_eth_raw.json` — raw pinned block 26739841 (hash
  `0xc5420988...6ed7e`, ts 1798594115, baseFee 49,280,824 wei).
- `evidence/live_state_eth.json` — raw RPC reads: codehashes, MC pool states/farmType/alloc,
  SudoInuLP totalSupply, SNACK balances, pair reserves/orders, fake pair state, Chainlink ETH/USD.
- `evidence/live_state_extra.json` — Balancer V2 fee/Vault WETH, Aave V3 premium, Chainlink,
  Uniswap V3 liquidity/slot0/balances, Sushi pair reserves, CoinGecko/DefiLlama/GeckoTerminal
  responses.
- `evidence/SnackShack_source.sol`, `evidence/SudoInuLP_source.sol` — reference source from GitHub
  commit `77a8330dc9a652f2bfce0b0c311383fc41206dc0` (runtime codehashes unchanged at fresh pin).
- `evidence/calculations.json` — all arithmetic: inputs, fresh fork outputs, split optimization,
  gas (2,548,719 total tx gas × 49.280824 gwei), gross/net, lifetime cap, 365-day cumulative curve.
- `evidence/FreshPin.t.sol` + `evidence/fork_fresh_pin.log` — fresh-pin tests: 1.6/1.70/1.71 ETH,
  V3 probe (0 WETH), deployGas 1,350,249 + attackGas 962,869.
- `evidence/FlashLoan.t.sol` + `evidence/flashloan_fork_pin.log` — Balancer V2 0-fee flashloan
  1.70/1.706 WETH PASS; profit WETH 0.000207061 / 0.000207740; deploy/attack gas.
- `evidence/broadcast_dryrun.log` + `evidence/broadcast_guard_abort.log` — package dry-run profit
  and guard abort.
- **UNVERIFIED:** none material for the verdict. Source-to-bytecode recompilation equivalence is
  from dossier evidence (we verified unchanged codehash and retrieved the reference source; no
  Sourcify/Etherscan verified source for SnackShack). Exact future gas/ETH price varies; at zero
  gas gross still $0.32 < $5, so NO-GO is invariant. No live cross-chain route is needed (same-chain
  Ethereum).
