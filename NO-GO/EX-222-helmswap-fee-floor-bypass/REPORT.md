# EX-222 — HelmSwap — Base

**Verdict:** NO-GO · **Category:** no_go
**Confidence:** HIGH · **State checked at:** 2026-12-24T20:05:06Z / Base block **74761656**
**Dossier:** `extractables/executable_now/EX-222-helmswap-fee-floor-bypass.md` · **Broadcast package:** `broadcast/`

## 0. TL;DR

- **The fee-floor bug is real and live** at Base block 74761656: `StatelessFeeRouter` v1.6
  `0xB8da0dc565232632281738Bc0237409673D91487` has immutable `minFeeBps() = 3` and accepts
  `feeBps = 3` while the live published `helmswap.com/api/config` fee is **25 bps**; legacy Base
  routers v1.5 (`0x9795…608A`) accept 1 bps, v1.4 (`0xAFD1…F606`) accept 0 bps, v1.3
  (`0x2384…25eB`) have no floor. Codehashes are byte-for-byte unchanged from the dossier.
- **But this is a discount on the caller's own swap, not extractable profit.** There is no
  victim, no protocol/third-party funds transferred to the caller, and no absolute positive loop.
  The dossier's “+$21.998 net on 100,000 USDC” is a **relative** saving vs an honest 25 bps fee on
  the same trade; it is not cash profit. A real 100,000 USDC round-trip through the deployed
  router and live Uniswap V3 USDC/WETH 0.05% pool at the pin returns **99,840.531638 USDC =
  −$159.47 absolute** with `feeBps=3` (and 99,402.778927 = −$597.22 at honest 25 bps).
- **Expected net now: $0.00. Maximum extractable: $0.00.** Minimum all-in execution capital is
  dust **≈$0.03** (0.003334 USDC minimum non-rounding input + ~$0.02 funding/L2 gas), far below
  the $500 budget, but no size is profitable.
- **NO-GO blocker:** own-swap fee avoidance only; every closed cycle has venue fee/impact > 0 so
  output < input; no third-party value; zero residual token balances on Base routers/executors.
- **What flips it:** a path that makes a third party/user pay the fee leg, a paid referral/rebate
  exceeding the fee from protocol funds, or any positive-carry loop. None exists in deployed code.

## 1. Dossier re-derivation against live state

- **Chain/pins:** Base chain id **8453**; dossier pin **74534797** (hash
  `0x8bdc6163…b0f7`, timestamp 1798097335 = 2026-12-24T07:28:55Z, baseFee 5,004,492 wei); fresh pin
  **74761656** (hash `0x1a89caea…83f9`, timestamp 1798142706 = **2026-12-24T20:05:06Z**, baseFee
  5,000,000 wei). Raw calls are in `evidence/raw_rpc_base.json` and `evidence/state_summary.json`.
- **Deployed code unchanged** at both pins (all four generations live):

| Version | Router | Router size / codehash | Executor / size / codehash | `minFeeBps()` |
|---|---|---|---:|---:|
| 1.6 | `0xB8da0dc565232632281738Bc0237409673D91487` | 18,736 B `0x2bdd14f6…79b90` | `0x703D…5acf` 2,932 B `0xbdeee4a4…b0e` | **3** |
| 1.5 | `0x97954a045F878fDBe6e7e2E5e5E0c25C034A608A` | 19,761 B `0xcea6c2be…219c` | `0x309B…34Ee` 2,932 B `0xb4f72dea…500` | **1** |
| 1.4 | `0xAFD12fF368E0C8FD5b395E55582AC2b5Fb10F606` | 19,753 B `0xe537080f…cf7b` | `0x64a7…F990` 2,932 B `0xbe3c6026…25a` | **0** |
| 1.3 | `0x2384EFffE80523aAe945d996257810282D4E25eB` | 18,227 B `0x08923601…69ae` | `0xec08…7954` 2,730 B `0x5eecebc0…a82` | call reverts (no function) |

- **Live views v1.6:** `treasury() = 0xF0932924BFefb6405823D27fc1E53AF0986Ef237` (matches dossier),
  `MAX_FEE_BPS=100`, `MAX_REFERRER_SHARE_BPS=5000`, `venueAllowlistEnabled=false`,
  `treasuryAllowlistEnabled=true`, `weth=0x4200…0006`. v1.5/v1.4 `treasury()` reverts (no fixed
  treasury field), v1.3 `minFeeBps()` reverts.
