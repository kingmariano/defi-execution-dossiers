# moto.fun — graduation MOTO buyback is sandwichable against the 1.86 WETH MOTO/WETH pool (4% TWAP tolerance)

**Slug:** `moto.fun` (queue rank 820, wave 17 agent 10)
**Protocol:** moto.fun (Motoswap Launchpad), DefiLlama category `Launchpad`, track `prediction-launchpad`
**Chain:** Ethereum (chain ID 1)
**Verdict:** EXTRACTABLE — confidence HIGH, conditional on a token being pushed to its bonding-curve floor (the documented graduation trigger); not executable against current state without a floor-hitting buyer.
**Pinned block:** 26692000 (timestamp 1798015691, 2026-12-23 08:48 UTC)
**Primary contract:** `LaunchpadCurve` (UUPS ERC1967Proxy) `0xb65b67e986d7B097652920d72202F2c78319BC2C`, implementation `0xbd0b76c22cb7e918a826d59a80faf366552b0a2c`
**Curve token used in PoC:** `0x95F9203951D06abaB5EeEc516A8F526295Bc86Fe` (launched block 26075945; status Trading at pin, `realEth=114,478,983,747,741,540` wei)
**MOTO / WETH pair:** MotoSwap pair `0x302C53B6176F750e5547D775645dc8778524fCc1` (factory `0x81C9CBC47d700dA1777aBd831D8dA3f526DfAe24`); `MOTO=0xBd965230588EAA536dE6aA45E8ebbc01638535e0`, `WETH=0xC02aaA39b223FE8D0A0e5C4F27eAD9083C756Cc2`
**FeeRouter:** `0x9f846ef584FD44d075B5E8dF00dDB4416da61a80` (path swap WETH↔MOTO); **MotoSwapRouter02:** `0x6F0b6a0D84C3cFf6f273D5294CDA147885225D5E`
**PoC harness:** `research/campaigns/remaining-defi-categories/waves/wave_17/work/moto.fun/fuzz/test/MotoFuzz.t.sol` and `MotoSandwich.t.sol`
**Logs:** `waves/wave_17/work/moto.fun/evidence/poc_current.log`, `historical_sandwich_26075696.log`, `fuzz_curve_1000.log`
**Address/lineage/state evidence:** `addresses/moto.fun.json`, `waves/wave_17/work/moto.fun/evidence/{code_hashes,pinned_state}.json`

## Bug

`LaunchpadCurve.graduate(token)` is permissionless. At a token's bonding-curve floor (status `Frozen`, ~4 ETH pot under legacy params), `_graduate` splits the pot into a keeper bounty, a WETH LP leg and a MOTO buyback leg (`wethAmt ≈ 3.985 ETH`, `motoLegWeth ≈ 1.9925 ETH`). The MOTO leg is swapped through `FeeRouter.swapExactTokensForTokens(..., path=[WETH,MOTO], ...)`, which routes against the **MotoSwap MOTO/WETH pair**. Before the swap, `_motoFloor(motoLegWeth)` builds a TWAP reference and enforces only a **400 bps (4%) tolerance below the constant-product expectation**:

```solidity
// LaunchpadCurve._motoFloor / MotoFloorMath.floor (deployed code)
uint256 twapQ112 = (cumulative - refCum) / elapsed;
uint256 rWr = Math.sqrt(Math.mulDiv(k, 1 << 112, twapQ112, Math.Rounding.Ceil), Math.Rounding.Ceil);
uint256 netFee = Math.mulDiv(wethIn, bpsDenom - protoBps, bpsDenom) * (bpsDenom - swapFee);
expectedOut = Math.mulDiv(netFee, rMr, rWr * bpsDenom + netFee);
minMotoOut  = (expectedOut * (bpsDenom - devBps)) / bpsDenom; // devBps = 400
```

`minMotoOut` is checked inside `_buyMoto`, but the pool's **current WETH depth is only 1.864879247473568532 WETH** (`MOTO` reserve `125,575,251,700,622,499,582,398,916`; LP supply `15,164,529,346,103,733,686,918`). The contract's own design comments (`LaunchpadCurve.sol` lines 310–323) say the 400 bps band is calibrated for the Ethereum setting at roughly **100–200 ETH launch depth** and that the break-even depth is `2 * leg / roundTripFee`. At 1.86 WETH depth a tiny WETH→MOTO trade moves the pool far more than 4%; the band still lets the curve pay at a loss large enough for a sandwich. The pool had **96.38 WETH** at the six historical graduations (blocks 26075681–26098195) and has since fallen ~52x in WETH depth (to 1.86 WETH by the pinned block), so the calibration assumption is broken in live state.

