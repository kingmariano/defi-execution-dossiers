# CoChilli — risk-free price-bet extraction via selective execution + post-expiry cancel refund

- **Slug:** `cochilli` (CoChilli, Prediction Market, Base, queue/audit rank 2295)
- **Campaign:** `remaining-defi-categories` (wave 46, agent 24; track `prediction-launchpad`)
- **Verdict:** `EXTRACTABLE` — confidence `HIGH`
- **Primary live target:** Base `CochilliGameBeta` **0x119C8F1a2A05304ba5A2C0507D3192A539000F94** (verified, non-proxy, `paused=false`)
- **Other family deployments:** 11 same-family contracts on Base (see `research/campaigns/remaining-defi-categories/addresses/cochilli.json` and `work/cochilli/evidence/cochilli_all_contracts.json`); clones include `0x9DbcD42F4c5881CCc87885aD05B060029C3FF6fB` (USDC, already exploited/drained).
- **Pinned state:** Base block **76434039** (state also read at latest block 76444574; 0x119 balances unchanged).
- **PoC:** `research/campaigns/remaining-defi-categories/waves/wave_46/work/cochilli/fuzz/test/CochilliFork.t.sol` (`testFork_riskFreeCancelExtraction`, `testFuzz_pairedRiskFree`, control `testFork_control_executeBothLoses`). GitHub Actions CI run **52349503732** (success, `github-actions`), log `work/cochilli/ci-artifacts/run-52349503732/audit-ci-w46-cochilli-poc/ci-output/cochilli_test.log`.
- **No EX number assigned** (parent assigns campaign EX IDs).

## 1. Protocol and value custody

`CochilliGameBeta` is a BTC-pair binary-betting game. An unprivileged user calls `placeBet(amount, pair, interval, isLong)`, which transfers `amount` of the immutable `token` (old TOSHI `0x8544FE9D190fD7EC52860abBf45088E81Ee24a8c`) from the bettor to the contract, computes `payout = amount * leverage / 1000` (current `leverage = 1700`, i.e. 1.7x), increments `lockedLiquidity += payout`, and records `startTime`/`endTime`/`isLong`/`active`. After `endTime`, anyone can call `executeBet(betId, openPriceVaa, closePriceVaa)` with Pyth price data; the winner receives `payout`, the loser receives 0, and `lockedLiquidity -= payout`. The contracts are funded by LP-role deposits/admin custody; `0x119C...` holds **64,219,736.9 old TOSHI** (64,219,736,900,000,000,000,000,000 raw) at the pin, with `lockedLiquidity = 0` and `nextBetId = 27` (all 27 historical bets settled/cancelled). It also holds **64,219,736.0 new TOSHI** (`0xAC1Bd...`, an airdropped migration token) that is permanently stranded because the game has no arbitrary-token sweep and immutable `token` is the old TOSHI.

The official primary game is `0x119C8F1a...` (deployer `0xEbdb74EC...`, nonce 47). The same contract family appears in 11 additional Base deployments: three other deployers created same-code clones (including `0x9Dbc...` with real USDC and `0x8D5b...` paused with 10.5 USDbC; others use zero-value mock/test tokens or are empty). `0x9Dbc...` is a real-world proof of exploitation: its Blockscout logs at blocks 49,193,000–49,236,189 (2026-07-27/28) show a single wallet `0x3515483a8320b402EdC9AdDb416Ecc7Af16253Fd` repeatedly placing paired ETHUSD bets (60–120s), calling `executeBet` only on winning sides (payout 8,500,000 raw = 8.5 USDC per 5 USDC stake) and cancelling losing bets; the contract balance is now 1.0 USDC while `lockedLiquidity = 195.5 USDC` (drained).

## 2. Bug: losing bets can be selectively cancelled for a full refund

The game has **no mandatory keeper/settlement deadline** and treats `cancelBet` as a user-only "if not executed" fallback:

```solidity
// src_Game.sol (0x119C, verified source; key lines L140-201)
function executeBet(uint256 betId, bytes calldata openPriceVaa, bytes calldata closePriceVaa)
    external payable whenNotPaused
{
    BetDetails memory closeBetDetails = betIds[betId];
    if (closeBetDetails.endTime >= block.timestamp) revert InvalidTimestamp();
    if (!closeBetDetails.active) revert InactiveBet();
    // ... Pyth validation for [startTime,startTime+5] and [endTime,endTime+5] ...
    betIds[betId].active = false;
    lockedLiquidity -= payout;
    if ((closeBetDetails.isLong && closePrice >= openPrice) ||
        (!closeBetDetails.isLong && closePrice <= openPrice)) {
        token.transfer(closeBetDetails.user, payout);   // winner gets 1.7x
        return;
    }
    betIds[betId].payout = 0;                          // loser gets 0
}

function cancelBet(uint256 betId) external {
    BetDetails memory closeBetDetails = betIds[betId];
    if (closeBetDetails.user != msg.sender) revert Unauthorized();
    if (closeBetDetails.endTime + cancelBuffer >= block.timestamp) revert InvalidTimestamp();
    if (!closeBetDetails.active) revert InactiveBet();
    uint256 amount = closeBetDetails.amount;
    betIds[betId].active = false;
    lockedLiquidity -= closeBetDetails.payout;
    token.transfer(msg.sender, amount);                // full principal refund
}
```

Because any caller may execute a bet but **no one is obligated to execute a losing bet**, the bettor controls whether a bet is settled:

1. Place a stake `S` long and a stake `S` short on the same `pair` and interval (currently max `S = 5,000,000e18`; `minBet = 700,000e18`; max utilized `17,000,000e18`).
2. After `endTime`, call `executeBet` **only on the winning side**. Receive `1.7S` payout (`8.5M` old TOSHI for `S=5M`). The losing side remains `active`.
3. Do not execute the losing side. After `endTime + cancelBuffer` (`cancelBuffer = 86400s` at pin), call `cancelBet` on the losing bet. It is still `active`, so it refunds the full `S` principal.
4. Repeat. Net per pair = `1.7S + S - 2S = +0.7S` (`+3.5M` old TOSHI per 5M+5M pair) paid out of LP custody, with no possibility of loss. Executing both sides instead loses `0.3S` (control test).

The same PRD-01 oracle-window weakness compounds this: `executeBet` accepts any Pyth price update whose publish time is within `[startTime, startTime+5]` for the open and `[endTime, endTime+5]` for the close, so a bettor can choose the most favorable open/close updates in those 5-second windows (and a tie lets both directions win because the checks are `>=` and `<=`). On newer clones (`0xe466`, `0x3d05`, `0x8d5b`) `cancelBet` instead subtracts `amount` from `lockedLiquidity` while `placeBet` adds `payout` (`1.7 * amount`), permanently locking `0.7 * amount` of LP funds per cancelled bet — the same missing-settlement root cause, turned into a lock/griefing bug.

## 3. Attacker path (verified on live deployed code)

PoC `testFork_riskFreeCancelExtraction` runs on a Base fork at block 76434039 against the real deployed `0x119C...` and old TOSHI; only the external Pyth `parsePriceFeedUpdates` return values are mocked to supply open=100/close=90 (a model change for the external oracle, not for the target code). It funds the attacker with 10M old TOSHI (`vm.store`, attestation capital), then:

- `placeBet(5,000,000e18, BTCUSD, 60, true)` -> `betId=27`, `lockedLiquidity += 8.5M`
- `placeBet(5,000,000e18, BTCUSD, 60, false)` -> `betId=28`, `lockedLiquidity = 17M`
- warp `t0 + 61`; `executeBet(shortId, ...)` -> attacker receives **8,500,000e18**, `lockedLiquidity = 8.5M`
- warp `t0 + 60 + 86,400 + 1`; `cancelBet(longId)` -> attacker receives **5,000,000e18**, `lockedLiquidity = 0`
- Final attacker balance = **13.5M old TOSHI** (initial 10M) = **+3.5M profit**; contract old-TOSHI balance decreases by **3.5M** from 64,219,736.9 to 64,216,236.9 (per round).

