# ElysPump V2 — zero-float holder reward capture (first 1e18-token holder claims all pending and undistributed holder rewards)

- **Protocol:** ElysPump V2 (launchpad hook/factory + launch-token template)
- **Category / track:** Launchpad — `prediction-launchpad`
- **Chain:** Elysium chainId `99901`
- **Pinned block:** `32774000` (`0x55d6a5f95380d5f1668e1d4be70de16a56d0730a83c57edf6a06634c5c105efb`, timestamp `1798471842`, base fee `500,550,000` wei = `0.50055 gwei`)
- **Status:** EXTRACTABLE — confidence HIGH (deterministic, positive net of gas on deployed contracts; current materiality is small)

## Addresses

| Role | Address |
|---|---|
| V2 hook + CREATE token factory (`launch`) | `0xe11CaFA5901B0aaB51eB78251488400f9e4320Cc` (22,083 B, keccak `0xe092fe7f04001d4a23e8a3d50b1afbde84ea3abfc2d48da2e96d3cd4f947fee3`, matches docs `v2hook`) |
| Uniswap v4 PoolManager used by V2 | `0x5fb015a49f5b35073f9Ce01C2aDb287A75F89600` |
| Owner / platform recipient / deployer EOA | `0x892E4EC4E6eDE01e2159eCcBCDd409d8Df8d68d5` |
| V2 native-quote launch token template | 322 tokens, 4,047 B, runtime hash `0x750629301c7b5b6c009fedc6ad38e87c809949938f757786bc806a4600dee32c` (matches docs `v2token`) |
| V2 KNTQ-quote launch token template | 4 tokens, 4,047 B, runtime hash `0xb4ad66a659acde4f76a9d9a987371ac9eb5bf9e9f2baf187aa3f2811d0127a50` |

The attack below targets native-quote V2 tokens, whose `holderPending` and `undistributed` balances are paid out in native HYPE by `token.claim()`. At the pinned block there are 326 V2 launches in total; all 326 token runtimes and the hook runtime were read at the pin.

### Profitable batch of 12 zero-float tokens

All 12 have `eligibleSupply() == 0` and `eligibleSupply() < 1e18` before the attack. `buy` is the exact-out purchase of `1e18` raw tokens (18 decimals) that makes the attacker the sole eligible holder at exactly `1e18` raw tokens; `claim` triggers `hook.flush(token)` via `token.claim()` and pays the caller.

| Token | Symbol | Pending holder rewards before (wei) | Buyback pending (wei, not captured) | Undistributed (wei) | Attacker spend (wei) | `claim()` received (wei) | Net before gas (wei) |
|---|---:|---:|---:|---:|---:|---:|---:|
| `0xe8B8E63ACb8a3BaD459369Ced22920397280F82f` | Miko | 553,280,000,000,000 | 138,320,000,000,000 | 0 | 30,689,924,468 | 553,280,033,698,739 | 553,249,343,774,271 |
| `0x34177E03347b27e6B5ba9B9F0d73e64eEBaa03C4` | mc/acc | 525,323,499,297,638 | 525,323,499,297,638 | 0 | 30,408,435,140 | 525,323,552,247,648 | 525,293,143,812,508 |
| `0x1b1322f849C6AE967e79AA242DD90C10f19470A2` | mc/acc | 524,904,354,208,897 | 524,904,354,208,898 | 0 | 30,384,292,883 | 524,904,407,116,869 | 524,874,022,823,986 |
| `0xd3A8E0Cc10a94A9151E3A64534680A96c4FE9154` | CZ | 522,566,112,333,504 | 1,045,132,224,667,009 | 0 | 30,552,885,005 | 522,566,165,271,670 | 522,535,612,386,665 |
| `0xDc4df3870c6EffFa4F2F3e78A0D25A7171093B72` | Mlysium | 290,160,779,999,999 | 193,440,520,000,002 | 0 | 30,689,924,468 | 290,160,792,637,025 | 290,130,102,712,557 |
| `0x093a2648292FE01FF686b41225409Ad4Dcc577D4` | Kiko | 259,350,000,000,000 | 172,900,000,000,000 | 0 | 30,689,924,468 | 259,350,012,637,026 | 259,319,322,712,558 |
| `0x44407B1A8A71dA5C1c4Ade4BaFB2F47227e557eB` | Kiko | 259,350,000,000,000 | 172,900,000,000,000 | 0 | 30,689,924,468 | 259,350,012,637,026 | 259,319,322,712,558 |
| `0xecb39067E004B8cB5227424842582F65947e8479` | Mlysium | 259,350,000,000,000 | 172,900,000,000,000 | 0 | 30,689,924,468 | 259,350,012,637,026 | 259,319,322,712,558 |
| `0x3152b7b95912FC04ADCD04D157cC31ab32D02d72` | Mlysium | 259,350,000,000,000 | 172,900,000,000,000 | 0 | 30,689,924,468 | 259,350,012,637,026 | 259,319,322,712,558 |
| `0x5AbBc689F5236533D00a7e06C2cfdC2796eC54b8` | Mlysium | 259,350,000,000,000 | 172,900,000,000,000 | 0 | 30,689,924,468 | 259,350,012,637,026 | 259,319,322,712,558 |
| `0x6757Ae0841EC7679A8f6439f5aa45C9F10Aa79c0` | Mlysium | 259,350,000,000,000 | 172,900,000,000,000 | 0 | 30,689,924,468 | 259,350,012,637,026 | 259,319,322,712,558 |
| `0x289133070f08A3E8a2b164edC80148258518db05` | Puff | 0 | 0 | 417,200,000,000,000 | 30,389,042,856 | 417,200,021,061,711 | 417,200,021,061,711 |
| **Batch total** | | | | | **367,254,051,628** | **4,389,535,047,855,818** | **4,389,167,793,804,190** |

