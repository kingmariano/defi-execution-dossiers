# EX-66 — Aperture LM — Polygon PoS

**Verdict:** NO-GO · **Category:** no_go
**Confidence:** HIGH (live state + fork proof + economics) · **State checked at:** 2026-12-22T01:25:45Z (fresh pin block 99464028; latest recheck 99464814; ETH/USD read at ETH block 26682636)
**Dossier:** `extractables/executable_now/EX-66-aperture-lm-polygon-v3-v4-arbitrary-call.md` · **Broadcast package:** `broadcast/`

## 0. TL;DR

The closed-source Aperture V3/V4 instant-liquidity helper at `0xD83d960deBEC397fB149b51F8F37DD3B5CFA8913` still exposes selector `0x67b34120`, which executes an attacker-supplied `(target, calldata)` low-level call from the Aperture contract's own context. A Polygon user `0x8470138B...819FB` still holds **807,849.86269988 SHIB** (`807849862699880000000000` wei) with an effectively unlimited SHIB allowance to `0xD83d...` (raw `115792089237316195423570985008687907853269984665640516770816953870802688955211` > balance) at pin 99464028 and latest recheck 99464814. Runtime bytecode is unchanged (`0x44ab4b1d...fc7856`, 19,443 bytes).

Fork proof at pin 99464028: patched `0x67b34120` calldata drains all 807,849.86269988 SHIB to the attacker and QuickSwap swaps it for **1,519,704,211,007,200 wei = 0.0015197042110072 WETH**. At live ETH/USD **$1,479.43** (Chainlink mainnet; Polygon feed $1,478.55), gross = **$2.2483**, gas 871,193 × 275 gwei = 0.239578 POL = **$0.0133**, **expected net now ≈ $2.235**. Including all other live Polygon approvals to `0xD83d...` (SUSHI, 76 WBTC sats, USDC dust, FANS dust — fork-proven drains), aggregate max net is **≈ $2.309**. All-in capital is **$0.0133** (100 wei msg.value + gas), no lock, no flashloan needed.

**NO-GO — `no_go`:** the bug is live and fork-proven, but expected net **$2.235** (max aggregate **$2.309**) is below the campaign's **$5** minimum-profit threshold; the victim can revoke/move SHIB, and the drain is one-shot. The dossier's $2.72 net used ETH $1,797.88; live ETH is $1,479.43 (−17.7%), reducing gross to $2.2483 (−$0.484).

## 1. Dossier re-derivation against live state

- **Protocol/chain:** Aperture LM (Aperture Finance) Liquidity Manager V3/V4 helper, Polygon PoS chain id 137.
  - Vulnerable contract: `0xD83d960deBEC397fB149b51F8F37DD3B5CFA8913` — runtime 19,443 bytes, keccak **`0x44ab4b1d326b10ecc84b992cc0bea7b645febb042de9d59ce24d48bb9bfc7856`** at dossier pin 99457318, fresh pin 99464028 and latest 99464814 (closed source). Native balance 0.
  - Victim: `0x8470138B6B0C8125853564ece64be21b738819FB` (EOA, code length 0 bytes).
  - Drained token: SHIB PoS `0x6f8a06447Ff6FcF75d803135a7de15CE88C1d4ec` (18 decimals).
  - Exit pair: QuickSwap V2 SHIB/WETH pair `0x5d7ef765943857649F80907B857358d29aBa3bEB` (token0=SHIB, token1=WETH `0x7ceB23fD6bC0adD59E62ac25578270cFf1b9f619`; factory `0x5757371414417b8C6CAad45bAeF941aBc7d3Ab32`). QuickSwap router `0xa5E0829CaCEd8fFDD4De3c43696c57F7D7A678ff` (`factory()=0x5757...`, `WETH()=0x7ceB...`).
  - Second official Polygon affected contract: `0x8B85229E40B7ECe4161d640D29760128B524eFF6` (22,768 bytes, keccak `0x1c587586...a870f1a`); live approval scan shows zero drainable pairs (positive balances have allowance 0).
