# EX-71 — Drops (NFTLiquidationG1 `extraRepayAmount`) — Ethereum mainnet

**Verdict:** NO-GO · **Category:** `no_go`
**Confidence:** HIGH · **State checked at:** 2026-12-22T01:24:55Z (Ethereum block 26682631)
**Dossier:** `extractables/conditional/EX-71-drops-liquidation-extrarepay.md` · **Broadcast package:** `broadcast/`

## 0. TL;DR

The Drops liquidation-proxy bug is **live and re-proven** at Ethereum block **26682631** (header `0x2e195cb516616dd965f7a24e73e511a4dd21ece1de8f717423cb06127659a196`): calling `NFTLiquidationProxy 0x11FF...` with attacker-controlled `cTokenRepay` and 1 wei of real ETH seizes **401,124,466 cETH** (claim **0.149626622228254040 ETH ≈ $221.36** at live Drops oracle ETH/USD **$1,479.43141913**) from victim `0xAc9d...`, leaving the victim 1 cETH unit.

But **D1-ETH cash is 8 wei** (dossier pin had 9 wei). The seized cETH claim cannot be redeemed now (error 14, `TOKEN_INSUFFICIENT_CASH`). Self-supplying the cash is circular: a local fork with 0.2 ETH self-deposit ends with **-321,495,291 wei** plus gas (no profit). The only liquid value now is borrowing the entire **1 USDT** cash of D1-USDT against the seized cETH as collateral (borrow guardian paused = false): gross **$0.9988**, gas estimate 2,405,097 at pinned basefee 62,185,528 wei = **$0.2213**, **expected net now $0.7775** (< $5 threshold). **NO-GO**; category `no_go`; flip only if D1-USDT cash rises above ~$5.5 (or D1-ETH cash reaches the ~0.1496 ETH claim, lifting net to ~$221.14).

## 1. Dossier re-derivation against live state

**Chain/addresses:** Ethereum mainnet, chain id 1. All reads pinned at block **26682631** in `evidence/live_state_26682631.json`; code hashes in `evidence/code_hashes.json`; verified sources in `evidence/source_NFTLiquidationG1.json`, `evidence/source_ComptrollerG3LiquidationMain.json`, `evidence/source_D1_ETH_cToken.json`.

| Role | Address | Live code hash at 26682631 |
|---|---|---|
| Liquidation proxy | `0x11FF91f17E43C2C5C241850d261CaE5Febb9B439` | `0x51ba61a4...c050` (1575 B) |
| Proxy impl `NFTLiquidationG1` | `0x55666407d146e19B0Ca5F618Ee29566C157c5d95` | `0x9f644358...f583` (11974 B) |
| Pool 1 Comptroller (Unitroller) | `0xB70FB69a522ed8D4613C4C720F91F93a836EE2f5` | `0xec8f3daf...ac58` (1509 B) |
| Comptroller impl `ComptrollerG3LiquidationMain` | `0xbE36092d081B25BE69777fA05C51F96fC6D91f23` | `0x479afe76...d43` (24463 B) |
| D1-ETH cToken | `0xD72929e284E8bc2f7458A6302bE961B91bccB339` | `0x553bc4b7...589b` (21580 B) |
| D1-USDC cToken | `0x7489c6BaAba57d9a431642b26E034aCD191039f7` | `0x38ce0055...35e7` (22385 B) |
| D1-USDT cToken | `0xb4F88dc4783D7395bBC1B8cE64C66580Cde3c13A` | `0x5424c8f2...8837` (22385 B) |
| Victim | `0xAc9d7336eC3DF01596bD3bF20Ff53ACc66bb4761` | EOA (23 B) |
| Oracle | `0x79B994AeA4Fd6Dea9b6EE807c2704Fa36219b5f6` | — |

**Bug path confirmed in deployed code:** `NFTLiquidationG1.liquidateWithSingleRepayFresh` reads `borrowBalanceCurrent` from caller-supplied `cTokenRepay`, sets `extraRepayAmount = repayAmount - borrowedAmount` (0 borrowed via malicious token -> full `repayAmount`), calls `MalCToken.liquidateBorrow`, which calls real `D1-ETH.liquidateBorrow{value: 1 wei}(victim, D1-ETH)`. `ComptrollerG3LiquidationMain.liquidateCalculateSeizeTokens` adds `proxy.extraRepayAmount()` to `actualRepayAmount`; `liquidateBorrowAllowed` skips close-factor when extraRepay != 0. `transferSeizedTokenFresh(D1-USDC, false)` passes because proxy holds 0 D1-USDC and 0 USDC (`balanceOf(proxy)=0`; USDC balance 0).

