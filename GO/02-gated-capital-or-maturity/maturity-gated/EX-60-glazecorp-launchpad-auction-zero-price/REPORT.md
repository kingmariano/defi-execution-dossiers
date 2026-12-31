# EX-60 — GlazeCorp Launchpad zero-price Dutch Auction USDG drain — Robinhood Chain (4663)

**Verdict:** GO · **Category:** `maturity_gated`
**Confidence:** MEDIUM · **State checked at:** 2026-12-22T01:16:49Z / Robinhood block **143745762** (hash `0x669f706254c1ae2772bb5f0c72d37a917f4be536f2bae90621a97eb3abfb5ff3`, timestamp `1797902209`; L1 block 26682654)
**Dossier:** `extractables/conditional/EX-60-glazecorp-launchpad-auction-zero-price.md` · **Broadcast package:** `broadcast/`

## 0. TL;DR

- The zero-price Dutch auction defect is still live in deployed GlazeCorp `Auction` bytecode (`0xFe44...`, `0xFc9C...`, `0x07ce...` etc., 3,095-byte family): `currentPrice()` returns 0 once `block.timestamp >= epochStartedAt + epochDuration`; `buy(revenueReceiver, expectedEpochId, deadline, maximumPayment=0)` calls `resonance.distributeRevenue(auction)`, takes the auction's **entire** USDG balance, passes `0 > 0` as false, skips payment, transfers all USDG to `revenueReceiver`, and restarts the next epoch at `minimumPrice`. No payment token, allowance, victim, role, flashloan or principal is needed.
- At pinned block **143745762** (2026-12-22T01:16:49Z), all **146 current auctions / 48 launches** were scanned (plus 99 legacy V1 auctions): **18 are value-bearing** (current accrued USDG + balances = **105.17285 USDG**), **128 are zero-price now but hold 0 USDG**, and legacy resonances hold 0 USDG. **No value-bearing auction is zero-price at the pin**, so immediate extraction now is **$0**; the next zero gaps open in **6.10 h..36.34 h**.
- Fork proof at pin: `0xFc9C...` pre-zero `buy(...,0)` reverts; at its `zeroAt=1797924169` it succeeds with `paid=0` and transfers **5.383345 USDG**, and a second same-block buy reverts (epoch restarted at minimumPrice). Sequential next-zero buy simulation across all 146 auctions yields **18 successes = 653.787032 USDG** by **2026-12-23T13:37:15Z (36.34 h / 1.514 d)**; buying all after full stream vest yields **3,552.376611 USDG** (streams exhaust in ≤7 days).
- Costs/net: capital is **$1.49** (0.001 ETH Across funding; no payment token at zero; fits $500 easily). Next-zero net = **$652.17** (Across USDG→Ethereum USDC quote 653.787032→653.314832 USDC, fee 0.4722 USDG; 0.05% USDC→ETH fee $0.3267 + $0.01 L1 gas; L2 gas/tip budget $0.799; funding fee $0.0069). Full-vest net = **$3,547.28**. Flashloan unnecessary (zero required asset; atomic). Loopable across epoch resets until stream vest (`loopable=true`, **loops≈7** daily sweeps), cumulative max 3,552.376611 USDG gross.
- **Competition red flag:** between dossier pin 143545800 (~19:02Z) and our pin, **12/146 epochs reset — exactly the dossier's top-12 list** — by 6 senders (e.g., `0xFe44` epoch 38→39 at 00:44:19, buy tx `0xd51c92...` paid ~0.0653 WETH/128.22 LP for 96.865 USDG ≈ $0.3 spread). Active bots/users preempt positive-price decay before zero. GO is conditional on winning zero windows with a PGA priority tip or catching un-preempted targets; a preempted `maximumPayment=0` tx reverts paying only gas+tip. Confidence **MEDIUM** (race/operational risk); verdict **GO `maturity_gated`** because the path is live, permissionless, capital-dust, economically >$5, exit bribeable via Across, and has 18 independent windows.

## 1. Dossier re-derivation against live state

- **Chain / pin:** Robinhood Chain (Arbitrum Nitro v3.14.0-rc.1), chain id **4663**, native gas ETH. Live pin **143745762** hash `0x669f...bff3`, timestamp `1797902209` = **2026-12-22T01:16:49Z**, baseFeePerGas `20,044,000 wei` (`0x131d8e0`), gasLimit `0x4000000000000` (`1,125,899,906,842,624`). Dossier pin 143545800 timestamp 1797879766 (2026-12-21T19:02:46Z); delta **199,962 blocks / ~6.23 h**. Latest liveness check block **143755248** (`0x89187fe`, hash `0x82f811...7e91`, timestamp 0x6b29d3c0, baseFee 20,000,000 wei, gasPrice 20,062,000 wei); no reorg/code change (`evidence/liveness.json`).
- **Addresses / code (`evidence/code_hashes.json`):**

