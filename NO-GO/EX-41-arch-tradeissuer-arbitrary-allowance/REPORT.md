# EX-41 — Arch (TradeIssuerV3 / TradeIssuerV2) — Polygon (sibling Ethereum)

**Verdict:** NO-GO · **Category:** no_go
**Confidence:** HIGH · **State checked at:** 2026-12-22T00:47:56Z (Polygon pin **99463301**,
hash `0xb764f4ee882f0b534f791d9a3c35bad50d8ff8d2c2b31925eae4565dd11c77c6`, timestamp
1797900476; Ethereum sibling pin **26682447**, hash
`0xdad8797f9ff96c2db79d5d57eba22dce5fb3f6376a38b2a452418be3830ea096`, timestamp 1797900467)
**Dossier:** `extractables/executable_now/EX-41-arch-tradeissuer-arbitrary-allowance.md` ·
**Broadcast package:** `broadcast/`

## 0. TL;DR

- The bug is real and still live: `TradeIssuerV3` at
  `0xdCB99117Ba207b996EE3c49eE6F8c0f1d371867A` trusts caller-supplied `_sellToken` and
  `_allowanceTarget` in `_executeInstructions`, granting unlimited ERC-20 allowance to the
  attacker contract. `ChamberGod.createChamber` is permissionless, so a fake ERC-20 + fake
  chamber using the registered `IssuerWizard` passes V3 validation; a single atomic
  constructor transaction drains all 8 value tokens.
- Live state at fresh block **99463301** is **identical** to the dossier pin 99440696:
  TI holds exactly 3,376,555,070,271,659,798 WEB3 wei, 310,096,743,616,457 CHAIN,
  27,454,984,889,392 fxADDY, 10,143,027,241,432,335 fxAEDY, 1,224 USDC, 1,000 USDC.e,
  3,041,586,392,208 WETH, 34 WBTC, and 50 POL native. Codehash is unchanged
  (`0x56aaf526ecc2e2a4eaea213e4f3341890bc9b1836ffc184ea3ee3f14d86e4d1c`), allowed targets and
  wizard registration unchanged; no inbound Transfer logs since the dossier pin.
- Fresh fork proof at **99463301**: full-token exit (including fxAEDY/fxADDY/CHAIN/WBTC pools
  the dossier did not value) yields **0.001186808478690836 WETH + 0.002521 USDC =
  $1.7679 gross** at ETH $1487.504 / USDC $0.999844. Polygon execution gas (dry-run estimate
  6,617,770 gas at 275–325 gwei live: 1.82–2.15 POL) costs **$0.10–$0.12**, leaving
  **$1.6569 on Polygon**; Relay WETH→ETH bridge quote output 0.001170405333161355 ETH plus
  origin gas 0.347267 POL and relayer fee 0.024415 USDC gives **net repatriated ≈ $1.61**.
- **NO-GO reason:** net **$1.61** is below the binding **$5 GO threshold**; the drain is
  one-shot and not loopable (after one drain only 50 POL native remains, owner-only
  `transferEthToOwner`). The 50 POL native is **not** extractable via this path. Canonical
  Polygon withdrawal (L1 claim gas ~$12 at 80 gwei) would wipe the profit; only the small
  Relay route remains positive. Ethereum TradeIssuerV2 sibling holds only 13,729 yvUSDT
  (0.01588 USDT) — dust.

## 1. Dossier re-derivation against live state

- **Protocol / chains / addresses:** Arch TradeIssuerV3 periphery on Polygon (chain id 137),
  deployment by Arch deployer lineage (`0x35620cf0...`/`0x38133faf...`), not in the DefiLlama
  adapter. Primary target **`0xdCB99117Ba207b996EE3c49eE6F8c0f1d371867A`**; owner
  `0xe560EfD37a77486aa0ecAed4203365BDe5363dbB`; `chamberGod()`
  `0x0C9Aa1e4B4E39DA01b7459607995368E4C38cFEF`; `wrappedNativeToken()`
  `0x0d500B1d8E8eF31E21C99d1Db9A6444d3ADf1270`; `getAllowedTargets()` =
  `[0x68b3465833fb72A70ecDF485E0e4C7bD8665Fc45 (Uniswap SwapRouter02),
  0xDef1C0ded9bec7F1a1670819833240f027b25EfF, 0x720128F18cf3923B0D642DB61E4501Cf9A7d3680,
  0xFdE21d887B245849E2509163582ce0Bbc90FcC4c,
  0x0000000000001fF3684f28c67538d4D072C22734]` — **identical to the dossier pin**.