`0x2891…db05` has no `holderPending` but `undistributed() = 417,200,000,000,000` wei; buying 1e18 raw tokens raises `eligibleSupply` to 1e18 and the buy fee adds a tiny holder amount, after which `claim()` distributes the accumulated undistributed balance together with the new pending amount.

The 11 holder-pending claims include the newly generated holder share of the attacker's own buy fee (for example, `0xe8B8…` has `553,280,000,000,000` pending before and receives `553,280,033,698,739`). The buyback buckets (`buybackPending`) are **not** captured and remain with the hook; only the holder allocation (and undistributed holder dust) is misdirected.

## Bug

`ElysPumpV2Hook` separates every swap fee into platform / receiver / holder / buyback buckets. The holder bucket is credited to `holderPending(token)` and, on `flush(token)`, handed to the launch token's distributor (`notifyReward`) to be shared pro-rata among eligible holders. The launch token's holder distribution is gated by `eligibleSupply()`:

- The hook, the v4 PoolManager and `0x…dEaD` are reward-excluded. At launch, all 1,000,000,000 tokens sit in the hook-owned pool (held by the PoolManager), so `eligibleSupply() == 0`.
- The token's `notifyReward` only distributes to holders once `eligibleSupply() >= 1e18` raw tokens; while below that threshold, credited holder rewards accumulate in `undistributed()`.
- There is no minimum-holder-duration, minimum-supply-excluding-self, or per-holder cap. A normal purchased balance of exactly `1e18` raw tokens is enough to make the caller the **sole eligible holder**.

An unprivileged actor can therefore take a token with zero eligible supply and nonzero pending holder rewards (or undistributed dust):

1. Read `hook.holderPending(token)`, `token.undistributed()`, and `token.eligibleSupply()` for all V2 launches (no role or allowlist needed).
2. For a token with `eligibleSupply() < 1e18` and pending value above the buy + gas cost, swap through the official v4 PoolManager with the pool's `PoolKey` (`currency0 = address(0)`, `currency1 = token`, `fee = 0`, `tickSpacing = 200`, `hooks = 0xe11C…20Cc`), exact-output `1e18` raw tokens, zeroForOne = true. The attacker pays ~`3.04e10`–`3.06e10` wei HYPE and receives `1e18` raw tokens. `eligibleSupply()` becomes `1e18`.
3. Call `token.claim()`. The token calls `hook.flush(token)` (which clears `holderPending` and calls `notifyReward` with the pending amount) and then credits/pays the caller's holder entitlement in native HYPE. Because the attacker is the only eligible holder, they receive 100% of the pending holder rewards plus the holder share of the buy fee. If the token had an `undistributed()` balance, the newly crossed `1e18` eligible-supply threshold causes that accumulated balance to be distributed as well.
4. The attacker keeps the `1e18` raw tokens; no sale, flash loan, or lockup is required. The buy and claim are separate calls and can be batched across all affected tokens in one transaction.

The same bug exists in the V3 hook/token pair (identical logic, different PoolManager immutable), but at the V3 pin the only two low-eligible tokens (`eligibleSupply<1e18`) have total `holderPending` of only `1.733e-5` HYPE, all 1,088 tokens have total `holderPending` of `3.686e-5` HYPE (zero `undistributed()`), and the maximum single-token dust capture is below per-token gas cost; V3 is therefore reported as a non-realizable-at-pin negative with this exact timing trigger as falsifier.

## Before / after (pinned block 32774000)

Using `0xe8B8…F82f` as the single-token demonstration (`test_single_E8B8`):

- **Before:** `eligibleSupply = 0`; `holderPending = 553,280,000,000,000` wei; `buybackPending = 138,320,000,000,000` wei; `undistributed = 0`; attacker token balance = `0`.
- Attacker spends `30,689,924,468` wei HYPE and receives `1,000,000,000,000,000,000` raw tokens.
- **After:** `eligibleSupply = 1,000,000,000,000,000,000`; `holderPending = 0`; `buybackPending` unchanged at `138,320,000,000,000`; attacker token balance = `1e18`; attacker `claim()` receipt = `553,280,033,698,739` wei HYPE.