- **Bug path in deployed v1.6** (`_swapMem`): `inputFee = (amountIn * fee.feeBps) / 10_000`;
  checks are only `feeBps <= 100`, `feeBps >= minFeeBps` (3), `feeFromInput == true`,
  `treasury == immutable treasury`, `referrer != payer/recipient`, and `inputFee != 0`; there is
  no signed quote or fixed published-rate check. Thus `feeBps=3` charges 3 bps and sends it to the
  fixed treasury instead of 25 bps. Published live `feeRouters[8453]` is the v1.6 address and live
  `feeTiers` says `defaultBps=25`, `maxBps=25`, "flat 25 bps (0.25%)".
- **Fresh fork proof** at block 74761656 (`evidence/fork_fee_bypass_fresh.log`,
  `evidence/fork_HelmSwapFresh.t.sol`): 3/3 PASS —
  `test_deployed_state_and_lineage`, `test_feeBypass_floor3bpsVsPublished25bps` (100,000e18 test:
  fee25=250e18 vs fee3=30e18, Δ=220e18; `feeBps=2` reverts FeeTooLow; v1.5 accepts 1 bps, v1.4
  accepts 0), `test_legacyRoutersHaveNoPublicArbitraryValuePath`. Dossier-pin rerun also 2/2 PASS
  (`evidence/fork_fee_bypass_dossierpin.log`).
- **Residuals:** router and executor ETH = 0 for all four generations; 14 common tokens plus all
  14 Base-deployed addresses in live config `feeTiers.majors` all have `balanceOf=0` on every
  router/executor (`evidence/base_token_residual_scan.json`). The `leftoverIn` sweep behavior has
  no live Base value.
- **Difference table (dossier vs live):**

| Claim | Dossier | Live at 74761656 | Reconciliation |
|---|---|---|---|
| v1.6 `minFeeBps` | 3 | 3 | unchanged |
| v1.5 / v1.4 floor | 1 / 0 | 1 / 0 | unchanged |
| Published rate | 25 bps | live API 25 bps flat | unchanged |
| Router codehash | `0x2bdd…79b90` | `0x2bdd…79b90` | unchanged |
| “100k USDC net +$21.998” | counted as profit | **−$159.47 absolute round-trip** ($220 relative saving single-leg) | dossier conflated relative fee saving with absolute profit |
| “break-even >$0.92” | asserted | no size breaks even absolute (venue fee >0) | wrong for absolute PnL |
| Token residual sweep | not exhaustively enumerated | 0 balances on all Base routers/executors | no value to sweep on Base |
| Other chains (Ethereum/BSC/Robinhood/Ink/HyperEVM/Arc/Elysium) | same four generations | config live; not re-read per chain | **UNVERIFIED** on those chains; same own-swap class |

## 2. Cross-chain funding and repatriation (ETH treasury)

- **ETH → Base:** canonical Base OP Stack bridge Ethereum `L1StandardBridge`
  `0x3154Cf16ccdb4C6d922629664174b904d80F2C35` → Base `L2StandardBridge`
  `0x4200000000000000000000000000000000000010` (~10–15 min; L1 gas only), or Across live quote:
  **0.01 ETH → 0.009997133392 ETH** on Base, total fee **0.000002866607 ETH (~$0.00439)**,
  estimated fill **~2 s**, `isAmountTooLow=false` (`evidence/bridge_quotes.json`). Base gas token is
  **ETH** (native; bridged by either route). Fallback: Relay/LiFi/CEX.
- **Base → ETH treasury:** Across Base SpokePool `0x09aea4b2242abC8bb4BB78D537A67a245A7bEC64`
  live quote **1,000 USDC Base → 999.873251 USDC Ethereum**, fee 0.126749 USDC (0.0127%), fill
  ~7 s; then USDC→ETH on Ethereum Uniswap V3 0.05% USDC/WETH pool
  `0x88e6A0c2dDD26FEEb64F039a2c41296FcB3f5640`. Fallback: canonical Base withdrawal (7-day
  challenge) or Relay/CEX. Any profit token is USDC; no exotic asset.
- **Net repatriated value:** at 100,000 USDC the pre-bridge round-trip is already −$159.47;
  Across fee (~$12.66) + mainnet USDC→ETH 0.05% (~$50) + gas pushes it to **≈−$222** vs start.
  At tiny sizes the fixed bridge/L1 costs dominate. Fallbacks are slower/more expensive but do not
  create value.

## 3. Private mempool / front-running

