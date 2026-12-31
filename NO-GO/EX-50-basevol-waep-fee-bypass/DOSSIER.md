# BaseVol — Performance-fee bypass via arbitrary ERC-7540 redeem controller / fresh-address WAEP reset

**Verdict:** EXTRACTABLE (fee leakage / protocol fee avoidance)
**Confidence:** HIGH
**Campaign:** remaining-defi-categories, Wave 11, agent 12
**Chain:** Base (chain id 8453)
**Primary contract:** Under101 Genesis Vault diamond `0x82b394c5d4eaC1b9755Eb33bF70AD6D08B2d59f4` (example; all four vaults use the same facets)

> No EX number assigned here; the parent assigns this campaign's EX IDs from EX-01.

## Protocol / addresses

BaseVol is an on-chain options DEX plus ERC-7540 “Genesis Vault” products on Base. The vaults are EIP-2535 diamonds using shared deployed facets:

- VaultCoreFacet: `0x03C7a3b1c69f86C4BafF0e1B58D71B278C106619`, `0x34d0639958d6ba009f6C870A2BC7c94217045E45`, `0x38bBe286043F162500A46a7A3AFB1578787C26Bd`, `0x083F588353a36a6CFEa2286049A89Cc87EBC0467`
- SettlementFacet: `0xc000254978b8043d726aEb8ef70E38a2cAFE0903`, `0x31B2BF6215Cd0bf4764B64dc6ECf87c3392861d8`, `0xb91a495A02065ddC7b8D1BE1E665ca3238Dc3737`, `0x0A6C817176fAAB588C4CA4afB022F4f54423bD23`
- Vaults: Genesis `0xf1BE2622fd0f34d520Ab31019A4ad054a2c4B1e0`, HighVol `0x052E7d7FBb4Cf3BE81a4fFC182BcC0FD802417Ae`, 99Over `0xe34E510B1ef2e97911a646F120bD0dA2CA4ac0ff`, Under101 `0x82b394c5d4eaC1b9755Eb33bF70AD6D08B2d59f4`
- Asset: USDC `0x833589fCD6eDb6E08f4c7C32D4f71b54bdA02913`
- Fee recipient: `0x842Bc448bE0B6846D9bFC90b91Be22630eD545F0`
- Owner Safe (2/3): `0xfc48F475E7296c9e645311B85F8F2bcb64BD8fbd`
- Admin Safe (2/3): `0x26B85826014fF3483CBC550B3DDAF5954cc15d70`
- Keeper: `0x38B3Ed1018AEf0590D0fBf54a2fe3C2c78F99e5a`

The same deployed facet bytecode is used across the vault diamonds.

## Bug

Performance fees are tracked in `userPerformanceData[address]` (WAEP = weighted-average entry price). The vault relies on the *controller address* passed to ERC-7540 calls:

1. `requestRedeem(uint256 shares, address controller, address owner)` allows a share owner to name an arbitrary `controller` (`VaultCoreFacet`, deployed bytecode/source). It burns shares from `owner` and records the redeem request under `userEpochRedeemShares[controller][epoch]`.
2. During keeper settlement, `SettlementFacet._autoProcessUserRedeem(user = controller, epoch)` computes the performance fee using `userPerformanceData[controller]`. If that address has never deposited, `waep == 0`, so `_calculateAndChargePerformanceFee` returns `0` without writing a WAEP and with no performance fee. The full gross redemption (minus the fixed exit cost) is sent to the fresh controller.
3. The same root cause exists on the share-transfer path: WAEP is per-address and is not carried with ERC-20 share transfers. Transferring shares to a fresh address and redeeming there also yields WAEP 0 and zero performance fee.

The manual `VaultCoreFacet._calculateAndChargePerformanceFee` has an additional edge bug: after `requestRedeem` burns the user's shares it assigns `userData.totalShares = s.balances[user] - withdrawShares`; for a user retiring their full position with `waep > 0` and `currentSharePrice > waep`, manual `redeem` underflows and reverts. That is a DoS/secondary consistency defect, not needed for the fee bypass (the bypass path uses the fresh controller and returns before this line).

## Path

1. Holder/attacker owns vault shares with a low WAEP (or simply deposits at a lower share price and waits for NAV growth).
2. Call `requestRedeem(shares, FRESH_CONTROLLER, owner)` where `FRESH_CONTROLLER` is an unprivileged new address with no prior deposit history. No operator/admin role is required; the caller only needs to be `owner` or an approved operator.
3. Keeper calls `onRoundSettled(epoch)`. Settlement computes `waep[FRESH_CONTROLLER] == 0` and therefore charges only the fixed exit cost, not the 20% performance fee.
4. The fresh controller receives the full gross assets minus the exit cost and forwards/uses them freely.