- **Code hashes unchanged** (`evidence/code_hashes_pin_vs_fresh.json`):
  - TradeIssuerV3 `0xdCB...`: 8,675 bytes, keccak
    `0x56aaf526ecc2e2a4eaea213e4f3341890bc9b1836ffc184ea3ee3f14d86e4d1c` at blocks
    99440077, 99440696 (dossier) and 99463301 (fresh).
  - TradeIssuerV2 ethereum `0xbbCA...`: 8,990 bytes, keccak
    `0xc26d8cb63a695e64c57fa9bcab34e6a68f1166c1531f2928871155a5ad893aab` at 26679616 and
    26682447.
  - TradeIssuerV2 polygon `0x2b13...`: 8,990 bytes, keccak
    `0x0fa3187b19fdd580d99db01387d7f2a8c857dcee5866f04e7aef7e033c749845` at 99440077,
    99440698 and 99463301.
- **Exact bug path in the deployed verified source** (`evidence/TradeIssuerV3_verified_source.sol`,
  extracted from the verified Etherscan V2 standard-json archived at
  `research/.../work/arch/src/poly_TradeIssuerV3.sol`):
  - `mintFromToken` checks only `chamberGod.isWizard(_issuerWizard)` and
    `chamberGod.isChamber(_chamber)` (plus non-zero amounts) and pulls `_baseToken`
    (`_maxPayAmount`); it does **not** validate instruction fields.
  - `_executeInstructions` loops caller-supplied `ContractCallInstruction[]`; for each
    instruction it records `_buyToken.balanceOf(address(this))`, then calls
    `_checkAndIncreaseAllowance(address(_sellToken), _allowanceTarget, _sellAmount)` — both
    `_sellToken` and `_allowanceTarget` are attacker-chosen and unrelated to the allowed
    `_target` (SwapRouter02). `_checkAndIncreaseAllowance` sets allowance to
    `type(uint256).max` whenever `currentAllowance < _requiredAmount` (use `_sellAmount = 1`).
    `_fillQuote(_target, _callData)` only requires `_target` be in `allowedTargets`; calling
    `factory()` on SwapRouter02 returns non-empty 32 bytes (no state change), and
    `_buyToken = _sellToken` with `_minBuyAmount = 0` passes the underbuy check because the
    `balanceOf` is unchanged.
  - V3 validation bypass: `ChamberGod.createChamber(...)` is external/permissionless and only
    checks `isWizard` for the wizard list. `0x60F56236CD3C1Ac146BD94F2006a1335BaA4c449` is a
    registered wizard (`isWizard = true` live at pin); any fake ERC-20 can be the sole
    constituent with quantity 1e18 and caller as manager. `IssuerWizard.issue` mints the fake
    chamber token while pulling 1 fake token from TI; the instruction loop already granted the
    max allowances to the attacker for every real token. Attacker then `transferFrom`s each
    balance.
- **Live state reads at pin 99463301** (`evidence/live_state_reads.json`,
  `evidence/raw_rpc_reads.json`, `evidence/pinned_block_polygon_99463301.json`):
  - `eth_getBalance(TI)` = `50000000000000000000` wei = 50 POL.
  - `balanceOf(TI)` raw: WEB3 `3376555070271659798`; CHAIN `310096743616457`; fxADDY
    `27454984889392`; fxAEDY `10143027241432335`; USDC `1224`; USDC.e `1000`; WETH
    `3041586392208`; WBTC `34`; WPOL `11` (dust).
  - `ChamberGod.isWizard(IssuerWizard)` raw `0x...01` = true; owner `0xe560EfD3...`; no pause
    on TI (no pause function in verified source); `isAllowedTarget(SwapRouter02)` true.
  - `eth_gasPrice` = 275,000,000,000 wei; baseFee at pin = 250,000,000,000 wei.
  - Ethereum sibling at 26682447: `TradeIssuerV2 0xbbCA...` native 0; `yvUSDT.balanceOf` =
    13,729 raw (6 decimals; `pricePerShare` 1,156,412, `totalAssets` 4,411,623,397,353 raw);
    value = 0.013729 * 1.156412 = 0.01588 USDT; no other value tokens found in the dossier
    sweep or fresh reads.
  - `eth_getLogs` scans with `Transfer` topic and `topic2 = address` over
    (99440697..99463301) for TI, (99440078..99463301) for TIP2 and
    (26679617..26682447) for TIE returned **0 logs** — no new deposits, no prior exploit
    (`evidence/inbound_transfer_log_scan.json`).
- **Reachability / guards:** no pause/upgrade proxy on TradeIssuerV3 (runtime code immutable,
  8,675 bytes); `mintFromToken` is `nonReentrant` but our instruction target call is
  `SwapRouter02.factory()` with no reentry; `createChamber` is permissionless and succeeded on
  the fresh fork; no role or victim signature needed. The only access-controlled value is the
  50 POL native: `transferEthToOwner()` is `onlyOwner`; a random EOA call and a non-owner
  `prank` both revert in the fork test, and the fork shows 50 POL unchanged after the exploit.
