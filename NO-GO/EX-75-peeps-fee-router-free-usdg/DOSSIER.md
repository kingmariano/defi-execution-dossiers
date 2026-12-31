# Peeps — free USDG in `PeepsProtocolFeeRouter` attributed to attacker-created token plan

- **Protocol:** Peeps (launchpad / bonding curves / instant AMM on Robinhood Chain)
- **Chain:** Robinhood Chain (chain ID 4663)
- **Primary track:** `prediction-launchpad` (Launchpad)
- **Verdict:** EXTRACTABLE (unprivileged, permissionless external call path)
- **Pinned block:** `143000000` (read through `https://robinhood.drpc.org`; free balance persisted at block `143629541` on 2026-12-21)
- **Status:** live; no admin role, signature, allowlist, oracle, or capital lockup beyond the token creation fee and gas

## Addresses

| Role | Address | Evidence at pin |
|---|---|---|
| **Exploit target — deployed `PeepsProtocolFeeRouter`** | `0xd72999F9feC33cDC16BcA790ED5C66026Dc81B1D` | Runtime 8,563 B, codehash `f16b79cd5911f1b96ccf2ce5b5ae082024d07d8790835901793296f70fc027c4`; `balanceOf(USDG) = 3e18`, `reserved(USDG) = 0` at block 143,000,000; `owner() = 0xD13e31e26Cfe3235cCDC988e824A573aa6cb0A0E`; `binder() = 0x3530B6258979E648bC54DE131cdf49D4487B9735`; `platform() = 0x364716c52a6e1EBF60B4e3dc6610dB1A1c852E7b` |
| **USDG token (Global Dollar, 18 decimals)** | `0xA913C4C2F28AA7b0B15A7C6008a6e19Ff8Bf85c0` | ERC-20; USDG price $1.00007 (CoinGecko/DefiLlama) |
| **Peeps fee-router binder hub** | `0x3530B6258979E648bC54DE131cdf49D4487B9735` | Runtime 3,185 B; `feeRouter() = 0xd729...`; `planFactory(0x84A9...) = true`; `owner() = 0xD13e...` |
| **Bonding V3 factory (used by PoC)** | `0x84A9Ac2A545B72efed12CD8E8EaB647Af0e3f303` | Runtime 26,156 B; `feeRouter() = 0xd729...`; `feeRouterBinderHub() = 0x3530...`; `creationFee() = 250000000000000` wei (0.00025 ETH) |
| **Bonding V3 router** | `0x7aFbda8014507beF89385a61B2a81B8874FCE579` | Runtime 6,176 B; `factory() = 0x84A9...`; 9-argument `createToken(..., bytes32 specialCodeHash, address referrer, uint256 minTokensOut, uint256 deadline)` |
| **Bonding V4 factory / router (alternative)** | `0xEEb8Ac11e9E70AFb9979204fbD9A0166Ecc28BC9` / `0x1d5d916B042e9faF6d41EC155b8E43ed37A0aC2A` | Same creation fee 0.00025 ETH; `planFactory = true` |
| **Platform treasury** | `0x364716c52a6e1EBF60B4e3dc6610dB1A1c852E7b` | Fee-router `platform`; receives the remaining 5/6 share |

Full deployment/lineage map: `addresses/peeps.json` (42 protocol addresses; 76 direct deployer creations; 96 tokens, 27 curves, 41 pools discovered from factory events; 222 state-checked addresses; 179 runtime codehashes).

## Bug

The deployed `PeepsProtocolFeeRouter` has a permissionless `notifyFees` entry point with no caller, token, or balance-provenance check:

```solidity
function notifyFees(address launchToken, address token0, address token1,
                    uint256 amount0, uint256 amount1) external nonReentrant {
    TokenPlan memory p = _planOrNone(launchToken);
    _distributeAsset(launchToken, p, token0, amount0);
    if (token1 != token0) _distributeAsset(launchToken, p, token1, amount1);
}
```

`_distributeAsset` attributes any **unreserved free balance** of the fee router to the plan registered for the caller-supplied `launchToken`:

```solidity
uint256 bal = IERC20(asset).balanceOf(address(this));
uint256 free = bal - reserved[asset];
uint256 amount = amountCap == type(uint256).max ? free : amountCap;
if (amount > free) revert InsufficientFreeBalance();
if (p.plan == Plan.Normal) { refAmt = (amount * 5) / 30; platAmt = amount - refAmt; }
...
claimable[p.referrer][asset] += refAmt; reserved[asset] += refAmt;
```

`launchToken`'s plan is written by the factory/binder when a token is created. An attacker can therefore:

1. Create a fresh token through `PeepsBondingV3Router.createToken` with `referrer = attackerB`, paying the 0.00025 ETH creation fee. The binder hub has `planFactory(PeepsBondingV3Factory) == true`, so the factory calls the fee router's `setTokenPlan(token, Plan.Normal, referrer=attackerB, creator=attackerA)`.
2. Call `notifyFees(token, USDG, USDG, 3e18, 0)` permissionlessly. Because `token1 == token0`, the same asset is processed once. The router attributes its pre-existing **unreserved** 3 USDG to the fresh token's plan (`reserved(USDG)` was 0).
3. Claim as `attackerB` with `claim(USDG)`. Under `Plan.Normal`, the referrer receives `3e18 * 5 / 30 = 0.5e18` USDG (0.5 USDG); the platform receives 2.5 USDG as claimable.

