# EX-197 — Risq Protocol `writeUNI` locked-premium JIT — guarded broadcast package

**Verdict: NO-GO (category `no_go`).** See `../REPORT.md` and `../verdict.json`.
This package is complete and auditable, but is **not economically worth broadcasting**:
max local net ≈ $0.64 (x≈114 UNI), all-in from ETH treasury ≈ $0.27 at x≈2.6 UNI,
against a $5 minimum; capital is locked **14 days**.

No key, mnemonic or key-bearing RPC URL is stored in this folder. All secrets come from env.

## Addresses (BSC chainId 56)

| Role | Address |
|---|---|
| Risq UNI Pool (`writeUNI`) | `0x0a985cb13e44184405990c6eD0C717AaEcEd4666` |
| RisqUNIOptions (owner of pool) | `0x602849036425F037eFE22C329b766A4af05c322e` |
| Binance-Peg UNI (18 decimals) | `0xBf5140A22578168FD562DCcF235E5D43A02ce9B1` |
| Expired option holder (option 0) | `0x2f3152b2DFd50EEB76A2e846FFcc30E01ba3F3A1` |

Explorer: https://bscscan.com/address/0x0a985cb13e44184405990c6eD0C717AaEcEd4666

## Files

- `src/RisqJitBroadcast.s.sol` — Foundry script; `ACTION=enter` (approve + `provide(x,1)` + `option.unlock(0)`) or `ACTION=exit` (`withdraw` after 14 days). Reads `PRIVATE_KEY` and `RPC_URL` from env only; refuses wrong chain.
- `run.sh` — default `--dry-run` (no `--broadcast`; uses a synthetic `ATTACKER` funded on the fork for simulation, unsets `PRIVATE_KEY`); broadcast requires `--broadcast`, `CONFIRM_BROADCAST=YES`, `PRIVATE_KEY`, `RPC_URL`.
- `submit.sh` — guarded wrapper; refuses unless `CONFIRM_BROADCAST=YES`.
- `unsigned_txs.json` — unsigned calldata for the 4 steps at x=1 UNI, chainId 56.
- `foundry.toml`, `remappings.txt`, vendored `lib/forge-std/` (unlisted in `verdict.json.files`).

## Exact commands

```bash
cd execution-campaign/reports/EX-197-risq-protocol-writeuni-premium-jit/broadcast

# Dry-run / fork simulation (default; no key needed, no broadcast)
ACTION=enter UNI_AMOUNT=1000000000000000000 RPC_URL="$RPC_URL" ./run.sh --dry-run
# Expected: provided UNI wei 1e18, minted shares 1000e18, unlocked premium 148590471161417012

# Broadcast (only if user explicitly accepts NO-GO economics)
export RPC_URL="<BSC RPC endpoint>"
export PRIVATE_KEY="<private key>"
export CONFIRM_BROADCAST=YES
export ACTION=enter
export UNI_AMOUNT=1000000000000000000
./submit.sh --broadcast

# After 14 days (1209600 seconds after provide):
export ACTION=exit
./submit.sh --broadcast
```

Never put a literal key in a command history or file; `PRIVATE_KEY` is read from env.

## Preflight / abort conditions (enforced in script)

- `block.chainid == 56`.
- `pool.token() == UNI_ACTUAL`, `pool.lockupPeriod() == 1209600`.
- `option.options(0).state == 1 (Active)`, expiration `1635607660 < block.timestamp`, `lockedAmount == 1e18`, `premium == 148590471161417012`.
- `ACTION=enter`: `UNI_AMOUNT > 0`, ≤ 114 UNI (approx $500 at live price); attacker UNI balance ≥ amount; `provide` mints ≥ 1; `option.unlock(0)` must follow provide in the same protected ordering.
- `ACTION=exit`: `lastProvideTimestamp[attacker] + 1209600 <= block.timestamp`; `shares > 0`; `availableBalance() >= 1`.
- Abort if option 0 has already been unlocked by anyone (`state != 1` or `lockedPremium == 0`) — profit is zero.

## Private mempool / ordering

BSC has no Flashbots Protect. Use **bloXroute BSC Private Tx** (`PRIVATE_RPC_URL` env, protected
`eth_sendRawTransaction` to the bloXroute BSC endpoint authenticated via env header secret) or
**48Club validator private submission**; never submit `provide` to the public BSC mempool before
`unlock` is ordered, because any searcher can call the permissionless `option.unlock(0)` and close
the stale-NAV window (profit becomes 0; principal is still recoverable after 14 days).
Recommended ordering: private bundle / back-to-back private txs (`provide` then `unlock`), or a
predeployed helper contract doing both atomically (deployment gas ~> $0.02, larger than profit).
Foundry can send via a private endpoint with:

```bash
# set RPC_URL to the private submission endpoint (e.g. bloXroute BSC protected RPC) for broadcast
PRIVATE_RPC_URL="<bloXroute BSC private endpoint>" \
  RPC_URL="$PRIVATE_RPC_URL" CONFIRM_BROADCAST=YES \
  forge script src/RisqJitBroadcast.s.sol:RisqJitBroadcast --rpc-url "$PRIVATE_RPC_URL" --broadcast -vvv
```

## Expected result / rollback

- x=1 UNI: withdraw `1074295235580708506` wei UNI after 14 d; profit `74295235580708506` wei UNI ≈ $0.325 gross, gas ≈ $0.0097 at 0.05 gwei, net local ≈ $0.316 before round-trip costs.
- All-in ETH-treasury optimum x≈2.6 UNI: net ≈ $0.27 after PCS V2 0.25% fees, ~0.3%+$0.032 bridge each way, 14-day 4% opportunity cost.
- **Rollback/exit**: if `provide` lands but `unlock` fails, call `unlock(0)` yourself or wait/withdraw principal after 14 days (shares still redeem at post-unlock NAV; if someone else unlocked first, your `provide` at post-unlock NAV gives no profit but no principal loss beyond gas/opportunity). If `unlock` executes before your `provide`, do **not** provide — abort and keep UNI.