| Role | Address | Runtime size / hash | Dossier/live status |
|---|---|---:|---|
| Launchpad (current) | `0x6ff3828435E96e343678E58F4677Da1Dceee0C17` | 16,542 / `0x9af9de34f0789db8e55e384b087531a55b1255f67857fb16090af0c2b05c10d0` | matches dossier code meta; not changed |
| USDG (6 dp, Global Dollar) | `0x5fc5360D0400a0Fd4f2af552ADD042D716F1d168` | 170 / `0x864cc9ad53b338b82da1f7cab85ab0b3d5c8861acb422b6fec63cf36234f36a6` | codehash verified at pin |
| FullRange (pool wrapper) | `0x07B80789253aE7a4c5BC3d56B84Ac9e639F92800` | 19,793 / `0x60f0db6dd871afcbe5f4cc2ee5968c047a95e1c01d6e2fbf408b04914781f34b` | matches dossier code meta |
| Auction `0xFe44` (dossier top target) | `0xFe44bCdC2391aa76d5d942b763C009269846F8fe` | 3,095 / `0xe17ec3cbf9e306e8aaf975bfda93c9dd12bf7b01165765afacbbc45c3943b886` | exact dossier hash at pin |
| Auction `0xFc9C` (negative control) | `0xFc9C682B41dFFD96533a9e93aa1093e4eCd8b89B` | 3,095 / `0xa46257a16fe48ee2b6acd2feb1df600cd85974f0b6a86f72518432eeed5683b1` | exact dossier hash at pin |
| Auction `0x07ce` (largest live target) | `0x07ce0B01318135464CFcAeb109770eBC056098Ff` | 3,095 / `0x4c7640886f125739f91bd9cf4f820882b2c69eb698e65cbd7709b0225dca89d9` | matches dossier code meta (hash re-read at latest head 143755248; pinned historical eth_getCode pruned) |
| Resonance 0x2e50 (launch 35) | `0x2e501353E21fd7C11aa6bF07ab18f9d7D3c94a99` | 8,924 / `0x2ff8cbdf7bcdc4a37be35e90544c6ff3fa9f274a86d211bd9d0d1aefd4ce1391` | matches dossier meta at pin |
| Resonance 0xd6e7 (launch 3) | `0xd6e793d8370e578253ad6107fb9ae5b0593d3f24` | 8,924 / `0x2d3810bf0fcbc37e65459c3c89cdb2fd99b7ed1dc85bd5d6d9b3bd9982fe884b` | matches dossier meta (latest head) |
| Launchpad owner Safe | `0x19d73c1b60519c300bb609bb3fd1d30510f3b7da` | 345-byte proxy | 2/3 Safe per dossier; not used by path |

- **Exact deployed bug path (re-derived from dossier source + live bytecode/size/selectors and fork):**
  - `Auction.currentPrice()`: `elapsed = block.timestamp - epochStartedAt; if (elapsed >= epochDuration) return 0; return initialPrice - initialPrice * elapsed / epochDuration;` (linear Dutch decay; `minimumPrice == initialPrice` at live targets).
  - `Auction.buy(revenueReceiver, expectedEpochId, deadline, maximumPayment)`: checks epoch/deadline; calls `resonance.distributeRevenue(address(this))` transferring accrued/streamed USDG to the Auction; snapshots **entire USDG balance**; computes `paymentAmount = currentPrice()`; checks only `paymentAmount > maximumPayment` (with `maximumPayment=0` and price 0 this is `0 > 0 == false`); skips `_settlePayment` when `paymentAmount == 0`; transfers entire USDG balance to arbitrary caller-supplied `revenueReceiver`; increments epoch and restarts at `minimumPrice`. No minimum reserve, no minimum output, no `revenueReceiver == buyer` requirement, no payment-token approval needed at zero.
  - Verified live fork at `0xFc9C` (pin 143745762): pre-zero `currentPrice=18,434,531,466,960,162,331,938`, low-level `buy(attacker, epochId, now, 0)` returns `ok=false`, USDG delta 0; after `vm.warp(1797924169)` (`zeroAt`), `buy` returns `paid=0` and transfers `5,383,345` raw USDG (5.383345 USDG); second same-block `buy(maxPayment=0)` reverts and drains 0 because epoch restarted at `minimumPrice` (`evidence/fork_test.log`, `negative_controls.json`).
- **Live state read (raw `evidence/live_state_pinned.json` / `raw_rpc_reads.json` at block 143745762):**
  - **146 current auctions** across 48 launches; **48 current resonances** hold total **6,605.188241 USDG**, `remainingRevenue` total **6,395.604358 USDG**; current auctions' aggregate `balance + earnedRevenue` = **105.17285 USDG** across **18 value-bearing auctions**; **128 zero-price-now auctions hold 0 USDG**; **99 legacy V1 auctions** and 21 legacy resonances hold **0 USDG**.
  - Top live auctions at pin (price nonzero until zeroAt):
    - `0x07ce` (launch 3, epoch 249): earned 24.468307 USDG / bal 0; zero at **1797981451** (2026-12-22T23:17:31Z, 22.01 h); next-zero value **295.342520 USDG**.
    - `0xFe44` (launch 35, epoch 39): earned 3.206580 USDG / bal 0; zero at 1797986659 (2026-12-23T00:44:19Z, 23.46 h); next-zero value **142.076160 USDG**.
    - `0xf609` (launch 35, epoch 23): earned 17.255511 USDG / bal 0; zero at 1798033035 (2026-12-23T13:37:15Z, 36.34 h); next-zero value **71.038080 USDG**.
    - `0xd9bb` / `0x873a` (launch 42, epoch 6): each next-zero value **28.987199 USDG** at 9.70 h / 11.66 h.
    - `0x9ce7` / `0xdad0` (launch 35): each **26.639280 USDG** at 10.05 h / 21.71 h.
    - `0xc6c9` 11.160086; `0x8907` 8.879760; `0xFc9C` 5.383345; `0x1adb` 2.777142; `0x0eb2`/`0x5dd6` 2.548799 each; rest dust (full table `broadcast/targets.json`).
  - USDG: name "Global Dollar", symbol USDG, 6 dec, totalSupply 624,870,002.396167; DefiLlama USDG $1.000098. ETH $1,478.7689 (DefiLlama) / Chainlink ETH $1,479+ context.
