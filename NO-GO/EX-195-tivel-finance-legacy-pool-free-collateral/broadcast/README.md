# EX-195 Tivel Finance — guarded broadcast package (NO-GO at live state)

**Verdict: NO-GO · Category: `no_go`.** The bug is live on zkSync Era at pinned block
**73512954** (`0x461b7fa`): legacy verified Pool `0x761b63F5800B2C1254021E99F3d0193710430048`
pays **915,794 raw USDC = 0.915794 USDC** (≈ **$0.9156**) out of its own balance through
`open()` with phantom collateral (`accFee = 913,897` is a lifetime accumulator never reduced in
`collect()`). Fork at block 73512954 passes (`evidence/fork_test_fresh.log`), and the second
`open()` reverts (`evidence/fork_negative_and_overmax.log`).

**All-in numbers (live prices / pin):** gross `$0.9156`; exploit gas 1.2M × 0.04525 gwei =
`$0.0835`; official L1→L2 funding (`l2TransactionBaseCost(200k)` + estimated 150k L1 gas) =
`$0.1561`; Relay USDC.e→ETH repatriation output `$0.8663` (impact `$0.0484`, 5.29%);
**net after all costs ≈ `$0.6308` (~`$0.63`)** — below the `$5` GO floor by `$4.37`.
Optimized max is the same single-pool path: all 37 pools theoretically hold `$0.954` free
collateral gross, but extra pools add only `$0.038` gross while extra calls cost more gas than
that (see `evidence/calculations.json`). Min capital from an Ethereum treasury ≈ `$0.24`
(exploit gas `$0.0835` + funding `$0.1561`); if already funded on zkSync, `$0.0835`.
**No flashloan required** (capital is dust: 1 wei WETH ≈ `$0` + gas `$0.083`).

## Files
- `script/TivelExploit.s.sol` — `TivelExecutor` (atomic WETH wrap + transfer + `Pool.open`) and
  Foundry script reading `PRIVATE_KEY` from env only; checks chain id 324, live state, and
  requires `CONFIRM_EXECUTE=yes` + `ACK_BELOW_5USD=yes` when `EXECUTE_MODE=1`.
- `run.sh` — **default `--dry-run`**; preflight chain-id/code-hash/state checks; `--broadcast`
  requires both env gates and an explicit `--broadcast` argument.
- `submit.sh` — alternate read-only preflight/guarded entry point; default dry-run.
- `unsigned_tx.json` — unsigned zkSync deployment + `attack(address)` tx templates (no
  sender key/nonce/signature; sample beneficiary `0x...bEEF`; replace before use).
- `foundry.toml` — zkSync (`zksync = true`), solc 0.8.20; no external libs.

## Env vars (names only — never commit values or key-bearing RPC URLs)
- `RPC_URL` — zkSync Era mainnet RPC (chain id **324**).
- `PRIVATE_KEY` — sender key via env only (script reads it; never printed).
- `FORGE_BIN` — Foundry binary with zkSync support (e.g. `forge` from zkSync Foundry or
  `/tmp/fz/forge` in this workspace); default `forge`.
- `CONFIRM_EXECUTE=yes` — required for `--broadcast`.
- `ACK_BELOW_5USD=yes` — **NO-GO guard override** required for `--broadcast`.
- `PRIVATE_RPC_URL` — optional private/own-node zkSync RPC for `--broadcast`.

## Addresses (zkSync Era, chain 324)
- Pool (target): `0x761b63F5800B2C1254021E99F3d0193710430048` — runtime 105,376 bytes; keccak256
  `0x2b4dbbb64e671dafcace58204a7bc496b3e1bfd09aae64b15b9c26887af47546`.
- Legacy verified Factory: `0x846FcA826196B3D674fd1691Bb785F3E4216BC0F` (`pools(0)` = target;
  `manager()` = `0xE1b4...692A`; `poolLength()` = 4; no proxy).
- Quote USDC.e: `0x3355df6D4c9C3035724Fd0e3914dE96A5a83aaf4`; base WETH:
  `0x5AEa5775959fBC2557Cc8789bC1bf90A239D9a91`.
- Uniswap V3 USDC/WETH 0.05% pool (flash source check): `0x291d9f9764c72c9ba6ff47b451a9f7885ebf9977`
  (fee 500 ppm; WETH balance 21.5909 WETH; 1 wei flash fee = 1 wei, not used).

## Exact commands
```bash
cd execution-campaign/reports/EX-195-tivel-finance-legacy-pool-free-collateral/broadcast
export RPC_URL="<zkSync Era mainnet RPC>"   # chain id must be 324; env only
export PRIVATE_KEY="<your key>"             # env only; never write to a file
export FORGE_BIN="/tmp/fz/forge"             # if your default forge lacks zkSync

# 1) DRY-RUN simulation (default; no tx broadcast)
./run.sh --dry-run

# 2) LIVE (NOT RECOMMENDED — NO-GO): requires both gates
CONFIRM_EXECUTE=yes ACK_BELOW_5USD=yes ./run.sh --broadcast
```
Alternative preflight:
```bash
./submit.sh --dry-run
CONFIRM_EXECUTE=yes ACK_BELOW_5USD=yes ./submit.sh --broadcast
```

