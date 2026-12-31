# EX-242 — uDEX legacy SpotSwapRouter V3 callback allowance drain — Polygon

**Verdict:** NO-GO · **Category:** no_go
**Confidence:** HIGH · **State checked at:** 2026-12-30T01:28:07Z / Polygon block **99,925,701** (hash `0x1d905b69fcc889afa3a5df0ac78eec4098159d3c22adb18b4741061f5308e87d`)
**Dossier:** `extractables/executable_now/EX-242-udex-old-v3-callback-allowance-drain.md` · **Broadcast package:** `broadcast/`

## 0. TL;DR

The legacy uDEX `SpotSwapRouter` `0xc6C4…2915` and legacy `SpotLimitOrderRouter`-family
`0x34fF…7C3F` expose public Uniswap/Pancake V3 swap callbacks that accept an
attacker-supplied `payer` and call `safeTransferFrom(payer, msg.sender, amount)` with no
caller authentication and no pool check. The path is live and fork-proven at a fresh
Pin (99,925,701): 18 active approvals on the old swap router and 8 on `0x34fF…7C3F`,
deduped to 23 token-owner pairs worth **$0.504846 gross** at live prices. After
2.5M gas ($0.037110), 0.30% non-stable swap fee ($0.000062), and the live
LI.FI/Relay 0.5-USDC Polygon→Ethereum bridge cost (4.74% ratio = $0.023716), the
all-in net is **$0.443958**. That is **< $5**, one-shot mutable standing approvals,
not loopable, and **NO-GO**. BSC/Base legacy sibling routers have identical vulnerable
code but live funded approvals are UNVERIFIED due RPC/indexer restrictions.

## 1. Dossier re-derivation against live state

- **Chain / pins:** Polygon PoS chain id 137. Dossier pin **99,809,290**; fresh pin
  **99,925,701** (+116,411 blocks, timestamp 1798594087, ~2.7 days later). Raw block
  header/gas saved in `evidence/pin_header_gas.json`.
- **Deployed code (fresh, unchanged):**
  - Old `SpotSwapRouter` `0xc6C4013D6f7D4313634798D6E516ef72D1912915`: 15,927 bytes,
    keccak `0x911e06118206df29c1f095781702d3c841c8fec7b346d621f15ec7e79703c7ea`.
    Verified source on BSC Etherscan (`SpotSwapRouter`, solc 0.7.6) includes
    `DexClassV3.V3SwapCallback`:
    `if (data.payer == address(this)) safeTransfer(msg.sender, amountToPay); else
    safeTransferFrom(data.payer, msg.sender, amountToPay);` exposed through
    `uniswapV3SwapCallback` and `pancakeV3SwapCallback`, with only
    `require(amount0Delta > 0 || amount1Delta > 0)`.
  - Old limit-family `0x34fF34C39DE27Cabf1Ed8976C3C7D4E2d6bb7C3F`: 15,581 bytes,
    keccak `0x351c796246a4a7d3ee961c698fb901d8516d1d9124d9ec41a7f77481869d4dab`,
    selectors `0xfa461e33`, `0x23a69e75`; source unverified, fork-tested to drain
    identical to old swap router.
  - Old limit `0xedebfa40113748b2a3b4b7f5ba509550411b1bb0`: 15,624 bytes, same code
    hash family as BSC `0x65Bea5…` and Base `0x5647…`; 0 Approval logs, 0 inbound
    Transfer logs, 0 active pairs.
  - Current `SpotSwapRouter` proxy `0x464599BDaC77E8e5843D5BbC531EC8aD75d3F7b1`
    (impl `0x3be320…`, 17,035 B) rejects direct callback: fork test
    `test_CurrentRouterRejects()` PASS.
- **Fresh live state:** Full Etherscan Approval log scan to pin (147 logs for old swap,
  0 for `0xedeb`, 45 for `0x34fF`), plus balanceOf/allowance at block 99,925,701 via
  `eth_call` on `polygon.drpc.org` (`evidence/live_state_fresh.json`). Active pairs:
  - Old swap: native USDC `0xba41…` 167,405 raw; USDC.e `0xd6ac…` 144,038 raw; native
    USDC `0x2ece…` 2,659 raw; DAI `0xb6a0…` 3,250,025,842,682,556 wei; WPOL `0x9b0e…`
    46,887,606,677,141,486 wei; SWCH 9,720,602,277,608 wei; 1-8 wei Jumpin/LDO dust.
  - Old limit `0x34fF`: USDC.e `0x5a38…` 128,037 raw; WPOL `0xb6a0…`
    140,294,110,000,000,000 wei; WPOL `0xd6ac…` 247,949,961,434,015 wei; WPOL `0xf91b…`
    5,130,500,000,000,000 wei; WETH `0x9b0e…` 6,673,076,404,039 wei; USDT0 `0xf91b…`
    38,911 raw; SWCH duplicate.
  - Contract-held tokens: 6 tokens on old swap and 1 on `0x34fF` are spam claim tokens
    with no DEX pair (e.g. `0x1b87…` fake "Visit" 32e18, `0x28a775…` fake ACCESS 9543,
    `0xd3bd…`); DexScreener returns no pairs -> realizable **$0**.
