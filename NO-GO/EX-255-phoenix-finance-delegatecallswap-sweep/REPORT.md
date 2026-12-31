# EX-255 — Phoenix Finance — Wanchain

**Verdict:** NO-GO · **Category:** no_go
**Confidence:** HIGH · **State checked at:** 2026-12-30T02:35:00Z / Wanchain block 47970077 (`0xd4aa660d...c598bc40`, timestamp 1798593140 = 2026-12-30T01:12:20Z)
**Dossier:** `extractables/executable_now/EX-255-phoenix-finance-delegatecallswap-sweep.md` · **Broadcast package:** `broadcast/`

## 0. TL;DR

The public, unauthenticated `leveragedPool.delegateCallSwap(bytes)` on Wanchain USDT-XRP pool
`0xF6A751...AC9A` and the public `buyHedge2` borrow-and-park path are still live at fresh pin **47970077**:
the XRP stakePool still holds exactly **4,000,000 raw XRP (4 XRP)** and the pool holds 3 raw USDT residual. A fresh
fork reproduces the exploit exactly: **+3,051,861 raw = 3.051861 USDT** gross (**$3.04883** at live USDT $0.9990),
in-chain net after gas **$3.0480**, and **all-in ETH-treasury net $2.2133** after WanBridge funding/return fees,
ETH gas and WanSwap conversion. This is below the **$5** GO floor by ~$2.79 even in-chain. The profit is one-shot
(capped by 4 XRP), not loopable, and Wanchain's only live bridge route (WanBridge) charges a 75 WAN (~$0.59)
network fee + 0.20 USDT minimum operation fee on return and is scheduled to cease functioning as early as
**2026-12-31**. All measurable sibling residuals across Wanchain/BSC/Polygon are dust except Polygon WBTC
0.00312547 WBTC (~$150) which is blocked by `SafeMath: subtraction overflow` in `buyPrices`/`getCurrentLeverageRate`.
**Expected net now = $2.2133; max profit = $2.2133; minimum all-in capital = $1.733.** NO-GO.

## 1. Dossier re-derivation against live state

- **Protocol/chain:** Phoenix Finance on Wanchain (chain id 888); pinned live block **47970077**, hash
  `0xd4aa660d3d8103b3c47d3e0c78ea6192e44475e27325e81313bbc5bec598bc40`, timestamp `1798593140`
  (2026-12-30T01:12:20Z). Dossier pin was block **47938000** (~32k blocks earlier; same state).
- **Deployed code and roles at fresh pin (`evidence/live_state_wanchain_pin47970077.json`):**
  - `leveragedPool` USDT-XRP proxy `0xF6A75197613193bc338A18B28dA3B2cC6dfFAC9A`: runtime 3,111 B, codehash
    `0x2a90186548e7e4bee8424378ed9b03f1312b66931ac7c127fcacadfc0938b6b2`; `implementation() =
    0x6aC13e0D9f354aC64ff4A2c2F8a419F5fc66F253` (impl codehash
    `0xed9dafc44bd0ce0ea6a30865484831e5c0f250cfb04cb678f45bd834e495db66`); `owner() =
    0x3D5BdB8c7A4f8fC044aAb414B38151e7E51feEB0` (leverageFactory); `version() = 7`.
  - `phxSwapLib` `0xc4f401899e3604f710ad5de81e1bafe17e77cf1f` (codehash `0x3771ebb0...a573348`), exposing
    `swap(address,address,address,uint256)`; used via `delegatecall` in the pool's storage/balance context.
  - XRP token `0xf665E0e3E75D16466345E1129530ec28839EfaEa` (wanXRP, 6 dp), XRP stakePool
    `0xb9B07131c806435F72250A4Ed6FB2DCE912b9Ec4` with `poolBalance() = 4,000,000` raw and `balanceOf(stakePool) =
    4,000,000` raw XRP. USDT `0x11e77E27Af5539872efEd10abaA0b408cfd9fBBD` (wanUSDT, 6 dp); pool USDT balance = **3 raw**.
  - `buyPrices() = (13,399,132,408, 91,743,118)` and `getCurrentLeverageRate() = 192,659,854` (non-reverting);
    `getHedgeInfo() = (XRP, stakePool, XRP_BEAR 0xCC6b..., 300,000,000, 91,743,119)`.
  - WanSwap router `0xeA300406FE2eED9CD2bF5c47D01BECa8Ad294Ec1`, WETH()/base `0xdabD997aE5E4799BE47d6E69D9431615CBa28f48`
    (WWAN, 18 dp); factory `0x1125C5F53C72eFd175753d427aA116B972Aa5537`.
