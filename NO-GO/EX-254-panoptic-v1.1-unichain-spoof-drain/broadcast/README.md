# EX-254 Panoptic V1.1 Unichain spoof drain — broadcast package (NO-GO; Unichain 130)

**Verdict: NO-GO (`no_go`)**. The TokenId-XOR `_validatePositionList` spoof is still present in the verified
Panoptic V1.1 implementation and the three Unichain pools still hold tracked idle collateral
(`s_poolAssets`: ed26 1,006,513,046,490,307 wei ETH + 6,964 raw USD₮0; cc48 22,118 raw USDC + 2,384 sats WBTC;
6d12 17,788 raw USD₮0 + 869 sats WBTC) at fresh pin **67844641**. A fresh fork at that pin reproduces the
dossier profits exactly: **gross $3.1259** at 2026-12-30 prices, **in-chain net $3.0461**, **all-in ETH-treasury
net $2.897** after Unichain gas, DEX fees/slippage and a live Relay funding/repatriation round-trip — below the
**$5** GO floor. Worse, the 2-hour Pyth freshness gate is **not manufacturable** today: both feeds are stale at the
pin (ETH publishTime 1782979802 = 180.7 days; BTC 1756817007 = 483.5 days; `getPriceNoOlderThan(7200)` reverts
`StalePrice`), Hermes returns 401 without a key and 403 `Not entitled ... crypto spot` with the env key, and
replaying a 1-second-old Pyth Core VAA from Arbitrum fails Wormhole verification on Unichain's old core
(`InvalidWormholeVaa` 0x2acbe915; guardian set 1 expired vs current set 7). This package is complete and
reproducible for audit; **do not broadcast as a profitable strategy**.

## Live addresses (Unichain, chain id 130, pin 67844641, 2026-12-30T01:10:00Z)
| Role | Address | Live state / codehash |
|---|---|---|
| PanopticPool implementation | `0x0000000000035D9945Bf4d24393828e920376bAe` | 24,552 B; codehash `0x28ee1170...cb4c76e` |
| CollateralTracker implementation | `0x00000000000308eA65EdD5142b8189A17D2DEcFA` | 21,472 B; codehash `0x73387340...16ed116` |
| Factory | `0x0000000000000CF008e9bf9D01f8306029724c80` | 20,360 B; codehash `0x22f9b576...` |
| SFPM | `0x0000000000000aAbbcfCA8100a9ee78124E97B33` | 22,959 B |
| PanopticMath | `0x000000000002a1aeE756F088F0ab4a98A9866F55` | 13,774 B |
| Pyth | `0x2880aB155794e7179c9eE2e38200202908C17B43` | `singleUpdateFeeInWei()=0`; `wormhole()=0xb27e5ca259702f209a29225d0eDdC131039C9933` |
| Unichain Wormhole core | `0xb27e5ca259702f209a29225d0eDdC131039C9933` | current guardian set 7 (expiry 0); set 1 expired 1732215831 |
| Uniswap v4 PoolManager | `0x1F98400000000000000000000000000000000004` | — |
| Pool ed26 | `0x0000eD265C5EDAa58C3eAF503F8bFE2ccaB1C0aD` (CT0 `0x6F1b...1DE9` native ETH, CT1 `0xFF95...A56f` USD₮0) | 310 B clone; idle 1,006,513,046,490,307 wei ETH + 6,964 raw USD₮0 |
| Pool cc48 | `0x0000CC48DDBdE5b520b5Fd1130884c13192AB6AA` (CT0 `0x43B1...abfA` USDC, CT1 `0xCc70...8Ea65` WBTC) | 310 B clone; idle 22,118 raw USDC + 2,384 sats WBTC |
| Pool 6d12 | `0x00006d1224C7B77d89ce39ca9Eb161D9DD6a759f` (CT0 `0x3281...e6A6` USD₮0, CT1 `0xB8b4...4aAC` WBTC) | 310 B clone; idle 17,788 raw USD₮0 + 869 sats WBTC |
| Pool 00349 (not exploited) | `0x000003493cb99a8C1E4F103D2b6333E4d195DF7d` | idle 1 wei ETH + 109,726 raw USDC; mint reverts ZeroLiquidity (S0=1 wei) |
| Tokens | USD₮0 `0x9151434b16b9763660705744891fA906F660EcC5`; USDC `0x078D782b760474a361dDA0AF3839290b0EF57AD6`; WBTC `0x927B51f251480a681271180DA4de28D44EC4AfB8` | 6 / 6 / 8 dp |
| Explorer | https://uniscan.xyz/address/0x0000eD265C5EDAa58C3eAF503F8bFE2ccaB1C0aD | |

## Files
- `src/PanopticV11Drainer.sol` — full three-pool drainer generated from the fork-verified PoC (spoof lists 121/132/112),
  pulls USDT0/USDC/WBTC + `msg.value = 4,026,052,185,961,228` wei from caller, deposits/mints shorts/withdraws with
  forged position lists, returns all proceeds to caller. Reverts atomically on any failure.
