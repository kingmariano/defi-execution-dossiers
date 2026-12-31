# UXLINK — `UXGroupShares.sellShares(subject, 0)` pays the seller with zero shares and drains subject capital

**Protocol:** UXLINK (UXLINK / UXUY; `uxlink`, queue rank 2249, SoFi / payments-fintech)
**Track:** `payments-fintech` (PAY-10 bonding curve / exit accounting + U-04 exits/claims)
**Verdict:** **EXTRACTABLE — HIGH**
**Wave / agent:** 46 / 1
**No EX number assigned** (parent assigns campaign EX IDs)
**Primary pinned state:** Arbitrum One block **537464729** (`0xae2f579e61deb5fe472423d414908b438b52052a811fecfa0bb723f777e74102`)
**Proof:** Foundry fork test passed (`work/uxlink/fuzz/test/UXGroupSharesZeroSell.t.sol`); no transaction broadcast.

## Affected deployment and state

| Role | Address | Evidence at pinned block |
|---|---|---|
| `UXGroupShares` (vulnerable bonding-curve / share-trading contract) | `0x171Aeb58336aB8d51F0DA7d3fb97E1D886B85B4a` | Live code 19,247 B, Arbitrum, verified source (`contracts/UXGroupShares.sol`), deployed by `0x167fd617774bafba7bc66145ee7fd6b652ada2dd` (deployer2) at block 160,208,974. `protocolFeeDestination()` = `0xec6c494FA5B2a9ae1e0a0Da48A474becbeEb12C5`; `protocolFeePercent()` = 5; `subjectFeePercent()` = 15; `settlementTokenAddress()` = `0xE2035f04040A135c4dA2f96AcA742143c57c79F9` (UXUY). |
| Settlement token | `0xE2035f04040A135c4dA2f96AcA742143c57c79F9` (UXUY, 18 decimals) | Live code 18,042 B, Arbitrum; `UXGroupShares` holds **1,963,750 UXUY** (`1963750e18`) + 3.5 USDT at the pinned block. |
| Protocol fee destination | `0xec6c494FA5B2a9ae1e0a0Da48A474becbeEb12C5` | Currently an attacker-owned Safe (2025-09-22 UXLINK incident; sole owner `0x2EF43c1D0c88C071d242B6c2D0430e1751607B87`). This is not required for exploitation: the unprivileged caller receives 80% directly to its own address. |
| Example active subject / vault | `0xe94d1a17cd4bf636aa3f22e03b40423bc586af84` | `sharesSupply` = 8,580; `sharesCapitals` = **120,001 UXUY**; holders = 1; `getSellPrice(subject, 0)` = 100 UXUY; `getSellPriceAfterFee(subject, 0)` = 80 UXUY. |
| Second/third active subjects | `0xecbabd41c5b5ec1174aa971bb9e9df9036c2f40c`, `0xd3cad4445038901ff13a42214a68ebff7af953ac` | `sharesCapitals` = 97,301 UXUY and 68,801 UXUY respectively at pinned block. |

Full address/lineage inventory: `research/campaigns/remaining-defi-categories/addresses/uxlink.json`; evidence files under `research/campaigns/remaining-defi-categories/waves/wave_46/work/uxlink/evidence/`.

## Bug

`UXGroupShares.sellShares(address sharesSubject, uint256 amount)` has no `amount > 0` check. The caller-supplied `amount` is also not validated against the caller's share balance beyond the trivially true `sharesBalance[subject][msg.sender] >= amount` (when `amount == 0`, anyone — including an address holding **zero** shares — satisfies it).

```solidity
// contracts/UXGroupShares.sol (deployed source at 0x171aeb...)
function sellShares(address sharesSubject, uint256 amount) public payable {
    uint256 supply = sharesSupply[sharesSubject];
    require(supply > amount, "Cannot sell the last share");              // 8580 > 0: passes
    uint256 price = getSellPrice(sharesSubject, amount);
    require(price > 0, "Cannot sell share, no funds");                   // 100e18 > 0: passes
    require(sharesCapitals[sharesSubject] - price >= 0, "Cannot sell share, no funds");

    uint256 protocolFee = price * protocolFeePercent / 100;              // 5% of price
    uint256 subjectFee  = price * subjectFeePercent  / 100;              // 15% of price
    require(sharesBalance[sharesSubject][msg.sender] >= amount, "Insufficient shares"); // balance >= 0
    sharesBalance[sharesSubject][msg.sender] -= amount;                  // no change
    sharesSupply[sharesSubject] = supply - amount;                       // no change

    if (sharesBalance[sharesSubject][msg.sender] > 0) { ... } else { mappingManager.remove(msg.sender); } // no-op for non-holder
    sharesCapitals[sharesSubject] = sharesCapitals[sharesSubject] - price; // capital decreases by price
    ...
    SafeERC20.safeTransfer(settlementToken, msg.sender, price - protocolFee - subjectFee); // 80% to caller
    SafeERC20.safeTransfer(settlementToken, protocolFeeDestination, protocolFee);         // 5%
    SafeERC20.safeTransfer(settlementToken, sharesSubject, subjectFee);                   // 15%
}
```