- **Bug path (deployed code, unchanged):** `delegateCallSwap(bytes data)` is public and calls
  `phxSwapLib.delegatecall(data)` in the pool's context, reverting only on failure. `phxSwapLib.swap` spends tokens
  held by the delegated context (the pool) and sends output to `msg.sender` (attacker). Separately, public
  `buyHedge2(amount, minAmount, deadline, "")` borrows XRP from the hedge stakePool, swaps it to USDT inside the pool
  and leaves the USDT proceeds in the pool while attacker receives XRP_BEAR. Attacker then calls
  `delegateCallSwap(abi.encodeWithSignature("swap(address,address,address,uint256)", ROUTER, USDT, attackerToken,
  poolUsdtBalance))`, making the pool swap all its USDT for the attacker-controlled token; attacker dumps that token
  into their seeded pair to recover USDT + borrow proceeds. No role, signature, oracle, or timing gate.
- **Live state / fresh fork proof (`evidence/fork_freshpin_PhoenixWanExploit.log`, block 47970077):**
  `wan_spent_wei 250e18`; `usdt_from_wan_quote 1,951,078`; `usdt_start 1,951,078`; `usdt_after_seed 1,851,078`;
  `xrp_pool_balance 4,000,000`; `computed_usdt_input 1,523,249`; `usdt_spent_buyHedge2 1,523,249`;
  `proxy_usdt_after_buy 4,575,111`; `proxy_usdt_after_delegate 0`; `usdt_from_shit_dump 4,675,110`;
  `usdt_end 5,002,939`; **`usdt_profit 3,051,861` raw = 3.051861 USDT**; PASS gas 4,131,462. Our self-contained
  `PhoenixWanExploit` contract dry-run reproduces **3,051,861 raw USDT** in 5,362,815 gas including deployment
  (`evidence/broadcast_dryrun.log`).

### Difference table (dossier vs live/fresh)

| Item | Dossier said | Live/fresh observation | Difference |
|---|---|---|---|
| Pin block | 47938000 | fresh pin 47970077 (latest 47970439) | ~32k blocks later; same state |
| XRP stakePool / pool USDT | 4,000,000 raw XRP / 3 raw USDT | identical at block 47970077 | unchanged |
| WAN/USDT quote for 250 WAN | 2,084,275 raw (2.084275 USDT) | **1,951,078 raw** (1.951078 USDT) | WAN cheaper; starting USDT value −$0.133 |
| Fork profit | 3,245,652 raw = 3.245652 USDT ($3.24493) | **3,051,861 raw = 3.051861 USDT ($3.04883)** | −0.193791 USDT from WAN/USDT quote & XRP/WAN path at fresh pin |
| Gas | 4,131,462 gas × 21 gwei = 0.08676 WAN ($0.000723) | 4,131,462 gas at 18,729,661,264 wei = 0.07738 WAN ($0.000604); package deploy+attack 5,362,815 gas = 0.10044 WAN ($0.000784) | lower gas price; negligible |
| Net | +$3.24493 after gas, "no bridge" | in-chain **$3.0480**; all-in ETH treasury **$2.2133** (WanBridge 0.000012 ETH in, 75 WAN + 0.2 USDT out, ETH gas, 0.3% swap) | −$1.03 after real bridge/exit costs; still <$5 even before costs |
| Capital | 250 WAN (~$2.08) starting, recovered | minimum attack pull **1,623,249 raw USDT** (1.523249 buyHedge2 + 0.1 seed) + ~0.1 WAN gas; all-in funding **$1.733** | dust, well under $500 |
| Other chains | Polygon WBTC 0.00312547 WBTC (~$153) blocked; BSC/Wanchain dust | fresh Polygon 99925497 / BSC 142278934: same blockage/state; unblocked siblings total ~$0.12 dust | unchanged |

