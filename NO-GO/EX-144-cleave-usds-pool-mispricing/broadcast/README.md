# EX-144 — Cleave s4 USDS/N/P v4 pool — Ethereum mainnet

**NO-GO package (audit/reproduction only).** Expected net at pin **+$0.147**
(gross 0.293994516202836308 USDS -> $0.29368 exit value; gas $0.14695 at pinned
0.085572232 gwei base fee, ETH $1536.235). If base fee is above ~0.171 gwei the
full path (to ETH) is net-negative; at the latest re-check block 26702588
(base fee 0.3369968 gwei) net was **-$0.285**. Profit is far below the $5 floor.
Broadcast is blocked twice: `CONFIRM_BROADCAST=YES` and `ACK_BELOW_5USD=yes`.

## What the script does (exact addresses, chain id 1)

| Role | Address | Explorer |
|---|---|---|
| Series s4 USDS USD1 25 Dec '26 | `0x9799236cfe61625f14ddDbCee7f6Dd7de5d158d2` | https://etherscan.io/address/0x9799236cfe61625f14ddDbCee7f6Dd7de5d158d2 |
| P (cash leg) | `0xD2Bd918435F3DB43f6b04d5AF6831a6b2eAE4D71` | https://etherscan.io/address/0xD2Bd918435F3DB43f6b04d5AF6831a6b2eAE4D71 |
| N (upside leg) | `0x518044329ECF82D3C0584E98E914Da1aa0dbb712` | https://etherscan.io/address/0x518044329ECF82D3C0584E98E914Da1aa0dbb712 |
| USDS collateral | `0xdC035D45d973E3EC169d2276DDab16f1e407384F` | https://etherscan.io/address/0xdC035D45d973E3EC169d2276DDab16f1e407384F |
| OptionRouter v2 | `0x7E7F3dCF8a00A06e526e0a21e0f120e4273A3498` | https://etherscan.io/address/0x7E7F3dCF8a00A06e526e0a21e0f120e4273A3498 |
| Oracle | `0xd4deaa0c8daa3f578f390401d6607e83ab48f053` | https://etherscan.io/address/0xd4deaa0c8daa3f578f390401d6607e83ab48f053 |
| v4 PoolManager | `0x000000000004444c5dc75cb358380d2e3de08a90` | https://etherscan.io/address/0x000000000004444c5dc75cb358380d2e3de08a90 |
| Uniswap V3 SwapRouter | `0xE592427A0AEce92De3Edee1F18E0157C05861564` | https://etherscan.io/address/0xE592427A0AEce92De3Edee1F18E0157C05861564 |
| Uniswap V3 USDS/USDC 0.3% pool | `0xa66a2770bc0e0c65b63b5a3bb4560e90f95d6146` | https://etherscan.io/address/0xa66a2770bc0e0c65b63b5a3bb4560e90f95d6146 |
| Uniswap V3 USDC/WETH 0.05% pool | `0x88e6a0c2ddd26feeb64f039a2c41296fcb3f5640` | https://etherscan.io/address/0x88e6a0c2ddd26feeb64f039a2c41296fcb3f5640 |

PoolKey: `currency0=N`, `currency1=P`, `fee=10000`, `tickSpacing=200`, `hooks=0`.
Pool state at block 26702457: tick `-11294`, lpFee 10000, liquidity
`565706285275318467`, PoolManager holds 0.32163176 P + 0.995 N.

Phase 1 (`SplitBuy`, any time before maturity `1798185600` = **2026-12-25T08:00:00Z**):
approve USDS to OptionRouter; `buyPWithToken(series, key, 20e18, 0, maturity-1)`.
This splits 20 USDS into 20 P + 20 N and swaps 20 N into the mispriced v4 pool,
returning 20.306227643495706418 P to the broadcaster.

Phase 2 (`SettleRedeem`, at/after maturity): permissionless `settle()` if not already
settled, then `redeem(P.balanceOf(sender), N.balanceOf(sender))`. At the pin, the
oracle price at maturity (fork warp) was 1.000602795437e18 and `f` =
999397567706437660; redemption of 20.306227643495706418 P yields
0.293994516202836308 USDS net profit over the 20 USDS split.

Phase 3 (`ExitSwap`): approve USDS; swap USDS->USDC fee 3000; approve USDC; swap
USDC->WETH fee 500; unwrap WETH to native ETH. At pin: 0.293994516202836308 USDS ->
0.293268 USDC -> 0.000191169155226913 WETH (~$0.29368).

## Env vars (never write keys/secrets to files)

- `RPC_URL` — Ethereum mainnet RPC. For broadcast use a private RPC:
  `REDACTED` (Flashbots Protect) or `https://rpc.mevblocker.io`
  (MEV Blocker).
- `PRIVATE_KEY` — only for broadcast; read inside Solidity via `vm.envUint` from
  the environment. Do not pass on CLI or write to disk.
- `SENDER` — optional dry-run sender when no `PRIVATE_KEY` is present.
- `ACTION` — `simulate` (default), `split`, `settle`, `exit`.
- `PIN_BLOCK` — fork pin (default `26702457`; set `latest` to use current state).
- `CONFIRM_BROADCAST=YES` and `ACK_BELOW_5USD=yes` — both required for broadcast.

