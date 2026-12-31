# GrowStreams Payments — old gVARA SuperToken unbounded flow-rate inflation drains native VARA

**Protocol:** GrowStreams Payments (`growstreams-payments`, Vara Network, Payments track)  
**Status:** EXTRACTABLE (positive-net, permissionless, deployed-code confirmed)  
**Vara pinned block:** `38774271` (`0x98d314d9ad654773c3b8253c86741d6531598ea0bc6d30b0533e0dc97b0f3558`)

## Addresses / programs

| Role | Vara program (ActorId) | code_id |
|---|---|---|
| Old StreamCore (public `CreateStream` entrypoint) | `0xfbd656f8082749bc4d8949718d539b5affd76f3004857f889d73fba61013cfe4` | `0xd65c7f3d3ca8320d426c8de0fe75aed9102227bc31bfaa70df6aa1bc2155875a` |
| Old vulnerable gVARA SuperToken (native wrapper, holds the VARA) | `0x71de1ef1f4dec1a4fe862aa6c92747c8499bbf1af128625749027392709f4a72` | `0xd275fb3d1c64c7dcbe50fd33dcc12f1aea318c1f190a4f80d5b60635755a26e0` |
| Underlying token passed to old StreamCore (`GetSuperToken(wvara) = 0x71de...`) | `0xf5e9cb1d1e46b0cda6578dd1684b30f281a45dfaa390e4945b7bfc8ab3e27f3d` | `0xb7780e50e655269359f3caa956f49a9abcfba434c88b07936de5cca3657bb6ba` |
| Deployer / admin of old programs | `0x868111d85b4c429dbf5f2d54111c580cd9bc12a53ac377760d89bfe2813e7410` | EOA/account |

The old programs were deployed by the original GrowStreams deployer (`uploadProgram` heights 33902343 and 33763819). `0x71de...` is a native wrapper (`name = "GrowStreams VARA"`, `symbol = "gVARA"`, `decimals = 12`, `is_native_wrapper = true`, `admin = 0x8681...`, `flow_controller_count = 1`). Its only flow controller is the old StreamCore `0xfbd6...` (`IsFlowController(0xfbd6...) = true`).

## Bug