## 2. Cross-chain funding and repatriation (ETH treasury)

- **Gas token:** WAN on Wanchain (native, 18 dp); gas price 18,729,661,264 wei (~18.73 gwei) at pin. Attack needs
  ~0.10 WAN ($0.00078) for package gas; acquire by swapping ~0.01 USDT via WanSwap router (1 USDT ≈ 127.34 WAN).
- **ETH → Wanchain:** **WanBridge** live API (`bridge-api.wanchain.org`), pair **10 USDT ETH→WAN**: `networkFee =
  12,000,000,000,000 wei = 0.000012 ETH` (~$0.0185), `operationFee = 0`, `minQuota = 1 raw`, `maxQuota =
  187,193,708,027 raw` (187,193.708027 USDT). Lock Ethereum USDT `0xdAC17F958D2ee523a2206206994597C13D831ec7` to
  wanUSDT `0x11e77E27...fBBD` on Wanchain; ~minutes. No live aggregator supports chain 888: Relay returns HTTP 400
  `UNSUPPORTED_CHAIN` for 1→888; LI.FI allows 64 chains and excludes 888 (HTTP 400); Across excludes Wanchain.
  Fallback: CEX (Binance/OKX list WAN/USDT) with KYC and fixed withdrawal fee (not verified here).
- **Wanchain → Ethereum:** WanBridge pair **10 USDT WAN→ETH**: `networkFee = 75 WAN` (~$0.589 at on-chain router
  price $0.007805/WAN), `operationFee = 0.4%` with `minFeeLimit = 200,000 raw = 0.20 USDT`, `minQuota = 400,000 raw`,
  `maxQuota = 187,193.708027 USDT`. Burn wanUSDT → Ethereum USDT. **Timing risk:** Wanchain announced WanBridge
  (and XFlows/XPort) will cease functioning as early as **2026-12-31**; bridge nodes stop 2027-01-09; a dedicated
  unwrap portal stays up until 2027-06-30 (Wanchain Medium 2026-11-19 / gasfees.org 2026-12-16). Execute immediately.
- **All-in arithmetic (`evidence/calculations.json`):** fund **1.70 USDT** from Ethereum (networkFee $0.0185 +
  Ethereum approval/lock gas est. 200k × 47,046,871 wei = $0.0145). Attack pulls 1.623249 USDT, returns profit
  3.051861 USDT; end balance 4.751861 USDT. Swap 0.60 USDT → 76.3935 WAN, pay 75 WAN network fee (leaving 1.3935 WAN
  ~$0.0109), pay 0.20 USDT min op fee, bridge back **3.9488 USDT**. Net = 3.9488 − 1.70 − 0.0185 − 0.0145 − 0.000784
  − 0.0018 = **$2.2133**. Total fees ~$0.25 + ~$0.59 WAN network fee ≈ $0.84 of the $3.05 gross.
- **Exit DEX:** WanSwap USDT/WWAN pair `0x0a886Dc4d584d55E9A1FA7eB0821762296b4ec0E` reserves 17,120.76 USDT /
  2,186,926 WWAN (`getReserves` 17,120,762,876 / 2,186,926,128,757,765,817,971,668); XRP/WWAN pair `0x2A272a37...`
  and XRP/USDT pair `0x056fD9Ab...`; attacker SHIT/USDT pair is self-seeded 0.1 USDT + 0.001 SHIT and fully dumped
  back in fork (recovered 4,675,110 of 4,675,111 raw, 1 raw left). Size ~$3 → negligible price impact.

## 3. Private mempool / front-running

Wanchain (chain id 888) is an EVM L1 with no documented Flashbots/MEV-protected private relay; **no private mempool
exists**. Mitigation: submit the single atomic attack transaction (and optional deployment+approval sequence) to a
dedicated/validator RPC or your own node; the exploit is atomic and reverts on failure. Copycat risk: a searcher
seeing the tx can only race the same 4 XRP/~$3 sweep; size is dust, so ordering exposure is bounded (~$3 max lost
opportunity) and no funds are exposed to theft beyond gas if front-run (pool and stakePool state then drained, tx
reverts or yields dust). Do not split expensive approvals or leave funds in the deployed contract.

