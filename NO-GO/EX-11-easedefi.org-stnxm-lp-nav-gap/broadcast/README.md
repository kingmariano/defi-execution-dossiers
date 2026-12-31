# EX-11 — Easedefi / Armor stNXM virtual-LP NAV gap — guarded broadcast package

**Verdict context: NO-GO (`no_go`)** — the package is complete and guarded for reproducibility / holder-only use, but the ordinary external-capital path nets **~$3.43 all-in at block 26682321**, below the $5 threshold, and requires ~$1,186 capital (> $500). See `../REPORT.md`.

## What the path does

Ethereum mainnet (chain id 1). `stNXM` ERC-4626 vault `0x5B423e07dFBA087D72840851F63A51CBe1967CdA` owns a Uniswap V3 `wNXM/stNXM` LP NFT (`1179242`) whose virtual `stNXM` is excluded from `totalSupply()` and valued at the pool TWAP, not vault NAV. Buying stNXM from the protocol-owned pool below NAV and redeeming after `withdrawDelay=172800` seconds (2 days) transfers value from existing stNXM holders to the buyer.

- Stage `request` (T0): wrap ETH → WETH → buy wNXM on Uniswap V3 0.3% pool → buy stNXM on the target pool (fee 500) → call `stNXM.redeem(shares, sender, sender)` (creates a 2-day withdrawal request).
- Stage `finalize` (T0 + 172800 s, within 1 day after ready): call `stNXM.withdrawFinalize(sender)` → sell wNXM → WETH on Uniswap V3 0.3% pool → unwrap WETH to ETH.

The signed-stage script uses `vm.startBroadcast(vm.envUint("PRIVATE_KEY"))`; no key is stored here. Default `./run.sh` is dry-run and **never broadcasts**.

## Files

- `script/Ex11Ease.s.sol` — Foundry script (`EX11_STAGE=request|finalize`; `EX11_PREFLIGHT_ONLY=1` read-only mode; `vm.startBroadcast` only for real stages).
- `test/Ex11Fork.t.sol` — local fork dry-run (`forge test`) with `vm.deal` test funds and `vm.warp(withdrawDelay+1)`; no key.
- `run.sh` — guarded wrapper: chain-id check, live read-only preflight, dry-run default, confirmation env gate, sender balance check.
- `submit.sh` — broadcast-only wrapper requiring `CONFIRM_BROADCAST=YES_BROADCAST_EX11`.
- `unsigned_tx.json` — unsigned transaction template for wallet/calldata inspection (no keys, no nonces, dynamic calldata noted).
- `foundry.toml` + vendored `lib/forge-std/` (not part of verdict `files` list).

## Addresses and explorer links

| Role | Address | Explorer |
|---|---|---|
| stNXM proxy (target) | `0x5B423e07dFBA087D72840851F63A51CBe1967CdA` | https://etherscan.io/address/0x5B423e07dFBA087D72840851F63A51CBe1967CdA |
| stNXM implementation | `0xAAf02d93686107CE2793b90f33C86bdA2Ea9E5f3` | https://etherscan.io/address/0xAAf02d93686107CE2793b90f33C86bdA2Ea9E5f3 |
| stNXM/wNXM V3 pool (fee 500) | `0xfD5bAEBc1b49b870BA8BCFC11c1F4e085C4B2Fbc` | https://etherscan.io/address/0xfD5bAEBc1b49b870BA8BCFC11c1F4e085C4B2Fbc |
| StNxmOracle | `0x3ce04FFcFa90653e932578345e70905D4768112C` | https://etherscan.io/address/0x3ce04FFcFa90653e932578345e70905D4768112C |
| wNXM/WETH V3 0.3% pool (venue) | `0xC02D0fA00C0bEC48186026c71da2E54Ebf680139` | https://etherscan.io/address/0xC02D0fA00C0bEC48186026c71da2E54Ebf680139 |
| wNXM/WETH Uniswap V2 pair | `0x23bFf8ca20AAc06EFDf23cEe3B8ae296A30Dfd27` | https://etherscan.io/address/0x23bFf8ca20AAc06EFDf23cEe3B8ae296A30Dfd27 |
| Uniswap V3 SwapRouter | `0xE592427A0AEce92De3Edee1F18E0157C05861564` | https://etherscan.io/address/0xE592427A0AEce92De3Edee1F18E0157C05861564 |
| wNXM | `0x0d438F3b5175Bebc262bF23753C1E53d03432bDE` | https://etherscan.io/address/0x0d438F3b5175Bebc262bF23753C1E53d03432bDE |
| WETH | `0xC02aaA39b223FE8D0A0e5C4F27eAD9083C756Cc2` | https://etherscan.io/address/0xC02aaA39b223FE8D0A0e5C4F27eAD9083C756Cc2 |