- **What changed since dossier:**
  - **12 of 146 current epochs changed** between dossier pin and live pin; they are **exactly the dossier's top-12 auction list**: `0xFe44` epoch 38→39, `0xdad0` 38→39, `0x07ce` 248→249, `0x8907` 35→36, `0x1fb3` 35→36, `0x5dd6` 41→42, `0xaf7b` 37→38, `0x9e57` 37→38, `0x40dc` 37→38, `0x1adb` 49→50, `0x0388` 39→40, `0xc645` 10→11. Six sender EOAs/contracts executed buys at positive prices (5 by `0x4e284d...`, 3 by `0x4003bb...`, 1 each by `0xe9cc...`, `0xae5f...`, `0xfdf1...`, `0xfbce...`; some routed via Periphery `0xfc3268...` or `0x4c6690...`). Example `0xFe44` buy tx `0xd51c92...` at block 143728413 paid 128.2210788087 LP tokens via ~0.0653 WETH for 96.865026 USDG (≈$0.3 spread); lead times before old zero ranged 18.67 h to 0.08 h (`evidence/reset_activity.json`).
  - During a 13-min intermediate check (pins 143738341 → 143745762) **0 further resets** occurred among the 18 remaining value-bearing auctions.
  - Dossier's top-12 warp extraction 3,627.118906 USDG at old pin is now **3,552.376611 USDG** full-vest sweep at live pin (−74.742295 USDG extracted/reset by those buys/stream timing); however the 18 remaining auctions include large fresh accrued streams (e.g., 0x07ce 295.34 USDG next-zero, 0xFe44 142.08).
- **Difference table (dossier vs live):**

| Claim | Dossier (pin 143545800, 2026-12-21T19:02:46Z) | Live (pin 143745762, 2026-12-22T01:16:49Z) | Difference |
|---|---|---|---|
| Chain / code | Robinhood 4663; Auction family 3,095 B | same codehash family, USDG/Launchpad/FullRange unchanged | no change |
| Top-12 before/after PoC | 3,627.118906 USDG after 366d warp | **12/146 epochs reset** (top-12 exact); full-vest sweep now **3,552.376611**; next-zero sweep **653.787032** | top-12 preempted; no immediate funded zero auction |
| Top target 0xFe44 | epoch 38, earned 61.128925 USDG, zero 2026-12-22T08:22:33Z, PoC 942.972958 at +366d | epoch 39, started 1797900259 (00:44:19Z), earned 3.20658 USDG, zero 2026-12-23T00:44:19Z, next-zero 142.076160; full stream entitlement sum 96.865 paid +846.108 remaining | state changed by external buy; target reset; value redistributed |
| 0x07ce | epoch 248, earned 9.027773, PoC 162.042545 after 366d | epoch 249, earned 24.468307 USDG / next-zero **295.342520** at 2026-12-22T23:17:31Z | reset at 23:17 then accrued; now largest remaining target |
| `0xfc9c` | epoch 49 at dossier pin; earned 0.000339, balance 1.512966; PoC warp 52.789348 USDG | not reset; epoch 49, earned 2.009, balance 1.513, zero 07:22:49Z (6.10h), next-zero **5.383345 USDG** | unchanged epoch; live earliest value window |
| Total value-bearing | top 12 PoC; dossier said lower bound 3,627 | 18 value-bearing of 146; current balance+earned 105.17285; next-zero 653.787032; full-vest 3,552.376611 | precise full enumeration |
| Zero-price now | top 12 nonzero at pin; only after warp zero | 128 zero-price auctions all empty; 0 value now | timing gate remains |
| USDG / gas | $1/USDG; dossier 2,158,370 gas for 12 buys (~180k/buy), ~$0.13 at 20M wei | USDG $1.000098; baseFee 20,044,000 wei; 18×250k gas+tip $0.799 + Across/swap $0.81; funding $0.007 | costs priced into net |
| Active competition | not analyzed | **6 senders reset 12 top auctions in 6h**; repeated buys at tiny positive spread | new high-likelihood race risk |

## 2. Cross-chain funding and repatriation (ETH treasury)

Full details and URLs in `evidence/funding_exit_routes.md`, raw quotes `evidence/bridge_quotes.json`.

