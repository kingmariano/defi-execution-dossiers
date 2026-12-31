# EX-144 — Cleave — Ethereum

**Verdict:** NO-GO · **Category:** no_go
**Confidence:** HIGH · **State checked at:** 2026-12-24T19:56:23Z / block 26702457
**Dossier:** `extractables/conditional/EX-144-cleave-usds-pool-mispricing.md` · **Broadcast package:** `broadcast/`

## 0. TL;DR

- The dossier's bug is **real and still live** at fresh pin block **26702457**
  (hash `0xb2d226…c1a1ef`, base fee 85,572,232 wei = 0.085572232 gwei):
  anyone can split 20 USDS into P+N via OptionRouter, sell N into the
  mis-seeded Cleave s4 Uniswap v4 N/P pool (tick -11294, P/N ≈ 0.323), wait
  for maturity, settle, and redeem P.
- **Net now at pin = +$0.147** (gross 0.293994516202836308 USDS -> Uniswap exit
  0.293268 USDC -> 0.000191169155226913 WETH = $0.29368; gas 1,117,840 ×
  0.085572232 gwei = $0.14695). At the latest re-check (block 26702588, base fee
  0.3369968 gwei) the full path is **-$0.285**: the gas gate has closed.
- **Max profit is capped by the pool's 0.32163176 P inventory** and cannot
  exceed ~$0.32 gross regardless of size; realistic low-gas net is ~$0.15,
  far below the **$5** floor. The path is one-shot and non-loopable.
- **Decisive blockers:** profit < $5 (median/live net $0.15, gross ceiling
  $0.294); gas-sensitive (break-even full-exit gas price ~0.171 gwei, latest
  0.337 gwei is negative); maturity lock ~12.06h from pin until
  1798185600 = **2026-12-25T08:00:00Z** (dossier misdated this as 00:00 UTC)
  and atomic flashloan is impossible across maturity. **NO-GO.**

## 1. Dossier re-derivation against live state

- **Chain / addresses / code:** Ethereum mainnet (chain id 1). Series s4
  `0x9799236cfe61625f14ddDbCee7f6Dd7de5d158d2` (code 5,944 B, keccak
  `0xb0b038e2…7add0fa6`), P `0xD2Bd9184…eAE4D71` and N `0x51804432…dbb712`
  (2,174 B each, both keccak `0xb5e0bb4b…5d1795e9`), USDS
  `0xdC035D45d973E3EC169d2276DDab16f1e407384F`, OptionRouter v2
  `0x7E7F3dCF8a00A06e526e0a21e0f120e4273A3498` (10,305 B keccak
  `0x56404e56…660c47e`), oracle `0xd4deaa0c8daa3f578f390401d6607e83ab48f053`
  (5,483 B), v4 PoolManager `0x000000000004444c5dc75cb358380d2e3de08a90`
  (24,009 B), SplitFactory `0x86a64e50092155cfe63cedeba4e7cd29bf495921`, seeder
  `0x4c407f403fe83657b7fed2339242507d24e6fbee`. All code hashes are identical
  at dossier pin 26695000 and fresh pin 26702457 (raw in
  `evidence/eth_state_raw.json`). No proxy/upgrade/pause on Series, tokens,
  router, or oracle.
- **Exact bug path (deployed code):** `Series.splitERC20` mints x P + x N 1:1
  against collateral before maturity; `Series.settle()` (permissionless,
  after maturity) reads `oracle.priceAt(maturity)` and sets
  `f = min(1e18, strike*1e18/x)`; `redeem(p,n)` pays `p*f/1e18 + n*(1-f)/1e18`
  units of USDS. The s4 v4 pool was seeded at the reciprocal/incorrect ratio
  P/N = 0.3233 (tick -11294) even though P≈1 USDS and N is OTM (S=1, x≈1).
  `OptionRouter.buyPWithToken` wraps `splitERC20(x)` plus a v4 swap of x N
  into P, returning total P = x + overpayment. Attacker sells worthless N for
  valuable P, waits for settlement, redeems P at ~0.9994 USDS/P.
