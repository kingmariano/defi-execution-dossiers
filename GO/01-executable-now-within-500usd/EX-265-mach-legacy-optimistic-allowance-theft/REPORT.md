# EX-265 — Mach — Arbitrum/Optimism/Base/Polygon (+Avalanche/Celo)

**Verdict:** GO · **Category:** `executable_within_budget`
**Confidence:** HIGH · **State checked at:** 2026-12-30T05:39:05Z / pins: Base **77061197**, Optimism **161501917**, Arbitrum **537916435**, Polygon **99927600**, Avalanche **104417540**, Celo **86696181**
**Dossier:** `extractables/executable_now/EX-265-mach-legacy-optimistic-allowance-theft.md` · **Broadcast package:** `broadcast/`

## 0. TL;DR

Mach's legacy "Optimistic Contract" `SimpleTradeContract` still exposes unauthenticated
`proposeMatch` / `executeMatch` / `finalizeMatch` with `VERIFY_WINDOW=0`, `CHALLENGE_WINDOW=0`,
attacker-chosen `receiver`, and no order-seller check. `proposeMatch` spends the seller's standing
allowance for **any partial `src_match <= amount-settled`** and pulls the same amount from the
caller; `executeMatch`+`finalizeMatch` then pay the caller **2×src_match**, netting **+src_match**
and leaving the seller down `src_match`. The dossier only scanned Arbitrum/Polygon and filtered
out partial-cap groups, reporting $3.84 and stopping short of $5.

Fresh live scans at the pins above find the bug live on **Base, Optimism, Arbitrum and Polygon**
(plus marginal Avalanche/Celo; Scroll has zero orders; BSC log scan UNVERIFIED). At the pins:

- Victim-order path: **24 orders** yielding **$12.1705** gross after live DEX exits
  (Base $6.8306 from 4.6794 USDM + 2.1896 USDbC; Arbitrum $2.6323; Polygon $1.5095; Optimism
  $1.1981), **$11.56 net** after $0.0703 Across fees, conservative target gas $0.3961, and
  L1/funding swap costs.
- Same-contract **self-match residual** path: the legacy contracts hold **crvUSD 3.1095 (Arb),
  crvUSD 3.0001 (Polygon), USDM 0.0639/0.4411/0.0243** and other balances; an attacker can
  `placeTrade` their own order and self-match to drain the contract's own ERC20 balance (fork
  proven on Base USDM: 0.441147463011641492 drained to 0). Conservative 2% haircut net **$6.95**.
- **Expected net now = $18.51** (max $18.51), with **minimum capital ≈ $13.62** (working capital
  $12.72 + gas/bridge float ~$0.90), far under the $500 budget. Flashloans are **unnecessary**
  (capital is dust vs $500; Balancer V2 Vault holds 0 USDM and 0-fee USDC/USDT, Aave V3 charges
  5 bps; exact lender balances/fees in `evidence/flashloan_lenders.json`). No lock, no maturity,
  no loop. **GO / executable_within_budget**, confidence HIGH.

## 1. Dossier re-derivation against live state

### Addresses, pinned state, deployed code

| Chain (id) | Legacy `SimpleTradeContract` | Code size / runtime hash | Fresh pin (block hash, ts UTC) |
|---|---|---|---|
| Base (8453) | `0xB6A80EfAAB1d5CC7fC337b9924ef218547F6E9B8` | 16,997 B / `0x93c930bcc739416aaea9ed1def7489f2a995ad839de01a89e223ec690601f3d9` | **77061197** / `0xbac82a57…`, 2026-12-30T03:50:15Z |
| Optimism (10) | `0x724c01BCB2cF888a6397AB6965E2d62472Ac8C74` | 19,381 B / `0xb6164f2d922b418984286e634999af69797a4450cdd23860c97fba2b27e478df` | **161501917** / `0x5622f307…`, 2026-12-30T03:50:11Z |
| Arbitrum (42161) | `0xA9C5B8D8A0aabB85A2A6b4fd1d16890228553649` | 19,381 B / `0xb6164f2d…` | **537916435** / `0xfc07dcbd…`, 2026-12-30T02:08:52Z |
| Polygon (137) | `0x16bD9824C888b9b1c946F6AbA4BE0879B6C23fD4` | 19,381 B / `0xb6164f2d…` | **99927600** / `0xfcdf3461…`, 2026-12-30T02:15:36Z |
| Avalanche (43114) | `0x2233D245A741d8eBe949909C1F24cB0e4d7AdD16` | 19,381 B (same legacy family) | **104417540** / `0xc9a86f2f…`, 2026-12-30T02:15:40Z |
| Celo (42220) | `0x8c52E3b69709aaB91DF874Af3E64c0c0f1C370F1` | 16,997 B variant | **86696181** / `0xd388e176…`, 2026-12-30T02:15:39Z |
| Scroll (534352) | `0x5C17b38e0FdC056A714b9dbEced71946d4Fa9b` | variant | **37391022**, `eth_getLogs(0..pin)` returns `[]` (zero `OrderPlaced` logs) |
| BSC (56) | `0xF2c5B1086748CD877ddD458d21647E12b40d6a9d` | 16,997 B / `0x3a5c31510ade8d16e12364202dd58940b19abfe6f75de52386c3257d25e56f97` | latest 142311452; DAI 0.0001 contract balance; **UNVERIFIED** order log scan |

