# EX-133 — Doppi Finance — BSC

**Verdict:** NO-GO · **Category:** no_go
**Confidence:** HIGH · **State checked at:** 2026-12-24T19:52:53Z (BSC block 141,275,895, hash `0x699876749b2003bbee2337dda95cfa77d771edc71b8529fa57f059286562c58d`, timestamp 1798141973)
**Dossier:** `extractables/executable_now/EX-133-doppi-finance-lp-oracle-basis.md` · **Broadcast package:** `broadcast/`

## 0. TL;DR

DoppiLiquidity `0x9CaA…` is still a live ERC-4626-style two-asset LP that values BTCB with Chainlink BTC/USD while redemption hands out raw BTCB that can be sold on Pancake V3. At fresh pin **141,275,895** the LP holds **260.450759 USDT + 0.009937168857874832 BTCB**; oracle **$48,331.13/BTC** vs Pancake V3 effective **$48,339.32/BTC** (1.695 bps premium). The entire LP BTCB basis is only **$0.08143 gross** theoretically. Fresh fork simulation: D=1,000 USDT gross **$0.038770**, gas **$0.030623**, net **$0.008147**; at the **$500 wallet budget (D=500)** net is **−$0.001536**; at D=1,000,000 USDT max observed gross $0.062071, gas $0.030620, on-chain net **$0.031451**. Aave V3 flashloan at 5 bps costs $0.50 per 1,000 USDT (> gross) and fork-tested to **−$0.46123**; Balancer V2 has zero USDT liquidity (500,461 wei). deBridge round-trip fixed fees (0.001 ETH + 0.005 BNB + ~8 bps ≈ $4.25+) exceed the total ceiling. **NO-GO: gross ceiling $0.0814 < $5, net negative at $500, and all-in cross-chain net negative at every size.**

## 1. Dossier re-derivation against live state

**Deployed code and config (fresh pin 141,275,895):**
- `DoppiLiquidity` LP `0x9CaA7f14aafC28Ab6e3e2b47362211c1862D30C6`: runtime 17,711 bytes,
  codehash `0x46377a8104bca29ae324bf3bba732c3c285ef3fcfff24761759aeb796a9590b7` — identical
  to the dossier pin 140,980,329 hash recorded in `recon/doppi_pinned_state.json`.
- `DoppiLiquidityRouter` `0xE3aA45a906e19Ca2cE501eb6932f45832d30fc81`: 5,568 bytes,
  codehash `0x120dba3670dd6cf5e2d4b1131bc0b9ae2fdf3043fda8846484106af6b8f1b0c8` — unchanged.
- Verified source (Etherscan V2 BSC, solc 0.8.26): `assetRatio()` splits shares by
  `assetB.balanceOf(LP)*price/decimals`; `totalAssetsInAssetA()` = USDT + BTCB*price/1e8,
  where `price = DALiquidityLib.getPriceWithFallback(chainLinkFeed, v3Pool, twapDuration,
  maxDelay)` (Chainlink BTC/USD `0x264990fbd0A4796A3E3d8E37C4d5F87a3aCa5Ebf`).
  Router `deposit(USDT,D)` mints shares via `EntryPointAssetA` ERC-7575 math
  `shares = D*(totalSupply+1)/(totalAssetsInAssetA+1)`; `redeem(shares)` splits shares by
  `assetRatio()` and calls `EntryPointAssetA/B.redeem`, receiving pro-rata raw USDT/BTCB.
- Live reads at pin: `paused()=false`, `entryPointsLocked()=true`, `getPrice()=4833113000000`
  (8 dec = $48,331.13), feed `updatedAt=1798141943` (30 s before pin). LP USDT
  `260450758769828071863`, LP BTCB `9937168857874832`, `totalSupply=802332528673122003624`,
  `totalAssetsInAssetA=740725358671728100983`, `assetRatio` A=0.3516158259207832342654363 /
  B=0.6483841740792167657345637.
