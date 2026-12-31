# EX-256 — SuiDollar Basis leaked NAVI AccountCap claim (Sui mainnet)

**Verdict: GO — executable_within_budget.** Gas-only claim of **84.694332195 vSUI**
(stored tables 84.694332162 vSUI; live simulation at checkpoint 361442156 projected
84.694332195 vSUI, +33 raw via live index update). Expected net **~$49.67** after
swap/exit/bridge/gas.

> This package does not contain keys and never broadcasts by default. Read-only
> simulation is the default mode. Broadcast requires explicit env confirmations.

## What this does

Single atomic Sui PTB:

1. `0x13f41b997e6da86c71a4d68f489b017a3148e7b87124d7ac745108e7162d7efb::suidollar::get_account_cap(&MyStruct 0x3481…)`
   returns `&AccountCap` (public unauthenticated getter in SuiDollar v2 package).
2. `0xb3e30ea20b048e468ec403bce5ae63769d7b3b3ff81dbed8e4a813167bbc0089::incentive_v3::claim_reward_with_account_cap<CERT>`
   (latest NAVI v27 package) with the three active CERT rules:
   - `0xae82946d…ab9da` (USDC supply, 8,131 raw)
   - `0xcff23ed9…8318d` (USDC borrow, 7,148,344 raw)
   - `0xd483f186…07e5a` (SUI supply, 84,687,175,687 raw)
3. `0x2::coin::from_balance<CERT>` then `TransferObjects` the resulting `Coin<CERT>` to the sender.

**Important:** call the latest NAVI package ID `0xb3e30ea20b048e468ec403bce5ae63769d7b3b3ff81dbed8e4a813167bbc0089`
(v27). Calling the type-origin package `0x81c408…` (v22) aborts
`version::pre_check_version` code `1400`. Pool key strings must be exact Move type
strings without `0x` (`dba346…::usdc::USDC`, zero-padded `000…0002::sui::SUI`).

## Files

- `claim.mjs` — builds and simulates the exact PTB; signs/broadcasts only with explicit env flags.
- `run.sh` — installs `@mysten/sui@3.2.0` into `${TMPDIR:-/tmp}/ex256-suidollar-sdk` (never into this folder) and runs dry-run by default.
- `submit.sh` — guarded wrapper; refuses unless `EXPLICIT_BROADCAST=YES`, `CONFIRM_EX_256=YES`, and `SUI_PRIVATE_KEY` are set in env.
- `unsigned_ptb.json` — unsigned PTB manifest (objects, commands, type arguments, rule IDs).
- `package.json` — pinned SDK dependency.

## One-time setup (no secrets in files)

```bash
export SUI_GRAPHQL_URL="https://graphql.mainnet.sui.io/graphql"   # optional; default is public GraphQL
chmod +x run.sh submit.sh
```

For a wallet-accurate dry-run (optional, key is read-only and never printed):

```bash
export SUI_SENDER_ADDRESS="0x<your-sui-address>"   # OR export SUI_PRIVATE_KEY="suiprivkey1..." (dry-run only reads it)
./run.sh
```

Default no-env dry-run uses a public placeholder sender for simulation; it still
proves the PTB succeeds and returns the reward amount.

## Expected dry-run output

```
mode=DRY-RUN sender=0x... graphql=https://graphql.mainnet.sui.io/graphql
simulation status=SUCCESS claimed_raw=84694332195 claimed_vSUI=84.694332195 net_gas_MIST=7922002
[dry-run] No transaction signed or broadcast. ...
```

Expected gas: `computationCost=100000`, `storageCost=175826000`,
`storageRebate=168003998`, non-refundable `16802`; **net 7,922,002 MIST = 0.007922002 SUI** (~$0.0044).

## Live addresses (Sui mainnet)

| Role | Address / value |
|---|---|
| SuiDollar v2 package (`suidollar`, `suidollar_navi_incentive_v3`) | `0x13f41b997e6da86c71a4d68f489b017a3148e7b87124d7ac745108e7162d7efb` |
| SuiDollar original package | `0xe8087c2b86351ce15e8d72e83a39c5772c0b1d054015ae9671305e686cef5034` |
| Latest NAVI lending_core package (v27) | `0xb3e30ea20b048e468ec403bce5ae63769d7b3b3ff81dbed8e4a813167bbc0089` |
| Shared `MyStruct` (holds NAVI AccountCap) | `0x34817dc91fa3a32500a4e461fb71f5b6c095417cba3d19ec00de0cf79e14eee2` |
| NAVI AccountCap id/owner | `0x70b4dc08a774a57f7b3f67a66f05fdd6720519e1086f9a846f274a74ff5a28f6` |
| NAVI `Incentive` v3 | `0x62982dad27fb10bb314b3384d5de8d2ac2d72ab2dbeae5d801dbdb9efa816c80` |
| NAVI `Storage` | `0xbb4e2f4b6205c2e2a2db47aeb4f830796ec7c005f88537ee775986639bc442fe` |
| CERT `RewardFund` | `0x7093cf7549d5e5b35bfde2177223d1050f71655c7f676a5e610ee70eb4d93b5c` (388,823.465… vSUI) |
| Clock | `0x0000000000000000000000000000000000000000000000000000000000000006` |
| CERT/vSUI type | `0x549e8b69270defbfafd4f94e17ec44cdbdd99820b33bda2278dea3b9a32d3f55::cert::CERT` |
| Cetus vSUI/SUI pool (exit) | `0x6c545e78638c8c1db7a48b282bb8ca79da107993fcb185f75cedc1f5adb2f535` |
| Cetus USDC/SUI pool (exit to USDC) | `0x51e883ba7c0b566a26cbc8a94cd33eb0abd418a77cc1e60ad22fd9b1f29cd2ab` |