Deployed source for the exact Arbitrum/Base bytecode (verified source snapshots in dossier
evidence `sources/42161_...sol`, `sources/8453_...sol`) contains:

```solidity
uint public constant VERIFY_WINDOW = 0;
uint public constant CHALLENGE_WINDOW = 0;
function proposeMatch(..., uint src_match, address receiver) public returns (uint nonce) {
  Order storage order = book[lz_cid][sell_token][buy_token].orders[src_ix];
  require((order.amount - order.settled) >= src_match, "!yo");
  // Match.payee = receiver (attacker), Match.guarantor = msg.sender (attacker)
  order.settled += src_match;
  transferFrom(sell_token, order.sender, src_match);   // spends seller allowance
  if (msg.sender != order.sender) transferFrom(sell_token, msg.sender, src_match);
}
function executeMatch(...) public {
  require(_match.executed == false, "!match has already executed");
  // VERIFY_WINDOW=0 -> no guarantor restriction
  _match.executed = true;
  transferTo(sell_token, _match.payee, subFee(_match.src_q, order.guarantor_fee)); // attacker receiver
}
function finalizeMatch(...) public payable {
  require(msg.sender == _match.guarantor, "!g");
  require(block.number >= _match.block_number + CHALLENGE_WINDOW, "!e1"); // 0
  require(!_match.locked && _match.executed, "!e2");
  _match.locked = true;
  transferTo(sell_token, msg.sender, addFee(_match.src_q, order.guarantor_fee)); // attacker guarantor
}
```

`subFee(s,fee) + addFee(s,fee) = (s - floor(s*fee/10000)) + (s + floor(s*fee/10000)) = 2s`
exactly for all `s` and fee=1 bp. Attacker starts with `s`, proposes (spends `s`, receives `2s`
net across execute/finalize) → net **+s**. `src_match` is arbitrary up to
`amount - settled`, so **partial-cap groups** are exploitable with `s = min(unsettled, balance,
allowance)`.

