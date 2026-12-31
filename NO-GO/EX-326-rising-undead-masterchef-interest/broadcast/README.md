# EX-326 Rising Undead — guarded broadcast package (Kava EVM, chain id 2222)

**Verdict: NO-GO (`no_go`).** The contract bug is real and fork-confirmed at fresh pin **24178357** (hash `0x5c5ae301de4c93f7e3aff64d289001708149b71b52a475e07b5dce0de86a8fb0`, 2026-12-30T02:39:46Z): `MasterChef 0xc732471083342a842a728221878327c8DeE8aEDB` pays 29.000000 anyUSDT + 0.900800 anyUSDC (face value $29.90) from principal. **But realizable exit is only ~$0.056** (2.0977 WKAVA across shallow Kava DEX pools), flash-swap-net only ~$0.022, and acquisition of the required large-deposit tokens costs ~$77.63 (2,765.49 WKAVA for 5,846.77 anyUSDT + 133.70 WKAVA for 181.61 anyUSDC). Executing is not economically viable; this package exists only for audit reproducibility.

## Addresses (live at block 24178357)
| Role | Address | Explorer |
|---|---|---|
| MasterChef (target) | `0xc732471083342a842a728221878327c8DeE8aEDB` | https://kavascan.com/address/0xc732471083342a842a728221878327c8DeE8aEDB |
| anyUSDT (pid 1, 6dp) | `0xB44a9B6905aF7c801311e8F4E76932ee959c663C` | https://kavascan.com/address/0xB44a9B6905aF7c801311e8F4E76932ee959c663C |
| anyUSDC (pid 0, 6dp) | `0xfA9343C3897324496A05fC75abeD6bAC29f8A40f` | https://kavascan.com/address/0xfA9343C3897324496A05fC75abeD6bAC29f8A40f |
| WKAVA exit asset | `0xc86c7C0eFbd6A49B35E8714C5f59D99De09A225b` | https://kavascan.com/address/0xc86c7C0eFbd6A49B35E8714C5f59D99De09A225b |
| Exit pair Elk USDT/WKAVA | `0x6cBf15088EfF0C9039f57ab134aFC9A244AfB7A3` | https://kavascan.com/address/0x6cBf15088EfF0C9039f57ab134aFC9A244AfB7A3 |
| Exit pair Surfswap USDT/WKAVA | `0xAEeAF2936B831e16a9159eD68eC6ac207da612bd` | https://kavascan.com/address/0xAEeAF2936B831e16a9159eD68eC6ac207da612bd |

## Files
- `src/RisingUndeadExploit.sol` — owner-only staged helper: approve, `seed()` 1 unit each, `largeDeposit(usdt,usdc)`, `harvestAndWithdraw()`, `sweep()`.
- `script/Execute.s.sol` — Foundry script; default `STAGE=preflight` read-only; broadcast stages `deploy|approve|seed|largeDeposit|harvest` read `PRIVATE_KEY` from env only.
- `run.sh` — default dry-run preflight; broadcast requires `--broadcast` + `CONFIRM_BROADCAST=YES_BROADCAST_EX326` + `PRIVATE_KEY`.
- `submit.sh` — explicit guarded wrapper.
- `unsigned_txs.json` — unsigned step templates (no secrets).
- `foundry.toml` — solc 0.8.20; vendored `lib/forge-std/` unlisted.

## Env vars (names only)
`RPC_URL` (Kava EVM chain id 2222), `PRIVATE_KEY` (broadcast only, never write to files), `CONFIRM_BROADCAST=YES_BROADCAST_EX326`, `STAGE`, `FORK_BLOCK` (use 24178357 for dry-run), `EXPLOIT_ADDRESS` (after deploy), `LARGE_USDT_UNITS` (default 5846774193), `LARGE_USDC_UNITS` (default 181612903).

## Exact commands
```sh
cd execution-campaign/reports/EX-326-rising-undead-masterchef-interest/broadcast
export RPC_URL=https://evm.kava-rpc.com
# 1) DRY-RUN preflight at fresh pin (no key, no broadcast)
FORK_BLOCK=24178357 ./run.sh

# 2) Negative control: broadcast without confirmation must abort
./run.sh --broadcast

# 3) Staged live reproduction (NOT RECOMMENDED: NO-GO, net ~-$0.98 from ETH, ~$0.022 flash-net)
# Requires holding 5,846.774193 anyUSDT + 181.612903 anyUSDC (~$77.6 acquisition) or flash swaps.
CONFIRM_BROADCAST=YES_BROADCAST_EX326 STAGE=deploy ./run.sh --broadcast
EXPLOIT_ADDRESS=0x... STAGE=approve ./run.sh --broadcast
EXPLOIT_ADDRESS=0x... STAGE=seed ./run.sh --broadcast          # T0; wait 31 days
EXPLOIT_ADDRESS=0x... STAGE=largeDeposit ./run.sh --broadcast  # T0+2,678,398s
EXPLOIT_ADDRESS=0x... STAGE=harvest ./run.sh --broadcast       # T0+2,678,402s
```
## Preflight / abort conditions
- Chain id must be 2222; contract USDT balance must be nonzero and USDC balance nonzero; preflight asserts live values 29,000,000 / 900,800 units at pin. Any change aborts.
- `largeDeposit` requires `block.timestamp + 2 >= seedTime + 2,678,400`; `harvestAndWithdraw` requires `>= seedTime + 2,678,402`.
- Abort if exploit address missing or any tx reverts; no private keys in files/commands (use env).

## Expected dry-run output
`Preflight OK: Kava chain 2222; chef USDT=29000000 units, USDC=900800 units`; Forge script logs `PREFLIGHT OK chain=2222 chef=0xc732... usdtUnits=29000000`, `usdcUnits=900800`, `NO-GO: extracted 29 anyUSDT + 0.9008 anyUSDC exits for only ~$0.056...`.

## Funding / repatriation / private mempool / rollback
- ETH treasury → Kava: Stargate/Squid to Kava EVM (USDT/wETH/axlUSDC) or Binance KAVA withdrawal; swap to WKAVA/any tokens. Kava help center notes Axelar bridge pause risk (Nov-2026 advisory); fallback Stargate/Squid/CEX. Modeled fixed funding cost $1.00; actual quote UNVERIFIED.
- Kava → ETH: sell extracted anyUSDT/anyUSDC → WKAVA on Elk (`0x6cBf...`) + Surfswap (`0xAEeA...`), unwrap WKAVA→KAVA, bridge KAVA via Stargate/Squid/CEX or swap to axlUSDC (Equilibre `0x7a08...`) and bridge. Multichain anyUSDT/anyUSDC are depegged and not redeemable via dead Multichain bridge; direct DEX exit only ~$0.056 total.
- Private mempool: no Flashbots-style private relay verified for Kava EVM; use direct/own node or low-latency RPC; exploit is a deterministic non-competitive accounting path but NO-GO makes ordering irrelevant.
- Rollback/exit: helper holds only deposited tokens; if stage 2 or 3 reverts, principal is recoverable by calling `harvestAndWithdraw`/`sweep` only after wait; worst-case loss is gas (~$0.00014) + any acquired depegged token cost (~$77.6) + meager exit.