The attacker's `creator` address (`attackerA`) is distinct from `attackerB` only to satisfy the factory's `referrer != creator` (`SelfReferral`) check; the attacker controls both.

The older `PeepsProtocolFeeRouter` deployed at `0xd729...` has this vulnerable interface; the repository's current source is newer and is not the deployed bytecode at this address (recovered source: `work/peeps/evidence/deployed_PeepsProtocolFeeRouter_0xd729.sol`).

## Exploit path (one transaction + claim)

1. `PeepsBondingV3Router.createToken{value: 0.00025 ether}(..., referrer=attackerB, ...)` → creates token `T`, registers `plans[T] = (Normal, ref=attackerB, creator=attackerA)`.
2. `PeepsProtocolFeeRouter.notifyFees(T, USDG, USDG, 3e18, 0)` → `claimable[attackerB][USDG] = 0.5e18`, `claimable[platform][USDG] = 2.5e18`, `reserved[USDG] = 3e18`.
3. `PeepsProtocolFeeRouter.claim(USDG)` from `attackerB` → transfers `0.5e18` USDG to `attackerB`.

No role is required; steps 2 and 3 can be called by any address, and step 2 only needs an existing plan for any token (the new token created in step 1 is the simplest way to obtain one).

## Before / after state (pinned block 143,000,000)

| State | Before | After notify | After claim |
|---|---:|---:|---:|
| Router USDG balance | 3.000000000000000000 | 3.000000000000000000 | 2.500000000000000000 |
| `reserved(USDG)` | 0 | 3.000000000000000000 | 2.500000000000000000 |
| `claimable(attackerB, USDG)` | 0 | 0.500000000000000000 | 0 |
| `claimable(platform, USDG)` | 0 | 2.500000000000000000 | 2.500000000000000000 |
| Attacker B USDG balance | 0 | 0 | 0.500000000000000000 |
| Attacker A/B ETH spent | — | 0.00025 ETH creation fee | plus gas |

Free USDG (`balanceOf - reserved`) at pin = `3e18`; verified zero reserved at block 143,000,000 and still 3e18 free at latest head block 143,629,541 on 2026-12-21.

## Economics

Measured in the fork PoC (`work/peeps/fuzz/test/PeepsFreeBalance.t.sol` and `PeepsGas.t.sol`):

- Creation fee: `0.00025 ETH`.
- Gas: `3,141,012` (create) + `114,576` (notify) + `86,515` (claim) = `3,342,103` gas.
- Robinhood gas price read at test time: `20,000,000` wei (0.02 gwei) → `0.00006684206 ETH` gas cost.
- ETH/USD ≈ `$1,463`; USDG/USD = `$1.00007`.
- Total cost ≈ `$0.46354`; revenue = `0.5 USDG ≈ $0.500035`; **net ≈ +$0.0365** per exploit.
- Break-even ETH price at 0.02 gwei gas: **≈ $1,578** (net remains positive for ETH below that, and up to a much higher gas price: gas break-even ≈ 8.2 gwei at $1,463 ETH).
- The 2.5 USDG platform share is not attacker profit and cannot be claimed by the attacker.
- Only the 3 USDG free balance can be attributed once; after attribution `reserved == balance` and further `notifyFees` calls revert with `InsufficientFreeBalance`/no-op.

## PoC and reproduction

- PoC: `waves/wave_14/work/peeps/fuzz/test/PeepsFreeBalance.t.sol` (`test_free_usdg_attribution_new_token`)
- Gas measurement: `waves/wave_14/work/peeps/fuzz/test/PeepsGas.t.sol`
- Run command (from `waves/wave_14/work/peeps/fuzz`):

```bash
forge test -vv --match-test test_free_usdg_attribution_new_token
```

The test forks `https://robinhood.drpc.org` at block `143000000`, asserts `balanceOf(USDG) == 3e18` and `reserved(USDG) == 0`, creates the token via `PeepsBondingV3Router` with `referrer = 0xB0B` and `creator = 0xA11CE`, calls `notifyFees(token, USDG, USDG, 3e18, 0)`, asserts `claimable(0xB0B, USDG) == 5e17`, calls `claim(USDG)` as `0xB0B`, and asserts the 0.5 USDG balance increment. The mutation is local to the fork; no broadcast is performed.

## Risks and limits

- Positive net profit is thin in dollar terms at current ETH price (~$0.036), and becomes negative if ETH/USD rises above ≈$1,578 at 0.02 gwei gas (or if gas is >≈8.2 gwei at $1,463 ETH). The gate is therefore **ETH price / gas price**, not access control or timing.
- The free 3 USDG must remain in the router. It was present at block 143,000,000 and still free at latest block 143,629,541; any owner `skimToPlatform(USDG)` or other attacker would remove it.
- The exploit requires a small ETH float for the 0.00025 ETH creation fee; no flash loan or capital lockup is needed.
- The platform's 2.5 USDG claimable is created by the same call; it is not attacker profit.
- Secondary non-realized observation: the deployed `PeepsV4DividendDistributor` (`0xD6B9800F670EDc6EE709c31eF02924599B20048d` / older generations) has stale-share duplication via plain ERC-20 transfers + `syncShare`, but `pendingWeth`/`pendingMeme` were 0 for its five tokens at pin and past distributions were already finalized, so it is not immediately positive-net and is not claimed as an EX.