- **ETH → Robinhood Chain:**
  - **Primary (fast, live Across API quote):** Across v3 Ethereum SpokePool `0x5c7BCd6E7De5423a257D81B442095A1a6ced35C5` → Robinhood SpokePool `0xD29C85F15DF544bA632C9E25829fd29d767d7978`; native ETH input → WETH output `0x0Bd7D308f8E1639FAb988df18A8011f41EAcAD73` (unwrap to native gas ETH via `withdraw()`). 0.001 ETH quote: fee **0.000004650128091693 ETH** (0.465%; fixed gas dominates at tiny size), output **0.000995349871908307 ETH/WETH**, fill **~2 s**, min deposit **0.000338205750850587 ETH** (~$0.50), max instant 140.3087 ETH. 0.01 ETH quote: fee 0.000005299098 ETH (0.053%), output 0.009994700902 ETH. Funding fee used: **$0.00688** (0.001 ETH, covers ~18 buys at 250k gas + 0.1 gwei tip).
  - **Fallback canonical Arbitrum bridge:** Ethereum Delayed Inbox `0x1A07cc4BD17E0118BdB54D70990D2158AbAD7a2D` `depositEth()` (selector `0x439370b1`), L1 Bridge `0xDf8755334ce7A73cCF6b581C02eA649AE3E864b3`; delivers native ETH; ~10 min; L1 gas ~$0.01; no protocol minimum; retryable ticket redeem within 7 days if L2 leg fails. Other fallbacks: Relay / LayerZero-Stargate / CCIP / LiFi / CEX (not priced).
  - **Gas token acquisition:** ETH is native gas on Robinhood; Across gives WETH (one unwrap), canonical deposit gives native ETH; no faucet/swap needed. Base fee 20,044,000 wei + L1 data fee + optional tip. Budget: 18 buys × 250k gas conservative = 4.5 M gas → L2 base $0.133 + 0.1 gwei tip $0.665 = **$0.799**.
- **Robinhood → Ethereum (profit repatriation):**
  - **Primary Across USDG→Ethereum USDC:** Robinhood SpokePool `0xD29C...` → Ethereum SpokePool `0x5c7B...`; USDG `0x5fc5...` (6 dp) → USDC `0xA0b8...` (6 dp). 653,787,032 raw USDG (next-zero gross) → **653,314,832 raw USDC**, fee **472,200 raw USDG (0.4722)**, fill ~8 s, min 500,137 raw ($0.50), max ~439,362.54 USDG. 3,552,376,611 raw USDG (full-vest gross) → **3,549,875,572 raw USDC**, fee **2,501,039 raw USDG**. 1,000 USDG → 999.28656 USDC (fee 0.71344). Then on Ethereum swap USDC→WETH/ETH via Uniswap V3 0.05% pool `0x88e6A0c2dDD26FEEb64F039a2c41296FcB3f5640` (0.05% fee ≈ $0.327 next-zero / $1.775 full; L1 gas ~$0.01).
  - **Fallbacks:** (a) swap USDG→WETH on Robinhood (Uniswap V3 USDG/WETH 0.01% pool ~$8M per EX-43 evidence; not re-quoted) then Across ETH/WETH Robinhood→Ethereum (~2 s; fee ~0.05% at 0.01 ETH); (b) canonical withdrawal via Robinhood Outbox `0xf0ce991ea4A0d2400A4AB49b20ae333f6Dce3DE9` after **7-day challenge** + L1 claim gas; (c) Relay/LiFi/0x/CEX (Relay API rate-limited without key). USDG is native Global Dollar on Robinhood (170-byte proxy); direct Paxos redemption not tested.
- **Net repatriated value:** next-zero **653.787032 USDG → 653.314832 USDC → $652.1725 net** after funding/gas/tips/swap/L1 gas; full-vest **3,552.376611 USDG → 3,549.875572 USDC → $3,547.2849 net**. All-in minimum capital: **$1.49** (0.001 ETH bridge + $0.00688 fee; no payment token at zero; leftover ETH repatriable).

## 3. Private mempool / front-running

- **Robinhood Chain (EVM Nitro L2/L3):** centralized sequencer; per official docs (`docs.robinhood.com/chain/priority-gas-auction`, `/gas-and-fees`, fetched 2026-12-22):
  - **Mempool is private:** new txs enter an unordered waiting list; each 100 ms block/round moves it into a priority queue by tip; "the mempool stays private. PGA does not give anybody the ability to see or reorder other users' pending transactions." No public P2P mempool, no Flashbots Protect/MEV Blocker endpoint documented.
  - **Ordering = Priority Gas Auction (PGA) since 2026-12-17:** tip per gas `min(maxPriorityFeePerGas, maxFeePerGas - baseFeePerGas)`; highest tips first; ties by earliest arrival timestamp; block limit 32M gas; base fee floor 0.02 gwei; reverts still pay gas+tip; 12-second queue timeout.
  - **Submission command:** direct sequencer RPC `https://rpc.mainnet.chain.robinhood.com` (default) or own full node/trusted RPC:
    `cast send --rpc-url "$BROADCAST_RPC_URL" --private-key "$PRIVATE_KEY" --priority-gas-price 100000000 "$AUCTION" "buy(address,uint256,uint256,uint256)" "$RECEIVER" "$EPOCH_ID" "$DEADLINE" 0`
    or guarded `./run.sh --broadcast --auction "$AUCTION"` (sets `--priority-gas-price` from `PRIORITY_FEE_WEI`, default 0.1 gwei).
  - **Copycat/MEV analysis:** pending calldata is not publicly visible, but competitors can pre-schedule; observed **12 top auctions bought/reset by 6 senders in the 6 h before pin** at small positive spreads (e.g., 0xFe44 8.3 h before zero; some 0.08 h before zero). A preempted zero window is closed (epoch reset to minimumPrice); our `buy(maxPayment=0)` then reverts (epochId mismatch/price>0), losing only gas+tip. Mitigation: monitor `targets.json`; run preflight at/after `zeroAt`; set competitive priority tip (0.1–1 gwei; tip cost ~$0.02–$0.22 per 200k-gas tx at ETH $1,479, tiny vs 71–295 USDG targets); do not broadcast before zero (guaranteed revert); no victim/role needed.
