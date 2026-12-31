# xfam.tech — chunked-buy pricing-formula bug + self-subject fee rebate drains xfam shares escrow

- **Protocol:** xfam.tech (`SoFi`, track `payments-fintech`; queue rank 1317, wave 27 agent 9)
- **Chain:** Starknet mainnet (`SN_MAIN`), only claimed chain
- **Pinned block / fork block:** `19983626` (`block_hash 0x483c563b5da4c24dbebcc5a95f992201a7588232c9e89bb7a6ed2eb0e3953e9`, 2026-12-24)
- **Verdict:** **EXTRACTABLE — HIGH** (live state-transition simulation succeeds; net positive after gas)
- **No EX number assigned** (parent assigns campaign EX IDs from EX-01)
- **PoC / evidence:** `research/campaigns/remaining-defi-categories/waves/wave_27/work/xfam.tech/evidence/sim_exploit.py`, `sim_result_19983626.json`, `pinned_state_and_exploit.json`
- **Address set / lineage:** `research/campaigns/remaining-defi-categories/addresses/xfam.tech.json`
- **Source / equivalence:** `github.com/xfam-tech/xfam.tech-Contracts` commit `09f6280` `src/xfam.cairo`; compiled with **scarb 2.3.0** gives class hash `0x01c3042c09b3759f1a1475213653da0713533db2924666ce5f42ad26524a7080`, **exactly equal** to the deployed class hash at `0x0568...` (`0x1c3042...`). Deployed code is the audited source.

## Addresses (Starknet, complete family)

DefiLlama `sumTokens.js` `xfamtech` owner is `0x0568c49d2ac0f614b69f675250df807c7baa62ef2ab77c4dd101be194f79c314` (xfam shares v1, code size 7,633 Sierra entries, ETH balance **164,161,782,731,936 wei** at block 19983626). Deployer/owner `0x4a43042e390f6e25c859e89bdfdc6217b4baf62fd63668116ad676fb90be578` (Argent account, nonce 31, 34 parsed txs) has **5 UDC deployments**:

| Role | Address | Class hash / code | Balance at pin 19983626 |
|---|---|---|---|
| **xfam shares v1 (TVL)** | `0x0568c49d2ac0f614b69f675250df807c7baa62ef2ab77c4dd101be194f79c314` | `0x1c3042c0...a7080` = scarb 2.3.0 build of `src/xfam.cairo` | **164,161,782,731,936 wei ETH** |
| Multicall (unused) | `0x5083b88324414ff11debea4611b7dd802b0bec3339e0e26d480d17e2e78f4dc` | `0x1b3fdfe8...1ccc8` = scarb 2.3.0 build of `src/multicall.cairo` | 0 |
| xfam shares v2 legacy (unused) | `0x578181a8c6ea76dc4ef59cb462962cc8cb8623e77a36d7df22e56132cfc1a3f` | `0x483a9518...941c40` (adds `with_draw_ETH`); 0 txs/events, protocol fee dest unset | 0 |
| NFT factory | `0x3ef494d06e4d1c4a805c53d7c8c1c0c654d1985b6f9f7b27fb84134f4d3119f` | `0xe7820299...9b3`; emitted 12 `NftCreated` events | 0 |
| NFT sale | `0x392908ee15d6826b45517866450607288f597425d9b12be6b5f3354aa5835bc` | `0x31787b8e...b5bc`; 10 mints, 5% fee to `0x7d80...` | 0 |
| 12 NFT collections (children) | `0xb57e...` `0x6abd...` `0x3431...` `0x1f9b...` `0x546f...` `0x7c4c...` `0x2f77...` `0x472b...` `0x57c0...` `0x9a1c...` `0x7f3b...` `0x4601...` (full list `addresses/xfam.tech.json`) | all `0x7fddecc4...164` (declared block 405205) | 0 ETH each |

Deployer creations complete: blocks 365982/365993/366102/405195/405199 (txs in `addresses/xfam.tech.json`); factory created exactly 12 collections (blocks 405211..465177), all of the same class, all with 0 ETH. No other value-holding deployment family. Spam ERC-20s sent to v1 (`strkfi.net`, `starksfi.cc`, `strkhub.net`) are untrusted/unpriced dust.

