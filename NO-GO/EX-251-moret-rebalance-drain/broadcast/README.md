# EX-251 broadcast package — Moret unauthenticated `rebalance()` (Polygon, chain id 137)

**NO-GO audit package kept complete and reproducible.** No private key, mnemonic, or key-bearing URL is stored in any file. Scripts read `PRIVATE_KEY` / `RPC_URL` from env only. Nothing here signs, broadcasts, approves, or transfers funds unless you set the explicit confirmation env and run with your own key.

## Addresses and pin

- Chain: Polygon PoS, chain id **137** (POL gas token).
- Vulnerable perp vault: `0x6585Dbf25CD7A5952B1017F1C5A9081593E34D59` (function `rebalance()` selector `0x7d7c2a1c`).
- USDC.e paid out: `0x2791Bca1f2de4661ED88A30C99A7a9449Aa84174` (6 decimals; note this is bridged USDC.e, not native USDC).
- Option registry/helper read by rebalance: `0xC4fCAc3609cbC0b44Fd65582932006a52e0C2fcf` (`getOption(0)`).
- Oracle unwind: `0x890428f554D69e9a3693a957c576205F35A1553B` (`unwindOption(0)`).
- Arithmetic library: `0xb935ADd053e6239B11CB3EdE728419a9E7233893` (`muldiv` / `ethmul`).
- Fresh pinned fork block: **99926232** (`0x5b1843e560d2b8df554d462141b502b6ffa1854b7b3d3e58e96094e86f9fd22d`, timestamp `1798594884` = **2026-12-30T01:41:24Z**; base fee 250 gwei; RPC gasPrice 275 gwei).
- Live vault state at pin: USDC balance **47,810 raw = $0.047810**, `totalSupply()` **1e18** unchanged, vault runtime 17,995 bytes (sha256 `0x04e20ad9...25b0a`), oracle 20,463 bytes, mathlib 12,533 bytes (all unchanged from dossier).

## Files

| File | Purpose |
|---|---|
| `src/BatchDrain.sol` | Constructor-only drain helper: calls `rebalance()` N times in the contract-creation tx, then transfers all USDC.e received to the deployer (`msg.sender`). No storage/owner/approval. |
| `script/Exploit.s.sol` | Guarded Foundry script; `vm.startBroadcast(pk)` reads `PRIVATE_KEY` from env, deploys `BatchDrain(18)`. |
| `preflight.py` | Read-only chain id / codehash / vault balance / gas guard; no key required. |
| `test/MoretPoC.t.sol` | Fresh fork proof at block 99926232: 18-call constructor drains 44,924 raw USDC (vault 2,886 left), 10-call curve drains 37,763 raw (10,047 left), negative controls on 4 other holders; supply unchanged. |
| `unsigned_tx.json` | Unsigned single contract-creation tx (`to: null`, chainId 137, BatchDrain constructor arg 18 creation bytecode, gasLimit 1,200,000). |
| `run.sh` | Default `--dry-run`: preflight + fork test. `--broadcast` delegates to `submit.sh`. |
| `submit.sh` | Requires `CONFIRM_BROADCAST=YES_BROADCAST_EX-251`, `PRIVATE_KEY`, `RPC_URL`; re-runs preflight then `forge script ... --broadcast`. |
| `foundry.toml` | Build config; `out`/`cache` point to `/tmp/ex251-*` so the report folder stays clean. |
| `lib/forge-std/` | Vendored Foundry dependency (not authored; not listed in `verdict.json`). |

## Exact commands (copy-pasteable)

```bash
cd execution-campaign/reports/EX-251-moret-rebalance-drain/broadcast

# Dry-run (default): read-only preflight + fresh fork proof at pin 99926232; NO key needed.
bash run.sh --dry-run

# Guarded broadcast (NOT RECOMMENDED; NO-GO). Key/confirmation from env only:
export PRIVATE_KEY=<your EOA key, never in a file>
export RPC_URL=<Polygon private/validator RPC or own Bor node>
export CONFIRM_BROADCAST=YES_BROADCAST_EX-251
bash run.sh --broadcast
```

Env vars (names only): `PRIVATE_KEY`, `RPC_URL`, `CONFIRM_BROADCAST`, optional `RPC_URL` override for `preflight.py`, optional `POLYGON_FORK_RPC_URL` for the fork test (default `https://polygon.gateway.tenderly.co`).

## Expected output at pin 99926232