**Live state reads at 26682631 (raw in `evidence/live_state_26682631.json`):**
- `proxy.extraRepayAmount() = 0`, `proxy.isNFTLiquidation() = true`, `proxy.comptroller() = Comptroller`.
- `Comptroller.seizeGuardianPaused() = false`, `transferGuardianPaused() = false`, `closeFactor = 0.9e18`, `liquidationIncentive = 1.0e18`.
- `D1-ETH.balanceOf(victim) = 422,236,280` (4.22 cETH units), `borrowBalanceStored(victim) = 92,979,403,323,281,573 wei` (0.0929794 ETH), `getAccountLiquidity(victim) = (0, 0, 4,424,478,025,940,846,957)` (shortfall > 0).
- `D1-ETH.getCash() = 8 wei`; `totalBorrows = 66.156638295658758740 ETH`; `totalReserves = 0.820007859760554459 ETH`; `totalSupply = 175,156,804,341` cETH units; `exchangeRateStored = 373,017,940,591,671,714,604,018,153`.
- `D1-USDT.getCash() = 1,000,000` units (1 USDT), `borrowGuardianPaused(D1-USDT) = false`, D1-USDT price `$0.9988`.
- `markets(D1-ETH) = (true, 0.85e18, false)` (85% collateral factor; `borrowGuardianPaused(D1-ETH)=true`). `markets(D1-USDC) = (true, 0, false)`; `markets(D1-USDT) = (true, 0, false)`.
- Oracle ETH price `1,479.43141913e18` USD; USDT price `0.9988e30` (scaled).

**Fork reproduction (`evidence/fork_tests_26682631.log`, 3/3 pass at block 26682631):**
1. `testExploitSeizesAndBorrowsUsdt`: victim cETH `422,236,280 -> 1`; attacker `malCToken` cETH `401,124,466`; claim `149,626,622,228,254,040 wei`; D1-ETH cash `8 -> 9 wei`; USDT received `1,000,000` units; measured gas `2,405,097`; `extraRepayAmount` returns `0`; redeem with 1 USDT debt reverts error code 3 (collateral locked/debt).
2. `testNegativeRedeemCashInsufficientNoBorrow`: without debt, redeem 401,124,466 cETH returns error code **14** (`TOKEN_INSUFFICIENT_CASH`; cash 8 wei).
3. `testNegativeSelfSupplyIsCircular`: 0.2 ETH self-deposit -> minted 536,167,240 cETH; exploit seized 401,124,466 cETH; redeeming seized + own claims up to available cash yields final ETH delta **-321,495,291 wei** (loss before gas); self-supply does not unlock profit.

**Difference table (dossier vs live):**

| Item | Dossier claim (block 26681935) | Live at block 26682631 | Difference / conclusion |
|---|---|---|---|
| D1-ETH cash | 9 wei | **8 wei** | -1 wei; still dust, still cannot redeem |
| Victim cETH | 422,236,280 | **422,236,280** | unchanged; not already exploited |
| Seized cETH / claim | 401,124,466 / 0.149626622228254040 ETH | **401,124,466 / 149,626,622,228,254,040 wei** | unchanged; fork matches |
| Total borrows / reserves | 66.156638295658758740 / 0.820007859760554459 ETH | **66156638295658758740 / 820007859760554459 wei** | identical |
| ETH/USD oracle | $1,479.05240487 | **$1,479.43141913** | +$0.3786; paper $221.31 -> **$221.36** |
| Protocol reserve seized | 21,111,813 | **21,111,813** | dossier's "victim after=1 + attacker 401,124,466 + reserve 21,111,813 = 422,236,280" is exact; victim keeps 1 |
| D1-ETH/D1-USDC/D1-USDT code | same hashes/imms | **same hashes/imms** | no upgrade/fix |
| D1-USDT cash / borrow pause | 1 USDT / not stated | **1 USDT / borrowPaused=false** | live liquid route confirmed ($1 gross) |
| Pools 2-5 | "same construction; pool4 paused; no current shortfall with collateral" | pool2 cash 0.0001735 ETH (1 shortfall, 0 cETH); pool3 cash 0.04655457 ETH (0 shortfall/0 cETH); pool4 cash 0.7765255 ETH + `seizePaused=true`; pool5 1 wei (1 shortfall, 0 cETH) | confirmed; no sibling victim with collateral; pool1 victim is only target |
| Dossier modeled profit | 0.149626622228990381 ETH (extra 736,341 wei vs claim) | claim 0.149626622228254040 ETH; self-supply delta negative | dossier's model included 736,341 wei test artifact; do not use as live net |