## Bug / root cause

1. **Inconsistent price potential (`src/xfam.cairo` L310-318).**
   `get_price(supply, amount)` subtracts a different polynomial for the lower endpoint than it uses for the upper endpoint:
   - `sum1 = supply * (supply + 1) * (2 * (supply + 1)) / 6`  (uses `2n+2`, i.e. `G(n)`),
   - `sum2 = (supply+amount) * (supply+amount+1) * (2*(supply+amount)+1) / 6` (uses `2n+1`, i.e. `S(n)`),
   - `price = (sum2 - sum1) * 1e18 / 20000`.
   So `price(supply, amount) = S(supply+amount) - G(supply)` where `G(n)-S(n) = floor(n(n+1)(n+2)/6) - floor(n(n+1)(2n+1)/6)` ≈ `n(n+1)/6 > 0`. The function is **not additive in trade size**: splitting one buy of N shares into N single-share buys lowers the total cost by `Σ_{n=1}^{N-1} (G(n)-S(n))` relative to N.
   - `buy_shares` (L201-235) charges `price(supply, amount) + protocol_fee + subject_fee + holder_fee`.
   - `sell_shares` (L237-270) when selling the accumulated N shares in one call charges/pays `price(supply-N, N) = S(supply)-G(supply-N)` (the "single N" price), which exceeds the sum of N single-share buy prices. Round-trip is normally negative only because of fees.
2. **Subject fee is rebated to the caller when `shares_subject == caller`.** `buy_shares`/`sell_shares` send `subject_fee` (5% each way, L229/L264) to the `shares_subject` parameter; there is no restriction that subject != caller (checked-out restriction commented at L205). If the attacker chooses `shares_subject = attacker`, the 5% buy subject fee and 5% sell subject fee return to the attacker, cutting effective fees from buy 12.5%/sell 7.5% to **buy 7.5% (protocol 2.5% + holder 5%) / sell 2.5% (protocol)**. That makes the pricing discrepancy profitable at small N.
3. **No excess refund is not needed; exact `value` is supplied.**

## Exploit path (7-call multicall from an unprivileged account; no roles)

1. Pick a fresh `shares_subject = attacker` (on-chain `get_shares_supply(attacker) == 0`; verified for the simulated account).
2. Approve the xfam contract for ETH (native Starknet ETH ERC-20 `0x049d36570d4e46f48e99674bd3fcc84644ddd6b96f7c741b1562b82f9e004dc7`).
3. Buy **1 share at a time**, five times, with `buy_shares(attacker, 1, required_value)` at current supplies 0,1,2,3,4. Query-verified prices (units of `1e18/20000 = 50,000,000,000,000 wei`): `1, 4, 8, 14, 22` => `50e12, 200e12, 400e12, 700e12, 1,100e12 wei`; required values incl. 12.5% gross fees: `56.25e12, 225e12, 450e12, 787.5e12, 1,237.5e12 wei`, total **2,756,250,000,000,000 wei**. Subject-fee rebates received during these buys: **122,500,000,000,000 wei**; net buy cost **2,633,750,000,000,000 wei**.
4. Sell all 5 shares in **one** `sell_shares(attacker, 5)` call at supply 5. `price = S(5)-G(0) = 55 units = 2,750,000,000,000,000 wei`; caller receives `price - protocol_fee - subject_fee = 2,543,750,000,000,000 wei` plus subject fee `137,500,000,000,000 wei` = **2,681,250,000,000,000 wei**.
5. **Gross attacker profit = 2,681,250,000,000,000 − 2,633,750,000,000,000 = 47,500,000,000,000 wei = 0.0000475 ETH.**

## PoC / live state-transition evidence

`sim_exploit.py 19983626` crafts the exact v3 INVOKE transaction (Argent `__execute__` 7 calls: approve + 5 buys + 1 sell) from an existing funded Argent account `0x3fc2b5ed7568298430385af394c888bf09f6560ba611eddc56dea278bfdb607` (38.76 ETH, used read-only as the unprivileged actor; `SKIP_VALIDATE`/`SKIP_FEE_CHARGE`, no private keys) and calls `starknet_simulateTransactions` at pinned block **19983626** with `starknet_simulateTransactions([{block_number:19983626},[tx],["SKIP_VALIDATE","SKIP_FEE_CHARGE"]])`. Result: all 7 top-level calls `reverted=false`; `sim_result_19983626.json`.