**Second path (self-match residual):** attacker calls public `placeTrade(sell_token, buy_token,
lz_cid, s, price, fee)` to create their own order at index 0, then `proposeMatch` with
`msg.sender == order.sender` (so only the attacker's `s` is pulled once), `executeMatch` and
`finalizeMatch`; contract pays `2s` against `s` received → net contract loss **s**, attacker gain
**+s**, capped by contract's ERC20 balance. Fork proof at Base pin 77061197:
`contract_balance_before 441147463011641492 -> 0`, `attacker_net_gain 441147463011641492`
(`evidence/fork_selfmatch.log`).

### Live fork proof

- `evidence/fork_tests.log`: at Base pin 77061197, `test_base_usdm_0xa907` PASS
  (`victim_loss 2443066686546640487`, `attacker_net_gain 2443066686546640488`, 1 wei USDM
  share-rounding), `test_base_usdbc_0x3e029` PASS (1,189,551 exact), `test_optimism_usdt_0x3e029`
  PASS (999,800 exact). Legacy balances unchanged except 1 wei USDM rounding.
- `evidence/fork_batch_base_optimism_polygon.log`: full `MachBatch` sweep scripts on forks at
  pins: Base 5 orders gain `4,679,431,962,915,873,592` USDM + `2,189,609` USDbC (gas 2,173,975);
  Optimism 2 orders gain `1,198,900` USDT (gas 1,197,155); Polygon 4 orders gain `1,347,618`
  USDC + `162,015` USDT0 (gas 1,986,202).
- `evidence/fork_batch_arbitrum.log`: Arbitrum 13 orders gain `2,400,000` USDC + `232,500`
  USDT (gas 4,154,587). This fork test used **latest** Arbitrum state (publicnode requires a
  personal token for historical state); fresh pinned balances/orders were read at block
  537916435 in `evidence/live_state_arbitrum.json`.

### Dossier reconciliation — material errors found

| Dossier claim | Fresh live observation | Difference / correction |
|---|---|---|
| Only Arbitrum + Polygon legacy deployments are exploitable; Optimism/Avalanche are "live", Base/BSC/Celo/Scroll "variant code hashes" but not economically scanned | **Base is the largest target** (5 orders = $6.8306 exit gross + $0.55 residual); Optimism $1.1981 + $0.029 residual; Avalanche/Celo marginal; Scroll zero logs | Dossier omitted Base/Optimism/variant-chain order scans; full gross victim path is $12.1705, not $3.84295 |
| Arbitrum extractable = 2,642,850 raw = $2.64285 | Fresh Arb caps: USDC 2,400,000 + USDT 232,500 = **2,632,500** ($2.6325). Group `0x8d682…` USDT 10,350 from dossier pin no longer present/exploitable; new 0xb200 USDM 1 wei negligible | −10,350 raw USDT (−$0.01035) from dossier pin; 0x886431 has 23 orders now but same balance cap 202,500 |
| Polygon extractable = 1,200,100 raw = $1.2001 (only 0x886431 USDC) | Fresh Polygon excludes USDM dust ($1e-9) and 100 raw USDC dust; 0x886431 USDC 1,200,000 + 0x70b0 USDC 147,618 + 0x451f USDT0 142,013 + 0xb200 USDT0 20,002 = **1,509,633 raw** ($1.5095 exit) | Dossier's whole-order `balance>=unsettled` filter missed partial-fill groups; +$0.3094 victim value on Polygon |
| "Contract-held dust … separate and not needed for the exploit" (Arb 91,573 USDC; Polygon 9,547 USDC+488,762 USDT) | Contract-held balances are **drainable via self-match** and contain additional crvUSD: Arb 3.109494 crvUSD + 0.063889 USDM + 0.091573 USDC; Polygon 3.000132 crvUSD + 0.488762 USDT0 + 0.009547 USDC; Base 0.441147 USDM + 0.120724 crvUSD; OP 0.024297 USDM | New verified value path (+$6.95 conservative net); not in dossier |
| Total extractable $3.84295; gate says capital ~1 USDC, net positive but below $5 | **Expected net now $18.51**, min capital $13.62, GO | Dossier headline understated by ~4.8× because it missed chains, partial fills, and self-match residuals |
| Pinned Arbitrum block 537,264,273; Polygon state-verified same bug | Fresh pins: Base 77061197, OP 161501917, Arb 537916435, Poly 99927600, Avax 104417540, Celo 86696181 | +~650k Arb blocks; state still live on all; Base/Optimism code hashes unchanged vs dossier evidence |

## 2. Cross-chain funding and repatriation (ETH treasury)

- **ETH -> target funding:** Ethereum USDC -> target USDC via **Across SpokePool** (live
  suggested-fees 2026-12-30, quote block 26740760):
  - Base origin spoke `0x09aea4b2242abC8bb4BB78D537A67a245A7bEC64` / Ethereum spoke
    `0x5c7BCd6E7De5423a257D81B442095A1a6ced35C5`; fee **0.017958 USDC** on 6.830561,
    min deposit 0.500142 USDC, instant fill seconds–minutes.
  - Optimism origin spoke `0x6f26Bf09B1C792e3228e5467807a900A503c0281`; fee **0.017394 USDC**
    on 1.198034, min 0.500142.
  - Arbitrum origin spoke `0xe35e9842fceaCA96570B734083f4a58e8F7C5f2A`; fee **0.017538 USDC**
    on 2.632325, min 0.500142.
  - Polygon origin spoke `0x9295ee1d8C5b022Be115A2AD3c30C72E34e7F096`; fee **0.017425 USDC**
    on 1.509511, min 0.500142.
  - Funding minimum: bridge >=0.500142 USDC per chain; our working-capital deposits (Base
    ~$3.65, OP ~$1.00, Arb >=0.5002, Polygon ~$1.34) satisfy it. Native gas tokens: Base/OP/Arb
    use ETH (swap on Ethereum + bridge ETH or swap USDC->ETH on chain); Polygon uses POL.
  - Fallback bridges: Base canonical L1StandardBridge `0x3154Cf16ccdb4C6d922629664174b904d80F2C35`
    (L2 `0x4200000000000000000000000000000000000010`), OP/Arb canonical rollup bridges (7-day
    challenge for withdrawals), Polygon PoS bridge; CEX fallback (deposit/withdraw, typically
    >$1 fixed fee) is worse for these small amounts.
- **Target -> ETH repatriation:** convert extracted tokens to native USDC on each chain:
  - Base USDM -> USDC on Curve `0x63eb7846642630456707c3efbb50a03c79b89d81` (`get_dy(1,0,
    4679431962919587395)` = **4.640946 USDC**); USDbC -> USDC on Curve
    `0xf6c5f01c7f3148891ad0e19df78743d31e390d1f` (`get_dy(1,0,2189609)` = **2.189615 USDC**).
  - Arbitrum/Polygon/Optimism USDT/USDT0 -> native USDC via Curve/Uniswap V3 stable pools
    (Optimism Uniswap V3 USDT/USDC fee-100 pool `0xa73c628e…` holds 31,088 USDT; USDT market
    $0.999301, negligible 1.2 USDT slippage); crvUSD exits: Arb Curve
    `0xec090cf6…` 3,109,494,320,600,000,101 -> **3.100336 USDC** (pool reserve $142.6k);
    Polygon Curve `0x864490cf…` 3,000,132,399,000,000,000 -> **2.986572 USDC.e**
    (pool reserve $2,150); Base Curve `0xf6c5f01c…` 120,724,150,000,000,000 -> **0.120552
    USDC**.
  - Then bridge each chain's native USDC back to Ethereum USDC via the same Across spokes (live
    fees above sum **$0.070315** for victim amounts; extra ~$0.01 for residual amounts;
    fills seconds–minutes). Consolidate ~$12.10+ USDC on Ethereum and swap to ETH on Uniswap
    V3 mainnet (0.05% pool, L1 gas ~$0.02 at 0.0768 gwei); fallback keep USDC or CEX sell.