## 4. Flashloan feasibility

1. **Atomic flashloan of required asset (USDT):** required attack capital is **1.623249 USDT** (1.523249 USDT
   buyHedge2 input + 0.1 USDT SHIT seed; seed is recovered) + ~0.10 WAN gas (~$0.00078). Capital dust is ~$1.73
   all-in, **289× below the $500 budget**, and recovered in the same tx. Live lender check: canonical Aave V3 Pool
   `0x87870B...`, Balancer V2 Vault `0xBA1222...`, Morpho `0xBBBBB...`, Uniswap V3 Factory `0x1F9843...` all have
   **0 code** on Wanchain (`evidence/gas_prices_and_lenders.json`). WanSwap V2 USDT/WWAN pair `0x0a886Dc4...` has
   17,120.76 USDT reserve and UniswapV2-style flash-swap capability at 0.3% fee = **0.00487 USDT** for 1.623249 USDT
   (repay ~0.00487 USDT or WWAN equivalent), so a flash swap is technically feasible, but it is **unnecessary** and
   would reduce the already-below-$5 net by ~$0.005. `flashloan_feasible=false`, `flashloan_fee_usd=0`.
2. **Acquisition-only flashloan:** same — acquiring 1.623 USDT on a Wanchain flash swap is more complex than using
   $1.70 of own capital; fee reduces profit. Unnecessary.
3. **LP/receipt/PT token flashloan:** not applicable; no receipt/PT token is needed; XRP stakePool shares
   (PPT_XRP) are not used by the exploit. Could not help: the profit is capped by stakePool poolBalance, not capital.
4. **Flashloan + collateralized loop:** not applicable; one-shot borrow of 99.95% of 4 XRP stakePool; no loop or
   collateral market; a loop cannot increase the 4 XRP cap.
5. **Cross-chain/non-atomic variant:** not needed for funding; the only non-atomic dependency is getting USDT onto
   Wanchain via WanBridge (~minutes; networkFee 0.000012 ETH) — given exact capital $1.70 it is cheap and no
   alternative atomic cross-chain flashloan exists.
6. **Final determination:** unnecessary with exact numbers ($1.623249 USDT attack principal, $1.733 all-in capital
   << $500; flash fee 0). If capital were borrowed, WanSwap pair fee 0.00487 USDT reduces net to ~$2.21.

## 5. Minimum capital and loopability

- **All-in minimum capital:** **$1.733** = 1.70 USDT funding (attack needs 1.623249 USDT; 0.077 USDT buffer covers
  0.01 USDT → WAN gas swap) + WanBridge ETH→WAN networkFee 0.000012 ETH ($0.01849) + Ethereum approval+userLock gas
  ~200k × 47,046,871 wei ($0.01450). Attack principal is recovered in the same tx. Fits $500 with ~$498 headroom.
- **Loopability:** **not loopable** (`loopable=false`, `loops=0`). The single `buyHedge2` borrows 3,998,000 of the
  4,000,000 raw XRP (99.95%); subsequent `delegateCallSwap` sweeps the pool to 0 USDT; the remaining XRP liquidity is
  2,000 raw (0.002 XRP, ~$0.0015) and cannot fund a second meaningful borrow. No time-accruing/epoch/referral
  stream; no cumulative curve can exceed ~$3.05 gross (current state) or ~$2.21 all-in. To reach $5 net one would
  need the XRP stakePool balance to grow to ~7.7 XRP (1.9×) or XRP/WAN price to rise ~1.9×, neither permissionless
  now (XRP stakePool balance only grows via repayments/interest or external inflow).

## 6. Maximum profit and siblings

- **Maximum extracted now:** gross **3.051861 USDT = $3.04883**; in-chain net **$3.04805** after gas; all-in
  ETH-treasury **$2.2133** after WanBridge round-trip + swap. Capped by XRP stakePool 4,000,000 raw (borrow
  3,998,000 raw) plus 3 raw USDT pool residual; cannot optimize size higher without new stakePool liquidity.
