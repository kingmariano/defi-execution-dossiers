# EX-366 — OnOne legacy DividendVault pre-activation exploit (Base mainnet, chain id 8453)

**Verdict: GO — `executable_within_budget`.** Gross exploit net before gas at pinned state:
`5,082,325,038,575,340 wei = 0.00508232503857534 ETH` (~$7.84 at $1,541.93/ETH); after one-tx
Base gas/L1 data fee and Across Base→Ethereum repatriation ~$7.75.

## Addresses
| Role | Address |
|---|---|
| Vulnerable SPIKE `DividendVault` | `0x7301AA3ED915BEBd446048bB775DeBE09aEE2f3B` (7,589 bytes, codehash `0xdbb2a73dd43ccb3d15230efa7caa988c8b2f0217b6a51d01fbc3eb179a1d8946`) |
| SPIKE B20 launch token | `0xB2000000000000000000009D0bC8193dFF54b4F1` (Base native B20; `0xB200...` runtime `0xef` precompile) |
| Legacy L5 router | `0xA20e3737227c6c707B1CF5Bec879723c984470Ee` (14,735 bytes, codehash `0x03645fb8894ff78deebcaeaf37c45d86adcf55c18ee90692bb5bf0cd6c5ea5b8`) |
| L5 fee escrow | `0xA254AA83FE36c35dBeE3B2f23b01d80128185b49`; `credited(vault, address(0)) = 5,049,687,570,557,984 wei` at pin |
| SPIKE CoinBurnSink | `0x6AddacB7BFb9c3d6bA8212ba48a145BA448cC373`; `credited(sink, address(0)) = 5,049,687,570,557,984+` at pin |
| Uniswap v4 PoolManager | `0x498581fF718922c3f8e6A244956aF099B2652b2b` |
| Vault `accPerShare` / `circulating` | `0` / `3,087,778,771,858,359,165,212 wei SPIKE` at pin |
| Explorer | https://basescan.org/address/0x7301AA3ED915BEBd446048bB775DeBE09aEE2f3B |

Pinned verification block: **Base 77072284** (`0xe0a64d63...a6fd75b`, 2026-12-30T04:27:12Z); dossier pin was 76524117, state unchanged.

## Files
- `src/OnOneSniper.sol` — `OnOneSniper` (constructor executes the whole exploit in one transaction) and `OnOneSniperStage2` (fresh-address claim of sink-generated fees). Computes the optimal kept token amount `K` on-chain via `_optK` so `pending(K) <= vault balance`, trims excess SPIKE to `0xdead`, harvests the sink via a low-level call (failure ignored), sells retained SPIKE, optionally deploys Stage2 only if the fresh vault credit is >= 0.00002 ETH, and forwards all ETH to `msg.sender`.
- `script/Ex366.s.sol` — Foundry broadcast script: reads `PRIVATE_KEY`, checks `RPC_URL` presence and `CONFIRM_BROADCAST=YES_I_UNDERSTAND_EX366`, verifies chain id 8453, `vm.startBroadcast(pk)`, deploys `OnOneSniper{value: 0.0000049 ether}()`.
- `test/Ex366Fork.t.sol` — fresh deployed-code fork proof at Base block 77072284. Uses exact Balances/B20 mock only because local revm lacks Base's native B20 precompile; vault/router/hook/escrow/PoolManager are live deployed bytecode. Tests main exploit + sink-already-empty negative control.
- `run.sh` — preflight + default dry-run; guarded broadcast.
- `submit.sh` — `--send` maps to `--broadcast`.
- `unsigned_tx.json` — unsigned contract-creation template (placeholder sender, no key/signature).
- `foundry.toml` — solc 0.8.26, via_ir, optimizer 200 runs.

## Env vars (names only)
- `RPC_URL` — Base mainnet read RPC (required for preflight; use your own non-key-bearing name/URL in env).
- `PRIVATE_KEY` — EOA private key (required only for `--broadcast`; read inside Solidity via `vm.envUint`).
- `PRIVATE_RPC_URL` — private submission endpoint for Base (required for `--broadcast`): Merkle Base private RPC `https://base.merkle.io` (verified live; chain id 8453), or direct Base sequencer RPC, or bloXroute Base private tx.
- `CONFIRM_BROADCAST=YES_I_UNDERSTAND_EX366` — explicit broadcast gate.
- `BASE_RPC` — optional fork-test read RPC override (default `https://mainnet.base.org`).