Decoded ERC-20 `Transfer` events from the simulation trace give exact deltas:

| Account | Delta (wei) | Note |
|---|---:|---|
| Attacker `0x3fc2...` | **+47,500,000,000,000** | gross profit before gas |
| xfam shares escrow `0x0568...` | **−151,500,000,000,000** | 164,161,782,731,936 → **12,661,782,731,936** |
| Protocol fee destination `0x7d80...` | +104,000,000,000,000 | protocol fees 49e12 buy + 55e12 sell |

Fee estimation returned at pin: `l2_gas_consumed = 23,746,640`, `l1_data_gas_consumed = 480`, `overall_fee = 0x54f49e5bcdb8630 FRI`. Using pinned block gas prices (`l2_gas_price.price_in_wei = 0x8c0bd`, `l1_data_gas_price.price_in_wei = 0x8b1ee`): **gas fee = 23,746,640 × 573,629 + 480 × 569,838 = 13,622,034,878,800 wei = 0.000013622 ETH**. Net after gas = **33,877,965,121,200 wei = 0.000033878 ETH**.

## Economics at pin

- ETH price on the Starkscan portfolio snapshot at validation: **$1,529.2638/ETH**.
- Capital required inside the single multicall tx: ~0.002756 ETH buy value (returned/sold in same tx; no bridge, oracle, flash loan, slippage, or lockup). Account must hold enough ETH for the buys + gas.
- Gross profit: **0.0000475 ETH ≈ $0.07264**.
- Gas: **0.000013622 ETH ≈ $0.02083**.
- **Net profit after gas ≈ 0.000033878 ETH ≈ $0.0518** (positive).
- Gate: only account ETH capital (~0.0028 ETH, returned in the same tx) and current contract balance; xfam escrow has no other unprivileged drain and the exploit is repeatable on a fresh subject until the escrow balance is exhausted (one round drains 151.5e12 of the 164.16e12 wei, leaving 12.66e12 wei; smaller subsequent attempts cannot cover protocol/gas fees). Race risk if a sibling drains it first. Absolute TVL is tiny ($0.25), so this is a low-USD but live, proven extraction.

## Risks / limitations

- **Tiny absolute TVL:** 0.000164 ETH (~$0.25). Net USD ~$0.05 after gas; sensitivity to ETH price/gas — at pinned gas prices positive by ~2.5×; if L2 gas price rises ~2.5× the path turns negative.
- **Fee parameters are owner-settable:** current on-chain settings protocol 2.5%, subject 5%, holder 5%, referral 20% (all pinned above). Raising subject/holder fee above 5% or protocol above 2.5% would reduce/eliminate the discount edge; the `sum1` bug remains and is chunk-size-dependent regardless.
- **Contract balance constraint:** the 5-share path is chosen because the escrow only has 164.16e12 wei; larger N requires the escrow to pay out more than it holds after buys (reverts). This is modeled exactly in `sim_exploit.py`.
- **One existing funded account used only to simulate** (`SKIP_VALIDATE`/`SKIP_FEE_CHARGE`); real exploit requires an ordinary account with ~0.003 ETH, no admin/role/allowlist/signature. The protocol fee destination `0x7d80...` and owner `0x4a43...` are not used or compromised.

## Fix direction

- Replace `sum1` with the same standard square-pyramid potential used by `sum2`: `sum1 = supply * (supply + 1) * (2 * supply + 1) / 6` (or better, use one pure `S(n)`/`P(n)` potential and charge `S(supply+amount) - S(supply)` for both buy and sell) so price is additive/path-independent: `price(s, a+b) == price(s,a)+price(s+a,b)`.
- Do not refund subject fee to the same buyer when `shares_subject == caller` (enforce `shares_subject != msg.sender` or account fees separately), and/or bound the curve discount against a fee floor.
- Add invariant/fuzz tests for chunk-size invariance (`buy chunks then single sell`, comparing against single buy + single sell) and round-trip profitability <= fees.