- **Live state at block 26702457** (raw calls in `evidence/eth_state_raw.json`,
  `eth_exit_and_lenders_raw.json`): `Series.info()` ->
  name `Cleave USDS USD1 25 Dec ’26`, strike 1e18, maturity **1798185600**,
  oracle `0xd4de…`, P/N addresses above, settled=false, f=0, settledPrice=0,
  collateral=1,000,000,000,000,000,000 (1 USDS), P totalSupply=N totalSupply=
  1e18. Oracle `price()` = **1,000,602,795,437,000,000** (1.000602795437).
  v4 pool slot0 raw `0x0000000027103e83e8ffd3e20000000000000000918c6de3dbc227db4165c710`
  -> sqrtPriceX96 45,045,094,980,033,883,635,385,222,928, tick **-11294**,
  lpFee 10000, price1/0 0.323248; liquidity slot
  `0x…07d9cade850a88c3` = **565,706,285,275,318,467**. PoolManager P balance
  **0.321631760000000000 P**, N balance **0.995 N**; deployer holds
  0.67836824 P and 0.005 N (unchanged from dossier). Chainlink ETH/USD at pin
  `0x5f4eC3Df…c5b8419` = **1536.23515743** USD.
- **Fresh fork proof:** `evidence/fork_fresh_block26702457.log` at block
  26702457: `[PASS] test_cleave_s4_extract_5/10/20`; x=20 -> P out
  20.306227643495706418, warp maturity+120 -> `settle ok 1`,
  `settledPrice = 1.000602795437e18`, `f = 999397567706437660`,
  redeem -> USDS after 100.293994516202836308, **net profit
  293994516202836308 wei (0.293994516202836308 USDS)**. Broadcast test
  `broadcast/test/CleavePoC.t.sol` also PASSES at block 26702457
  (`evidence` run command in §9/§11).
- **Path still reachable?** Yes at pin: Series unsettled, pre-maturity, pool
  still mis-seeded with 0.3216 P. No role/signature/allowlist; router and
  direct PoolManager paths are permissionless. `settle()` at fresh pre-maturity
  reverts `NotMatured()` (selector `0x111c4409`); other four series
  `settle()` reverts `OLD` (verified in `evidence/cleave_siblings_raw.json`).

### Difference table (dossier vs live)

| Dossier claim | Live observation @26702457 | Difference / impact |
|---|---|---|
| Pin 26,695,000 (ts 1798052039), base fee 0.153494957 gwei; ETH $1510.54 | Fresh pin 26,702,457 (ts 1798142183), base fee **0.085572232 gwei**; ETH **$1536.235** | State identical; gas lower at pin, oracle price moved above $1 |
| Oracle price 0.997306413051e18 | **1.000602795437e18** | P becomes worth ~full 1 USDS; N still ~0; profit at x=20 rises slightly |
| Maturity 1798185600 = **2026-12-25 00:00:00 UTC** | Timestamp 1798185600 = **2026-12-25T08:00:00Z** | Dossier misdated maturity by 8h; timestamp itself correct |
| P out x=20 / profit 0.287907535278971571 USDS (f=0.999097808…) | P out 20.306227643495706418 / profit **0.293994516202836308 USDS** (f=0.999397567706437660) | +0.006087 USDS; oracle price at warp now 1.0006028 |
| Gas 671,090 calls (333,149 + 260,526 + 77,415) | Fresh original fork: 333,149 + 260,916 + 77,415 = **671,480**; broadcast self-contained test: 333,012 + 258,866 + 75,362 = 667,240 | Slight measurement/harness variance; our all-in adds approvals + 2 exit swaps (total **1,117,840** gas) |
| Net after gas **+$0.1209**, break-even ~0.265 gwei | Net full-exit at pin **+$0.14673**; break-even full-exit **0.1710 gwei** (no-exit 0.2435 gwei); latest block 26702588 base 0.337 gwei -> **−$0.285** | Dossier omitted exit DEX gas/fees and overestimated break-even; currently gas-closed |
| Other four series matured/unsettleable (`OLD`); only s4 live | Verified all 5: s1 0xa226… (0.025855 ETH), s2 0xcd44… (0.013 ETH), s3 0x9467… (0.01 1INCH), s5 0xA36B… (18.72012 BAL) revert **OLD** on settle; s4 pre-maturity revert NotMatured | Matches dossier |
| Dossier fuzz 1,000 runs over x∈[1,50) profit bound | Not re-run 1,000 times; deterministic x=5/10/20 and original fresh fork PASS; profit curve confirmed | Max near x=20, pool inventory caps gain |