- **Non-EVM:** n/a (Robinhood is EVM).

## 4. Flashloan feasibility

| Hypothesis | Provider/asset/fee/math | Verdict |
|---|---|---|
| Atomic flashloan of required asset | Required payment at zero is **0** (`maximumPayment=0`, `paymentAmount=0`); only gas ETH is needed (~$0.80 for 18 buys); cannot flashloan time/block.timestamp | **Unnecessary (zero principal; time-gated)** |
| Acquisition-only flashloan | No token acquisition at zero (payment token ignored when `price==0`); no need to borrow USDG | **Unnecessary** |
| LP/receipt/PT token flashloan | Not applicable; `buy` at zero does not take/transfer any LP/payment token | **Not applicable** |
| Flashloan + collateralized loop | No collateral/borrow position; no lending market interaction in path | **Not applicable** |
| Non-atomic substitute | Own 0.001 ETH gas float; wait for `zeroAt`; call `buy(...,0)` in one tx per auction; non-atomic across time because epoch gate cannot be advanced permissionlessly | **Feasible; no flashloan** |

`flashloan_feasible=false`, `flashloan_provider=""`, `flashloan_fee_usd=0`. Fork proof at pin used zero payment; no lender required.

## 5. Minimum capital and loopability

- **All-in minimum capital:** **$1.4856** = 0.001 ETH Across ETH→Robinhood ($1.4788) + $0.00688 fee; output 0.00099535 ETH covers L2 gas/tips budget 0.00054 ETH and leaves leftover. No payment token; no USDG principal; no lock. Fits **$500** budget (shortfall $0). If funding via canonical deposit: any amount + ~$0.01 L1 gas; minimum economic float ~$0.50 (Across min deposit 0.000338 ETH).
- **Loopability:** **loopable=true**, **loops≈7** daily sweeps over stream vest window (up to 7 days; 145 auctions 86,400s epoch, 1 auction 172,800s). Binding constraint is **time/epoch gate + competition**, not capital. Each successful buy resets that auction's epoch to `minimumPrice`; next zero = `block.timestamp + epochDuration` (24 h for 145, 48 h for 0xF609). Profit per sweep decays as `remainingRevenue` drains; stop condition: `remainingRevenue == 0`, auction balance+earned ≤ gas+tip, or all targets preempted/changed.
- **Arithmetic:** first sweep staggered over 6.10–36.34 h = **653.787032 USDG gross → $652.17 net**; cumulative to full vest (+366 d fork check; streams vest ~5.93–7 d) = **3,552.376611 USDG gross → $3,547.28 net**; repeated daily sweeps if contesting add ~$5.6 gas/tips over 7 days (7×18 buys at $0.8/18 = ~$5.6) → ~$3,541.7 net. No multi-month lock; streams exhaust ≤7d.

## 6. Maximum profit and siblings

- **Optimized size:** payment is zero; choose all value-bearing auctions at/after zero; skip dust (`0x980c` $0.000913, `0xf1eb` $0.076, `0x1920` $0.052 etc.) to save gas/tips. Live-liquidity cap = actual auction balance + `earnedRevenue` at execution; measured at pin:
  - **Next-zero sweep:** 18/146 yield USDG; **653.787032 USDG** gross, **$652.1725 net**; final target 2026-12-23T13:37:15Z. Top single: `0x07ce` **295.342520 USDG** at 2026-12-22T23:17:31Z (22.01 h); `0xFe44` **142.076160** at 23.46 h; `0xf609` 71.038080 at 36.34 h; `0xd9bb`/`0x873a` 28.987199 each; `0x9ce7`/`0xdad0` 26.639280 each.
  - **Full-vest sweep:** after streams exhaust (≤7 d; `+366 d` fork equivalent), all 146 bought once = **3,552.376611 USDG** gross, **$3,547.2849 net**. (If repeated daily sweeps required by competition, subtract ~$5.6 gas/tips → ~$3,541.7.)
  - Dossier top-12 warp PoC = 3,627.118906 USDG at old pin; live total dropped by 74.742295 due to the 12 preempting buys/stream differences; live total confirmed by full-vest fork.
- **Sibling / duplicate table:**