- **Sibling table (fresh reads: Wanchain 47970077, Polygon 99925497, BSC 142278934; `evidence/live_state_wanchain_pin47970077.json`):**

| Target | Chain | Address / hedge stakePool | Live balance / state | Est. extractable | Status | Evidence |
|---|---|---|---|---|---|---|
| 0xF6A7 USDT-XRP pool | Wanchain | `0xF6A751...AC9A`, XRP stakePool `0xb9B0...bEc4` | 4,000,000 raw XRP + 3 raw USDT; buyPrices works | $3.0488 gross / $2.2133 all-in | live, fork PASS, <$5 | fresh fork |
| 0x63a7 USDT-WAN pool | Wanchain | `0x63a7a5...FF5b`, WAN stakePool `0x6f3049...4c2c` | 116.36 WAN (~$0.91) but `buyPrices`/`getCurrentLeverageRate` revert `SafeMath: subtraction overflow`; pool token balances 0 | $0 | blocked | fresh calls |
| 0xa4b3 USDT-WASP pool | Wanchain | `0xa4b3c3...6992`, WASP stakePool `0xe780...2704` | stakePool balance 0; buyPrices/levRate revert | $0 | empty/blocked | fresh calls |
| CollateralPool | Wanchain | `0xb41fb0...0f41` | 1,932.13 USDT but separate contract; code selectors 11 functions, **no `delegateCallSwap` (0x2a86b16e)** | $0 via this bug | different contract; no authless path found | fresh calls/selectors |
| 0xc4be USDT-BTCB / 0x66be USDT-BNB / 0x0b43 BUSD-CAKE / 0x186f BUSD-AXS / 0x7a7d BUSD-ADA | BSC | pools listed in live_state | 0xc4be/0x0b43/0x7a7d `buyPrices` revert; 0x66be works but BNB stakePool 0.0001948 BNB (~$0.086); 0x186f works but AXS stakePool 0 | ≤$0.10 | dust/blocked | fresh pin 142278934 |
| 0x4636 USDC-WBTC | Polygon | WBTC stakePool `0x694066...7ffb` | 312,547 raw = 0.00312547 WBTC (~$150.4) but `buyPrices`/`getCurrentLeverageRate` revert `SafeMath: subtraction overflow`; `buyHedge2` eth_call reverts; pool direct WBTC 55 raw | $0 current | blocked (admin/oracle state); would be big sibling if unblocked | fresh pin 99925497 |
| 0x65ba USDC-WETH / 0xfc42 USDT-AAVE/QUICK / 0x9c53 QUICK | Polygon | resp. hedge stakePools | 0x65ba works but WETH stakePool 0.0000179 WETH (~$0.028); 0xfc42 works but AAVE hedge stakePool 0; 0x9c53 reverts/empty | ≤$0.03 | dust | fresh pin 99925497 |
| Legacy V0.1 Ethereum | Ethereum | CollateralProxy `0x200818...`, MinePoolProxy `0x3fd16e...` | ownership renounced; value paths revert (dossier `legacy_audit.json`) | $0 | stranded | dossier evidence (not re-forked) |

- **Overlap/duplicates (`evidence/overlap_check.json`):** EX-255 is the only Phoenix Finance Wanchain dossier in
  `pocs/INDEX.csv`; EX-73 Phoenix Ergo and EX-211 BlazePhoenix are unrelated protocols; no prior execution report
  covers `0xF6A751...`. No duplicate GO.

## 7. Timing, locks and maturity

- **Lock:** none; atomic within one tx. `maturity_days=0`, `maturity_date=""`.
- **Gate:** none for the exploit (permissionless `buyHedge2` + `delegateCallSwap`; no oracle/signature/role; no
  waiting). The only timing constraint is the **WanBridge shutdown** (ceases as early as 2026-12-31; nodes stop
  2027-01-09; unwrap portal to 2027-06-30), so any execution/repatriation must happen immediately.
