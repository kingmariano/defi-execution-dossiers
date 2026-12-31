# EX-337 broadcast package — Sushi Furo FuroStream `updateStream` reentrancy

> **VERDICT: NO-GO (category `no_go`). Do not broadcast.**
> The root cause is real and immutable, but **Ethereum was already drained on 2026-10-24**
> (tx1 `0xc8720a…` block 26259538 + tx2 `0xb35660…` block 26259540; 0.570587388434290214 WETH
> stolen). At fresh Ethereum pin **26740537** (`0xc1d96f50…f097f`, 2026-12-30T03:48:35Z),
> `FuroStream` BentoBox WETH shares = **0**, WETH balance = **0**, native = **0**, and
> `streamIds() = 1367` (stream 1366 was the last; no new streams since the exploit).
> Remaining live wrapped-native BentoBox shares across readable chains total **$0.02193
> gross** at live prices (Core 2 WCORE $0.01594, Moonriver 0.04020 WMOVR $0.00450,
> Moonbeam 1 WGLMR $0.00146, BTTC 69 WBTT $0.000027, Fantom 0.00000164 WFTM $0.00000004,
> Optimism 2 wei WETH ~$0). After gas, positive-chain net is **$0.02118** (Core only
> $0.01532); it is ~236× below the $5 floor. All bridge/finality costs exceed the gross,
> Moonbeam/Moonriver migrated to Base (deadline 2026-07-31 passed; RPCs frozen at
> 2026-08-10), BTTC Bridge was discontinued June 2026, and Fantom Opera is legacy/retiring.
> Supplied so the path is auditable/reproducible; broadcast is double-gated and discouraged.

## Target contracts (same FuroStream address on most EVM chains; immutable, no proxy)

| Chain | FuroStream | BentoBox | Wrapped native | Live shares | Pinned block |
|---|---|---|---|---|---|
| Ethereum (1) | `0x4ab2fc6e258a0ca7175d05ff10c5cf798a672cae` | `0xF5BCE5077908a1b7370B9ae04AdC565EBd643966` | WETH `0xC02aaA39b223FE8D0A0e5C4F27eAD9083C756Cc2` | **0** (drained) | 26740537 |
| Core (1116) | `0x33d91116e0370970444B0281AB117e161fEbFcdD` | `0x1400feFD6F9b897970f00Df6237Ff2B8b27Dc82C` | WCORE `0x40375C92d9FAf44d2f9db9Bd9ba41a3317a2404f` | 2.0e18 (2 WCORE) | 41761721 / fork 41762225 |
| Moonbeam (1284) | `0x4ab2fc6e258a0ca7175d05ff10c5cf798a672cae` | `0x80c7dd17b01855a6d2347444a0fcc36136a314de` | WGLMR `0xAcc15dC74880C9944775448304B263D191c6077F` | 1.0e18 (1 WGLMR) | 16796699 (RPC stale 2026-08-10) |
| Moonriver (1285) | `0x4ab2fc6e258a0ca7175d05ff10c5cf798a672cae` | `0x145d82bca93cca2ae057d1c6f26245d1b9522e6f` | WMOVR `0xf50225a84382c74cbdea10b0c176f71fc3de0c4d` | 4.0195751351e16 | 17381654 (RPC stale 2026-08-10) |
| Fantom (250) | `0x4ab2fc6e258a0ca7175d05ff10c5cf798a672cae` | `0xf5bce5077908a1b7370b9ae04adc565ebd643966` | WFTM `0x21be370d5312f44cb42ce377bc9b8a0cef1a4c83` | 1.0000004e17 (0.00000164 WFTM) | 124561596 |
| BTTC (199) | `0x3DB923FBaB372ab8c796Fef9bb8341CdB37cB9eC` | `0x8dacffa7f69ce572992132697252e16254225d38` | WBTT `0x23181f21dea5936e24163ffaba4ea3b316b57f3c` | 69.0e18 (69 WBTT) | 77258214 |
| Optimism (10) | `0x4ab2fc6e258a0ca7175d05ff10c5cf798a672cae` | `0xc35dadb65012ec5796536bd9864ed8773abc74c4` | WETH `0x4200000000000000000000000000000000000006` | 2 wei | 161500967 |

