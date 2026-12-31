# Kava Football Club — `depositToken` zero-slippage sandwich

- **Protocol:** Kava Football Club (EventCenter / Scrub Sports backend)
- **Category / track:** Prediction Market — `prediction-launchpad`
- **Chain:** Kava EVM (`chainId 2222`)
- **Pinned block:** `24157200` (timestamp `1798477794`, 2026-12-28 17:09:54 UTC)
- **Status:** EXTRACTABLE (HIGH; deterministic deployed-code fork PoC; victim transaction gate)

## Addresses

| Role | Address / value |
|---|---|
| EventCenter proxy (core EventCenter) | `0xA07dEe8FF35fE2e2961a7e1006EAdA98E24aE82E` |
| EventCenter beacon | `0xe6cF47212b7ec22799c52e6c0ebe3f022ea3870f` |
| EventCenter logic | `0x62aC688aa6A6937A2f728E9baC0c6154824E1994` |
| Match beacon | `0x900CbDeEbF244c14cCBC2Bf9A2d35cC12686199f` |
| Match logic | `0xC33Bd5d6E4806bf56e2cFa579acB46B557EDc292` |
| Match proxy factory | `0xa4100067b3f01f0c419d205dba3ef823a24f2983` |
| LION payment/tax token | `0x990e157fC8a492c28F5B50022F000183131b9026` |
| Bridged USDT (whitelisted tokenIn) | `0x919C1c267BC06a7039e03fcc2eF738525769109c` |
| Kapaswap USDT/LION pair | `0xa3c6a2f6d67354f43A0b5eC9E46467822750968C` |
| Kapaswap router | `0xA7544C409d772944017BB95B99484B6E0d7B6388` |
| betRouter | `0x5A7ca7e5A884626c0ed10474b82809a5842Dc14a` |

## Bug

`EventCenter.depositToken(uint256 amount, address token)` (selector `0xc310b884`) converts a whitelisted non-payment token to LION via the Kapaswap router and credits the user's internal LION balance. The public entry point has **no `minAmountOut`/slippage parameter**; its router call uses `amountOutMin = 0` (and `deadline = block.timestamp`). This is visible in the EventCenter logic decompilation and confirmed by the fork trace:

```
router.swapExactTokensForTokens(amount, 0, [USDT, LION], EventCenter, block.timestamp)
```

The companion `depositTokenAndBet(...)` function does expose `minAmountOut`, and the betRouter path checks a minimum, but the plain deposit path does not. Any user calling `depositToken` with a meaningful amount is therefore exposed to a standard front-run/back-run sandwich on the protocol's USDT/LION pool.

## Exploit path

1. Victim submits a public `EventCenter.depositToken(amount, USDT)` transaction (the frontend flow for funding a betting balance with USDT).
2. Attacker front-runs on the same USDT/LION pair by swapping USDT→LION, raising LION's USDT price.
3. Victim's `depositToken` executes its unbounded USDT→LION swap at the worse price; EventCenter receives/credits fewer LION than in a no-attacker baseline.
4. Attacker back-runs by selling the LION bought in step 2 back to the pair for USDT. The attacker's USDT proceeds exceed the front-run cost by the victim's induced price impact minus pool fees and LION transfer tax.

No protocol role, signature, whitelist, or admin key is needed. LION is a 5% transfer-tax token, but the pair and EventCenter are tax-exempt while an attacker selling LION to the pair pays the 5% tax; the PoC accounts for that net tax and still yields a positive net profit. The pair's USDT/LION reserves at the pin are ~10,150.76 USDT / 1,098,320.91 LION (before the PoC's capital provisioning).

## Before / after (pinned block 24157200)

Foundry fork run against the deployed contracts (`test/SandwichPoC.t.sol`). To provision capital without touching protocol contracts, the PoC withdraws 2,000 USDT from the pair and calls `sync()`, giving attacker and victim 1,000 USDT each on a pool with ~8,150.76 USDT / 1,098,320.91 LION in reserves.

