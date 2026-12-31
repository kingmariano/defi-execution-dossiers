# EX-212 broadcast package — Blazpay legacy relayer V0 sweep (Base 8453 / Linea 59144)

**Verdict: NO-GO — `no_go` (economic, all-in ETH-treasury net ~$4.91 < $5).**
The unsigned arbitrary-call bug is live and fork-proven on Base (`executeMetaTransactionSwap` drains the legacy relayer's 4 tokens) and Linea (54,507 raw USDC ~$0.0545), but the Arbitrum `DCAInvestmentV2` DepositOnly sibling is already drained (balance 0 at fresh pin 536385433; public attacker `0xa954...` called `removePosition(1..5)` at blocks 536301541..650 on 2026-12-24 ~13:53Z). Base fork exit is 4,976,721 raw USDC; after Base gas (~$0.011), Across bridge fee ($0.0320) and gas-token funding (~$0.025) the all-in net to Ethereum treasury is **~$4.91**, below the $5 threshold. This complete package is provided for auditability/reproducibility and guarded execution only if conditions change.

## Addresses

| Item | Value |
|---|---|
| Base chain id | 8453 |
| Linea chain id | 59144 |
| Arbitrum chain id | 42161 (DCA sibling; currently zero balance) |
| Legacy BlazpayRelayer V0 proxy (proxy codehash `0xee8a1059...`) | `0x10c112A6032dC97ec8854457FA3961D29dB2045A` |
| Base implementation (5,966 runtime bytes, codehash `0x1694db3e...`) | `0x61AFA4D0fF8aaAA1139351795DeD57C67BC036AD` |
| Linea implementation (5,966 runtime bytes, codehash `0xb9e6f1d9...`) | `0x6cE8eD27F5C4BEF1a4b88B76bCe1626fDc3eE1e8` |
| Legacy relayer owner (same Base/Linea) | `0x5935745431D1385ae1a9CE2644fb5f5d1f140459` |
| Base USDbC | `0xd9aAEc86B65D86f6A7B5B1b0c42FFA531710b6CA` (balance 2,823,172 raw) |
| Base DAI | `0x50c5725949A6F0c72E6C4a641F24049A917DB0Cb` (balance 1,704,985,051,328,794,766 wei) |
| Base WETH | `0x4200000000000000000000000000000000000006` (balance 289,000,000,000,000 wei) |
| Base BSHIB | `0xfEA9DcDc9E23a9068bF557AD5b186675C61d33eA` (balance 5,511,389,513,056,188,086,058 wei) |
| Base native USDC (swap target) | `0x833589fCD6eDb6E08f4c7C32D4f71b54bdA02913` |
| Uniswap V3 SwapRouter02 (Base) | `0x2626664c2603336E57B271c5C0b26F421741e481` |
| Linea USDC | `0x176211869cA2b568f2A7D4EE941E073a821EE1ff` (balance 54,507 raw) |
| Arbitrum DCAInvestmentV2 proxy | `0x998D4f9A36d196c762C6A646733E63d9eD1b980D` (all target tokens 0; impl `0x930A2b7F1B123B11d402bEfb6E1100f465082aD9`) |

Pins: Base **74764681** (`0x3883036e...3175b`, 2026-12-24T20:15:11Z), Linea **32983272** (`0xc086bf4f...152e3`), Arbitrum **536385433** (`0xbbcd4e6d...0bd0`); latest recheck Base 74773830 / Linea 32983463 / Arbitrum 536391672 (2026-12-24T20:45Z) unchanged. Explorer: https://basescan.org/address/0x10c112A6032dC97ec8854457FA3961D29dB2045A , https://lineascan.build/address/0x10c112A6032dC97ec8854457FA3961D29dB2045A .

## Files
- `script/DrainBase.s.sol` — Foundry script for Base: checks chain id 8453, proxy code, EIP-1967 impl slot == `0x61afa...`, owner, `paused=false`, `enableFees=false`; reads `PRIVATE_KEY` from env (or uses `ATTACKER_ADDRESS` fallback for keyless dry-run) inside `vm.startBroadcast(pk)`; sweeps USDbC, DAI, WETH, BSHIB to attacker using `executeMetaTransactionSwap` with `amount=0`, `targetContract=token`, `data=transfer(attacker,balance)`.
- `script/DrainLinea.s.sol` — same for Linea (chain id 59144, USDC 54,507 raw, impl slot `0x6ce8...`).
- `run.sh` — preflight + guard. Default dry-run; broadcast requires `--broadcast` **and** `CONFIRM_BROADCAST=YES_I_UNDERSTAND_EX212` **and** `PRIVATE_KEY` in env; optional `PRIVATE_RPC_URL` for private submission. `TARGET_CHAIN=base` default, `TARGET_CHAIN=linea` sibling.
- `submit.sh` — wrapper around `run.sh` with the same gates.
- `unsigned_txs.json` — unsigned audit templates for the 4 Base sweeps + optional swaps and Linea sibling; placeholders only, no signatures/keys.
- `test/Ex212Fork.t.sol` — live fork proofs at pins: Base drain+swap (4,976,721 raw USDC out), Linea drain (54,507), Arbitrum DCA zero negative control.
- `foundry.toml`, `lib/forge-std/` — vendored dependency (not listed in verdict files).

## Env vars (names only; never store keys or key-bearing URLs in files)
- `RPC_URL` — required; target-chain JSON-RPC (Base or Linea read).
- `TARGET_CHAIN` — `base` (default) or `linea`.
- `PRIVATE_KEY` — only for `--broadcast` (or optional dry-run sender); read inside Solidity via `vm.envOr`; never passed on CLI.
- `PRIVATE_RPC_URL` — optional private/own-node RPC for broadcast (Base/Linea centralized sequencer, no public mempool).
- `ATTACKER_ADDRESS` — optional dry-run-only recipient placeholder (default `0x000000000000000000000000000000000000b212`).
- `CONFIRM_BROADCAST=YES_I_UNDERSTAND_EX212` — explicit broadcast gate.

## Commands
```bash
cd execution-campaign/reports/EX-212-blazpay-dex-aggregator-relayer-dca-drains/broadcast
export RPC_URL="<Base JSON-RPC>"

# 1) DRY-RUN (default; no key, no signing, no broadcast)
./run.sh

# 2) Fork tests (full deployed-bytecode proof; needs forged lib already vendored)
forge test --match-path test/Ex212Fork.t.sol -vv

# 3) Broadcast only after explicit review (NO-GO economically)
export CONFIRM_BROADCAST=YES_I_UNDERSTAND_EX212
export PRIVATE_KEY="<funded EOA key in your own shell>"
export PRIVATE_RPC_URL="<your Base sequencer/private RPC>"   # optional; defaults to RPC_URL
./submit.sh --broadcast

# Linea sibling (NOT economic; ~$0.0545 gross, gas ~$0.0138, treasury value $0)
TARGET_CHAIN=linea RPC_URL="<Linea JSON-RPC>" ./run.sh
```
Expected preflight output: `chain=8453`, `block=...`, `relayer=0x10c112...`, `impl=0x61afa4...`, `owner=0x593574...`, `paused=false`, balances USDBC 2823172 / DAI 1704985051328794766 / WETH 289000000000000 / BSHIB 5511389513056188086058. Expected dry-run: `Script ran successfully.`, each token `attacker_delta` equals balance, `relayer_balance_after: 0`, `DRY-RUN complete: no transaction signed or broadcast.` See `../evidence/dryrun_base.log` and `../evidence/fork_tests.log`.

## Abort conditions (run.sh + script enforce)
- chain id != target (8453 Base / 59144 Linea); proxy no code; EIP-1967 impl slot != expected; `paused=true`; Base `enableFees=true`.
- all target token balances zero (already swept/copycat); in broadcast, sender ETH < 0.00002 ETH (Base/Linea gas); `CONFIRM_BROADCAST` wrong; `PRIVATE_KEY` unset; broadcast RPC chain id mismatch; script delta or zero-balance assertion fails.
- RPC error / insufficient gas / relayer upgraded/paused between preflight and inclusion.

## Private mempool / ordering
- Base is an OP-stack L2 with a centralized Coinbase sequencer and no public p2p mempool; submit raw transactions only to the sequencer RPC (`https://mainnet.base.org`) or your own node/private RPC. No permissionless Flashbots Protect / MEV Blocker / Titan bundle relay exists on Base at pin; bloXroute Cloud API `base_private_tx` (if subscribed, Authorization header) or an own sequencer-forwarding RPC is the private route. Linea likewise has a centralized sequencer with no public mempool.
- Copycat risk is real if calldata leaks before inclusion: any observer can replace the recipient with their own address in `executeMetaTransactionSwap` (same `user`/target token balance) and drain first. Mitigation: submit all four Base calls bundled/atomically (or via own node/private RPC) and monitor nonce; once tokens land in your EOA they cannot be taken. Worst-case front-run loss is gas only (~$0.011).

## Cross-chain funding / repatriation (ETH treasury)
- **ETH -> Base gas token:** Across V3 SpokePool Ethereum `0x5c7BCd6E7De5423a257D81B442095A1a6ced35C5` -> Base SpokePool `0x09aea4b2242abC8bb4BB78D537A67a245A7bEC64`, asset ETH/WETH. Live quote at 0.001 ETH: fee `1,976,151,764,489` wei (~$0.0030), output `0.000998023848235511` ETH, minDeposit `0.000325194791680216` ETH (~$0.50, excess arrives as Base ETH), fill ~2 s. Fallbacks: Base L1StandardBridge `depositETH` (~minutes, L1 gas), Coinbase ETH withdrawal on Base, Relay/LI.FI.
- **Base -> ETH:** sweep tokens -> Uniswap V3 SwapRouter02 `0x2626664c2603336E57B271c5C0b26F421741e481` to native Base USDC (fork exact 4,976,721 raw; fees 0.01%/0.05%) -> Across Base SpokePool `0x09aea4...` -> Ethereum SpokePool `0x5c7BCd6E...`, asset USDC (`0x833589...` Base -> `0xA0b86991...` Ethereum). Live quote at 4,976,721 raw: fee `31,966` raw ($0.0320), output `4,944,755` raw, fill ~7 s, minDeposit 500,116 raw. Fallbacks: CCTP native USDC burn/mint, Coinbase Base USDC deposit, Stargate/LI.FI; Ethereum gas ~$0.021 is included as an estimate.
- **Linea sibling:** 54,507 raw USDC ($0.0545); Across Linea->Ethereum returns `LOW_BRIDGE_LIQUIDITY`; CEX/bridge minima exceed gross; local net after gas ~$0.0407 is trapped, treasury value $0. Needs separate ETH->Linea gas funding (>$0.05), uneconomic.

## Rollback / failure plan
- If a sweep reverts, earlier successful sweeps remain in your EOA; re-read remaining relayer balances and retry only remaining tokens; gas loss ~$0.002-0.011.
- If front-run, relayer balances go 0; abort and do not bridge (loss gas only).
- After successful sweeps, approve each token to SwapRouter02 and swap with `amountOutMinimum` set from a fresh quote; if a swap fails, tokens remain in your EOA and can be swapped via another pool/aggregator.
- Bridge only after swap; if Across deposit fails, approve/retry or use fallback CCTP/CEX; do not leave >$5 exposed on bridge.
