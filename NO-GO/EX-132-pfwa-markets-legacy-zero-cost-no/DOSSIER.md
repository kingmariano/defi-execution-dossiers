# PFWA Markets — zero-cost capture of legacy unresolved market 0 pool (Robinhood Chain)

**Campaign target:** `pfwa-markets` (queue rank 1041, track `prediction-launchpad`)
**Verdict:** EXTRACTABLE (conditional on resolution of the overdue legacy market; zero-cost position)
**Confidence:** MEDIUM
**Chain:** Robinhood Chain (chain id 4663)
**Pinned state:** block `145046917` (timestamp `1798047974`, 2026-12-23 17:46 UTC); state snapshot also cross-checked at `145009513`
**PoC:** `research/campaigns/remaining-defi-categories/waves/wave_21/work/pfwa-markets/fuzz/test/PfwaPoC.t.sol`
**PoC log:** `research/campaigns/remaining-defi-categories/waves/wave_21/work/pfwa-markets/evidence/poc_fuzz.log`

## Protocol and discovery summary

PFWA Markets is a Robinhood Chain prediction-market protocol where every market option is its own
bonding-curve ERC-20 clone (`BondingCurveToken`) and the ETH paid for each option is held in that
option contract until resolution, then redistributed to the winning option and claimable with
`claimWinnings()`.

The DefiLlama adapter (`projects/pfwa-markets/index.js`) only enumerates two factories:
`0x2502aB7E69dDb3157683A82E603360Ada9B6E647` (v1, 92 markets) and
`0x7B38e940Cd649bc0C701c42eE1A6ceff75584afa` (v2 current, 193 markets). The mandatory lineage sweep of
deployer `0x420944b441715E34Dd672AE0Eb4526A7AD7d1EEF` found two additional `PFWAMarketFactory`
deployments omitted from the adapter:

| Factory | Tag / implementation | Markets | Notes |
|---|---|---:|---|
| `0xfd8c213013144922ed0f9bc29195de20a1fd0d57` | legacy v0 / `0x5d7280c76d1491af55daf71d48c84fa429bc3aaa` | 2 | market 0 is unresolved and holds `941718365738548` wei in YES; market 1 is empty |
| `0x5a6b79cdf64a880896f2df496e5988b9a5c3d6e7` | v2a / `0x913d53e2fc37f3b4a2b67ee7c089b827054455b8` | 1 | empty pools |
| `0x2502...` | v1 / `0x3e90a0217e4fbbf9567f175d74a123a5769bc845` | 92 | adapter factory |
| `0x7b38...` | v2 / `0x913d...` | 193 | adapter factory |

All 693 option-token clones across the four factories were enumerated through
`getOptionTokenAddresses(marketId)`; the four factory creations and three option-token clone
code-hash clusters are recorded in `addresses/pfwa-markets.json` and `address_discovery.lineage`.
The legacy factory was created at block 50354664 by the same deployer as the current factories.

## Vulnerable market at pinned block

Legacy factory `0xfd8c...` market id `0`, option 0 YES `0x86f1895b12211f2385f128c5f99e46d2223c057f`,
option 1 NO `0x507c5052e5493746fac99b2b8e74371b02d50800`:

- Market name: `"Will INJOH market cap exceed $8.41M by Sep 1, 2026, 10:54 PM UTC? | ... according to the GeckoTerminal API. Otherwise, it will resolve to NO..."` (`marketType = 2`, CUSTOM).
- `expirationTime = 1788303260` (2026-09-01 22:54:20 UTC), `postExpirationGrace = 172800` (2 days). At block 145046917 timestamp 1798047974, the market is **3.5 months past expiry and past grace**, `resolved = false`.
- Creator = `0x420944b441715e34dd672ae0eb4526a7ad7d1eef` (protocol owner). Factory `resolveMarket` in this legacy deployment accepts the owner (`0x4209...`) or relayer (`0x4f77c413e6b2c6463812efaa2033373c075cd7d9`); any other caller reverts `Factory: unauthorised resolver` (verified by `eth_call` simulation). Both authorized accounts can resolve now.
- YES token (`optionId 0`): `totalSupply = 249563812994953333332` (249.5638 tokens), ETH balance = **`941718365738548` wei** = `0.000941718365738548 ETH`, `marketResolved = false`, `fixedRedemptionPrice = 0`.
- NO token (`optionId 1`): `totalSupply = 0`, ETH balance = `0`, `marketResolved = false`, `fixedRedemptionPrice = 0`.
- Factory balance = `0`, `marketBonusPot(0) = 0`, `totalBonusPotLocked = 0`; no bonus adds to this payout.
- Outcome is deterministically NO: INJOH token `0x2cc0fac44b8252f6b10208b091aff2c94b4da77d` has `totalSupply = 1,000,000,000e18` (1B tokens); the $8.41M FDV threshold equals price `$0.00841`. GeckoTerminal daily OHLCV for the INJOH/WETH pool `0xb09fa4f04032b9d9e690ac4a1d29523b5f9a72dc` from inception (2026-07-31) through the deadline has maximum high `0.00719634` (2026-08-30; `0.00682707` on 2026-08-31; `0.00553820` on 2026-09-01), max FDV ≈ `$7.20M < $8.41M`; the only higher candle (`0.00741140`) is 2026-09-05, after the deadline.
- Legacy `BondingCurveToken` implementation `0x5d7280...` uses `tradingActive` allowing phase 1 (before expiry) **or phase 3 (after `expirationTime + grace`)** while not paused/resolved. Therefore the NO option is still openly buyable after expiry.