## Commands
```bash
cd execution-campaign/reports/EX-366-onone-dividend-vault-pre-activation/broadcast
export RPC_URL="<Base mainnet read RPC>"

# 1) DRY-RUN default (no key, no signing, no broadcast): preflight + fork proof at block 77072284
./run.sh

# 2) Broadcast only after review (GO path): one transaction, seed 0.0000049 ETH
export CONFIRM_BROADCAST=YES_I_UNDERSTAND_EX366
export PRIVATE_KEY="<funded EOA key in your own shell>"
export PRIVATE_RPC_URL="<Merkle Base private RPC / direct Base sequencer / bloXroute Base>"
./submit.sh --send
```
Expected preflight: `chain=8453`, `vault_codehash=0xdbb2a73d...d8946`, `router_codehash=0x03645fb8...ea5b8`,
`escrow_credited_wei=5049687570557984` (or >= 4500000000000000 if more fees accrued), `accPerShare=0`,
`circulating=3087778771858359165212`, `vault_eth_wei=0`.
Expected dry-run log: `testFinalExploit PASS`, `net_wei=5082325038575340`; `testSinkAlreadyEmptyStillProfitable PASS`,
`net_wei > 5e15`. See `../evidence/fork_tests.log` and `../evidence/dryrun.log`.

## Abort conditions
- chain id != 8453; vault/router codehash mismatch; `accPerShare != 0`; vault already holds ETH; `circulating != 3087778771858359165212`; escrow credited < 0.0045 ETH; sink credited 0 (main exploit still works but Stage2 extra is skipped — package handles it; preflight does not abort on sink=0).
- broadcast: `CONFIRM_BROADCAST` wrong; `PRIVATE_KEY`/`PRIVATE_RPC_URL` missing; broadcast RPC chain id != 8453; sender balance < 0.00005 ETH.
- If preflight aborts because the vault state changed (e.g., credited changed), stop and re-derive economics before broadcasting; do not edit calldata.

## Private mempool / ordering
- Base mainnet has no public pending-transaction gossip mempool (centralized sequencer). Submit the single atomic constructor transaction to **Merkle Base private RPC `https://base.merkle.io`** (verified live external RPC, chain id 8453) as `PRIVATE_RPC_URL`, or directly to the Base sequencer / bloXroute Base private tx. Never send to an unrelated public gossip pool.
- Submission command: `RPC_URL=<read RPC> PRIVATE_RPC_URL=https://base.merkle.io CONFIRM_BROADCAST=YES_I_UNDERSTAND_EX366 PRIVATE_KEY="$PRIVATE_KEY" ./submit.sh --send`.
- The entire exploit (activate, buy, trim, claim, sink harvest, sell, Stage2) is one transaction and reverts atomically on failure, so a copycat cannot interleave steps. A copycat can only detect the constructor calldata if it reaches a public mempool/sequencer view; use a private submission and low-latency RPC. Worst-case race loss is gas (~$0.014) only if the tx reverts because the pot was already claimed before execution.

## Cross-chain funding / exit (ETH treasury)
- ETH → Base: Across SpokePool Ethereum `0x5c7BCd6E7De5423a257D81B442095A1a6ced35C5` → Base `0x09aea4b2242abC8bb4BB78D537A67a245A7bC64`; live quote 0.0005 ETH → 0.0004980828 ETH, fee 0.0000019172 ETH (~$0.003), fill ~2 s, min deposit 0.0003242269 ETH. Fallback: canonical Base bridge `L1StandardBridgeProxy 0x3154Cf16ccdb4C6d922629664174b904d80F2C35` `depositETH` (live gas estimate 662,400; L1 gasPrice 52.7M wei => ~0.0000349 ETH ≈ $0.054, ~10 min); or exchange withdraw ETH to Base. Gas token on Base is native ETH.
- Base → ETH: Across Base SpokePool `0x09aea4b2242abC8bb4BB78D537A67a245A7bC64` → Ethereum SpokePool `0x5c7BCd6E7De5423a257D81B442095A1a6ced35C5`; live quote at 0.00508 ETH: fee 0.0000123126 ETH (0.242%), output 0.0050676874 ETH, ~6 s, min deposit 0.0003242 ETH. Fallback: canonical Base bridge 7-day withdrawal or CEX deposit (fixed minimum > profit); profit can remain as native ETH on Base if avoiding bridge.

## Rollback / failure plan
- Atomic contract creation: if any step reverts (state changed, sink harvest ignored, strategy checks), entire tx reverts; only gas is lost (~1.5M gas ≈ $0.014 at pin). Seed remains in sender.
- If tx lands, profit is sent back to sender in the same tx; no intermediate funds are left in the helper. No approvals/positions to revoke.
- If broadcasting through a private RPC times out, check the sender nonce/explorer before resending to avoid duplicate deployment; do not blindly resend with a new nonce.