- **Bug path still reachable:** approvals to router are made inside the router call flow;
  the fork PoC at current block executes deposit→redeem→Pancake swap with no role/signature/
  allowlist gate. The path is live but economically dust/negative.

**Live difference table (dossier said X at block 140,980,329; live is Y at block 141,275,895; difference):**

| Item | Dossier (140,980,329) | Fresh live (141,275,895) | Difference |
|---|---:|---:|---|
| LP USDT | 260.482002554360962941 | 260.450758769828071863 | −0.03124 USDT (small flow) |
| LP BTCB | 0.009937568684744367 | 0.009937168857874832 | −3.998e-7 BTC (0.004%) |
| Oracle BTC/USD | 47,145.33310076 | 48,331.13 | +$1,185.80 (+2.52%) |
| PCS DEX effective vs oracle | ~47,192.57 vs 47,145.33 (~9.98 bps) | 48,339.3248 vs 48,331.13 (**1.695 bps**) | basis collapsed 83% |
| Theoretical gross ceiling | ~$0.4694 | **$0.08143** | 5.76× lower |
| Fork D=1,000 gross / net | 0.271515 / +$0.242402 | 0.038770 / **+$0.008147** | 27× lower net |
| Dossier "max D=100,000 ≈0.4611 USDT" | 0.4611469 | fork D=100,000 gross 0.061743, net 0.031120 | 7.5× lower gross |
| Older generations "only dust/100 USDT" | dust/100 USDT | old LP4 `0x2Deb…` has 0.03178 total assets; LP1 `0x3Df1…` 100 USDT (0 BTCB); LP6 `0x58c0…` 0.000218 USDT (0 BTCB); other value holders `0xa50e…/0xafb6…/0xe661…` are 45-byte EIP-1167 **DoppiGridTrader/DoppiSimpleTrader** clones (not LP shares, no `getPrice/totalSupply`) | dossier characterization imprecise; still no additional LP basis value |

**Dossier errors/limits reconciled:** (1) The dossier's headline profit $0.2424 at D=1,000
was true only at its pin; at fresh pin it is $0.008147, and a later live dry-run at block
141,287,846 (oracle updated to $48,424.5047, quoter output 481.140856 USDT for LP BTCB;
evidence `ex133_live_dryrun_trace.log`) returned `profitUSDT=0` (end balance 999.969595
USDT < 1,000 start before gas) — the basis flipped negative intraday. (2) The dossier's claim "older generations hold only dust / 100
USDT" misses three `DoppiGridTrader`/`DoppiSimpleTrader` clones holding ~1.37 BTCB +
~$721 USDT, but their Etherscan contract names and reverted `totalSupply/getPrice` prove
they are trading bots, not LP share tokens with this redemption defect. (3) The dossier's
net $0.242 is not net of cross-chain funding/repatriation (not included at all).

## 2. Cross-chain funding and repatriation (ETH treasury)

- **ETH → BSC (profit/principal asset USDT + gas BNB):**
  - Primary: **deBridge DLN** DlnSource `0xeF4fB24aD0916217251F553c0596F8Edc630EB66` (same
    address Ethereum/BSC; live code verified). On-chain reads at Ethereum block 26702753:
    `globalFixedNativeFee()=1000000000000000` (0.001 ETH = **$1.5369** at Chainlink
    ETH/USD $1,536.8842), `globalTransferFeeBps()=4`; BSC read: fixed fee
    `5000000000000000` (0.005 BNB = **$2.2857** at BNB/USD $457.141), transfer 4 bps.
    Add solver margin ~4 bps (docs), total variable ~8 bps; time ~minutes; flat fee paid
    in source native token + 4 bps in input token; no protocol minimum but fixed fee makes
    <$100 uneconomic; failure modes: solver unfilled/cancelled refund, oracle/relayer
    delay; fallback: Stargate V2 or CEX.
  - Gas token BNB: bridge ETH→BNB via deBridge (same fixed fee $1.537 + 8 bps) or swap
    USDT→WBNB on Pancake V3 USDT/WBNB 500 pool `0x36696169c63e42cd08ce11f5deebbcebae652050`
    (live, verified) then unwrap; minimum BNB for ~1.3M gas at 0.05 gwei ≈ 0.000067 BNB
    ($0.0306). Fallback: Binance CEX withdrawal/BNB purchase.
  - Fallback bridge: **Stargate V2 BSC USDT pool** `0x138EB30f73BC423c6455C53df6D89CB01d9eBc63`
    (token USDT live-verified; USDT balance **2,466,771.996** at pin; fee typically
    ~0.06% + LayerZero native fee; exact quote UNVERIFIED due LiFi rate limit). Another
    fallback: CEX (Binance ETH/USDT→BSC) with KYC/counterparty risk.