- **Difference table: dossier claim vs live observation**

| Item | Dossier said (pin 99440696 / 26679616) | Fresh live observation (99463301 / 26682447) | Difference |
|---|---|---|---|
| TI codehash / size | TradeIssuerV3 verified, 8,675 bytes | exact keccak `0x56aaf5...4d1c`, 8,675 bytes; same at old pin | none |
| TI token balances | WEB3 3376555070271659798, CHAIN 310096743616457, fxADDY 27454984889392, fxAEDY 10143027241432335, USDC 1224, USDC.e 1000, WETH 3041586392208, WBTC 34 | identical at block 99463301 | none; no new deposits/theft |
| TI native | 50 POL | 50 POL (`50000000000000000000` wei) | none; still owner-only |
| Allowed targets / wizard | Uniswap SwapRouter02 allowed, IssuerWizard `0x60F5...` registered | identical list and `isWizard=true` | none |
| Ethereum V2 sibling | 13,729 yvUSDT raw | 13,729 yvUSDT raw; PPS 1,156,412 | none |
| PoC gas | 5,118,818 gas * 275 gwei = 0.001407675 POL (~$0.00008) | same gas scale; arithmetic is **1.407675 POL (~$0.079)**; script dry-run estimates 6,617,770 gas | dossier understated gas by **1000x**; net still < $5 |
| Exit valuation | ~$1.4–1.9 from WEB3 only; ignored CHAIN/fx tokens/WBTC (called negligible) | full exit of all 8 tokens = **0.001186808478690836 WETH + 0.002521 USDC = $1.7679 gross** | we found additional reachable pools for CHAIN/fxADDY/fxAEDY/WBTC; gross slightly higher; still < $5 |
| Dossier verdict | EXTRACTABLE (positive after gas) | **NO-GO** under campaign $5 threshold + one-shot | profit below $5; repatriation cost considered |

## 2. Cross-chain funding and repatriation (ETH treasury)

- **ETH → Polygon (gas POL):** attacker needs **no principal**, only ~2–2.5 POL for the
  deployment/exploit tx (dry-run estimates 6,617,770 gas; at 275–325 gwei = 1.82–2.15 POL,
  $0.102–$0.120 at POL $0.05589). Live Relay intent quote
  (`evidence/relay_eth_to_polygon_0.01eth.json`, requestId
  `0x1797901442497641edc402c26df25e9e09154551d57b070dab80b8ff4b6f7ab8`): **0.01 ETH ->
  265.004212841974508133 POL**, fill **~1 s**, total impact **-$0.067992 (-0.46%)**, relayer
  fee 0.000032397224592145 ETH (~$0.048), L1 gas 0.000005098631581248 ETH (~$0.008), minimum
  output 259.704 POL. The leftover POL can be returned/reused; a smaller bridge (e.g. 0.001
  ETH) is conceptually enough for gas but the live quote we captured uses 0.01 ETH.
  - Fallback: Polygon PoS Portal bridge (Ethereum→Polygon deposit ~10–30 min, L1 gas only;
    Polygon PoS uses checkpointed exit for withdrawals) or a CEX withdrawal (KYC + fee
    >$0.50, likely wipes profit).
  - Gas token acquisition: Relay swaps ETH→POL directly; no WETH unwrap needed.
- **Polygon → Ethereum (profit repatriation):** full exit WETH
  `0.001186808478690836` + USDC `0.002521`; live Relay quote
  (`evidence/relay_polygon_weth_to_eth.json`, requestId
  `0x1797902596fefd11cb3776a4c9cf85fe7d9203483aa6bb41113203198d15eed1`): input WETH -> **0.001170405333161355 ETH**
  on Ethereum, fill **~4 s**, total impact **-$0.026302 (-1.50%)**, origin gas
  **0.34726716636428234 POL** (~$0.019), relayer fee **0.024415 USDC** (~$0.024), minimum
  output 0.001129207065434076 ETH. Start with the WETH→USDC/USDC.e swap already done on
  Polygon; USDC 0.002521 can stay or be bridged separately.
  - Net repatriated calculation: 0.001170405333161355 ETH × $1487.504 = $1.74099 +
    $0.002521 - execution gas $0.11096 - Relay origin gas $0.01941 = **$1.6131**.
  - Fallback: canonical Polygon PoS bridge withdrawal (checkpoint ~1–3 h + L1 claim
    transaction). At ETH 80.37 gwei, a ~100k-gas L1 claim ≈ 0.008 ETH ≈ **$11.9**, almost 7×
    the entire gross loot; a CEX withdrawal fee is similarly >$0.50–$2. So canonical/CEX
    repatriation is **negative**; only the small Relay/Across intent path leaves ~$1.61.
- **Net repatriated value after all bridge/swap costs:** **$1.613** (plus possible dust if
  gas lower, max ~$1.65). Capital budget: gas + bridge fees ~$0.13 consumed; bridge
  principal is recoverable; fits $500 trivially.

