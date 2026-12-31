# EX-45 broadcast package — Skate Fi / Range Protocol VaultLib burn() fee leak (Mantle)

**Verdict: NO-GO (`no_go`). Do not broadcast for profit.** The bug is real and live on Mantle,
but maximum extractable value is **$0.0989 gross at f→1** (fork-verified **$0.04946 gross /
$0.03452 net after gas at mult=1**; **$0.09131 gross / $0.07637 net after gas at mult=12
with ~$457.71 capital**), below the $5 threshold and less than the cost of funding/repatriating
capital from Ethereum. This package is complete and guarded in case state changes/fees accrue
or the parent needs the template. Never broadcast unless you intend to spend gas; see REPORT.md.

## What it does

`src/SkateFeeLeakExecutor.sol` is an atomic mint+burn executor for Range/Skate `VaultLib.burn()`.
The deployed `VaultLib` (implementation `0xfd1bFd323332002403A299Ea061305251B400fA8`, library
`0xe621D00cB578bCaC68896E55D60a20317c893E55`) caches `managerBalanceX/Y` before `_withdraw()`
collects pool fees, then pays the burner a fraction of **gross** newly collected fees instead
of net-of-performance-fee fees. The extra is `f * performanceFee/10000 * grossFee`.
`executor.execute()` pulls the exact proportional USDT/WMNT capital from `msg.sender`, mints
`mintAmount` shares, burns all shares in the same transaction, enforces `minProfitX/Y`, and
returns all tokens to `msg.sender`.

## Files

- `foundry.toml` — Foundry project config (solc 0.8.26).
- `src/SkateFeeLeakExecutor.sol` — atomic executor contract.
- `script/SkateExploit.s.sol` — guarded Forge broadcast script (reads `PRIVATE_KEY` / `SENDER`
  and RPC from env; checks chain id 5000, proxy/impl code hashes, EIP-1967 slot, pause state,
  fees, balances).
- `test/SkateForkControls.t.sol` — pinned fork verification + 4 independent negative controls
  + 1000-run fuzz.
- `run.sh` — chain-id check, read-only preflight, **dry-run by default**, `CONFIRM_BROADCAST=YES`
  gate and `PRIVATE_KEY` requirement for broadcast.
- `unsigned_tx.json` — unsigned 4-tx template (deploy, 2 approvals, execute); replace
  `<SENDER>` / `<DEPLOYED_EXECUTOR_ADDRESS>` / nonces; no keys or signatures.
- `calldata.json` — ABI calldata for execute/approve/mint/burn and creation bytecode.
- `lib/forge-std/` — vendored test/script library (not authored here; may be removed if desired).

## Addresses (Mantle mainnet, chain id 5000)

| Item | Address |
|---|---|
| Vault proxy (EIP-1967 UUPS) | `0x9cB639eB1320552B3f5a288549A5b6aB0BE9623B` |
| Implementation | `0xfd1bFd323332002403A299Ea061305251B400fA8` |
| Linked VaultLib | `0xe621D00cB578bCaC68896E55D60a20317c893E55` |
| Factory | `0xCCA961F89a03997F834eB5a0104efd9ba1f5800E` |
| Manager | `0x84b43ce5fB1FAF013181FEA96ffA4af6179e396a` |
| tokenX = USDT (6 dec) | `0x201EBa5CC46D216Ce6DC03F6a759e8E766e956aE` |
| tokenY = WMNT (18 dec) | `0x78c1b0C915c4FAA5FffA6CAbf0219DA63d7f4cb8` |
| iZiSwap pool | `0xCdDf50c3DfAc95939167eff4c05D38781f549Ea9` |
| Pool points | left 267180 / right 287220 |
| Proxy runtime keccak | `0x47306120746ee5ae11a4ea8e75e1e77047ab5cc526bc706330007703375489de` |
| Impl runtime keccak | `0x2d797c5402d2f4b65f1d8aea363f8d47f4b63118272f3efbf00547fbdfa4694a` |

Explorer: `https://mantlescan.xyz/address/0x9cB639eB1320552B3f5a288549A5b6aB0BE9623B`

## Environment variables (names only; never commit values)

- `RPC_URL` — Mantle RPC endpoint (chain id 5000; e.g. `https://rpc.mantle.xyz` or your provider).
  Do not embed an API key in any committed file.
- `PRIVATE_KEY` — only required for real broadcast; read by the Forge script via `vm.envUint`.
  Never put it in `run.sh`, JSON, README, shell history, or a public command line.
