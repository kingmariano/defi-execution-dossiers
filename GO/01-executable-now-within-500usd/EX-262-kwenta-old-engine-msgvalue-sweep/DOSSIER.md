# Kwenta — deprecated Engine implementation ETH drain via `multicall` × `fulfillOracleQuery` `msg.value` reuse

**Target:** `kwenta` (Kwenta, Perps Aggregator, aggregators track)
**Verdict:** EXTRACTABLE (no EX number assigned; parent assigns from EX-01)
**Confidence:** HIGH
**Chain:** Base (live value)
**Pinned state:** Base block `76000000` (hash `0xa3e618b2e813f2bd84e7ba4ca0850e8ead287f4e9bbb7ccd7ae4e54e92da36b3`, timestamp `1798390375`); Optimism block `161000000` context for Smart Margin v2 accounts

## Affected addresses

| Chain | Contract | Role | Code size / hash at pin | Balance held at pin |
|---|---|---|---:|---:|
| Base | `0x7219cECaA0923dDfE7cDB3b782Aff7a69A2Ae478` | deprecated Smart Margin v3 `Engine` implementation (v0.8.20; upgrade history active blocks `15363576..23839829`) | 22,090 bytes / `0x535645eb6a46345b43586bfe9f535412161c01498c3cbabf0dd66f789ac4f480` | **0.01 ETH (10,000,000,000,000,000 wei)** + 4.99 sUSD (locked) |
| Base | `0xe331a7eeC851Ba702aA8BF43070a178451d6D28E` | current Engine proxy (`ERC1967Proxy` -> `0xE0adcEde...`) | 183 bytes / `0xa56da91a02d3141840b66d642d1d7790a68b3cbbb603ecedde711c75ced68c68` | 2,558.597571229781132377 sUSD + 46.405807 USDC + 3,530 wei ETH (3530 wei drainable, below gas) |
| Base | `0xE0adcEde8853725A99bFAb7eBfd51A96d4c00000` | current Engine implementation (v0.8.27) | 22,416 bytes / `0xda7500f0f1b464faeb48dd4d56ee38f1fbbeea94275fbda341b8703caf2d570b` | 0 |
| Base | `0xD1F129e0cDd3Cc5c65ea00041623841C3d709F83` | historical Engine implementation | 21,917 bytes / `0xe661cfaae14e8e3f59453bec7ab5bff16d6940cd8d89ff9a7747874d23c83222` | 0 |
| Base | `0x6b17Cfa48ee616C864e5310e4a04b863051CCCeA` | historical Engine implementation | 20,131 bytes / `0x714df80c2b8872193f75cd3f31fce833c3b063c24cf9e7f8ae8bb85f8b9de065` | 0 |

## Bug

The legacy Engine implementation inherits two surfaces:

1. `MulticallablePayable.multicall(bytes[] calldata data)` (`0xac9650d8`) is **payable** and executes each element by `delegatecall(gas(), address(), ...)` to itself. `msg.value` remains the original transaction value inside every delegatecalled subcall.
2. `EIP7412.fulfillOracleQuery(address payable EIP7412Implementer, bytes calldata signedOffchainData)` (`0x582dbef5`) is **public payable** and performs `IERC7412(EIP7412Implementer).fulfillOracleQuery{value: msg.value}(signedOffchainData)` with a caller-supplied implementer address and data.

Because each `fulfillOracleQuery` subcall forwards the full `msg.value` from the Engine contract's balance, a multicall with multiple `fulfillOracleQuery` subcalls pays out `n × msg.value` from an account that only received `msg.value` once. Any ETH already held by the contract is drained. The old source comment explicitly asserted "double-spending is not possible" because only `fulfillOracleQuery` is payable — but it did not account for pre-existing contract balance.

The old implementation address is directly callable (no proxy needed): its bytecode is live at `0x7219cECa...`, and the ETH balance is real, stranded ETH on Base. No ownership, signature, allowlist, oracle condition, or prior user interaction is required.

## Path / state change

1. Attacker deploys/uses a sink contract implementing `fulfillOracleQuery(bytes) external payable` (e.g. hold ETH; later sweep to attacker).
2. Attacker calls `0x7219cECa...multicall{value: 0.01 ether}([fulfillOracleQuery(sink, ""), fulfillOracleQuery(sink, "")])`.
   - The contract starts with `0.01 ETH` and receives `0.01 ETH` -> `0.02 ETH`.
   - First subcall forwards `0.01 ETH` to sink -> contract `0.01 ETH`.
   - Second subcall forwards `0.01 ETH` to sink -> contract `0 ETH`; sink holds `0.02 ETH`.
3. Attacker sweeps sink `0.02 ETH` to self. Attacker sent `0.01 ETH` and receives `0.02 ETH`, net **+0.01 ETH** (minus gas).