## Root cause (two coupled defects)

1. **Phase-3 trading re-opens after the grace period instead of remaining halted.** `tradingActive`
   (`0x5d7280...` source line 109) is:
   `require(isPhase1 || isPhase3)` where `isPhase3 = block.timestamp >= expirationTime + grace`.
   After an unresolved market passes the grace period, anyone can mint the still-zero-supply NO side
   before resolution.
2. **Zero-cost mint from downward integer truncation in `costToBuy`.** For `tokenAmount = 1` wei,
   `base = basePrice * 1 / 1e18 = 0` and the slope term also truncates to `0`. `costToBuy(1) = 0`
   and `costToBuyWithFee(1) = 0`; `buy(1)` accepts `msg.value = 0` and mints 1 wei of NO. Then in
   `resolveMarket(0, 1)`:
   - `totalETH = YES balance + NO balance = 941718365738548 + 0`;
   - `winningOptionIndex = 1` (NO), `winningSupply = 1` wei;
   - `fixedRedemptionPrice = (totalETH * 1e18) / 1 = 9.41718365738548e32`;
   - `claimWinnings()` for 1 wei burns the attacker's 1 wei and pays
     `payout = 1 * fixedRedemptionPrice / 1e18 = 941718365738548` wei — the entire legacy pool.

The contract-scale rounding: `basePrice = 30_000_000_000` wei (`0.00000003 ETH` per whole token),
so any `tokenAmount < 33,333,333` wei has a zero base term at zero supply; the NO side has zero
supply and the pool is presently ownerless. The same zero-cost mint works for `1 <= amount <= 10,000,000`
on NO (fuzzed in the PoC), while `costToBuy(1)` for YES is also zero (but YES has a 249.56-token
existing supply whose average redemption is below the marginal curve price, so YES is not profitable).

## Attack path (PoC-verified on fork at block 145046917)

Preconditions: factory `0xfd8c...`, market 0 unresolved, NO supply 0, YES pool 941718365738548 wei.
1. Attacker (any unprivileged account) calls `NO.buy(1)` with `msg.value = 0`.
   Result: attacker NO balance = 1 wei; NO totalSupply = 1 wei; attacker ETH delta = 0.
2. A permissioned resolver (owner `0x4209...` or relayer `0x4f77...`) calls
   `factory.resolveMarket(0, 1)` (NO wins; outcome already deterministic per GeckoTerminal FDV).
   Inside resolution YES's 941718365738548 wei is drained to the factory and forwarded to NO
   (`amountToFund = losingETH + bonus = 941718365738548`); NO's `fixedRedemptionPrice` is set to
   `941718365738548e18 / 1`.
3. Attacker calls `NO.claimWinnings()`. The 1 wei NO is burned and the entire pool
   `941718365738548` wei is sent to attacker.

Before/after state (raw wei):

| State | NO totalSupply | NO ETH balance | YES ETH balance | Attacker NO | Attacker ETH |
|---|---:|---:|---:|---:|---:|
| Pinned pre-state (145046917) | 0 | 0 | 941718365738548 | 0 | 0 |
| After `buy(1)` with 0 value | 1 | 0 | 941718365738548 | 1 | 0 |
| After `resolveMarket(0,1)` | 1 | 941718365738548 | 0 | 1 | 0 |
| After `claimWinnings()` | 0 | 0 | 0 | 0 | 941718365738548 |

Forge output (`PfwaPoC.t.sol`): all 3 tests pass, including `testFuzz_zeroCostNoMint` 1000 fuzz runs
and `test_poc_legacy_market_zero_cost_no_capture` logging `attacker ETH gain wei: 941718365738548`.
Known-positive control `test_control_fixed_rounding_rejects_zero_cost` passes on a fixed mock that
requires `msg.value >= 1`.

## Economics

- Capital outlay: `0` wei for the 1-wei NO purchase (the PoC calls `buy(1)` with `value: 0`).
- Gas: Robinhood Chain `baseFeePerGas = 20_070_000` wei and `gasPrice = 20_022_000` wei at the pin;
  `buy(1)` + `claimWinnings()` consume on the order of 120k–180k gas (~`0.0000024`–`0.0000036` ETH).