- **Dated execution calendar:** T0 = 2026-12-30T02:35Z (pin) → fund 1.70 USDT on Wanchain via WanBridge pair 10
  (~minutes; networkFee 0.000012 ETH) → same block/next block: deploy `PhoenixWanExploit` + approve USDT + `attack()`
  (atomic; ~5.36M gas) → immediately swap 0.60 USDT → WAN on WanSwap (~seconds) → WanBridge burn pair 10
  wanUSDT→Ethereum USDT (75 WAN networkFee + 0.20 USDT opFee; minutes–hours) → Ethereum USDT received; if delayed
  past shutdown, use portal before 2027-06-30 or CEX fallback.

## 8. Risk assessment

| Risk | Likelihood | Impact | Mitigation | Residual |
|---|---|---|---|---|
| Smart contract (pool/proxy upgrade, guard, revert) | L | H | Verified proxy codehash 3,111 B, impl `0x6aC13e...`, version 7, owner leverageFactory; preflight checks state; atomic revert | L (owner can upgrade, but unchanged since 2023 exploit; no pause) |
| Market (WAN/XRP/USDT price, DEX slippage/liquidity) | M | M | Size ~$3 vs 17,120 USDT WanSwap pair; fork executes exact route; WAN/XRP moves change profit ~1:1 and already <$5 | M (profit floor failed; price moves can only make it worse/better slightly) |
| Execution (gas/RPC/nonce/approval/failed seed) | L | L | Dry-run default; preflight chain/code/state; single atomic tx; low Wanchain gas (~$0.0008) | L |
| MEV/front-running (copycat steals same 4 XRP sweep) | M | L | Single atomic tx to dedicated/validator RPC; no public pending mempool; copycat can only capture same ~$3 residual | L |
| Bridge (WanBridge retirement 2026-12-31; 75 WAN + 0.20 USDT fees; counterparty) | H | M | Execute immediately; live API fees verified; fallback CEX WAN/USDT (KYC) or unwrap portal until 2027-06-30; keep funding small | H-M (bridge is time-critical; fees ~$0.84 erode ~27% of gross) |
| Regulatory/legal (sanctions/KYC/token status) | L | L | Permissionless DeFi calls; no mixer/allowlist; comply with local law; CEX fallback requires KYC | L |
| Counterparty/admin (Phoenix owner, WanBridge bridge nodes, WanSwap) | M | M | No admin dependency for exploit; WanBridge node shutdown is announced; keep exposure <$2.5 and bridge out promptly | M |

- **Worst-case loss:** if the attack tx reverts, only gas (~$0.0008; deploy approve ~$0.015 Ethereum gas for funding
  if done). If the attacker funds 1.70 USDT (~$1.73 all-in) and the exploit or return bridge fails, up to ~$4.75
  (principal + profit) is stuck on Wanchain; if WanBridge nodes stop, only the delayed unwrap portal/CEX path remains.
  Relative to $2.21 upside, bridge shutdown/counterparty risk is material.

## 9. Execution package

- **Files:** `broadcast/src/PhoenixWanExploit.sol` (self-contained atomic attack contract with `quoteRequired()` and
  `attack(minProfitRaw)`), `test/ForkDryRun.t.sol` (fresh-pin fork dry-run asserting 3,051,861 raw profit),
  `script/PhoenixWanExecute.s.sol` (guarded preflight; dry-run by default; broadcast requires confirmation+key),
  `run.sh`, `submit.sh`, `tx_unsigned.json` (illustrative `delegateCallSwap` template), `README.md`, `foundry.toml`.
- **Exact commands:** see `broadcast/README.md`. Dry-run: `RPC_URL=https://gwan-ssl.wandevs.org:56891 bash run.sh`;
  guarded script dry-run: `forge script script/PhoenixWanExecute.s.sol:PhoenixWanExecute --rpc-url "$RPC_URL" -vv`.
  Broadcast requires `CONFIRM_BROADCAST=YES_EX255_NO_GO` + `PRIVATE_KEY` env + sender ≥1,623,249 raw USDT + ≥0.1 WAN.
- **Expected output (dry-run):** preflight chain 888, impl/version/code size, XRP stakePool 4,000,000, pool USDT 3;
  fork test PASS logs `amountUsdt 1523249`, `totalPulled 1623249`, `usdt_profit_fork 3051861`, `usdt_profit_delta
  3051861`; guard script dry-run logs NO-GO and no tx sent.
