# Basenames — stale EARegistrarController bypasses expired-name premium auction

- **Protocol:** Basenames (Base ENS naming service)
- **Primary chain:** Base mainnet (chain id 8453); L1 resolver on Ethereum mainnet
- **Wave/agent:** 54 / 1 (target A)
- **Verdict:** EXTRACTABLE
- **Confidence:** LOW (code path and historical proof execution verified; live current-root proof is an off-chain eligibility gate)
- **Affected contracts:**
  - `BaseRegistrar` `0x03c4738Ee98aE44591e1A4F3CaB6641d95DD9a` (controller allowlist, `controllers`)
  - `EARegistrarController` `0xd3e6775Ed9B7dC12B205C8E608Dc3767B9e5eFdA` (stale active controller)
  - `ExponentialPremiumPriceOracle` old `0x46114792Cc08Baf79006f25Ec9eE23AC64e119ca` (`startPremium=0`, `endValue=0`; `EA.prices()`)
  - `CBIdDiscountValidator` `0x6E89d99643DB1223697C77A9F8B2Cb07E898e743` (EA discount validator, current root `0x6e991f8bf610d9b4bf3f711184fb8fd32c459b2fdbf4a4b7082ff1c9d1771685`)
  - Active comparison controller: `UpgradeableRegistrarController` proxy `0xa7d2607c6BD39Ae9521e514026CBB078405Ab322` using oracle `0x508CFE43aa84b8048cB6d39037cE0dc96d8aDc75` (`startPremium=100000000000000000000`, `endValue=47683715820312`)
- **Pinned blocks:** Base `76700000`; historical proof block `18473571`; Ethereum `26700000`.

## Bug

`BaseRegistrar.controllers(0xd3e677...EARegistrarController)` is still **true**, and the controller still has active discount `0xf5f55dca...` (`discount=0.001 ETH`, CBId validator `0x6e89...`). However `EA.prices()` is the old `ExponentialPremiumPriceOracle` `0x46114792...` with `startPremium=0` and `endValue=0`, whose `_premium()` always returns 0. All normal registration/renew traffic uses `UpgradeableRegistrarController` with the new oracle `0x508c...` that charges up to `~100 ETH` Dutch-auction premium for names just after the 90-day grace period.

`EARegistrarController.discountedRegister()` only checks the discount validator, `available(name)`, and `duration >= 28 days`. For an expired name that is available (past `expiry + 90 days`) it computes `discountedRegisterPrice = max(basePrice - 1e15, 0)` with no premium and registers the name at that price.

For 5-letter names (`price5Letter = 31,680,878 wei/sec`), one year base is `999,088,168,608,000 wei = 0.000999088 ETH`, which is less than the `0.001 ETH` discount, so `discountedRegisterPrice` is **0 wei** — a free registration of any expired 5+ letter name in the premium window, versus `100.000149153989630288 ETH` through the active controller at the same name/time (including `99.999150065821022288 ETH` premium).

Even for 3-letter names the bypass avoids the full premium (≈100 ETH at the start of the window) for an eligible address.

This is a stale deprecated controller + stale oracle left live in `BaseRegistrar.controllers` (`U-06`, `U-11`, `SVC-04`; track matrix row 6 “domain registration quote cannot be bypassed”).

## Exploit path

