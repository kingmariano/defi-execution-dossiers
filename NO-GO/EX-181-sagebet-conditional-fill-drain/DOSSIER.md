# SageBet — Market._fillOrdersShares conditional-share fill computes 1e12/finalShares payout and drains the Market's collateral

- **Protocol:** SageBet (DefiLlama `Prediction Market`, track `prediction-launchpad`, queue rank 1266, wave 26 agent 8)
- **Chain:** Arbitrum One (chain id 42161), single chain; live at pinned block
- **Pinned block:** `536135000` (`2026-12-24 00:50:02 UTC`)
- **Verdict:** **EXTRACTABLE — HIGH**
- **No EX number assigned** (parent assigns campaign EX IDs from EX-01)
- **PoC:** `research/campaigns/remaining-defi-categories/waves/wave_26/work/sagebet/fuzz/test/SageBetExploit.t.sol`
- **Evidence log:** `research/campaigns/remaining-defi-categories/waves/wave_26/work/sagebet/evidence/poc_exploit.log`
- **Inventory:** `research/campaigns/remaining-defi-categories/waves/wave_26/work/sagebet/evidence/inventory.json`

## Addresses (Arbitrum, block 536135000)

The deployer EOA `0x57218fb8730e633d170e7c0c657b5ac91fbf62e2` (nonce 32, 20 created contracts) deployed **8 MarketFactory generations** (not just the 2 in the docs/DefiLlama), all owned by the same Gnosis Safe `0x35475f6661a911c1448048344B3597bA6B13f28A` (threshold 1, owners `0x71042782Ae5dAA0870a93743e41620b4c5Eff790`, `0xF3d4CECc37e0CF952CF68d0c2DB21b92D5309e8F`), with 8 MarketCreators, 53 markets and the shared ConditionalTokens registry:

| Generation | MarketFactory | MarketCreator | Active/Inactive markets | Collateral |
|---|---|---|---|---:|
| G0 | `0x1ab5665567d7aee9d96e0315f0eb1211c6d180a8` | `0x3Aa6328D1A45aCF340924628fD8da4C83cd4F0B6` | 1 / 1 | TT (test) |
| G1 | `0x893A890ac35F337f38dF271b18B05bb2722d14F0` | `0xA485a4E20599d6AA216fC8fEDAe8A175203a67C8` | 3 / 6 | USDC.e |
| G2 | `0xa9c9d9479f15f618a399efa6777ca5ce17fbc52d` | `0x9C1F0bf03fE8803748b8a868A22E6Aecf2Eb03c5` | 2 / 0 | TT (test) |
| G3 | `0x050c9b89c8ea981a628f827a7bbf6e1ca325fec7` | `0x55A87920b71F59638578E1c369DEE5092256b790` | 1 / 0 | TT (test) |
| G4 | `0xf42f98c0f7e06dc9c213ba344710bbb8b8e1b207` | `0xD0D24B68c86db7E384f112F26ccFc3646aaA1ed7` | 8 / 0 | TT (test) |
| G5 | `0xa7321b6f97efe1433a26ee478b8d1ae2029984b8` | `0x9d51B7C8EF2fc5D592c8FC26f1E3dD47dfEb5323` | 1 / 1 | TT (test) |
| G6 | `0x768c7c35cd84702a60b4d9e42656789ced4888a3` | `0xaa136c80f23a9f985e3431012985e6edea5777a5` | 1 / 1 | TT (test) |
| G7 (current) | `0xd350c2B3D8EB1de65Cfa68928EA135EdA88326B6` | `0x7aBeA86d0E3d5BDD99067f3593ffDD6ffe9A14CB` | 10 / 17 | USDC.e |

Shared contracts: ConditionalTokens `0x4D47db23E76c529C0651646633eef69FCe202Ef1` (verified Gnosis CTF), bridged USDC.e `0xFF970A61A04b1cA14834A43f5dE4533eBDDB5CC8` (6 dec), test token TT `0xFC0b304fDB009baB692CC33A5EeB810c8a99cE4f` (`TestToken`, 6 dec, totalSupply 1e15; no market price/liquidity — not value-bearing), oracle Safe `0x35475f...13f28A`. All 53 market addresses/states and deployer creations are in `addresses/sagebet.json` and `evidence/inventory.json`.

Exploited active USDC.e markets (all `isMarketActive()=true`, `fee()=15000` =1.5%, `minAmount()=10000` raw, conditionIds in inventory):