| Target | Chain | Address | TVL / live balance | Est. extractable (USDG / net USD) | Status | Evidence |
|---|---|---|---:|---:|---|---|
| 0x07ce launch 3 | Robinhood | `0x07ce0B01318135464CFcAeb109770eBC056098Ff` | earned 24.468307, zero in 22.01h | 295.342520 / ~$294.8 | value-bearing, epoch 249; largest | live_state_pinned, fork |
| 0xFe44 launch 35 | Robinhood | `0xFe44bCdC2391aa76d5d942b763C009269846F8fe` | epoch 39 reset; zero 23.46h | 142.076160 / ~$141.8 | value-bearing; previously drained 96.865 by bot | live_state, fork |
| 0xf609 launch 35 | Robinhood | `0xF6095a4632b26cCFDc0e7c95Ee48c62069F28725` | zero 36.34h | 71.038080 / ~$70.8 | value-bearing; duration 172800 | live_state, fork |
| 0xd9bb, 0x873a launch 42 | Robinhood | `0xd9BBf608...`, `0x873Ad307...` | each zero 9.70h / 11.66h | 28.987199 each | value-bearing | live_state, fork |
| 0x9ce7, 0xdad0 launch 35 | Robinhood | `0x9cE76bf3...`, `0xdad0d89B...` | zero 10.05h / 21.71h | 26.639280 each | value-bearing | live_state, fork |
| 0xc6c9, 0x8907, 0xFc9C, 0x1adb, 0x0eb2, 0x5dd6, 0x2528, others | Robinhood | `targets.json` all 18 | zero 6.1–36h | 11.16, 8.88, 5.38, 2.78, 2.55, 2.55, 0.24, dust | value-bearing | live_state, fork |
| 128 other current auctions | Robinhood | from `live_state_pinned.json` | zero price now, 0 USDG | 0 | empty; 121 zero-price now | scan |
| 99 legacy V1 auctions / 21 resonances | Robinhood | `launches_all.json` v1 family | 0 USDG | 0 | mock mUSDG; no active USDG | scan |
| Other GlazeCorp launches / resonances | Robinhood | 48 current resonances | total USDG 6,605.188241; remainingRevenue 6,395.604358 | included in full-vest 3,552.376611 | streams vest ≤7d; many flows go to mine/signal/bribe or unallocated | live_state_pinned |
| Duplicate / overlap check | — | EX-01..EX-83 | — | — | only EX-60 references GlazeCorp; other Robinhood EX-42/43/47/75/76 are different protocols | grep extractables/pocs |

- **What caps total:** live `remainingRevenue` in each launch Resonance (6,395.60 USDG across 48; only 3,552.38 allocates to auction stream entitlement at full vest); competition/preemption; USDG peg/bridge; per-epoch 24h gate. No legal/bridge exit cap at $3.5k scale (Across max ~439k USDG).

## 7. Timing, locks and maturity

- **Gate:** `block.timestamp >= epochStartedAt + epochDuration` per Auction (`currentPrice()==0`); every buy resets epoch to `minimumPrice`, restarting the clock. Cannot be manufactured/advanced permissionlessly (no warp on mainnet; no admin trigger). At pin, next zero times for the 18 value-bearing auctions span **6.10 h to 36.34 h** (full table `broadcast/targets.json`):
  - 2026-12-22T07:22:49Z (6.10 h) `0xFc9C` 5.383 USDG
  - 2026-12-22T10:58:36Z (9.70 h) `0xd9bb` 28.987
  - 2026-12-22T11:20:04Z (10.05 h) `0x9ce7` 26.639
  - 2026-12-22T12:56:10Z (11.66 h) `0x873a` 28.987
  - 2026-12-22T22:59:13Z (21.71 h) `0xdad0` 26.639
  - **2026-12-22T23:17:31Z (22.01 h) `0x07ce` 295.343 USDG (largest)**
  - **2026-12-23T00:44:19Z (23.46 h) `0xFe44` 142.076 USDG**
  - **2026-12-23T13:37:15Z (36.34 h) `0xf609` 71.038 USDG (last)**
- **Locks >24h:** no principal/token lock; value is time/epoch-gated. Expected next-zero sweep completes **2026-12-23T13:37:15Z** (`maturity_days=1.514`); full stream vest by **≤2026-12-29T01:16:49Z (+7 days)** (res35 `remainingRevenue` linear 2,107.253 → 1,752.063 after 1 day, 0 by +7 d; full-vest sweep at +366 d = 3,552.376611). Ways to shorten: pick earliest 6.1 h gate (`0xFc9C`); no on-chain warp bypass; pre-zero positive-price buy requires payment token/LP and is what competing bots do (not part of zero-price package); zero-price remains open indefinitely after zeroAt until any actor buys (so a missed race can be retried on the next epoch).
- **Dated calendar:** T0 2026-12-22T01:16Z (pin; preflight) → T0+2 s Across fund 0.001 ETH (or +10 min canonical) → first zero 07:22Z → large windows 23:17Z (`0x07ce`), 00:44Z (`0xFe44`), 13:37Z (`0xf609`) → each captured USDG bridged Across→USDC Ethereum ~8 s + USDC→ETH ~1 block (or hold USDG and bridge once after final sweep) → T0+7 d last streams exhausted (max full vest). If preempted, wait next epoch (`epochStartedAt+86400`).

## 8. Risk assessment