- **Pinned blocks:** dossier pin **99457318** hash `0xe4e944b2...78cd` (2026-12-21T22:18:21Z); fresh pin **99464028** hash `0x8e3accee...a14c3` (2026-12-22T01:06:06Z); latest recheck **99464814** hash `0x19c803e9...22f988` (2026-12-22T01:25:45Z); Ethereum price-reference block **26682636** hash `0x5158535d...f7d5ab` (2026-12-22T01:25:47Z). Raw headers in `evidence/blocks.json`.
- **Exact bug path (deployed bytecode proof):** selector `0x67b34120` takes a tuple containing a target address and dynamic calldata bytes; the contract makes a low-level call to that target from its own context without constraining target/selector. The 1,188-byte historical calldata template (from the 2026-01-25 exploit) at byte offsets: target word 836, inner calldata length 100 at 900, `transferFrom(address,address,uint256)` selector at 932, `from` word 936, `to` word 968, `amount` word 1000; outer pool tuple uses SUSHI/WMATIC Uniswap V3 pool `0x9d5677898dc43a40e18595f5c61ec97dc2306f38` fee 500, ticks 8000..9000 (above current tick 7382), msg.value 100 wei. Patching target=SHIB, from=victim, to=attacker, amount=min(balance,allowance) makes SHIB see `msg.sender = 0xD83d...` and spend the victim's standing allowance. No owner/governance/signature/whitelist is used. Closed-source caveat: no verified source exists (`evidence/source_status.json`); behavior is proven directly on deployed bytecode.
- **Live state reads** (`evidence/live_rpc_reads_pin.json`, `live_rpc_reads_latest.json`):
  - Victim SHIB balance: `807849862699880000000000` at both pin 99464028 and latest 99464814 (raw `eth_call` `balanceOf`).
  - Victim SHIB allowance to D83d: `115792089237316195423570985008687907853269984665640516770816953870802688955211` (effectively max; dossier simplified to `type(uint256).max`; actual value is max minus accrued spends but still >10^77, vastly above balance).
  - Pair reserves at pin and latest: `7,353,888.817006162163954574 SHIB / 0.015395257592551631 WETH`, timestamp 1797869651 (unchanged from dossier pin). QuickSwap `getAmountsOut(807849862699880000000000, [SHIB,WETH])` = `[807849862699880000000000, 1519704211007200]`.
  - Chainlink ETH/USD mainnet latestRoundData answer `147943141913` = **$1,479.43141913** (updatedAt 1797901283, read at ETH block 26682636). Polygon ETH/USD feed `0xF968...` answer `148061241648`/`147855491849` ≈ $1,478.6–$1,480.6 (similar). BTC/USD mainnet `4482449100000` = $44,824.491. POL price from WMATIC/USDC.e pair `0x6e7a...4827` reserves `4,107,462.643651873472605391 WMATIC / 228,209.030474 USDC.e` = **$0.05556**.
  - Base fee 250 gwei, `eth_gasPrice` 275 gwei.
  - **Bug still present? Yes; path reachable? Yes.** Fresh fork test `test_live_positive_shib` PASS (`evidence/fork_tests.log`): victim SHIB before 807,849.86269988 → after 0; attacker receives 807,849.86269988 SHIB; router swap returns exactly `1519704211007200` wei WETH; test gas 871,193.
- **Independent negative controls (fork-proven on deployed bytecode):**
  1. `test_neg_revoked_allowance_reverts`: victim calls `SHIB.approve(D83d, 0)`; identical patched calldata reverts (observed revert selector `0x5c961e8d`) and victim balance remains 807,849.86269988 SHIB. Proves the path depends on the live allowance, not a token/contract accounting leak.
  2. `test_neg_no_allowance_fresh_address_reverts`: same calldata targeting fresh address `0xF00D` with no allowance reverts; no SHIB moved.
  3. Positive auxiliary test `test_live_aux_sushi_and_wbtc_drains` passes only for holders with both live balance and allowance: drains exactly 454,367,535,670,007,115 SUSHI wei and 76 WBTC sat.

**Difference table: dossier claim vs live observation**

| Item | Dossier said (pin 99457318) | Live observation (pin 99464028 / latest 99464814) | Difference |
|---|---|---|---|
| D83d runtime code | 19,443 bytes, closed source | same size; keccak `0x44ab4b1d...fc7856` at all three pins | unchanged; still vulnerable |
| Victim SHIB balance | 807,849.86269988 SHIB | `807849862699880000000000` wei at pin and latest | identical; still live |
| Victim allowance | `type(uint256).max` | `115792089237316195423570985008687907853269984665640516770816953870802688955211` | dossier labels "max"; actual is max minus historical spends but still ~10^77 >> balance; no practical difference |
| SHIB/WETH pair reserves | 7,353,888.817 SHIB / 0.0153952576 WETH | `7353888817006162163954574` / `15395257592551631` at pin and latest | identical |
| WETH realized via V2 swap | 0.0015197042110072 WETH | `1519704211007200` wei exact (QuickSwap quote + fork) | identical |
| ETH/USD reference | $1,797.88 (Ethereum block 26,680,785) | **$1,479.4314** (Chainlink mainnet at ETH block 26682636); Polygon feed ~$1,478.6 | **−17.7%** |
| Gross USD | $2.7322 | 0.0015197042110072 × $1,479.4314 = **$2.2483** | −$0.4839 |
| Gas | 788,457 gas at 250 gwei = 0.19711425 POL = $0.0111 (POL $0.056147) | 871,193 gas at 275 gwei = 0.239578 POL × $0.05556 = **$0.0133** | +$0.0022 (conservative test gas + 275 gwei) |
| Net USD | $2.7212 | **$2.23499** | −$0.4862 |
| Other live allowances | "one verified live instance, not an aggregate bound" | full Polygon scan to D83d finds 546 approval logs (405 ERC20, 141 ERC721), 59 ERC20 token-owner pairs; extra drainable SUSHI 0.4544 (~$0.0466), WBTC 76 sat (~$0.0341), USDC dust $0.0002, FANS dust ~$0; aggregate max net **$2.3087** | +$0.0737 max net from extras; still <$5 |
| NFT approvals | empty Uniswap V3 positions | 84 live approved positions all liquidity=0, tokensOwed=0; ApprovalForAll=0 | confirms $0 |
| Other chains | official 26 contracts residual scan; paused TRU on Ethereum; others empty | spot-check Ethereum D83d code `0xefc8...8ecf`, TRU victim 3,477,020.1059 TRU allowance live but `TRU.paused()=true` (transferFrom reverts); Optimism/BSC/Unichain/Manta approval scan limited | confirms dossier for Ethereum; 4 chains UNVERIFIED |
| Dossier economic conclusion | EXTRACTABLE HIGH, net $2.72 | bug real but expected net **$2.235** / max **$2.309** < $5 threshold, one-shot | **NO-GO (economic threshold)** |

