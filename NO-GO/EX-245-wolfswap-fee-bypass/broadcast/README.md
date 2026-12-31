# EX-245 broadcast package — Wolfswap (MoonSwapAggregator) Cronos fee bypass

**Verdict: NO-GO — category `no_go`** (auditable reproduction package; no profitable extraction). Fresh state pin **Cronos block 114,734,659** (`0x19f59a0c…`, `2026-12-30T01:59:26Z`); dossier pin 114,374,140.
Bug is real and live: exact-in protocol fee is computed from caller-supplied `SwapRequest.amountOutTotal` (`fee = floor(amountOutTotal * Fee / 10000)`), not actual output. With `Fee=50` bps, `amountOutTotal=1` yields `fee=0` while the swap succeeds and the caller gets the full gross output. **However, this is avoided protocol fee on the caller's own swap, not cash profit**: direct VVS routing gives the same gross output with zero Wolfswap fee; actual one-way swap loses VVS 0.3% fee/price impact vs holding; roundtrip/bridge costs dwarf the 0.5% fee saved. No victim/protocol custody is touched.

- Router proxy (EIP-1967): `0xeC68090566397DCC37e54B30Cc264B2d68CF0489` (140 B, codehash `0xb9c40cad…`), impl `0x5f473EC1a13099aEdA99185da3559f083DB5E99F` (24,243 B, codehash `0xbd4c0c5f3a4fa624abb7a13b950a7bf5dd61fdc80ff24743ae24cf27d0302384`; identical at dossier pin and fresh pin), `version()=0.1.24`.
- `owner=0xFbfF4df52bD43D7AbC1fD9c5a9A29b856C4866c5`, `Fee=50` bps, `FeeCollector=0x580837BF30d5E3eC24C409887e809FFD11EF4bed`, `WETH=0x5C7F8A570d578ED84E63fdFA7b1eE72dEae1AE23` (WCRO), `Counter=2,479,133`, `paused` not exposed; `router native CRO=0`, FeeCollector CRO=`82.802944732012304330` (EOA, code 0).
- Route used in PoC: WCRO `0x5C7F…AE23` → USDC `0xc212…0c59` via VVS router `0x145863Eb42Cf62847A6Ca784e6416C1682b1b2Ae` (`dataType=2`), `exactIn=true`, 100 CRO.
- Fork result at fresh pin: honest `amountOutTotal=3,000,000` → user `3,122,660` + FeeCollector `15,000`; bypass `amountOutTotal=1` → user `3,137,651`, FeeCollector `0`; gross output `3,137,660` vs dossier gross `3,226,733` (−2.76% CRO/USD move over ~4 days). Gas: honest 307,923, bypass 278,149 (test gasleft; ~300k tx gas × 378.75 gwei = 0.1136 CRO = $0.0036).
- **Expected net now = $0; max extractable = $0; realizable value = $0.** Minimum capital to reproduce: 100 CRO ≈ $3.13 (at CRO $0.0313) + gas $0.0036; from ETH treasury via Relay min tested 0.01 ETH ($15.40) → 486.42 CRO (~2.0% loss) + return bridge (1000 CRO→0.0198159 ETH, ~1.56–2.5% cost).

## Files

| File | Purpose |
|---|---|
| `run.sh` | Preflight + dry-run/broadcast wrapper; default dry-run; broadcast needs `--broadcast` + `CONFIRM_BROADCAST=YES_I_UNDERSTAND_EX245`; reads key/RPC from env only. |
| `submit.sh` | Broadcast-only wrapper requiring confirmation + own/private Cronos RPC (`PRIVATE_RPC_URL`/`BROADCAST_RPC_URL`). |
| `script/FeeBypass.s.sol` | Foundry script sending `swap(SwapRequest)` with native CRO, `amountOutTotal` env (default 1), route WCRO→USDC via VVS; logs user USDC delta, FeeCollector delta, expected fee. |
| `unsigned_txs.json` | Unsigned transaction template for the bypass swap (no signature/key). |
| `foundry.toml`, `lib/forge-std/` | Foundry config; vendored forge-std (unlisted). |