| Risk | Likelihood | Impact | Mitigation | Residual |
|---|---|---|---|---|
| Smart contract: preempted/epoch mismatch revert; changed bytecode | M/H | L for preemption; M for code | Preflight code size 3095, USDG codehash, epochId/currentPrice/timestamp; `maximumPayment=0` + epochId check -> revert pays only gas; codehash matches dossier | None beyond gas; Launchpad owner Safe 2/3 could alter future params/strategies (not existing Auction code per dossier) |
| Market: USDG depeg / exit price | L | M | USDG $1.000098; Across quote 0.072% for 654 USDG; fallback USDG→WETH/Uniswap or hold | stablecoin/bridge risk |
| Market: stream accrual ends earlier / value lower | L | L | Live entry amount = balance+earned at execution; preflight aborts if 0; fork verifies amounts | streams linear 5.93–7d; no borrowing against future |
| Execution: timing miss / wrong epoch / RPC / nonce / key | M | L | PGA/monitor; run.sh rejects before zeroAt or price!=0; private key env only; dry-run default; `targets.json` schedule | missed window retries next epoch or next target; gas loss only |
| MEV/front-running: competing bots preempt at positive price or zero | **H (observed 12/12 top reset in 6h)** | **H to unopposed expectation (lose that auction)** | Private mempool; high PGA tip (`PRIORITY_FEE_WEI` 0.1–1 gwei); submit only when gate open; multiple targets; 18 independent chances; no principal at risk | Competitor strategies/chain ordering off-chain; realized capture may be far below $653; if all preempted → $0 * |
| Bridge: Across delay/failure/limit; canonical 7-day | L | M | Quote 8 s / fee 0.072%; max 439k USDG; canonical Outbox fallback 7d + L1 gas; USDG→WETH fallback | bridge/relayer/counterparty risk; small value |
| Regulatory/legal: zero-price acknowledged design; ToS/contract dispute | L/M | L/M | Path is permissionless on-chain public code; GlazeCorp audits acknowledge no minimum proceeds (Veritise/Cyfrin per dossier); no KYC/sanctioned address; small amounts | acknowledged-risk/legal characterization UNVERIFIED; not undisclosed 0-day |
| Counterparty: owner Safe 2/3 / off-chain stream operator | L | L/M | Auction code immutable/hash verified; owner can change Future params not existing auction; no role in call; monitor `remainingRevenue` and code size | admin could fill competitions/change launchpad; not block call directly |
| Smart contract: hidden guard / pause | L | M | Live fork PASS at pin; code matches; second-buy revert only due epoch reset (expected) | future upgrade only via owner for other contracts; USDG proxy unchanged |

**\* Competition scenario (explicit):** If all 18 value-bearing auctions are bought/reset by competitors before our zero-time tx (as happened to the prior top-12), zero-price sweep realized net = **$0** minus gas/bridge (~$0.01 if skipped after preflight, or ~$0.02–$0.30 per failed broadcast tx). This is the dominant residual risk and reason confidence is MEDIUM, not HIGH.

**Worst-case loss including gas/bridge (not only upside):** At zero no payment token and no principal; a reverted `buy` loses only gas+tip (~$0.02–$0.30 per tx at 20,044,000 base + 0.1 gwei tip for 250k gas = 0.0000504 ETH ≈ $0.0746 + tip $0.037 = ~$0.11); funding round-trip Across fee $0.0069; if you bridge 0.001 ETH and never capture, max loss ~**$0.12–$1.49** (bridge fee + gas/tips; unused ETH estimate recoverable after Across exit fee ~$0.005). No $3k or $500 principal at risk.

## 9. Execution package

- Files: `broadcast/README.md`, `broadcast/run.sh`, `broadcast/submit.sh`, `broadcast/foundry.toml`, `broadcast/script/EX60Buy.s.sol`, `broadcast/targets.json`, `broadcast/tx.json`, `broadcast/calldata.txt`. Evidence: `evidence/pinned_block_143745762.json`, `latest_block_143755248.json`, `liveness.json`, `live_state_pinned.json`, `raw_rpc_reads.json`, `code_hashes.json`, `token_reads.json`, `fork_test_source.sol`, `fork_test.log`, `nextzero_map.log`, `reset_activity.json`, `bridge_quotes.json`, `funding_exit_routes.md`, `economics_calc.json`, `price_sources.json`, `negative_controls.json`, `UNVERIFIED.md`.
- Exact commands/env names in `broadcast/README.md`; summary:
  `export RPC_URL="https://rpc.mainnet.chain.robinhood.com"`; `export RECEIVER="<your-address>"`; `./run.sh --dry-run --auction 0x07ce0B01318135464CFcAeb109770eBC056098Ff`; broadcast when gate open: `export PRIVATE_KEY=... CONFIRM_BROADCAST=YES_I_UNDERSTAND PRIORITY_FEE_WEI=100000000`; `./run.sh --broadcast --auction 0x07ce...`; repeat per `targets.json`. Raw `cast send` with `--priority-gas-price`.
- Preflight/abort conditions: chain id 4663; Auction code size 3095; USDG codehash; broadcast requires timestamp ≥ zeroAt, currentPrice==0, current balance+earned >0, PRIVATE_KEY, CONFIRM_BROADCAST, chain id; script checks expected>0 and deadline now+600; if preempted reverts.
- Expected output: dry-run preflight prints epoch/price/zeroAt/time_left/resonance/earned; forge script warps to zeroAt and reports `Script ran successfully.` with events `BuyPlan` / `BuySimulated`; fork evidence shows `paid=0`, `got 5,383,345` raw at `0xFc9C` and full sweep totals (653,787,032 next-zero; 3,552,376,611 full-vest). Simulation evidence: `evidence/fork_test.log` / `fork_test_source.sol`; dry-run tested at head 143757376.
- Private-mempool submission: no public mempool/private relay endpoint documented; direct sequencer RPC is the private mempool; use `run.sh --broadcast` or `cast send --priority-gas-price`; set `PRIORITY_FEE_WEI` high enough to win PGA round; monitor with preflight immediately before.
- Rollback/exit: tx is atomic; on revert no state change and no token transfer (gas+tip only); on success USDG is in receiver wallet, no approval to revoke; exit via Across `0xD29C...` 8 s → USDC Ethereum → Uniswap V3 0.05% → ETH; if Across down use canonical Outbox 7-day or hold USDG; unused ETH gas float can be bridged back via Across ETH or kept.