## Expected output / preflight
Preflight prints `chain=324`, `code_len=105376`, matching code hash, and live values:
`quoteReserve=1000000`, `quoteInDebt=0`, `accFee=913897`, `accProtocolFee=0`,
`withdrawingLiquidity=0`, `availableLiquidity=1000000`, USDC balance `1001897`, `tradeable=true`.
Dry-run emits `attacker`, `pool_usdc_before=1001897`, then simulated
`attacker_usdc_after=1001897` (assuming fresh attacker with 0) and `pool_usdc_after=86103`.
Simulation evidence: `evidence/fork_test_fresh.log` (PASS at block 73512954: pool 1,001,897 →
86,103, attacker gain 915,794) and `evidence/fork_negative_and_overmax.log` (second open reverts;
915,795 reverts; newer-pool control reverts).

## Abort conditions (hard)
1. Chain id ≠ 324, or `POOL.code.length != 105376`, or code hash ≠
   `0x2b4d...7546`.
2. Any live state changed from pin: `quoteToken != USDC`, `quoteReserve != 1,000,000`,
   `quoteInDebt != 0`, `accFee != 913,897`, `accProtocolFee != 0`, `withdrawingLiquidity != 0`,
   USDC balance != `1,001,897`, `availableLiquidity < 915,794`, or WETH not tradeable.
3. Missing `PRIVATE_KEY`/`RPC_URL`; missing `CONFIRM_EXECUTE=yes` or `ACK_BELOW_5USD=yes` for
   `--broadcast`; RPC/mempool failure, or a competing caller drains/collects fees first.
4. Expected net < `$5` (script/run.sh guard; dossier is NO-GO). Do not override the guard unless
   you accept a sub-$5 result.

## Explorer links
- Pool: https://explorer.zksync.io/address/0x761b63F5800B2C1254021E99F3d0193710430048
- Factory: https://explorer.zksync.io/address/0x846FcA826196B3D674fd1691Bb785F3E4216BC0F
- USDC.e: https://explorer.zksync.io/address/0x3355df6D4c9C3035724Fd0e3914dE96A5a83aaf4
- WETH: https://explorer.zksync.io/address/0x5AEa5775959fBC2557Cc8789bC1bf90A239D9a91

## Private mempool / ordering (zkSync Era)
zkSync Era does not have an Ethereum-style public mempool or Flashbots/MEV Blocker relay; the
centralized sequencer orders transactions. No verified private builder relay exists on zkSync Era
as of 2026-12-24. Mitigation: keep the whole exploit atomic in the `TivelExecutor.attack()` tx,
submit via the sequencer RPC/own zkSync node (`PRIVATE_RPC_URL` optional), and preflight exact
state. A copycat that sees a pending tx can copy the same call only if it wins ordering; because
the pool can only be drained once (second open reverts), the loss is gas only. The low value
(`$0.63` net) further discourages front-running. Do not submit a multi-transaction EOA flow
(WETH deposit → transfer → open), because funds could be stranded or front-run.

## Cross-chain funding / repatriation (ETH treasury)
- **ETH → zkSync Era (fund gas):** official zkSync DiamondProxy/L1 bridge
  `0x32400084C286CF3E17e7B677ea9583E60A000324` (`portal.zksync.io/bridge`), native ETH deposit
  via `requestL2Transaction`/Bridgehub. Live `l2TransactionBaseCost(342106844, 200000, 800)` at
  L1 base fee 0.3421 gwei = `0.000050855267 ETH` (~`$0.0777`); plus ~150k L1 gas ≈
  `0.000051316 ETH` (`$0.0784`); total ≈ `$0.156`. Time ~1–5 min; no protocol minimum (dust
  deposits are economically pointless). Fallback: Relay/Bridgehub or CEX withdrawal to zkSync
  Era (Binance ETH zkSync fee 0.00001 ETH, min 0.001 ETH — requires KYC/balance). Gas token is
  native ETH; wrap only 1 wei for the exploit.
- **zkSync Era → ETH (repatriate USDC.e):** live Relay quote
  (`evidence/relay_usdc_to_eth_quote.json`, 2026-12-24): input `915,794` USDC.e →
  `0.00056683546146012 ETH` (quote `$0.867255`, minimum output `543255106263379 wei`, estimated
  time 3 s, total impact `$0.04842` = 5.29%). Fallback: SyncSwap/Uniswap V3 swap USDC.e→WETH
  (SyncSwap pool `0x80115c...` reserves 1,669,913.55 USDC / 1,086.62 WETH; price impact for
  $0.92 is negligible; Uniswap V3 0.05% pool `0x291d...` has 21.59 WETH) then official zkSync
  withdrawal (24 h delay, L1 finalize gas) or CEX. Net repatriated after funding + exploit gas:
  **`$0.6308`**.

## Rollback / failure plan
- If deployment succeeds but `attack()` reverts: executor holds 0 tokens; no funds at risk except
  gas. Re-run with fresh state (or use `unsigned_tx.json` with the deployed executor address)
  after checking whether another caller drained the pool.
- If `attack()` lands, the 915,794 USDC is paid directly to `beneficiary` (the attacker EOA) in
  the same tx; there is no second leg to fail. If a copycat drains first, `attack()` reverts
  (no principal lost beyond gas).
- For exit: swap USDC.e via Relay/SyncSwap; if Relay is unavailable, hold USDC.e or swap to WETH
  and use official bridge (24 h); worst-case stranded value is the ~$0.90 output and gas.