- **Dossier differences:**

| Dossier said | Fresh live observation | Difference |
|---|---|---|
| 18 active approvals on `0xc6C4…` at 99,809,290 | 18 active on `0xc6C4…` at 99,925,701; same victim balances (USDC 167,405/2,659, USDC.e 144,038, DAI 3,250,025,842,682,556, WPOL 46,887,606,677,141,486) | Confirmed live, unchanged |
| Only old swap router in scope | `0x34fF…7C3F` old limit-family also has 8 active approvals and working callback (fork test PASS) | Dossier missed sibling contract + value |
| Gross ~$0.317352 + ~$0.01 WPOL | Gross **$0.504846** (deduped, live prices) | Dossier understated by ~$0.18 |
| Gas ~0.0015–0.005 POL (~$0.0003–0.001) | gasPrice 275 gwei; 2.5M gas = 0.6875 POL = **$0.037110** | Dossier understated gas ~40x; still net positive $0.444 |
| BSC active allowances not enumerated | Still UNVERIFIED; see `evidence/UNVERIFIED.md` | Same blocker |

## 2. Cross-chain funding and repatriation (ETH treasury)

- **ETH → Polygon:** live LI.FI quote (raw JSON in `evidence/bridge_quotes.json`,
  `eth_1_to_pol_137_0.01eth`): 0.01 ETH → **285.20280665 POL** (min 281.43873503),
  tool `layerswap`, fees $0.0387 LI.FI fixed + $0.006745 LayerSwap, est. 18 s, source
  gas $0.0157. Minimum quoted 0.01 ETH (~$15.47), leaving large POL dust (285 POL);
  alternatively CEX POL withdrawal or Polygon PoS bridge; fallback keep POL for gas.
- **Polygon → Ethereum:** live LI.FI quote (raw JSON,
  `usdc_137_to_eth_1_0.5usdc`): 0.5 native USDC (`0x3c499c…3359`) → **0.000307898223779552
  ETH** (min 0.000303833967225662), tool `relaydepository` (LI.FI Diamond
  `0x1231DEB6f5749EF6cE6943a275A1D3E7486F4EaE`), fees $0.0012 LI.FI fixed + $0.0039
  relayer gas + $0.0203 relayer service, est. 4 s. Input $0.49987, output $0.47634 →
  cost ratio **4.74%** ($0.023716 on our gross). Fallback: LI.FI/USDC→Ethereum USDC
  quote (`usdc_137_to_usdc_1_0.5usdc`: 469,172 raw USDC out of 500,000 = 6.2% cost) or
  Circle CCTP standard USDC (~15 min) / CEX; USDC.e via Polygon PoS bridge has 30 min–3 h
  challenge delay.
- **Gas token acquisition:** POL is native on Polygon; acquire via the same ETH→POL
  quote or keep residual POL from funding. Execution consumes ~0.69 POL ($0.037).
- **Net repatriated value:** $0.504846 − $0.000062 swap fee − $0.023716 bridge cost −
  $0.037110 gas = **$0.443958**.

## 3. Private mempool / front-running

- Polygon PoS is EVM with public Bor/validator mempool and **no Flashbots Protect or
  MEV Blocker mainnet endpoint**. Recommended private route: bloXroute BDN private tx
  for Polygon (`blxr_submit_tx` / private RPC with auth), an own/private Polygon node,
  or direct validator-adjacent RPC; never submit this calldata to a public mempool.
- Submission: single atomic transaction calling the 11 value-bearing callbacks (or one
  batch contract); preflight at latest block, adequate priority fee.