For `0x2891…db05` (`test_per_token_table`): before `eligibleSupply = 0`, `holderPending = 0`, `buybackPending = 0`, `undistributed = 417,200,000,000,000`; after buying `1e18` raw tokens, `claim()` returns `417,200,021,061,711` wei, leaving `undistributed = 0` and `eligibleSupply = 1e18`.

## Economics (net of gas)

- **Batch of 12:** claimed `4,389,535,047,855,818` wei; buy spend `367,254,051,628` wei; net before gas `4,389,167,793,804,190` wei = **0.00438916779380419 HYPE**.
- Measured batch execution gas (one transaction calling `batchZeroFloat` for 12 tokens): `4,163,834` gas. With `21,000` intrinsic gas and pinned base fee `500,550,000` wei: gas cost = `4,184,834 × 500,550,000 = 2,094,718,658,700,000` wei = **0.0020947186587 HYPE**.
- **Net after gas = `2,294,449,135,104,190` wei = 0.00229444913510419 HYPE.** At the HYPE/USD reference available for the pin timestamp (`$68.965` per HYPE, DefiLlama historical price) that is approximately **$0.1582** net.
- Single best token `0xe8B8…`: claimed `553,280,033,698,739`; spend `30,689,924,468`; measured gas `407,992` (+21,000 intrinsic); gas cost `214,731,945,600,000`; **net after gas `338,517,398,174,271` wei = 0.000338517398174271 HYPE** (≈ `$0.02335` at the same reference).
- The remaining low-eligible V2 tokens with pending rewards below roughly `8.4e13` wei each have positive gross capture but negative net after gas; a 3.1-token low-float token (`0xa9fd…7c17`) would capture only ~24% of its `0.00058359` HYPE pending (~`0.000142` HYPE gross), also below its gas cost. The 12-token batch above is the positive-net set at the pin.
- **Risks / scaling:** the attack is permissionless and repeatable; there is no principal at risk beyond the tiny buy and gas. Current upside is small (~$0.16 total at pin), but every new buy/sell fee on a still-zero-float token increases `holderPending`/`undistributed`, and the entry cost is fixed at ~`3e10` wei per token plus gas. Zero-float tokens whose pending rewards later exceed ~`0.00017` HYPE each become individually profitable.

## PoC / reproduction

- Harness: `research/campaigns/remaining-defi-categories/waves/wave_47/work/elyspump-v2/fuzz/`
  - `src/Attacker.sol` — implements the v4 PoolManager unlock/settle/take swap, exact-out `1e18` token buy, and `token.claim()`; `batchZeroFloat` repeats for a token list in one transaction.
  - `test/ElyspumpV2Exploit.t.sol` — forks Elysium at block `32774000`, tests `test_single_E8B8`, `test_batch_12`, `test_per_token_table`, `testFuzz_roundTripNonPositive`, and the negative control `test_control_normalHolderCaptureNegative` (normal holder with 0.01 HYPE buy cannot profit).
- CI run: **github-actions run `52350947031`** (job `poc`, `ci-w47-elyspump-v2-poc-*`, success, 5 tests passed; Foundry 1.11.x). Artifacts:
  - `research/campaigns/remaining-defi-categories/waves/wave_47/work/elyspump-v2/ci-artifacts/run-52350947031/audit-ci-w47-elyspump-v2-poc/ci-output/poc.log`
  - `.../ci-run-poc.log`, `.../evidence/poc_local.log`
  - local short run also saved at `work/elyspump-v2/evidence/poc_local.log` (same results).
- Reproduce locally from `work/elyspump-v2/fuzz`: `ELYS_RPC=https://rpc.elysium.kinetiq.xyz forge test --match-path test/ElyspumpV2Exploit.t.sol -vv`.
- State scan: all 326 V2 token states (`eligibleSupply`, `undistributed`, `totalRewards`, `holderPending`, `buybackPending`) read at block `32774000` via Multicall `0x06c9…e55b`; raw scan saved under `work/elyspump-v2/evidence/v2_all_token_state.json`.

## Notes / non-findings checked

- Admin paths (`setOwner`, `setPlatformRecipient`, `setQuoteAllowed`, `setFeeReceiver` via token fee receiver) are privileged or self-only and excluded; all were checked to revert for an unprivileged caller.
- `PoolManager.initialize`, direct `hook.flush`, `token.notifyReward` and `hook.claim` do not give an unprivileged caller unowned funds: `notifyReward` is hook-only, `flush` only moves holder/buyback accounting and preserves liabilities, and `hook.claim` pays only `owed[msg.sender][currency]`.
- `buybackPending` is not stolen by this path; it remains backed by the hook's ERC6909 PoolManager balance and is consumed by the hook's own buyback swap.
- Normal-holder round trips and exact-in/exact-out swaps do not yield a positive balance delta (fuzz `testFuzz_roundTripNonPositive`, 1,000 runs in CI; normal-holder negative control). Exact-out sells revert `ExactOutSellUnsupported()`.
- KNTQ-quote tokens use the same holder accounting but pay rewards in KNTQ; the same zero-float capture should apply to the 4 KNTQ tokens if their pending rewards exceed gas, but at the pin their reward-currency amounts were not part of the positive-net batch.