- **BSC → ETH (repatriation):** swap profit USDT→WETH/ETH on Pancake V3 (USDT/WBNB pool
  exists; if profit swapped to ETH/BTCB first) → deBridge BSC→Ethereum order (flat 0.005
  BNB = $2.2857 + 4 bps + ~4 bps solver margin + Ethereum gas; ~minutes). Fallback:
  Stargate BSC USDT pool → Ethereum, or CEX BSC USDT withdrawal to Ethereum (fixed fee +
  KYC). Failure modes: solver delay/refund, wrapped-asset bridge risk, gas spike.
- **Net repatriated value:** Fixed round trip = $1.5369 + $2.2857 = **$3.8226** plus
  ~8 bps each way. Even the theoretical maximum gross $0.0814 (or fork max net $0.03145
  on-chain at $1M) is less than $3.82. At D=500, on-chain net is −$0.0015 before bridge.
  Therefore **all-in net at ETH treasury is negative for every size; expected net now = $0.**

## 3. Private mempool / front-running

- **BSC has no canonical private mempool.** Flashbots Protect and MEV Blocker are
  Ethereum-mainnet services and are not available on BSC. BSC public RPCs expose pending
  transactions to validators/builders; ordering can be reordered.
- Route: credentialed **bloXroute BSC private tx (`blxr_tx`)** or a trusted validator/own
  BSC full node; otherwise submit a single atomic executor transaction (one contract doing
  deposit→getWithdrawableAmount/redeem→Pancake swap) via direct RPC with low priority fee.
  The supplied broadcast script sends sequential EOA transactions, so it is non-atomic and
  visible between txs.
- Copycat analysis: a searcher seeing `deposit(USDT,1000e18)` could copy the round trip
  with higher gas and take the remaining LP basis (bounded ≤$0.0814). The copycat cannot
  steal principal: deposit mints shares to our address; only our address can redeem them.
  Worst case for us is wasted gas (~$0.03) plus any slippage if we complete after basis
  flips (observed negative ~−$0.058 on 1,000 USDT at a later block). Rational MEV theft is
  ≤$0.08, trivial.

## 4. Flashloan feasibility — hypotheses tested

1. **Atomic flashloan of required asset (USDT):**
   - **Aave V3 Pool BSC** `0x6807dc923806fE8Fd134338EABCA509979a7e0cB`, USDT aToken
     `0xa9251ca9DE909CB71783723713B21E4233fbf1B1`: live USDT balance **26,437,936.955723**,
     `FLASHLOAN_PREMIUM_TOTAL()=5` (5 bps). Fork-tested `flashLoanSimple(USDT, 1,000 USDT)`
     with full deposit→redeem→Pancake swap inside `executeOperation`: gross basis
     **0.0387699 USDT**, premium **0.500000 USDT**, end balance 0.538770 vs 1.000000 start
     (with 1 USDT buffer) => **net −$0.461230**. At D=1,000,000 fee = $500 vs gross $0.062.
     Repayment = amount + 5 bps via `transferFrom`/approval to Pool. Technically feasible,
     **economically impossible**.
   - **Balancer V2 Vault** `0xBA12222222228d8Ba445958a75a0704d566BF2C8`: code live, fee
     collector `getFlashLoanFeePercentage()=0` (zero fee), but Vault USDT balance =
     **500,461 wei = 0.000000000000500461 USDT** at pin — insufficient for any deposit.
   - **Pancake V3 USDT/BTCB pool** `0x46Cf1cF8c69595804ba91dFdd8d6b960c9B0a7C4`: USDT
     balance 2,268,212.88, BTCB balance 0.22663565; pool fee 500 = **5 bps**; `flash()`
     repayment = amount + 5 bps, identical to Aave => fee $0.50 per 1,000 > gross $0.0388.
   - Other potential BSC lenders (DODO/Venus/DEX flash swaps) not individually scanned
     (UNVERIFIED), but even a hypothetical unlimited zero-fee lender cannot exceed the
     **$0.0814 theoretical gross ceiling** and **$0.0621 fork max**, so cannot reach $5.