The price path for `amount == 0`:

- `getSellPrice(subject, 0)` calls `getPrice(sharesSupply[subject], 0, subject)`.
- In `getPrice`, `supply != 0` so it calls `getBaseNumber(holders, supply, 0)`, which computes `Math.log2(...) * amount` = **0**.
- `getPrice` then executes `if (baseNumer < 1) baseNumer = 1;`, producing `summation = 100`, and returns `100 * 1 ether` = **100e18**.
- `getSellPrice` caps that at `sharesCapitals[subject]` (`if (sellPrice > capital) sellPrice = capital`).
- Therefore every call with `amount = 0` prices as `min(100e18, subject capital)` while burning **zero** shares.

There is no signature, no role check, no allowlist, no share ownership requirement, and no time restriction on `sellShares`. Any externally owned account can call it. The only requirement is that the target subject has `sharesSupply > 0` and `sharesCapitals > 0` — which is true for the live subjects above.

## Attack path / trigger

1. Choose an active subject with positive capital (e.g. `0xe94d1a17cd4bf636aa3f22e03b40423bc586af84`, capital 120,001 UXUY; or any of the 503 active subjects found in event logs).
2. Call `UXGroupShares.sellShares(subject, 0)` from an arbitrary address that holds **0 shares**. The call succeeds and transfers `0.80 * min(100e18, capital)` UXUY to the caller; 5% goes to `protocolFeeDestination` and 15% to the subject address. Subject capital is reduced by `min(100e18, capital)`; supply is unchanged.
3. Repeat once per call. While capital ≥ 100 UXUY, each call yields 80 UXUY to the attacker. On the final call when capital < 100 UXUY, `price = capital`, so the attacker receives 80% of the remaining dust and the subject's `sharesCapitals` becomes 0.
4. Do not call again after capital is 0 (then `getSellPrice = 0` and require fails).

No flash loan, no pre-existing shares, no capital lockup, and no off-chain component are needed. Gas cost is small: the Foundry test reports **268,361 gas** for the first zero-sell call (and ~139,900 gas/call amortized in the full 1,201-call drain loop), i.e. negligible on Arbitrum.

## Before / after state (verified)

### Single call — subject `0xe94d1a17...af84` at block 537464729

| State | Before | After `sellShares(subject, 0)` | Delta |
|---|---:|---:|---:|
| `sharesSupply(subject)` | 8,580 | 8,580 | 0 |
| `sharesBalance(subject, attacker)` | 0 | 0 | 0 |
| `sharesCapitals(subject)` | 120,001e18 | 120,001e18 − 100e18 | −100 UXUY |
| `UXGroupShares` total UXUY balance | 1,963,750e18 | 1,963,750e18 | 0 (redistributed) |
| Attacker UXUY balance | 0 | **+80e18** | **+80 UXUY** |
| `protocolFeeDestination` UXUY balance | 0 (relative) | **+5e18** | +5 UXUY |
| Subject contract UXUY balance | 0 (relative) | **+15e18** | +15 UXUY |

### Full drain loop — same subject

Foundry test `test_zeroAmount_sellShares_repeatsUntilSubjectCapitalZero` runs `sellShares(subject, 0)` until `sharesCapitals(subject) == 0` (1,201 calls). Observed state:

| Recipient | Received |
|---|---:|
| Attacker (0 shares, unprivileged caller) | **96,000.8 UXUY** (80%) |
| `protocolFeeDestination` (attacker-owned Safe; optional bonus) | **6,000.05 UXUY** (5%) |
| Subject address `0xe94d...` | **18,000.15 UXUY** (15%) |
| **Total capital drained** | **120,001 UXUY** |

The test asserts exact conservation (`attackerGain + feeGain + subjectGain == capBefore`), supply unchanged, attacker shares 0, and capital 0.

## Broader live exposure at the pinned block

Scanning the 741 unique subjects emitted in `Trade` logs fetched from Etherscan and querying state at block 537464729 found **503 active subjects** (positive `sharesSupply` and `sharesCapitals`) with aggregate subject capital of **753,055 UXUY** across the observed subject set. Because the fetched log set is not guaranteed to contain every subject ever traded, this is a **lower bound**:

- Attacker direct share (80% of identified capital): **602,444 UXUY**
- `protocolFeeDestination` share (5%): **37,652.75 UXUY** (this address is currently controlled by the 2025 UXLINK attacker Safe, so if the attacker also controls it, total attacker-side receipt is **640,096.75 UXUY**)
- Subject-address share (15%): **112,958.25 UXUY**
- Total contract UXUY balance at block 537464729: **1,963,750 UXUY**; the identified active subjects account for 753,055 UXUY of capital, other balance is fees/untracked capital from subjects not in the observed logs.

Evidence: `work/uxlink/evidence/ugshares_subjects.json` and `work/uxlink/evidence/scan_subjects.py`.

## Economics

- **Direct token transfer:** 602,444 UXUY lower bound to an arbitrary caller from the 503 observed active subjects; 96,000.8 UXUY from one subject alone. Cost is only Arbitrum gas (first call 268,361 gas; repeated calls ~140k gas each; no flash loan or bridging). Net token gain is strictly positive after gas.
- **USD valuation caveat:** UXUY (`0xE2035f...`) has **no DEX liquidity and no CoinGecko listing** at the review date: GeckoTerminal reports `price_usd: null`, `total_reserve_in_usd: "0.0"`, `top_pools: []`; CoinGecko search returns no UXUY coin (UXLINK itself is ~$0.000178). Therefore no honest USD market price can be assigned to the extracted UXUY, and this dossier does not claim a USD figure. The finding is a permissionless, code-proven transfer of user-owned token balances with positive token/gas economics; if UXUY is redeemable or transferable to a buyer at any positive price, the caller is profitable. Even at a hypothetical $0.0001/UXUY, 602,444 UXUY ≈ $60.24 against <$0.01 gas.
- **Compromised fee wallet:** `protocolFeeDestination` `0xec6c...` is the attacker-controlled Safe from the September 2025 incident (owner `0x2EF4...`), so the attacker would also receive the 5% fee stream. The bug does not require this control.

## Risks / caveats

- **Scope:** Loss is borne by the subject capital contributed by users trading shares in `UXGroupShares`, plus future capital added via `topUpCapital`. The subject-address 15% fee is transferred to `sharesSubject` (the group account contract), not to the attacker; the attacker still receives 80% directly.
- **Token whitelist:** UXUY has `isUsingWhitelist()` true; the PoC confirms the target `UXGroupShares` and a live subject transfer path succeed on-fork at the pinned block. Some arbitrary subject contracts might revert in the 15% subject transfer if they are blacklisted/non-receiving; the top active subjects tested (`0xe94d...`, `0xd3ca...`, `0x3c00...`, `0xc029...`) all succeed in eth_call at the pinned block.
- **Upgrade/admin:** `UXGroupShares` is non-proxy and its `onlyAdmin` functions are not needed for the exploit; it has no pause switch. A fix requires either a new deployment or a manager-owned replacement; until then any caller can drain.
- **Adjacent lead not claimed:** `UXPaymaster` (Arbitrum `0x51979536...`) has unsigned `payer`/`tokenPricePerETH`/`tokenBalance` fields in `paymasterAndData` and sets `defaultTokenPricePerEth` from caller-supplied data before signature verification. `withdrawToken()` is `onlyOwner` (owner `0x162c...`, not the compromised Safe) and no unprivileged path to attacker profit was proven; therefore it is not part of this EXTRACTABLE finding. `UXGroupShares` is the claimed path.

## Falsifier

A pinned-block call to the currently deployed `UXGroupShares` at `0x171Aeb58336aB8d51F0DA7d3fb97E1D886B85B4a` from an address holding **zero** `sharesBalance` with `sellShares(subject, 0)` (subject with positive supply/capital) that either reverts, does not reduce `sharesCapitals[subject]` by `min(100e18, capital)`, or does not increase the caller's UXUY balance by 80% of that price would overturn this finding. At block 537464729 the Foundry fork test succeeds and the observed caller delta for `0xe94d...` is exactly +80e18 UXUY with zero shares.

## Reproduction

```bash
cd [local-workspace]/research/campaigns/remaining-defi-categories/waves/wave_46/work/uxlink
forge test --root fuzz --fork-url https://arb1.arbitrum.io/rpc --fork-block-number 537464729 -vv
```

Expected output:

```text
[PASS] test_zeroAmount_sellShares_drainsCapital_withoutShares() (gas: 268361)
[PASS] test_zeroAmount_sellShares_repeatsUntilSubjectCapitalZero() (gas: 168009525)
Suite result: ok. 2 passed; 0 failed; 0 skipped; finished in 4.25s
```

Artifacts: `work/uxlink/fuzz/test/UXGroupSharesZeroSell.t.sol`, `work/uxlink/fuzz/poc-run.log`, `work/uxlink/evidence/ugshares_subjects.json`, `work/uxlink/evidence/d2src/0x171aeb...json` (verified deployed source), `work/uxlink/evidence/state_code.json` (pinned code/hash state).