## 2. Cross-chain funding and repatriation (ETH treasury)

- **ETH -> target chain:** Not applicable — **Ethereum mainnet is the ETH
  treasury chain**. Gas token is native ETH. USDS acquisition for the 20 USDS
  principal can be done on Ethereum itself: Uniswap V3 USDS/WETH 0.05% pool
  `0xe547c6d5039d1902db58102e7f52410dbc5b0708` (live liquidity 60,289,212,299,365,690,
  USDS 2.426, WETH 0.001519; quote 0.294 USDS -> 0.000164 WETH with ~14% impact
  at that tiny pool) or better via USDS/USDC 0.3% pool
  `0xa66a2770bc0e0c65b63b5a3bb4560e90f95d6146` (liquidity 17,096,656,330,940,336,890;
  USDS 16,398.678, USDC 35,700.881) then USDC/WETH 0.05% pool
  `0x88e6a0c2ddd26feeb64f039a2c41296fcb3f5640` (deep: 9.2M USDC / 31,485 WETH).
  Minimum USDS acquisition from ETH is tiny (<0.02 ETH); no bridge fee.
- **Target chain -> ETH:** Already Ethereum. Profit realization route is
  **USDS -> USDC via Uniswap V3 0.3% pool** then **USDC -> WETH via 0.05%
  pool**, then unwrap WETH to ETH. Live QuoterV2 quotes for 0.293994516202836308
  USDS: 0.293268 USDC -> 0.000191169155226913 WETH = **$0.29368** at ETH
  $1536.235 (total DEX fee/impact loss ~$0.00052 from USDS oracle mark
  $0.29417). Direct USDS/WETH 0.05% quote was only 0.0001640238 WETH (~$0.252)
  due to shallow 2.4 USDS pool; use the USDC route.
- **Gas token:** Native ETH on Ethereum (treasury); no acquisition needed.
- **Fallbacks:** Curve/Sky stablecoin pools or any CEX/Ethereum OTC for USDS;
  if USDS/USDC 0.3% pool is unavailable, route USDS->USDC via Curve or use
  direct USDS/WETH at worse impact. Fees/time: instant within block; minimum
  amount none on Uniswap.
- **Net repatriated value after all costs:** **$0.14673 at pinned gas**
  ($0.29368 exit value − $0.14695 gas); **−$0.285 at latest re-check gas**
  ($0.29368 − $0.57871). Both are far below $5.

## 3. Private mempool / front-running

- **Ethereum mainnet route:** Flashbots Protect RPC **`REDACTED`**
  (fast endpoint `REDACTED/fast`) or MEV Blocker
  **`https://rpc.mevblocker.io`**. Submission command: set `RPC_URL` to the
  private RPC and run `ACTION=split CONFIRM_BROADCAST=YES ACK_BELOW_5USD=yes
  ./submit.sh` (Foundry script uses `--rpc-url "$RPC_URL" --broadcast`), or
  `cast send --rpc-url "$FLASHBOTS_PROTECT_RPC" ...`. For Phase 2/3 likewise.
- **Copycat analysis:** The Phase 1 split+swap is atomic and permissionless;
  a searcher seeing it in the public mempool could copy it with higher
  priority and capture the 0.3 USDS pool P inventory. The value is <$0.32
  gross and gas-sensitive; a failed/duplicated attempt costs gas. Use private
  submission for both phases. Phase 2 `settle()` is permissionless and
  harmless if front-run; redeem is personal to the P holder. Builders can
  censor; fallback is MEV Blocker or another private endpoint, or wait/re-submit.
- **Risk bound:** Worst-case front-run loss is the gas of the copied/failed
  phase (~$0.15) plus opportunity (~$0.15), not principal unless Phase 1 is
  sent and Phase 2 later fails.

## 4. Flashloan feasibility

Tested all hypotheses with live numbers (raw in
`evidence/eth_exit_and_lenders_raw.json`, `calculations.json`):