Old SuperToken code `0xd275fb3d...` tracks streaming as a per-account signed `net_flow_rate` without escrowing a buffer or bounding receiver accrual by deposited funds. Its `UpdateFlow(sender, receiver, delta, is_increase)` accepts a controller-authorised rate delta and `BalanceOf(account)` accrues `net_flow_rate * elapsed` without limit (the current repository's SuperToken comments explicitly identify this historical flaw: *"Earlier versions tracked only a per-account signed net_flow_rate, which let a receiver's balance grow without bound ... minted tokens out of nothing (Σ balance_of > total_supply)"*).

The old StreamCore `0xfbd6...` exposes permissionless `CreateStream(receiver, token, flow_rate, initial_deposit)`. For `token = wVARA`, `GetSuperToken(wVARA)` maps to the old SuperToken `0x71de...`. `CreateStream` only checks `initial_deposit >= flow_rate * min_buffer_seconds` (3600) and emits `SuperTokenService.UpdateFlow(sender=caller, receiver, delta=flow_rate, is_increase=true)` to `0x71de...`; no deposit tokens are pulled/checked on this path (a simulation from a zero-balance attacker succeeds). The old SuperToken then lets the attacker-selected receiver accumulate an unbounded gVARA balance, which can be redeemed through `UnwrapNative(amount)` for the contract's real native VARA.

The inflation is already visible on-chain in the live state: at pinned block, `0x71de...` has `total_supply = 75 VARA` but the admin account's `BalanceOf` is `129,868.232 gVARA` (`GetAccountState`: static `848.648`, net flow rate `+8,000,000,000` planck/s, updated at `1781959596`). That balance is **not** backed by supply.

## Exploit path (two attacker-controlled accounts A = sender, B = receiver)

1. **A calls old StreamCore `CreateStream`** with `receiver = B`, `token = wVARA`, `flow_rate = 10^15` base units/s (= 1,000 VARA/s), `initial_deposit = 10^15 * 3600 = 3.6e18` (u128). Current `next_stream_id` is 4; simulation at the pinned block returned id `4` (`hex 0400000000000000`) from attacker A. This call needs no token balance/deposit (the old StreamCore's config token_vault is zero and the wVARA path does not pull funds).
2. Old StreamCore sends `SuperTokenService.UpdateFlow(A, B, 10^15, true)` to `0x71de...`. Simulation of that exact call with `source = 0xfbd6...` returns `Ok` (`00`). A non-controller caller (A) is rejected with `Unauthorized` (`01 30 556e617574686f72697a6564`).
3. After at least one second, B's old-SuperToken balance is `static_B + 10^15 * elapsed >= 1,000 VARA` (phantom gVARA; supply is only 75 VARA). The same real-time accrual is already proven by the live admin balance above.
4. **B calls `UnwrapNative(75_000_000_000_000)`** on `0x71de...`. The program account at the pinned block has `free = 76 VARA`, `frozen = 1 VARA`, so spendable = 75 VARA. Simulation from an account with inflated balance returns `Ok` (`00`); requesting 76 VARA fails `NativeTransferFailed` (only 75 VARA is spendable), and a zero-balance attacker is rejected `InsufficientBalance`.

Result: B receives 75 VARA from the program's free balance; the program is left with only the 1 VARA existential deposit (frozen). No privileged role is needed for A or B. The only role gating in the path is the old StreamCore being the SuperToken's registered controller, and `CreateStream` on that old StreamCore is permissionless.

## Before / after state (pinned block)

| State | Before | After |
|---|---|---|
| `0x71de...` free / frozen VARA | `76.0` / `1.0` (spendable `75.0`) | `1.0` / `1.0` (spendable `0.0`) |
| `0x71de...` total_supply | `75 VARA` | reduced by burn / no longer backed |
| Attacker B gVARA balance | `0` before flow, then unbounded `>= 1,000 VARA` after 1 s | `>= 925 VARA` remaining / or burned on unwrap |
| Attacker B native VARA | `0` | `+75 VARA` minus gas |

## Economics

- Gross extraction: **75 VARA** (`75,000,000,000,000` planck), bounded by `free - frozen` of `0x71de...`.
- Observed VARA price: ~`$0.0003228` (CoinGecko/DefiLlama, 2026-12-24) → gross ≈ **`$0.0242`**.
- Gas: historical `gear.sendMessage` extrinsics with `gasLimit = 50e9` cost ~`0.14236 VARA` each. The two attacker messages (`CreateStream`, `UnwrapNative`) cost ~`0.285 VARA` ≈ `$0.000092`; net ≈ **74.715 VARA ≈ `$0.0241`**. The exploit requires no flash loan, no seed capital, and no locked collateral.
- The absolute USD amount is small, but it is a permissionless positive-net extraction of real native VARA from live deployed code, not an accounting-only issue. The same bug also manifests in the existing admin's unbacked 129,868 gVARA balance.

## Why this is not a false positive

- `0x71de...` is live (`IsPaused = false`) at the pinned block; `0xfbd6...` is live and `GetSuperToken(wVARA)` returns `0x71de...`.
- The old StreamCore `CreateStream` simulation from attacker A succeeds and returns id 4 while `TotalStreams = 3`; only the minimum-buffer check is reachable as a guard (control with `initial_deposit = rate*3600 - 1` panics with `Initial deposit must cover minimum buffer`).
- The old SuperToken accepts `UpdateFlow` only from `0xfbd6...`; the exact payload the StreamCore is built to send is accepted. The non-controller call is rejected.
- `UnwrapNative` is proven against live state: an account with inflated balance can withdraw exactly the program's 75 VARA spendable balance. A zero-balance account cannot.
- Other GrowStreams programs were checked: the newer buffer-aware gVARA at `0x1edcac51...` uses `StartFlow`/`AddFlowBuffer`/buffer escrow and is not this legacy code path. `0x4b67...` (same old code) has `is_native_wrapper = false`, `total_supply = 0` and only 31 VARA of contract balance with no unwrap path; `0x4a97...` (old code, GROW wrapper) has zero GROW balance and only 1 VARA ED.

## Reproduction

Read-only reproduction (no transaction broadcast, no private keys):

```bash
cd research/campaigns/remaining-defi-categories/waves/wave_28/work/growstreams-payments
python3 repro_rpc.py   # writes/reads pinned-block RPC simulations
```

`evidence.json` in the same folder records the pinned block/hash, exact RPC queries, `System.Account` balances, `GetMeta`/`TotalSupply`/`BalanceOf`, `GetSuperToken(wVARA)`, the attacker `CreateStream` simulation, the controller `UpdateFlow` simulation, the `UnwrapNative(75 VARA)` simulation, and all negative controls.

PoC reference: `research/campaigns/remaining-defi-categories/waves/wave_28/work/growstreams-payments/repro_rpc.py:1` (pinned block `38774271`).

## Risks / timing

- **First-mover race:** the vulnerable contract holds only 75 spendable VARA; whoever unwraps first captures it. Any attacker can create a competing flow, so the opportunity is timing-sensitive. Simulated messages are read-only; the parent/executor should execute only if the expected net value is acceptable and after re-checking `0x71de...` free balance and `IsPaused`.
- **Admin action:** admin `0x8681...` can pause or otherwise modify SuperToken/StreamCore state; at the pinned block it is unpaused.
- **Gas/price drift:** gas cost and VARA/USD price are small; re-quote before execution. No cross-chain bridge, oracle, or off-chain component is involved.