## Environment variables (names only)

`RPC_URL` (required; must return chain id 1), `PRIVATE_KEY` (required for `--broadcast`; optional for dry-run), `CONFIRM_BROADCAST` (must equal `YES_BROADCAST_EX11` for broadcast), `EX11_STAGE` (`request` default or `finalize`), `EX11_WETH_IN` (default `800000000000000000` = 0.8 ETH; guard range `(0, 2 ether]`), `EX11_MIN_WNXM_OUT` (default `1` wei), `EX11_MIN_WETH_OUT` (default `1` wei), `FORK_URL` (only for optional `forge test` fork sim).

Never place a real key or a key-bearing RPC URL in any file. Use `export PRIVATE_KEY=...` locally only; `.env` is not shipped.

## Exact commands

Run from this `broadcast/` directory:

```bash
# 1) READ-ONLY PREFLIGHT + DRY-RUN (default, no key required when PRIVATE_KEY unset)
export RPC_URL="https://ethereum-rpc.publicnode.com"   # any chain-1 RPC; use your own/private endpoint if desired
./run.sh --dry-run --stage request

# 2) OPTIONAL full local fork simulation (vm.deal test funds, no signing/broadcast)
./run.sh --fork-sim

# 3) DRY-RUN forge-script simulation from sender (no --broadcast sent)
export PRIVATE_KEY="0x..."   # local only
./run.sh --dry-run --stage request

# 4) PRIVATE-MEMPOOL BROADCAST — STAGE A (T0 request), after exporting real key locally
export RPC_URL="REDACTED"            # Flashbots Protect; alternative https://rpc.mevblocker.io
export PRIVATE_KEY="0x..."
export CONFIRM_BROADCAST="YES_BROADCAST_EX11"
./run.sh --broadcast --stage request
# or directly:
# FOUNDRY_SCRIPT=script/Ex11Ease.s.sol:Ex11Ease forge script script/Ex11Ease.s.sol:Ex11Ease --rpc-url "$RPC_URL" --broadcast --slow -vvvv

# 5) STAGE B (T0 + 172800 s, within 1 day after ready) finalize + sell + unwrap
export RPC_URL="REDACTED"
export CONFIRM_BROADCAST="YES_BROADCAST_EX11"
./run.sh --broadcast --stage finalize
```

### Private mempool / MEV route (mandatory on Ethereum)

- Preferred: **Flashbots Protect** RPC `REDACTED` (set `RPC_URL` to it for `--broadcast`; no API key). Transactions are submitted privately to Flashbots builders; does not guarantee bundle inclusion.
- Alternative: **MEV Blocker** `https://rpc.mevblocker.io` or **bloXroute** protected endpoint (may need account), or builder `eth_sendBundle` to `https://relay.flashbots.net` for a bundle. `cast`/`forge` command pattern:
  `RPC_URL=REDACTED CONFIRM_BROADCAST=YES_BROADCAST_EX11 ./run.sh --broadcast --stage request`.
- Do **not** submit Stage A to a public mempool: a searcher can front-run/sandwich the stNXM/wNXM V3 swap or copy the buy-below-NAV arb. Stage A and Stage B cannot be bundled together (2-day gap); Stage B `withdrawFinalize` is permissionless and pays the sender, so front-running Stage B does not steal funds, but sell of wNXM should still use private RPC.

## Expected output