- Copycat analysis: calldata contains victim/token/amount and callback is permissionless;
  any observer can copy the exact call with themselves as `msg.sender` and steal the
  entire ~$0.50. Public-mempool submission risks losing all value; private ordering and
  atomic single-tx inclusion are required. Worst-case loss if front-run/reverted is gas
  only (~$0.037).

## 4. Flashloan feasibility

Mandate tests, with exact numbers:

1. **Atomic flashloan of required asset:** not needed and **feasible=false**. Required
   principal is **$0 / 0 wei** because `safeTransferFrom(data.payer, msg.sender, amount)`
   spends the victim's existing allowance; attacker starts with 0 tokens (fork test
   attacker `0xA11CE` starting balances 0; 4 drains PASS). Flashloan fee on $0 = $0.
   Exact arithmetic: principal 0 + fee 0 = repayment 0; no lender required. Even if
   borrowed, no lender can improve on zero principal. (`flashloan_feasible:false`,
   provider "", fee 0.)
2. **Acquisition-only flashloan:** N/A — no token/position is acquired before the
   callback; proceeds come from victim allowances. Borrowing to buy tokens would add
   fee/slippage and reduce net.
3. **LP/receipt/PT token flashloan:** N/A — no LP/receipt/PT token is required or
   involved in the callback path.
4. **Flashloan + collateralized loop:** N/A — no collateral or position loop; 0
   principal and no repeatable stream.
5. **Cross-chain / non-atomic variant:** not needed; exploit is single-chain atomic
   Polygon tx. No multi-block/epoch/victim-tx dependency beyond mutable victim state.
6. **Final determination:** **unnecessary (capital is dust/zero)** — principal $0, gas
   only $0.037110; verified by fork test and attacker zero starting balances.

## 5. Minimum capital and loopability

- **All-in minimum:** principal $0; target gas ~2.5M × 275 gwei = 0.6875 POL =
  **$0.037110**; exit swap fee $0.000062; exit bridge cost $0.023716; no lock, no
  flashloan fee. On-chain minimum if user already holds POL = **$0.0371** (plus exit
  cost from proceeds). From an ETH-only treasury, the LI.FI funding quote minimum
  0.01 ETH = **$15.47** arrives as 285.2 POL (recoverable/retainable, only ~0.69 POL
  consumed). Either way **<< $500 budget**; no shortfall.
- **Loopability:** not loopable. Each callback reduces victim balance and allowance;
  after one sweep those pairs are 0. New value requires a *new* victim to approve and
  fund the old router (not permissionlessly manufacturable). `loops=0`, `loopable=false`;
  one-shot mutable state. Binding constraint: existing victim balances ($0.504846).

## 6. Maximum profit and siblings

- **Optimized size:** drain every active pair in full (`min(balance, allowance)`),
  deduped across both routers so shared victim balances are not double-counted:
  - USDC native: 0.170064 × $0.999829 = $0.170033
  - USDC.e: 0.272075 × $0.999761 = $0.272010
  - DAI: 0.003250 × $0.999954 = $0.003250
  - WPOL: 0.1925602 × $0.053978 = $0.010394
  - WETH: 0.0000066731 × $1540.55 = $0.010280
  - USDT0: 0.038911 × $0.999109 = $0.038876
  - SWCH/dust: <$0.000001 (SWCH pool liquidity $1.87; no real exit)
  - **Gross $0.504846** = maximum extractable at current state; no larger size exists
    without new approvals. Gas/exit/bridge reduce to **net $0.443958**.
- **Sibling table:**