Other readable chains (Polygon, BSC, Avalanche, Arbitrum, Gnosis, Harmony, HAQQ) have
**0** FuroStream wrapped-native shares at their fresh pins (see `evidence/fresh_multichain_state.json`,
`fresh_harmony_state.json`). `FuroVesting` is not affected by this path (its `stopVesting`
uses a memory copy + delete-before-transfer; no updateStream equivalent).

Explorer examples: https://etherscan.io/address/0x4ab2fc6e258a0ca7175d05ff10c5cf798a672cae ·
https://scan.coredao.org/address/0x33d91116e0370970444B0281AB117e161fEbFcdD

## Files

- `foundry.toml` — standalone config (solc 0.8.20, optimizer, fs read-write for prepare state).
- `src/FuroExploit.sol` — `MaliciousToken` (re-enters `onDeposit()` during `transferFrom`)
  + `FuroExploit`: `prepare(shares)` does BentoBox approval, `createStream` with malicious
  token, arms hook, `updateStream(streamId, shares, 0, false)` → callback `cancelStream`
  deletes stream → updateStream resumes leaving `token=0`, `depositedShares=shares`,
  `startTime=now`, `endTime=0`; `execute(shares, payout)` calls `withdrawFromStream` in a
  later block, which withdraws via BentoBox `address(0)` → wrapped native and sends native
  to payout.
- `script/Attack.s.sol` — no-forge-std script. `DRY_RUN=1` forks `RPC_URL` (optional
  `FORK_BLOCK`), deploys/prepare/warps next block/executes on a local fork and asserts
  FuroStream shares drain to 0 and payout receives the unwrapped native. `DRY_RUN=0`
  `PHASE=prepare` uses `vm.startBroadcast(PRIVATE_KEY)`, writes `STATE_FILE` JSON;
  `PHASE=execute` reads `EXPLOIT_ADDRESS`/`STREAM_ID`/`SHARES` env and broadcasts the
  second tx to the signer payout. Chain is selected by `TARGET_CHAIN`.
- `test/FuroFork.t.sol` — vendored forge-std fork test proving actual-deployed drains at
  Core block 41762225 (2 WCORE) and Moonbeam block 16796699 (1 WGLMR); run log in
  `evidence/fork_poc_fresh.log`.
- `run.sh` — guarded runner; default `--dry-run` (fork simulation, no key); `status`
  read-only; `--broadcast` double-gated and executes prepare → wait next timestamp block →
  execute.
- `submit.sh` — wrapper for `run.sh --broadcast` with identical gates.
- `unsigned_tx.json` — unsigned two-phase calldata/deployment template (no key/signature).
- `lib/forge-std/` — vendored test dependency (unlisted, allowed).

## Environment variables (names only)

| Variable | Required | Meaning |
|---|---|---|
| `RPC_URL` | status/dry-run | Target-chain RPC matching `TARGET_CHAIN` |
| `TARGET_CHAIN` | optional | `ethereum|core|moonbeam|moonriver|fantom|bttc|optimism` (default `core`) |
| `FORK_BLOCK` | optional | Exact block pin for `--dry-run` (default latest) |
| `PRIVATE_KEY` | `--broadcast` only | Signer key from env only; must be unset for `--dry-run` |
| `PRIVATE_RPC_URL` | `--broadcast` only | Own/private target-chain RPC (chain id checked) |
| `CONFIRM_BROADCAST` | `--broadcast` only | Must equal `YES_I_UNDERSTAND` |
| `ACKNOWLEDGE_NO_GO` | `--broadcast` only | Must equal `YES_I_UNDERSTAND_NET_0_02_USD` |

No key, mnemonic, or key-bearing RPC URL is stored in this package.

## Exact commands

