# ZLP v5 USDC MetaVault — locked/uncounted AERO captured by new depositor via permissionless compound (Base)

- **Target:** ZLP (`zlp`, Base, DefiLlama category Liquidity Manager, queue rank 1084, wave 22 agent 17)
- **Chain / pinned snapshot:** Base mainnet (`chainId 8453`), block **74,290,000** (2026-12-23)
- **Primary contract:** ZLP USDC Vault v5 (MetaVault) — `0xA6145ff995FCaf6112D053255Bf8B3F278750FEC` (unverified on Sourcify/Blockscout; decompiled at `work/zlp/decompile/v5_usdc/decompiled.sol`; exploit proven against deployed bytecode on a Base fork)
- **Verdict:** **EXTRACTABLE** — confidence **HIGH**
- **PoC:** `research/campaigns/remaining-defi-categories/waves/wave_22/work/zlp/fuzz/test/ZlpLockedAeroExploit.t.sol` (also `work/zlp/v6proj/test/ZlpProbe3.t.sol`)

## Summary

At the pinned block, the live ZLP v5 USDC MetaVault (`0xA614…`) holds **50.994349575405786905 AERO** (`0x3f5bF3EdAc59d650D8fDf9657a71F2f904A3a4Ee`, 18 decimals) in its own balance, but its share-pricing view `totalValueUsdX18()` does **not** include the vault-held AERO. Only its counted USDC/bunker/core position is included: `totalValueUsdX18 = 42.597966682776960000` (USD 18d) against `totalSupply = 24.999999000000000000` shares (18d).

`compoundAero()` is **permissionless** and, once the pre-existing AERO is spendable after the lock/vesting period, sells/compounds that AERO into the vault's USDC bunker, adding value that **is** counted by `totalValueUsdX18()`. The profit then vests over ~6 hours and is claimable by all shares pro-rata.

A new depositor can therefore:

1. Deposit USDC **before** the AERO unlock/compound. Shares are minted against the understated TVL (which excludes the ~51 AERO), so the depositor receives ~95.7% of total supply for a 1,000 USDC deposit.
2. Wait for the pre-existing AERO lock to expire (~7 hours in the fork test).
3. Call permissionless `compoundAero()`, converting `42.521264975084672013 AERO` of pre-existing vault AERO into `16.057399` USDC of counted/vesting vault value.
4. Wait ~7 hours for the profit vesting, then call `withdrawUsdc()` and receive the principal plus almost all of the newly counted AERO value.

The new depositor captures value that economically belonged to the pre-existing shareholders. The same unlocked AERO would have accrued to existing holders had they (or anyone) compounded before the new deposit.

## Root cause (coupled-state / accounting defect)

Relevant state in the deployed v5 USDC MetaVault at block 74,290,000:

```text
AERO.balanceOf(0xA614…5FEC) = 50.994349575405786905 AERO  (50 994 349 575 405 786 905)
totalValueUsdX18()           = 42.597966682776960000 USD  (42 597 966 682 776 960 000)
totalSupply()                = 24.999999000000000000 shares (24 999 999 000 000 000 000)
bunkerUsdc()                 = 42,606,384 micro-USDC (42.606384 USDC)
unlockedBunkerUsdc()         = 42,606,384 micro-USDC at pin
```

The vault tracks AERO as a strategy asset but its `totalValueUsdX18()` valuation path excludes the AERO token balance; AERO is only brought into counted value when `compoundAero()` spends the spendable AERO and registers the resulting USDC into the bunker/core accounting. `compoundAero()` has no caller restriction, and the added USDC enters the shared vault value (subject to the vesting schedule), so it increases the value of **all** shares, including shares minted immediately before compounding.

This is the classic coupled-state desync: the vault's **AERO custody** and **share-pricing NAV** (`totalValueUsdX18`) are not synchronized. Any deposit between the moment the AERO becomes spendable and the moment `compoundAero()` is called mints shares at a NAV that omits an asset already owned by the vault. The permissionless compound then socializes that asset value across the enlarged supply, transferring most of it to the new depositor.

Relevant deployed entry points (observed via ABI/decompiler and executed on the fork):

- `depositUsdc(uint256 usdcAmount, uint256 minShares, address receiver) returns (uint256 shares)`
- `compoundAero() returns (uint256 aeroSpent, uint256 addedUsdc)`
- `withdrawUsdc(uint256 shares, uint256 minUsdc, address receiver)`
- `unlockedBunkerUsdc()` / `bunkerUsdc()` / `totalValueUsdX18()` views