2. **Acquisition-only flashloan:** borrowing USDT solely to acquire/deposit LP shares is
   the same atomic path; fee drag and $0.0814 ceiling apply. Infeasible economically.
3. **LP/receipt/PT token flashloan:** DoppiLiquidity LP token has no lending market or
   AMM pool found; no PT/receipt token. Holding/borrowing LP shares only returns the
   pro-rata assets already backing them; no oracle basis gain without new USDT deposit.
4. **Flashloan + collateralized loop:** no lending market accepts Doppi LP shares as
   collateral (no venue); even repeated deposit/redeem loops consume the LP BTCB basis
   and total capture is capped at $0.0814 gross. Not feasible.
5. **Cross-chain / non-atomic variant:** path is single-chain BSC and atomic within one tx;
   cross-chain funding adds ≥$3.82 fixed cost, so non-atomic/cross-chain only worsens it.
6. **Final determination:** **economically impossible flashloan** (technically Aave V3
   works on fork with 5 bps fee but loses −$0.46123 on 1,000 USDT; Balancer zero-fee has
   no liquidity; Pancake V3 5 bps loses). Recorded in `verdict.json`:
   `flashloan_feasible=false`, provider string documents Aave/Balancer/Pancake numbers,
   `flashloan_fee_usd=0.5` (fork-tested 1,000 USDT Aave example; scales 5 bps).

## 5. Minimum capital and loopability

- **All-in minimum capital:** at $500 budget (D=500 USDT), gross 0.028070, gas 0.029606,
  on-chain net **−$0.001536** (negative). On-chain break-even needs D≈586 USDT deposit
  (interpolated from fork D=500/1,000; overhead 50k gas included). Adding deBridge funding
  of principal+BNB from ETH: flat $1.5369 + ~8 bps ($0.469 on $586) ≈ $2.006; signer gas
  ~$0.031; minimum ≈ **$588.04**. This exceeds the $500 budget by **$88.04**; but even at
  $588 the on-chain net is ~$0 and after round-trip bridge ($3.82 fixed + bps) the all-in
  net is about −$3.8, so capital is not the binding blocker — total value is.
- **Loopability:** **not economically loopable** (`loopable=false`, `loops=0`). One call
  deposits and up to 6 `redeem` iterations are needed only because
  `getWithdrawableAmount` capacity-caps each redeem; that is not repeated profit. Each full
  round trip permanently removes BTCB from the LP (replaces with USDT), decaying the basis
  inventory; cumulative gross across all possible loops is capped by the LP's 0.009937
  BTCB basis = **$0.0814**, and after the first loop the LP has almost no BTCB. Stop
  condition: any loop where DEX sale proceeds ≤ oracle value + gas + flash fee, which
  occurs immediately at $500 budget (negative) and after one max-size pass.

## 6. Maximum profit and siblings

- **Live optimized size:** fork table below (gas @0.05 gwei, BNB $457.141, `D` raw USDT):

