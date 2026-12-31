# EX-332 broadcast package — Exa Card legacy ExaPlugin v0.0.2 hook() allowance drain (Optimism 10)

**Verdict: GO — `executable_within_budget`** (live fork-proven at pinned Optimism block **161502241**; expected net now **~$50.23** after all swaps, bridging, gas, funding and dust seed; min capital from ETH treasury **~$0.49**; one-shot, no lock/loop).

The three legacy Optimism `ExaPlugin` v0.0.2 instances expose `hook(address sender,uint256 amount0Out,uint256 amount1Out,bytes data)` that checks the caller-supplied `sender` argument (`sender == address(this)`) instead of `msg.sender`, decodes attacker-chosen `(maturity, borrower, positionAssets, collateralMarket, collateralAssets, fee)`, calls `EXA_USDC.repayAtMaturity(..., borrower)` with as little as 1 micro-USDC, then calls `collateralMarket.withdraw(collateralAssets, msg.sender, borrower)` spending any residual ERC-4626 market allowance the borrower left to the plugin. The batch helper computes each victim's realizable withdrawal subject to the auditor liquidity check, calls the hooks, and forwards all drained WETH/OP/wstETH to the caller.

## Addresses (Optimism chain id 10)

| Role | Address |
|---|---|
| Legacy ExaPlugin v0.0.2 (main, 24,370 B, codehash `0xe9c92a...dc47a1`) | `0x96889Bcf91f24efb6D68Ce27638dE4f374c7E73F` |
| Legacy ExaPlugin v0.0.2 (21,943 B, codehash `0x4108f1...498078`) | `0xBeE265C71eDDAEFA035b6966d8F744261E5dd182` |
| Legacy ExaPlugin v0.0.2 (24,351 B, codehash `0xd61c89...0155b2`) | `0x9aac010e4EE770168182A4a65E07aab36b1cA526` |
| ExaUSDC market (debt repayment) | `0x6926B434CCe9b5b7966aE1BfEef6D0A7DCF3A8bb` |
| exaWETH / exaOP / exawstETH markets | `0xc4d4500326981eacD020e20A81b1c479c161c7EF` / `0xa430A427bd00210506589906a71B54d6C256CEdb` / `0x22ab31Cd55130435b5efBf9224b6a9d5EC36533F` |
| Auditor | `0xaEb62e6F27BC103702E7BC879AE98bceA56f027E` |
| Native USDC (seed dust) | `0x0b2C639c533813f4Aa9D7837CAf62653d097Ff85` |
| WETH / OP / wstETH | `0x4200000000000000000000000000000000000006` / `0x4200000000000000000000000000000000000042` / `0x1F32b1c2345538c0c6f582fCB022739c4A194Ebb` |
| Uniswap V3 SwapRouter02 (Optimism) | `0x68b3465833fb72A70ecDF485E0e4C7bD8665Fc45` |
| Uniswap V3 QuoterV2 (Optimism) | `0x61fFE014bA17989E743c5F6cB21bF9697530B21e` |
| Across V3 SpokePool Optimism / Ethereum | `0x6f26Bf09B1C792e3228e5467807a900A503c0281` / `0x5c7BCd6E7De5423a257D81B442095A1a6ced35C5` |

Pin: block **161502241** (`0x0b65874bd57cc5002307e6e1ccae18c9dbe9fecec32052fb70158dda297891e7`, timestamp `1798603259` = 2026-12-30T04:00:59Z). Explorer: https://optimistic.etherscan.io/address/0x96889Bcf91f24efb6D68Ce27638dE4f374c7E73F .

## Files
- `src/ExaDrainer.sol` — batch executor: for each of the 42 hardcoded victim rows, reads live allowance/balance/previewRedeem, applies `Auditor.accountLiquidity` withdrawal cap, computes matured penalty repayment (`maxRepay`), calls `plugin.hook`, skips failed/zero rows, sweeps WETH/OP/wstETH/USDC to `msg.sender`.
- `script/Execute.s.sol` — guarded Foundry script: chain id 10, all 3 plugin codehashes, seeds 51/6/3 micro-USDC to the 3 plugins (live mode; dry-run uses local collector prank), deploys `ExaDrainer`, calls `drainBatch` in 6 batches of 8 rows.
- `test/ExaDrainerFork.t.sol` — fork proof of the actual helper contract at pinned block (passes, 40 rows drained).
- `test/ExaCardAllVictims.t.sol` — direct hook-level fork proof with per-row events and dynamic liquidity cap (passes, 40 rows drained).
- `run.sh` — default dry-run; broadcast requires `--broadcast`, `CONFIRM_BROADCAST=YES_BROADCAST_EX332`, `PRIVATE_KEY`.
- `submit.sh` — wrapper around `run.sh` with the same gates.
- `unsigned_txs.json` — unsigned tx templates: exact seed transfer + `drainBatch` calldata from pin, deploy placeholder, no signatures/keys.
- `foundry.toml` — solc 0.8.28, optimizer, via_ir (no vendored libs needed).

## Env vars (names only; never store keys or key-bearing URLs in files)
- `RPC_URL` — required; Optimism JSON-RPC (chain id 10, archive/state at pin for dry-run).
- `FORK_BLOCK` — optional for dry-run; use `161502241` to reproduce pinned fork.
- `PRIVATE_KEY` — only for `--broadcast` (or optional dry-run sender); read inside Solidity via `vm.envOr`, never passed on CLI/printed.
- `PRIVATE_RPC_URL` — optional private/own-node RPC for broadcast.
- `CONFIRM_BROADCAST=YES_BROADCAST_EX332` — explicit broadcast gate.
- `SEED_PLUGIN_1/2/3` — optional overrides (defaults 51/6/3 raw micro-USDC).