1. **Atomic flashloan of required asset (USDS):** Aave V3 Ethereum Pool
   `0x87870Bca3F3fD6335C3F4ce8392D69350B4fa4E2` has USDS reserve id **35**;
   aToken `0x32a6268f9ba3642dda7892add74f1d34469a4259` holds
   **4,453,307.448342979 USDS** liquidity at pin; `FLASHLOAN_PREMIUM_TOTAL() =
   5` bps -> borrowing 20 USDS costs 0.01 USDS, repayment 20.01 USDS. **Atomic
   repayment is impossible:** USDS is locked in the Series by `splitERC20`
   until maturity 1798185600 (~12.06h after pin), and P is only redeemable
   after `settle()` at/after maturity. Before maturity the only USDS recovery
   is `combine(P,N)` burning equal P+N; after selling N for P the attacker has
   P but no N (and P+N total pair count falls on the swap), so cannot repay in
   the same tx. Balancer V2 Vault `0xBA12222222228d8Ba445958a75a0704d566BF2C8`
   holds **0 USDS** at pin (also unusable). Uniswap V4 PoolManager holds
   0.3216 P / 0.995 N but no USDS flash source.
2. **Acquisition-only flashloan:** Same blocker — even if 20 USDS is borrowed
   just to split/acquire P, the loan must be repaid in the same tx while USDS
   is escrowed until maturity; no same-block P->USDS exit exists. A
   collateralized/term borrow would not be a flashloan and requires collateral;
   own capital $20 is far below the $500 budget.
3. **LP/receipt/PT token flashloan:** Not applicable. There is no LP/receipt/PT
   token for s4 N/P; P/N are plain ERC20 SplitTokens with only 1e18 supply
   (PoolManager 0.3216 P + deployer 0.6784 P; PoolManager 0.995 N + deployer
   0.005 N). No Aave/Balancer market lists P or N; even a hypothetical
   flashloan of N cannot manufacture USDS before maturity because P cannot be
   redeemed until settle.
4. **Flashloan + collateralized loop:** No lending market accepts P/N as
   collateral; no loop. Aave/Balancer 0 USDS-only liquidity cannot be used
   without collateral anyway; adding a 5 bps flash fee (0.01 USDS on $20)
   would reduce the already-tiny net.
5. **Cross-chain / non-atomic variant:** Chain is Ethereum; no cross-chain
   route needed. Best non-atomic funding is simply holding **20 USDS**
   ($20.01 at oracle 1.0006) acquired on Uniswap or as existing balance; this
   fits the $500 budget with ~$480 headroom. Non-atomic because split and
   settle/redeem are separated by the 12.06h maturity gate; a cross-chain
   substitute does not remove the time lock.
6. **Final determination:** **impossible atomically; unnecessary for capital**
   (principal is dust $20 << $500; no flashloan needed). `flashloan_feasible =
   false`, fee 0 used.

## 5. Minimum capital and loopability

- **All-in minimum capital (pinned gas):** 20 USDS principal valued at
  $20.012 (oracle 1.0006028) + all-in gas $0.14695 = **$20.16**. If using only
  four execution txs and not swapping to ETH, gas $0.1034, capital ~$20.12.
  Fits **$500** budget with ~$479.84 spare. Locked 20 USDS from Phase 1 to
  maturity ~12.06h; carry at 5% APY is ~$0.00033.
- **Loopability:** **not loopable (0 loops).** Binding constraints: (a) v4
  pool holds only 0.32163176 P total, and one x=20 swap extracts nearly all
  (gain 0.30622764 P); after the drain the pool has ~0.0154 P left and
  re-running yields near-zero/negative after 1% fee and gas; (b) only one
  live series s4 (other four unsettleable OLD); (c) 12.06h maturity lock per
  cycle. Profit per loop ~$0.15 net at pin; cumulative = $0.15 once;
  stop condition = P pool inventory exhausted / gas above break-even.
- **Capital-gate check:** $20.16 << $500; not capital-gated. It is
  economics-gated (<$5) and gas/time-gated.

## 6. Maximum profit and siblings