## Commands

Dry-run default (read-only fork simulation at pinned block; no key needed):

```bash
export RPC_URL="<ethereum-mainnet-rpc>"
./run.sh
```

Expected dry-run output: `[PASS] test_cleave_s4_extract_20()`, `P out (reported):
20306227643495706418`, `settledPrice: 1000602795437000000`, `f:
999397567706437660`, `usds after redeem: 100293994516202836308`, `net profit vs
initial 100 USDS: 293994516202836308`.

Dry-run individual phases (simulation only, no `--broadcast`):

```bash
ACTION=split  ./run.sh
ACTION=settle ./run.sh
ACTION=exit   ./run.sh
```

Actual broadcast (NO-GO warning; only with explicit acknowledgement). Export
`PRIVATE_KEY` and `RPC_URL` in your shell environment first; never put them in a
file. Phase 1 must be sent **before** 2026-12-25T08:00:00Z; phases 2/3 after.

```bash
export RPC_URL="REDACTED"   # or https://rpc.mevblocker.io
export PRIVATE_KEY="<your-key-from-secret-store>"  # env only
ACTION=split  CONFIRM_BROADCAST=YES ACK_BELOW_5USD=yes ./submit.sh
ACTION=settle CONFIRM_BROADCAST=YES ACK_BELOW_5USD=yes ./submit.sh
ACTION=exit   CONFIRM_BROADCAST=YES ACK_BELOW_5USD=yes ./submit.sh
```

Direct `cast` alternative (signs locally; use only if you prefer manual nonce/gas
control; key stays in env): `cast send --rpc-url "$RPC_URL" --private-key
"$PRIVATE_KEY" <to> <calldata>`. Prefer `submit.sh`/Foundry script, which
computes calldata dynamically.

## Preflight / abort conditions

- `block.chainid == 1` (script reverts otherwise).
- Phase 1: `block.timestamp < series.maturity()` (1798185600); abort if past
  maturity (`TradingClosed`) or pool tick/liquidity no longer mis-seeded (check
  `tick == -11294`, PoolManager P balance >= 0.32 P before sending).
- Gas economics: abort if base fee > ~0.165 gwei for the full ETH exit route
  (break-even total gas price ~0.171 gwei; ~0.239 gwei if not doing exit swaps).
  Even at low gas the net is <$1 (NO-GO).
- Phase 2: require `block.timestamp >= maturity`; if `settle()` reverts (oracle
  window aged out/OLD), abort; if already settled by someone else the script
  skips `settle()` and redeems.
- Phase 3: abort if USDS->USDC output < 0.28 USDC (~0.2933 expected) or
  USDC->WETH output < 0.00018 WETH (~0.000191 expected).
- Broadcast wrapper refuses unless `CONFIRM_BROADCAST=YES`, `ACK_BELOW_5USD=yes`,
  `RPC_URL`, and `PRIVATE_KEY` are all set in env.

## Private mempool / ordering

Ethereum mainnet: use Flashbots Protect RPC `REDACTED` (or
`https://rpc.mevblocker.io`). Both phases are ordinary signed transactions. A
copycat seeing Phase 1 in the public mempool could copy the split+swap at higher
priority and capture the ~0.3 USDS pool mispricing; the value is tiny and
gas-sensitive, so private submission is mandatory to avoid losing gas. Phase 2
settle is permissionless and harmless to front-run; redeem is personal.

## Rollback / exit plan

- Phase 1 succeeds but Phase 2 `settle()` cannot run: you hold P (and no N; the
  N was sold into the pool). P is redeemable only after successful settlement;
  `combine()` requires equal N (you would have to buy N back from the pool at a
  bad price). Worst-case loss is the 20 USDS principal + gas (~$20.15); there is
  no admin/upgrade/escape hatch.
- Phase 2 succeeds: you hold USDS profit (~0.294 USDS). You can hold USDS or run
  Phase 3 later; no urgency.
- Phase 3 partially fails (e.g. USDS->USDC succeeds, USDC->WETH fails): you hold
  USDC, retry the second swap; worst case hold stablecoin.
- Oracle liveness: the s4 slice oracle has a 7200s window with 13 slices; if
  settlement is not executed within the oracle data horizon, `settle()` reverts
  and P becomes stranded (see above). **UNVERIFIED** at the pin beyond fork warp
  at maturity+120s; check `oracle.priceAt(maturity)` / `settle()` dry-run before
  waiting.

## Files

- `foundry.toml` — no external libs; solc 0.8.26, cancun.
- `script/CleaveExec.s.sol` — `SplitBuy`, `SettleRedeem`, `ExitSwap` scripts;
  reads `PRIVATE_KEY` from env via `vm.envUint`; never hardcodes secrets.
- `test/CleavePoC.t.sol` — self-contained fork reproduction at block 26702457.
- `run.sh` — default dry-run simulation / script simulation; delegates only on
  `CONFIRM_BROADCAST=YES`.
- `submit.sh` — guarded broadcast wrapper (requires both confirmation envs).
- `unsigned_txs.json` — unsigned tx templates (approve, buyPWithToken, settle,
  redeem; placeholders for from/nonce; phase 5 is the ExitSwap script).