- **Exact route:** Base is an OP Stack L2 with a centralized sequencer and no public pending-tx
  mempool. Use **bloXroute Base Protect RPC `https://base-rpc.blxrbdn.com`** (set `RPC_URL`; same
  signed `eth_sendRawTransaction` submission, e.g. `cast send --rpc-url https://base-rpc.blxrbdn.com ...`
  or `RPC_URL=https://base-rpc.blxrbdn.com bash submit.sh`). Keyless alternative:
  `https://base.merkle.io` (Blink/Merkle); paid Alchemy/QuickNode MEV-protected Base endpoints also
  exist. Flashbots Protect / MEV Blocker are Ethereum-mainnet relays, not Base.
- **Copycat/front-run analysis:** The caller's fee saving cannot be stolen by a copier — the tx is
  atomic and output goes to `recipient`; a copier would pay its own input and fees. The real MEV is
  sandwiching the caller's DEX leg if sent publicly/slowly; private submission plus tight
  `minAmountOutNet` and direct venue min-out reduces it. Worst-case sandwich loss on a 100k swap
  can exceed the 22 bps saving, making absolute net even worse. Because verdict is NO-GO, do not
  broadcast.

## 4. Flashloan feasibility

- **Hypothesis 1 — atomic flashloan of required asset (USDC/ETH) on Base: feasible liquidity but
  cannot profit.** Verified live at pin: Aave V3 Base Pool
  `0xA238Dd80C259a72e81d7e4664a9801593F98d1c5` exists, `FLASHLOAN_PREMIUM_TOTAL()=5` (5 bps), and
  aUSDC `0x4e65fE4DbA92790696d040Ac24Aa414708F5c0AB` (underlying = USDC) holds
  **24,104,012.297633 USDC**. Uniswap V3 USDC/WETH 0.05% pool
  `0x6c561B446416E1A00E8E93E221854d6eA4171372` holds **24,079,275.972863 USDC + 31,277.449628
  WETH** at pin (`evidence/live_liquidity.json`), flash fee 5 bps. Balancer V2 Vault
  `0xBA12222222228d8Ba445958a75a0704d566BF2C8` holds 52,161.371297 USDC. Exact math at 100,000
  USDC: borrow 100,000, repay 100,050 (Aave 5 bps), while bypass roundtrip yields 99,840.531638 →
  **insufficient by 209.468362 USDC + gas**. Every possible size is negative because venue factor
  `<1` and lender fee `>0`.
- **Hypothesis 2 — acquisition-only flashloan:** No external asset needs acquiring (caller swaps
  own input); borrowing input to execute a negative cycle only adds fee; impossible to profit.
- **Hypothesis 3 — LP/receipt/PT token flashloan:** Not applicable; router mints no receipt/LP/PT
  token and charges fee on caller input.
- **Hypothesis 4 — flashloan + collateralized loop:** No lending market treats fee savings as
  yield; any collateralized loop adds borrow cost on top of negative venue carry; net negative.
- **Hypothesis 5 — cross-chain/non-atomic:** Fee floor is per-call on every chain; other chains
  have same legacy floors; no lock/epoch/victim prevents atomic use, but atomicity does not fix
  negative economics. Best funding is own USDC/ETH; no flashloan needed.
- **Final determination:** **impossible to profit / unnecessary** (capital is dust ≈$0.03 < $500);
  `flashloan_feasible=false`, `flashloan_fee_usd=0` (not used). Hypothetical Aave fee would be
  $50 on $100k and worsens net.

## 5. Minimum capital and loopability

- **All-in minimum:** 0.003334 USDC minimum non-rounding input ($0.003333) + Across fixed funding
  for 0.01 ETH ($0.004388) + one-leg L2 gas ~1.8M × 6,000,000 wei = 0.0000000108 ETH ($0.01653)
  ≈ **$0.0243**; rounds to **$0.03** in verdict. Fits the **$500** budget with >$499.97 unused.
- **If using dossier 100k scale:** principal 100,000 USDC; no capital gate, but loses −$159.47
  before bridge/gas. There is no profitable minimum capital.
- **Loopability:** **false / 0 loops**. Binding constraint is absolute value: each swap multiplies
  value by `(1−feeBps/10000)·(1−venueFee−impact) < 1`; each cycle compounds the loss
  (~−0.16% at 3 bps + 0.05% pool both legs; ~−0.60% at honest 25 bps). Decay curve: loss grows
  linearly with cumulative notional; stop condition: never start; any loop only increases loss.

## 6. Maximum profit and siblings

- **Optimized max extractable now: $0.00.** Arithmetic: at 100,000 USDC single-leg relative fee
  saving 22 bps = $220 vs honest; but to realize in starting asset a round-trip yields
  99,840.531638 USDC (−$159.47) at fee=3 and 99,402.778927 (−$597.22) at fee=25; including gas
  −$159.47. No size is positive; maximum is to not trade ($0).
