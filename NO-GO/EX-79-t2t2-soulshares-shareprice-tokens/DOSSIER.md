# T2T2 — SocialFi soul-share pricing ignores room fund tokens + missing bindRoomAddr authorization (EXTRACTABLE)

- **Campaign:** remaining-defi-categories / wave 14 / agent 17 (queue rank 684)
- **Protocol:** T2T2 (SoFi, payments-fintech track)
- **Chains:** Ethereum (value extraction), Base (audited, no unprivileged drain found)
- **Pinned block:** Ethereum `26681481` (block baseFee 89,401,771 wei ≈ 0.0894 gwei); Base state at block `73486044`
- **Verdict:** `EXTRACTABLE`, confidence `HIGH`
- **Do not assign an EX number** — parent assigns campaign EX IDs from EX-01.

## Addresses

Ethereum family (deployers `0x8d10b676d16f30ba5daf8d36a9673d3077c594a0` and `0x000599acfccecaa85a4c83ab9b579d5a3f00a616`):

| Contract | Address | Note |
|---|---|---|
| T2SoulSharesFinance v1 | `0x1250160fac87d0a238dce5933cde9543962c5a7b` | **PRIMARY exploit target** — permissionless trading, curve price ignores room fund tokens; holds ETH + PEPE/RNDR/RLB/LINK/1INCH/XCN |
| T2SoulSharesFinance v2 | `0xa875755b23a38e06b669219aff9bb79845f43efd` | **SECONDARY bug** — `bindRoomAddr` lacks signature check when supply>0; 54 active rooms; holds 0.0937 ETH + room tokens (blocked value) |
| T2SoulSharesFinance v2 (early) | `0x0aae21537320170a70833ad5863cda7772e9fccb` | **SECONDARY exploit** — same missing signature; MIKE room drain nets 0.000455 ETH |
| T2SoulSharesSwapData | `0x0bBE0b9781143aC6761B26d0dD899F44422F9602` | used by 0xa875/0x0aae |
| T2SoulSharesSwapData v1 | `0xb650d70ee0f45f77b78d2620d093bcd4ef1a9a6f` | used by 0x125016 |
| VerifySig | `0xec1eac139bd2018e74b1fd5fbff4564a6207c291` | ETH ECDSA gate |
| T2T2Coin | `0x390e61F798267fe7aa9BBE61Be8BB1776250D44C` | ERC20 (ETH chain) — not a contract on Base (EIP-7702 EOA) |
| T2LockCoin | `0x5eb0ff21894453a213b6761d819b6c2d264a6266` | vesting vault; holds 1.757e27 T2T2 (no DEX liquidity) |

Base family (deployer `0x2cd0bbcf8cf76e771da5e21c5fbb7ea8bbc1e739`, 17 CREATEs): `0xE173A25C522385BB117b3044C79F534cD0a895EC` T2MultiverseSoulShares (4.5757 ETH), `0x322eB2629234bE6622d41d79A24141632A0f7D00` (0.0337 ETH), `0xC5EF91D8c49159a3484c5ef466D6C5d8743C6AE6` (0.0021 ETH), `0xf5633D5C3151c6038764D64A80E0d58cfEc87b8e` QuestClaim (0.1513 ETH), `0xd15b5e128b2cf2a8ecabdeb670ab1f76b8ed48ec` VerifySig, `0xc433d513bac8b683a90b84e1d5d970985af9cec6` T2T2Coin Base, plus ERC721/ERC1155/AccessControl/AA peripherals. See `addresses/t2t2.json` for all 31 contracts, code hashes, creation lineage.

## Bug 1 (PRIMARY): curve share price ignores fund-token backing on 0x125016

`T2SoulSharesFinance` (`0x125016...`) sells "soul shares" per room with price computed only from `basePrice` and a quadratic curve (`getPrice(supply, amount)` = `basePrice*amount + sum_{i=supply-1..supply+amount-1} i^2*1e18/16000`). Rooms also hold fund tokens (ERC20s bought via `excuteBuySingle` and tracked by `T2SoulSharesSwapData`). Neither `getPrice`, `getSharesTotalAmount`, nor `buyShares`/`sellShares` includes the value of those fund tokens in the share price. `buyShares`/`sellShares` are permissionless (`sharesCaller`: `msg.sender == tx.origin`). On `sellShares(subject, amount, swapFee)` the contract computes `sellRatio = price * 1e18 / getSharesTotalAmount(subject)`, then swaps `sellRatio` of **every** room fund token to WETH via Uniswap V3 (attacker chooses fee tier, 3000 used) and pays that plus `sellRatio * roomEthBalance` to the seller. A caller can therefore buy shares at the token-ignorant curve price and immediately sell them to claim a pro-rata slice of the room's real ERC20 assets.