In addition, `maxTwapDeviationBps` is 400, `protocolFeeBps` 70, `creatorFeeBps` 50, MotoSwap factory `swapFeeBps` 30 — fees do not close the gap at this depth. The price-checkpoint slots are currently stale (`motoPriceTimestampLast=1795494347`, `prev=1795494083` vs pin timestamp 1798015691), but `pokePriceCheckpoint()` is permissionless: any attacker can re-anchor the two slots, wait 181 s, poke again, and have a valid 3-minute TWAP reference (`_twapRef` requires elapsed in [180, 540] s). The attack is therefore not blocked by the stale oracle.

## Trigger / path (exact current-state fork replay)

Trigger: a user buys a launching token on its bonding curve and reaches the floor (e.g. a pending 6 ETH `buy(token,0)` on token `0x95F9…`; any buy large enough to exhaust `tokenReserve - 200M floor` triggers it). This is the protocol's intended graduation path. The attacker does not need to own any token or be the buyer.

1. **Warm TWAP (free, one-time):** call `pokePriceCheckpoint()` from any EOA; warp 181 s; call `pokePriceCheckpoint()` again; warp 12 s. (If checkpoints are already fresh, skip; no privilege required.)
2. **Front-run the floor-hitting buy:** attacker swaps `x = 0.03 WETH` → MOTO through FeeRouter path `[WETH, MOTO]` (approve WETH, `swapExactTokensForTokens(0.03 ether, 0, [WETH,MOTO], attacker, deadline)`). Attacker receives MOTO at pre-graduation price.
3. **Trigger tx (victim):** buyer calls `LaunchpadCurve.buy{value: 6 ether}(0x95F9…, 0)`. `_buy` caps `tokensOut` at `maxOut = 715,658,324,911,934,952,303,197,824` (remaining reserve above the 200M floor), sets `realEth = 3,999,999,999,500,000,000`-ish (pot ≈ 4 ETH), status → `Frozen`, refunds unused ETH. (In the PoC the victim is `0xCAFE01`, funded via `vm.deal` with 6 ETH; the test does not modify LaunchpadCurve code or state.)
4. **Permissionless graduation:** a keeper (separate address `0xBEEF02`, so its 0.015 ETH bounty is not counted in attacker PnL) calls `graduate(token)`. `_graduate` runs `_motoFloor` → passes → `GraduationSeeder.seed` wraps `wethAmt`, swaps `motoLegWeth ≈ 1.9925 WETH` → MOTO through the 1.86 WETH pool, bonds the token and seeds TOKEN/WETH and TOKEN/MOTO pools. The swap passes `minMotoOut` only because the 4% tolerance admits the front-run price move.
5. **Back-run:** attacker approves MOTO and swaps all received MOTO → WETH through FeeRouter path `[MOTO, WETH]`.

The test log `evidence/poc_current.log` reports (block 26692000, fork of deployed code, no model overrides):

```
[PASS] test_poc_single_current_sandwich()
  attacker_frontrun_gas: 393832
  attacker_backrun_gas: 371593
  attacker_trade_gas_total: 765425
  attacker_pnl_wei: 90740308513856980   # 0.090740308513856980 ETH, before gas and excluding keeper bounty
```

At `x=0.05 WETH` the graduate call reverts with `MotoOutBelowFloor`-style slippage (the floor check trips); `x=0.03 WETH` is inside the allowed band and returns **+0.09074 ETH**. The victim's floor-buy and token seal do not revert; the value comes out of the ~4 ETH curve pot via worse MOTO fill / LP seeding, leaving the buyer and existing token holders with less backing. The attacker needs only ~0.03 ETH capital for one block (no flash loan needed; a flash loan fee would be negligible) and can bundle steps 2/4/5 in front/back-run transactions.

Before/after state at pinned block 26692000 (one attack, exact test):

