# EMIT — EmitZap stranded-balance sweep (`emit-emitzap-sweep`)

- **Protocol:** EMIT (PulseChain, chain id 369)
- **Track:** `farm-leverage` (DefiLlama category `Farm`)
- **Status:** EXTRACTABLE (no EX number assigned; parent assigns campaign EX ID)
- **Primary bug contract:** `EmitZap` at `0x61BAc6bad7c863A4C10f85950fAc7Dc2A7C51eEF` (PulseChain; verified source, 92 lines, verified at Blockscout `scan.pulsechain.com`)
- **Also in scope / related:** `EMISSIONS` MasterChef `0x7Cc0a0ca2f9346AceAdd5110cfa15C4FA12f9251`, `EmitRewards` `0x6F0BD602147437F2Ce031dE0809b25a721552148`, `EMIT` token `0x32fB5663619A657839A80133994E45c5e5cDf427`, `vEMIT` `0xa55A15323F943235F49B1D7a476D5A6a2dA32459`, `EMITTERS` NFT `0x133F4205141d869A72724910331c0f0b7235dF7b`, legacy `EMISSIONS` `0xEE3c4eDf52fb1F825F7101c82793eE4aCC43eF15`, other `EmitZap` versions `0xb66c9d97404574517f0599aa151f9d4fdc050927` and `0xd74a3b78f40fbab10a50e5a36905b9168ed31067`, `FarmFactory` v1-v4 and 33 child `Farm` instances.
- **Pinned block:** PulseChain block **28,419,072** (`0x1b1a400`, timestamp `1,798,428,085`, 2026-12-28 03:21:25 UTC).
- **PoC:** `research/campaigns/remaining-defi-categories/waves/wave_38/work/emit/fuzz/test/EmitZapPoC.t.sol` → `test_exploit_emitzap_sweep_pool10`
- **CI evidence:** GitHub Actions run **52221525329** (`ci-w38-emit-poc-pass-...`, success); artifacts `.../work/emit/ci-artifacts/run-52221525329/`, log `.../audit-ci-w38-emit-poc-pass/ci-run-poc-pass.log`.
- **Confidence:** HIGH (deployed-bytecode fork PoC succeeds in CI; source line-level trace; live contract holds value at pin).

## 1. Bug

`EmitZap.zap(uint256 poolId)` is meant to wrap `msg.value` PLS into WPLS, swap half into one side of the selected farm LP pair, add liquidity, and stake the resulting LP for `msg.sender` through `EMISSIONS.depositOnBehalfOf(poolId, amountLPAdded, feeAddress, msg.sender)`.

Instead of using balance deltas for the tokens **added by this call**, the contract approves and passes its **entire current balances** of the pair's `token0` and `token1` to `router.addLiquidity`:

```solidity
// EmitZap 0x61BA..., lines 68-79
uint256 balanceToken0 = IERC20(token0).balanceOf(address(this));
uint256 balanceToken1 = IERC20(token1).balanceOf(address(this));

uint256 previousBalanceLPinSystem = IERC20(lpTokenAddress).balanceOf(address(this));

(,, uint256 amountLP) = router.addLiquidity(token0, token1, balanceToken0, balanceToken1, 0, 0, address(this), block.timestamp + 120);

uint256 newBalanceLPinSystem = IERC20(lpTokenAddress).balanceOf(address(this));
uint256 amountLPAdded = newBalanceLPinSystem - previousBalanceLPinSystem;

IERC20(lpTokenAddress).approve(address(emissionsContract), amountLPAdded);
emissionsContract.depositOnBehalfOf(poolId, amountLPAdded, feeAddress, msg.sender);
```

