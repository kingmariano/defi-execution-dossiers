# EX-112 BBBFi Launchpad — guarded broadcast package (XDC Network, chain id 50)

**Verdict: NO-GO (`no_go`).** The bug is live and reproducible, but the economic ceiling is below the $5 minimum: all WETH sitting in all six vulnerable pairs is **123.70303797585917283 WETH = $3.06** at live XDC $0.02477277, and the live optimized net after gas is only **3.577 XDC ≈ $0.0886** (13.5 gwei gas). Standalone XDC→ETH repatriation is impossible at this size (WanBridge min quota 12.8 XDC and min fee 8 XDC). This package is complete so the path is auditable/reproducible; do not broadcast unless you explicitly accept a sub-$0.10 result for research.

## Contracts (XDC mainnet, chain id 50)

| Role | Address | Explorer |
|---|---|---|
| BBBPumpFun (main) | `0x2E24BFdE1EEDa0F1EA3E57Ba7Ff10ac6516ab5Ec` | https://xdcscan.com/address/0x2E24BFdE1EEDa0F1EA3E57Ba7Ff10ac6516ab5Ec |
| WETH (wrapped native XDC) | `0x951857744785E80e2De051c32EE7b25f9c458C42` | https://xdcscan.com/address/0x951857744785E80e2De051c32EE7b25f9c458C42 |
| SHIFU token / SHIFU-WETH pair | `0x8a731E5cED8B35E9106630989D98Cc08C5BB9768` / `0x70C0d7A6493C4510039932EC28A5a3934B65BeCA` | https://xdcscan.com/address/0x70C0d7A6493C4510039932EC28A5a3934B65BeCA |
| Test2 old pump / token / pair | `0x19Ba186Ae80897b9565109DdAE8D58EF26A88Ff5` / `0x7a1f34acc9e045f06157dc1f8164c3c0972ebee9` / `0xe31caa1a584f17e02dff455ffcee1d4743801a99` | https://xdcscan.com/address/0xe31caa1a584f17e02dff455ffcee1d4743801a99 |
| FB old pump / token / pair | `0x3ff5ed2b7352d57790cbfe312c80cc5f97daf103` / `0x4998aae2d70f4e9288089ead8062d1b67cbb9cd8` / `0x34569ed49f8e1995ad119321aaaba01154ca74f2` | https://xdcscan.com/address/0x34569ed49f8e1995ad119321aaaba01154ca74f2 |
| gp old pump / token / pair | `0x5F3FdF68f68d10b5B83670A061cd34d9EdfE75CD` / `0x177467a2269844a20b62d252aa8995aef42a37d6` / `0xbe57e3817b54f7967151cab2bf44dc8d3d9bda3c` | https://xdcscan.com/address/0xbe57e3817b54f7967151cab2bf44dc8d3d9bda3c |
| GC old pump / token / pair | `0xB15179b1D4B1dd2Ce5C93ea2CA7E54b1c716E0Bc` / `0x19087969e88d144edf63f70fe6eaf20c651b3959` / `0x5724a29f336e97bb8ccf766f812c06d89e031b1d` | https://xdcscan.com/address/0x5724a29f336e97bb8ccf766f812c06d89e031b1d |
| Snapshot holder SHIFU (snap 19) | `0x4A559132f7105fF9DA5dD199cEc6Ed9402F2B358` | https://xdcscan.com/address/0x4A559132f7105fF9DA5dD199cEc6Ed9402F2B358 |
| Snapshot holder old-family (snaps 14-17) | `0x2475Dcd4Fe333bE814Ef7C8f8CE8A1E9B5FcDEA0` | https://xdcscan.com/address/0x2475Dcd4Fe333bE814Ef7C8f8CE8A1E9B5FcDEA0 |

## Files

- `src/BBBClaimExploit.sol` — beneficiary-only helper: `claimOnly` (loop `claim(index,account)`), `claimAndSwap` (loop claims then sells all token balance into token/WETH pair with `minWethOut`), `sweep` (unwraps WETH→XDC to beneficiary).
- `script/Execute.s.sol` — Foundry script (`vm.startBroadcast(pk)`), reads `PRIVATE_KEY` only from env; checks chain 50, code hashes, reserves, sender XDC ≥11; runs optimized claims: SHIFU 9,000 + 9,000 + 8,921 (split for 420M block gas limit), Test2 255, FB 290, gp 299, GC 400, then sweep.
- `run.sh` — guarded launcher: dry-run by default; `--broadcast` requires `CONFIRM_BROADCAST=YES` and `PRIVATE_RPC_URL`; checks chain id, pump codehash, sender XDC balance.
- `submit.sh` — alias wrapper for `run.sh`.
- `unsigned_txs.json` — unsigned dry-run templates (deploy bytecode + 8 calls) and selectors. No signatures/keys.

## Environment variables (names only; never store/echo values)

- `RPC_URL` — XDC read/simulation RPC (chain id 50).
- `PRIVATE_KEY` — executor key; keep local; never commit.
- `PRIVATE_RPC_URL` — only for live broadcast: your own/validator XDC node (see private mempool section).
- `CONFIRM_BROADCAST` — must be `YES` for `--broadcast`.
- `MIN_XDC_WEI` — optional preflight override (default `11000000000000000000` = 11 XDC).

## Exact commands

```sh
cd execution-campaign/reports/EX-112-bbbfi-launchpad-claim-key-mismatch/broadcast
# export RPC_URL=... ; export PRIVATE_KEY=...   (names only; do not paste values into files)
./run.sh --dry-run
# live broadcast only after reading the NO-GO verdict and confirming the low expected value:
CONFIRM_BROADCAST=YES PRIVATE_RPC_URL="$OWN_XDC_NODE_RPC" ./run.sh --broadcast
```