| D (USDT) | Gross USDT | Gas USD | Net USDT | Note |
|---:|---:|---:|---:|---|
| 500 | 0.028070 | 0.029606 | **−0.001536** | $500 budget, net negative |
| 1,000 | 0.038770 | 0.030623 | +0.008147 | dossier's PoC size, now 27× lower |
| 10,000 | 0.058636 | 0.030623 | +0.028013 | |
| 100,000 | 0.061743 | 0.030623 | +0.031120 | |
| 1,000,000 | 0.062071 | 0.030620 | **+0.031451** | max fork-observed; Aave fee $500 |

  Theoretical ceiling (all LP BTCB swapped at live quoter effective price $48,339.3248)
  = 0.009937168857874832 × (48,339.3248 − 48,331.13) = **$0.081433**. Fork max is $0.062071
  because redeeming 99.3% of shares leaves 0.07% LP shares and actual swap price impact/fee
  yields effective $48,337.38. **Max net on-chain after gas = $0.03145**; all-in after
  bridge = negative. `verdict.json max_profit_usd=0.0315` (best-case on-chain net before
  cross-chain costs; gross ceiling $0.0814).
- **Sibling table:**

| Target | Chain | Address | TVL / liquidity | Est. extractable | Status | Evidence |
|---|---|---|---|---:|---|---|
| DoppiLiquidity LP4 (live) | BSC | `0x9CaA…30C6` | 260.45 USDT + 0.009937 BTCB (~$740) | $0.0315 max net on-chain; ceiling $0.0814 gross | live, vulnerable, uneconomic | `ex133_rpc_reads.json`, fork log |
| Old Doppi LP4-gen `0x2Deb…3Bcd` | BSC | `0x2Deb22F6fCfE371c5024b52045850d9B32d33Bcd` | 0.02719 USDT + 9.50e-8 BTCB (~$0.0318) | <$0.000001 | live code 16,022, tiny; no value | `ex133_rpc_reads.json` old probes |
| Old LP `0x3Df1…7CDE` | BSC | `0x3Df1Eb646f4B39441d73AdbFE6e14710f5877CDE` | 100 USDT, 0 BTCB | $0 | stale-liability historical LP, no BTCB basis | old probes |
| Old LP `0x58c0…F816` | BSC | `0x58c0aa2b2a2801a4F03917de9b31ac5a959CF816` | 0.000218 USDT, 0 BTCB | $0 | no BTCB basis | old probes |
| `DoppiGridTrader` clones `0xafb6…`, `0xa50e…`, `0xe661…` | BSC | 45-byte EIP-1167 proxies | hold ~$721 USDT + ~0.0283 BTCB combined | N/A | Not LP shares (Etherscan names DoppiGridTrader/DoppiSimpleTrader; `getPrice/totalSupply` revert) | `ex133_rpc_reads.json` |
| Other chains | — | — | Protocol deployed only on BSC per `addresses/doppi-finance.json` (`chains_covered: ["binance"]`) | — | no cross-chain sibling | addresses metadata |

- **Total cap:** LP BTCB inventory (0.009937 BTC) × live basis (1.695 bps) and exit depth
  (Pancake V3 BTCB/USDT pool USDT balance 2.268M, BTCB 0.2266; price impact on 0.01 BTC
  minimal). Real exit exists and is deep, but basis is 60× too small for $5.
- **Duplicate/overlap check:** `pocs/INDEX.csv` (223 dossiers) shows only EX-133 for Doppi;
  no EX-01…EX-83 report mentions Doppi Finance; no overlap with another EX finding.

## 7. Timing, locks and maturity

- **No lock/maturity** (`maturity_days=0`, `maturity_date=""`). Campaign path is
  single-transaction/permissionless; no epoch/vote/queue.