**Is the bug still present/reachable?** Yes: code hashes identical, proxy extraRepay=0, victim cETH unchanged, seize unpaused, 1 wei exploit path fork-proven. No pause/upgrade/guard stopped it.

## 2. Cross-chain funding and repatriation (ETH treasury)

Ethereum mainnet is the treasury chain and the target chain (chain id 1), so there is **no bridge leg**:
- **ETH -> chain:** none; native ETH is both principal (1 wei) and gas token; 0 bridge fee, instant, no minimum.
- **Chain -> ETH:** profit is already on Ethereum (1 USDT native ERC-20; cETH is an Ethereum token). No bridge. If converting USDT -> ETH: Uniswap V3 USDT/WETH pools fee100 `0xc7bBeC68d12a0d1830360F8Ec58fA599bA1b0e9b` (0.01%) or fee500 `0x11b815efB8f581194ae79006d24E0d814B7697F6` (0.05%), then `WETH.withdraw` at `0xC02aaA39b223FE8D0A0e5C4F27eAD9083C756Cc2`. On $0.9988 USDT the swap gas (~$0.2) exceeds 0.01% fee, so retain USDT.
- **Gas token:** ETH native; no acquisition or swap needed.
- **Fallback:** none needed; if treasury were on another chain, bridge to Ethereum via standard bridge/CEX (not priced because contributes nothing to this path). CEX/OTC off-ramp is UNVERIFIED and not required; `evidence/exit_and_bridge_checks.json`.
- **Net repatriated:** **$0.7775** after gas (1 USDT gross $0.9988 minus gas $0.2213); paper cETH value $221.36 is not repatriable now (cash 8 wei).

## 3. Private mempool / front-running

- **Exact private route:** Ethereum mainnet **Flashbots Protect RPC `REDACTED`** (no API key), alternative **MEV Blocker `https://rpc.mevblocker.io`**, or explicit `eth_sendBundle` to `https://relay.flashbots.net` (target block number; bundle includes the single creation tx). Submission command: `RPC_URL="REDACTED" CONFIRM_BROADCAST=YES_BROADCAST_EX71 EX71_BORROW_USDT=1000000 ./run.sh --broadcast --stage drain` (or `EX71_ALLOW_NO_GO=YES_I_UNDERSTAND_NO_GO` to bypass the NO-GO guard).
- **Copycat/front-run analysis:** Any searcher seeing the tx in a public mempool can copy the same 1-wei liquidation targeting victim `0xAc9d...` and take the 401,124,466 cETH + 1 USDT. Our runner is a single atomic deployment (deploy MalToken + MalCToken + exploit + optional borrow), so there is no multi-tx window, but public mempool leaks the calldata/address. Because the maximum liquid gain is ~$0.78, a searcher's gas/priority battle is unattractive, but a competing bot can still invalidate your nonce. Use private submission; never send to public mempool.

## 4. Flashloan feasibility

**Conclusion: flashloan unnecessary (capital is dust: 1 wei principal + gas $0.2213).** Tested hypotheses:

| Hypothesis | Provider / asset / amount / fee | Result |
|---|---|---|
| Atomic flashloan of required asset | 1 wei ETH principal; Aave V3 Pool `0x87870Bca3F3fD6335C3F4ce8392D69350B4fa4E2` WETH 5 bps (0.0005 wei fee on 1 wei; 0.00075 WETH ≈ $1.11 if trying 0.15 ETH cash), Balancer V2 Vault `0xBA12222222228d8Ba445958a75a0704d566BF2C8` 0 fee, Uniswap V3 WETH pools | Unnecessary for exploit (1 wei). Cannot be used to unlock D1-ETH cash: flash-loan 0.15 ETH -> mint cETH -> exploit -> total cETH claim increases by 0.15 ETH but D1-ETH cash equals borrowed 0.15 ETH; redemption is capped at the loan principal and must repay it, net <= 0 minus fees/gas. Fork self-supply proves the circularity. |
| Acquisition-only flashloan (seed/repay token) | 1 wei ETH | Not needed; MalToken `transferFrom/approve/transfer` are no-ops; repay token requires zero real balance. |
| LP/receipt token flashloan (cETH) | D1-ETH cETH receipt supply 175,156,804,341 units; flash-loan cETH from Aave/Balancer not needed | Redemption still capped by D1-ETH cash 8 wei; borrowing USDT needs only 401m cETH which we seize; no flashloan required. |
| Flashloan + collateralized loop | Borrow 1 USDT against seized cETH (85% collateral factor -> borrowing limit ~$188 at oracle; D1-USDT cash cap = 1 USDT) | Loop yields only the 1 USDT cash; flashloaning additional collateral cannot increase D1-USDT cash above 1 USDT. |
| Non-atomic substitute / future cash | Wait for third-party D1-ETH repayment/new supplier >= 0.1496266 ETH | Only unlock; cannot be manufactured profitably; no atomic repayment path. |
| Cross-chain / non-atomic borrow | none | Ethereum-only; no bridge collateral accepted in D1 pools. |

No lender proof needed because principal is 1 wei; **fee = $0**; `flashloan_feasible=false`; provider field records "unnecessary — 1 wei + gas; no atomic lender can unlock D1-ETH cash (8 wei)".

## 5. Minimum capital and loopability

- **All-in minimum capital:** 1 wei ETH principal (≈$0) + gas **2,405,097** at pinned basefee **62,185,528 wei** = **0.000149562226836216 ETH = $0.2213** (gas-estimate measured in fork; greedy live gas price 58.56–61.98m wei gives $0.208–$0.220; we use conservative pinned basefee). Total min capital **$0.2213**; **fits within $500** by $499.78. If borrowing 1 USDT, no extra capital; cETH collateral is seized. If self-supplying cash to redeem, requires ≥0.1496266 ETH ($221.36) but yields zero profit and loses gas; not minimum capital.
- **Liquid profit:** 1 USDT gross **$0.9988** - gas **$0.2213** = **$0.7775** expected net now. If not borrowing, expected net = **-$0.2213** (gas only; cETH paper locked).
- **Loopability:** **not loopable (`loopable=false`, loops=0)**. Binding constraint = **D1-ETH cash 8 wei** (and D1-USDT cash 1 USDT cap). One victim with cETH collateral (`0xAc9d...` is the only shortfall borrower with ETH collateral in all five pools); after one seizure victim has 1 cETH unit, repeat yields 0. Other 5 shortfall borrowers in pool1 have zero cETH; pool2/5 shortfall borrowers zero cETH; pool3/4 none. No decay curve beyond one-shot; stop after one exploit.

## 6. Maximum profit and siblings

**Optimized live max = $0.7775 net** (1 USDT borrow against collateral factor 85% of $221.36 = $188 limit, capped by D1-USDT cash $1; gas $0.2213). Paper value 0.149626622228254040 ETH = **$221.36** at oracle; if a third-party inflow raises D1-ETH cash ≥ claim, max net would be **~$221.14** (gross $221.36 - gas $0.2213). Not accepted as current profit because cash is 8 wei. All arithmetic in `evidence/calculations.json`.

**Sibling / duplicate table (live at 26682631; `evidence/sibling_checks.json`):**