```sh
cd execution-campaign/reports/EX-337-sushi-furo-reentrancy/broadcast
export TARGET_CHAIN="core"                    # or moonbeam/moonriver/fantom/bttc/optimism/ethereum
export RPC_URL="<target-chain-rpc>"           # env name only
./run.sh status                               # read-only preflight, no key
./run.sh --dry-run                            # local fork simulation, no key, no broadcast

# Optional standalone fork test (actual deployed BentoBox/FuroStream; no broadcast):
forge test -vv --match-test 'test_fork_(moonbeam|core)'

# NOT RECOMMENDED (NO-GO; double-gated, two tx: prepare then execute in next timestamp block):
export PRIVATE_KEY="<signer-key-in-env>"
export PRIVATE_RPC_URL="<own-private-target-rpc-env>"
export CONFIRM_BROADCAST="YES_I_UNDERSTAND"
export ACKNOWLEDGE_NO_GO="YES_I_UNDERSTAND_NET_0_02_USD"
./run.sh --broadcast
```

## Expected output (Core dry-run at block 41763739)

```
EX-337 preflight (NO-GO): chain=core (1116) block=41763739 FuroStream=0x33d91116e0370970444B0281AB117e161fEbFcdD
  codehash=0xefa0af19ec839db3be64513b2676781287457e9346971fe187fecf1882068979 wrapped=0x40375C92d9FAf44d2f9db9Bd9ba41a3317a2404f shares=2000000000000000000 expectedShares=2000000000000000000
DRY-RUN local fork simulation only (no broadcast).
...
emit AttackDryRun(chain: "core", actor: 0x...Beef01, exploit: FuroExploit: [0x...], shares: 2000000000000000000, furoSharesBefore: 2000000000000000000, furoSharesAfter: 0, payoutDelta: 2000000000000000000, dryRun: true)
Script ran successfully.
```

## Preflight checks and abort conditions

1. `RPC_URL` unset or chain id ≠ configured `TARGET_CHAIN` id.
2. FuroStream `keccak256(code)` ≠ pinned codehash for that chain (fixed/replaced deployment).
3. Live `BentoBox.balanceOf(WRAPPED_NATIVE, FuroStream)` ≠ pinned `expectedShares`
   (state changed, e.g. new victim deposits — re-derive economics and caps before proceeding).
4. Live shares == 0 (already drained).
5. `PRIVATE_KEY` set during `--dry-run`.
6. `--broadcast` without `CONFIRM_BROADCAST=YES_I_UNDERSTAND`,
   `ACKNOWLEDGE_NO_GO=YES_I_UNDERSTAND_NET_0_02_USD`, `PRIVATE_KEY`, or `PRIVATE_RPC_URL`;
   or private RPC chain id mismatch.
7. `execute` before a block with `timestamp > startTime` reverts (`block.timestamp <= startTime`
   branch gives recipientBalance=0); `run.sh --broadcast` polls for a later block/timestamp.
8. Signer lacks native gas; exploit code missing; streamId/state file missing.

## Economics / cross-chain (ETH treasury)

| Chain | Gross USD | Gas cost USD (1.28–1.29M gas) | Net on-chain USD |
|---|---:|---:|---:|
| Core | $0.015943 | $0.000619 (1,293,166 × 60 gwei WCORE) | **$0.015325** |
| Moonriver | $0.004500 | $0.000045 | $0.004455 |
| Moonbeam | $0.001460 | $0.000059 | $0.001401 |
| BTTC | $0.000027 | $0.000253 | −$0.000226 |
| Fantom | $0.00000004 | $0.000033 | −$0.000033 |
| Optimism | ~$0 | ~$0.00206 (L2 gas; L1 data extra) | negative |
| **Total positive chains** | **$0.021930** | **$0.000722** | **$0.021181** |
| Ethereum | $0 (shares=0) | — | $0 |