| Field | Before (pinned) | After front-run (x=0.03 WETH) | After graduate | After back-run |
|---|---|---|---|---|
| MOTO/WETH pair WETH reserve | 1.864879247473568532 | 1.864879247... + 0.03 minus fees | +~1.9925 WETH (curve swap) minus fees | reduced by attacker's MOTO sale |
| MOTO/WETH pair MOTO reserve | 125,575,251,700,622,499,582,398,916 | ~-0.03 WETH worth of MOTO | -~64.7M MOTO curve buy | +attacker MOTO sold |
| Token `0x95F9…` status | `Trading` (1) | `Trading` | `Frozen` (2) then `Graduated` (3) | `Graduated` |
| Token `0x95F9…` `realEth` | 114,478,983,747,741,540 | unchanged | 3,999,999,999,5xx,xxx,xxx (pot) | 0 (zeroed by `_graduate`) |
| Token `0x95F9…` `tokenReserve` | 915,658,324,911,934,952,303,197,824 | unchanged | 200,000,000e18 (floor) | 0 (zeroed) |
| Attacker wealth (ETH+WETH, excluding victim/keeper) | start | -0.03 WETH + MOTO | unchanged | **+0.090740308513856980 ETH net** |

(Directional intermediate rows are the exact economic direction seen in the fork; exact test receipts report the net attacker delta and the final state via `CURVE.curves(TOKEN)` inside the test.)

## Economics