- **Baseline (victim only):** victim calls `depositToken(1000e6, USDT)`; victim receives **119,597.346081903190855055 LION** credited.
- **Sandwiched run:**
  - Attacker front-run: `500e6` USDT in → **63,241.913026770453177780 LION** out (pair reserves after front-run: USDT `8,650.755038`, LION `1,035,079`-ish as reported by the pair).
  - Victim: `depositToken(1000e6, USDT)` → **106,891.121482044031590124 LION** credited (victim loses `12,706.224599859159264931 LION` vs baseline).
  - Attacker back-run: sends 63,241.913026770453177780 LION to pair; pair receives `60,079.817375431930518891 LION` after 5% transfer tax; swaps to **584.130880 USDT**.
  - **Attacker final / profit:** `1,084.130880 USDT` vs `1,000 USDT` seed = **84.130880 USDT gross profit** from the victim's 1,000 USDT deposit.
- **No-victim control:** attacker front-run + immediate back-run with no victim ends at `972.671858 USDT` vs `1,000 USDT` seed = **27.328142 USDT loss**, proving the positive profit is victim-funded.

Exact local run output is in `research/campaigns/remaining-defi-categories/waves/wave_48/work/kava-football-club/evidence/sandwich_poc.log` (and CI logs below).

## Economics

- Front-run capital: 500 USDT (attacker seeded 1,000 USDT; no protocol role needed). A sandwich requires being adjacent to the victim transaction in block ordering; no flash loan is required because capital must bridge the victim transaction.
- Gross attacker profit: `84.13088 USDT` per 1,000 USDT victim `depositToken` at the pinned pool depth (with the PoC's 2,000 USDT external provisioning and 500 USDT front-run). Profit changes with pool depth, victim amount, front-run sizing and the 5% LION tax on the attacker's sell leg.
- Victim loss: ~12,706.22 LION (~$117 at the pool's ~$0.00924/LION price) on a 1,000 USDT deposit; remaining difference is pool fee/tax/price impact.
- Gas on Kava is negligible relative to an 84 USDT profit.
- **Gate:** a victim must submit a public `depositToken` call with non-zero amount to the USDT/LION pool and be orderable (no private routing / no min-out protection exists in the function). The current frontend calls `depositToken(amount, token)` without slippage protection. No attacker profit exists without a victim trade.

## PoC / reproduction

- Harness: `research/campaigns/remaining-defi-categories/waves/wave_48/work/kava-football-club/fuzz/test/SandwichPoC.t.sol` (fork at block `24157200` via `https://evm.kava-rpc.com`; uses deployed EventCenter proxy, LION, USDT and pair).
- Tests:
  - `test_baseline_depositToken` — victim LION credited baseline.
  - `test_sandwich_depositToken` — front-run, victim deposit, back-run and profit.
  - `test_attacker_roundtrip_without_victim_loses` — no-victim loss control.
- Local reproduction: `forge test --match-path test/SandwichPoC.t.sol -vv` → **3/3 PASS** at block 24157200 (see `evidence/sandwich_poc.log`).
- CI evidence:
  - `kava-football-club` job `fuzz-poc`, run_id **52382157007**, conclusion success: `test/KavaFCFuzz.t.sol` three `testFuzz_*` tests × 2,000 runs each PASS, known-positive control PASS, `test_sandwich_depositToken` PASS (profit `84,130,880` raw USDT). Artifacts under `work/kava-football-club/ci-artifacts/run-52382157007/`.
  - `kava-football-club` job `poc-baseline`, run_id **52382716877**, conclusion success: all 3 SandwichPoC tests (baseline/no-victim/sandwich) PASS; baseline victim `119,597.346081903190855055 LION`, sandwiched victim `106,891.121482044031590124 LION`, attacker profit `84,130,880` raw USDT. Artifacts under `work/kava-football-club/ci-artifacts/run-52382716877/`; run ids also in `evidence/final_ci_runs.json`.

## Risks / caveats

- Victim transaction ordering is the trigger; attacker must win the ordering race and size the front-run against available pool liquidity. The PoC provisions USDT from the pair and syncs reserves to give attacker/victim external capital; this changes absolute reserves slightly but does not alter the mechanism (the pool remains deep enough for a ~1,000 USDT victim deposit).
- No protocol insolvency or direct EventCenter/Match balance-drain path was found in the supporting deployed-code fuzz suite (3,000+ fuzz runs on EventCenter/Match invariants: deposit/withdraw round-trip, self-match settle, fake competition zero-net). The extractable finding is the user-facing `depositToken` slippage bug.
- The current LION tax collector and owner/operator roles can change tax/exclusion settings; if EventCenter were excluded from tax as it is at the pin, the accounting shown holds. The exploit does not depend on admin actions.