## Pinned-block proof

Pinned Base block **47,000,000**:
- Vault: Under101 `0x82b394c5d4eaC1b9755Eb33bF70AD6D08B2d59f4`
- `totalSupply = 17,207,602,765` shares; `totalAssets = 21,436,963,258` USDC units; `convertToAssets(1e6) = 1,245,784` (1.245784 USDC/share)
- `performanceFee = 0.2e18`, `exitCost = 1,000,000` (1 USDC), current epoch 340
- User `0x2Dd22Fe17994341a2021442B293CF3bEc2b7C12a`: 1,000 shares (`1,000,000,000` units), WAEP `1,000,000` (1.0 USDC)

Before the call, fee recipient USDC balance is measured, then the fork is snapshotted and the two paths are run against the real deployed bytecode and real keeper `onRoundSettled`:

| Path | Controller | Gross assets | Exit cost | Performance fee | Net to controller/holder | Fee recipient delta |
|---|---|---:|---:|---:|---:|---:|
| Normal | `0x2Dd22...` (holder, WAEP=1.0) | 1,245.784 USDC | 1.000000 USDC | 49.156800 USDC | 1,195.627200 USDC | 50.156800 USDC |
| Bypass | fresh `0xF2e5c0De...0001` (WAEP=0) | 1,245.784 USDC | 1.000000 USDC | **0.000000 USDC** | **1,244.784000 USDC** | **1.000000 USDC** |

Avoided performance fee on this single 1,000-share position: **49.1568 USDC**.

Portfolio materiality at the same pinned block (all 20 share holders enumerated from the vault's full `Transfer` log history; 16 had positive unrealized profit at the pinned share price):
- Aggregate unrealized profit: **5,599.0671 USDC**
- Aggregate 20% performance fees at risk: **1,119.8134 USDC**
- Largest holder `0xfc48F475E7296c9e645311B85F8F2bcb64BD8fbd`: 12,645,178,694 share units, WAEP 0.830356, fee at risk **1,050.6323 USDC**

## Economics

- Attacker/holder capital is not stolen from other users; the gain is avoidance of the protocol performance fee that the same redemption would pay under the correct controller. The attacker's net redemption is higher by exactly the skipped fee (49.16 USDC in the PoC).
- No flash loan, price manipulation, or privileged role is required. The only budget is the gas cost of `requestRedeem` plus the keeper settlement (normally keeper-paid), and the position's normal exit cost (1 USDC), so the attack is positive-net whenever the position has positive performance-fee-bearing profit.
- The issue is permissionless and repeatable across every epoch by using a never-deposited controller each time; it also affects all four vaults using the same facets.

## PoC / reproduction

- Harness: `research/campaigns/remaining-defi-categories/waves/wave_11/work/basevol/fuzz/test/Pin.t.sol`
- Evidence log: `research/campaigns/remaining-defi-categories/waves/wave_11/work/basevol/fuzz/evidence/fork_poc_pin47000000.log`
- State snapshot: `research/campaigns/remaining-defi-categories/waves/wave_11/work/basevol/fuzz/evidence/state_pin47000000.json`
- Reproduction (Foundry 1.10.1, via_ir):
  `cd research/campaigns/remaining-defi-categories/waves/wave_11/work/basevol/fuzz && forge test --match-path test/Pin.t.sol -vv`
  The test forks Base at block 47,000,000, runs the control path, reverts state, runs the fresh-controller path, and asserts exact fee/accounting deltas.

## Risks / caveats

- This is fee-revenue leakage / value retention, not theft of another user's principal. If the campaign only counts theft of third-party principal as extraction, this would be downgraded; under the campaign's stated rule that positive-net fee leakage is EXTRACTABLE, it qualifies.
- The proof uses a real existing holder by impersonation to exercise the live deployed vault at a pinned block; any unprivileged address can be the fresh controller. An attacker without shares can also become a holder via the vault's normal requestDeposit flow and later use the same fresh-controller redemption.
- At a later block (73,400,000) the live strategy settlement currently reverts because ClearingHouse's USDC balance was far below the manager's internal `userBalances`; that is a separate operational/liquidity observation and does not change the vault code path proven at block 47,000,000.
