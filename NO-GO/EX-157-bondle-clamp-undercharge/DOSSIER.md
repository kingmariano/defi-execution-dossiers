# Bondle — v2b clamp-branch price undercharge drains bonding-curve ETH (EXTRACTABLE)

- **Slug:** `bondle` (queue rank 1135, wave 23 agent 18)
- **Chain:** Shibarium (chain id 109), pinned block **20448080** (`0x1380350`, hash `0x4cd8c3bf771111474410becec2236c387acc5a6adee6ee294eb68b665e4e1005`, timestamp `2026-12-23T19:12:19Z`)
- **Category / track:** Launchpad / `prediction-launchpad`
- **Verdict:** **EXTRACTABLE** (HIGH confidence)
- **Affected contract:** `BondingCurveManager` v2b at **`0xc4d1a89d5BCC5A13c59fe2f3820E20B4f5d3095e`**  
  formula contract currently wired in slot 2: `0xee30d66bd10c4a7077baaceb18a4cfd552b282e0` (BancorBondingCurve slope 23,219,818,720, reserveRatio 800,000)
- **Not affected:** v1 manager `0x97b962Ab399beBF439a4a303d9754e79d6925EDa` (inline Bancor formula, no clamp branch), v2a manager `0x9272ddC213739Dad3B499C2C1245FF4a2cDe313A` (formula 0x11970 prices all-token purchases at the full curve cost, so no profitable clamp)
- **PoC:** `research/campaigns/remaining-defi-categories/waves/wave_23/work/bondle/poc/exploit_v2b.py`  
  Foundry harness: `.../work/bondle/fuzz/test/BondleExploit.t.sol`
- **Evidence/state:** `.../work/bondle/poc/aggregate_result.json`, `.../work/bondle/raw/tokens_parsed.json`, `.../work/bondle/raw/logs_v2b_c4d1.json`

## 1. Protocol / deployment discovery

DefiLlama lists Bondle as a Shibarium launchpad (`projects/bondle/index.js` was moved into `registries/sumTokens.js`; owners are three managers and asset is native BONE). All three managers were created by the same EOA `0xb827de7aec32743fdcc44ee12945b8e3412aa3a8`:

| Manager | Creation block | Deployer nonce | Code size | Role |
|---|---:|---:|---:|---|
| `0x97b962Ab399beBF439a4a303d9754e79d6925EDa` | 6,040,951 | 98 | 20,212 | v1 manager (inline BancorFormula, token mint/burn) |
| `0x9272ddC213739Dad3B499C2C1245FF4a2cDe313A` | 7,884,140 | 211 | 16,846 | v2a manager (formula `0x11970...`) |
| `0xc4d1a89d5BCC5A13c59fe2f3820E20B4f5d3095e` | 8,101,361 | 238 | 16,804 | **v2b manager** (initial formula `0x7d9c...`, later `0xee30...`) |

Formula contracts created by the same EOA: `0x11970ef6075eaa17b05c25d6d8d264fdb1068d0e` (nonce 210, 2,263 bytes, constructor constants 0x39b49f1924 / 0x1241d2972), `0x7d9c7dcf5da5c97eb34542de64681afb9785afd0` (nonce 237, slope 682,563,024 / reserve 700,000), `0xee30d66bd10c4a7077baaceb18a4cfd552b282e0` (nonce 240, slope 23,219,818,720 / reserve 800,000). The v2b manager's runtime bytecode is an exact compile of `rink3y/Pump-Contract` commit `828b57d6` (`Op-Manager.sol`, `BondingCurveToken.sol`, `gate/BancorBondingCurve.sol`) with solc 0.8.20, optimizer runs 1,000,000 (the repo `^0.8.26` pragmas lowered to `^0.8.20` to match deployed metadata); only immutable router constants and metadata differ. The manager + factory created 69 `BondingCurveToken` instances (31 v1, 12 v2a, 26 v2b) via `TokenCreated` logs. No proxies/initializers.