- **Net repatriated value:** victim path gross $12.1705 → after Across $0.0703, conservative
  target gas $0.3961, L1/funding swaps $0.11+$0.03 = **$11.5640**. Contract residual path with
  2% haircut = $7.1766 → minus $0.1076 target self-match gas and $0.12 extra L1/swap =
  **$6.9491**. **Total $18.5131 net now**. Full arithmetic: `evidence/economics.json`.

## 3. Private mempool / front-running

- **Base:** Base has no public P2P mempool (sequencer queue); bloXroute publishes a Base Protect
  RPC `https://base-rpc.blxrbdn.com` (docs; if unavailable use official sequencer
  `https://mainnet.base.org` or trusted RPC). Submit the single atomic `MachBatch.sweep()` tx;
  `forge script ... --broadcast` with `RPC_URL=https://base-rpc.blxrbdn.com` (add
  `--skip-simulation` if the protect endpoint rejects `eth_call`, after simulating on a normal
  RPC). Fallback `cast send` signed tx to protect RPC.
- **Optimism / Arbitrum:** no public mempool; sequencer queue is private (documented OP/Arb);
  submit via official sequencer RPC `https://mainnet.optimism.io` / `https://arb1.arbitrum.io/rpc`
  or trusted private RPC with competitive priority fee. No Flashbots Protect on these L2s.
- **Polygon:** public mempool; no keyless Flashbots Protect. bloXroute BDN supports private
  submission method `polygon_private_tx` at `https://api.blxrbdn.com` (requires authenticated
  prepaid account), otherwise trusted RPC + priority fee and submit only the atomic
  `MachBatch.sweep` tx.
- **Why atomic matters:** an EOA doing separate `proposeMatch`/`executeMatch`/`finalizeMatch`
  txs exposes each order to a copycat between transactions. `MachBatch.sweep` runs
  propose/execute/finalize for all orders in one transaction; a copycat must front-run the
  entire batch and supply its own working capital. The deploy/approve txs before it do not
  settle orders and cannot be stolen. If a copycat wins, our sweep reverts (loss = gas only).
- **Worst-case loss:** gas only (~$0.03 Base, ~$0.32 Arb, ~$0.04 Polygon, ~$0.003 OP at pinned
  gas) plus any bridge/swap spread if already funded (~$0.1–$0.5). Principal is never at risk
  in the atomic sweep.

## 4. Flashloan feasibility (every hypothesis tested)

1. **Atomic flashloan of exact required asset:** working capital needed per chain is tiny
   (§5). Live lenders checked at pins:
   - **Balancer V2 Vault** `0xBA12222222228d8Ba445958a75a0704d566BF2C8` (same on all 4 chains):
     live balances (raw units): Base USDC 53,167.429063, USDT 1,899.171901, **USDM 0**; Optimism
     USDC 5,197.704953, USDT 463.119920, **USDM 0**; Arbitrum USDC 7,694.946650, USDT
     67,069.407617, **USDM 0**; Polygon USDC 24,823.504031, USDT 33,058.021481, **USDM 0**.
     Flash fee `getFlashLoanFeePercentage()` = **0** on all four.
   - **Aave V3 Pool** (Base `0xA238Dd80C259a72e81d7e4664a9801593F98d1c5`; OP/Arb/Polygon
     `0x794a61358D6845594F94dc1DB02A252b5b4814aD`): `FLASHLOAN_PREMIUM_TOTAL()` = **5** (5 bps
     = 0.05%). Aave does not list USDM/USDbC/crvUSD as required collateral assets; direct
     USDM flashloan would fail. Balancer also has 0 USDM, so **direct flashloan of USDM is
     impossible**; one would need USDC flashloan + Curve swap USDM (extra fee/slippage).
   - Exact repayment math if used for USDC/USDT: borrow X at Balancer 0 bps -> repay exactly X;
     Aave 5 bps -> repay 1.0005X (e.g., Base 3.6326 USDC -> fee 0.001816 USDC; Arb 0.4025 ->
     0.000201 USDC; Polygon 1.342 -> 0.000671; OP 0.9998 -> 0.000500). Fee is small but not
     needed.