- **Live liquidity cap:** Uniswap V3 USDC/WETH 0.05% pool has ~$24.1M USDC + ~$47.9M WETH
  liquidity, so size is not limited by exit depth; the cap is negative sign of the cycle.

| Sibling | Chain | Address | TVL/liquidity | Estimated extractable | Status | Evidence |
|---|---|---|---:|---:|---|---|
| Helm v1.6 | Base | `0xB8da…1487` (exec `0x703D…5acf`) | no protocol TVL; residual 0 | $0 (own-swap discount) | live, codehash unchanged, floor 3 | raw_rpc_base.json |
| Helm v1.5 | Base | `0x9795…608A` | residual 0 | $0 | live, floor 1 | raw_rpc_base.json |
| Helm v1.4 | Base | `0xAFD1…F606` | residual 0 | $0 | live, floor 0 | raw_rpc_base.json |
| Helm v1.3 | Base | `0x2384…25eB` | residual 0 | $0 | live, no fee floor | raw_rpc_base.json |
| Helm other chains | Ethereum/BSC/Robinhood/Ink/HyperEVM/Arc/Elysium | addresses in live `api/config` | not re-read | $0 expected | UNVERIFIED per-chain RPC | config live + dossier pins |

- **Duplicate/overlap check:** `pocs/INDEX.csv` has only EX-222 (HelmSwap) and EX-223
  (Holdstation); no other dossier references these router addresses. Similar class but different
  protocols/addresses: EX-215 Dirol, EX-209 ApStation, EX-50 BaseVol, EX-43 Sherwood — no overlap.
  Prior reports EX-43/EX-50 treat fee discounts as NO-GO; consistent.

## 7. Timing, locks and maturity

- No gate, oracle, epoch, keeper, lock, or wait. Bug executes immediately for any caller with own
  input token; v1.6 `inputFee` requires `amountIn >= 3,334` raw USDC (or equivalent), dust.
- Locks >24 h: none. Maturity days 0; maturity date n/a.
- Dated calendar: T0 (any block) → fund Base ETH via Across/canonical (~2 s–15 min) → demo swap in
  one tx → immediately hold output USDC (no lock). Because absolute net is negative at every
  date/size, there is no profitable execution window.

## 8. Risk assessment

| Risk | Likelihood | Impact | Mitigation | Residual |
|---|---|---|---|---|
| Smart contract (floor upgraded/redeployed or path reverts) | L | M | Immutable v1.6 verified codehash at two pins; preflight checks minFee=3/treasury/code size | New deploy could set floor 25 but does not make old path profitable |
| Market (venue fee/slippage/price impact eats saving) | H | H | Round-trip fork measured −$159.47 at 100k; never execute as profit | Negative absolute PnL is structural |
| Execution (gas/RPC/nonce/revert) | L | L | Dry-run default, preflight, atomic single tx, low Base gas | Minor gas loss on revert |
| MEV/front-running (sandwich DEX leg) | M | M | bloXroute Base Protect / Merkle private RPC; tight min-out | Private relay availability/ordering risk |
| Bridge (Across/canonical delay or wrapped asset) | L | L | Across ~2–7 s; canonical OP Stack fallback; USDC is canonical | Bridge contract/relayer risk |
| Regulatory/legal (none unique; DEX/aggregator use) | L | L | Ordinary swap flow; no sanctions/allowlist in router | Standard jurisdiction compliance |
| Counterparty/admin (treasury fixed; ownerless router) | L | L | v1.6 no admin; treasury immutable; verifies `treasury()` | Legacy v1.3–1.5 have no admin risk relevant |
| Token behavior (fee-on-transfer/rebasing/USDC blacklist) | L | M | USDC/WETH standard; final recipient balance floor check in router | USDC blacklist compliance risk |
| Accounting false positive (counting relative saving as profit) | H | H | Live fork roundtrip and algebra prove absolute net < 0; do not trade | Dossier misclassified relative discount |

- **Worst-case loss:** if one executes the dossier's 100k trade and exits to USDC: **−$159.47**
  before bridge/gas (≈−$222 after repatriation); at 1,000 USDC ≈ −$1.60 plus bridge; dust demo
  0.001 ETH loses ~0.08% (~$0.0012) + gas. No locked principal; worst case is full swap loss plus
  sandwich.

## 9. Execution package