## 3. Private mempool / front-running

- **Polygon EVM:** do not submit to the public Polygon mempool. Primary exact private route:
  **bloXroute Polygon Private Transactions**, RPC `https://api.blxrbdn.com/`, method
  **`polygon_private_tx`** with `params.transaction = <raw signed tx without 0x>` and
  `Authorization` header; bloXroute docs (captured 2026-12-22) state entry-tier pricing
  **$0.060 attempted/non-landed, $0.240 landed** per tx (prepaid balance required). Exact
  command pattern is in `broadcast/README.md` (uses env names only). This paid endpoint/auth
  was not exercised live: **UNVERIFIED** live submission, but documented exact.
- **Alternative:** Polygon Labs' native Private Mempool (Q2/2026 reports: direct routing to
  block producers, free tier, one RPC URL swap). Exact public RPC URL was not published in the
  material we could fetch, so the endpoint is **UNVERIFIED**; only use after confirming with
  official docs. Fallback: own Bor node with local private tx submission or a validated
  private provider. Private tx cost ($0.06–$0.24) further trims ~$1.61 by up to $0.24; still
  positive, still < $5.
- **Copycat/front-run analysis:** the attack is a single deployment tx whose constructor
  creates a fake token, calls `createChamber`, calls `mintFromToken` with
  `_allowanceTarget=this contract`, and drains every token atomically. If the tx is visible in
  the public mempool, a searcher can copy the instruction array with their own
  `_allowanceTarget` and submit a higher-fee copycat; once mined, the original attacker's drain
  finds TI empty. Since the profit is ~$1.77 gross, a copycat is economically irrational unless
  they are already running bots, but the attack surface is real; private submission is
  mandatory. Inside the transaction no reentrancy/ordering window exists; external
  `factory()` call has no state effect. A sandwich of the four exit swaps is also possible if
  the deployment/swap tx is public; private mempool avoids it. State-changing `mintFromToken`
  is `nonReentrant`; the attacker only calls it once.

## 4. Flashloan feasibility

- **Hypothesis tested:** flashloan of WEB3 or a stablecoin / WETH to fund the exploit.
- **Result: unnecessary (capital is dust / zero principal).** The attack requires no token
  principal; the only cost is gas (~1.8–2.2 POL ≈ $0.11) plus fake-token/chamber deployments,
  which are self-created. A flashloan would add a lender premium and wrapper gas for zero
  benefit. For completeness: Aave V3 Polygon flashloan premium 5 bps of any notional would
  exceed the 0.11 gas budget if borrowing even ~$25; Balancer 0% still adds receiver/repay
  overhead; Uniswap V3 flash 0.01% needs a callback contract. None can beat self-funded gas.
- **Variants:** acquisition-only flashloan (not needed; tokens are already in TI and drained
  with zero upfront purchase); LP/receipt-token flashloan (not applicable; no LP position
  needed); collateralized loop (not applicable; no collateral); non-atomic variant (the bug is
  atomic and single-transaction; no victim or wait).
- **Verdict:** **not feasible/not needed** (flashloan_feasible=false; fee $0).

## 5. Minimum capital and loopability

- **All-in minimum capital:** zero principal + ~2–2.2 POL execution gas (~$0.11–$0.13) +
  bridge/repatriation fees ~$0.02–$0.05 + small gas buffer. If starting from Ethereum without
  POL, bridge 0.01 ETH (~$14.79) via Relay to 265 POL; after spending ~2 POL and returning
  the rest, **net consumed capital ≈ $0.15**; peak working balance for the 0.01-ETH quote is
  $14.79, comfortably inside the $500 budget. Even at worst-case Forge max fee 575 gwei
  (3.805 POL ≈ $0.213) plus fees, <$1.
- **Fits $500? Yes** (no shortfall).
- **Loopability: NO.** TradeIssuerV3 currently holds exactly one set of token balances; the
  drain pulls each balance to zero (`ti_web3_after=0`, all tracked tokens 0). After the tx,
  only 11 wei WPOL dust and the **50 POL native** remain; native is only withdrawable via
  owner-only `transferEthToOwner()` (verified revert for random/other caller). There is no
  repeatable loop, no share/receipt position, no function to redeposit into TradeIssuerV3
  without the owner or a future user transferring tokens into the contract. The persistent
  max allowance can steal **future** deposits after this transaction, but at current state
  there is zero remaining source of value. Loops = 0; stop condition = one drain tx.
  If one counts hypothetical future inflows, that is an owner/user behavior dependency and
  cannot be assumed; not a GO.

## 6. Maximum profit and siblings