## 2. Cross-chain funding and repatriation (ETH treasury)

Ethereum mainnet (chain id 1) is the treasury chain. **Live Across suggested-fees quotes** are saved in `evidence/bridge_quotes_across.json` (queried 2026-12-22T01:28Z).

- **ETH → Polygon (funding + gas token):**
  - **Primary route:** Across V3 SpokePool Ethereum `0x5c7BCd6E7De5423a257D81B442095A1a6ced35C5` → Polygon SpokePool `0x9295ee1d8C5b022Be115A2AD3c30C72E34e7F096`. Live quote **0.005 ETH**: fee `3,310,580,411,015` wei ≈ **$0.0049**, output `4,996,689,419,588,985` wei WETH (`0x7ceB...`), estimated fill **2 s**, `isAmountTooLow=false`. Minimum: tiny amounts rejected; 0.005 ETH accepted; use ≥ ~$1–5 notional or CEX gas seed.
  - **Gas-token acquisition:** Across delivers WETH, not POL. Swap a small WETH slice → WMATIC via QuickSwap router `0xa5E0829CaCEd8fFDD4De3c43696c57F7D7A678ff` (path WETH `0x7ceB...` → WMATIC `0x0d50...`) then call `WMATIC.withdraw(amount)` to receive native POL for gas; or withdraw POL directly from a CEX. Fallbacks: CEX POL withdrawal (KYC/fee), Polygon PoS bridge ETH/USDC (bridge exit ~30 min–3 h), Stargate/LayerZero.
- **Polygon → ETH (repatriation of profit):**
  - **Primary route:** attacker holds WETH on Polygon; bridge WETH via Across Polygon `0x9295ee1d8C5b022Be115A2AD3c30C72E34e7F096` → Ethereum `0x5c7BCd6E7De5423a257D81B442095A1a6ced35C5`. Live quote at exact profit size **0.0015197042110072 WETH**: fee `10,090,137,513,547` wei ≈ **$0.0149**, output `1,509,614,073,493,653` wei = 0.001509614073493653 WETH (~$2.2334), estimated fill **6 s**, `isAmountTooLow=false`.
  - **Net repatriated value after all costs:** gross $2.2483 − gas $0.0133 − Across fee $0.0149 ≈ **$2.220** to Ethereum (vs $2.235 if held on Polygon). Still <$5. Fallbacks: hold WETH on Polygon; unwind to ETH via CEX (KYC/withdrawal fee); Polygon PoS bridge WETH withdrawal (~30 min–3 h, no relayer fee, gas on both chains); swap WETH→USDC and bridge via CCTP/Across. Gas-token acquisition cost is included in the $0.0133 gas deduction; any cross-chain funding from Ethereum adds ≥ ~$0.005 bridge fee + swap gas.

## 3. Private mempool / front-running

- **Polygon EVM private route (named):** Polygon PoS has no native Flashbots/MEV Blocker endpoint; the available private routes are:
  1. **Polygon Private Mempool** — official Polygon private transaction-submission endpoint (routes directly to elected block producers, free tier for Polygon apps; obtain the RPC URL from the Polygon dashboard and export it as `PRIVATE_RPC_URL`; per Polygon announcement 2026-04-02, read calls stay on standard RPC).
  2. **bloXroute Polygon private transactions** — `polygon_private_tx` via Cloud API `https://api.blxrbdn.com/` with Authorization header (prepaid balance / auth; forwards directly to builders; see `evidence/bridge_routes.json`/README). Alternative wrapped RPC endpoints can be set as `PRIVATE_RPC_URL` if the user uses a private-tx gateway.
  - **Submission command:** `RPC_URL="<Polygon read RPC>" PRIVATE_RPC_URL="<Polygon Private Mempool endpoint>" CONFIRM_BROADCAST=YES PRIVATE_KEY="$PRIVATE_KEY" ./submit.sh --send`. Never submit the `0x67b34120` call or following approve/swap to a public RPC/mempool.