- **Abort conditions:** wrong chain id; code size/impl/version changed; XRP stakePool balance ≠4,000,000 or pool USDT
  ≠3; sender USDT <1,623,249 raw or WAN <0.1 on broadcast; quote `totalPulled` exceeds allowance/balance; profit
  below `MIN_PROFIT_RAW`; any revert unwinds atomically.
- **Private mempool:** no private mempool on Wanchain; submit single atomic tx via dedicated/validator RPC; no public
  pending pool.
- **Rollback/exit:** if `attack()` reverts, only gas spent; deployed contract holds no funds. If success, caller receives
  USDT; swap 0.60 USDT→WAN and bridge back immediately via WanBridge pair 10; if bridge unavailable, CEX WAN/USDT or
  delayed unwrap portal. **Do not expect profit:** all-in $2.21 < $5.

## 10. Verdict and reasoning

**NO-GO (`no_go`)**, confidence **HIGH**.

- **Decisive blocker:** profit is below the mandatory $5 GO floor at every stage. Fresh fork gross is **3.051861
  USDT = $3.04883**; in-chain net after gas is **$3.04805**; all-in outside ETH treasury after live WanBridge +
  WanSwap costs is **$2.2133**. Even the entire 4 XRP stakePool + 3 raw residual cannot yield $5 without ~1.9× more
  XRP liquidity/value. The exploit is one-shot, not loopable, and no permissionless mechanism grows the stakePool.
- **Secondary blocker:** WanBridge is the only live bridge route for chain 888 and retires as early as **2026-12-31**
  with a 75 WAN (~$0.59) + 0.20 USDT fee on return; Relay/LI.FI/Across do not support Wanchain. This adds timing
  and counterparty risk for a sub-$5 profit.
- **What would change the verdict:** XRP stakePool liquidity grows to **≥ ~7.7 XRP** (or equivalent XRP price /
  additional hedge pools with open `buyPrices` across Wanchain/BSC/Polygon), or Polygon WBTC 0.00312547 WBTC (~$150)
  becomes borrowable if the `SafeMath: subtraction overflow` in `buyPrices`/`getCurrentLeverageRate` is fixed by a
  protocol/oracle update (not permissionless). Combined with a working low-cost bridge, that could become
  `executable_within_budget` (capital <$500).
- **Residual caveats for parent:** dossier marked this EXTRACTABLE HIGH; it is live and fork-verified, but the
  dossier's $3.25 headline already excluded bridge/exit costs and is below $5 even before those costs. WanBridge
  shutdown is a hard timing risk.

## 11. Evidence index

- `evidence/live_state_wanchain_pin47970077.json` — raw block header, code/impl/owner/version, balances, router
  quotes, pair reserves, Wanchain/BSC/Polygon sibling reads, CollateralPool check.
- `evidence/fork_freshpin_PhoenixWanExploit.log` + `evidence/fork_PhoenixWanExploit.t.sol` — fresh-pin fork proof.
- `evidence/broadcast_dryrun.log`, `guard_dryrun.log`, `runsh_dryrun.log` — package dry-run outputs (profit 3,051,861).
- `evidence/calculations.json` — full arithmetic (profit raw, gas, min capital, WanBridge quotes, exit, all-in net).
- `evidence/bridge_quotes.json` — live WanBridge quotaAndFee responses (pairs 1, 2, 10) + Relay/LI.FI unsupported +
  shutdown notice + CEX fallback.
- `evidence/prices_defillama.json`, `gas_prices_and_lenders.json`, `overlap_check.json`.
- Pinned blocks: Wanchain 47970077; Polygon 99925497; BSC 142278934; Ethereum 26740042 (gas quote).
- **UNVERIFIED:** WanBridge userLock/userBurn execution and confirmation time were not executed (API quotes live only);
  CEX withdrawal fees/routes not tested; legacy Ethereum V0.1 stranded paths not re-forked; Polygon WBTC unblocking
  condition requires admin/oracle change not available to attacker; 0x63a7/0xa4b3 reverts could theoretically clear
  with state changes but not permissionlessly manufacturable (no user action found).