2. **Acquisition-only flashloan:** borrow $13.62-equivalent USDC on each chain, swap to
   USDM/USDbC/USDT/crvUSD, sweep, sell proceeds, repay USDC in the same tx per chain: net after
   flash fee (0 bps Balancer / 5 bps Aave) ~$18.51 minus ~$0.007 (max Aave fee if all borrowed).
   Feasible on a chain-by-chain basis via Balancer USDC, but **not atomic across the four
   chains** (Across bridge is non-atomic/multi-block) and unnecessary because own capital
   $13.62 fits budget.
3. **LP/receipt/PT token flashloan:** **not applicable** — no LP, receipt, or PT token is
   involved; the position is an ERC20 allowance balance, and working capital is plain
   USDC/USDT/USDM/USDbC/crvUSD.
4. **Flashloan + collateralized loop:** **not applicable** — no collateral/borrow loop; every
   order is a one-shot extraction with no repeatable stream.
5. **Cross-chain / non-atomic variant:** the exploit is **atomic per chain** inside
   `MachBatch.sweep`; across chains it is sequential (independent states on Base/OP/Arb/Poly),
   no lock or maturity. A cross-chain atomic flashloan cannot span Across's multi-block bridge;
   own capital $13.62 funds all four chains simultaneously with no flashloan.
6. **Final determination:** **unnecessary** — exact working capital required is **$12.72**
   ($6.3769 victim-path tokens + $6.3448 self-match extra crvUSD/USDM), all-in minimum
   **$13.62** including gas/bridge/fee float, i.e. **2.7% of the $500 budget**; Balancer offers
   0-fee USDC/USDT liquidity (and 0 USDM), Aave charges 5 bps; flashloans add complexity and
   cannot cover USDM directly anyway. Recorded `flashloan_feasible: false`,
   `flashloan_provider: "unnecessary — ..."`, `flashloan_fee_usd: 0`.

## 5. Minimum capital and loopability

Working-capital requirements (owner EOA; `MachBatch` pulls only the shortfall; order matters):

| Chain | Working capital required | USD approx |
|---|---|---:|
| Base | USDM 2.443066686546640488 + USDbC 1.189551 | $3.6326 |
| Optimism | USDT 0.999800 | $0.9998 |
| Arbitrum | USDC 0.200000 + USDT 0.202500 (first 0.2 USDC then profits compound to cover 1.0 USDC order) | $0.4025 |
| Polygon | USDC 1.200000 + USDT0 0.142013 | $1.3420 |
| **Victim path working capital** | | **$6.3769** |
| Self-match residual | crvUSD 3.1095 (Arb) + 3.0001 (Poly) + 0.1207 (Base), plus 0.064 USDM Arb + 0.0243 USDM OP | **$6.3448** |
| **Total working capital** | | **$12.7218** |
| Gas + bridge + funding float | target gas $0.396, Across in/out ~$0.14, L1/funding swap ~$0.20, extra ~$0.16 | **~$0.90** |
| **All-in minimum capital** | | **$13.62** |

Fits the $500 budget easily (2.7%). Exact shortfall = $0.

- **Loopability:** **not loopable**. Each order's `settled` increases and victim balance/allowance
  decreases; once swept, the same order cannot be re-proposed (`(amount-settled)>=src_match`
  fails / balance 0). Self-match residual is one-shot per token balance (after sweep contract
  balance becomes 0/1 wei). No staking/farm/epoch/stream/compounding; binding constraint is
  finite victim allowances/balances and contract residual; loops = 0; no decay beyond one shot;
  stop condition = all listed instructions revert or balances are zero.

## 6. Maximum profit and siblings

**Victim-order path** (exact exit math in `evidence/economics.json`, `exit_quotes.json`):