- **Copycat/front-run analysis:** the victim allowance is public on-chain and the patched calldata creates a direct drain to whoever is encoded as recipient. A searcher observing the calldata in a public mempool can replace the recipient with their own EOA, submit the same call, and take the 807,849.86 SHIB (~$2.25) before the original lands; the victim can also revoke/move SHIB. Reaction time: next Polygon block (~2 s) or private builder bundle. Once the drain tx lands, the SHIB sits in the attacker EOA (no one else can take it), so subsequent approve/swap txs are safe; still, route all writes privately to prevent pre-inclusion copying. There is no non-EVM route (Polygon is EVM); no private-mempool lack mitigation beyond batching/timing/low slippage/split tx is needed because official private endpoint exists (though requires endpoint registration).

## 4. Flashloan feasibility

- **Hypotheses / providers / assets / fees / math:**
  - **Atomic flashloan of SHIB/WETH/POL:** **unnecessary**. The exploit requires no upfront token capital — only 100 wei `msg.value` (for the internal Uniswap V3 mint) and POL gas (~$0.0133). The drained amount is fixed by the victim's balance (807,849.86 SHIB); borrowing extra SHIB/WETH cannot increase it and adds a fee (Aave V3 Polygon 0.05% on borrowed amount; Balancer 0%; Uniswap V3 0.3%/pool tier; QuickSwap V2 flash swap 0.3%). If one borrowed e.g. 0.0015 WETH to swap, fee ≥ 0.00000075 WETH on 0.3%… no benefit.
  - **Acquisition-only flashloan:** N/A — no input token must be acquired; the token is drained from the victim using the victim's allowance. Any acquisition-only loan (e.g., WETH for gas/mint) would add fee/repayment path with zero gain.
  - **LP/receipt/PT token flashloan:** N/A — no LP/receipt/collateral token is used; exit is a one-shot swap of drained SHIB.
  - **Flashloan + collateralized loop:** N/A — no lending position/debt loop; one-shot allowance drain.
  - **Non-atomic variant:** the practical path is 3 EOA txs (drain → approve SHIB to QuickSwap → swap to WETH), or 2 txs if using an EOA with pre-existing approval; `msg.value=100 wei` + gas only. No flashloan can improve economics; contract wrapper could make drain+swap atomic but adds deployment gas and is unnecessary (SHIB is safe once transferred to EOA). If someone used a contract wrapper flashloan, profit unchanged minus fee.
- **Verdict:** **unnecessary (capital is dust: 100 wei + ~$0.0133 gas)**; no lender proof needed; fork proof with own gas/100 wei at pin 99464028. Not impossible (unlike EX-65 there is no EOA-only guard), but strictly value-destructive.

## 5. Minimum capital and loopability

- **All-in minimum:**
  - Principal/token acquisition: **100 wei** `msg.value` = 0.0000000000000001 ETH ≈ **$0.00000000000015** (negligible); no token purchase. Slippage/exit included in realized QuickSwap output (0.3% pool fee + ~11% SHIB reserve price impact already in 0.0015197042110072 WETH).
  - Gas: conservative fork test gas **871,193** at 275 gwei = `0.239578075 POL` = **$0.01331** at POL $0.05556. (Dossier PoC 788,457 gas at 250 gwei = $0.0111; our test/script overhead conservative.)
  - Flashloan fee $0; lock $0; bridge fee $0 on Polygon (Across bridge back adds $0.0149 if repatriating to Ethereum).
  - **Total all-in minimum = $0.0133** — compared to **$500 budget**: fits with ~37,600x headroom.
- **Loopability:** **not loopable / one-shot (loops = 0)**. Binding constraint: victim SHIB balance = 807,849.86269988 SHIB; after drain it is zero. The allowance remains effectively max (transferFrom decreases it by amount but 10^77 remains), so the path is re-armed only if the victim/third party sends more SHIB to `0x8470...`; no such inflow is scheduled. Per-loop net = $2.235; cumulative max = $2.235 (primary) / $2.309 (including all current live approvals); decay = 100% after first drain; stop condition: victim balance 0 / allowance 0. No repeated extraction at current state.

## 6. Maximum profit and siblings

- **Optimized size / current-state cap:** The extractable amount is fixed at victim balance `807,849.86269988 SHIB` (drain up to `min(balance, allowance)`). QuickSwap constant-product quote for 807,849.86269988 SHIB against reserves `R_SHIB=7,353,888.817006162163954574`, `R_WETH=0.015395257592551631`, 0.3% fee (`997/1000`): `out = (807849.86269988×0.997×0.0153952576)/(7353888.817+807849.8627×0.997)` = **0.0015197042110072 WETH** (QuickSwap router `getAmountsOut` returns exact same wei `1519704211007200`; fork swap realizes it). Gross USD = 0.0015197042110072 × $1,479.43141913 = **$2.248298**; gas = 871,193×275 gwei = 0.239578075 POL × $0.0555596 = **$0.013311**; **net = $2.234987 ≈ $2.235**. There is no size optimization above victim balance; liquidity cap is victim balance + pair WETH reserve.
- **Sibling table (live scans at pin 99464028 / latest 99464814; evidence `evidence/approval_scan_summary.json`, `evidence/sibling_scan.json`, `evidence/poly_d83_approval_logs_raw.json`):**

