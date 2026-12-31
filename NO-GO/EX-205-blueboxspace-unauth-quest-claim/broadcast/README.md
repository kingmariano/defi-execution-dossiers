# EX-205 BlueBoxSpace — broadcast package (NO-GO)

**Do not broadcast for profit.** Live net is **~+$0.000737** (0.001704 KUB) after fee + gas at block 38,168,446; this is 6,000x below the $5 threshold. This package exists for auditability/reproduction of the unauthenticated legacy `claimQuestReward` path.

## Addresses / chain
- Chain: **Bitkub (KUB) mainnet**, chain id **96** (legacy gas, no EIP-1559).
- Vulnerable contract: `0x69b12B2A719bD665d68f7c5a04d8399ABD682184` (`Bluebox_Quest_Claim` v1).
- Treasury: `0x9c20b110dE2eDB194Af998f147662d6bdc237003`.
- Active quest id: `1767860296035` (pool 0.01 KUB).
- Explorer: https://kubscan.com/address/0x69b12B2A719bD665d68f7c5a04d8399ABD682184 (tx links: `https://kubscan.com/tx/<hash>`).

## Files
- `script/Claim.s.sol` — Foundry script; reads `PRIVATE_KEY` and `CONFIRM_BROADCAST` from env. Without `CONFIRM_BROADCAST=EX-205-CLAIM` it runs a local-only simulation (`vm.deal` + call, no `startBroadcast`).
- `foundry.toml` — solc 0.8.20, `evm_version = "paris"` (KUB rejects PUSH0; legacy txs).
- `unsigned_tx.json` — unsigned legacy tx parameters (fill `FROM_ADDRESS` / `NONCE`, sign locally).
- `run.sh` — **default dry-run** (`forge script` without `--broadcast`).
- `submit.sh` — guarded broadcast wrapper; refuses unless `CONFIRM_BROADCAST=EX-205-CLAIM` and `PRIVATE_KEY` are exported.

## Commands
```bash
# Dry-run only (no key required, no broadcast)
./run.sh

# Broadcast ONLY if you explicitly accept a sub-cent result:
export RPC_URL="https://rpc.bitkubchain.io"   # or use env name from your .env
export PRIVATE_KEY="<your key in env, never in a file>"
export CONFIRM_BROADCAST="EX-205-CLAIM"
./submit.sh
```
`PRIVATE_KEY` is read into the script through `vm.envUint("PRIVATE_KEY")`; it is never printed or written to disk. No key-bearing RPC URL is embedded.

## Expected result at pinned state
- Preconditions: `paused() == false`, `getQuestPoolBalance(1767860296035) == 10000000000000000` (0.01 KUB), caller unclaimed.
- Tx: `claimQuestReward{value: 0.001 KUB}(1767860296035, 0.01 KUB)`.
- Gas: ~239,587 estimate / 243,189 fork execution at 30 gwei → 0.00718761–0.00729567 KUB.
- Accounting: receive 0.01 KUB − 0.001 KUB fee − gas → **+0.00170433 KUB ≈ +$0.000737** at KUB $0.432297 (fork actual); no contract/token collateral, single tx.
- Post-state: contract 0.016666666666666668 → 0.007000000000000002 KUB; treasury +0.000666666666666666 KUB; pool → 0; caller marked claimed.

## Abort / preflight conditions
- Chain id != 96; contract paused; pool < 0.01 KUB; caller already claimed.
- Gas price above **37.0 gwei** flips net negative (break-even `0.009 KUB / 243,189 gas`).
- Any attempt to move/repatriate KUB via KUB Bridge/CEX costs more than the gross 0.01 KUB (~$0.0043).

## Private mempool / ordering
- No known Flashbots-style private relay or MEV-protected RPC verified for Bitkub chain 96. Submission is via public/direct RPC.
- A copycat seeing the calldata can call `claimQuestReward` for the same quest first and take the 0.01 KUB; attacker's tx then reverts `InsufficientRewardPool` (`0x3270436b`). Mitigation: direct-to-node/low latency or don't run at all (loss capped at 0.01 KUB ≈ $0.0043).
- A safer submission is from a self-hosted Bitkub node / direct RPC rather than a third-party public endpoint; no private relay exists to our knowledge.

## Rollback / exit
- Single atomic call; if it reverts nothing is lost except gas. After success KUB is native in the sender wallet; there is no token approval or lock. Repatriation is uneconomic at this size.

## Evidence
See `../evidence/live_state_rpc.json`, `../evidence/fork_run.log`, `../evidence/calculations.json`, `../evidence/market_providers_routes_raw.json`.