## Expected output

- Preflight: `Preflight OK: chain=50 pump_hash=0x5f8a24a4994b1a888df8043057db7a9c5489f91df760a97bc64bc31607de816f sender=<addr> xdc_balance=<wei> required=11000000000000000000`.
- Simulation: 9 transactions (CREATE helper + 2× `claimOnly` + 5× `claimAndSwap` + `sweep`); call trace shows claim mints, WETH out per pool, and final native XDC sweep. At fresh pin 110708549 and 13.5 gwei: gross WETH out ≈ **14.3098386636 WETH** (SHIFU 11.3769, Test2 0.3630, FB 0.8774, gp 0.8735, GC 0.8191), gas ≈ **794,996,516** → **10.7325 XDC**, net ≈ **3.5774 XDC ≈ $0.0886**.
- Dry-run evidence on local XDC fork: `../evidence/broadcast_dryrun_summary.log` (preflight + 9 tx summaries; full 56MB trace omitted). `../evidence/broadcast_gate_abort.log` shows `--broadcast` without confirmation aborts exit 2.

## Abort conditions (any one → stop; do not force-broadcast)

- `RPC_URL`/`PRIVATE_RPC_URL` chain id ≠ 50.
- Pump codehash ≠ `0x5f8a24a4994b1a888df8043057db7a9c5489f91df760a97bc64bc31607de816f` or pair codehash ≠ `0x656e6e4860fb27346d7589830f68167a8dcd1504b4ee56b8d88b5b8d3d1d1f93`.
- SHIFU pair WETH reserve < `115632485297109724002` or Test2 pair WETH reserve < `490546755237608585` (another actor drained/swapped).
- Sender XDC balance < `MIN_XDC_WEI` (default 11 XDC).
- Any pool swap reverts `MIN_OUT` (pair changed >5% from script-computed expectation), `NO_TOKEN_BALANCE`, `PAIR_NOT_WETH`, or claim reverts.
- `CONFIRM_BROADCAST != YES` or `PRIVATE_RPC_URL` unset in broadcast mode.

## Private mempool / front-running route

- **XDC has no verified public Flashbots-style private relay/builder endpoint** as of 2026-12-24 (no documented Flashbots Protect/MEV Blocker/bloXroute/Merkle/Titan support for chain 50). Use `PRIVATE_RPC_URL` pointing to your own full/validator node (or a trusted validator RPC) to avoid public-mempool gossip; if unavailable, **do not broadcast** — the opportunity is tiny and public front-running/copying only worsens it.
- Copycat analysis: the helper is beneficiary-only, so nobody can call it to steal tokens/WETH held between txs. A copycat can deploy its own helper and call `claim` with the same victim account; because the guard checks `claimed[msg.sender][index]` and the write goes to `claimed[account][index]`, another caller does **not** block the victim's flag for our helper and the mint is unlimited. A copycat racing the same pair swaps can only move the pair price and reduce our `MIN_OUT` outcome (then our tx aborts). Because flow is split across blocks (SHIFU 759.9M gas > 420M block gas limit), state can change between slices; `MIN_OUT` and reserve checks limit loss to gas already spent (~0.25 XDC for the first slices if aborted).
- Ordering mitigation: do SHIFU `claimOnly` slices first (no pair impact), then final `claimAndSwap` and old pools; each claim-and-swap tx is atomic; use private/trusted RPC; do not retry after `MIN_OUT`.

## Cross-chain funding / repatriation (ETH treasury)

- **ETH → XDC gas token:** WanBridge USDT pair 133 (`ETH USDT -> XDC xUSDT`): live `minQuota=0.4 USDT`, `operationFee=0.2% min 0.2 USDT`, `networkFee=0.0000048 ETH`; then swap xUSDT→XDC on XSwap V2 pair `0x2f9423c785734f27b5cad494948e98c4e4e8a4e0` (live reserves ≈230,512 WXDC / 5,808.79 xUSDT). Sending ~0.6 USDT nets enough xUSDT for ~16 XDC (> needed 10.8 XDC); all-in funding floor ≈ **$0.62**. Alternative: USDC pair 136 (same fee structure); `xETH` (pair 135) exists but no xETH/WXDC V2 pool was found on checked factories. Fallback: CEX XDC withdrawal (Kraken/Bybit/Bitget/Gate/KuCoin list XDC/USDT per CoinGecko; exact withdrawal fee/min UNVERIFIED).
- **XDC → ETH profit:** standalone profit 3.58 XDC (~$0.089) is **below WanBridge XDC→WAN/BNB minQuota 12.8 XDC** and below its fee floor 1.6 XDC networkFee + 6.4 XDC min operationFee = 8 XDC ($0.198); USDC route (pair 1156) requires ≥0.4 USDC and opFee min 0.2 USDC, also > profit. Only if piggybacked on a larger existing bridge transfer (>3,200 XDC) does the 0.2% marginal opFee (~0.007 XDC) leave ~3.57 XDC value. **Standalone realizable value to ETH treasury ≈ $0.**

## Rollback / exit plan

- Helper retains no funds after normal `sweep`; if a mid-sequence tx aborts, any minted tokens/WETH stay in the helper and only `beneficiary` can call remaining `claimAndSwap`/`sweep`. No external approvals are granted by the helper. Gas already spent is sunk (~0.13 XDC per 9,000-claim slice); do not retry after `MIN_OUT` or if reserves changed — re-run preflight/fork simulation first.