- `test/ForkDryRun.t.sol` — fork at block 67844641: `testStalePythReverts` proves the live oracle gate reverts;
  `testForkDrainWithMockedFreshPyth` (oracle mocked only for the what-if) reproduces exact profits
  (`profit_eth_wei 996524486356510`, `profit_usdt0 23539`, `profit_usdc 19513`, `profit_wbtc 3216`).
- `script/PanopticV11Guard.s.sol` — guarded preflight script; dry-run default logs NO-GO and stale Pyth;
  broadcast requires `CONFIRM_BROADCAST=YES_EX254_NO_GO` + `PRIVATE_KEY` **and** fresh Pyth reads (always abort today).
- `run.sh` — preflight checks chain 130, implementation codehashes, all three `s_poolAssets`, Pyth freshness;
  dry-run runs fork tests; broadcast additionally requires confirmation/key/funds.
- `submit.sh` — refuses unless confirmation/key/RPC present; delegates to `run.sh --broadcast`.
- `tx_unsigned.json` — unsigned illustrative template of the replayed Arbitrum Pyth Core update on Unichain
  (expected revert `InvalidWormholeVaa` 0x2acbe915); not a profit transaction.
- `foundry.toml` — solc 0.8.28, evm_version cancun, optimizer 133, no external libs.

## Environment variables (names only; never put values in files)
`RPC_URL` (Unichain RPC; default public node used only for dry-run), `PRIVATE_KEY` (broadcast only; read from env),
`CONFIRM_BROADCAST` (must equal `YES_EX254_NO_GO`). `PYTH_API_KEY` is not used by the package (Hermes crypto-spot
entitlement was unavailable).

## Exact commands
```bash
cd execution-campaign/reports/EX-254-panoptic-v1.1-unichain-spoof-drain/broadcast

# 1) Dry-run (default): preflight + fork tests at block 67844641; no key, no broadcast
RPC_URL=https://mainnet.unichain.org bash run.sh

# 2) Guarded script preflight (default dry-run; logs NO-GO + stale Pyth; sends nothing)
RPC_URL=https://mainnet.unichain.org forge script script/PanopticV11Guard.s.sol:PanopticV11Guard --rpc-url "$RPC_URL" -vv

# 3) Broadcast path (will ABORT today at Pyth freshness check; NO-GO)
export RPC_URL=<Unichain RPC>
export PRIVATE_KEY=<your key from env only>
CONFIRM_BROADCAST=YES_EX254_NO_GO bash submit.sh
```

## Expected output (dry-run)
`Preflight OK: chain=130 poolImplHash=0x28ee... ctImplHash=0x7338... ed26_idle=1006513046490307 cc48_idle=22118 6d12_idle=17788 gasPriceWei=1500000 pyth_fresh=0`
then both fork tests pass (what-if exact profits; live `StalePrice` negative control).
Guard script dry-run logs: `Pyth feeds STALE/UNREACHABLE ... VERDICT NO-GO ... no tx sent.`

## Abort conditions
- chain id != 130; implementation codehash != pinned; any of the 3 `s_poolAssets` changed.
- Pyth `getPriceNoOlderThan(feed,7200)` reverts StalePrice (current live state) — broadcast aborts.
- `CONFIRM_BROADCAST` missing/wrong; `PRIVATE_KEY` missing; sender ETH < 0.004026 ETH + gas, USDT0 < 99,008 raw,
  USDC < 88,472 raw, WBTC < 13,012 sats.
- Any revert rolls back the entire tx atomically.

## Private mempool / ordering
Unichain is an OP Stack L2 with a centralized sequencer (no public pending-tx mempool; transactions go to the
sequencer in priority/fee order). No documented Flashbots Protect/MEV Blocker relay for Unichain was verified; use a
dedicated/private RPC or direct sequencer endpoint and submit as a single atomic tx. Copycat risk: the exploit calldata
contains the spoof position lists; any actor with the same lists could race to drain the same ~$3 residual. Size is
dust and the path is blocked by the oracle gate, so no ordering mitigation beyond atomicity is practically needed.

## Rollback / exit plan
- If the transaction reverts, no state changes except gas (~$0.049 at 21.4M gas, 0.0015 gwei). Re-run only if the
  gate were solved and pool balances unchanged.
- If a tx unexpectedly succeeds, caller receives native ETH + USD₮0 + USDC + WBTC. Exit each token on Unichain's
  Uniswap v4 pools (WBTC/ETH $69.6k, USD₮0/ETH $428k, USD₮0/USDC $147.7k, USDC/ETH $2.46M liquidity per DexScreener),
  then bridge native ETH back to Ethereum via Relay (`130 -> 1`, ~4s, ~$0.04 on 0.002 ETH at 2026-12-30 quote).
- **Do not expect profit:** all-in net ≈ $2.90 < $5, and live oracle gate reverts.