At the pinned block the managers' native BONE balances equal the sum of `tokenInfo.ethBalance` exactly (diff 0 wei):

- v1: 712.199849207967141053 BONE (31 tokens, 7 migrated)
- v2a: 49.129164675427871256 BONE (12 tokens, 1 migrated)
- v2b: 124.757424284285838242 BONE (26 tokens, 4 migrated)

## 2. Bug: clamp branch computes cost with wrong reserve (`computePriceForMinting`)

Deployed code (verified compile of `Pump-Contract` `828b57d6`; lines in `work/bondle/raw/snap_828b/Op-Manager.sol`):

```solidity
// _buy(), lines 147-153
if (tokensToTransfer > availableTokens) {
    tokensToTransfer = availableTokens;
    ethForTokens = bancorFormula.computePriceForMinting(currentEthBalance, totalSupply, tokensToTransfer);
    fee = calculateFee(ethForTokens, FEE_PERCENTAGE);
    actualEthContribution = ethForTokens + fee;   // no check that this <= msg.value
}
```

`BancorBondingCurve.computePriceForMinting` (`snap_828b/gate/BancorBondingCurve.sol:32-41`) does:

```solidity
if (supply == 0) return computeP(k, reserveRatio, slope);
return calculateSaleReturn(supply + k, b, reserveRatio, k);
```

`calculateSaleReturn(supply+k, b, r, k)` treats the **current** reserve `b` as if it were the reserve at the final supply `supply+k`; it returns:

```
P_bug = b * (1 - (supply / (supply + k))^(1/r))
```

The correct cost to move a Bancor curve from `(supply, b)` to `(supply+k, b')` is:

```
P_true = b * ((supply + k) / supply)^(1/r) - b
```

(the later upstream commit `a2c4ee62` replaces precisely this line with the correct `b*((supply+k)/supply)^(1/r)-b` plus a rounding margin, confirming the issue). When `k = availableTokens = 800M - supply` is large relative to `supply`, `P_bug` approaches only `b` while `P_true` is much larger. For BMFv2 (`supply=39.62M`, `b=58.41 BONE`, `available=760.38M`): `P_true ≈ 2,430 BONE`, `P_bug = 57.045 BONE`.

The attack path is entirely unprivileged:

1. Attacker calls `buy(token)` sending `maxV = (2500 - b)/0.99` BONE (or any value large enough to make `computeMintingAmountFromPrice` return `> availableTokens`).
2. `tokensToTransfer` clamps to `availableTokens`; manager sets `ethForTokens = P_bug`, sends 1% fee (`0.01*P_bug`), transfers **all** remaining trading tokens to attacker, and refunds `msg.value - (P_bug+fee)`.
3. Because `tokenInfo.tokenbalance` becomes 0, `shouldAddLiquidity` is true and `_addLiquidity` runs inside the same transaction: it sends 5% of `(b + P_bug)` to `feeRecipient`, then calls `router.addLiquidityETH` with the remaining 95% and `200,000,000` LP tokens. LP tokens go to `0xdead`.
4. Attacker now holds `availableTokens` (e.g., 760.38M of 1B total) and sells them into the newly created pair; output is `E * A * 0.997 / (200M + A*0.997)` where `E = 0.95*(b+P_bug)`. Net profit is roughly half of the pre-existing pool `b`.

## 3. Economics (pinned block 20448080, gas price 1.5 gwei)

The 11 profitable v2b tokens executed on a local fork (`poc/aggregate_result.json`):

