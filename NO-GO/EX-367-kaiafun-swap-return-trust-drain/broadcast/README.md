# EX-367 — KaiaFun diamond swap-return trust drain (Kaia mainnet, chain id 8217)

**Verdict: NO-GO — `no_go`.** Gross drain is `1,533,647,943,202,215,277 wei WKLAY = 1.533647943202215277 WKLAY`
≈ **$0.03637** at $0.0237116/KAIA; local net after gas (~2.15M gas * 27.5 gwei ≈ 0.059 KAIA ≈ $0.0014) is
**$0.03496**, >140x below the $5 threshold. ETH-treasury net after bridge/exit minimums is ~$0.
This package is provided for auditability and guarded execution only if conditions change.

## Addresses
| Role | Address |
|---|---|
| KaiaFun diamond proxy (EIP-2535) | `0x080F8b793FE69Fe9e65b5aE17b10F987c95530Bf` (275 bytes, codehash `0x9552e6cf463c18d3d58c1685a7a47ce9be9191c6014b0ad8ee518f3f463a33f8`) |
| Trading facet (vulnerable `0x1e00f168`, sell `0x0abd31a2`, estimateSell `0x2e6155c7`) | `0x7bfdb9245b6016635cfbfcc87fd43a51ff5e1b1b` (13,935 bytes, codehash `0x0f9dcc7c4b2eb4087c32548f8efeecc3b59f75a9abe7c6ae59c9544f0a79e942`) |
| Diamond owner / deployer | `0x3321d87c0b42d75b40c93b60d6cdbdcc9d5604f5` (EOA) |
| WKLAY (canonical wKAIA, 18 decimals, symbol WKLAY) | `0x19Aac5f612f524B754CA7e7c41cbFa2E981A4432` |
| Live curve token used by PoC (kakaopay, KPKRW) | `0x01827bdcF8010D25D69EF89A73242Ebd52E94D60` |
| Diamond WKLAY at pin | `1,533,647,943,202,215,857 wei` (native KAIA balance 0) |
| Explorer | https://kaiascan.io/address/0x080F8b793FE69Fe9e65b5aE17b10F987c95530Bf |

Pinned verification block: **Kaia 236393763** (`0xb8cdbfe7...d4013552`, 2026-12-30T03:57:45Z); dossier pin was 236269671, WKLAY balance unchanged.

## TWO-BLOCK REQUIREMENT (dossier corrected)
The deployed KaiaFun diamond enforces a same-block guard (`"Modifiers: one block, one function"`):
a `sell` call in the same block as the fake buy **reverts** (`evidence/fork_tests.log`, negative control).
The PoC's `vm.roll(block.number + 1)` is mandatory, not cosmetic. Step `mint` must be sent in block N;
step `drain` must be sent in a later block N+1. The exploit is **not atomic**.

## Files
- `src/KaiaDrain.sol` — `KaiaDrain` helper. Constructor deploys `BadToken` (fixed returns) and `BadSwapper` (returns `2 ether`), calls diamond selector `0x1e00f168` with `tokens=[BadToken,WKLAY]`, `pools=[0xdead]`, `curveToken=0x01827...`, `minTokens=0`, and records `minted` + `mintBlock`. `drain()` requires `block.number > mintBlock`, binary-searches the largest sell amount with `estimateSell <= diamond WKLAY`, calls sell selector `0x0abd31a2`, unwraps WKLAY via `withdraw(uint256)`, and sends KAIA to `owner`.
- `script/Ex367.s.sol` — Foundry script with `STEP=mint` (deploys `KaiaDrain`) and `STEP=drain` (calls `drain()` on `HELPER_ADDRESS`), chain-id 8217 check, `CONFIRM_BROADCAST=YES_I_UNDERSTAND_EX367` gate, `vm.startBroadcast(pk)`.
- `test/Ex367Fork.t.sol` — fresh fork proof at block 236393763: deploys helper, asserts same-block `drain()` reverts, rolls +1 block, drains 1.533647943202215277 WKLAY (unwraps to KAIA).
- `run.sh`, `submit.sh` — preflight + default dry-run; guarded two-step broadcast.
- `unsigned_txs.json` — unsigned `mint` (contract creation) + `drain` (call) templates; no key/signature.
- `foundry.toml` — solc 0.8.26, optimizer 200 runs, evm_version shanghai.

## Env vars (names only)
- `RPC_URL` — Kaia mainnet read RPC (required).
- `PRIVATE_KEY` — EOA key (required only for `--broadcast`; read via `vm.envUint`).
- `PRIVATE_RPC_URL` — direct Kaia node RPC used for broadcast (no private mempool exists on Kaia).
- `STEP=mint` or `STEP=drain`.
- `HELPER_ADDRESS` — helper address printed by the `STEP=mint` transaction (required for `STEP=drain`).
- `CONFIRM_BROADCAST=YES_I_UNDERSTAND_EX367` — explicit broadcast gate.
- `KAIA_RPC` — optional fork-test read RPC override (default `https://public-en.node.kaia.io`).