- **Gate = Chainlink oracle vs Pancake V3 price.** Live Chainlink BTC/USD updated 30 s
  before pin; basis exists only while PCS effective price > oracle + gas/fees. Next update
  can close or invert it: later dry-run at block 141,287,846 (oracle $48,424.5047) produced
  `profitUSDT=0` (end 999.969595 USDT, loss ~0.0304 USDT before gas; `evidence/ex133_live_dryrun_trace.log`), confirming the basis can vanish within
  blocks. It cannot be manufactured permissionlessly at scale without moving the tiny LP
  or the deep PCS pool; no unprivileged trigger exists.
- **Dated calendar:** T0 = fresh block 141,275,895 (2026-12-24T19:52:53Z) → monitor
  Chainlink/PCS basis → if basis > fees deposit/redeem/swap same/window → swap received
  BTCB on Pancake V3 → repatriate USDT via deBridge/Stargate (fixed $3.82 round trip) →
  no maturity wait. Because fixed costs > ceiling, no calendar yields positive all-in net.

## 8. Risk assessment

| Risk | Likelihood | Impact | Mitigation | Residual |
|---|---|---|---|---|
| Smart contract: LP/router upgraded or paused; hidden guard | L | H | Preflight codehash LP `0x46377a81…`/router `0x120dba36…`, `paused=false`, `entryPointsLocked=true`; abort on mismatch | Admin owner `0xDF13…` can pause/upgrade; no admin risk to a tiny no-go action |
| Smart contract: `getWithdrawableAmount` capacity cap leaves unredeemed shares; redeem reverts | M | M | Fork loop up to 6 using maxWithdrawable; held shares can be redeemed later; script checks state | Residual leftover LP shares worth dust; gas only |
| Oracle/market: Chainlink updates/reverts, PCS price moves, basis flips negative | H | H | Live quote+oracle preflight; dry-run at later block showed profit 0; do not broadcast at negative basis | Basis can vanish intra-block / between preflight and tx; fixed costs already kill economics |
| Market/liquidity: BTCB/USDT exit slippage/fee; pool imbalance | L | L | PCS pool has 2.268M USDT / 0.2266 BTCB; quote exact; fee 5 bps modeled | Slippage on 0.01 BTC negligible; pool price can gap |
| Execution: gas spike, RPC failure, nonce/ordering, multi-tx partial failure | M | L | Preflight gas price; dry-run; rollback by redeem LP shares; use atomic executor if ever attempted | If deposit lands and swap fails, hold LP shares/USDT+BTCB, cost gas |
| MEV/front-running: copycat on public BSC mempool; validator reorder | M | L | Private bloXroute/own node or atomic executor; max theft bounded $0.0814 | No canonical BSC private mempool; copycat can take dust basis |
| Bridge: deBridge solver delay/refund, Stargate/LayerZero message failure, wrapped-asset risk | M | M | Use on-chain fixed fee awareness; fallback Stargate/Centralized exchange; split small amounts | Round-trip fixed cost $3.82+ >> profit; funds can delay |
| Regulatory/legal: token classification, sanctions/KYC on CEX off-ramp | L | M | Self-custody/DEX route; lawful jurisdiction; no CEX needed if DEX-only | CEX fallback could require KYC; tiny size |
| Counterparty/admin: Doppi owner pause/upgrade, feed owner | L | M | Codehash/config checks; do not pre-approve beyond exact amount | LP admin can pause/upgrade; no lock |
| Token behavior: USDT fee/blacklist; BTCB canonical Binance-pegged; non-standard returns | L | M | Use canonical BSC USDT/BTCB; allow balance-delta accounting; approve max only to known routers | Blacklist/freeze risk on USDT if sanctioned address (unlikely) |
| Flashloan/liquidity: Aave fee 5 bps, Balancer zero liquidity | H | M | Fork proof and live balances | Flashloan worsens loss; no zero-fee liquidity |
| Worst-case loss (attempt at D=1,000): principal ~$1,000 + gas ~$0.03 + bridge ~$2.34 instead of profit; principal remains redeemable from LP in USDT/BTCB so max loss is gas+swap/bridge/slippage, not 100% | M | M | Do not broadcast; cap size; redeem rollback | If LP paused mid-flow, redemption could wait; principal exposed to LP solvency (~$740 TVL) |

