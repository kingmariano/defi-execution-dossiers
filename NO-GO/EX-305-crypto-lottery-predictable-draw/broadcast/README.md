# EX-305 — Crypto Lottery predictable draw — Polygon/Celo/Avalanche broadcast package

**Status: NO-GO (category `no_go`).** The one-transaction exploit is real and fork-proven on all
three live deployments, but the total extractable native balance across all chains is only
5.84 POL + 1 CELO + 0.10 AVAX ≈ **$0.915 gross**; after gas (~$0.20) and any funding/repatriation
costs, net is **< $1**, far below the $5 GO threshold. This package is complete for auditability
and re-check if any deployment is ever funded. The author did not sign or broadcast anything.

## Chains / contracts

- Polygon PoS (chain id **137**, explorer https://polygonscan.com): lottery `0x80b313Be000c42f1f123C7FBd74654544818Ba7c`
  - runtime 23,577 bytes, codehash `0xcd7080085c486ceea07a37437c8abc63eca49b6f6ce837914d582c9b930f982a`; balance 5.84 POL; `_ticket_price` 1 POL; `_secret_key` slot 30 = `102`; last round endTime `1691390973` (expired); tickets 23.
- Celo (chain id **42220**, explorer https://celoscan.io): same lottery address
  - runtime 23,577 bytes, codehash `0x082a11801d926d02446b3e75ace1df5370c5eb5a5f2bafac1bd4ec412f06f667`; balance 1 CELO; `_ticket_price` 1 CELO; `_secret_key` slot 30 = `0`; last round endTime `1669892975`; tickets 1.
- Avalanche C-Chain (chain id **43114**, explorer https://snowtrace.io): same lottery address
  - runtime 23,577 bytes, codehash `0xb6df82f7f38920bb52bc0a5d5d722e6280baf4c364081c07782b6ccd54883db6`; balance 0.10 AVAX; `_ticket_price` 0.05 AVAX; `_secret_key` slot 30 = `0`; last round endTime `1669146675`; tickets 2.
- Zero-balance same-code siblings: BSC 56 `0xbB183c396392d08B5f4b19909C7Ce58f9c86F637` (0 BNB), KCC 321 `0xED6aDb0d3340005C24B90B810b47bd8648E20199` (0 KCS) — not profitable at current balance 0.
- Compiled `recon/src` (solc 0.8.17, optimizer 200) runtime = 23,577 bytes; metadata-stripped exec code keccak `0x07dc98528c6eccb2c7a429a34f902b6d14b67d57b7ff1f53e713c8ffb5d1d9f4` matches all three deployed contracts exactly (only trailing 53-byte metadata/IPFS hash differs by chain).

## Files

- `run.sh` — guarded runner: `status` (read-only), `simulate` (fork dry-run, no key), `run` (dry-run tx batch), `run --broadcast` (requires `CONFIRM_BROADCAST=YES` + `PRIVATE_RPC_URL`).
- `submit.sh` — wrapper around `run.sh`.
- `foundry.toml` — standalone Foundry config (no vendored forge-std).
- `src/CryptoLotteryAttacker.sol` — on-chain attacker: predicts winning combination from slot-30 key + block fields, buys tier-7 ticket, tops up lottery to payout, calls `nextGame()`, claims, sweeps payout.
- `script/Execute.s.sol` — dry-run fork at pin and guarded broadcast (deploy + pwn + sweep); reads secret from storage slot 30 and live ticket price/balance.
- `unsigned_txs.json` — reference unsigned calldata at fresh pins (no key/signature).

## Environment variables (names only)

| Variable | Required | Meaning |
|---|---|---|
| `CHAIN` | always | `polygon` \| `celo` \| `avalanche` |
| `RPC_URL` | status/simulate/dry-run | Chain RPC (chain id must match) |
| `PRIVATE_KEY` | `run`/`--broadcast` | Signer private key; never echoed or stored |
| `PRIVATE_RPC_URL` | `--broadcast` only | Private/sequencer RPC (same chain id) |
| `CONFIRM_BROADCAST` | `--broadcast` only | Must be `YES` |
| `FORK_BLOCK` | simulate only | Optional fork block override (default: pin per chain above) |

## Exact commands

```sh
cd execution-campaign/reports/EX-305-crypto-lottery-predictable-draw/broadcast
export CHAIN=polygon RPC_URL=<POLYGON_RPC_ENV_VALUE>
./run.sh status                # read-only preflight
./run.sh simulate              # DRY-RUN fork proof at pin (no key)
export PRIVATE_KEY=<0x_KEY>    # env only; never write to files
./run.sh run                   # DRY-RUN deploy+pwn+sweep batch
export CONFIRM_BROADCAST=YES PRIVATE_RPC_URL=<PRIVATE_POLYGON_RPC>
./run.sh run --broadcast       # REAL broadcast (deploy attacker, pwn, sweep)
# repeat with CHAIN=celo / CHAIN=avalanche and their RPC_URL / PRIVATE_RPC_URL
```

## Expected output

- `simulate` Polygon: `lottery_balance_before: 5840000000000000000`, `ticket_price: 1000000000000000000`,
  `attacker_spent: 4160000000000000000`, `attacker_net_profit_wei: 5840000000000000000`,
  `lottery_balance_after: 0`.
- Celo: balance before `1e18`, spent `9e18`, net profit `1e18`, after `0`.
- Avalanche: balance before `1e17`, ticket `5e16`, spent `4e17`, net profit `1e17`, after `0`.
- Total gross = 5.84 POL + 1 CELO + 0.10 AVAX ≈ **$0.915**; after gas ≈ **$0.713**; NO-GO.
- New CL tokens minted to caller (1,000 + 10,000 per chain) have **zero DEX pairs/liquidity** per Dexscreener (not counted as value).

## Preflight / abort conditions

- `CHAIN` not polygon/celo/avalanche; `RPC_URL` chain id mismatch.
- Lottery codehash differs from expected per-chain hash above.
- Lottery native balance == 0 (already drained or not funded).
- `PRIVATE_KEY` unset for `run`; `--broadcast` without `CONFIRM_BROADCAST=YES` or `PRIVATE_RPC_URL`.
- Simulation: lottery balance not drained to 0 or net profit != pre-existing lottery balance.
- Sender lacks native balance for `ticket_price + topup` (Polygon 4.16 POL, Celo 9 CELO, Avalanche 0.40 AVAX) plus gas (~1.5M gas: Polygon 275 gwei ≈ 0.41 POL; Celo ≈ 0.30 CELO; Avalanche 20 gwei ≈ 0.03 AVAX).
- **Do not broadcast for profit**: gross total is <$1 across all three chains.

## Private mempool / ordering

- **Polygon:** no canonical Flashbots Protect/MEV Blocker relay on Polygon PoS; use bloXroute Protect Polygon (`https://polygon.rpc.blxrbdn.com`, credentials required) or another private validator RPC via `PRIVATE_RPC_URL`; never submit to public mempool. Copycat risk: `nextGame()` is permissionless and the win is computable from public block fields + storage slot 30, so a copycat who sees the pending tx can front-run and drain the lottery instead. Mitigation: private submission, atomic single `pwn()` tx, and tiny value at risk (≤0.40 AVAX + gas; worst-case loss bounded to that).
- **Celo:** OP-stack sequencer; no public private-mempool relay. Submit directly to the sequencer RPC (or a private provider endpoint via `PRIVATE_RPC_URL`); single atomic `pwn()` tx; copycat risk bounded to tiny value. Anchor/priority fee negligible.
- **Avalanche C-Chain:** no canonical Flashbots relay; submissions go to C-Chain validators. Use a private RPC provider (e.g., bloXroute Protect if enabled) via `PRIVATE_RPC_URL`; single atomic tx; copycat risk bounded to ~0.40 AVAX + gas.
- Because the payout is capped by the lottery's pre-existing balance and the tx is atomic, a copycat cannot steal the attacker's top-up (only the small pre-existing balance). Worst-case loss if front-run is gas + deployment, ~$0.17–$0.22.

## Rollback / exit plan

- Deploy + `pwn` + `sweep` are broadcast sequentially by the script; `pwn` is atomic: if prediction/buy/nextGame/claim reverts, the whole exploit tx reverts, so the only sunk cost is deployment gas + any failed tx gas.
- If deployment succeeds but `pwn` fails, call `pwn(secretKey)` again with recomputed value (the attacker contract is stateless except owner) or abandon it (holds no funds).
- After `pwn`, owner `sweep()`s the payout. Repatriation: swap native POL/CELO/AVAX to USDC (or bridge native via Relay/LiFi) to Ethereum; given net <$1, no economically rational reason to execute.