## 10. Verdict and reasoning

- **GO · `maturity_gated`**, confidence **MEDIUM**. Decisive numbers: pin 143745762; 146 current auctions (48 launches), 18 value-bearing, 128 zero-price empty; 0 USDG immediately extractable at pin; next-zero sweep **653.787032 USDG gross → $652.1725 net** by **2026-12-23T13:37:15Z** (maturity **1.514 days**); largest target `0x07ce` **295.342520 USDG** at **2026-12-22T23:17:31Z** (22.01 h); full-vest sweep **3,552.376611 USDG → $3,547.2849 net** (≤7 d); min capital **$1.49** (fits $500); loops≈7; no flashloan; fork PASS pre-zero revert / zero-price paid=0 / second-buy revert; USDG exit via Across 8 s 0.072% + Uniswap V3 0.05%. Dossier mechanism and amounts re-derived; state changed because 12 top auctions were reset/preempted by 6 active senders.
- **What flips to NO-GO:** every one of the 18 value-bearing auctions is preempted before zero and no new stream accrues (observed high-likelihood race; if all bids/competitor tips outpace our PGA tip, realized zero-price capture = $0 after gas); USDG loses peg/bridge disabled; owner/upgrade changes Auction/USDG code; if user cannot monitor the 6.1–36.3 h zero windows. A single captured window ≥ `0x07ce`/`0xFe44`/`0xf609` or smaller ones easily exceeds $5; even `0xFc9C` at 6.1 h yields ~$5.38 gross (~$4.8 net, just under $5) and larger targets follow.
- **Residual caveats for parent:** (1) Good-faith fork values assume no preemption; observed bots are a major risk, so set MEDIUM confidence and present gross/net as unopposed schedule; (2) zero-price/no-minimum is an acknowledged GlazeCorp design/audit risk (not undisclosed); (3) historical pin state pruned on public RPC after a few hours — raw reads/fork captured at pin and saved; (4) L1 data fee exact for 18 txs unmeasured; (5) legacy V1 family has no USDG; (6) no broadcast/sign/transfer performed, no keys stored.

## 11. Evidence index

| File | Contents / block |
|---|---|
| `evidence/pinned_block_143745762.json` | Raw Robinhood block header at pin 143745762: hash `0x669f...bff3`, timestamp 1797902209, baseFee 20,044,000 wei, gasLimit, l1BlockNumber 26682654 |
| `evidence/latest_block_143755248.json`, `evidence/liveness.json` | Later liveness check at head 143755248, chain id 4663, timestamps/hashes, gas price, base fee, doc sources |
| `evidence/live_state_pinned.json` | Full parsed scan of 245 auctions (146 current + 99 legacy), 48+ resonances, earnedRevenue, balances, epoch/price/started/duration/paymentToken/resonance at pin |
| `evidence/raw_rpc_reads.json` | Raw JSON-RPC eth_call results for every auction/resonance field + getReserves/balances at pinned block |
| `evidence/code_hashes.json` / `token_reads.json` | Runtime sizes/hashes (Auction family, Resonance, USDG, Launchpad, FullRange) + USDG/WETH metadata |
| `evidence/fork_test.log` / `evidence/fork_test_source.sol` | Fork at 143745762: 4/4 PASS — pre-zero revert, at-zero paid=0 got 5.383345 USDG, second-buy revert, full-vest 3,552.376611, next-zero 653.787032, vesting linearity |
| `evidence/nextzero_map.log` | Index→auction→USDG mapping for the 18 next-zero sweep results |
| `evidence/reset_activity.json` | 12 epoch resets between pins: auction, old/new epoch, block, tx, sender, log data; proves active competition |
| `evidence/bridge_quotes.json` | Live Across suggested-fees quotes (ETH→Robinhood 0.001/0.01/0.1 ETH; USDG→Ethereum USDC for 653.787032/1000/3552.376611 USDG; USDG→Base USDC) |
| `evidence/economics_calc.json` | Exact gross/net/gas/tip/funding/swap math, target list with zeroAt, maturity dates, min capital |
| `evidence/price_sources.json` | DefiLlama prices (USDG $1.000098, ETH $1,478.7689, WETH $1,478.7689) snapshot |
| `evidence/funding_exit_routes.md` | Detailed ETH↔Robinhood routes, fees, times, minimums, fallbacks, net table |
| `evidence/negative_controls.json` | Structured fork negative/positive control results |
| `evidence/UNVERIFIED.md` | Competition/realized capture, full-vest per-resonance end time, L1 data fee, USDG issuer, sequencer internals, pruned pin, future launches, legal/design, no broadcast |

**UNVERIFIED blockers:** realized capture probability vs active bots/private orderflow; exact per-resonance full-vest end time (~5.93–7 d); exact L1 data fee; USDG direct issuer redemption; sequencer internals/own node not run; later historical RPC pruning of pin (raw saved); future new launches/streams; legal/acknowledged-design characterization. None blocks the live path/current fork-proven economics; all are risk inputs.