## Commands
```bash
cd execution-campaign/reports/EX-367-kaiafun-swap-return-trust-drain/broadcast
export RPC_URL="<Kaia mainnet read RPC>"

# 1) DRY-RUN default (no key, no signing, no broadcast): preflight + fork proof at block 236393763
./run.sh

# 2) Broadcast only after review (NO-GO; two blocks required)
export CONFIRM_BROADCAST=YES_I_UNDERSTAND_EX367
export PRIVATE_KEY="<funded EOA key in your own shell>"
export PRIVATE_RPC_URL="<direct Kaia node RPC>"
STEP=mint ./submit.sh --send
# read helper address from output / receipt, wait >= 1 block, then:
HELPER_ADDRESS="<deployed KaiaDrain address>" STEP=drain ./submit.sh --send
```
Expected preflight: `chain=8217`, `diamond_codehash=0x9552e6cf...a33f8`, `facet_codehash=0x0f9dcc7c...e942`,
`wklay_wei=1533647943202215857`, `owner=0x3321d87c...04f5`.
Expected dry-run log: `testTwoBlockExploit PASS`, `deploy_gas ~907k`, `same_block_drain_reverted=1`,
`drain_gas ~1.247M`, `kaia_profit_wei=1533647943202215277`. See `../evidence/fork_tests.log` and `../evidence/dryrun.log`.

## Abort conditions
- chain id != 8217; diamond/facet codehash mismatch; diamond WKLAY != 1533647943202215857 (already drained/changed); owner != expected EOA.
- broadcast: `CONFIRM_BROADCAST` wrong; `PRIVATE_KEY`/`PRIVATE_RPC_URL` missing; broadcast RPC chain id != 8217; `STEP` invalid; for `STEP=drain`: `HELPER_ADDRESS` missing/no code/owner != sender/`currentBlock <= mintBlock` (must wait one block).
- If `drain()` reverts: verify current block > `mintBlock`, helper still owns minted tokens, and diamond WKLAY balance; do not resend blindly.

## Private mempool / ordering
- **Kaia has no known private bundle/mempool relay**; transactions are sent to Kaia block producers/node RPC. Mitigation: submit via a direct low-latency node, keep both transactions minimal, monitor pending status, and execute `drain` immediately in the earliest possible later block. Only the tiny profit (~$0.035) is at risk; no principal is locked. A copycat observing `mint` could reproduce the fake mint with their own helper and race `sell`; in that case our `drain` sells fewer/no WKLAY or reverts; worst-case loss is gas (~0.06 KAIA ≈ $0.0014) plus opportunity. Do not use a public shared RPC if latency matters; own node preferred.

## Cross-chain funding / exit (ETH treasury)
- ETH → Kaia: Kaia Bridge Aggregator (Rhino.fi / Layerswap / RocketX / Chainlink CCIP / Wormhole / Stargate) via `https://portal.kaia.io/trade/bridge`; requires KYC/API for aggregator routes; minimums from ~0.06 USDT (Rhino) / 0.2-1 USDT (Layerswap) per Kaia docs, or Binance/CEX withdraw KAIA directly to Kaia network. Fixed minimum/fee (~$0.06+) exceeds the entire $0.036 gross. Gas token is KAIA; required gas ~0.06 KAIA (~$0.0014).
- Kaia → ETH: unwrap WKLAY → KAIA (canonical contract 0x19Aac5...), swap KAIA → USDT/ETH on DragonSwap (KAIA/USDT v3 pool TVL ~$232k, 24h volume ~$66k; fee 0.1%; 1.53 KAIA ≈ $0.036 - ~$0.0001 swap cost), then bridge USDT/ETH out via Kaia Bridge Aggregator minimum ~$0.06-$1 or CEX deposit/withdraw (~$1+ fee). Net to ETH treasury ~$0.00 (cannot cover bridge/CEX minima); local KAIA net ~$0.03496. Fallback: keep dust on Kaia; value is not worth repatriation.

## Rollback / failure plan
- `mint` tx revert: helper not deployed, only gas lost. `mint` succeeds: helper holds free curve tokens; call `drain` after block increments.
- `drain` tx fails (e.g., same block or another seller drained reserve): wait/check diamond WKLAY and helper minted balance; if WKLAY < 580 wei or estimateSell returns 0, abandon (gas only). No approvals or recoverable principal.
- If funds/tokens remain in helper after a partial failure, owner can call `drain()` again in a later block if WKLAY remains.