| Target | Chain | Address | TVL / live allowance | Estimated extractable | Status / evidence |
|---|---|---|---|---|---|
| **Aperture V3/V4 D83d — SHIB victim (target)** | Polygon | `0xD83d...8913` / victim `0x8470...19FB` | 807,849.86269988 SHIB, max allowance; pair 7.3539M SHIB / 0.015395 WETH | gross **$2.2483**; net **$2.235** | **Live & fork-proven** at 99464028/99464814; target |
| Aperture D83d — SUSHI holder | Polygon | `0xD83d...8913` / `0xdb3b...015e` | 0.454367535670007115 SUSHI, max allowance | gross **$0.0466** (0.838472 WMATIC quote) | live; fork-proven drain; dust |
| Aperture D83d — WBTC holder | Polygon | `0xD83d...8913` / `0xea95...91f7` | 76 sat (0.00000076 WBTC), allowance 819,130 sat | gross **$0.0341** ($44,824.49/BTC) | live; fork-proven drain; dust |
| Aperture D83d — USDC dust x2 | Polygon | `0xD83d...8913` / `0x02b6...5cf6`, `0x3d28...2c9d` | drainable 100 raw each (allowance 100) | **$0.0002** | live; dust |
| Aperture D83d — FANS dust | Polygon | `0xD83d...8913` / `0xdc9a...e55e` | 2,861,578,510 raw = 2.86e-9 FANS, max allowance | **$0** | live; no DEX pair |
| Aperture D83d — ERC-721 Uniswap V3 positions | Polygon | NPM `0xc364...FE88` / D83d approved | 141 approval logs, 128 unique tokenIds, **84 live approved**; all liquidity=0, tokensOwed=0 | **$0** | live check; valueless |
| Aperture D83d — other ERC20 approval holders | Polygon | various (59 token-owner pairs) | large allowances but **balance=0** (WMATIC/WETH/USDT0/LINK/WBTC/AAVE/etc), or balance>0 with allowance 0 (USDT0 2,543 raw) | **$0** | live; not drainable until funded |
| Other Polygon Aperture contract | Polygon | `0x8B85229E40B7ECe4161d640D29760128B524eFF6` | 25 approval logs/11 pairs; e.g., `0xc1f4...` holds 7,987.0755 token 0xc3c7 + 0.7144 WETH but allowance 0 | **$0** | live; not drainable (`evidence/contract_8b85_live_scan.json`) |
| Official Aperture V3/V4 26 contracts (other chains) | ETH/Arb/Base/Avax/Scroll/Optimism/BSC/Unichain/Manta | dossier `v3v4_affected_contracts.json` | Ethereum D83d TRU 3,477,020.1059 TRU allowance but `TRU.paused()=true` (spot-checked); Arb/Base/Avax/Scroll empty positions/no value; 4 chains approval scan limited | $0 (per dossier/spot check) | Ethereum/others spot-checked; Optimism/BSC/Unichain/Manta **UNVERIFIED** |
| Duplicate/overlap | — | — | no other EX dossier/report targets Aperture LM | — | `pocs/INDEX.csv` only EX-66; EX-38 report references EX-66 as distinct |

- **Aggregate arithmetic:** primary net $2.23499 + extra gross $0.08085 (SUSHI $0.046585 + WBTC $0.034067 + USDC $0.0002 + FANS $0) − extra gas ~470,000×275 gwei = 0.12925 POL = $0.00718 ≈ **$2.30866 max net**. Even draining every live positive allowance to `0xD83d...` on Polygon cannot reach $5. No sibling/chain adds meaningful value; cap is victim balances + DEX exit liquidity.

## 7. Timing, locks and maturity

- **Best execution window:** immediately; there is **no gate** (no oracle/epoch/report/NAV/keeper/liquidation/victim action). The only precondition is the victim's existing balance+allowance, both live. There is nothing to manufacture; race is against victim revocation or copycat searcher. Preflight re-reads victim balance/allowance and bytecode hash immediately before private submission.
- **Locks >24 h:** none (`msg.value` 100 wei, immediate drain and swap; no lock/cooldown/vesting). Maturity **0 days**. If using Across back to Ethereum, fill ~6 s; otherwise same-chain exit immediate. Ways to shorten bypass irrelevant (no lock).
- **Dated calendar (UTC):**
  - `2026-12-22T01:06:06Z` (fresh pin block 99464028): state verified; fork exploit PASS; negative controls PASS; WETH out exact 0.0015197042110072.
  - `2026-12-22T01:25:45Z` (latest recheck block 99464814): victim SHIB 807,849.86269988, allowance unchanged, D83d code unchanged, pair reserves unchanged.
  - `T0 + 0–5 min`: `./run.sh --dry-run` on archive fork; verify chain 137, D83d code hash, victim balance/allowance, QuickSwap quote; fund EOA with ~0.002 POL gas (or bridge/swap via Across as in §2); optionally run `forge test` locally.
  - `T0 + ~5 min`: submit 3 txs via `PRIVATE_RPC_URL=<Polygon Private Mempool endpoint> CONFIRM_BROADCAST=YES PRIVATE_KEY="$PRIVATE_KEY" ./submit.sh --send`; tx1 drains SHIB, tx2 approves QuickSwap, tx3 swaps to WETH (minOut 0.0015 WETH). Inclusion next Polygon blocks (~2 s each).
  - `T0 + same day`: hold WETH on Polygon or bridge via Across to Ethereum (~6 s, fee ~$0.0149); no lock/maturity.
  - `T0 + 1 day+`: one-shot complete; revisit only if victim/other holders receive new SHIB/positive allowances (monitor Approval/Transfer logs).