`testFuzz_pairedRiskFree` fuzzed any stake in `[minBet, maxBet]` over **1,000 runs**, all passed (`+0.7*stake` each; contract loss = `+0.7*stake`). `testFork_control_executeBothLoses` executes both sides and ends with only `8.5M` for `10M` staked, proving the profit depends on the optional losing-bet cancel. Full CI evidence: run 52349503732, 7 tests passed (two 1000-run fuzz suites; 2.62 s in CI).

## 4. Economics / gates

- **Per paired round:** stake `10,000,000e18` old TOSHI; receive `8,500,000e18` winner payout + `5,000,000e18` loser refund = `13,500,000e18`; net **+3,500,000e18 old TOSHI (+0.7× stake)**, paid from LP balance. `lockedLiquidity` returns to 0.
- **Maximum official-game extraction:** contract old-TOSHI balance **64,219,736.9 TOSHI**. At DexScreener Base old-TOSHI spot $0.00000001596 (WETH pool `0x5F0a153A...`, WETH balance 0.035776 WETH / 734.68M old TOSHI; ETH/USD ~$1,542 at pin), spot upper bound = **~$1.03** for the full 64.2M; after thin-pool slippage realize less (still positive delta: selling 63M additional old TOSHI into the same pool yields extra WETH > initial 10M round-trip fees; Base gas is negligible). The contract's 64.2M **new TOSHI** (~$4.2k at $6.6e-5) is not transferable by any game function and is not counted as extractable.
- **Clone realization:** `0x9Dbc...` with real USDC was actually exploited: repeated 5 USDC stakes paid 8.5 USDC wins, and losing bets were cancelled; 150 recent logs show wins/cancels/paired ETHUSD bets, and the contract is left with 1 USDC balance vs 195.5 USDC locked liabilities. Its 0x8d5b clone holds 10.5 USDbC but is paused.
- **Gates:** `maxUtilizedLiquidity = 17,000,000e18` limits concurrent locked payout to two max bets; `cancelBuffer = 86,400s` locks the losing stake for ~1 day per paired round (one guaranteed +3.5M round per ~1 day, ~18 days to drain the 64.2M balance). No flash loan or bridge is needed; capital is 10M old TOSHI (~$0.16-0.4 to acquire) and is recovered + profit. **Trigger:** place both directions at any time, execute the winning side after `endTime`, wait `cancelBuffer`, cancel the losing side.
- **Confidence:** HIGH on exploitability and code path (deployed-code PoC + 1000-run fuzz + real on-chain clone exploitation); economic magnitude on the official game is small because old TOSHI is illiquid/dead; the same bug is materially profitable on any USDC/USDbC-funded family deployment.

## 5. Risks / limitations

- External Pyth oracle data in the PoC is mocked (`vm.mockCall`) because Pyth on Base was upgraded to PNAU accumulator updates and the historical 2023 VAA blob in the existing harness is rejected (`InvalidUpdateData`); live `executeBet` requires a valid current Pyth PNAU update blob covering the window. This does not affect the bug: any valid outcome is exploitable because the bettor only executes the favorable side and cancels the unfavorable one. `getUpdateFee`/PNAU validation still applies to execution; the fee is paid by the caller.
- No arbitrary-token sweep exists: new TOSHI airdrop in game contracts is stranded for everyone, and 0x9a23 uses Arbitrum addresses on Base (unusable).
- Privileged roles (`DEFAULT_ADMIN_ROLE`/`LP_ROLE` on deployer EOAs) can pause/set params/withdraw unlocked liquidity; those are excluded from unprivileged extraction but explain why some family instances are paused/empty.
- The exploit is bounded by LP custody and the 1-day cancelBuffer; the official primary game's old-TOSHI value is negligible. Do not overstate USD; the recurring clone evidence (`0x9Dbc`) and bug class are the material finding.