All four `Treasury<…>` objects are zero (`0/0`), so the only remaining value is
this leaked-captivity reward claim.

## Preflight / abort conditions (checked by script)

- Abort if any of `get_account_cap`, `get_balance`, `get_fee_balance` is no longer PUBLIC.
- Abort if `RewardFund<CERT>` balance < expected claim (84.694 vSUI).
- Abort if simulation fails, or `RewardClaimed.total_claimed` is materially below
  84,694,332,195 raw (already claimed / rules removed / RewardFund drained).
- Abort if sender has insufficient SUI for gas (~0.2 SUI gas coin; net spend ~0.008 SUI).
- Abort if `EXPLICIT_BROADCAST`/`CONFIRM_EX_256`/`SUI_PRIVATE_KEY` are not all set when
  broadcasting.

## Broadcast (only when you explicitly choose to)

```bash
export SUI_PRIVATE_KEY="suiprivkey1..."            # never echo, paste, or save this value
export EXPLICIT_BROADCAST=YES
export CONFIRM_EX_256=YES
./submit.sh
```

The script simulates first, then signs and executes the same PTB via Sui GraphQL
`executeTransaction`. It prints only the digest and status, never the key.

Expected explorer link: `https://suiscan.xyz/mainnet/tx/<DIGEST>`

## Private mempool / front-running

Sui has **no public mempool and no Flashbots-style private relay**. Transactions are
sent to validators/consensus directly. Anyone can submit the same permissionless
`get_account_cap → claim_reward_with_account_cap` PTB using the same shared
`MyStruct`, and the returned Balance is paid to whoever sends the PTB, so a copycat
who sees your transaction before finality steals the entire ~$49.67. Mitigation:
submit one atomic PTB directly through your own/low-latency fullnode gRPC/GraphQL
endpoint, do not share unsigned tx bytes, and monitor the reward tables. No split
transactions: all four commands must be in one PTB.

## Exit / repatriation plan

1. After claim, wallet holds `Coin<CERT>` ≈ 84.694 vSUI.
2. Swap vSUI → SUI in Cetus vSUI/SUI pool `0x6c545e78…f535` (0.01% fee; live CLMM
   exact out at pin for claim amount = 90.712478535 SUI). Split with Ferra pool
   `0xa10aa449…b98a` if desired.
3. Swap SUI → native USDC in Cetus USDC/SUI pool `0x51e883…d2ab` (0.05% fee; ~$49.85).
4. Bridge native USDC Sui → Ethereum via Circle CCTP V2 **standard** transfer
   (domain 8 → domain 0): Sui `TokenMessengerMinterV2` package
   `0xeb14978abfe93a37c5d5bf86a0623b923553a5f0e794daac7724f1e2fdbfb830`
   (`deposit_for_burn` with `StablecoinHandler` `0x185ed207…b22bf` / `CctpExtensions`
   `0x194c5936…3597d`), wait for Circle Iris attestation (`GET /v2/messages/8?transactionHash=<digest>`),
   then submit to Ethereum `MessageTransmitterV2` `0x81D40F21F12A8F0E3252Bccb954D722d4c464B64`.
   CCTP standard transfer has no protocol fee; time ~15–30 min; Ethereum mint gas
   ~$0.03–0.10 at 0.07–0.1 gwei.
   Fallback: Wormhole Portal / Stargate / CEX (Coinbase/Binance) sell SUI or USDC.
5. Funding gas from Ethereum treasury: swap a few USD ETH→USDC on Ethereum, CCTP
   USDC Ethereum domain 0 → Sui domain 8 using Ethereum `TokenMessengerV2`
   `0x28B5a0e9C621a5BAAdA536219b3a228C8168cf5d`; receive on Sui and swap ~$1 USDC→SUI
   for gas. Peak working capital ~$5.

## Rollback / failure handling

- The claim is one atomic PTB: if any command aborts, no state changes and no reward is
  claimed; gas spent is at most the failed-tx fee (small).
- There is no revert after success. If the transaction lands and a copycat already
  claimed between simulation and execution, the second claim returns 0 (or the tx
  reverts); check the `RewardClaimed` event. The script checks the simulated amount
  and aborts before broadcast if it is already drained.
- If the CETUS swap or bridge fails, the vSUI/SUI/USDC remains in your wallet; retry
  with an alternate pool/aggregator/CCTP relayer. Never send a second claim.
- Do not broadcast if simulation no longer returns ~84.694 vSUI.

## Evidence

See `../evidence/` (`sui_claim_simulation.json`, `sui_live_pinned.json`,
`navi_all_rules_scan.json`, `calculations.json`, `market_prices.json`).