| Chain | Orders | Token / raw cap | Exit USD | Gas USD | Bridge USD | Net USD |
|---|---:|---|---:|---:|---:|---:|
| Base | 5 | USDM 4,679,431,962,919,587,395 (Curve -> 4,640,946 USDC) + USDbC 2,189,609 (->2,189,615 USDC) | 6.830561 | 0.032709 | 0.017958 | 6.779894 |
| Optimism | 2 | USDT 1,198,900 (6dp) @ $0.999301 | 1.198062 | 0.002898 | 0.017394 | 1.177770 |
| Arbitrum | 13 | USDC 2,400,000 (6dp) + USDT 232,500 (6dp) | 2.632337 | 0.316061 | 0.017538 | 2.298738 |
| Polygon | 4 | USDC 1,347,618 + USDT0 162,015 (6dp) | 1.509520 | 0.044467 | 0.017425 | 1.447628 |
| **Subtotal** | **24** | | **12.170480** | **0.396134** | **0.070315** | **11.704030** |
| Less L1/funding swap costs | | $0.00003 L1 data + $0.11 Ethereum gas + $0.03 swap spread | | | | **−$0.14003** |
| **Victim net** | | | | | | **$11.5640** |

**Contract self-match residual path** (verified on Base USDM; conservative 2% round-trip
haircut; tokens <$0.01 excluded; exact list in `evidence/contract_balances.json`):

| Chain | Tokens (raw) | Conservative net USD after 2% haircut |
|---|---|---:|
| Arbitrum | crvUSD 3,109,494,320,600,000,101; USDM 63,888,524,473,486,611; USDC 91,573; FRAX 0.002501; DAI 0.00231 | 3.1919 |
| Polygon | crvUSD 3,000,132,399,000,000,000; USDT0 488,762; USDC 9,547; USDM 0.006206; FRAX 0.001; DAI 0.00003 | 3.4115 |
| Base | USDM 441,147,463,011,641,492; crvUSD 120,724,150,000,000,000; DAI 0.0001; USDbC 141 | 0.5495 |
| Optimism | USDM 0.0242968; USDT 3,577; FRAX 0.0002; crvUSD 0.000859; DAI 0.00053; USDC 54 | 0.0238 |
| **Subtotal** | | **7.1766** |
| Less extra self-match target gas | 3 Arb, 2 Poly, 2 Base, 1 OP tokens ×750k gas | −0.1076 |
| Less extra L1/funding swap | | −0.1200 |
| **Contract residual net** | | **$6.9491** |

**Maximum expected net now = $11.5640 + $6.9491 = $18.5131.** No further trade-size
optimization exists: every amount is capped by live victim balances/allowances or contract
balances; sell sizes are <0.5% of quoted pool reserves except Polygon crvUSD (3.0 into $2,150
pool, included in 2% haircut). Cap = finite allowances/balances + live exit liquidity. (Actual
fork-measured gas is lower than our conservative estimates — Base 2.17M vs 3.5M, OP 1.197M vs
1.8M, Arb 4.15M vs 10.14M, Poly 1.986M vs 3.0M — so net is if anything slightly higher.)

**Siblings table:**

| Chain / address | Status | Live value / extractable | Evidence |
|---|---|---|---|
| Base `0xB6A8…6E9B8` | **GO primary** | 5 orders $6.8306 exit + $0.55 residual | `live_state_base.json`, fork logs |
| Optimism `0x724c…8C74` | **GO** | 2 orders $1.1981 exit + $0.029 residual | `live_state_optimism.json`, fork log |
| Arbitrum `0xA9C5…3649` | **GO** | 13 orders $2.6323 exit + $3.26 residual | `live_state_arbitrum.json`, fork log |
| Polygon `0x16bD…3fD4` | **GO** | 4 orders $1.5095 exit + $3.49 residual | `live_state_polygon.json`, fork log |
| Avalanche `0x2233…dD16` | marginal, excluded | 2 victim groups $0.008775 + FRAX 0.0025; below $0.500142 Across min; not worth gas/bridge | `live_state_avalanche.json`, `contract_balances.json` |
| Celo `0x8c52…70F1` | marginal, excluded | 1 group $0.067984 USDC + $0.00066 residual; below economical bridge min | `live_state_celo.json` |
| Scroll `0x5C17…a9b` | no orders | zero `OrderPlaced` logs 0..37,391,022 | `scroll_no_order_logs.json` |
| BSC `0xF2c5…6a9d` | **UNVERIFIED** sibling | code live 16,997 B hash `0x3a5c…`; DAI 0.0001 residual; order log scan blocked (no archive getLogs RPC) — excluded from P&L | `bsc_unverified.json` |
| Other Mach V1/V2/Tron/Solana | non-extractable at dossier audit | V1 orders expired Dec-2024; V2 filler/auth enforced, peers zero; Solana closed; Tron dormant 4 USDT | dossier + `siblings.json` |

Duplicate/overlap check against all 416 `pocs/INDEX.csv` entries and all existing EX-01..223
reports (`evidence/overlap_check.json`): no other dossier targets Mach legacy or LI.FI Diamond;
EX-265 is unique. EX-264 (LI.FI) is the only other assigned EX, different protocol/addresses.

## 7. Timing, locks and maturity