- **Optimized size:** x=20 USDS gives 0.293994516202836308 USDS profit
  (0.2879 at x=10, 0.2646 at x=5 under fresh f=0.9993976). The pool P reserve
  **0.32163176 P** is the hard ceiling; net exit value capped at ~$0.32 gross
  (~$0.29 at current exit route). **Max net at pin gas = $0.1467**; at latest
  gas 0.337 gwei max net is negative (would not execute). Max gross realizable
  exit value = $0.29368; the dossier's $0.2879 gross/≈$0.12 net is close but
  understated fresh gross and omitted exit costs.
- **Sibling table (same protocol/other series/other pools):**

| Target | Chain | Address | TVL/liquidity | Estimated extractable | Status | Evidence |
|---|---|---|---:|---:|---|---|
| Cleave s4 USDS/USD1 25 Dec '26 | Ethereum | Series `0x9799…58d2`, pool id `0x536a…105` | 1 USDS collateral; v4 pool 0.3216 P + 0.995 N | ≤0.29399 USDS gross / ~$0.147 net at pin | **LIVE, but NO-GO (<$5)** | `evidence/eth_state_raw.json`, `fork_fresh_block26702457.log` |
| Cleave s1 ETH @ $1350 | Ethereum | Series `0xa226…5f46` | 0.025855 ETH collateral | 0 (settle reverts OLD) | matured/unsettled, stranded | `evidence/cleave_siblings_raw.json` |
| Cleave s2 ETH $1750 31 Jul '26 | Ethereum | Series `0xcd44…93E6` | 0.013 ETH | 0 (OLD) | matured/unsettled | same |
| Cleave s3 1INCH $0.07 25 Sep '26 | Ethereum | Series `0x9467…918c` | 0.01 1INCH | 0 (OLD) | matured/unsettled | same |
| Cleave s5 BAL $0.1 31 Jul '26 | Ethereum | Series `0xA36B…1B20` | 18.72012 BAL | 0 (OLD) | matured/unsettled | same |
| Old factory `createSeriesWithMockOracle` | Ethereum | Factory `0x310fb2…` | 0 shared funds | 0 | no shared collateral; attacker-owned new market only | `addresses/cleave.json` |
| DEX exit USDS/USDC 0.3% | Ethereum | `0xa66a…6146` | 16,398.68 USDS / 35,700.88 USDC | exit route for ~$0.294 | live | `eth_exit_quote_raw.json` |

- **Caps:** pool inventory (0.3216 P), single live series, gas gate. No
  cross-chain Cleave deployment found (Ethereum-only, `addresses/cleave.json`
  complete 31 deployments; Bera/other chains none).
- **Duplicate/overlap check:** `pocs/INDEX.csv` has only EX-144 for Cleave;
  grep of all 223 dossier files and `execution-campaign/reports/` finds no
  other Cleave EX or prior report; no overlap with EX-145 (Orange Finance).

## 7. Timing, locks and maturity