- `SENDER` — your address for read-only dry-run when `PRIVATE_KEY` is not exported.
- `MINT_MULT` — optional integer multiplier of current `totalSupply` (default `1`). Use `12`
  for the ~$500-budget optimum (capital ~$457.71, net ~$0.076 on Mantle before bridge costs).
- `MINT_AMOUNT` — optional explicit mint amount override (overrides `MINT_MULT`).
- `MIN_PROFIT_X` / `MIN_PROFIT_Y` — optional abort floors in raw token units (default `1` each).
- `CONFIRM_BROADCAST` — must be exactly `YES` to pass `--broadcast` to `forge script`.

## Exact commands

```bash
cd broadcast
export RPC_URL="https://rpc.mantle.xyz"       # or your Mantle RPC
export SENDER="0xYourAddress"                  # read-only dry-run (must hold USDT/WMNT)
# Dry-run (default; no key needed, no tx sent):
./run.sh
# Raw Forge equivalent (dry-run without --broadcast):
SENDER=0xYourAddress forge script script/SkateExploit.s.sol:SkateExploit --rpc-url "$RPC_URL" -vvvv
# Optional fork verification (read-only; public RPC):
MANTLE_RPC_URL="$RPC_URL" forge test --match-contract SkateForkControls -vv
```

Only if you deliberately intend to broadcast and accept the economics:

```bash
cd broadcast
export RPC_URL="https://rpc.mantle.xyz"
export PRIVATE_KEY="..."        # kept in env only; never echoed or stored
export MINT_MULT=12             # optional; default 1
CONFIRM_BROADCAST=YES ./run.sh
# Raw Forge equivalent (only after CONFIRM_BROADCAST gate; never run without intent):
# SENDER/PRIVATE_KEY in env; forge script script/SkateExploit.s.sol:SkateExploit --broadcast --slow --rpc-url "$RPC_URL" -vvvv
```

`run.sh` runs a chain-id == 5000 check, checks EIP-1967 implementation slot, pause state,
performance fee and live net fee, prints preflight values, and then invokes `forge script`
without `--broadcast` unless `CONFIRM_BROADCAST=YES` and `PRIVATE_KEY` are set. The script itself
also checks proxy/impl code hashes, `managingFee == 0`, `getCurrentFees > 0`, sender token
balances, and `minProfit` floors; any mismatch reverts before signing/broadcast.

## Expected output (at pinned block 104884369 / current state)

Preflight: `chain=5000 impl=0xfd1bfd323332002403a299ea061305251b400fa8 paused=false performanceFee=1000 netFeeX=660337`

Script logs:
`totalSupply=18779244839`, `mintAmount=18779244839` (mult=1), `needUSDT_units6=10031104`,
`needWMNT_wei18=146848141073480852269`, `netFeesUSDT_units6=660337`,
`netFeesWMNT_wei18=1204111740905610563`.
Fork-verified result at mult=1: `outX=10067789` (profit **36,685 USDT units**),
`outY=146915036170197830632` (profit **66,895,096,716,978,363 WMNT wei**); gas total 1,559,700
(deploy 740,526 + approvals 99,090 + execute 720,084) at 50.001 gwei = 0.0779814 MNT =
**$0.014934**; gross $0.049458; **net on Mantle $0.034523**.
At mult=12: profit 67,726 USDT units + 123,498,631,699,235,607 WMNT wei; gross $0.091306;
net on Mantle **$0.076372** after $0.014934 gas.

## Abort conditions (do not proceed / let script revert)

- Wrong chain id (anything other than 5000).
- Proxy or implementation codehash changed, or EIP-1967 impl slot != `0xfd1bFd...`.
- Vault `paused() == true`, `performanceFee() != 1000`, `managingFee() != 0`.
- `getCurrentFees() == (0,0)` (already collected/fixed or front-run).
- Sender USDT/WMNT balance below required capital (`needX/needY`), or allowances/transfer fail.
- `profitX < mintedX + MIN_PROFIT_X` or `profitY < mintedY + MIN_PROFIT_Y` (execute reverts
  atomically).
- Any bridge quote/slippage/route failure before funding; do not bridge if net estimate negative.

## Rollback / recovery if a transaction lands or fails

- Deploy tx lands only: no risk; contract is inert until `execute` is called. Approvals to it are
  harmless (it only pulls from `msg.sender`, not arbitrary owners).
- Deploy + approvals land, `execute` reverts (e.g., fees were front-run/collected): no shares
  remain in the executor because mint+burn are atomic inside `execute`; no principal is lost,
  only gas (~$0.015). You can retry `execute` later if new fees accrue, or abandon.