- **No gate/lock/maturity:** permissionless function call; `VERIFY_WINDOW=0` and
  `CHALLENGE_WINDOW=0`; no signature, keeper, oracle, epoch, owner, or waiting period. Execute
  immediately at T0 while state matches pins. If any order is settled by another actor, remove
  it and re-simulate; remaining orders still profitable.
- **Dated calendar:** T0 (now, 2026-12-30) preflight reads & fund working capital on
  Base/OP/Arb/Poly (Across ~seconds–minutes) → T0+same day deploy `MachBatch` + approve +
  atomic `sweep()` on each chain (safe to do in any order; ~1–5 min total) → T0+minutes sell
  USDM/USDbC/USDT/crvUSD into USDC on-chain (Curve/Uniswap) → T0+minutes Across USDC to
  Ethereum + Uniswap USDC->ETH → T0+~30 min fully repatriated. Self-match residual tokens
  (~$6.95 net) can run immediately after victim sweeps on the same day; all atomic per token.
- **Maturity date:** none (0 days). No way to shorten/bypass needed; competition risk is
  front-running, addressed by atomic batch + private ordering.

## 8. Risk assessment

| Risk | Likelihood | Impact | Mitigation | Residual |
|---|---|---|---|---|
| Smart contract: legacy contract paused/upgraded/replaced or victim revokes allowance/settles order | M | H | Preflight reads live code size/hash, `getOrders`, balance, allowance immediately before broadcast; `MachBatch.sweep` is all-or-nothing; remove stale instructions and re-simulate | M — state can change; execute promptly |
| Market: stablecoin depeg (USDM/USDbC/USDT/crvUSD) or DEX slippage/liquidity | L | M | Live Curve/Uniswap quotes; 2% haircut on residual path; abort if USDM <$0.90 or crvUSD <$0.90; sell in small clips; keep fallback hold stablecoin | L |
| Execution: RPC failure, wrong chain, nonce/ordering, gas spike | L | L | Chain ID and code hash checks; `run.sh` dry-run; gas estimates conservative; abort if projected gas >$3 | L |
| MEV/front-run: copycat steals an order before atomic sweep | M | H | Single atomic `MachBatch.sweep` per chain; Base bloXroute Protect RPC, private RPCs, priority fees; no pre-funding/approvals days ahead; if front-run, sweep reverts losing gas only | M |
| Bridge: Across relayer delay/failure, wrapped-asset risk | L | L | Live quotes; instant fill expected; fallback canonical rollup bridges (7-day withdrawal for OP/Arb) or CEX; total value $18.51 | L |
| Regulatory/legal: exploiting third-party standing allowances / MEV-like extraction | M | H | On-chain permissionless function, no KYC/allowlist; assess local law and exchange ToS before broadcasting; stop if jurisdiction treats as unauthorized access | M |
| Counterparty: legacy contract owner/admin? none active; token admin can pause USDM (PAUSE_ROLE) or blocklist attacker | L | M | USDM `paused()` checked 0 at pins; attacker uses fresh address not blocklisted; legacy has no pause; if USDM paused, exclude its legs (still >$5 from USDC/USDT/crvUSD) | L |
| Token behavior: USDM rebase/share rounding (±1 wei), nonstandard USDT approve/transfer | L | L | Fork tests prove USDM/USDbC/USDT flows; `MachBatch` uses standard approve; rounding tolerance; test full batch on forks | L |

- **Worst-case loss:** if all sweeps revert or a copycat wins: gas only ≈$0.03 Base + $0.32
  Arb + $0.04 Polygon + $0.003 OP ≈ **$0.39** plus any bridge/swap spread if funding moved
  (~$0.1–$0.5), total worst case **< ~$1.50** against $18.51 expected profit. Principal is not
  lost in a failed atomic sweep because `MachBatch` holds funds only inside the non-reverting
  call and returns all balances in the same tx.

## 9. Execution package

- `broadcast/README.md` — complete commands, env var names (`RPC_URL`, `PRIVATE_KEY`,
  `CONFIRM_BROADCAST`, `CHAIN`, `LEGACY_ADDRESS`, `TOKEN_ADDRESS`, `BUY_TOKEN_ADDRESS`,
  `LZ_CID`, `DRAIN_AMOUNT`), addresses, working-capital table, expected output, abort conditions,
  explorer links, private-mempool routes, cross-chain funding/repatriation, rollback/exit.
- `broadcast/src/MachBatch.sol` — owner-only atomic batch drainer; pulls working-capital
  shortfall, runs propose/execute/finalize per instruction in one tx, returns all balances.
- `broadcast/src/{Base,Optimism,Arbitrum,Polygon}Sweep.s.sol` — standalone Foundry scripts with
  `vm.startBroadcast(pk)` env key; compile clean; encoded exact live instruction lists.