- **Best execution window:** Before maturity 1798185600 (actual
  **2026-12-25T08:00:00Z**; dossier's 00:00 UTC wrong). At pin 19:56:23Z,
  remaining lock = **43,417 s = 12.06h**. `splitERC20`/`buyPWithToken` revert
  `TradingClosed` at/after maturity; `settle`/`redeem` require at/after
  maturity and fresh oracle.
- **Gate:** deterministic clock (maturity) + oracle `priceAt(maturity)`;
  cannot be manufactured earlier by any permissionless action. The oracle is
  a slice oracle (7,200s window, 13 slices) and `settle()` locks `priceAt(M)`.
- **Locked >24h?** No — 12.06h from pin, so not a >24h `maturity_gated` case;
  still a time lock making atomic flashloan impossible. Ways to shorten: none
  for settlement; you can sell P before maturity only if a buyer exists (no
  market; pool is N/P, not P/USDS). Smaller slice doesn't shorten time.
- **Dated calendar:** T0 = 2026-12-24T19:56Z pin / execute Phase 1 before
  2026-12-25T08:00Z; T1 = 2026-12-25T08:00Z maturity; T1+ seconds call
  `settle()` then `redeem(P)` (~08:02Z in fork test); T1+ minutes swap USDS ->
  USDC -> WETH -> ETH; T1+ same day repatriate (already Ethereum). If oracle
  window ages out before settle, P is stranded (worst-case loss ~$20.15).

## 8. Risk assessment

| Risk | Likelihood | Impact | Mitigation | Residual |
|---|---|---|---|---|
| Smart contract: Series/router/oracle upgrade, pause, changed code or hidden guard | L | H | Verified code hashes identical at two blocks; no proxy/admin; preflight chainid, code, state; abort on mismatch | L |
| Smart contract: oracle window expiry / `settle()` reverts OLD, P stranded | M | H | Settle promptly at maturity; dry-run `priceAt(maturity)`/settle; worst-case lose 20 USDS principal | M |
| Market: gas base fee above break-even (0.171 gwei full exit; 0.239 gwei no-exit) | H (observed 0.337 at 26702588) | H (path negative) | Abort if base fee >0.165 gwei; NO-GO; monitor gas; small size limits loss to gas if aborted | H |
| Market: USDS depeg/oracle price moves; f falls below 1 or N gains value | L/M | M (profit small) | Redeem immediately; USDS deep exit; worst case principal USDS value changes | M |
| Execution: two-phase timing, RPC/nonce failure, Phase 1 lands but Phase 2 fails | M | H | Execute Phase 1 with sufficient margin before 08:00Z; private RPC; preflight; fallback RPC | M |
| MEV/front-run: copycat sees split/swap in public mempool and drains pool P | H if public | M (lose ~$0.15 profit, pay gas) | Flashbots Protect or MEV Blocker private RPC for both phases; atomic Phase 1 | L with private |
| Bridge/exit: no bridge needed (Ethereum), but USDS exit pool slippage/fees | L | L | Route USDS->USDC 0.3% -> WETH 0.05% (deep); floor checks 0.28 USDC / 0.00018 WETH | L |
| Regulatory/legal: option-split token activity or stablecoin restrictions | L | L | Tiny size; no KYC/allowlist on contracts; don't broadcast if jurisdiction restricts | L |
| Counterparty/admin: LP/seeder removes v4 liquidity or repositions before tx | M | H (opportunity gone) | Preflight tick -11294, liquidity 565,706,285,275,318,467, PoolManager P≥0.32 P; atomic Phase 1 | M |
| Token behavior: USDS/P/N standard ERC20, transfer restrictions or fee-on-transfer | L | L | Verified USDS/P/N live balances/calls; series mints on actual received amount; test transfers | L |

- **Worst-case loss:** Phase 1 sent and Phase 2 settle fails/oracle ages out ->
  lose up to **20 USDS + gas (~$20.15)** (P stranded or must buy N back at bad
  price). If front-run/copied, lose only gas (~$0.15). If gas spikes before
  execution and you abort, loss is dry-run gas only ~$0. The upside is ~$0.15.

## 9. Execution package

- **Files:** `broadcast/README.md` (commands/env/addresses/abort/private route),
  `broadcast/run.sh` (default dry-run; delegates only on
  `CONFIRM_BROADCAST=YES`), `broadcast/submit.sh` (requires
  `CONFIRM_BROADCAST=YES` + `ACK_BELOW_5USD=yes` + env `PRIVATE_KEY`/`RPC_URL`),
  `broadcast/script/CleaveExec.s.sol` (`SplitBuy`, `SettleRedeem`, `ExitSwap`;
  Solidity reads `PRIVATE_KEY` via `vm.envUint`), `broadcast/test/CleavePoC.t.sol`
  (self-contained fork test, no forge-std), `broadcast/foundry.toml`,
  `broadcast/unsigned_txs.json` (approve/buyP/settle/redeem templates with
  from/nonce placeholders).
- **Dry-run:** `export RPC_URL="<eth-rpc>"; ./broadcast/run.sh` (default
  `ACTION=simulate`, forks block 26702457, no key, no broadcast). Expected:
  `[PASS] test_cleave_s4_extract_20`, `net profit vs initial 100 USDS:
  293994516202836308`.
- **Phase dry-run/actual commands:** `ACTION=split|settle|exit ./broadcast/run.sh`
  (simulation, no `--broadcast`); broadcast with env `PRIVATE_KEY` set and
  `RPC_URL=REDACTED` (or MEV Blocker):
  `ACTION=split CONFIRM_BROADCAST=YES ACK_BELOW_5USD=yes ./broadcast/submit.sh`.
- **Preflight/abort:** chainid 1; pre-maturity check for split; post-maturity
  check for settle; settled check; pool state check; exit min outputs; gas
  base-fee abort >0.165 gwei; refuse broadcast without both env confirmations.
- **Private mempool submission:** use Flashbots Protect
  `REDACTED` or MEV Blocker `https://rpc.mevblocker.io` as
  `RPC_URL`; command above. Do not submit to public mempool.
- **Rollback/exit:** Phase 1 succeeds but Phase 2 fails -> P held, no same-tx
  rollback; wait oracle recovery or buy N to combine (bad price); worst case
  lose ~20 USDS. Phase 2 succeeds -> USDS held; Phase 3 swap can be retried
  later (USDS/USDC held if partial).

## 10. Verdict and reasoning

- **NO-GO / `no_go`.** The bug is real, unprivileged, and fork-reproven, but
  **expected net now at pin is +$0.147 (gross ceiling ~$0.294) — far below the
  $5 floor**, and at the latest re-check base fee (0.337 gwei at block
  26702588) the full path is **-$0.285**. The one-shot pool inventory cap
  (0.3216 P), 12.06h maturity lock, and inability to flashloan across maturity
  remove any scalable loop.
- **What would change the verdict:** (1) a gas regime persistently below
  0.165 gwei is enough only to keep it positive, not above $5; (2) substantially
  more P inventory in a live s4 pool (e.g., another mis-seeded pool with >$5
  extractable) or a new unprivileged series with deep mispricing; (3) if the
  oracle prints x < 1 at maturity making f=1 and N truly worthless increases
  gross only to ~0.306 USDS (still <$5); (4) a liquid market paying > fair for
  P before maturity could remove the lock but none exists. Dossier was not a
  false positive, but its net/gas/break-even and maturity date needed
  correction.
- **Residual caveats for parent:** Dossier maturity UTC date wrong (08:00 not
  00:00); dossier net omitted exit DEX gas and used higher base fee; actual
  fork profit slightly higher (0.29399 vs 0.28791 USDS); live gas volatility
  can flip net negative; oracle settlement value at actual maturity is
  UNVERIFIED before maturity (fork warp used).

## 11. Evidence index

- `evidence/eth_state_raw.json` — raw JSON-RPC requests/responses at dossier
  pin 26695000 and fresh pin 26702457: block headers, code bytes, Series.info,
  oracle price, P/N supplies/balances, USDS, Aave getReserveData, Chainlink
  ETH/USD, v4 pool slots (slot0 + liquidity), Uniswap V3 pools.
- `evidence/eth_exit_and_lenders_raw.json` — Aave V3 USDS aToken liquidity
  4,453,307.448 USDS + premium 5 bps; Uniswap V3 pool liquidity/balances and
  QuoterV2 quotes for USDS/USDC/WETH route.
- `evidence/eth_exit_quote_raw.json` — exact USDS->USDC 0.3% -> USDC->WETH
  0.05% quote chain for 0.293994516202836308 USDS (0.293268 USDC ->
  0.000191169155226913 WETH).
- `evidence/cleave_siblings_raw.json` — all 5 series info() and settle()
  results at block 26702457 (4× OLD; s4 NotMatured `0x111c4409`).
- `evidence/eth_gas_recheck_26702588.json` — later block header (base fee
  336,996,800 wei), gasPrice, maxPriorityFeePerGas, latest block.
- `evidence/fork_fresh_block26702457.log` — Foundry fresh fork
  x=5/10/20 PASS log with profit 0.293994516202836308 USDS.
- `evidence/calculations.json` — exact arithmetic: gas breakdown 1,117,840,
  base fee costs, net at pin/latest, break-even 0.1710 gwei, max cap, flashloan
  facts, min capital.
- **UNVERIFIED:** actual oracle `priceAt(maturity)` at real 2026-12-25T08:00Z
  (only fork warp to maturity+120s verified; settlement value will determine
  exact f in [~0.9994,1]); actual execution-time base fee; whether the v4 LP
  removes/repositions liquidity before tx; archive RPC availability for block
  26702457 on arbitrary providers.