## 9. Execution package

- `broadcast/script/EX133DoppiBasis.s.sol` — no-dependency Foundry script; `DRY_RUN=1`
  (default) pranks USDT from Pancake V3 pool only for local fork funding, executes
  deposit→getWithdrawableAmount/redeem loop→Pancake `exactInputSingle` and emits `BasisRun`;
  `DRY_RUN=0` uses `vm.startBroadcast(PRIVATE_KEY)`, signer must hold `DEPOSIT_USDT` USDT
  and BNB. `broadcast/run.sh` preflights chain id 56, codehashes, paused/entry lock, reads
  live LP/oracle/pool/gas, gates broadcast behind `CONFIRM_BROADCAST=YES_I_UNDERSTAND` and
  `ACKNOWLEDGE_NO_GO=YES_I_UNDERSTAND_MAX_BASIS_0_08_USD`. `broadcast/submit.sh` wrapper.
  `broadcast/tx.json` unsigned example calldata. `broadcast/foundry.toml` solc 0.8.26,
  via_ir, optimizer 200. `broadcast/README.md` full commands/addresses/abort/rollback.
- **Exact commands (from `broadcast/`):**
  ```bash
  export RPC_URL="<bsc-mainnet-rpc>"
  ./run.sh --dry-run
  # broadcast NOT RECOMMENDED: export PRIVATE_KEY, CONFIRM_BROADCAST=YES_I_UNDERSTAND,
  # ACKNOWLEDGE_NO_GO=YES_I_UNDERSTAND_MAX_BASIS_0_08_USD; ./run.sh --broadcast
  ```
- **Preflight / expected output:** prints `chain_id=56`, block, `paused=false`,
  `entryPointsLocked=true`, oracle/LP/USDT/BTCB/pool/quote, then `Script ran successfully`
  and `DRY-RUN complete. No transaction broadcast.` (Evidence log: `evidence/ex133_broadcast_dryrun.log`.)
- **Simulation evidence:** fresh pinned fork tests `evidence/ex133_fork_test_source.sol`
  and `evidence/ex133_fork_test.log` (7/7 tests pass: D=500/1k/10k/100k/1M, no-swap negative
  control, Aave flashloan negative). Broadcast dry-run executed at live block ~141,286,154
  with no key and no state persisted.
- **Private mempool submission command (if ever used):** bloXroute BSC protected tx via
  `curl` to the credentialed `blxr_tx` endpoint with signed raw tx, or direct own-node
  `cast send --rpc-url <own-node>`; no public mempool broadcast.
- **Rollback/exit:** if deposit lands and later tx fails, approve LP to router and call
  `getWithdrawableAmount(signer)` then `redeem(maxSh)` up to 6×; returns pro-rata USDT+BTCB.
  No lock; only gas lost.

## 10. Verdict and reasoning

**NO-GO — category `no_go`.** Decisive verified facts: (1) Max theoretical gross value of
the entire live LP basis is **$0.08143**, and fork-observed maximum net after gas is
**$0.03145** at D=1,000,000 USDT; at the **$500 budget** (D=500) net is **−$0.001536**.
This is 60–160× below the $5 GO threshold. (2) Aave V3 flashloan is technically live but
5 bps fee ($0.50 per 1,000 USDT) > $0.0388 gross; fork-tested net −$0.46123; Balancer V2
zero-fee has 500,461 wei USDT liquidity; Pancake V3 flash is 5 bps. (3) Cross-chain
funding+repatriation fixed cost ≥$3.82 + ~16 bps, exceeding the entire ceiling; all-in
ETH-treasury net is negative every size. (4) The basis already flipped negative in a
later live dry-run at block 141,287,846 (profit 0, end 999.969595 USDT; `evidence/ex133_live_dryrun_trace.log`). `expected_profit_now_usd=0`, `max_profit_usd=0.0315`,
`min_capital_usd=588`, `loopable=false`, `loops=0`, `maturity_days=0`.