- **M0** `0x7a67A8d70F3316F608519F5AAC3fAfd52e41BE7A` — balance 1,749,647 raw USDC.e ($1.749647); best bid1 conditional 899999/100000 blocked; after removing it, self-backed conditional drain extracts 1,705,604 raw.
- **M1** `0x5fddE22b3a6a5B15059f47844f04424D7d981915` — balance 58,372 raw; best bid1 normal 800000.
- **M2** `0x77da7f75A998c0Bba3dDe2507393cBAE9B56f20d` — balance 56,641 raw; best bid1 normal 100000.
- **M3** `0x6Cf33B87D9818a6135751646c553a8D5F59b13eF` — balance 56,223 raw; best bid1 normal 100000.

Other factories: G0/G2–G6 active markets hold only TT (TestToken) or dust (G1 active resolved markets hold 0/1 raw USDC.e); inactive market `0xe8FB5b50E3eFC3fc61d467BBA420d3f82f96e1A1` holds 14,793,106 raw USDC.e but `isMarketActive()=false`, and all order/trading paths require `isMarketActive`; only the owner Safe can toggle it. It is therefore not unprivileged-extractable.

## Bug / root cause

Verified `contracts/Market.sol` (`src_sage_factory_cur`, Sourcify exact match), `_fillOrdersShares()` lines 319–356:

```solidity
if (outcomeBids[outcome][bestBidOrderId].isConditionalTokenShares) {
    IConditionalTokens(conditionalToken).mergePositions(... finalAmountShares);
    _transferTokensWithFee(
        outcomeBids[outcome][bestBidOrderId].creator,
        outcomeBids[outcome][bestBidOrderId].price * 1e6 / finalAmountShares
    );
    _transferTokensWithFee(
        msg.sender,
        (1e6 - outcomeBids[outcome][bestBidOrderId].price) * 1e6 / finalAmountShares
    );
}
```

The two payouts use `price * 1e6 / finalAmountShares` and `(1e6-price) * 1e6 / finalAmountShares`. The correct unit conversion is `finalAmountShares * price / 1e6` and `finalAmountShares * (1e6-price) / 1e6`. Summed, the code pays:

```
outflow_raw = floor(price * 1e6 / F) + floor((1e6 - price) * 1e6 / F) ≈ 1e12 / F
merged collateral added to Market = F raw
```

For any `F < 1e6` raw (i.e. less than 1 USDC of outcome shares), `1e12/F > F`; when the Market also has pre-existing collateral `B`, choosing `F` such that `1e12/F <= B + F` lets the attacker profit `0.985 * 1e12 / F − F` (fee is 1.5% of each `_amount`; feeRecipient receives the fee, both recipients can be the same attacker EOA). For `B=1,749,647 raw` and `F=454,000 raw`, outflow is 2,202,642 raw while merge adds 454,000 raw → **~1.715M raw ($1.715) drains from the Market's pre-existing USDC.e**. For each small market (`B≈56–58k`), `F=973,000 raw` drains ~39.3k raw (~$0.039).

How the attacker creates the conditional order and fills it:

- `limitOrderSell(outcome=X, price=s, amountShares=F)` transfers `F` outcome-X tokens to the Market; if no existing bid on X at price≥s, it posts a conditional bid on `1-X` at price `p=1e6-s` backed by those outcome-X shares.
- A second `limitOrderSell(outcome=1-X, price=p, amountShares=F)` transfers `F` outcome-(1-X) shares, then `_fillOrdersShares(1-X, p, F)` hits the attacker's conditional bid. `mergePositions` burns the two `F` share balances into `F` raw collateral inside the Market; the buggy branch then pays `1e12/F` raw from the Market's collateral. The attacker obtains both outcome token legs from one `splitPosition(..., F)` (cost F raw), so net cost is `F` raw plus gas.
- On M0, the existing best bid on outcome1 is a conditional bid at `price=899999, shares=100000` (creator `0x25D3...`); filling it directly would require `1e12/100000 = 10,000,000` raw > Market balance. The attacker first removes it with `marketBuy(outcome=0, amount=10001, maxPrice=1_000_000)`: the `_fillOrdersCollateralToken` branch uses the **correct** formula (`final*(1e6-price)/1e6`), net costing 10,000 raw (10,001 transferred, 1 returned) to the bid creator (+fee) and yielding 100,000 raw outcome0 tokens to the attacker; `bestBid[1]` advances to a normal bid at 800000. Then `limitOrderSell(outcome=0, price=100001, amountShares=454000)` posts a conditional bid on outcome1 at 899999 (best >800000), and `limitOrderSell(outcome=1, price=899999, amountShares=454000)` fills it through the buggy branch.

## Path (deployed code, Arbitrum fork at block 536135000)