**Room 7059689498325622784** at block 26681481: supply=2 (2 existing shares), `roomEthBalance`=15,639,901,398,018,006 wei, fund tokens held by `0x125016`: 3,504,965.973 PEPE, 0.4132 RNDR, 9.3533 RLB, 217,695.8 XCN (via token list), etc.

### Path (single cycle)

1. `getBuyPriceAfterFee(7059689498325622784,1)` = `10,455,000,000,000,000` wei = 0.010455 ETH.
2. Call `buyShares{value:10,455,000,000,000,000}(7059689498325622784,1)`: supply 2→3; attacker share balance=1; `roomEthBalance += 10,250,000,000,000,000` wei.
3. Call `sellShares(7059689498325622784,1,3000)`: `sellRatio = 0.01025 / 0.0303125 = 0.33814432989690724`; contract swaps 33.8144% of each fund-token holding to WETH via Uniswap V3 fee=3000 pools (`amountOutMin=0`), unwraps WETH to ETH, and pays `11,882,485,753,007,431` wei to attacker. Supply 3→2.
4. Repeat: round net profits are `1,427,485,753,007,431`, `806,108,982,127,224`, `394,871,413,383,332`, `122,701,378,176,582` wei. 5th round would be negative; stop at 4 rounds.

**Result (exact wei):** cumulative profit **2,751,167,526,694,569 wei = 0.002751167526694569 ETH**. Room supply restored to 2; `roomEthBalance` ended at 19,213,845,927,761,777 wei (from 15,639,901,398,018,006); ~80.81% of the room's PEPE/RNDR/RLB/XCN was sold by the contract to WETH and paid to the attacker (about 2,832,397 PEPE + 0.334 RNDR + 7.559 RLB).

### Economics

- ETH price at observation: $1,475.71; gross profit ≈ **$4.06**.
- Gas at pinned block: 4 cycles used ≈ 3,745,771 gas in the proof test; base fee 89,401,771 wei (~0.0894 gwei) ⇒ gas cost ≈ 0.000335 ETH ≈ **$0.49**.
- **Net after gas ≈ $3.57 per attacker** (no flash loan/capital lockup beyond one 0.010455 ETH cycle; 4 cycles turnover ~0.042 ETH).
- Gate: permissionless; profitable while effective gas price < ~0.73 gwei (profit/3.75M gas). At the pinned block gas is ~0.09 gwei. Activity on `0x125016` is dormant since 2024, so no race/competition; room funds are still there.

### State transition summary

| Item | Before | After 4 cycles |
|---|---:|---:|
| attacker ETH | start | +2,751,167,526,694,569 wei |
| sharesSupply(room) | 2 | 2 |
| roomEthBalance(room) | 15,639,901,398,018,006 wei | 19,213,845,927,761,777 wei |
| PEPE held by 0x125016 | 5,976,163.19 | reduced ~80.8% of room's 3,504,965.97 PEPE |
| RNDR held by 0x125016 | 0.4132 | reduced ~80.8% of room balance |
| RLB held by 0x125016 | 9.3533 | reduced ~80.8% of room balance |

## Bug 2 (SECONDARY): missing signature check in bindRoomAddr on 0xa875 / 0x0aae

In `T2SoulSharesFinance` v2 (verified sources at `0xa875...` and `0x0aae...`), `bindRoomAddr(uint256 sharesSubject, uint256 timestamp, bytes _signature)` is `payable external sharesCaller whenNotPaused ReentrancyLock` and only calls `verifySinger(...)` inside `if (supply == 0) { buyInterShares(...); }`. For any room with `supply > 0`, it accepts an empty malformed signature and unconditionally overwrites `roomId2AddrMap[sharesSubject] = msg.sender`. The mapping gates `withdraw(subject)` (subject fee balance), `sellToken(subject,...)` (swap room fund tokens to WETH into `roomEthBalance`), and `excuteBuySingle(subject,...)` (spend `roomEthBalance` into arbitrary tokenOut). The fixed sibling `0x125016` requires `verifySinger` unconditionally and rejects the same empty-signature call.