1. Attacker controls/uses a cb.id-eligible address with a valid Merkle proof for `CBIdDiscountValidator 0x6e89...` (EA's active discount key `0xf5f55dca...`; `validationData = abi.encode(bytes32[] proof)`).
2. Wait for / select a desirable name whose `BaseRegistrar.nameExpires(id) + 90 days < block.timestamp` (available after grace) and whose expiry is within the premium decay window (old oracle ignores premium regardless; active oracle premium is nonzero for ~21 half-lives after grace).
3. Call `EARegistrarController.discountedRegister({name, owner: attacker, duration: >=28 days, resolver: 0, data: [], reverseRecord: false}, 0xf5f55dca..., validationData)` with `msg.value = discountedRegisterPrice(name,duration,key)` (0 for 5+ letter names at 1y).
4. `BaseRegistrar.registerWithRecord` mints the Basename to attacker and sets registry owner; attacker may then renew through the active controller at normal base price without any premium.

## Before/after state (observed)

- Historical fork at block `18473571` (before root rotation; root `0xf76dbf7c...`), warp to `2,518,736,050` (`jesse` expiry `2,510,960,049 + 90 days + 1`):
  - `CBIdDiscountValidator(0x6e89).isValidDiscountRegistration(HIST_CLAIMER, EA_VALIDATION_DATA)` = **true**.
  - `ea.discountedRegisterPrice("jesse", 365 days, EA_KEY)` = **0 wei**.
  - `ea.discountedRegister(...)` succeeds with `msg.value=0`, `BaseRegistrar.ownerOf(keccak256("jesse")) == 0x115aBfDa6b101bDC813B90c2780952E89E185F54`; `EA.discountedRegistrants(HIST_CLAIMER)=true`; paid `0 wei`.
- Current fork at block `76700000`, same name/expiry/time (`warp 2,518,736,050`):
  - `urc.registerPrice("jesse", 365 days)` = **100,000,149,153,989,630,288 wei** (`99,999,915,006,582,102,288` premium + `999,088,168,608,000` base).
  - `ea.discountedRegisterPrice("jesse", 365 days, EA_KEY)` = **0 wei**.
  - `base.controllers(0xd3e677...)` = **true**; `ea.discounts(EA_KEY).active` = **true**; `ea.prices()` = old zero-premium oracle.
  - Current CBId root = `0x6e991f8b...`; historical proof from block 18473572 is now invalid for the current root (`isValidDiscountRegistration` returns false) — the current-root Merkle proof is an off-chain eligibility gate.

PoC evidence: `work/basenames/test/BasenamesAudit.t.sol::test_premium_bypass_via_stale_ea` executed in CI (`work/basenames/ci-artifacts/`); transaction used to extract the historical proof: `0x98669b7263cb427d9268a74a58cd342f58abbdbfe5e0ab00970dd38ef3004a98` (block 18473572, claimer `0x115aBfDa6b101bDC813B90c2780952E89E185F54`, key `0xf5f55dca...`, 9-node Merkle proof).

## Economics

- At the start of the premium window, active-controller quote: **~100 ETH** (`100,000,149,153,989,630,288 wei` for 1 year 5-letter, of which `99,999,915,006,582,102,288 wei` is premium).
- Exploit controller quote: **0 wei** for 5+ letter names at 1 year (base `999,088,168,608,000 wei` minus `1,000,000,000,000,000` discount), or base-discount for shorter names.
- Gross value avoided per registration: up to ~100 ETH ≈ **$155,900** at the observed ETH price ($1,559.8/ETH); attacker’s gas cost on Base is cents and no flash loan/capital is needed. Value is realized as the acquired name NFT/identity (resale/use value ≥ avoided premium; not a direct protocol ETH transfer).
- **Gate:** timing/expiry (name past 90-day grace and within active premium window), and eligibility (valid Merkle proof for the current CBId root `0x6e991f...`; one registration per address on EA). If the current-root proof distribution/API is unavailable, the path is dormant but the stale controller/oracle remains live and callable by any proof holder.

## Secondary finding — cross-controller one-time discount gap

`UpgradeableRegistrarController.validDiscount` checks only its own `discountedRegistrants` plus `IRegistrarController($.legacyRegistrarController)` which is `0x4cCb0BB02FCABA27e82a56646E81d8c5bC4119a5`, not the still-active `EARegistrarController 0xd3e677...`. Evidence: storage slot at URC EIP-7201 base+8 = `0x4cCb...`; `ea.discountedRegistrants(HIST_CLAIMER)=true` while `urc.hasRegisteredWithDiscount([HIST_CLAIMER])=false`; `base.controllers(EA)=true`. An address eligible for an active URC discount can reuse a one-time discount after using EA (0.001 ETH extra per address). Same root/stale-controller family; lower impact.

## Risks / caveats

- The current CBId root is nonzero and set at block 18,529,792; no on-chain transaction after that block carries a proof for the new root. Live exploitability depends on obtaining a valid proof for a current-root leaf from the off-chain cb.id/BaseNames credential service or published tree. The historical proof run demonstrates the controller/oracle behavior was live and works identically with a valid proof; the controller/oracle/discount state is unchanged.
- Admin path (owner EOA `0xF7F5D243...` could remove EA controller / update oracle / deactivate discount) is privileged and not counted as extraction. Fix: `BaseRegistrar.removeController(EARegistrarController)` and/or point EA to the active oracle / deactivate EA discount.

## Reproduction

```
cd research/campaigns/remaining-defi-categories/waves/wave_54/work/basenames
BASE_FORK_RPC=https://mainnet.base.org ETH_FORK_RPC=https://eth-mainnet.public.blastapi.io \
  forge test --match-test "test_premium_bypass_via_stale_ea|test_cross_controller_one_time_discount_gap" -vv
```

Full CI band: `bash ci/ci_heavy.sh --wave 54 --slug basenames --job full2 --timeout 45 --command 'mkdir -p ci-output evidence && set -o pipefail && BASE_FORK_RPC=https://mainnet.base.org ETH_FORK_RPC=https://eth-mainnet.public.blastapi.io forge test -vv 2>&1 | tee ci-output/basenames-test.log'`