- `./run.sh --dry-run --stage request` with no key prints `EX11 preflight-only OK`, chain id 1, block number, NAV ≈ `963246442798097978`, TWAP ≈ `950471159306118571`, discount ≈ `12775283491979407` (1.33% of NAV), `paused=false`, `withdrawDelay=172800`, and pending request zeros.
- `./run.sh --fork-sim` executes the full local cycle at the current fork block; expected net is approximately **+0.0025 WETH** before 2-day opportunity cost at current low basefee (block 26682321: +0.0025286 WETH after gas with 0.8 ETH in; all-in after 2-day 5% opportunity cost ≈ +0.00231 WETH ≈ **$3.43**). The test asserts `endEth > startEth` at the fork state gas price.
- Stage `request` receipt logs `EX11 request recorded`, `requestTime`, `readyTime` and `finalize expiry` (readyTime + 1 day). If finalize is late (> expiry), `withdrawFinalize` returns shares instead of wNXM; profit is lost (gas only).

## Abort conditions (hard checks in run.sh / script)

- `cast chain-id` ≠ `1`.
- `stNXM.paused()` is `true`.
- `stNXM.withdrawDelay()` ≠ `172800`.
- `convertToAssets(1e18)` ≤ oracle TWAP/1e18, or discount < `0.01e18` wNXM/stNXM.
- Basefee above ~1.2 gwei (economic break-even at 30 wNXM V2 route is ~1.186 gwei; at current low fee path is positive). *Recommended manual abort*: if current expected net after all costs is < $5, do not broadcast (this package is NO-GO for that reason). If basefee spikes, gas can consume the entire gross (`gross ~0.0025–0.0027 WETH`).
- `EX11_WETH_IN` outside `(0, 2 ether]`, or sender ETH balance ≤ `EX11_WETH_IN` + gas.
- Stage `finalize`: no pending withdrawal request; `block.timestamp < requestTime + withdrawDelay`; `block.timestamp > requestTime + withdrawDelay + 1 days`; wNXM received = 0.
- Router returns 0 / below `EX11_MIN_*`; V3 pool no liquidity/revert.
- Any unexpected RPC chain mismatch or owner pause during the 2-day window: abort finalize; request can expire back to shares (gas loss) if paused past expiry.

## Cross-chain funding / repatriation

Treasury chain is Ethereum mainnet = target chain (chain id 1). **ETH → chain route: none** (native ETH from treasury; 0 bridge fee, instant, no minimum). **Chain → ETH route: none** (profit is WETH on Ethereum; call `WETH.withdraw(amount)` to unwrap to native ETH, gas only, e.g. via step 9 in `unsigned_tx.json`). Gas token is native ETH; already treasury asset, no acquisition needed. Fallback if capital is on another chain: bridge to Ethereum via native rollup bridge / Across / Stargate (not needed here and not priced into net). CEX wNXM liquidity/withdrawal is **UNVERIFIED**; on-chain V2/V3 exit is used (~$45.12–$45.16 per wNXM at block 26682321 vs CoinGecko/DefiLlama $47.78, which is ~5.8% higher and not relied on).

## Rollback / exit if a tx lands but the next fails

1. **Request stage partially lands** (WETH wrapped, wNXM bought, or stNXM bought, but redeem not submitted): hold the tokens. You can call `stNXM.redeem(balance, sender, sender)` later (same block/next block) or sell stNXM/wNXM back via the pools; do not retry blindly. If stNXM bought but redeem fails because vault paused, cannot redeem while paused; wait for unpause or sell stNXM on the V3 pool (price impact/NAV risk).
2. **Redeem request lands** (`withdrawals[sender].shares > 0`): do not submit a second redeem; wait `requestTime + 172800` then `withdrawFinalize(sender)` within 1 day. Anyone can call finalize, but it always pays `sender`. If paused past expiry, finalize returns the stNXM shares (no wNXM profit); unpause then sell shares or re-request.
3. **Finalize lands but sell fails** (router revert/insufficient min out): you hold wNXM; approve/swap later via V3 0.3% pool or V2 pair, or hold wNXM. Unwrap WETH separately with `WETH.withdraw(balance)`.
4. **Gas/basefee spike / slippage:** transaction reverts atomically; only gas lost. Worst-case loss is bounded by principal at risk (~$1,186 for 0.8 ETH external optimum; ~$455 for the 10-wNXM budget size) plus gas and 2-day opportunity cost; holder route inventory at risk ~$2,256 (50 wNXM).