- **Optimized size against live liquidity:** no size decision for the drain (balance is
  fixed); the optimization is exit routing. At pin 99463301:
  - WEB3/WETH fee-3000 pool `0x2ffdf6...` has 0.004300 WETH + 10.756 WEB3 (~$11.3 reserve);
    fee-10000 pool `0x6d543f...` has 0.008035 WETH + 22.958 WEB3 (~$23.8 reserve). Selling
    3.376555 WEB3 all in one pool gives ~0.000931 WETH (1%) / 0.001088 WETH (0.3%); splitting
    **25% to 0.3% pool + 75% to 1% pool** is optimal among tested split grid (`evidence/exit_liquidity_pools.json`,
    fork log lines) and yields **0.001119027531950692 WETH** for WEB3 (before adding the other
    assets).
  - Additional pools found: CHAIN/WETH fee-3000 gives 1,371,446,968,406 wei WETH; fxADDY/USDC
    fee-500 gives 299 raw USDC; fxAEDY/WETH fee-500 gives 53,368,976,025,694 wei WETH;
    WBTC/WETH fee-500 gives 9,998,937,353,836 wei WETH; USDC.e/USDC fee-100 gives 998 raw
    USDC. Stolen 3,041,586,392,208 WETH wei stays as WETH. **Total WETH
    0.001186808478690836 + USDC 0.002521 = $1.7679 gross.**
  - Maximum gross is bounded by these balances; no other value tokens in TI (only 11 wei
    WPOL dust plus spam tokens not included by the dossier sweep). **Max net after execution
    gas + Relay bridge = $1.613**; this is the figure used in verdict.json (rounding $1.61).
- **Sibling table (fresh check; Arch periphery routers scanned from `addresses/arch.json` at
  pins; full list in `evidence/siblings_live.json`):**

| Target | Chain | Address | TVL / live value | Estimated extractable at pin | Status / evidence |
|---|---|---|---|---|---|
| TradeIssuerV3 (primary) | Polygon | `0xdCB99117Ba207b996EE3c49eE6F8c0f1d371867A` | 50 POL (owner-only) + 8 value tokens gross ~$1.77 | **$1.61 net** (gross $1.7679, gas+bridge $0.155) | live; atomic exploit fork-proven |
| TradeIssuerV2 | Ethereum | `0xbbCA2AcBd87ce7A5e01fb56914D41F6a7E5c5a56` | 13,729 yvUSDT raw = **0.01588 USDT** | ~$0.0159 gross, <$0.01 net after Ethereum gas (~$0.08 at 80 gwei*100k) | same bug, no chamber check, but dust; not material |
| TradeIssuerV2 | Polygon | `0x2b13d2b9407d5776b0bb63c8cd144978b6b7ce58` | scam tokens only (2,999.9e18 baseusd.org, 1 raw) | $0 | live code identical (8990 bytes), no value |
| Old TradeIssuer | Polygon | `0x548dda8F7995aAd2974aBD23d6aAaC958b1Cde5B` | 3,043 raw USDC.e ($0.003) | $0.003 gross, <$0 | old fixed-target flow, dust |
| Old TradeIssuer | Polygon | `0x70ad9206158a78dAbEFb7EC02130715EBAdA18c8` | 0.01 POL native ($0.00056) | $0 | old flow, native owner-only/dust |
| Old TradeIssuerV3 | Polygon | `0xc5f254ff1fbc3c42d655cc2bbc8008f4a1e3a2ab` | empty | $0 | no balance |
| Other Arch routers/periphery (36 polygon / 2 eth from addresses/arch.json) | Polygon/Ethereum | `0xc7710e3a9efaec22dacad63705f6fcefede0b9d5` etc. | largest extra: 0.458276969 WPOL ($0.0256) + 0.0014095 POL ($0.00008) at `0xc771...`; otherwise dust/empty | $0.026 gross max | no comparable TradeIssuer; all dust/role-gated; `addresses/arch.json` scan output |
| Role-gated Arch bridges | Ethereum | `0xe2c7d07b...`, `0xd328e6fb...`, `0x2e22fc9b...` | 0.258459 WETH + 49.615552 USDC + 18.137 ADDY; 0.1 ETH; 0.358469 USDC | not extractable | dossier verified all state-changing selectors revert for random caller; outside this bug |
| Strategy/other Arch chambers | Ethereum | `0x4e39...` etc. | strategy 4 wei WBTC + Fraxlend shares, no unprivileged exit | $0 | dossier audit; no TradeIssuer bug |

- **What caps the total:** current TI balances; WEB3 exit pool depth (thin ~$35 total WETH
  reserves across the two live pools); owner-only native POL; Ethereum gas for canonical
  repatriation. No new high-value sibling found.

## 7. Timing, locks and maturity

- **Gate:** none. The exploit is permissionless, one-transaction, atomic; `createChamber` is
  callable immediately and `mintFromToken` has no time/epoch/oracle gate. Best execution
  window: anytime while state/codehash unchanged; choose low Polygon base fee (live base
  250 gwei, priority ~25–75 gwei) and private submission.
