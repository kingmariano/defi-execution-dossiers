# EX-172 Miner ERCX — xMINER batch-wrap share inflation — Ethereum (chainId 1) broadcast package

**Verdict: NO-GO · category `no_go` · pinned block `26702457` (hash `0xb2d226a1...c1a1ef`).**
**DO NOT broadcast for profit.** The bug is live and fork-reproducible: xMINER `0x335D87736b4693E5ED3e5C4f6C737A5a87aFA029` batch-wrap (`0x84c8a0b5`) mints shares for `N*1e18` underlying while pulling only `N*1e6` wei MINER; fork simulation at pin 26702457 returns **1,052.161680375729421314 MINER net in-kind** from 5e-9 MINER dust (gas ~$5.53). But **MINER has no exit liquidity**: DexScreener returns `pairs:null`; Uniswap V3 MINER/WETH 0.3% pool `0x6b7e...` holds 1 wei MINER / 2 wei WETH with `liquidity()=0`; 1% pool `0xb5f2...` holds 2,401.874 MINER / 0.0054259 WETH but `liquidity()=0` at tick `-887272`, selling 1 MINER reverts `SPL`, Quoter reverts; no Uniswap V2/Sushi/Pancake pair. **Realizable USD = $0.** Also, a third party already exploited/minted shares at block `26696743` (totalSupply 1,139.95 → 243,033.96 xMINER); live state changed vs dossier pin 26696400. Use this package for audit/reproduction only.

## Files
- `src/MinerExecutor.sol` — one-shot executor: approve MINER to xMINER, 3× batch-wrap (`N=1400`, `element=1_000_000` wei), unwrap all xMINER shares, transfer all MINER to beneficiary. Owner-only; includes `sweep(token)` recovery.
- `script/Exploit.s.sol` — preflight (chain 1, live keccak code hashes, `_nextTokenId` storage slot 4 in range, xMINER backing ≥100 MINER) + dry-run default (local fork, no key) + guarded broadcast branch reading `PRIVATE_KEY` from env.
- `run.sh` — default `--dry-run` (fork simulation, no key/broadcast); `--broadcast` requires `RPC_URL`, `PRIVATE_KEY`, `CONFIRM_BROADCAST=YES_BROADCAST_EX-172`, `EX172_ACK_NO_GO=YES_I_UNDERSTAND_NO_GO` and chain id 1.
- `submit.sh` — guarded broadcast wrapper requiring the same gates.
- `unsigned_tx.json` — unsigned templates (deploy / fund dust / attack) with placeholder addresses; no key/nonce/signature.
- `foundry.toml` — build artifacts directed to `/tmp/ex172-broadcast-out` and `/tmp/ex172-broadcast-cache`.
- `lib/forge-std/` — vendored script library (not listed in `verdict.json.files`).

## Addresses (Ethereum mainnet)
| Role | Address |
|---|---|
| MINER ERC-X (18 dec, supply 10,000) | `0x23CbB9F0de3258DE03baaD2BCeA4FCCC55233af0` |
| xMINER vulnerable wrapper (11,960 B) | `0x335D87736b4693E5ED3e5C4f6C737A5a87aFA029` |
| MINER holder used only as dust source in dry-run fixture | `0x2Bb152c4A84f91bb5eB740A36cE6BAe45C97a1d7` |
| Uni V3 MINER/WETH 0.3% (0 liquidity) | `0x6B7eE3486ef26350cbEA40c5065231493B872E5e` |
| Uni V3 MINER/WETH 1% (0 liquidity, 2,401.87 MINER stuck) | `0xb5f2aCE1CBa02D59dDe4f783753F4822801B0BF3` |
| Explorer | `https://etherscan.io/address/0x335D87736b4693E5ED3e5C4f6C737A5a87aFA029` |