- `execute` lands: mint+burn completed atomically; principal + leaked fee already transferred
  back to sender; no shares or approvals to clean up (optional revoke approvals to executor).
- If you build the direct EOA variant outside this package (approve vault -> mint -> burn in
  separate txs) and are left holding vault shares, call `burn(shares,[0,0])` to exit; do not
  leave shares unprotected.

## Private mempool / MEV route (mandatory)

- **Mantle has no public mempool by design**: docs state "in Mantle v2 Tectonic, the tx pool is
  designed to be private ... send the transaction to the sequencer ... sequencer will process
  transactions in the order of their base fee and priority fee" (evidence/mantle_docs_excerpt.txt).
  Submit the exploit transactions via your Mantle RPC (`RPC_URL`) that forwards to the sequencer.
  There is no verified permissionless Flashbots/MEV Blocker/builder endpoint on Mantle; do not
  assume one. Flashbots Protect (`REDACTED`) and MEV Blocker
  (`https://rpc.mevblocker.io`) are **Ethereum L1** routes only (use them only for the L1 bridge
  approval/deposit transactions if bridging from Ethereum).
- **Atomicity**: the `execute` transaction does mint+burn in one tx; approvals and deploy are
  separate but risk-free (approvals only authorize the inert executor to pull from caller). Do not
  announce the target/timing; keep priority fee modest but sufficient for inclusion. If another
  searcher captures the accrued fees before `execute`, `execute` reverts on the minProfit guard.
- **Copycat analysis**: a searcher who sees the target state on-chain can replicate the same
  `mint`+`burn` with their own capital and capture the same $0.09; because fees are collected once
  and state is public, first-inclusion wins. The bug is permissionless, atomically stealable, and
  the full accrued fee is visible via `getCurrentFees()`/state; competition is the main execution
  risk. Private sequencer pool reduces public visibility but does not prevent sequencer-visible
  orderflow or a faster bot watching the vault/pool.

## Cross-chain funding/repatriation (ETH treasury) — summary

- ETH → Mantle official canonical: `L1StandardBridgeProxy` `0x95fC37A27a2f68e3A647CDc081F0A89bb47c3012`
  (Ethereum; `l2TokenBridge()` = `0x4200000000000000000000000000000000000010`; messenger
  `0x676A795fe6E43C17c668de16730c3F690FEB7120`); deposit ETH/ERC20, L1 gas + L2 gas, ~minutes,
  no protocol fee; L2->L1 canonical withdrawal uses `L2StandardBridge` and
  `OptimismPortalProxy` `0xc54cb22944F2bE476E02dECfCD7e3E7d3e15A8Fb`, 12h finalization (7d fallback
  if ZK pipeline fails). Explorer: `https://etherscan.io/address/0x95fC37A27a2f68e3A647CDc081F0A89bb47c3012`,
  `https://mantlescan.xyz/address/0x4200000000000000000000000000000000000010`.
- Fast route (LiFi/Relay quote 2026-12-22): 0.03 ETH ≈ $44.59 -> 0.231198 WMNT; LiFi fixed fee
  $0.1115 + Relay gas/service $0.1170 + L1 gas $0.0714, duration 4 s; 0.35 ETH ≈ $520 -> 2701.27
  WMNT with $1.327 total fee + $0.066 gas, ~105 s (Squid). Aggregator diamond address
  `0x1231DEB6f5749EF6cE6943a275A1D3E7486F4EaE` on Mantle (code verified 5,176 bytes).
- Gas token / token acquisition: bridge ETH to native MNT or WMNT, wrap MNT -> WMNT via WMNT
  `deposit()` (or keep bridged WMNT), swap ~24% of value to USDT via Merchant Moe V2 MNT/USDT
  pool (v22 fee 25, ~$1.23M TVL per Aave governance forum; exact router not independently
  verified here) or LiFi/Relay aggregator; fallback CEX withdrawal (Binance/OKX support Mantle
  MNT network; KYC/counterparty risk).
- Mantle → ETH fast route: LayerSwap/LiFi quote 0.10 USDT -> 0.00003912 ETH, fee $0.0412 +
  gas $0.0026, 25 s; fallback canonical 12h withdrawal or CEX.
- **Net after bridge**: funding alone costs $0.23 at $38-scale and $1.33 at $500-scale, versus
  maximum exploit profit $0.0989; returning $0.08-0.09 via LayerSwap/Relay costs ~$0.04+ before
  L1 gas, and canonical withdrawal's prove/finalize L1 gas can exceed profit. All-in from the
  Ethereum treasury is **negative**; see REPORT.md §2 for full arithmetic.