- **Locks > 24 h:** none; no waiting, no epoch, no maturity. (`maturity_days=0`,
  `maturity_date=""`).
- **Dated execution calendar (if one were to execute despite NO-GO):**
  - T0 (2026-12-22T00:47Z pin; any later state after preflight): prepare on Ethereum, bridge
    0.01 ETH → POL via Relay (~1 s, 265 POL; keep ~2.2 POL for gas), prepare `ArchDrainExecutor`
    creation data with payout address.
  - T0 + few seconds: submit deployment tx privately (bloXroute `polygon_private_tx` or
    Polygon private mempool endpoint if verified); atomic constructor drains + swaps; WETH
    and USDC land at payout.
  - T0 + ~1 min: prohibitively small USDC stays; bridge WETH→ETH via Relay (~4 s), receive
    ~0.0011704 ETH; optionally bridge remaining ~0.003 USDC or leave dust.
  - T0 + ~5 min: total net ~$1.61 on Ethereum. Stop; do not attempt canonical withdrawal
    ($12 L1 claim).
- **Gate cannot be manufactured/waited out:** N/A (no gate). Economic wait not applicable.

## 8. Risk assessment

| Risk | Likelihood | Impact | Mitigation | Residual |
|---|---|---|---|---|
| Smart contract: unexpected code upgrade/guard/state change | L | H | runtime codehash check at preflight + script require; fork proof at pin; immutable verified non-proxy | state could change between preflight and broadcast; abort in preflight; very low likelihood |
| Smart contract: non-standard token behavior/blacklist during `transferFrom` | L | M | per-token low-level pull; continue on failure; fork-tested all 8 tokens | USDC/USDC.e/WBTC standard; possible blacklist of attacker would leave dust |
| Market: ultra-thin WEB3/WETH pools / slippage / no exit | M | M | exact fork exit split 25/75 across two pools; included all token pools; no reliance on spot mark | exit value $1.77 gross; can fall if pools move; contract catches swap failure and returns tokens |
| Market: price of WEB3/ETH moves before tx | M | L | preflight quotes/pools and simulate; tiny secured size; ~$1.61 net is small | still <$5 threshold regardless |
| Execution: gas spike / RPC / nonce / key handling | M | L | gas price cap/dry-run; chain-id check; env-only key; preflight state checks; do not use public mempool | failed tx loses ~$0.10 gas; key handling is user-side risk |
| MEV/front-running: public mempool copycat replaces `_allowanceTarget`; exit swap sandwich | H (if public) | H (erases 100%) | private bloXroute `polygon_private_tx` or verified Polygon private endpoint; single atomic constructor tx; no public broadcast | paid private route $0.06–$0.24 reduces net; endpoint/auth not live-tested (UNVERIFIED); private provider can censor/fail |
| Bridge: Relay intent failure/rate limit; canonical withdrawal L1 gas $12 > profit | M | M | Relay quote fill ~4 s; fallback hold WETH/USDC on Polygon or Across/Socket; do not use canonical withdrawal | if all intent routes fail, value remains on Polygon, not Ethereum; still unrealized |
| Regulatory/legal: sanctions/AML/KYC; token classification of Arch tokens / airdrops | L | L | permissionless self-custody, no KYC; avoid sanctioned addresses; hold tokens directly | no KYC in DeFi route; CEX fallback requires KYC; no legal opinion obtained |
| Counterparty/admin: owner sweeps TI tokens (`transferERC20ToOwner`) or removes allowed targets | M | H (relative to ~$1.77) | preflight checks balances/allowlist; atomic tx | owner can front-run/state-change; no guarantee; just aborts/zero loot |
| Counterparty: ChamberGod wizard registration removed / chamber creation paused | L | H | preflight `isWizard` + `createChamber` fork proof | admin could change registration; preflight abort; script requires wizard=true |
| Exit liquidity concentration / pool state | M | M | two active pools + extra token pools; simulated exact swaps; contract catches failed swaps | a pool could be drained/disabled between simulation and execution; tokens still delivered to EOA for manual exit |

- **Worst-case loss including gas/bridge:** if the tx reverts or loot is empty after state
  change, loss is execution gas (~$0.10–$0.21 at 575 gwei worst) + optional bridge quote fees
  (~$0.07) ≈ **~$0.28**; no purchased principal/assets. If using a paid private tx and it
  doesn't land, add up to $0.06–$0.24 (bloXroute fee) => worst ~$0.52. This is the only real
  downside, not loss of the ~$1.77 (which is pure upside). Risk dominated by low absolute
  value vs $5 threshold, not a large loss.

## 9. Execution package