All LP tokens minted by `addLiquidity` (including LP minted from the contract's pre-existing stranded token balances) are measured by the LP balance delta and staked for `msg.sender`. There is no user accounting for the pre-existing balances: any caller can select a pool whose LP token equals the PulseX V2 router pair `factory.getPair(token0, token1)` and spend the contract's stranded token0/token1 balances into LP credited to themselves.

At the pinned block `EmitZap 0x61BA...` holds **34 different ERC-20 token balances** stranded from historical zaps/donations, including:

| Token | Symbol | Balance (wei) | Approx. USD via DefiLlama |
|---|---|---:|---:|
| `0x02DcdD04e3F455D838cd1249292C58f3B79e3C3C` | WETH | `14,568,083,612,769,649` (0.014568 WETH) | ~$22.68 |
| `0xb17D901469B9208B17d916112988A3FeD19b5cA1` | WBTC (from Ethereum) | `18,303` (0.00018303 WBTC, 8 dp) | ~$8.90 |
| `0x616cb6a245Ed4c11216Ec58D10B6A2E87271845d` | GEL | `730,628,023,833,533,899,166,934` | ~$5.13 |
| `0xA1077a294dDE1B09bB078844df40758a5D0f9a27` | WPLS | `682,432,809,593,400,667,711,682` | ~$3.35 |
| `0xF6f8Db0aBa00007681F8fAF16A0FDa1c9B030b11` | PRVX | `107,642,896,066,075,293,021,838` | ~$3.34 |
| `0xc10A4Ed9b4042222d69ff0B374eddd47ed90fC1F` | PCOCK | `222,132,540,758,058,828,128` | ~$2.94 |
| `0x2fa878Ab3F87CC1C9737Fc071108F904c0B0C95d` | INC | `14,494,439,829,955,040,186` | ~$2.93 |
| `0x85DF7cE20A4CE0cF859804b45cB540FFE42074Da` | ACTR | `12,722,984,999,090,805,289,026` | ~$2.92 |
| `0x79BB3A0Ee435f957ce4f54eE8c3CFADc7278da0C` | vPLS | `405,670,982,227,499,199,283,246` | ~$2.48 |
| `0x95B303987A60C71504D99Aa1b13B4DA07b0790ab` | PLSX | `775,173,813,946,162,813,328,112` | ~$2.43 |
| `0x2b591e99afE9f32eAA6214f7B7629768c40Eeb39` | HEX | `199,201,426,742` (1,992.014 HEX, 8 dp) | ~$2.38 |
| `0xefD766cCb38EaF1dfd701853BFCe31359239F305` | DAI | `460,565,533,584,229,061` | ~$0.46 |

(DefiLlama `pulsechain:<token>` prices at the probe; total of the priced subset alone is **> $60**, plus unpriced tokens. Full per-token balances are stored in `work/emit/evidence/` and checked in the PoC run; the prior scan of all three EmitZap deployments found only `0x61BA...` non-zero.)

## 2. Path and demonstrated rate

An unprivileged caller (`0xA11CE`, no privileges, no EMIT/EMITTERS):
1. Call `EmitZap.zap{value: 1e15}(10)` on pool 10 (`vPLS/WPLS`, PulseX V2 pair `0x46814b3f18D90625B6E166bC2917Bb64a635d797`, equal to router factory `getPair(vPLS,WPLS)`).
   - Zap wraps `0.001 PLS`, swaps `0.0005 PLS`-worth WPLS to vPLS, then calls `router.addLiquidity(vPLS, WPLS, balanceOf(zap, vPLS), balanceOf(zap, WPLS), ...)`.
   - Because the pair is the router pair, `amountLPAdded` equals the full LP minted (including LP from the pre-existing 405,670.98 vPLS and 682,432.81 WPLS), and `EMISSIONS.depositOnBehalfOf` credits that LP to the caller.
   - `EMISSIONS` pool 10 has `depositFeeBP=100`, so 1% of the minted LP is sent to `feeAddress`; `getUserView(10, attacker).stakedAmount = 433,389.005782117351589265 LP`.
2. Call `EMISSIONS.withdraw(10, stakedAmount)`. `withdrawFeeBP=100` sends 1% of the LP to `feeAddress`, leaving `429,055.115724296178073373 LP` to the attacker.
3. Approve the PulseX router and `removeLiquidity(VPLS, WPLS, LP, 0, 0, attacker, deadline)`.
   - Attacker receives **490,554.374250115293094315 WPLS** and **397,598.130077209446988734 vPLS**.
   - EmitZap vPLS balance drops from `405,670.982227499199283246` to `0`; WPLS drops from `682,432.809593400667711682` to `181,918.195002986125221819`.

**Net economics (attacker):**

| Item | Amount |
|---|---:|
| Cost | `0.001 PLS` (`1e15` wei) ≈ `$4.9e-9` + gas |
| Received WPLS | `490,554.374250115293094315` × `$4.9034e-6` = **$2.405** |
| Received vPLS | `397,598.130077209446988734` × `$6.1096e-6` = **$2.429** |
| Gross received value | **≈ $4.83** (at DefiLlama prices; no capital pre-funding needed) |
| Deposit/withdraw fee leakage | 1% + 1% of LP (already deducted above) |
| **Net profit** | **≈ $4.83 per pool-10 call (before gas; attacker spends only 0.001 PLS)** |

After the pool-10 call, ~181,918 WPLS remains stranded in Zap, and other non-WPLS stranded tokens remain usable with the remaining WPLS or by pre-funding the counterpart token to the Zap (e.g., pool 86 WETH/EMIT: pre-fund EMIT and capture the 0.014568 WETH worth ~$22.68; pool 71 EMIT/WBTC for 0.00018303 WBTC worth ~$8.90; etc.). Pools 3, 4, 6 and 13 use PulseX V1 pairs whose LP token differs from the router pair, so `amountLPAdded` is 0 for those (those zaps instead leave router-pair LP in the Zap contract; see notes); 91 of 95 pools are router-factory matches, including all pools cited above.

## 3. Before/after state and reproduction

- PoC command: `cd fuzz && forge test --match-test test_exploit_emitzap_sweep_pool10 -vv`
- CI job: wave 38, slug `emit`, job `poc-pass`, run ID `52221525329`.
- Log excerpt (`ci-run-poc-pass.log`):
  - `zap WPLS before: 682432809593400667711682`
  - `zap vPLS before: 405670982227499199283246`
  - `attacker PLS sent (msg.value): 1000000000000000`
  - `LP credited to attacker: 433389005782117351589265`
  - `LP withdrawn by attacker: 429055115724296178073373`
  - `zap WPLS after: 181918195002986125221819`
  - `zap vPLS after: 0`
  - `attacker WPLS received: 490554374250115293094315`
  - `attacker vPLS received: 397598130077209446988734`
- Fork RPC: `https://rpc.pulsechain.com`, block `28,419,072`. No admin key, no privileged role, no state modification of any protocol contract beyond normal public entrypoints.

## 4. Root cause and fix

- **Root cause:** `EmitZap.zap()` uses whole-contract `balanceOf` amounts as `addLiquidity` inputs and credits all LP minted to `msg.sender` via `EMISSIONS.depositOnBehalfOf`. The contract accumulates stranded balances from zaps whose partial consumption leaves leftovers (and unrecovered router LP from the four V1/Farm-pool mismatches), and there is no access control or per-user accounting around `zap()`.
- **Fix (to upstream code):** use `balanceAfter - balanceBefore` deltas for the LP/swap tokens and for the LP minted; never pass pre-existing contract balances to `addLiquidity`; or track pre-existing balances and refund/ignore them; add slippage/min-out to the legacy `zap(uint256)`; ensure the LP token from `getPoolView().token` equals the router pair (reject mismatch). Keep `emergencyWithdrawERC20` as owner-only salvage for stranded router LP.

## 5. Risks / caveats

- The finding is limited to value currently stranded in `EmitZap`; it is not a general mint/drain of `EMISSIONS` user principal. It is nevertheless a real unprivileged extraction from a live protocol contract with a demonstrated in-CI fork PoC.
- The PoC uses a modeled starting balance of 0.001 PLS (normal attacker capital); no `vm.store`/role simulation is used. It does not rely on any admin or insider role.
- `EMIT` (5% transfer fee) and other tokens not directly WPLS-paired require pre-funding the counterpart token to the Zap (with EMIT's transfer fee and swap fees reducing but not eliminating the profit); the vPLS/WPLS pool-10 PoC needs no pre-funding and is the cleanest fully executed demonstration.
- Pool 10 is a local EMISSIONS pool with `externalFarm=0`; withdrawal works normally. Repeating the call after the vPLS balance is zero no longer yields the vPLS capture (vPLS balance drained).
