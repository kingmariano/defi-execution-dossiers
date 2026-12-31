# EX-14 Fomo3D — guarded broadcast package (NO-GO at live state)

**Verdict: NO-GO · Category: `no_go`.** Bug is live (Long `0xA621…`, Ethereum mainnet): `withdraw()` runs `endRound()` when `now > round.end && !ended && plyr != 0`, paying the last key buyer 48% of pot (+25% gen / own 43% gen). But the live pot at pinned block 26,682,522 is only **0.001359138010498782 ETH** (round 174 expired, `plyr=0`), not the dossier's 0.013565 ETH. Fork PoC at block 26,682,522: buy 0.00008 ETH → wait 30s → `withdraw()` → **gain 0.000971682747664109 ETH = $1.44 gross; after gas ≈ $1.34 net** (at ETH $1479.43, basefee 0.0801 gwei). Guaranteeing the last-buyer window for 30s needs ~2 full mainnet slots: 2 × 60M gas × 0.080086986 gwei = **0.0096104 ETH ≈ $14.22**, making net **−$12.88**. Even with zero stuffing cost the best case is $1.44 < $5 → NO-GO.

## Files
- `Exploit.s.sol` — Foundry script reading `PRIVATE_KEY` from env and calling `vm.startBroadcast(pk)`; phases `BUY` and `WITHDRAW`; checks chain id 1, guard conditions, and emits a `NO-GO` sub-$5 warning (broadcast blocked unless `ACK_BELOW_5USD=yes`).
- `run.sh` — guarded runner; **default `--dry-run`** (no broadcast), chain-id check, preflight reads, confirmation env gates.
- `submit.sh` — guarded `cast` call/estimate helper; default dry-run; optional `SIGNED_TX` publish path after guards.
- `unsigned_tx.json` — unsigned tx templates/calldata for `buyXaddr(0,1)` (value 0.00008 ETH) and `withdraw()`; no sender/nonce/signature.
- `foundry.toml` — solc auto/optimizer config.

## Env vars (names only — never commit values)
- `RPC_URL` — Ethereum mainnet RPC (chain id **1**).
- `PRIVATE_KEY` — sender key via env only.
- `PHASE` — `BUY` (default) or `WITHDRAW`.
- `CONFIRM_EXECUTE=yes` — required for `--broadcast`.
- `ACK_BELOW_5USD=yes` — **NO-GO guard override** required for `--broadcast` (expected net < $5).

## Addresses
- FoMo3D Long Official: `0xA62142888ABa8370742bE823c1782D17A0389Da1` (verified v0.4.24; runtime size 21,488 bytes; code hash `0xe588f83d8349f89ec605d5a725f2a693158a8c7eb82b3dec0478465a3b4aeaba`)
- FoMo3D Soon: `0x4e8ecF79AdE5e2C49B9e30D795517A81e0Bf00B8` (ended; sibling)
- FoMo3D Fast: `0xF9bA0955b0509AC6138908cCc50d5Bd296E48D7D` (ended; sibling)
- PlayerBook: `0xD60d353610D9a5Ca478769D371b53CEfAA7B6E4c`

## Exact commands
```bash
cd execution-campaign/reports/EX-14-fomo3d-blockstuffing/broadcast
export RPC_URL="<Ethereum mainnet RPC>"   # chain id must be 1
export PRIVATE_KEY="<your key>"            # env only

# 1) DRY-RUN buy (no tx sent; simulation only; sender needs >= 0.00008 ETH + gas)
PHASE=BUY ./run.sh --dry-run

# 2) LIVE (NOT RECOMMENDED — NO-GO): requires both gates
CONFIRM_EXECUTE=yes ACK_BELOW_5USD=yes PHASE=BUY ./run.sh --broadcast
# WAIT >= 31 seconds / at least 2-3 blocks for round expiry, no competing buy; then:
CONFIRM_EXECUTE=yes ACK_BELOW_5USD=yes PHASE=WITHDRAW ./run.sh --broadcast
```
Alternative direct helper:
```bash
PHASE=BUY ./submit.sh --dry-run
CONFIRM_EXECUTE=yes ACK_BELOW_5USD=yes PHASE=BUY ./submit.sh --broadcast
CONFIRM_EXECUTE=yes ACK_BELOW_5USD=yes PHASE=WITHDRAW ./submit.sh --broadcast
```