**What would flip the verdict:** LP BTCB inventory (or a new/other Doppi LP on any chain)
scales >60× (>0.6 BTC basis at comparable bps) with a DEX premium >~50× current and a
zero/low-fee flash venue or ≤$500 capital whose net exceeds $5 after gas and bridge; or a
larger basis premium (e.g., ≥50 bps on ≥0.1 BTC with deep exit) that survives deBridge
fixed fees; or another Doppi value-bearing contract sharing LP code with >$5 extractable.
Residual caveats: exact live aggregator bridge quote UNVERIFIED (LiFi rate-limit), but
on-chain deBridge fees already exceed ceiling; DODO/Venus liquidity not individually
scanned (mathematically capped by $0.0814 gross); old LP4/router path not fully mapped
(value <$0.04).

## 11. Evidence index

- `evidence/ex133_rpc_reads.json` — raw JSON-RPC reads at BSC block **141,275,895**
  (header, gas price, code+codehash for LP/router/core/feeds/PCS/Aave/Balancer/old LPs,
  balances, LP config/price/totalAssets/assetRatio, feeds, PCS pool slot0/liquidity, Quoter
  quotes for LP BTCB and sizes, Aave premium/reserve data, Balancer fees/liquidity, old LP
  probes). Device: publicnode BSC RPC; raw responses preserved.
- `evidence/ex133_supplemental_reads.json` — raw aToken USDT balance (26,437,936.955723),
  PCS pool BTCB balance 0.22663565, codehash comparison dossier pin 140,980,329 vs fresh
  141,275,895 (LP/router identical).
- `evidence/ex133_fork_test_source.sol` + `evidence/ex133_fork_test.log` — Foundry fork
  at pin 141,275,895: 7/7 PASS incl D=500/1k/10k/100k/1M, Aave flashloan 1,000 USDT
  (gross 0.0387699, premium 0.5, delta −0.46123), no-swap negative control (oracle total
  999.999999999999907859), and live state logs.
- `evidence/ex133_calculations.json` — exact arithmetic (gross/net/gas/ceiling/flash/bridge).
- `evidence/ex133_source_excerpts.txt` — verified source excerpts (DoppiLiquidity
  `assetRatio`/`totalAssetsInAssetA`/`getPrice`/`emergencyRedeemShares`, Router
  `deposit`/`redeem`/`_redeem`) with codehash metadata.
- `evidence/crosschain_routes_and_fees.json` — Ethereum block **26,702,753** (timestamp
  1798145759; gas 0.0968 gwei; ETH/USD $1,536.88422286), BSC block **141,275,895**
  (BNB/USD $457.14108027), Base block **74,757,991**: deBridge DlnSource code/fees live,
  L1StandardBridge/OptimismPortal/CCTP TokenMessengerV2 codes, Stargate V2 BSC USDT pool
  token+balance 2,466,771.996, Pancake V3 USDT/WBNB pool, Base Uniswap USDC/WETH pool.
- `evidence/ex133_broadcast_dryrun.log` — run.sh dry-run at live block ~141,286,154
  (preflight + compile + `DRY-RUN complete. No transaction broadcast.`).
- `evidence/ex133_live_dryrun_trace.log` — full `forge script -vvvv` dry-run trace at live block
  141,287,846 (oracle $48,424.5047, quote 481.140856 USDT, `emit BasisRun ... endUSDT
  999969594976412616434, profitUSDT: 0, dryRun: true`), confirming basis can flip negative.
- `evidence/UNVERIFIED.md` — exact unverified items (LiFi quote rate limit; DODO/Venus
  not scanned; old LP4 sub-dollar instantiation; historical old-core initializer).
- `evidence/ex133_rpc_reads.json` also contains negative controls: old LP calls revert
  (`getPrice/totalSupply` on DoppiGridTrader clones), Balancer Vault USDT balance 500461 wei.