- `broadcast/src/SelfDrain.s.sol` — generic self-match residual drain script.
- `broadcast/run.sh` — dry-run default (`forge script` without `--broadcast`), broadcast only
  with `CONFIRM_BROADCAST=YES` + `PRIVATE_KEY` from env; `submit.sh` refuses otherwise.
- `broadcast/tx_{base,optimism,arbitrum,polygon}.json` — unsigned proposeMatch template calldata
  (receiver placeholder `0x1111…`; refresh from live state/use scripts).
- **Simulation/fork evidence:** `evidence/fork_tests.log` (individual orders at pins),
  `evidence/fork_batch_*.log` (full batch + gas), `evidence/fork_selfmatch.log` (residual drain).
- **Exact command per chain:** `cd broadcast && export RPC_URL=<rpc> PRIVATE_KEY=<key>
  CONFIRM_Broadcast=YES && CHAIN=base ./submit.sh` (replace chain/script; see README).
- **Preflight:** script/protocol checks chain id, code size, order balances/allowances; abort on
  any mismatch; dry-run first with funded sender.
- **Rollback/exit:** reverted sweep leaves no funds in batch contract; successful sweep returns
  all tokens to owner; then sell via Curve/Uniswap -> Across USDC to Ethereum -> ETH.

## 10. Verdict and reasoning

**GO / `executable_within_budget`.** Decisive live numbers: **expected net now $18.5131**
(victim paths $11.5640 + self-match residual $6.9491), **max $18.5131**, **min capital $13.62**
(working capital $12.7218 + gas/bridge float ~$0.90), no lock/maturity, confidence **HIGH**
because all four primary chains were re-read at exact fresh pins, deployed runtime code hashes
match the vulnerable `SimpleTradeContract`, and full `MachBatch` sweeps were fork-executed on
Base, Optimism, Polygon (pinned) and Arbitrum (latest; pinned state read separately). Flashloan
is unnecessary (capital 2.7% of $500; Balancer 0-fee USDC/USDT liquidity, 0 USDM; Aave 5 bps).
The risk of copycat/front-running is mitigated by atomic batch settlement and private submission
routes; worst-case loss <$1.50.

Residual caveats: BSC legacy sibling log scan is **UNVERIFIED** (excluded from P&L; does not
affect GO); Avalanche/Celo marginal values excluded below bridge minimum; Arbitrum fork test
used latest state because public RPC requires a personal token for archive state; exact
Ethereum gas/bridge fees vary slightly with mainnet gas (priced at current 0.0768 gwei).

## 11. Evidence index

- `evidence/live_state_{base,optimism,arbitrum,polygon,avalanche,celo}.json` — fresh pinned
  reads: block hash/ts, code size/hash, all orders, sender balances/allowances, capped groups.
- `evidence/order_logs_{base,optimism,arbitrum,polygon,avalanche,celo}.json` — raw `OrderPlaced`
  logs used to enumerate all pairs/orders; `scroll_no_order_logs.json` — zero Scroll logs at
  pin 37391022.
- `evidence/contract_balances.json` — all ERC20 residual balances of each legacy contract at
  fresh pins (found crvUSD/USDM/USDC/USDT etc).
- `evidence/instructions.json` — exact 24 victim-order instructions embedded in sweep scripts.
- `evidence/fork_tests.log`, `evidence/fork_batch_base_optimism_polygon.log`,
  `evidence/fork_batch_arbitrum.log`, `evidence/fork_selfmatch.log` — Foundry fork proofs.
- `evidence/economics.json` — full arithmetic, prices, gas, exit/bridge costs, net $18.5131,
  working capital $12.7218, min capital.
- `evidence/exit_quotes.json`, `evidence/bridge_and_exit_raw.json` — live Curve/Uniswap/Gecko
  quotes and Across fee quotes.
- `evidence/token_security_usdm.json` — USDM implementation slot `0x7f2f92c4…`, proxy 708 B,
  `paused()`=0 at Base/Polygon pins; source rules (sender blocklist + global pause).
- `evidence/flashloan_lenders.json` — Balancer Vault balances/0-bps fee and Aave V3 premium 5
  on Base/OP/Arb/Polygon.
- `evidence/bsc_unverified.json` — BSC code/hash, major balances (DAI 0.0001), archive log
  scan blockers (UNVERIFIED).
- `evidence/overlap_check.json` — 416-row INDEX duplicate scan (unique; no other Mach/LI.FI
  target), `evidence/siblings.json` — chain sibling summary.
- **UNVERIFIED:** BSC legacy order list/allowances (no archive `eth_getLogs` endpoint; excluded
  from P&L); Arbitrum exact historical-pin fork execution (pinned state reads + latest fork).