1. `SageBetExploit` starts at pinned block with `ATTACKER` funded with 10 USDC.e (`deal`), approves USDC.e to CTF and each market, and `setApprovalForAll` for CTF.
2. For each `M1/M2/M3`: `CTF.splitPosition(USDC.e,0,conditionId,[1,2],F_SMALL=973000)`; `M.limitOrderSell(1, createPrice, F)` with `createPrice=800001` (M1; p=199999) or `100001` (M2/M3; p=899999); then `M.limitOrderSell(0, p, F)` → buggy conditional fill pays attacker both legs, leaving Market's pre-existing USDC.e reduced by 54,748 / 54,748 / 54,748 raw.
3. For M0: `M0.marketBuy(0, 10001, 1_000_000)` removes blocking conditional bid; `splitPosition(...,454000)`; `M0.limitOrderSell(0, 100001, 454000)` posts cond bid on outcome1 at 899999; `M0.limitOrderSell(1, 899999, 454000)` fills and pays 2,202,642 raw before fees (creator 1,982,376 + caller 220,266; fees 33,038; attacker receives 2,169,604 and gains 1,715,604 on the fill), leaving Market balance 1,005 raw.
4. Final attacker USDC.e delta vs initial: **+1,823,602 raw = +$1.823602**. Market balances after: M0 1,005 raw (from 1,749,647), M1 3,624 (from 58,372), M2 1,893 (from 56,641), M3 1,475 (from 56,223).

## Before / after state (pinned block 536135000, PoC log)

| Market | USDC.e before (raw) | USDC.e after (raw) | Attacker USDC.e delta (raw) |
|---|---:|---:|---:|
| M0 `0x7a67...` | 1,749,647 | 1,005 | 1,705,604 (after 10,000 net marketBuy; still holds 100,000 raw outcome0) |
| M1 `0x5fdd...` | 58,372 | 3,624 | 39,332 |
| M2 `0x77da...` | 56,641 | 1,893 | 39,333 |
| M3 `0x6Cf...` | 56,223 | 1,475 | 39,333 |
| **Total** | **1,920,883** | **7,997** | **1,823,602** ($1.823602) |

`forge test --match-test test_sagebet_conditional_fill_drain -vv` at block 536135000: **PASS** (gas 3,492,254 including test setup/approvals; log `evidence/poc_exploit.log`).

## Economics (pinned-block data, 2026-12-24)

- **Profit:** 1,823,602 raw USDC.e = **$1.823602** (USDC.e 6 decimals); feeRecipient additionally receives 1.5% per `_transferTokensWithFee` from the same Market balances; M0 attacker still holds 100,000 raw outcome0 ERC-1155 units (not counted, lower bound).
- **Gas:** Arbitrum `eth_gasPrice = 20,000,000 wei` (0.02 gwei), test upper-bound gas 3,492,254 → `0.000069845 ETH` × ETH $1,526.17 = **$0.1066**. Net = **+$1.7170**. Gate: gas price must stay below ~0.34 gwei at 3.5M gas (17× current); no oracle/pending trigger.
- **Capital:** max working capital ~2 USDC.e (M0 needs 454,000 raw split + 10,000 net marketBuy ≈0.464 USDC; small markets need 973,000 raw each, recoverable); no flash loan/bridge/lockup needed. Executable immediately at pinned block, no privileged role (all calls from an EOA).
- **Legacy check:** 53 markets across 8 factories; 5 older factories use TestToken TT (TestToken address 0xFC0b..., 6 dec, no price/liquidity; markets hold ~291 TT total, economically zero). G1 active resolved markets hold 1/0 raw USDC; inactive M `0xe8FB...` holds 14.79 USDC but `isMarketActive=false` blocks all unprivileged order/trade paths (requires owner Safe) — not counted.

## Fix

Use the final-share-based scaling in the conditional branch:

```solidity
_transferTokensWithFee(creator, finalAmountShares * price / 1e6);
_transferTokensWithFee(msg.sender, finalAmountShares * (1e6 - price) / 1e6);
```

(V7/other audited code paths already use correct units; the fixed branch yields `outflow <= merged collateral` minus 1.5% fees for all F, eliminating the drain.)

## Falsifier / invalidation

At any Arbitrum block ≥ 536135000: if a call sequence from an unprivileged EOA cannot increase its USDC.e balance after the `limitOrderSell` conditional fill (e.g. deployed `Market.sol` bytecode at M0–M3 differs from the Sourcify-verified source, `_fillOrdersShares` uses `finalAmountShares*price/1e6`, M1/M2/M3 best bid/flags changed, or USDC.e balance of the investigated Market drops by less than the computed payout after merge), or Arbitrum gas price × gas cost exceeds $1.8236, the finding is invalid. On the pinned state, the fork PoC refutes all of those: verified code hashes match the source, `isMarketActive=true` for M0–M3, balances drop and attacker delta is +1,823,602 raw.