- `preflight.py`: prints block, hash, gasPrice 275,000,000,000 wei, vault USDC raw `47810`, totalSupply `1000000000000000000`, code hashes, `PREFLIGHT OK (...)`, then warns GO threshold $5 is not met.
- `forge test`: 3 passed. `test_fresh_constructor_drain_18`: attacker_gain_raw `44924` ($0.044924), vault_left_raw `2886`; `test_fresh_full_curve`: 10-call payout `37763`, vault left `10047`; `test_negative_control_other_holders`: 4 non-vulnerable holders revert (`>0denom`, `unwind not allowed`, `put expiry in the past` etc.).
- Economics at fresh pin (275 gwei, POL $0.054064, USDC $0.999779):
  - Gross ceiling = entire vault **47,810 raw = $0.047799** (< $5 by 104.6x; even infinite calls cannot reach $5).
  - Optimal foundry batch: constructor N=18, gross 44,924 raw = **$0.044914**, gas 799,826 units = **0.21995215 POL = $0.011891**, net before funding/repatriation **+$0.033023**.
  - Best separate-tx path: 8 calls, net **+$0.016654**; 10 calls net +$0.0149; full 40 calls net negative at 275 gwei.
  - From ETH treasury: Relay min working `ETH 1 -> 137` quote is 0.00005 ETH ($0.077417) -> 0.8532585677 POL ($0.046134; execution fee ~$0.031283); 0.000001 ETH returns `NO_SWAP_ROUTES_FOUND`. Repatriating 0.05 USDC.e to Ethereum via Relay/LiFi/PoS bridge costs more than gross (or falls below minimums); net repatriated value = **$0**.
  - Expected net now (all-in, realizable after funding/repatriation): **$0.00**. Prepared Polygon-funded best case: **+$0.033023** (still < $5).
- Expected tx gas for `unsigned_tx.json`: fork test measured **834,227** gas (constructor N=18 plus test harness); use gasLimit 1,200,000. If run via `forge script`, deploy tx is one contract creation.

## Explorer links

- Vault: https://polygonscan.com/address/0x6585Dbf25CD7A5952B1017F1C5A9081593E34D59
- USDC.e: https://polygonscan.com/token/0x2791Bca1f2de4661ED88A30C99A7a9449Aa84174
- Oracle: https://polygonscan.com/address/0x890428f554D69e9a3693a957c576205F35A1553B
- Registry/option helper: https://polygonscan.com/address/0xC4fCAc3609cbC0b44Fd65582932006a52e0C2fcf
- Arithmetic library: https://polygonscan.com/address/0xb935ADd053e6239B11CB3EdE728419a9E7233893

## Preflight / abort conditions

`preflight.py` aborts if:
- `eth_chainId != 137`;
- any of vault/oracle/mathlib runtime byte length or SHA-256 differs from the pinned values;
- vault USDC balance is 0 (already drained);
- live `gasPrice > 1000 gwei` (extreme gas; also net becomes negative well before that).

It warns (does not abort) if `totalSupply != 1e18` or if vault balance changed; if balance were topped up above ~$5, re-evaluate the economic verdict and recompute the optimal N before any action. The dossier's claim that `rebalance()` has no caller auth is correct, but the vault is nearly empty (~$0.048) and the gross ceiling is 104.6x below the $5 GO floor.

## Private mempool / ordering / copycat

- Polygon PoS uses Bor validators with a public mempool; there is **no permissionless canonical Flashbots Protect / MEV Blocker relay** on Polygon (those are Ethereum mainnet). Use a trusted private/validator RPC or own Bor node via `RPC_URL`; a bloXroute Protect Polygon endpoint (e.g. `https://polygon.rpc.blxrbdn.com`, account/API key required, availability UNVERIFIED) is optional. Submission command is the same `forge script ... --rpc-url "$RPC_URL" --broadcast` from `submit.sh`.
- The transaction is a **single atomic contract creation**; there is no intra-tx state another searcher can interleave. The only race is another caller invoking `rebalance()` first (it is permissionless and public); then your tx still succeeds for the remaining balance or yields ~0, and the constructor treats 0 balance as no transfer (it does not revert on zero balance). Worst case loss is gas (~0.8-0.83M gas = ~$0.012 at pin) with no principal at risk. Because gross is <$0.05 and public, copycats have little incentive; do not use a public mempool for larger values.
- MEV/sandwiching: no DEX swap in the exploit path; USDC.e is transferred directly from vault to attacker/helper. No price impact/slippage on the drain itself. Exiting USDC.e later is a tiny $0.045 trade in a deep pool (price impact negligible) but fixed bridge/exit fees dominate.

## Rollback / exit plan

- If the creation tx reverts (e.g., another actor drained vault to a state where `rebalance` reverts, or code changed): contract creation rolls back atomically; only gas is spent; no approval or funds were committed.
- If the creation tx lands: the helper receives the USDC.e and immediately transfers it to the deployer in the constructor; the helper retains zero USDC and has no owner/withdraw function (no locked value).
- Exit: keep tiny USDC.e dust on Polygon (balance ~$0.045) or swap to POL/USDC; bridging to Ethereum is uneconomic at this size. Do not bridge for profit.