## Exploit path and before/after state (deployed code, Base fork at 74,290,000)

Run from `work/zlp/fuzz`:

```bash
forge test --fork-url https://base-rpc.publicnode.com --fork-block-number 74290000 \
  --match-contract ZlpLockedAeroExploit -vv
```

Test: `test_exploit_locked_aero_dilution()` in `ZlpLockedAeroExploit.t.sol`. The test uses the deployed `0xA614…` bytecode and pinned contract state. It models only the passage of time (`vm.warp`) and refreshes Chainlink `updatedAt` timestamps with `vm.mockCall` at the new timestamps so the oracle freshness guards see fresh rounds; the mock preserves the pinned feed answers. No vault state is injected or overwritten.

Observed before/after:

```text
pinned totalValueUsdX18             = 42,597,966,682,776,960,000   (USD 18d -> $42.59796668)
pinned totalSupply                  = 24,999,999,000,000,000,000   (24.999999 shares, 18d)
pinned bunkerUsdc                   = 42,606,384 micro-USDC
pinned unlockedBunkerUsdc           = 42,606,384 micro-USDC

attacker deposits 1,000,000,000 micro-USDC (1,000 USDC)
attacker shares minted              = 557,511,519,136,215,702,196   (557.511519136215702196 shares)
attacker share of post-deposit supply = 557.511519 / (557.511519 + 24.999999) = 95.708%

wait +7 hours; permissionless compoundAero()
aeroSpent    = 42,521,264,975,084,672,013 AERO  (42.521264975084672013 AERO)
addedUsdc    = 16,057,399 micro-USDC              (16.057399 USDC credited to bunker)

wait +7 hours; withdrawUsdc(all shares)
withdraw out = 1,015,425,049 micro-USDC           (1,015.425049 USDC)
attacker net = +15,425,049 micro-USDC              (+$15.425049 before Base gas)
```

The test also runs a 1,000-run bound fuzz (`testFuzz_v5_roundtrip_no_immediate_profit`, 1 USDC..1,000 USDC) asserting that an immediate deposit→withdraw round-trip never returns more than deposited; all 1,000 runs pass. That isolates the profit to the time-separated uncounted-AERO capture, not to a same-block rounding or fee bug.

### Why the 95.7% share fraction yields a net profit despite the deposit share rate