## Environment variables (names only)

| Variable | Required | Purpose |
|---|---|---|
| `RPC_URL` | yes | Cronos mainnet RPC (chain id 25), env only. |
| `PRIVATE_KEY` | yes (dry-run too, for sender derivation) | Wallet key from env only; never printed or stored. |
| `AMOUNT_IN_WEI` | optional | Default `100000000000000000000` (100 CRO). |
| `AMOUNT_OUT_TOTAL` | optional | Default `1` (fee rounds to zero); set near actual min-out for honest control. |
| `SIM_RPC_URL` | optional | Point dry-run at local anvil fork. |
| `PRIVATE_RPC_URL` / `BROADCAST_RPC_URL` | broadcast | Own/private Cronos RPC (no canonical private relay on Cronos). |
| `CONFIRM_BROADCAST` | broadcast | Must equal `YES_I_UNDERSTAND_EX245` plus `--broadcast`. |

## Exact commands

```bash
export RPC_URL="<Cronos RPC chain 25>"
export PRIVATE_KEY="<env-only>"
./run.sh                         # DRY-RUN: preflight + simulate bypass swap (no broadcast)
# guarded live broadcast (NO-GO: only for audit reproduction; not for profit):
CONFIRM_BROADCAST=YES_I_UNDERSTAND_EX245 PRIVATE_RPC_URL="<own/private Cronos RPC>" \
  ./run.sh --broadcast
# or: CONFIRM_BROADCAST=YES_I_UNDERSTAND_EX245 PRIVATE_RPC_URL="<...>" ./submit.sh
```

Preflight: chain id 25; router code; EIP-1967 impl `0x5f473ec1…`; owner `0xFbfF…66c5`; `Fee=50`; `FeeCollector=0x5808…4bed`; `version="0.1.24"`; sender CRO balance ≥ `AMOUNT_IN_WEI`. Abort on any mismatch or insufficient balance.
Expected dry-run output: `router version 0.1.24`, `Fee bps 50`, `user USDC delta ~3.12e6` (100 CRO at fresh price), `FeeCollector USDC delta 0`, `expected fee 0`. Evidence: `../evidence/broadcast_dryrun.log` (local anvil fork at block 114,751,086; no real broadcast) and `../evidence/fork_live_test.log` (5 tests incl. honest control, bypass, negative controls, VVS flash-swap).
Explorer: `https://explorer.cronos.org/address/0xeC68090566397DCC37e54B30Cc264B2d68CF0489` (or blockscout.cronos.com), VVS pair `https://explorer.cronos.org/address/0xe61Db569E231B3f5530168Aa2C9D50246525b6d6`.

## Private mempool / ordering

Cronos EVM has **no canonical Flashbots Protect / MEV Blocker / public builder relay verified**. Mitigation: submit via your own/private Cronos RPC (`PRIVATE_RPC_URL`), single atomic tx, tight min-out/slippage, split size if needed. The tx only spends the caller's own CRO; a copycat cannot pull your funds (calldata has caller-bound `to`/value; no victim approval). Only sandwich/ordering of your own VVS route price is possible; value at risk is the swap's 0.3% fee + price impact (~$0.01 at 100 CRO).

## Rollback / exit plan

Single atomic `swap`; if it reverts state is unchanged except gas. If landed, USDC is in your wallet (no lock); selling/converting back to CRO/ETH incurs another VVS 0.3% + bridge ~1.5–2% cost and is value-destructive; do not attempt for profit. No protocol funds are held by the router (native balance 0 at pin); FeeCollector is an EOA holding 82.80 CRO with no unprivileged withdrawal path; owner-only `withdraw*`/`approveErc20`/`updateCode` are gated (verified in fork negative controls).