- Gross gain: `0.000941718365738548 ETH` (~US$1.42 at the ~US$1,505 ETH price in `PriceRouter.ethUsdE18` at the pin).
- Net after gas: ~`0.000938`–`0.000939` ETH (~US$1.41), positive even at the pinned gas price.
- Gate/trigger: **owner/relayer resolution of legacy factory market 0 to NO**. Resolution is
  permissioned (owner `0x4209...` or relayer `0x4f77...`); the outcome is already deterministically
  NO, the market is 3.5 months overdue, and the attacker's capital at risk before resolution is zero
  (if resolved YES, the attacker loses only the 1 wei cost of the NO token). Resolution is the only
  gated step; no admin role is taken by the attacker and both resolution roles are protocol-controlled
  EOAs (the attack does not rely on compromising them).

## Risks / limitations

- **Outcome data dependency:** the NO conclusion uses GeckoTerminal daily OHLCV for the INJOH/WETH
  pool `0xb09f...` and the fixed 1B INJOH supply. If GeckoTerminal's historical FDV calculation used a
  different circulating supply or an intraday spike above `$8.41M`, the resolution could differ; the
  observed maximum high before expiry (`0.00719634`) is ~14% below the threshold (`$0.00841`).
- **Resolution liveness:** the legacy factory `0xfd8c...` is not in the DefiLlama adapter and its
  market 0 has been unresolved since 2026-09-01. If neither owner nor relayer ever calls
  `resolveMarket(0, 1)`, the pool remains locked and the attacker makes no gain (but loses nothing
  beyond gas).
- **Race:** the pool can be captured by the first account to mint NO (currently NO supply is zero).
  A front-runner could buy 1 wei NO before the PoC transaction; dust amount if the PoC knows the
  market state.
- **Scope of target TVL:** this legacy market's `0.0009417 ETH` is excluded by DefiLlama's adapter
  (which only counts factories `0x2502` and `0x7B38`), so it is a missing-value deployment found by
  lineage rather than the headline TVL. The rest of PFWA Markets at the pin is ~0.0675 ETH across
  adapter factories (including 0.01124 ETH in expired v1 markets 79/80, which cannot be bought
  post-expiry because v1 `tradingActive` requires `block.timestamp < expirationTime`, and ~0.018 ETH
  in unexpired v2 markets 51/181/183/186 expiring Dec 27–28, 2026).
- **Other v0/v2a markets:** legacy market 1 and `0x5a6b` market 0 have zero ETH and zero supply on
  both options, so the same zero-cost mint yields a zero payout.
- **No privilege escalation:** the attacker never calls a privileged function; step 2 is performed by
  the existing authorized resolver. The zero-value input, 1-wei supply and full-pool payout are all
  on-chain effects of the deployed legacy token code.

## Reproduction

```bash
cd [local-workspace]/research/campaigns/remaining-defi-categories/waves/wave_21/work/pfwa-markets/fuzz
forge test --fork-url https://rpc.mainnet.chain.robinhood.com --fork-block-number 145046917 --match-path test/PfwaPoC.t.sol -vv
```

Output recorded in `../evidence/poc_fuzz.log`:
```
[PASS] testFuzz_zeroCostNoMint(uint256) (runs: 1000, μ: 176916, ~: 177170)
[PASS] test_control_fixed_rounding_rejects_zero_cost() (gas: 209878)
[PASS] test_poc_legacy_market_zero_cost_no_capture() (gas: 546290)
Logs:
  attacker ETH gain wei: 941718365738548
Suite result: ok. 3 passed; 0 failed; 0 skipped; finished in 2.60s
```

## Secondary PFWA findings (not the primary EX path; recorded for the campaign)

- **Creator can resolve any custom market at any time before expiry** in the current v2 factory
  (`resolveMarket` allows `msg.sender == m.creator` with no expiry check). A malicious market creator
  can create a market, attract both sides, and resolve to their own side immediately. This is a
  permissioned-per-market creator role, not a direct extraction from existing protocol TVL; no live
  unresolved market at the pin has an untrusted creator holding meaningful ETH.
- **v2 phase-3 trading re-opens after grace for any unresolved market** (same `tradingActive` pattern
  as legacy). Existing unexpired v2 markets 51 (`0.01337 ETH`, expiry Dec 27 11:37 UTC), 181/183/186
  (each `0.0015 ETH`, expiry Dec 27–28) will be exposed if not resolved within the 7200-second grace
  window; the owner/relayer is expected to resolve them, and this has not yet manifested at the pin.
- **v1 expired markets 79 and 80 hold `0.011236` ETH total** (`8360561857099698` +
  `2879534668364639` wei) and are past the 2-day grace; v1 `resolveMarket` only allows the owner
  after grace (creator no longer can), and v1 trading is permanently stopped at expiry. This is a
  liveness/owner-resolution issue, not an unprivileged extraction path.