- **Gross extraction:** `+0.090740308513856980 ETH` per graduation at `x=0.03 WETH` (test measured). The attack costs only `765,425` attacker gas for the two trade calls (`393,832` front-run + `371,593` back-run; plus optionally one `graduate` call if the attacker also takes the 0.015 ETH keeper bounty, in which case max gross is ~+0.1057 ETH).
- At 10 gwei, 765,425 gas = `0.00765425 ETH`; **net ≈ +0.083086 ETH** (≈ $126 at the DefiLlama-implied ETH reference ≈ $1,525/ETH). At 30 gwei gas = `0.02296275 ETH`; net ≈ +0.06778 ETH. Positive after gas across realistic base fees; no flash fee, no bridge, no capital lock beyond one block.
- Value source: the curve's ~1.99 WETH MOTO leg is bought through a 1.86 WETH pool. The pool price impact is paid by the token's curve pot (buyer's 4 ETH), not by the attacker. The victim receives the 715.66M floor tokens and the token graduates, but the MOTO leg receives fewer MOTO and the seeded TOKEN/MOTO leg is smaller. This is a user/token-holder loss and is not offset by any protocol fee.
- Historical calibration check at block 26075696 (token `0x0e38DC…`, pool = 96.3829 WETH, curve frozen with `realEth=3.999999995 ETH`): a 0.5 WETH front-run still produced `+0.0102246 ETH` (0.01 WETH front-run `+0.00020728 ETH`, 0.05 WETH `+0.00103526 ETH`, 0.1 WETH `+0.00206765 ETH`; `x>=1 ETH` reverts graduation). Log: `evidence/historical_sandwich_26075696.log`. The current 1.86 WETH pool makes the same bug ~9x more profitable per WETH deployed and permits a ~0.03 ETH front-run to earn 0.0907 ETH.
- Current-state limit: none of the 76 launched tokens is Frozen at the pin (70 Trading, 6 already Graduated); the largest live curve has only `realEth=0.11448 ETH`. An attacker forcing a floor on `0x95F9…` themselves and doing the whole loop (buy to floor + sandwich + sell all tokens into the two freshly seeded pools) loses money: the best tested split/strategy returned **-0.6586 ETH** (see `test_current_forced_attack` in `MotoSandwich.t.sol`; best PnL `-658,586,893,228,438,302` wei at 50% WETH-pool sell and 0.05 WETH front-run). Therefore the finding is **conditional on a floor-hitting buy by another actor / a future graduation**; it is not `executable_now` against current state and should be filed under `conditional/`. It becomes immediately live the moment any launch reaches its floor (which is the normal product flow; six historical graduations reached floor and graduated).

## PoC / reproduction

- Harness directory: `research/campaigns/remaining-defi-categories/waves/wave_17/work/moto.fun/fuzz/`
  - `test/MotoFuzz.t.sol` — `test_poc_single_current_sandwich` (current-state fork, exact six-step attack), `test_unauthorized_moto_calls_revert` (admin/auth controls), `testFuzz_curveBuySellNoProfit` (1000-run curve round-trip fuzz).
  - `test/MotoSandwich.t.sol` — historical block-26075696 sandwich replay, current-state forced-floor attack, victim-floor sandwich sweep.
- Reproduce (pinned deployed code, no source recompilation/etch):
  ```bash
  cd research/campaigns/remaining-defi-categories/waves/wave_17/work/moto.fun/fuzz
  export BP="<ethereum archive RPC>"
  forge test --fork-url "$BP" --fork-block-number 26692000 \
    --match-test "test_poc_single_current_sandwich|test_unauthorized_moto_calls_revert" -vv
  forge test --fork-url "$BP" --fork-block-number 26075696 \
    --match-test test_historical_sandwich_26075696 -vv
  ```
  Expected: `test_poc_single_current_sandwich` PASS with `attacker_pnl_wei: 90740308513856980`; historical PASS with `pnl wei: 10224575120310613` at x=0.5 WETH.
- Source/evidence: verified Etherscan sources for `LaunchpadCurve` (`0xbd0b…`, solc 0.8.26, 24,144-byte runtime; proxy code 141 bytes), `MotoFloorMath` library `0x1d4650cf2604f45cf2d68aa546d2f6eb9f25fde8`, `GraduationSeeder` library `0xa695e1ec8424d4771b1645e033c7036a1e789141`, `LaunchpadTokenDeployer` library `0x44254dbb58205484ad57ee0f28ce4c4c61927c47`, token `LaunchpadToken` implementation `0x0aa904177e972b5b671eb31a414a1c5e3c8d3fd3`; `addresses/moto.fun.json` deployment/code-hash lineage; `evidence/pinned_state.json`.
- No state overrides or mock code: all swaps and `graduate` execute the deployed mainnet proxy/library code on a block-26692000 fork. The only test setup is funding actor EOAs (`vm.deal`) and the TWAP-warm `pokePriceCheckpoint` calls the attacker can make permissionlessly.

## Risks / notes

- **Conditional:** requires another actor's floor-hitting buy (the documented launch/graduation flow) or a keeper/anyone calling `graduate` on an already-Frozen token. If no launch ever reaches floor again, the bug is latent. The pool depth should be monitored; any return of trading/launch activity re-enables it.
- **Not a governance/admin path:** `graduate` is permissionless; attacker `0x` is an unprivileged EOA in the PoC; no owner/keeper signature, no protocol role, no private key, no off-chain settler.
- **Why the existing 4% band does not protect:** `maxTwapDeviationBps=400` permits up to 4% shortfall from the TWAP-implied MOTO out; at 1.86 WETH pool depth a 0.03 WETH trade moves price enough that the curve accepts a ~4% worse fill, while the attacker's own round-trip fees (0.7% protocol + 0.3% LP per leg, plus any creator fee leg) are smaller than the capture. The design's `break-even depth` formula assumed ~100–200 ETH depth; the pool is now ~1.86 WETH.
- **Fix direction:** add sufficient MOTO/WETH liquidity or route the graduation MOTO buyback through a deeper venue/TWAP with a tighter bound tied to live pool depth; at minimum raise effective protection (e.g. enforce `minMotoOut` against a depth-aware bound / require pool depth ≥ calibrated threshold / pause graduation when depth collapsed) and/or charge a graduation anti-sandwich fee/move buyback to an order-book/TWAP executor. Also warm checkpoints proactively and consider making `_motoFloor` not depend on stale checkpoint state.
- **Other controls checked:** `test_unauthorized_moto_calls_revert` passes: curve owner setters (`setLaunchParams`, `setFees`, `setPveVault`, `upgradeToAndCall`), registry `setRegistrar`, vault `setDepositor`/`notifyDeposit`/`claim`, and GasTank `setPayee`/`withdraw`/unknown-payee `refill` all revert for an unprivileged caller. `testFuzz_curveBuySellNoProfit` (1000 fuzz runs; see `evidence/fuzz_curve_1000.log`) finds no positive buy→sell round-trip on the live curve; the exploit is specifically the graduation MOTO leg sandwich.