## 8. Risk assessment

| Risk | Likelihood | Impact | Mitigation | Residual |
|---|---|---|---|---|
| Smart contract: `0x67b34120` calldata template/offset differs under live state or call reverts; closed-source behavior unknown beyond fork | L | M | Fork-proven exact patched calldata at fresh pin; run.sh checks D83d code hash `0x44ab...7856`, chain 137, victim state; test negative controls; template patched from live balance/allowance | Low; closed-source source-equivalence inherently UNVERIFIED |
| Smart contract: Aperture admin upgrade/pause/change (no proxy? direct contract closed source) | L | L | Code hash preflight; no owner/admin call needed; monitor immediate preflight; if code changes abort | Low |
| Market: victim revokes allowance or transfers SHIB before inclusion; another actor drains/liquidates | M | H (opportunity lost) | Submit promptly via private endpoint; preflight checks balance/allowance; one-shot, loss only gas $0.0133 + 100 wei | Medium race; economics tiny |
| Market: SHIB/WETH pair reserves/price move; swap slippage or thin liquidity | L | M | Live reserves 7.35M SHIB/0.0154 WETH; selling 807.8k SHIB (~11% reserve) included 0.3% fee + ~? impact; `MIN_WETH_OUT_WEI=0.0015` (98.7% of expected) aborts bad fills; private submission avoids sandwiching | Low-Medium; if pool drained, hold SHIB and retry |
| Execution: 3 sequential txs; approve/swap revert; nonce/RPC/key handling; state drift between simulation and inclusion | M | M | Guarded run.sh/submit.sh; chain-id/code/state preflight; private RPC; once drain lands funds in EOA; rollback/retry swap; no key in files | Low; gas loss <$0.02 |
| MEV/front-running: public-mempool copycat replaces recipient and steals SHIB; victim revokes | H if public | H | Mandatory private route: Polygon Private Mempool endpoint via `PRIVATE_RPC_URL` (or bloXroute Polygon private_tx); never public mempool; submit immediately; small prize reduces searcher interest | Medium; no same-block atomic bundle on Polygon EOA path, but drain tx private |
| Bridge: funding/repatriation delay, Across relayer/counterparty, wrapped-asset, bridge contract risk | L | M | If already on Polygon, no bridge; Across live quote 6 s at profit size, amount above min; fallbacks hold WETH/Polygon PoS bridge/CEX; gas token via QuickSwap WETH→WMATIC→POL | Low; bridge fee $0.0149 reduces net to ~$2.22 |
| Regulatory/legal: exploit/MEV, sanctions, CEX KYC/off-ramp, jurisdiction, securities classification of WETH/SHIB | L | M | Self-custody EOA; no KYC on-chain; profit is WETH (not security); user responsible for jurisdiction/legal review; read-only package | Medium legal uncertainty; user decision |
| Counterparty: Aperture closure/abandonment, victim EOA behavior, Chainlink feed | L | M | Exploit needs no Aperture cooperation; victim is passive EOA; valuation based on Chainlink + realized QuickSwap quote; code hash checked | Low |
| Sibling/unverified: other chains or hidden allowances with value; USD price moves | L | L | Polygon full Approval log scan + 84 NFT checks + 0x8B85 scan; aggregate cap $2.309; cross-chain residual scan as dossier; ETH price moves are the only material upside trigger (see §10) | UNVERIFIED for Optimism/BSC/Unichain/Manta historical approvals; no impact on Polygon NO-GO |

- **Worst-case loss:** Primary path: 100 wei msg.value + gas 0.239578 POL = **$0.0133** if the exploit call reverts (e.g., victim revoked/allowance changed) or copycat wins; no token principal at risk. If drain succeeds but swap fails/reverts, attacker holds 807,849.86269988 SHIB in EOA (can retry swap; current exit ~$2.25; worst-case if SHIB/WETH pool is drained/price collapses, value could approach $0 and you still only spent $0.0133 cash). If bridged to Ethereum and bridge fails, WETH remains on Polygon; Across relayer failure would delay/refund, not add principal loss. Worst-case cash loss **≈$0.0133** (plus negligible 100 wei); no flashloan/lock.

## 9. Execution package