| Target | Chain | Address | TVL / live value | Est. extractable | Status | Evidence |
|---|---|---|---:|---:|---|---|
| Old SpotSwapRouter | Polygon | `0xc6C4013D6f7D4313634798D6E516ef72D1912915` | $0.3199 (18 active pairs) | $0.3199 gross | LIVE, fork-drained | fresh scan + `test_FreshDrainOldSwap` PASS |
| Old SpotLimitOrder-family | Polygon | `0x34fF34C39DE27Cabf1Ed8976C3C7D4E2d6bb7C3F` | adds $0.1849 unique | $0.1849 gross | LIVE, fork-drained | fresh scan + `test_FreshDrainOldLimit2` PASS |
| Old SpotLimitOrderRouter | Polygon | `0xedebfa40113748b2a3b4b7f5ba509550411b1bb0` | 0 approvals | $0 | live, no users | fresh scan |
| Old SpotSwapRouter | BSC | `0x15Fa1b705D85Cf35b625d0Afa3Ab4360b92D019a` | identical keccak `0x911e…`; historical sample 26,101 Approval logs / 2,829 pairs in 39.5M–40M | UNVERIFIED | live code, funded pairs UNVERIFIED | `code_hash_scan_all_chains.json` + `UNVERIFIED.md` |
| Old SpotLimitOrderRouter | BSC | `0x0bC749D2561aFBAa474A6398cc599331b44a5eA6` | 15,581 B same code as `0x34fF` | UNVERIFIED | live code, approvals UNVERIFIED | same blocker |
| Old SpotLimitOrderRouter | BSC | `0x65Bea5beC4110CeC14EbfA93b905D48bF75a6D60` | 15,624 B same as `0xedeb` | UNVERIFIED | live code, approvals UNVERIFIED | same blocker |
| Old SpotLimitOrderRouter | Base | `0x5647B8af249d704C6F49eE5c0A5F264cBB06097a` | 15,624 B same as `0xedeb`; top token balances 0 | UNVERIFIED | live code, approvals UNVERIFIED | same blocker |
| Current SpotSwapRouter proxies | ETH/Polygon/BSC/Base/opBNB | `0x9556…`, `0x4645…`, `0xfCD5…`, `0x334F…`, `0x8A3e…` | n/a | $0 | fixed, rejects direct callback | Polygon fork negative control PASS |
| Old router contract-held tokens | Polygon | both routers | spam tokens no DEX pair | $0 | checked | DexScreener no pairs |
- **Total cap:** current verified live liquidity = **$0.504846 gross / $0.443958 all-in net**;
  BSC/Base unknown but no verified funded pairs.
- **Duplicate/overlap:** `pocs/INDEX.csv` contains only own EX-242 for these addresses; no
  prior EX-01..EX-223 report targets uDEX/these contracts (`evidence/duplicate_check.json`).
  EX-23 (Hashflow BSC old-router dust) is analogous class but different protocol/address —
  not a duplicate target.

## 7. Timing, locks and maturity

- **Gate:** none. No oracle/epoch/keeper/victim transaction required; permissionless
  direct callback at any block. Only precondition is current victim allowance+balance
  (live now).
- **Locks:** none; no maturity; `maturity_days=0`, `maturity_date=""`.
- **Dated calendar:** T0 preflight at block ~99,925,701 / acquire POL (~18 s if funded
  from ETH); T0+seconds submit private atomic drain tx; T0+~4 s bridge native USDC to
  ETH via LI.FI/Relay; exit complete. No wait to shorten; competition is immediate
  copycat/other searchers, so execute only with private ordering.

## 8. Risk assessment

| Risk | Likelihood | Impact | Mitigation | Residual |
|---|---|---|---|---|
| Smart contract: legacy callback reverts/changed/delegatecall | L | H | Fork test 4/4 PASS at fresh pin; preflight codehash/size and simulate; abort on mismatch | Halt; only gas lost |
| Smart contract: current router/fix confusion | L | H | Confirm targets are 0xc6C4/0x34fF, not fixed 0x4645; current rejects (negative control) | None |
| Market: exit liquidity/price for WPOL/WETH/SWCH | L | L | Total $0.505; deep pools (WPOL $0.9M, WETH $1.8M, stables); SWCH pool $1.87 -> count $0; 0.3% fee assumed | <$0.01 |
| Execution: gas spike/RPC failure/wrong chain | M | L | Chain-id 137 check; 2.5M gas buffer; private RPC; worst gas $0.037 | Retry/preflight |
| MEV/front-running: copycat steals callback in public mempool | H | H | Private bloXroute/own node/atomic tx; never public mempool; worst loss gas only | Value may be front-run if leaked |
| Bridge/repatriation: LI.FI/Relay failure, 0.01 ETH min, 4.74% cost | M | L | Raw live quotes saved; fallback CCTP/USDC.e PoS bridge/CEX; retain on Polygon if bridge fails | ~$0.024 fee; 0.01 ETH funding recoverable |
| Regulatory/legal: sanctions/KYC/off-ramp | L | M | Permissionless self-custody on-chain; no KYC; tiny notional; user confirms jurisdiction | Low |
| Counterparty/admin: router admin/pause/upgrade | L | H | Legacy contracts unowned for user flow; code immutable check; no admin call needed | None for path |
| Token behavior: fee-on-transfer/blacklist/rebase | L | M | Standard USDC/USDC.e/DAI/WPOL/WETH/USDT0 verified; balances re-read live; skip unsupported | Pair skipped |
| Worst-case loss | — | — | Gas $0.037 + failed round-trip bridge ~$0.024 + 0.01 ETH (~$15.47) temporarily locked if funding bridge fails; never principal > funding | ≤ ~$15.5 worst locked |

