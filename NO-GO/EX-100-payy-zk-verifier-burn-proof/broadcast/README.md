# EX-100 broadcast package — Payy ZK verifier burn-proof (Ethereum mainnet, chain id 1)

> **Verdict: NO-GO · Category `no_go` (confidence HIGH).**
> The deployed verifier is unsound (historical Sep-24-2026 exploit paid 1,918,792.198148 USDC direct), and
> the production bridge still holds **710.762302 USDC** at fresh pin 26,702,791, but **`verifyRollup` is
> `onlyProver`** (`require(provers[msg.sender] == 1, "You are not a prover")`) and requires a validator
> signature. Only prover EOA `0x5343B904Bf837Befb2f5A256B0CD5fbF30503D38` (no code) can call it; prover
> service offline since block 26,058,633; no permissionless path exists. **No broadcastable transaction.**

## Addresses (Ethereum mainnet 1)
| Role | Address | Codehash keccak |
|---|---|---|
| Rollup proxy | `0x367C1eAF14AA06b78ce76bd0243297de79d85270` | `0x8568655fd9a85715edcfd5cc750e5c80aab3c5e1215677003f56f2d85cc4b8da` |
| Impl RollupV1 | `0x7d8837b547F4FEa0053571CB149e845FC58e9B2D` | `0x4d0ae128df2dcaae123f8802479fc3c4fcd4563b4caedb1ac14759f165323b73` |
| ZK verifier (enabled key 0x0701c58c...) | `0x14DACD534ddc676601B27f41Eb541a7951524a2F` | `0xda23a6ab8bd6575b7f8f06a10e7da972890b2bc19b833044fdfbef1bcc2ca6fb` |
| Proxy admin | `0xfe455bacaf1968f1ae6a322b8ffbe56840e2f590` | `0x3df9e86dd3c9cbafa900817a50ca434fafe3b0467f0cf2d3c193cd37e548a2ea` |
| Owner Safe (2/4) | `0x230Dfb03F078B0d5E705F4624fCC915f3126B40f` | `0xb89c1b3bdf2cf8827818646bce9a8f6e372885f8c55e5c07acbd307cb133b000` |
| USDC (6 decimals) | `0xA0b86991c6218b36c1d19D4a2e9Eb0cE3606eB48` | — |
| Prover EOA (only authorized) | `0x5343B904Bf837Befb2f5A256B0CD5fbF30503D38` | no code |
| Validator EOA | `0x41582701CB3117680687Df80bD5a2ca971bDA964` | no code |
| Legacy old ETH test bridge (dormant) | `0x883ff65e5ac46fc2c25a4e4ea901bf7e7f6c1705` | 1.083428 USDC |

Explorer: https://etherscan.io/address/0x367C1eAF14AA06b78ce76bd0243297de79d85270 ·
https://etherscan.io/address/0x14DACD534ddc676601B27f41Eb541a7951524a2F

## Files
- `script/EX100Payy.s.sol` — `EX100Payy` no-dependency Forge script: `DRY_RUN=1` reads live state, deploys `PayyProbeHarness`, calls `verifyRollup` from a non-prover contract and requires revert `"You are not a prover"`; `DRY_RUN=0` intentionally reverts `NO-GO` before any key/broadcast.
- `run.sh` — preflight (chain 1, codehashes, EIP-1967 slots, balance, verifier mapping, Safe threshold) + dry-run default + broadcast path that **refuses to broadcast** (requires explicit confirmation then aborts NO-GO).
- `submit.sh` — wrapper for `run.sh --broadcast` (always refuses).
- `foundry.toml`, `unsigned_txs.json` (unsigned reverting gate-probe example only), `calldata.txt`.

## Environment variables (names only — never put secrets in files)
```
RPC_URL              # Ethereum mainnet RPC
BROADCAST_RPC_URL    # unused for NO-GO broadcast (refused); documented for completeness
PRIVATE_KEY          # not needed for --dry-run (script aborts if set); broadcast path intentionally disabled
CONFIRM_BROADCAST    # must equal YES_I_UNDERSTAND to invoke disabled broadcast path
ACK_ONLY_PROVER_NO_GO# must equal YES_I_UNDERSTAND to acknowledge broadcast is disabled
DRY_RUN              # default 1
```

## Exact commands (from this `broadcast/` directory)
```bash
export RPC_URL="<Ethereum RPC>"
./run.sh --dry-run
# expected output: preflight OK; LiveState(version=2,height=33216759,root=0x0a02..., owner=0x230Dfb..., key0=0x0701..., verifier=0x14DACD..., messagesLength=1000, usdcBalance=710762302);
# probe reverts "You are not a prover". Exit 0 (dry-run success = NO-GO confirmed).
#
# Broadcast is intentionally unavailable:
# ./run.sh --broadcast  -> requires explicit env then exits 1 with "EX-100 is NO-GO: refusing to broadcast..."
```

## Preflight / abort conditions
- Chain id must be 1.
- Codehashes proxy/impl/verifier/admin/Safe must match table; EIP-1967 implementation slot = impl, admin slot = admin.
- `USDC.balanceOf(proxy) == 710762302`; `version()==2`; `blockHeight()==33216759`; `owner()==Safe`; `getThreshold()==2`; `getZkVerifier(0x0701c58c...) == (0x14DACD...,1000)`.
- `DRY_RUN=1` requires `PRIVATE_KEY` unset; probe must revert with `"You are not a prover"`.
- Any state drift (verifier removed/upgraded/prover added, balance change) aborts; re-check verdict.

## Expected output
- Dry-run prints `LiveState(...)` and probe revert `"You are not a prover"`; forge script run completes (`Script ran successfully`) because harness catches revert; `run.sh` exits 0. No transaction sent, no key used.
- Example unsigned gate-probe calldata in `unsigned_txs.json` / `calldata.txt` (selector `0xb8cdbd27`, empty proof/publicInputs/signatures) **reverts** "You are not a prover" from any unprivileged sender — audit evidence only, never broadcast.

## Private mempool / ordering
- Ethereum: Flashbots Protect `REDACTED` (or MEV Blocker `https://rpc.mevblocker.io`) / `eth_sendPrivateTransaction` to `https://relay.flashbots.net`. However only the authorized prover EOA can submit `verifyRollup`; no attacker mempool tx can land value. The Sep-24 exploit used the off-chain Payy prover/withdrawal service, not a public mempool.

## Rollback / exit plan
- No transaction is ever signed/sent by this package. Do not call `mint` or bridge funds into Payy (no permissionless exit). If funds ever become withdrawable only via prover/owner action, monitor `VerifierRemoved/Added`, `ProverAdded/Removed`, `Upgraded`, `RollupVerified` events and Safe actions. Report the verifier soundness bug to Payy/security contacts privately.