| Target | Chain | Address | TVL / live liquidity | Estimated extractable now | Status / evidence |
|---|---|---|---|---|---|
| Pool 1 victim (D1-ETH) | Ethereum | proxy `0x11FF...`; D1-ETH `0xD729...`; victim `0xAc9d...` | D1-ETH cash **8 wei**; victim cETH 422,236,280 (0.1575 ETH claim); D1-USDT cash 1 USDT | **$0.7775 net** ($0.9988 gross 1 USDT; paper $221.36 locked) | **Live**; fork 3/3 pass; only shortfall borrower with cETH |
| Pool 2 D2-ETH | Ethereum | proxy `0xfaD8...`; D2-ETH `0x0a1E...` | cash `173,501,011,006,345 wei` = 0.0001735 ETH; 31 borrowers, 1 shortfall `0x5f90...` with 0 cETH; 2 cETH holders not shortfall | $0 | Same impl family; no usable victim; `seizePaused=false` |
| Pool 3 D3-ETH | Ethereum | proxy `0x17A7...`; D3-ETH `0x0523...` | cash `46,554,570,280,728,612 wei` = 0.0465546 ETH; 6 borrowers, 0 cETH holders, 0 shortfall | $0 | No shortfall victim with collateral |
| Pool 4 D4-ETH | Ethereum | proxy `0x6b72...`; D4-ETH `0x588C...` | cash `776,525,527,861,493,216 wei` = 0.7765255 ETH; 7 borrowers; 2 cETH holders positive liquidity; 0 shortfall | $0 | `seizeGuardianPaused=true`; no shortfall borrower |
| Pool 5 D5-ETH | Ethereum | proxy `0xAa95...`; D5-ETH `0x777E...` | cash **1 wei**; 15 borrowers; 1 shortfall `0x5d5a...` with 0 cETH; 1 cETH holder not shortfall | $0 | Same impl; no victim |
| Legacy old Drops pool / old proxy | Ethereum | old proxy `0xdcbf...`; legacy cTokens | old proxy 1.126278822974814 ETH + 1e11 WETH wei; legacy cTokens 250 USDC/0.01436 WBTC/0.1 ETH/125.397 ENJ | $0 | `emergencyWithdraw` only admin `0xd1f6...`; old Unitroller borrow/redeem reverts (trapped) |
| DOP/veDOP/vesting/FeeDistributor | Ethereum | `0x5ba4...`, `0xef18...`, vesting family | DOP balances ~1.4M DOP | $0 | Standard owner/beneficiary/lock gates; no unprivileged sweep |
| Other EX dossiers | — | — | — | — | No duplicate/overlap: only EX-71 covers Drops in `extractables/`, `pocs/INDEX.csv`, and prior reports |

**Caps:** total live value is capped by D1-USDT cash $1 (liquid), D1-ETH cash 8 wei (paper), and no other shortfall borrower with collateral across pools 1–5.

## 7. Timing, locks and maturity

- **Best execution window:** immediate/permissionless (no epoch/oracle/lock). No >24h lock (`maturity_days=0`, `maturity_date=""`).
- **Gate:** cash realization is gated by D1-ETH `getCash()` (8 wei) reaching the seized claim value. This gate is **not attacker-manufacturable profitably** (self-supply circular, delta -321,495,291 wei + gas). D1-USDT 1 USDT borrow is available now and is the only liquid path.
- **Calendar:**
  - **T0 = 2026-12-22 ~01:24 UTC (block 26682631):** exploit + optional 1 USDT borrow; net +$0.7775; cETH 401,124,466 locked as collateral (if borrowed; debt 1 USDT) or held freely (if `EX71_BORROW_USDT=0`); D1-ETH cash 9 wei.
  - **T_gate (UNVERIFIED/undated):** any third-party borrower repayment or new supplier raises D1-ETH cash ≥ 149,626,622,228,254,040 wei. Then call `redeemAndSweep` (after repaying 1 USDT debt if borrowed) in the next block; net ~$221.14.
  - **T_gate + 1 block:** redeem cETH -> ETH; remain on Ethereum; no swap/bridge required; end.
- If no third-party inflow ever arrives, the cETH claim remains worthless-to-illiquid and current net is $0.7775 (borrow route) or -$0.2213 (no borrow).

## 8. Risk assessment