At the pin, 1,000 USDC mints `557.5115…` shares rather than the naive `1000 × 24.999999 / 42.59796668 = 586.86…` shares; the observed ratio is ~95.0%, i.e. the deposit path retains/credits ~5% less share value or applies a ~5% entry haircut. The fork result is the ground truth: the deposited 1,000 USDC still produces a final withdrawal of 1,015.425049 USDC after the pre-existing AERO is compounded and vested. The locked AERO unlocked/compounded is large enough (~$16.06 at the fork's AERO/USD feed) and the new depositor owns ~95.7% of the vault, so the captured share exceeds the deposit haircut by ~$15.43.

## Economics

- **Capital required:** 1,000 USDC (working capital; recovered on exit).
- **Timing/lockup:** ~7 hours for the pre-existing AERO lock/vesting to become spendable + ~7 hours profit vesting = ~14 hours in the PoC.
- **Gross captured value:** `compoundAero()` credited 16.057399 USDC of counted vault value from 42.521264975084672013 pre-existing AERO. With 95.708% ownership, the attacker captures the majority of that value.
- **Net profit:** +15.425049 USDC (before gas) on a 1,000 USDC deposit; ~1.54% return over ~14 hours.
- **Gas:** Base gas is negligible relative to $15.43 (the fork test's full call sequence uses a few million gas including test overhead; at Base base-fee levels the cost is well under $0.10). No flash loan is required; no atomicity is required.
- **Liquidity/slippage:** the AERO→USDC conversion is performed by the vault's own `compoundAero()` path against its configured adapters; the fork test shows the actual added USDC amount (16.057399) under pinned state, so the economics do not rely on an assumed AERO price.

## Trigger and prerequisites

1. The v5 USDC MetaVault is live on Base and holds an uncounted AERO balance (50.994 AERO at block 74,290,000).
2. A portion of that AERO is time-locked/vesting (`compoundAero()` spent 42.521264975084672013 AERO only after the test warped +7 hours). A depositor must enter **before** the AERO becomes spendable/counted.
3. Chainlink price feeds must be fresh when `compoundAero()`/`withdrawUsdc()` are called. In the PoC, the test refreshes feed `updatedAt` timestamps after `vm.warp` to simulate normal feed updates during the 14-hour wait; it does not change the feed prices. On mainnet, regular Chainlink rounds satisfy this; a stale feed would only delay the call.
4. The deposit/compound/withdraw calls in the PoC were made by a single EOA (`address(0xBEEF)`) with no role or allowlist; `compoundAero()` is public.

## Risks / caveats

- **Unverified source:** the v5 USDC MetaVault bytecode is not verified on Sourcify/Blockscout at the pin. The exploit was not derived from a reimplementation; it was executed against the deployed bytecode via Foundry's Base fork at block 74,290,000. The decompiler output is retained in `work/zlp/decompile/v5_usdc/` and `work/zlp/v5_usdc.hex`.
- **Time-gated, not atomic:** the attack needs ~14 hours and cannot be executed in one transaction; a competing depositor or an existing holder could call `compoundAero()` first, which would neutralize the mispricing. The profitable window is the interval between AERO becoming spendable and the next compound.
- **Oracle freshness:** the PoC's `vm.warp` required refreshing `updatedAt` on the Chainlink feeds via `vm.mockCall`; on mainnet, feed freshness depends on normal Chainlink updates. Prices were not altered.
- **Value size:** the immediately realizable pre-existing locked AERO at the pin is modest (~$16 of added USDC), so the absolute dollar profit is ~$15.43. The defect is still a real permissionless value transfer from existing shareholders to a new depositor, demonstrated on deployed code.
- **Competition/front-running:** any user can deposit before the unlock; the attacker does not need a privileged role. Existing holders could protect themselves by compounding before new deposits or by depositing themselves.

## Suggested remediation

- Include the vault's spendable/locked AERO (valued via a robust AERO/USD oracle and the vesting/lock state) in `totalValueUsdX18()` / share-pricing at deposit and withdraw time, or
- Snapshot/attribute newly compounded pre-existing AERO to the pre-deposit share supply (e.g., account for pending AERO as a receivable before minting shares, or compound in the same transaction as any deposit / restrict deposits while a material uncounted AERO balance exists), and
- Ensure `depositUsdc` uses a conservative but complete NAV that includes all vault-owned assets that `compoundAero()` can monetize.

## Class mapping

- `U-02` value custody & solvency, `U-03` unprivileged entry (`depositUsdc`, `compoundAero`, `withdrawUsdc`), `U-04` exit, `U-05` share/NAV conservation, `U-07` fee/value routing, `U-09` multi-step ordering, `U-11` time-gated settlement.
- `FARM-02` vault share/strategy accounting & loss/value socialization; `FARM-05` liquidity-manager deposit/share pricing; `FARM-06` liquidity-manager reward/position/rebalance accounting (AERO asset omitted from share pricing); `FARM-15` multi-step journey (`deposit → wait unlock → compound → wait vest → withdraw`).

## Reproduction checklist

1. `cd research/campaigns/remaining-defi-categories/waves/wave_22/work/zlp/fuzz`
2. `forge test --fork-url https://base-rpc.publicnode.com --fork-block-number 74290000 --match-contract ZlpLockedAeroExploit -vv`
3. Confirm output: `attacker shares 557511519136215702196`, `aeroSpent 42521264975084672013`, `addedUsdc 16057399`, `withdraw out 1015425049`, delta `15425049`.
4. To confirm the state at the pin independently: `cast call 0xA6145ff995FCaf6112D053255Bf8B3F278750FEC "totalValueUsdX18()(uint256)" --block 74290000`, `totalSupply()`, and `balanceOf` of the AERO token `0x3f5bF3EdAc59d650D8fDf9657a71F2f904A3a4Ee`.

## Falsifier

This EXTRACTABLE finding is falsified if, on the deployed v5 USDC MetaVault at or after block 74,290,000: (a) a deposit immediately followed by wait-for-unlock → `compoundAero()` → wait-for-vest → `withdrawUsdc()` returns **less than or equal to** the deposit amount, or (b) the vault's AERO balance is already included in `totalValueUsdX18()` at deposit time / the pre-existing AERO is not credited to the enlarged supply after compounding. The fork test at block 74,290,000 directly demonstrates (a) is false: 1,000 USDC → 1,015.425049 USDC.