## Env vars (names only; never store values)
- `FORK_RPC_URL` (dry-run fork RPC; default publicnode; use an archive RPC if pin is pruned / requires token)
- `PIN_BLOCK` (default `26702457`)
- `RPC_URL` (broadcast Ethereum mainnet RPC — use private route below)
- `PRIVATE_KEY` (broadcast only, read inside Forge from env; sender must hold ≥ 5e9 wei MINER dust)
- `CONFIRM_BROADCAST=YES_BROADCAST_EX-172`
- `EX172_ACK_NO_GO=YES_I_UNDERSTAND_NO_GO` (required because verdict is NO-GO and exit USD is $0)

## Commands (copy-pasteable)
Dry-run (default, simulation only, no key):
```bash
cd execution-campaign/reports/EX-172-miner-ercx-batchwrap/broadcast
export FORK_RPC_URL="<Ethereum archive RPC>"
./run.sh --dry-run
```
Expected dry-run output (verified at pin 26702457, `evidence/broadcast_dryrun.log`):
- `EX172_DRY_RUN miner_profit_wei 1052161680380729421314` (≈1,052.161680380729421314 MINER; fixture dust supplied by holder, no broadcast)
- `EX172_DRY_RUN xMiner_supply 243033963293453601246097`
- `EX172_DRY_RUN xMiner_underlying_wei 146405126983122599521`
- `EX172_DRY_RUN complete: no transaction signed or broadcast`

Broadcast — **NO-GO; verification only, expected economic loss (gas ~$5.53, exit $0):**
```bash
cd execution-campaign/reports/EX-172-miner-ercx-batchwrap/broadcast
export RPC_URL="REDACTED"   # private submission; never public mempool
export PRIVATE_KEY="<loaded from secret env; never echo>"
export CONFIRM_BROADCAST=YES_BROADCAST_EX-172
export EX172_ACK_NO_GO=YES_I_UNDERSTAND_NO_GO
./run.sh --broadcast
```
Explorer: `https://etherscan.io/address/0x335D87736b4693E5ED3e5C4f6C737A5a87aFA029` and executor printed as `EX172_EXECUTOR`.

## Preflight / abort conditions (script + runner)
- Chain id must be 1.
- MINER keccak codehash must equal `0xf1f2072c...8a58da3` (SHA3-256 equals dossier `e4539582...4c8454`); xMINER keccak codehash must equal `0x1cf4d3c5...c64d40e` (SHA3-256 dossier `9c4c19a9...14ee8ff`). Abort on upgrade/change.
- MINER storage slot 4 (`_nextTokenId`) must be >0 and <1,000,000; `xMINER` MINER backing and `underlyingBalance()` must be ≥100 MINER (abort if another holder drained the backing).
- Broadcast sender MUST already hold ≥5,000,000,000 wei MINER (5e-9 MINER). No flashloan is available (both Uni V3 pools revert `flash()` with `L`; Aave/Balancer/Morpho hold 0 MINER). If sender has zero MINER, abort; obtain dust from an existing holder/OTC only if a verified buyer/exit exists.
- Broadcast gates missing/wrong -> abort. If dry-run profit <1,000 MINER -> abort.

## Private mempool / ordering
Ethereum mainnet: submit through **Flashbots Protect** `REDACTED` (or MEV Blocker `https://rpc.mevblocker.io` / bloXroute Protect). Suggested command: `./run.sh --broadcast` with `RPC_URL=REDACTED`. A public mempool submission can be copied by any searcher seeing calldata `0x84c8a0b5` and diluting the same xMINER supply; use private bundle/submission and atomic executor call. Copycat cannot steal the executor's pulled MINER once in the same tx, but can copy the batch pattern if sent publicly.

## Rollback / exit
- If deploy succeeds but dust transfer/attack reverts, the dust (5e-9 MINER) is stranded in the executor; owner calls `sweep(MINER)` to recover it (gas loss only).
- There is no on-chain exit for extracted MINER. Do not proceed expecting USD; if a verified OTC/CEX buyer exists off-chain, transfer MINER ERC-20 directly on Ethereum and settle off-chain; otherwise hold/ignore in-kind and cap loss at gas (~$5.53).