## Expected output / preflight
Preflight prints chain id, `rID=174`, round tuple (`plyr=0`, `end=1797864707`, `ended=false`, `pot=1359138010498782`), 1-key cost (`75000000000000` wei). Dry-run `Exploit.s.sol` emits `Preflight` with `estGain≈971682747664109` wei and `estNetUsdCents≈134`; because <500 it emits `GuardWarning` and, in `--broadcast` mode, **reverts unless `ACK_BELOW_5USD=yes`**. A dry-run `WITHDRAW` before step 1 / before expiry reverts (no earnings). Evidence at block 26,682,522: `evidence/fork_live_test.log`.

## Abort conditions (hard)
1. Chain id ≠ 1.
2. Missing `RPC_URL`/`PRIVATE_KEY`; missing `CONFIRM_EXECUTE=yes` or `ACK_BELOW_5USD=yes` for `--broadcast`.
3. Round not expired (`block.timestamp <= end`), already ended, or `plyr != 0` (a leader already exists; a new buy extends timer instead of starting a fresh 30s leader window).
4. `iWantXKeys(1e18)` > `0.00008 ETH` (price changed above modeled minimum) or cost == 0.
5. Net expected < $5 (script guard; requires `ACK_BELOW_5USD=yes` to override — the dossier is NO-GO).
6. `withdraw` dry-run reverts or shows zero/insufficient gain; any competitor buy in the 30s window changes `plyr`/extends `end` → abort, do not chase.
7. Pot state changed from pinned `0.001359138010498782 ETH` (re-read before action).

## Explorer links
- Etherscan: `https://etherscan.io/address/0xA62142888ABa8370742bE823c1782D17A0389Da1`
- Etherscan Soon: `https://etherscan.io/address/0x4e8ecF79AdE5e2C49B9e30D795517A81e0Bf00B8`
- Etherscan Fast: `https://etherscan.io/address/0xF9bA0955b0509AC6138908cCc50d5Bd296E48D7D`

## Cross-chain funding / repatriation
Target and treasury are both **Ethereum mainnet**; no bridge is required in either direction. Gas and stake are native ETH; proceeds are native ETH (sent to `plyr_[pID].addr` via `transfer` in `withdraw()`). No token acquisition, bridge fee, or repatriation cost. Buy ETH on Ethereum/CEX if needed.

## Private mempool / MEV route (Ethereum)
Public mempool submission is trivially front-runnable: any observer can buy ≥1 key (cost ~0.00008 ETH), become leader, and add 30s. Use a private route:
- **Flashbots Protect RPC** (`REDACTED`) or **MEV Blocker** (`https://rpc.mevblocker.io`) as `RPC_URL` for private single tx; or
- **Private bundle** via Flashbots Relay (`https://relay.flashbots.net`) / Titan / bloXroute builders using `eth_sendBundle`; example (signed raw txs required, never put keys in files):
```bash
cast rpc eth_sendBundle '{"txs":["0x<signed_buy>","0x<signed_withdraw>"],"blockNumber":"0x..."}' --rpc-url "$FLASHBOTS_RELAY_RPC"
```
A private bundle can order buy→wait? Two txs must be in different blocks because of 30s timer; bundle can place buy at target block and cannot prevent later blocks from buying unless blocks are stuffed/builder-ordered. Copycat/front-run: a searcher sees a public buy instantly and can buy 1 key for the same ~0.00008 ETH; with 30s/2–3 slots and six-figure gas cost to stuff, no positive 51% strategy at current $1.34 pot.

## Rollback / failure plan
- If buy lands and no competitor buys: after ≥30s (prefer +35s) call `withdraw()`; if `withdraw` fails/reverts (e.g., someone bought and extended timer), wait until new expiry if you are still leader; otherwise stop — stake lost is 0.00008 ETH + gas (~$0.22).
- If a competitor buys during the 30s window: you are no longer `plyr`; do **not** buy again chasing the pot (each buy extends 30s and favorite shifts); abandon (max loss ~$0.22, or up to ~$14.44 if you already started full-block stuffing).
- No bridge/token rollback needed; everything is native ETH on mainnet.