- **ETH → target:** Core Bridge (`bridge.coredao.org`, LayerZero) with Ethereum
  `OriginalTokenBridge 0x52e75d318cfb31f9a2edfa2dfee26b161255b233` (supports WETH/USDC/USDT/WBTC;
  source gas + LayerZero fee; wrap/swap to CORE) or CEX; Optimism native OP Standard Bridge
  (7-day withdrawal delay) or Relay/Across (live API supports Optimism); Moonbeam/Moonriver
  migrated GLMR/MOVR 1:1 to Base ERC-20s (`GLMR 0xB3846fD356c2149ee8D30b0449088Dc74e265459`,
  `MOVR 0x43fEB74608334DDa8c1a6500D185cFC3Ea962B83`) with migration bridge deadline
  2026-07-31 passed and RPCs stale; Fantom legacy → Squid/Axelar or deprecated Stargate V1;
  BTTC Bridge discontinued June 2026 (CEX fallback only); Ethereum is native.
- **Target → ETH:** reverse routes; all fixed/L1/finality costs exceed $0.0219 gross, and
  legacy chains have no reliable official exit. Net repatriated to ETH treasury **$0**.
- **Gas tokens:** each exploit needs the target native gas token. From ETH treasury, a
  bridge minimum/fee (>$1) exceeds the entire extractable value; on-chain gas-only minimum
  is ~0.0776 CORE ($0.00062) for the best chain (Core).
- **Flashloan:** unnecessary / non-atomic impossible — zero principal required (only gas +
  self-deployed malicious token). `prepare` sets `startTime=block.timestamp` and `withdraw`
  requires `block.timestamp > startTime` in a later block, so no atomic flashloan can span
  both tx. Aave V3 Ethereum WETH aToken `0x4d5F47FA6A74757f35C14fD3a6Ef8E3C9BC514E8` holds
  2,329,835.92 WETH, but FuroStream's BentoBox shares are internal accounting, not an ERC20,
  and borrowing WETH cannot create FuroStream shares; LP/receipt/PT/collateral loops do not
  apply.

## Private mempool / ordering

Core has no canonical Flashbots Protect default; use your own Core node or a private/
validator/aggregator RPC (`PRIVATE_RPC_URL`; e.g. NodeReal/bloXroute/validator routes where
available). Optimism can use the sequencer / Flashbots Protect / MEV Blocker. Ethereum can
use Flashbots Protect (`REDACTED`) or MEV Blocker. Command:

```sh
CONFIRM_BROADCAST=YES_I_UNDERSTAND \
ACKNOWLEDGE_NO_GO=YES_I_UNDERSTAND_NET_0_02_USD \
PRIVATE_KEY="$PRIVATE_KEY" PRIVATE_RPC_URL="$PRIVATE_RPC_URL" TARGET_CHAIN="core" \
./run.sh --broadcast
```

The exploit is two non-atomic transactions (prepare + later-block withdraw). The second tx
can only withdraw the attacker's own stream (ownerOf = exploit contract), so a copycat cannot
redirect it, but a competing searcher could run their own exploit first and steal the public
FuroStream shares. Worst-case loss is gas only (Core ~0.078 CORE ≈ $0.00062; total positive
chains < $0.001 on-chain). No principal is locked.

## Rollback / exit plan

- If `prepare` fails: gas lost, no stream value moved; retry.
- If `prepare` succeeds and `execute` fails (e.g. same block/timestamp, RPC error): the
  prepared exploit contract/stream is harmless (only holds malicious-token shares); wait a
  later block/timestamp and rerun `PHASE=execute` using the saved `state.<chain>.<ts>.json`
  (`EXPLOIT_ADDRESS`, `STREAM_ID`, `SHARES`). Gas is the only loss.
- If `execute` lands: unwrapped native (WETH/WCORE/WGLMR/WMOVR/WFTM/WBTT) is sent directly to
  the signer payout EOA; no approval/allowance remains. FuroStream wrapped-native shares go to
  0 and WETH-stream obligations on that chain become unbacked (same as historical Ethereum
  exploit). Exit via target DEX/CEX is uneconomic for $0.015 or less; do not bridge.