- **0xa875 (`0xa875755b23a38e06b669219aff9bb79845f43efd`):** all 54 active rooms (supply 1..24) can be hijacked with an empty signature (fuzz 1000 runs). At the pinned block `masterFeeBalance` and `roomEthBalance` are all 0, and the room fund-token values are currently not sweatable via the forced routes: YOYO `sellToken` reverts with `UniswapV2: K` because YOYO is fee-on-transfer; SINK yields ~1.5 gwei; MIND/test pairs have 0–1 wei WETH; T2T2/MONKE/PKF/DOVA/Rait V3 pools have zero or dust liquidity. `sharesPool` 0.063076 ETH requires signed `buyShares(unitValue=0)`. Value is therefore currently blocked/stuck, but the access-control bug is live and will allow theft of any future masterFee/payable token balances or standard-token room funds.
- **0x0aae (`0x0aae21537320170a70833ad5863cda7772e9fccb`) — realized:** two active rooms (`7060906875327426560`, `7060916809100238848`) hold 272.306452769929185094 MIKE. Empty-signature hijack of both rooms, `sellToken(MIKE→WETH)` twice, `excuteBuySingle(WETH→attacker ATK token)` twice, burn attacker LP pair: **profit 455,288,480,069,933 wei = 0.000455288480069933 ETH** (~$0.67 gross). Gas ≈ 4,765,664 at base fee 0.0894 gwei ≈ 0.000426 ETH, leaving ~0.000029 ETH (~$0.04) net at the pinned base fee; profitable only while base fee ≤ ~0.095 gwei or with zero priority fee.

## PoC / reproduction

- Test file: `research/campaigns/remaining-defi-categories/waves/wave_14/work/t2t2/fuzz/test/T2T2Exploit.t.sol`
- Token helper: `research/campaigns/remaining-defi-categories/waves/wave_14/work/t2t2/fuzz/src/AttackToken.sol`
- Log: `research/campaigns/remaining-defi-categories/waves/wave_14/work/t2t2/evidence_fuzz.log`
- Command:

```bash
cd research/campaigns/remaining-defi-categories/waves/wave_14/work/t2t2/fuzz
set -a; . [local-workspace]/.env; set +a
forge test --fork-url "$BLOCKPI_RPC_URL" --fork-block-number 26681481 --fuzz-runs 1000 -vv
```

Key tests:
- `test_exploit_0x125016_fourCycles_profit` (passes; total profit 2,751,167,526,694,569 wei)
- `test_exploit_0x0aae_bindRoom_sellToken_MIKE_drain` (passes; 455,288,480,069,933 wei)
- `test_exploit_0xa875_bindRoom_missingSignature_hijack` (passes; empty sig hijacks room)
- `test_control_fixed_0x125016_rejects_emptySignature` (passes; fixed contract rejects)
- `testFuzz_bindRoomAddr_emptySig_all54Rooms` (1000 runs pass)
- `testFuzz_oldShares_buySellCycles_profitable` (1000 runs pass)

## Risks / caveats

- `0x125016` uses `swapFee=3000` for all room tokens; PEPE/RNDR/RLB/XCN all have fee=3000 V3 liquidity at the pinned block, and `amountOutMin` is hardcoded to 0 in `swapSingle`, so a sandwiched/MEV attacker could take some slippage; sizes (~$5 per sell) are tiny relative to pools (PEPE liquidity $22.8M), so slippage is ~0.001% and does not threaten positive net. Use private tx/bundle if desired.
- `sharesCaller` requires `msg.sender == tx.origin`; the exploit is EOA-only (2 txs per cycle, 8 txs total) — works because contract is dormant and there is no public competing flow; an attacker can also stop after 1 cycle (~0.001427 ETH gross, ~$2.1 gross, still net positive after ~0.00008 ETH gas).
- Room's existing two shareholders could also sell their shares and dilute room token holdings; no on-chain activity observed since 2024; if they act first, residual profit decreases (falsifier: room tokens gone).
- The 0x125016 `perUnitValue` fee branch contains a separate unit bug (`getETHProfit` adds `amoutOut[0]`, raw input token amount, into `swapWETHTotalAmout_`), but it does not prevent the extraction; fees are 1% protocol + 1% subject in the observed >=1 branch (2% total). `getETHProfit` also calls Uniswap V2 `getAmountsOut` for full balances; all four room tokens have V2 pairs, so buy/sell paths do not revert.
- Base T2MultiverseSoulShares contracts (4.5757 ETH at 0xe173) have VerifySig-gated bindRoomAddr (message binds tx.origin+questWallet+roomId); real calldata replay from a different sender reverts with `singer error`. No unprivileged drain found there.