- `broadcast/foundry.toml` — solc 0.8.24, no dependencies.
- `broadcast/script/HelmFeeBypassDemo.s.sol` — preflight checks chain 8453, router size 18,736 B,
  `minFeeBps()==3`, `MAX_FEE_BPS()==100`, fixed treasury; **dry-run by default**; only enters
  broadcast branch if `CONFIRM_BROADCAST=YES_I_UNDERSTAND_EX222_NO_GO` and `PRIVATE_KEY` are set.
  Demo sends 0.001 ETH native → USDC via v1.6 `swapExactInput` with `feeBps=3` and Uniswap V3.
- `broadcast/run.sh` — cast preflight (chain id, code size, minFeeBps, treasury), dry-run default
  calls `forge script` without `--broadcast`; explicit broadcast path only when confirmation env
  matches; never prints keys.
- `broadcast/submit.sh` — refuses unless confirmation + `PRIVATE_KEY` + `RPC_URL` env are present.
- `broadcast/tx_unsigned.json` — unsigned illustrative template (no signature/key).
- `broadcast/README.md` — commands, env names, addresses, expected output, abort conditions,
  explorer link, private-mempool route, rollback.

Exact commands:
```bash
cd execution-campaign/reports/EX-222-helmswap-fee-floor-bypass/broadcast
export RPC_URL="https://mainnet.base.org"     # or https://base-rpc.blxrbdn.com for private submission
bash run.sh                                   # DRY-RUN only, no tx
# Broadcast demo only after reading report (still loss-making):
export PRIVATE_KEY="<env only>"
CONFIRM_BROADCAST=YES_I_UNDERSTAND_EX222_NO_GO bash submit.sh
```
- Dry-run tested at pin: `evidence/broadcast_dryrun_test.log` (preflight OK, `DRY_RUN ... VERDICT
  NO-GO`, exit 0, no transactions). Abort conditions: wrong chain/code size/minFee/treasury/zero
  fee/zero key. Rollback: demo is single atomic tx; revert leaves no state; success leaves USDC
  (no locked position/allowance for native flow). Revoke any manual ERC20 allowance after use.

## 10. Verdict and reasoning

- **NO-GO** (`no_go`), confidence HIGH.
- Decisive numbers: v1.6 `minFeeBps=3` vs published 25 bps is real (22 bps relative saving = $220
  on $100k), but live fork round-trip at block 74761656 returns **99,840.531638 USDC from 100,000
  = −$159.47 absolute** (fee=3) and **99,402.778927 = −$597.22** (fee=25). On any cycle
  `V_out = V_in · factors(<1) < V_in`; no third-party value exists. Residuals are zero on Base.
  Expected net now = $0; max extractable = $0; min capital = $0.03 dust; no lock/loop.
- What changes verdict: a contractual/third-party flow where someone else pays the fee leg, a
  protocol-funded rebate/referral paying more than fee, or a venue mispricing independent of this
  bug.
- Residual caveats: other-chain deployments not individually re-read (UNVERIFIED); Base residual
  token scan covers all live config majors deployed on Base + common tokens, not every arbitrary
  spam token (any unlisted residual would be tiny and still needs a swap cost).

## 11. Evidence index

- `evidence/raw_rpc_base.json` — pinned block headers (dossier 74534797, fresh 74761656), code,
  storage/views, balances, prices for all calls.
- `evidence/state_summary.json` — decoded router/executor state and residuals.
- `evidence/base_token_residual_scan.json` — all live config Base majors + 14 common tokens: zero.
- `evidence/live_liquidity.json` — Uniswap V3 USDC/WETH 0.05% pool state at pin.
- `evidence/bridge_quotes.json` — live Across ETH→Base and USDC Base→Ethereum quotes.
- `evidence/fork_HelmSwapFresh.t.sol` + `fork_fee_bypass_fresh.log` /
  `fork_fee_bypass_dossierpin.log` — deployed-state, fee-bypass and legacy checks PASS.
- `evidence/fork_HelmRoundTrip.t.sol` + `fork_roundtrip_100k.log` — 100k USDC round-trip
  −$159.47 (fee=3) vs −$597.22 (fee=25), PASS.
- `evidence/broadcast_dryrun_test.log` — guarded run.sh dry-run (no tx).
- `evidence/calculations.md` / `calculations.json` — exact arithmetic.
- **UNVERIFIED:** per-chain deployments outside Base (Ethereum/BSC/Robinhood/Ink/HyperEVM/Arc/
  Elysium) not independently re-read; Base `SwapWithFee` log scan rate-limited by RPC (not needed);
  exhaustive spam-token residual enumeration beyond config majors + common tokens not possible
  without archive indexer (no native balance and no checked token balance is nonzero).
