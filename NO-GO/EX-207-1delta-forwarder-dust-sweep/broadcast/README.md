# EX-207 — 1delta CallForwarder dust sweep (Taiko + Mantle) — guarded broadcast package

**Verdict: NO-GO** (profit < $5). This package is provided for auditability/reproduction only. Do not broadcast for profit: fresh on-chain net is $0.9365 conservative ($1.591 at the DefiLlama M-BTC mark), all-in from the ETH treasury ~$0.7565 conservative (~$1.411 at mark), one-shot, and the attached fork tests prove the call is real but economically below the $5 floor.

## What this package does
- Calls the permissionless 1delta CallForwarder `0xfCa1154C643C32638AEe9a43eeE7f377f515c801` (legacy) / `0xfCa11b85ac641f1ba215259566d579A45519e506` (current) with `deltaForwardCompose(bytes)` selector `0x6a0c90ff`.
- Payload consists of 59-byte ops `[0x40][0x01][asset20][receiver20][0x00][amount uint128=0]` (TRANSFERS -> SWEEP).
- Assets and chains:
  - Taiko (167000), old forwarder: USDC (`0x07d83526730c7438048D55A4fc0b850e2aaB6f0b`), WETH (`0xA51894664A773981C6C112C43ce576f315d5b1B6`), M-BTC (`0xf7fB2DF9280eB0a76427Dc3b34761DB8b1441a49`).
  - Mantle (5000), old forwarder: native MNT, USDT (`0x201EBa5CC46D216Ce6DC03F6a759e8E766e956aE`); new forwarder: WETH (`0xdEAddEaDdeadDEadDEADDEAddEADDEAddead1111`), cmETH (`0xE6829d9a7eE3040e1276Fa75293Bde931859e8fA`), sUSDe (`0x211Cc4DD073734dA055fbF44a2b4667d5E5fE5d2`).
- No approval, role, signature, or flashloan is needed. The receiver is the broadcasting EOA (`msg.sender`) in broadcast mode; the dry run uses `0x000000000000000000000000000000000000bEEF` and checks exact balance deltas.

## Files
- `Sweep.s.sol` — Foundry script; dry run when `BROADCAST=0`, broadcast only when `BROADCAST=1`, `CONFIRM_BROADCAST=YES`, `PRIVATE_KEY` set and `forge script --broadcast` passed.
- `run.sh` — dry-run (default), never signs or broadcasts.
- `submit.sh` — explicit broadcast wrapper. Requires `CONFIRM_BROADCAST=YES`, `PRIVATE_KEY`, and chain RPC env.
- `foundry.toml` — solc 0.8.28, no external libs.
- `unsigned_txs.json` — exact calldata/targets/chainIds (no signatures or keys).

## Exact commands (dry run — safe)
From this directory:
```bash
./run.sh taiko
./run.sh mantle
# or directly:
BROADCAST=0 forge script Sweep.s.sol:Sweep --rpc-url https://taiko-rpc.publicnode.com --chain 167000 -vv
BROADCAST=0 forge script Sweep.s.sol:Sweep --rpc-url https://rpc.mantle.xyz --chain 5000 -vv
```
Expected dry-run output: `Script ran successfully.` and no `out/`/`cache/` should be committed (remove them if forge creates them). The script asserts `forwarder balance == 0` and exact receiver deltas for every asset; a non-zero forwarder balance or changed bytecode/dust causes a revert.

## Broadcast (NOT recommended; NO-GO)
Only if the user explicitly decides to sweep dust anyway:
```bash
export CONFIRM_BROADCAST=YES
export PRIVATE_KEY=...            # env only, never commit
export TAIKO_RPC_URL=...          # private/preferred RPC
./submit.sh taiko
export MANTLE_RPC_URL=...
./submit.sh mantle
```
The script refuses broadcast unless `CONFIRM_BROADCAST=YES`; `PRIVATE_KEY` is read from env via `vm.envOr` and never printed. Use a dedicated hot key with only gas funds; never paste keys into files.

## Preflight / abort conditions
- Chain id must be 167000 (Taiko) or 5000 (Mantle); otherwise revert.
- Re-check runtime codehash before broadcast: old forwarder 4,237 bytes, keccak `fe64aeac99c67c4a5d15d96c532f93df0d20c39430c615dbb07dc672269294f4`; new forwarder 6,548 bytes, keccak `7cd800da1ec94661d428ac03b57f25e6f089083b50e7babe22b58a0e774d401e`.
- The script asserts exact pinned balances before sweeping and reverts if any changed (Taiko old 173915/42188298021007/17724832930207; Mantle old 0.4 MNT/107075 USDT; new 11504752344717/4529655789133/1311851559205904) (someone else swept / new dust) or if gas price exceeds: Taiko ~0.0005 gwei? (break-even >30x current 0.144 gwei); Mantle L1 fee + gas exceeds gross. Re-quote exit before executing.
- Expected output on broadcast: receiver receives the listed assets; forwarder balances zero.
- Explorer links: `https://taikoscan.io/address/0xfCa1154C643C32638AEe9a43eeE7f377f515c801`, `https://mantlescan.xyz/address/0xfCa1154C643C32638AEe9a43eeE7f377f515c801`, `https://mantlescan.xyz/address/0xfCa11b85ac641f1ba215259566d579A45519e506`.

## Private mempool / ordering
No verified general private relay was found for Taiko Alethia or Mantle at this pin (Flashbots Protect is Ethereum-mainnet, MEV Blocker not verified on these chains; Relay API is key-gated). Both chains have centralized/based sequencers; mitigation is a single atomic transaction submitted directly to the sequencer RPC and minimal time between preflight and send. Because the call is atomic and pays the caller directly, a copycat can only race to sweep first; worst case is gas loss (~$0.0335 on-chain; ~$0.18-0.20 incl. bridge). Do not submit via public mempool if using a key with other funds; use a fresh hot wallet and a priority/private RPC if available.

## Rollback / exit plan
No rollback: the sweep is a one-way transfer to the receiver and there is no approval/position to revoke. If the call reverts, only gas is lost (the transaction is atomic). To exit: swap received assets to ETH/USDC on Taiko (iZiSwap/Oku) or Mantle (Agni/Merchant Moe) and bridge via canonical Taiko/Mantle bridge (Mantle withdrawal ~7 days) or a CEX/fast bridge; at these balances bridge/swap fees dominate the ~$0.94 gross and this is why the verdict is NO-GO.