| Risk | Likelihood | Impact | Mitigation | Residual |
|---|---|---|---|---|
| Smart contract: proxy/impl upgraded, `extraRepayAmount` fixed, `seizeGuardianPaused=true`, oracle pause | L | H | Codehash guards in run.sh/script; preflight extraRepay/isNFT/seize checks; abort on mismatch | Low; admin Safe `0xCF67...` can pause/upgrade anytime |
| Smart contract: exploit revert/rounding/price accrual changes victim seize below 90% | L | M | Fork tests at pin; require seized>90% and extraRepay cleared; tx reverts atomically | Low; gas only loss |
| Market: D1-ETH remains insolvent (cash 8 wei, bad debt 66.16 ETH); cETH claim never liquid | H | H | Only count 1 USDT liquid; treat $221.36 as gated; self-supply negative control | High residual; decisive NO-GO |
| Market: D1-USDT cash/borrow pause changes before tx | M | M | Preflight reads D1-USDT cash and borrowGuardianPaused; script enforces amount<=cash, borrow err==0 | If paused/cash withdrawn, net becomes -$0.2213 gas (abort recommended) |
| Execution: gas/basefee spike >~$0.99 (net turns negative), RPC failure, nonce/nonce-order | M | L | Dry-run default, balance/gas guard, forge simulation; private RPC; abort if applicable | Low; bounded gas ~$0.22 at pin |
| MEV/front-running: searcher copies exploit before inclusion | M | M | Flashbots Protect/MEV Blocker; single atomic deployment tx; no public mempool | Copycat can seize odd; loss ~$0.22 gas |
| Bridge: none for Ethereum base path | L | L | No bridge in path; ETH native gas | None |
| Regulatory/legal: USDT/USD asset handling, jurisdiction, sanctions, DeFi lending interaction | L | M | Public permissionless contracts, no KYC on-chain; user confirms own jurisdiction; small size | Low-M |
| Counterparty: Compound-fork admin Safe `0xCF67F232aB46Ea065052bBB3E34eEE37bCD79e2d`, oracle feeds, USDT issuer blacklist | M | M | Verify codehash/state at pin; USDT freeze risk on borrowed $1; no custody of others' keys | Worst-case loss = gas $0.2213 (no principal); if self-funding override, up to 0.1496 ETH ($221.36) at risk |

**Worst-case loss:** **$0.2213 gas** on the recommended exploit path (principal 1 wei, no flashloan, no bridge). With self-supply override to attempt redemption, ~$221.36 temporary ETH principal is recovered only as cash allows; fork proof shows no profit and gas/rounding loss (≥321,495,291 wei + gas).

## 9. Execution package

- **Files:** `broadcast/README.md` (commands, env names, addresses, abort conditions, private route, rollback); `script/Ex71Drops.s.sol` (Foundry script with codehash/state preflight, `EX71_STAGE=drain|redeem`, `EX71_PREFLIGHT_ONLY`, `vm.startBroadcast(pk)`); `test/Ex71Fork.t.sol` (3 fork tests incl. negative controls); `run.sh` (dry-run default, chain-id/codehash/state checks, economics guard, fork-sim); `submit.sh` (explicit confirm gate); `unsigned_tx.json` (unsigned creation template, zero owner placeholder, no key/nonce).
- **Exact commands (copy-paste):**
  - `RPC_URL=https://ethereum-rpc.publicnode.com ./run.sh --dry-run --stage drain`
  - `FORK_URL=https://ethereum-rpc.publicnode.com FORK_BLOCK=26682631 ./run.sh --fork-sim`
  - Broadcast (private): `export RPC_URL=REDACTED; export PRIVATE_KEY=0x...; export CONFIRM_BROADCAST=YES_BROADCAST_EX71; export EX71_BORROW_USDT=1000000; export EX71_ALLOW_NO_GO=YES_I_UNDERSTAND_NO_GO; ./run.sh --broadcast --stage drain`
  - Later: `EX71_STAGE=redeem EX71_RUNNER=0x... EX71_REPAY_USDT=1000000 ./run.sh --broadcast --stage redeem` after cash >= 149,626,622,228,254,040 wei.
- **Env vars:** names only — `RPC_URL`, `PRIVATE_KEY`, `FORK_URL`, `FORK_BLOCK`, `EX71_STAGE`, `EX71_BORROW_USDT`, `EX71_RUNNER`, `EX71_REPAY_USDT`, `CONFIRM_BROADCAST`, `EX71_ALLOW_NO_GO`. No key or key-bearing RPC URL in any file.
- **Preflight/expected output:** chain 1, codehash OK, proxy extraRepay 0/isNFT true, victim cETH 422236280, cash 8 wei, claim 149626622228254040 wei, D1-USDT cash 1000000; dry-run preflight-only OK; fork-sim 3/3 pass.
- **Abort conditions:** chain !=1; codehash mismatch; extraRepay !=0; not NFT; seize paused; victim balance 0; borrow > D1-USDT cash; broadcast missing confirm / NO-GO override when cash < claim; redeem missing runner/cash < claim/redeem error.
- **Simulation evidence:** `../evidence/fork_tests_26682631.log`, `../evidence/broadcast_dryrun_preflight.log`.
- **Rollback/exit plan:** if creation tx reverts -> no state change, gas only. If exploit succeeds: MalCToken holds cETH; runner address logged; keep and redeem later only when cash sufficient; if borrowed, repay 1 USDT via runner (`EX71_REPAY_USDT`) before redeem; never retry exploit on same victim (victim balance 1). If borrow step fails inside constructor, entire deployment/exploit reverts atomically.