- **Files:**
  - `broadcast/README.md` — exact commands, env names, addresses, expected output, abort conditions, explorer links, bridge/private-mempool routes.
  - `broadcast/run.sh` — preflight + dry-run default; `--broadcast` requires `CONFIRM_BROADCAST=YES`, `PRIVATE_KEY`, `PRIVATE_RPC_URL` (no public default), chain id 137 and state/code checks.
  - `broadcast/submit.sh` — private-mempool wrapper; dry-run unless `--send`; requires `CONFIRM_BROADCAST=YES`, `RPC_URL`, `PRIVATE_KEY`, `PRIVATE_RPC_URL`.
  - `broadcast/script/Exploit.s.sol` — builds patched `0x67b34120` calldata with recipient=attacker and live amount=min(balance,allowance), calls D83d with 100 wei, approves QuickSwap router, swaps SHIB→WETH with minOut; `SIMULATE_ONLY=1` fork dry-run uses prank/funds placeholder with 1 ETH; live mode `startBroadcast`.
  - `broadcast/unsigned_txs.json` — 3 unsigned tx templates (D83d call with placeholder attacker `0x...BEEF`, SHIB approve, QuickSwap swap).
  - `broadcast/test/Exploit.t.sol` — fork positive SHIB test, aux SUSHI/WBTC drain test, 2 negative controls.
  - `broadcast/foundry.toml`, vendored `broadcast/lib/forge-std/` (not listed in verdict files).
- **Exact commands (copy-pasteable; env names only):**
  ```bash
  cd execution-campaign/reports/EX-66-aperture-lm-polygon-v3-v4-arbitrary-call/broadcast
  export RPC_URL="<Polygon mainnet read RPC>"
  export FORK_RPC_URL="<Polygon archive RPC for fork dry-run>"   # defaults to RPC_URL
  ./run.sh --dry-run
  # broadcast only after reviewing REPORT.md (NO-GO; not recommended economically):
  export CONFIRM_BROADCAST=YES
  export PRIVATE_KEY="<your funded EOA private key in your own shell>"
  export PRIVATE_RPC_URL="<Polygon Private Mempool endpoint from Polygon dashboard>"   # or private-tx RPC; no public default
  ./submit.sh --send
  ```
- **Env var names only:** `RPC_URL`, `FORK_RPC_URL`, `PIN_BLOCK` (default 99464028), `SENDER_ADDRESS`, `MIN_WETH_OUT_WEI` (default `1500000000000000`), `PRIVATE_KEY`, `PRIVATE_RPC_URL`, `CONFIRM_BROADCAST=YES`, `SIMULATE_ONLY` (set by run.sh).
- **Preflight checks (run.sh):** chain id 137; D83d code hash `0x44ab4b1d326b10ecc84b992cc0bea7b645febb042de9d59ce24d48bb9bfc7856`; victim SHIB balance >0; allowance >0; pair reserves printed. Broadcast adds: `CONFIRM_BROADCAST=YES`, `PRIVATE_KEY`, `PRIVATE_RPC_URL` chain id 137, sender POL balance >0, live victim balance/allowance >0, live code hash matches.
- **Expected output:** preflight `chain_id=137 ... victim_shib_wei=807849862699880000000000 ... allowance_wei=115792...955211`; dry-run `Script ran successfully.` / `DRY-RUN complete` (`evidence/dry_run.log`, trace `evidence/dry_run_trace.log`); fork test `weth_out_wei: 1519704211007200`, net ≈$2.235 (`evidence/fork_tests.log`).
- **Abort conditions:** wrong chain id; D83d code hash mismatch; victim SHIB balance or allowance zero (revoked/drained); sender POL zero; `CONFIRM_BROADCAST != YES` or `PRIVATE_RPC_URL` unset in broadcast mode; broadcast RPC chain id !=137; any script revert or final QuickSwap quote below `MIN_WETH_OUT_WEI` (swap tx reverts, SHIB remains in EOA).
- **Simulation/fork evidence:** `evidence/fork_tests.log` (4 tests, pin 99464028), `evidence/dry_run.log`, `evidence/dry_run_trace.log`, `evidence/live_rpc_reads_pin.json`, `evidence/live_rpc_reads_latest.json`.
- **Private-mempool submission command:** `RPC_URL="<Polygon RPC>" PRIVATE_RPC_URL="<Polygon Private Mempool RPC>" CONFIRM_BROADCAST=YES PRIVATE_KEY="$PRIVATE_KEY" ./submit.sh --send` (or use bloXroute `polygon_private_tx` via `https://api.blxrbdn.com/` with Authorization header and your locally signed raw tx if you prefer the Cloud API; do not use public mempool).
- **Rollback/exit plan:** if tx1 (D83d call) reverts (victim revoked/moved SHIB or copycat took it), only gas ~$0.0133 + 100 wei lost; re-read state before retry. If tx1 succeeds but approve/swap fails, attacker holds 807,849.86 SHIB in EOA; retry approve/swap with updated quote or route via another Liquid pair/router; no protocol lock. If bridged WETH via Across fails, WETH remains on Polygon; use fallback bridge/CEX or hold. No contract deployment; no admin role; no key/secret stored.

## 10. Verdict and reasoning