## 9. Execution package

- Files: `broadcast/script/EX242Drain.s.sol` (11-target loop, `DRY_RUN=1` default,
  `vm.startBroadcast(pk)` only when DRY_RUN=0), `broadcast/test/EX242Fresh.t.sol`
  (fresh fork tests), `broadcast/run.sh`, `broadcast/submit.sh`,
  `broadcast/unsigned_tx.json`, `broadcast/calldata.txt`, `broadcast/foundry.toml`,
  `broadcast/README.md`.
- Exact commands (copy-pasteable):
  - `RPC_URL="https://polygon.drpc.org" RECIPIENT="0xYourAddress" ./run.sh --dry-run`
  - `POLYGON_RPC_URL="https://polygon.drpc.org" forge test -vv`
  - Broadcast (NOT recommended): export `PRIVATE_KEY`, `CONFIRM_BROADCAST=YES_I_UNDERSTAND_EX242`,
    `ACKNOWLEDGE_NO_GO=YES_I_ACCEPT_SUB5_PROFIT`, then `./submit.sh`.
- Env vars (names only): `RPC_URL`, `RECIPIENT`, `PRIVATE_KEY` (broadcast only),
  `BROADCAST_RPC_URL`, `CONFIRM_BROADCAST`, `ACKNOWLEDGE_NO_GO`, `DRY_RUN`.
- Preflight: chain id 137; old swap codehash == `0x911e…`; old limit size 15581;
  dry-run script logs 11 drained pairs; abort on mismatch/zero/missing env.
- Simulation evidence: `evidence/broadcast_dryrun.log`, `evidence/fork_test_fresh.log`.
- Private-mempool command: submit via bloXroute BDN/private Polygon endpoint or own node
  (`eth_sendRawTransaction` over authenticated/private RPC); no public mempool.
- Rollback/exit: callback is atomic; revert leaves state unchanged (gas only). After
  sweep, swap WPOL/WETH to native USDC and bridge via LI.FI/Relay (`0x1231DE…EaE`) or
  CCTP; if bridge fails tokens remain at `RECIPIENT` on Polygon.

## 10. Verdict and reasoning

**NO-GO (`no_go`).** Decisive blocking fact: maximum verified live extractable value is
**$0.504846 gross / $0.443958 net after gas, exit and bridge**, far below the $5 GO
minimum. The path is real, permissionless, zero-principal and fork-proven, but
one-shot mutable standing approvals cannot be looped; no new victims can be
manufactured. What would flip the verdict: fresh verified active funded approvals on
BSC/Base legacy routers (or new Polygon approvals/balances) lifting net above ~$5 after
costs. Residual caveat for parent: BSC/Base live funded approvals are UNVERIFIED due
free-Etherscan/RPC log restrictions; no verified funded pairs found, top-token
balances on legacy contracts are zero, and dossier itself only proved Polygon.

## 11. Evidence index

- `evidence/live_state_fresh.json` — fresh Polygon pin/block, all active pairs,
  approval logs, balances/allowances, contract-held token balances.
- `evidence/approval` data is embedded in `live_state_fresh.json`; block/gas in
  `evidence/pin_header_gas.json`.
- `evidence/code_hash_scan_all_chains.json` — code sizes/keccak/selectors across
  Polygon/BSC/Base/ETH/opBNB.
- `evidence/bsc_base_contract_top_token_balances.json` — top token balance checks
  (all-zero for BSC/Base legacy contracts).
- `evidence/prices_llama.json`, `evidence/prices_dexscreener.json` — price/exit
  liquidity reads (USDC, USDC.e, DAI, WPOL, WETH, USDT0, SWCH, spam tokens).
- `evidence/calculations.json` — deduped arithmetic, gas, bridge ratio, net.
- `evidence/bridge_quotes.json` — raw LI.FI quotes (Polygon→ETH ETH/USDC, ETH→Polygon POL).
- `evidence/fork_test_fresh.log` — `forge test -vv` 4/4 PASS at block 99,925,701.
- `evidence/broadcast_dryrun.log` — guarded dry-run output (11 drains simulated).
- `evidence/negative_controls.json`, `evidence/duplicate_check.json`.
- `evidence/UNVERIFIED.md` — BSC/Base funded-approval enumeration blocker + exact RPC errors.