Before/after (Base block `76000000`):
- `0x7219cECa...` ETH balance: `10,000,000,000,000,000` → `0` wei
- Sink/attacker receipt: `20,000,000,000,000,000` wei (sink receives `2× msg.value`)
- Attacker net ETH: **+`10,000,000,000,000,000` wei (0.01 ETH)**
- Attacker capital: `0.01 ETH` (temporary, returned doubled). Using `k` subcalls with `msg.value = B/(k-1)` reduces required capital further (for `k=11`, 0.001 ETH capital still drains full `0.01 ETH` net).
- Gas: `75,509` gas internal (`test` gas `331,661` including one-time sink deployment). At pinned Base base fee `5,000,000 wei` (0.005 gwei), gas cost `0.000000377545 ETH` (~$0.0006); at latest observed 0.006 gwei ~$0.0007.

## Economics / gate

- Gross gain: `0.01 ETH` = **$15.85** at Base WETH/USDC price `$1,585.54` (DexScreener Base Uniswap WETH/USDC, 2026-12-27).
- Gas cost: ~`$0.0006` at pinned base fee; net positive by ~`$15.85`.
- Capital: `0.01 ETH` (or smaller with more subcalls); public capital only, no flash loan, no timing, no victim signature, no oracle, no privilege.
- Immediate executable (`executable_now`): the value is present at the pinned block and the call is permissionless; no external event or privileged action is needed.

## PoC / reproduction

- Harness: `research/campaigns/remaining-defi-categories/waves/wave_31/work/kwenta/fuzz/test/OldEngineDrainFork.t.sol`
- Local run from `.../waves/wave_31/work/kwenta/fuzz`:
  ```
  forge test --fork-url https://mainnet.base.org --fork-block-number 76000000 --match-contract OldEngineDrainForkTest -vv
  ```
- Result:
  ```
  [PASS] test_drainOldEngineImplEth() (gas: 331661)
  Logs:
    gas_used: 75509
    attacker_net_gain_wei: 10000000000000000
  ```
- Log saved at `waves/wave_31/work/kwenta/evidence/old_engine_drain_poc.log`.
- The PoC executes against a live Base fork at block `76000000`; it first asserts `OLD_IMPL.balance == 0.01 ether`, then sends the multicall with two `fulfillOracleQuery` subcalls to a sink, asserts old impl balance becomes `0`, sink holds `0.02 ether`, sweeps sink, and asserts attacker net gain `0.01 ether`.

Supporting CI fuzz runs (Engine/Account, deployed bytecode):
- Engine CI run `52175017929`: 8/8 tests PASS (4 × 1,000 fuzz runs + deterministic `test_engine_fulfillOracleQuery_msgValueReuseDustBound` on current proxy 3,530 wei).
- Account CI run `52175116697`: 6/6 tests PASS (3 × 1,000 fuzz runs + known-positive missing-auth control).
- Known-positive controls in both suites fired as expected; real Synthetix fork checks revert `PermissionDenied`/`InsufficientSynthCollateral`/`InsufficientCredit`.

## Risks / scope notes

- The 4.99 sUSD (`4,990,000,000,000,000,000` wei) held by old implementation `0x7219cECa...` is **not** drained by this path; it remains locked (no unprivileged SUSD out-path from direct implementation call).
- Current Engine proxy `0xe331...` has the same payable multicall + `fulfillOracleQuery` pattern but holds only `3,530 wei` ETH; drain is positive in wei but far below gas, so it is not counted as EXTRACTABLE value. Its 2,558.60 sUSD + 46.41 USDC are locked (credit mapping zero/liability-free; no allowances to Zap/Perps/Pay; no sweep; withdraw paths require owner/delegate/credit/collateral and real Synthetix checks revert).
- Optimism Smart Margin v2 Factory `0x8234...` holds `49.768424 USDC` (49,768,424 units) with no transfer/sweep/withdraw function in verified source; locked, not extractable.
- Optimism Smart Margin v2 accounts: 11,953 created by Factory; sample of 598 accounts has 0 sUSD and 199 accounts holding 2.0967401528392795 ETH total, user-owned (owner-only withdraw). Not attacker-extractable.
- Separate residual finding (not positive-net): Account v2.1.5 (`0xbada...`) `executeConditionalOrder` invalid reduce-only branch deletes order, cancels Gelato task, pays executor fee (0 in current Settings), and early-returns before `committedMargin -= abs(marginDelta)`, locking user margin in the account. Attacker gains nothing (griefing/locked user margin); not promoted to EXTRACTABLE.
- Fix: remove callable old implementation / sweep its ETH; make `multicall` non-payable or pass/track remaining `msg.value` per subcall; validate/restrict `fulfillOracleQuery` implementer and replace `{value: msg.value}` with tracked remaining value; old implementation source comment about "not possible to double-spend" should be corrected.