**NO-GO — category `no_go`.** The vulnerability is real, live, and fork-proven at fresh Polygon pin 99464028 (latest recheck 99464814): D83d runtime code hash unchanged `0x44ab...7856`, victim holds 807,849.86269988 SHIB with allowance >10^77, fork call drains all SHIB and QuickSwap returns exactly `1519704211007200` wei WETH. At live ETH/USD $1,479.43, gross = **$2.2483**, gas $0.0133, **expected net now = $2.235**; aggregate max across all live Polygon approvals to D83d = **$2.309** net. Minimum capital **$0.0133 ≤ $500**; flashloan unnecessary; one-shot/not loopable; maturity 0 days; same-chain/repatriation route exists (Across Polygon→ETH fee ~$0.0149, 6 s, net ~$2.22).

- **Decisive blocker:** expected net **$2.235** (max aggregate **$2.309**) is below the campaign's **$5** minimum-profit rule. Dossier's $2.7212 net was based on ETH $1,797.88; live ETH $1,479.43 reduces gross by $0.484. The victim balance is fixed/one-shot (~$2.25 at live prices), and there are no other material live approvals on Polygon or verified valuable ones on other chains.
- **What would flip NO-GO → GO (executable_within_budget if atomic/no lock):** ETH/USD rising above ~**$3,300** (2.23x from $1,479.43) for the primary victim alone (gross > $5.02 net after gas), or ~**$4,900** if accounting for bridge back to Ethereum; or the victim's SHIB balance increasing ~2.2x+ (or additional live funded approvals to D83d on Polygon/other chains adding >$2.7); or a material new live victim/allowance discovered on Optimism/BSC/Unichain/Manta; or campaign threshold lowered. None holds at the live pinned state.
- **Residual caveats for parent:** (1) Dossier reported net $2.7212 with old ETH price and "max uint256" allowance; live net $2.235 and exact allowance is max-minus-spends (still irrelevant). (2) Dossier stated "one verified live instance, not an aggregate bound"; we enumerated all Polygon Approval logs to D83d (546 logs), found only ~$0.081 extra gross (SUSHI/WBTC/USDC dust) and all 84 live NFT approvals valueless — aggregate still <$5. (3) Optimism/BSC/Unichain/Manta official contract approval history could not be exhaustively scanned (`UNVERIFIED`; free explorer log APIs unavailable); primary Polygon finding already triggers NO-GO. (4) Closed-source contract; behavior proven on deployed bytecode, not source equivalence. (5) No broadcast/sign performed; unsigned templates use placeholder attacker and pinned-fork values; regenerate via explicit script with your EOA.

## 11. Evidence index

- `evidence/blocks.json` — raw headers for dossier pin 99457318, fresh pin 99464028, latest recheck 99464814, Ethereum price-reference block 26682636.
- `evidence/live_rpc_reads_pin.json`, `evidence/live_rpc_reads_latest.json` — raw `eth_call`/`eth_getCode` responses and decodes for D83d, victim SHIB balance/allowance, SHIB/WETH pair, QuickSwap router quotes/factory, WMATIC/USDC pair, chain id/gas price, Chainlink ETH/USD & BTC/USD with round data.
- `evidence/deployed_code.json` — D83d and 0x8B85 runtime sizes/keccaks at dossier pin/fresh pin/latest; `source_status.json` closed-source note; `source_excerpts_historical.txt` reference tx/template.
- `evidence/fork_tests.log` — forge test at pin 99464028: 4 tests PASS (SHIB positive `weth_out=1519704211007200` gas 871,193; aux SUSHI/WBTC drains; 2 negative controls).
- `evidence/dry_run.log`, `evidence/dry_run_trace.log` — guarded `./run.sh --dry-run` output and Forge `-vvvv` trace at pin.
- `evidence/negative_controls.json` — independent negative controls summary.
- `evidence/approval_scan_summary.json`, `evidence/poly_d83_approval_logs_raw.json` (546 raw logs), `evidence/poly_d83_live_allowances_raw.json` (59 token-owner live reads), `evidence/poly_d83_nft_positions_live.json` (128 tokenIds, 84 live approved, zero value), `evidence/contract_8b85_live_scan.json` (other Polygon contract, zero drainable).
- `evidence/calculations.json` — full live numbers, gross/net/gas/min-cap/max aggregate/repatriation arithmetic.
- `evidence/sibling_scan.json` — sibling/overlap analysis and cross-chain residual notes.
- `evidence/bridge_quotes_across.json`, `evidence/bridge_routes.json` — live Across quotes ETH→Polygon 0.005 ETH and Polygon→ETH exact profit size WETH, plus gas-token acquisition and fallbacks.
- `evidence/unverified.json` — `UNVERIFIED` items.
- **UNVERIFIED blockers:** (1) Optimism/BSC/Unichain/Manta official 26-contract historical approval scan not exhaustive (blocker: free explorer log APIs unavailable/archive limits); dossier states official addresses had zero native/common-token balances; does not affect Polygon NO-GO. (2) Closed-source D83d source↔behavior equivalence not possible (blocker: no verified source); deployed bytecode fork-proven. (3) Aux SUSHI/WBTC drain calls fork-proven, but their DEX exits valued by QuickSwap quote/Chainlink rather than combined-multi-token realized swap (both <$0.05 gross; no verdict impact). (4) Mainnet broadcast/private relay inclusion not performed (read-only rule).