- **Files** (`broadcast/`): `README.md`, `foundry.toml`, `run.sh`, `submit.sh`,
  `src/ArchDrainExecutor.sol`, `script/ArchDrain.s.sol`,
  `test/ArchForkVerification.t.sol`, `unsigned_tx.json`, `calldata.json`, vendored
  `lib/forge-std/`. `evidence/` holds pinned block JSONs, live state, source, fork log,
  dry-run log, calculations, exit pools, prices, Relay quotes, sibling scan, UNVERIFIED notes.
- **Exact commands:** see `broadcast/README.md` and below.
  ```bash
  cd broadcast
  export RPC_URL="<polygon-rpc-chainid-137>"
  export SENDER="<your-address>"
  ./run.sh --dry-run
  # pinned fork proof + controls (export PIN_BLOCK=99463301, RPC_URL archive)
  forge test --match-contract ArchForkVerificationTest -vv
  # broadcast only with double acknowledgement (NOT RECOMMENDED — NO-GO):
  export PRIVATE_KEY="<env-only>"
  export BROADCAST_RPC_URL="<private-rpc>"
  CONFIRM_BROADCAST=YES ACKNOWLEDGE_NO_GO=YES_I_UNDERSTAND_BELOW_5USD ./submit.sh --broadcast
  ```
- **Preflight checks / expected output:** chain id 137; TI codehash
  `0x56aaf526...4d1c`; `isWizard(IssuerWizard)=true`; `isAllowedTarget(SwapRouter02)=true`;
  `WEB3.balanceOf(TI)>0`. Dry-run logs at fresh block 99464498:
  `TI_WEB3_before=3376555070271659798`, `TI_USDC_before=1224`,
  `payout_WETH_delta=1186820806796454`, `payout_USDC_delta=2521`. Forge estimate:
  6,617,770 gas. Pinned test at 99463301 logs `executor_weth_out=1186808478690836`,
  `executor_usdc_out=2521`, `ti_web3_after=0`, `ti_pol_before/after=50000000000000000000`.
- **Abort conditions:** any codehash/allowed/wizard/balance change; wrong chain id; missing
  env vars for selected mode; dry-run without SENDER; broadcast without all three
  `CONFIRM_BROADCAST=YES`, `ACKNOWLEDGE_NO_GO=YES_I_UNDERSTAND_BELOW_5USD`, `PRIVATE_KEY`.
- **Simulation/fork evidence:** `evidence/fork_exploit_and_controls.log` (6 tests:
  exploit_and_exit, all_token_exit, broadcast executor, invalid wizard control, disallowed
  target control, owner-only native control — all pass), `evidence/broadcast_dryrun.log`.
- **Private-mempool submission command:** see `broadcast/README.md` §Private mempool; exact
  documented bloXroute `polygon_private_tx` curl pattern (Authorization env only). `run.sh
  --broadcast` supports a `BROADCAST_RPC_URL` private proxy; do not use a public Polygon RPC.
- **Rollback/exit plan if first tx lands but swap fails:** constructor catches each swap
  failure; all 8 tracked tokens are still transferred to payout. Swap manually on Uniswap V3
  (WEB3 fee 3000/10000, CHAIN fee 3000, fxADDY fee 500, fxAEDY fee 500, WBTC fee 500,
  USDC.e fee 100) or hold; no admin/owner function exists in executor to roll back. If first
  tx reverts, no funds spent except gas; no state changed. If owner sweeps tokens before tx,
  abort; do not retry without re-preflight.

## 10. Verdict and reasoning

**NO-GO (`no_go`, confidence HIGH).** The exploit is real, permissionless, atomic, and still
live on deployed Polygon bytecode; fresh fork and broadcast-contract tests pass and drain all
8 token balances, while the owner-only 50 POL remains. The decisive blocking facts:
1. **Net realizable value $1.61** ($1.7679 gross exit; $0.111 Polygon execution gas at
   conservative 6.617M gas × 300 gwei; $1.7547 before origin gas after Relay WETH→ETH quote
   output 0.001170405333161355 ETH + USDC $0.0025; minus Relay origin gas $0.0194) is far
   below the campaign **$5 GO threshold**.
2. **One-shot, not loopable:** after the drain TI is empty except 11 wei WPOL and 50 POL
   native that only the owner can withdraw; no repeatable loop or current-state second drain.
3. **Repatriation cost:** canonical Polygon withdrawal L1 claim gas ~$12 exceeds gross; even
   with the cheapest Relay route the net is only ~$1.61. Paid private submission may add
   $0.06–$0.24.
4. **Target remains live** (codehash/state unchanged; 0 inbound logs since pin). If the owner
   sweeps tokens/removes allowed targets, or a large user deposit occurs (no current sign), the
   state changes. To flip to GO, a new deposit of ≥ ~$5+ value tokens (after gas/bridge) would
   be needed **and** state would need re-verification; no such deposit exists now.