| Token | Pool b (BONE) | Bug price P (BONE) | ETH cost P+fee | Tokens bought (M) | Pair ETH after migration | Net profit incl. gas (BONE) |
|---|---:|---:|---:|---:|---:|---:|
| BMFv2 | 58.4100 | 57.0453 | 57.6158 | 760.3788 | 109.6825 | **29.1760** |
| DEN | 21.0667 | 18.9913 | 19.1812 | 674.7157 | 38.0551 | **10.1520** |
| DOER | 12.0620 | 11.9051 | 12.0241 | 775.1996 | 22.7687 | **6.0618** |
| Gu | 9.5300 | 9.4199 | 9.5141 | 777.4581 | 18.0024 | **4.7935** |
| PePe | 5.2359 | 5.2250 | 5.2772 | 794.2465 | 9.9379 | **2.6536** |
| $LTT | 3.7868 | 3.6557 | 3.6923 | 745.7335 | 7.0704 | **1.8760** |
| DUDS | 3.5420 | 3.5069 | 3.5420 | 780.0701 | 6.6965 | **1.7813** |
| WOOF | 3.2146 | 3.2105 | 3.2426 | 796.1056 | 6.1038 | **1.6293** |
| DRONE | 2.9700 | 2.9665 | 2.9961 | 796.3445 | 5.6396 | **1.5053** |
| FLXI | 2.5568 | 2.5542 | 2.5797 | 796.7574 | 4.8554 | **1.2956** |
| Krypto ($uperK9 | 2.3803 | 2.2949 | 2.3179 | 744.1829 | 4.4415 | **1.1770** |

- **11-token total net:** **62.101467 BONE** after 0.043157 BONE gas; gross **62.144625 BONE**.
- At DefiLlama BONE price `$0.03332613829140465` at snapshot: **≈ $2.07** net (≈ $2.07 gross), from a v2b manager holding 124.7574 BONE (~$4.16) and a protocol TVL of 886.086 BONE (DefiLlama $32.99).
- Dust tokens (Shipup `b=5.1e-5`, X-π `b=0.00235`) produce negative net after gas and are excluded. Fresh tokens with `supply=0,b=0` price `computeP(800M)=2500 BONE` and are not profitable (`-626 BONE` if dumped), so only 11 existing active pools are targeted.
- Capital/timing gate: attacker needs ~2,525 BONE upfront in one transaction (maxV), but 2,408+ BONE is refunded in the same call; net capital at risk is only P+fee (~3.5-57.6 BONE). No oracle/timing/admin dependency; all calls are permissionless; gas at Shibarium 1.5 gwei is negligible vs profit. No flash loan is required if attacker owns ~2,525 BONE; flash liquidity would reduce capital lockup only.
- The user-facing `buy(address)` on v2b has **no slippage parameter** (fixed only in later undeployed commit `a2c4ee62`), so there is no guard preventing the clamp branch or the forced migration.

## 4. Before/after state (BMFv2 example)

Before (pinned block):
- `tokens[0x013e...cd7c] = (token, tokenbalance=760,378,787.030589350777335508e18, ethBalance=58.41e18, isListed=false)`
- manager BONE balance includes 58.41 BONE in this pool; no pair for BMFv2/WETH.

After `buy{value: maxV}` (maxV=2466.252525252525252525 BONE):
- fee recipient gets `0.570453... BONE`; excess ~2408.6 BONE refunded to attacker;
- manager net cost from attacker = `57.61576176066887 BONE`; `_addLiquidity` sends `5.77275... BONE` LP fee to feeRecipient and adds `109.682543 BONE` + `200,000,000 BMFv2` to pair `0xd7ed...`; LP minted to `0xdead`;
- attacker receives `760,378,787.0305893 BMFv2`; swapping all into the pair returns `86.78664 BONE`; attacker net **+29.17604 BONE** (gas 0.00393 BONE).

## 5. Reproduction

```bash
cd $WS/research/campaigns/remaining-defi-categories/waves/wave_23/work/bondle

# 1) local Shibarium fork at the pinned block
anvil --fork-url https://rpc.shibarium.shib.io --fork-block-number 20448080 \
      --chain-id 109 --hardfork shanghai --port 18991 --accounts 0

# 2) full 13-token Python fork PoC (11 positive, 2 dust excluded from totals)
python3 poc/exploit_v2b.py
cat poc/aggregate_result.json

# 3) Foundry deterministic + fuzz proof (1000 runs over the 11 profitable tokens)
forge test --root fuzz --fork-url http://127.0.0.1:18991 --match-test test_exploit -vv
forge test --root fuzz --fork-url http://127.0.0.1:18991 \
      --match-test testFuzz_exploit_anyProfitableToken --fuzz-runs 1000 -vv
```

Observed: all buy/approve/swap transactions status=1; Foundry `test_exploit_bmfv2` and `test_exploit_den` pass (profit >29 BONE and >10 BONE); `testFuzz_exploit_anyProfitableToken` PASS 1,000 runs.

## 6. Classes / skills

- **PRD-05 bonding-curve math/reserves**: FAILED — inverse price function `computePriceForMinting` substitutes current reserve at final supply; `buy()` undercharges when clamping to `availableTokens`.
- **PRD-06 launchpad sale/cap accounting / graduation**: FAILED — forced migration triggered inside same attacker buy; attacker captures pool reserve.
- **U-02 / U-05 / U-07 / U-08**: FAILED — `ethBalance`/`tokenbalance` conservation breaks on clamp branch; rounding-free undercharge is ~98% for early pools.
- **U-03 / U-04 / U-09**: FAILED — public `buy(address)` (no slippage) is the unprivileged entry; CEI state updates are correct but price computation is wrong; migration is an external call inside buy with attacker as beneficiary.
- **U-06/U-10/U-11/U-12**: PASS/not applicable — no oracle price, no cross-chain path, no liquidation, no proxy/initializer; owner-only admin functions exist on v2b (owner EOA) but are not needed for this exploit; v1/v2a verified separately.
- **nemesis-auditor**: feed-forward found the State gap (clamp price vs reserve) and Feynman questioned why the branch charges `calculateSaleReturn(supply+k, b, k)` with current `b`; compared with later upstream commit that fixes exactly that line.
- **state-inconsistency-auditor**: mapped coupled pairs `tokenInfo.tokenbalance ↔ tokenInfo.ethBalance ↔ totalSupply ↔ live DEX reserves`; found clamp branch mutates both balances at wrong price and migration discards reserve accounting.
- **feynman-auditor**: asked why `actualEthContribution = ethForTokens + fee` is not bounded by `msg.value` in the clamp branch and why `computePriceForMinting` passes `b` at `supply+k`; verified with fork PoC and fuzzing.
- **falsifier / fix**: Remove/fix `computePriceForMinting` clamp pricing to `b*((supply+k)/supply)^(1/r)-b` + margin, add slippage `minTokensOut` and require `actualEthContribution <= msg.value` (upstream `a2c4ee62` / `3149...`); also lock transfers until migration. Observation that would overturn this finding: a pinned-block call to `buy` on any active v2b token that returns `tokensToTransfer == availableTokens` while charging `>= P_true` (or make the swap output ≤ patch cost), or a migration path that does not add attacker-bought tokens to a DEX pair.

## 7. Risks / limits

- Profit is small in USD (≈$2.07) because Bondle's current TVL is only ~$30, but the bug is deterministic, permissionless and positive after gas; it drains ~50% of the v2b manager's ETH and 100% of the active pools' backing.
- The v2b manager owner (`0xb827...`) still holds `setFeeRecipient`, `setBancorFormula`, `setLpFeePercentage`, `addLP`; currently slot 2 is `0xee30...` and feeRecipient is `0x4c907c...`, neither blocks the exploit.
- Shibarium explorer (shibariumscan.io) was down with Cloudflare 1033 during discovery; all protocol-linked contracts were still enumerated on-chain, but full EOA historical creation list could not be indexed (no Etherscan V2/Covalent for chain 109).
