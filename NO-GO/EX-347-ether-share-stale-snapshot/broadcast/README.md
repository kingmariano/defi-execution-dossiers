# EX-347 — Ether Share stale LaunchpadRewardsDistributor — guarded broadcast package (Robinhood Chain 4663)

**Verdict context: NO-GO (`no_go`)** — the zero-capital phantom-snapshot bug is real and fork-proven against the deployed 7,666-byte old `LaunchpadRewardsDistributor` bytecode (CARDIP/GTI/GRINCH; FREEZE same bytecode but holder fee = 0; V1 distributor PoolManager balance = 0). At the pinned live state, however, **all old distributors hold 0 fee tokens and their ETH balance equals `lastAccountedBalance`** — `harvest(0)` returns 0 and a new `sync()` cannot claim historical rewards. Expected net now = **$0** (attack costs ~$0.022 L2 gas); only future third-party trading fees could be captured. See `../REPORT.md`.

## Contracts / live state (pinned Robinhood Chain block 149547922, ts 2026-12-30T04:30:30Z, hash 0x4cfe0e2e...6119a44)
- Chain id 4663; gas token ETH; WETH `0x0Bd7D308f8E1639FAb988df18A8011f41EAcAD73` (2,202 B); Uniswap v4 PoolManager `0x8366a39CC670B4001A1121B8F6A443A643e40951` (24,009 B).
- CARDIP `0x0D2CbEF988Cee1BD5EE6D3e87A04651467181136` / old distributor `0x185598B2983772B0F5e677903657AD2efa2D525a` (codehash `0xb6b25855...73888d6`), PoolManager holds 99,942,564.727 CARDIP, share after sync 99.9989%.
- GTI `0xd3675170B3C1517c97c6Cea21d82bFf524181d9a` / `0x7aa29c73b44ef3D3f794a9EcD3fe726f2A603468` (codehash `0xc5e310b5...33a9dc3`), share 87.5867%, holder fee 150 bps.
- GRINCH `0x2e5eEf1B1Cb78CC2c29A1b92586719b5AD00D7E4` / `0x3DdBC1E07875Bf831a2e087963b8E48cA979eC92` (codehash `0x844ceb9a...623e8ba`), share 99.8945%, holder fee 150 bps.
- FREEZE `0x8289756d47bfAd8DFf14A56072b6DEea3A3EAC75` / `0xA6722C7d9a23adB8c98A9D17d24D2f4faF8A8877`: holder fee 0 bps (excluded; zero revenue).
- V1 GTI `0xAd360a9D3958887A6d235b8086E7152c5ec36Ad8` / `0x492eada6eD8Bc252c30258018174eAD55E0a189C`: PoolManager token balance 0 (excluded; curve not graduated).
- New E820 family AURACAT/SleepTOKEN uses 4,736 B DirectLaunchToken + 8,244 B live-accounting distributor and is NOT affected.

## Files
| File | Purpose |
|---|---|
| `run.sh` | Guarded wrapper. Default `--dry-run` runs forge script locally with dummy key 1 (no tx sent); `--broadcast` requires `CONFIRM_BROADCAST=YES` AND `ALLOW_NOGO_EX347=YES` AND `PRIVATE_KEY`. |
| `submit.sh` | Explicit broadcast entrypoint requiring both env confirmations. |
| `script/EtherSharePhantom.s.sol` | Foundry script + `PhantomSnapshot` attacker. Verifies chain id, WETH/PoolManager presence, target token/distributor bindings and expected distributor codehash; reads live balances; dry-run simulates deploy+attack for CARDIP/GTI/GRINCH; confirmed path would deploy+call. |
| `unsigned_txs.json` | Deploy + 3 attack calldata templates (creation bytecode 1,861 B; chainId 4663; placeholders for sender/deployed contract). |
| `foundry.toml`, `remappings.txt`, `lib/forge-std/` | Build config + vendored forge-std (unlisted vendored dependency). |
| `../evidence/` | Raw live state at pin, fork logs, calculations, fee history, bridge quotes, siblings, source notes. |

## Exact commands (copy-pasteable; never put keys in files)
```bash
cd execution-campaign/reports/EX-347-ether-share-stale-snapshot/broadcast
export RPC_URL="https://rpc.mainnet.chain.robinhood.com"   # public chain 4663 RPC; no key
./run.sh                                                   # dry-run: local simulation, no tx sent
# NOT RECOMMENDED (NO-GO; expected net now $0):
# export PRIVATE_KEY="<local only>"; export CONFIRM_BROADCAST=YES; export ALLOW_NOGO_EX347=YES
# ./submit.sh --broadcast
```
Expected dry-run output (`../evidence/broadcast_dryrun.log`):
```
chainid 4663
NO-GO NOTE: live unharvested fee delta = 0; expected net now = $0; only future third-party fees are captured.
--- target CARDIP: pmTokenBalance 99942564727111214145199884, distTokenBalance 0, unaccountedEthDelta 0,
    attackerRegistered 99942564727111214145199884, attackerShareBps 9999, attackerTokenBalanceAfter 0
--- target GTI:    share 8758 bps, attackerTokenBalanceAfter 0
--- target GRINCH: share 9989 bps, attackerTokenBalanceAfter 0
DRY-RUN COMPLETE: local simulation only, no transaction sent.
```