- **Residual caveats parent must know:** verified source extracted from the archived
  Etherscan V2 standard-json; source-to-bytecode compile equivalence not locally recompiled
  (**UNVERIFIED**, but deployed behavior is fork-proven). bloXroute paid `polygon_private_tx`
  endpoint/auth/pricing and Polygon native Private Mempool endpoint are documented but not
  live-tested. The fork RPC pin `99463301` uses a paid dRPC archive URL from `.env` only (no
  URLs/keys in files). The 50 POL is real but inaccessible. Do not promote to GO on the
  dossier's >$1.4 claim; that ignored the $5 threshold and mis-scaled gas by 1000×.

## 11. Evidence index

| File | Contents |
|---|---|
| `evidence/pinned_block_polygon_99463301.json` | raw Polygon block header at pin 99463301, hash `0xb764...77c6`, timestamp 1797900476 |
| `evidence/pinned_block_ethereum_26682447.json` | raw Ethereum block header at pin 26682447, hash `0xdad8...0ea096`, timestamp 1797900467 |
| `evidence/code_hashes_pin_vs_fresh.json` | code lengths/keccak for TI V3/V2, ChamberGod, IssuerWizard, old TradeIssuers at dossier vs fresh pins |
| `evidence/live_state_reads.json` | live native/token balances, owner, allowed targets, wizard, ChamberGod, gas/baseFee, yvUSDT PPS |
| `evidence/raw_rpc_reads.json` | method/params/results summary of pinned eth_getCode/getBalance/call reads |
| `evidence/TradeIssuerV3_verified_source.sol` | verified source of TradeIssuerV3 (from archived Etherscan V2 JSON) |
| `evidence/TradeIssuerV2_verified_source.sol` | verified source of TradeIssuerV2 (Ethereum/Polygon sibling) |
| `evidence/inbound_transfer_log_scan.json` | empty eth_getLogs Transfer scans (TI/TIE/TIP2) from dossier pin+1 to fresh pin |
| `evidence/exit_liquidity_pools.json` | pool addresses, tokens, fees, slot0, liquidity, reserves at 99463301 |
| `evidence/geckoterminal_web3_pools.json` | GeckoTerminal WEB3 token/pools data |
| `evidence/prices_defillama.json` | DefiLlama prices used (ETH $1487.504, POL $0.05589, USDC $0.999844, WBTC $44,990.96, WEB3 via Gecko $0.56886) |
| `evidence/fork_exploit_and_controls.log` | `forge test` log at pin 99463301: exploit and full exit, broadcast executor gas 5,431,299, controls invalid wizard / disallowed target / owner-only native all pass |
| `evidence/broadcast_dryrun.log` | `run.sh --dry-run` at fresh block 99464498: preflight + deltas + gas estimate 6,617,770 |
| `evidence/calculations.json` / `evidence/calculations.md` | exact arithmetic gross $1.767903, gas, net Polygon $1.656943, net repatriated $1.613134 |
| `evidence/relay_eth_to_polygon_0.01eth.json` | raw Relay quote 0.01 ETH -> 265.004 POL, fees/time |
| `evidence/relay_polygon_weth_to_eth.json` | raw Relay quote full WETH exit -> 0.001170405 ETH, fees/time |
| `evidence/siblings_live.json` | Arch router/periphery balance scan at both pins + old TradeIssuer dust |
| `evidence/poly_ti_inbound_transfer_logs.json` | raw empty Transfer scan for TI 99440697..99463301 |
| `evidence/UNVERIFIED.md` | exact blockers/items not verified live |

**UNVERIFIED blockers (exact):**
1. Verified source ↔ deployed bytecode local recompilation not performed (missing full
   archived dependency graph); deployed runtime behavior is fork-tested at block 99463301.
   Exact blocker: archived verified source standard-json is not a self-contained Foundry build.
2. bloXroute Polygon `polygon_private_tx` auth endpoint and per-tx pricing were taken from
   public docs, not exercised with a live account/transaction; live submission/auth not tested.
   Exact blocker: no bloXroute account/authorization header in workspace.
3. Polygon native Private Mempool exact RPC endpoint URL not published in fetched docs; mark
   endpoint as UNVERIFIED until official docs confirm.
4. Relay quotes are live API responses, not executed cross-chain transfers; actual fill amount
   may vary with price/fee and destination block state. Exact blocker: no broadcast performed
   (hard rule: read-only; never broadcast).
5. Fresh fork test uses `RPC_URL` archive; public RPC could not serve historical state after
   pruning; reproducibility requires an archive Polygon RPC. The pinned numbers are evidenced
   by raw JSON/fork log.
6. `evidence/prices_defillama.json` and Gecko values are point-in-time prices; net will move
   with ETH/POL/USDC; at any price, gross remains ~$1.5–1.9 and below $5.