## 10. Verdict and reasoning

**NO-GO — category `no_go` (decisive, verified).**
- **Numbers:** expected net now **$0.7775** = 1 USDT ($0.9988) - gas $0.2213; max live-liquidity-capped **$0.7775**; min capital **$0.2213** (fits $500); flashloan unnecessary; not loopable; maturity 0. Paper claim **$221.36** (0.149626622228254040 ETH) is gated by D1-ETH cash **8 wei**, unreachable profitably by self-supply (negative delta -321,495,291 wei).
- **Blocking facts:** (1) realized liquid profit < $5 threshold ($0.7775); (2) D1-ETH cash = 8 wei while seized claim = 0.1496266 ETH, so 99.99999999% of value is illiquid; (3) D1-USDT cash caps the only liquid borrow at 1 USDT; (4) self-supply trigger is circular and loses wei+gas; (5) other pools/siblings have no shortfall borrower with usable cETH.
- **What flips to GO:** (a) any third-party repayment/new supplier raises D1-ETH cash ≥ 149,626,622,228,254,040 wei -> net ~$221.14 (`executable_within_budget`, gas-only capital) or (b) D1-USDT cash rises enough that borrowing against the $221.36 collateral yields **≥ $5.22 net** (D1-USDT cash ≥ ~$6.0) while seize is unpaused -> `executable_within_budget`; or (c) a new shortfall borrower with cETH collateral appears in any unpaused pool that has liquid ETH cash ≥ ~$5 (currently none).
- **Residual caveats for parent:** the exploit itself is genuine/high-confidence and fork-proven; dossier's "≈$221.31 / 0.149626622228990381 ETH" is only a face-value/modeled figure, not live net. Verdict is NO-GO strictly on liquidity/economics, not on vulnerability.

## 11. Evidence index

| File | Contents |
|---|---|
| `evidence/live_state_26682631.json` | Raw JSON-RPC block header (hash `0x2e195cb5...a196`, ts 1797902687), eth_calls pinned at 26682631 for proxy/comptroller/D1 markets/victim/oracle, live gasPrice/head, liveness |
| `evidence/code_hashes.json` | Runtime code size/hash for proxy/impl/comptroller/impl/D1-ETH/D1-USDC/D1-USDT/victim + pool2-5 proxy/impl at pin |
| `evidence/source_NFTLiquidationG1.json`, `source_ComptrollerG3LiquidationMain.json`, `source_D1_ETH_cToken.json` | Verified Etherscan V2 source/ABI for deployed implementations |
| `evidence/fork_tests_26682631.log` | `forge test` output: exploit+borrow pass, redeem negative error 14/3, self-supply circular negative control |
| `evidence/broadcast_dryrun_preflight.log` | `./run.sh --dry-run` preflight-only log (block 26682670; same state, preflight lines + script trace) |
| `evidence/calculations.json` | Exact arithmetic: victim/seized cETH, claim wei/ETH/USD, gas estimate/price/cost, net now, gated paper value, self-supply delta |
| `evidence/sibling_checks.json` | Pools 1–5 proxies/impls/comptrollers/ETH cash/seize pause/Borrow-log borrower counts/shortfall + cETH collateral at pin |
| `evidence/exit_and_bridge_checks.json` | Same-chain treasury/no bridge; USDT exit pools/fees; CEX UNVERIFIED |
| `evidence/liveness.json` | Pin and post-check live heads (ETH 26682631 / latest observed 26682704; Gnosis 49912061 / 49912235 for shared check) |
| `evidence/unverified.md` | UNVERIFIED items: future third-party cash time (exact blocker), CEX route |

**UNVERIFIED blockers:** future D1-ETH third-party cash inflow timing/occurrence (exact blocker: no on-chain guarantee; cash 8 wei; self-supply circular). No other claim is unverified for the NO-GO verdict.