## Preflight / abort conditions
- `block.chainid == 4663`; WETH/PoolManager code present; each target's `token()`, `weth()`, `poolManager()` match; distributor runtime codehash equals pinned old-family hash; target code exists. Any mismatch reverts.
- Dry-run never reads `PRIVATE_KEY` (uses dummy key 1) and never sends a tx; even running forge with `--broadcast` directly is a no-op unless both `CONFIRM_BROADCAST=YES` and `ALLOW_NOGO_EX347=YES` are set in env.
- `run.sh --broadcast` / `submit.sh` re-check chain id 4663, require double confirmation + `PRIVATE_KEY` from env (never printed).
- Expected result if broadcast: deploy `PhantomSnapshot`, then 3 atomic `attack(token,dist)` calls; each attacker token balance ends 0; registeredBalance == PoolManager balance; no unharvested ETH is received. Abort/do not run: NO-GO — there is no current profit.

## Explorer links
- https://robinhoodchain.blockscout.com/address/0x185598B2983772B0F5e677903657AD2efa2D525a
- https://robinhoodchain.blockscout.com/address/0x7aa29c73b44ef3D3f794a9EcD3fe726f2A603468
- https://robinhoodchain.blockscout.com/address/0x3DdBC1E07875Bf831a2e087963b8E48cA979eC92
- https://robinhoodchain.blockscout.com/address/0x8366a39CC670B4001A1121B8F6A443A643e40951

## Private mempool / ordering
No private mempool/relay exists: Robinhood Chain is an Arbitrum Nitro L2 with a centralized Robinhood sequencer; docs (`docs.robinhood.com/chain/gas-and-fees`) state ordering is by priority fee (tip) within each 100 ms round, ties first-arrived, no public pending-tx mempool documented; no Flashbots/MEV Blocker/bloXroute/Merkle/Titan endpoint verified for chain 4663. Mitigation: single atomic transaction (unlock+take+sync+repay+settle is all-or-nothing), submit directly to the official RPC, optionally set maxPriorityFeePerGas; copycat cannot extract immediate value because unharvested fee delta is $0 — worst-case loss is gas (~$0.02).

## Cross-chain funding / repatriation (ETH treasury)
- **ETH → Robinhood Chain:** across-chain fast: Relay (`relay.link/bridge/robinhood`) 0.0005 ETH → 0.000485912959675462 ETH (relayer fee 0.000014087 ETH=$0.0217, L1 gas $0.0074, ~1s); LiFi/Across 0.0005 ETH → 0.000494130296440274 ETH (LiFi $0.0019 + relayer gas $0.0071 + L1 send gas $0.0456, ~2s). Canonical: Arbitrum Delayed Inbox `0x1A07cc4BD17E0118BdB54D70990D2158AbAD7a2D.depositEth()`, Bridge `0xDf8755334ce7A73cCF6b581C02eA649AE3E864b3`, ~10 min (`docs.robinhood.com/chain/bridging`); failed L2 leg redeemable via retryable ticket within 7 days. Gas token = ETH. Min capital = 0.0005 ETH + L1 gas ≈ **$0.78**.
- **Robinhood Chain → Ethereum:** Relay 0.0005 ETH → 0.000482248776003 ETH (fee $0.0274, ~4s); 0.01 ETH → 0.009972748248776 ETH (fee $0.0421, ~0.27%, ~4s). LiFi/Layerswap 0.0005 → 0.00049562 ETH (fee $0.0067 + L2 gas $0.0152, ~20s). Fallback canonical withdrawal: ArbSys precompile `0x64` / Outbox `0xf0ce991ea4A0d2400A4AB49b20ae333f6Dce3DE9` after 7-day challenge + L1 claim gas; or Relay/LiFi/CEX.
- Current net repatriable = $0; future fee ETH can be bridged, but $0.03 fixed Relay fee eats very small claims.

## Rollback / exit plan
- After successful dry-run nothing is sent. After any confirmed registration tx: attacker contract holds 0 tokens; no capital at risk. If only one target registered, others can be called later; no rollback needed. To exit future ETH: `claim()` on distributor after `harvest(minTokenSwapOut)` (use `quoteTokenToWeth` + slippage floor; do NOT pass 0 for nontrivial fee balances because of sandwich risk), then bridge ETH back. If deployment succeeds but an attack call reverts (e.g., state changed/PoolManager balance 0), no tokens were moved; skip target. Worst-case loss: gas deploy+attack ~0.000014 ETH ($0.022) + L1/L2 bridge round-trip ~$0.03–$0.06 ≈ **<$0.10**.