## Commands
```bash
cd execution-campaign/reports/EX-332-exa-card-legacy-hook-allowance-drain/broadcast
export RPC_URL="<Optimism archive JSON-RPC>"

# 1) DRY-RUN (default; no key/funds; simulates pinned fork if FORK_BLOCK set)
FORK_BLOCK=161502241 ./run.sh

# 2) Fork tests of the actual helper and hook path
OPTIMISM_RPC="$RPC_URL" forge test --match-contract ExaDrainerForkTest -vv
OPTIMISM_RPC="$RPC_URL" forge test --match-contract ExaCardAllVictimsTest -vv

# 3) Broadcast (only after review; requires funded OP EOA with >=60 micro-USDC dust)
# Acquire 0.00006 USDC dust by swapping ~0.0002 ETH -> USDC on Optimism DEX first.
export CONFIRM_BROADCAST=YES_BROADCAST_EX332
export PRIVATE_KEY="<funded EOA key in your own shell>"
export PRIVATE_RPC_URL="<your Optimism sequencer/private RPC>"   # optional
./submit.sh --broadcast
```
Expected preflight: `Preflight OK: chain=10 plugins=0x9688...,0xBeE2...,0x9aac... codehashes_match sampledAllowanceWETH=13107252992039594 sampledAllowanceOP=155973328781013611`. Expected dry-run: 40 `Drained` events; `FinalBalances(attacker, weth: 32797146884328746, op: 238757363456356408, wsteth: 229699476679868, usdc: 0)`; estimated total gas ~31,702,804. Expected live output: attacker receives exactly those assets (subject only to live state drift; helper dynamically caps and skips already-drained rows).

## Abort conditions (run.sh + script enforce)
- RPC chain id != 10; any of the 3 plugin codehashes changed; sampled victim allowances both 0 (already drained/copycat).
- Broadcast: `CONFIRM_BROADCAST` wrong; `PRIVATE_KEY` unset; attacker USDC balance < 60 raw micro-USDC; submit RPC chain id != 10; script codehash/chain checks.
- Script abort if wrong chain/hash; helper skips any row whose allowance/balance is 0, whose account is already in shortfall, or whose hook call reverts (state drift/copycat); such rows yield 0 with no loss beyond gas.

## Private mempool / ordering
- Optimism is an OP-stack L2 with a centralized sequencer and **no public p2p mempool**; transactions are submitted directly to the sequencer RPC (`https://mainnet.optimism.io` or `https://optimism-rpc.publicnode.com`) or your own/private RPC. Flashbots Protect is Ethereum-mainnet only; MEV Blocker/Titan/bloXroute bundle relays are not verified on Optimism at pin. Set `PRIVATE_RPC_URL` to an own node/private sequencer forwarder if available; otherwise submit directly to the sequencer and avoid rebroadcasting calldata to third parties.
- Copycat: residual allowances are public chain state; any observer who sees your tx calldata/addresses can call the same hook for themselves. Mitigation: the helper batches 8 rows/tx and 6 batches are sent back-to-back (fast); all `Drained` assets land directly in the caller via helper sweep. If front-run before inclusion, the affected rows become zero and helper skips them; worst-case loss is gas + dust USDC (~$0.5).

## Cross-chain funding / repatriation (ETH treasury)
- **ETH -> Optimism gas:** LI.FI quote at live pin for 0.0002 ETH Ethereum -> Optimism (route `gasZipBridge`): output `0.000199429724631688` ETH, fixed fee `0.0000005` ETH, Ethereum L1 gas cost `0.0001205586` ETH (~$0.19); total upfront ~$0.49. Across V3 fallback: Ethereum SpokePool `0x5c7BCd6E...` -> Optimism SpokePool `0x6f26Bf09...`, asset ETH (LI.FI `allowBridges=across` quote at 0.001 ETH: relayer fee ~0.0001%, relayer gas fee, output `0.0009972` ETH, ~2 s); L1StandardBridge / Coinbase / Relay as fallbacks.
- **Optimism -> Ethereum profit:** swap tiny OP/wstETH to WETH via Uniswap V3 QuoterV2/pools (OP fee 500 output 0.000009402509508065 WETH; wstETH fee 100 output 0.000287336858624773 WETH), unwrap all WETH to ETH (`WETH.withdraw`), then bridge ETH via LI.FI `allowBridges=across` quote: input `0.033093886252461584` ETH -> output `0.032861219428728466` ETH on Ethereum, all-in fees `~0.0002327` ETH (~$0.358 incl LI.FI 0.25% fixed fee; direct Across without LI.FI fee saves ~$0.13). Fallbacks: Relay/Stargate, Coinbase ETH withdraw, native OP StandardBridge (7-day).
- **Net repatriated value after all costs:** gross DEX exit `50.859891` USD-equivalent (Uniswap V3 WETH->USDC quote at pin implied ETH $1536.84); minus exit bridge $0.358, Optimism gas 32M gas x 1,020,761 wei = $0.050, L1 data reserve $0.02, dust USDC $0.00006, dust-acquisition swap $0.02, funding L1 gas $0.185, funding fee ~$0.001, leftover bridge fee ~$0.001 = **~$50.23 to Ethereum treasury**.

## Rollback / failure plan
- Dry-run first; if any preflight guard fails, do not broadcast.
- If a batch tx reverts, earlier batches' assets are already swept to attacker EOA and safe; remaining victim allowances can be retried by re-running helper for remaining rows (state is dynamic). Gas lost <$0.02.
- If front-run/drained, skip zero rows; abort exit if no assets. If swap fails, keep WETH/OP/wstETH in EOA and swap via alternate DEX/aggregator. If bridge fails, retry Across/Relay or CEX; do not leave funds on bridge. After the drain, no further approvals/allowances are needed; no rollback of victim state is possible/needed.
