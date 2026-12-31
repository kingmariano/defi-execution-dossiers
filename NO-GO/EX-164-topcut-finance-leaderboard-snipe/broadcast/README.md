# EX-164 TopCut Finance leaderboard snipe — guarded broadcast package (Arbitrum One `42161`)

**Status: NO-GO.** The bug is live and fork-proven, but `TopCutVault.nextDistributionTime()` is
`1798344000` (`2026-12-27T04:00:00Z`), i.e. **2.336 days after the fresh pin**
(`2026-12-24T19:56:27Z`) and the gate cannot be manufactured. At the gate the single-epoch
net is only **~$0.18** before gas ($0.000119536866012093 ETH at Chainlink ETH/USD
`$1,533.218837`), **~$0.10 all-in** after Relay funding/repatriation quotes. The next epoch
(`2027-01-03T04:00:00Z`) pays ~1% of the remaining vault (`~$0.26`) for 1 wei, but the
weekly 1%/epoch decay plus bridge fixed costs and a public race do not reach the $5 threshold
within 24 h. This package is complete and guarded for audit/reproduction; do not broadcast
without the explicit override gates below.

**NEVER sign/broadcast from this repo. No keys/mnemonics are stored in any file.**
The runner is read-only by default (`--dry-run` simulates on a local fork). Broadcast requires
`CONFIRM_BROADCAST=YES`, `CONFIRM_NO_GO_OVERRIDE=YES`, `PRIVATE_KEY` from env, and the script's
live gate/code/economic checks.

## Live pinned state (Arbitrum One, block `536381573`, hash `0xffb0a421...9cfdc`, timestamp `1798142187` = `2026-12-24T19:56:27Z`)

Raw reads: `../evidence/rpc_raw.json`, `../evidence/calculations.json`, `../evidence/flashloan_liquidity.json`, `../evidence/bridge_quotes.json`, fork log `../evidence/fork_test.log`.

| Role | Address / live value |
|---|---|
| `TopCutVault` (4,542 B, runtime hash `0x37c5332666d3413aab82e7eaa2d9bb6c20878a1ba4bf0c63ce84008654def070`) | `0x3cfc3CBA1B4aAF969057F590D23efe46848F4270` |
| `TopCutNFT` (CREATE2 by vault, 6,946 B, hash `0x03830eb9b4033bcd32bb808c6f95cd26ee8340977f543221c21b23fa1e1bc46e`) | `0xFbEc13381B63E811538F63177CfD2B5FF925e88b` |
| `PSM` (not used; excluded from extraction) | `0x17A8541B82BF67e10B0874284b4Ae66858cb1fd5` |
| Vault ETH balance | `17,078,916,318,966,944 wei` = `0.017078916318966944 ETH` |
| `leadingPoints` / `loyaltyPointsLeader` | `51,769,997,149,066 wei` / `0xd156D589f747499d0F2b256F7B93c902F326c005` (EOA, no code) |
| `nextDistributionTime` | `1798344000` = `2026-12-27T04:00:00Z` |
| Required payment (`leadingPoints + 1`) | `51,769,997,149,067 wei` = `0.000051769997149067 ETH` |
| Reward (`(balance+payment)/100`) | `171,306,863,161,160 wei` = `0.000171306863161160 ETH` |
| Net at gate | `119,536,866,012,093 wei` = `0.000119536866012093 ETH` = **$0.18328** |
| Fork-measured `updatePoints` gas | `88,966` EVM gas; conservative tx budget `120,000` gas @ `20,016,000 wei` = `2,401,920,000,000 wei` ($0.00368) |
| Net after L2 gas | `117,134,946,012,093 wei` = `0.000117134946012093 ETH` = **$0.17959** |
| Flashloan | Balancer V2 Vault `0xBA12222222228d8Ba445958a75a0704d566BF2C8` holds `107.441905015172144011 WETH`, `getFlashLoanFeePercentage()=0`; fork-proven at due (borrow `0.0001 WETH`, net `119,536,866,012,093 wei`). Aave V3 Pool `0x794a61358D6845594F94dc1DB02A252b5b4814aD` has `14,849.225470791647 aWETH`, `FLASHLOAN_PREMIUM_TOTAL=5` bps (`~$0.000077` fee). |

Explorer: https://arbiscan.io/address/0x3cfc3CBA1B4aAF969057F590D23efe46848F4270 and https://arbiscan.io/address/0xFbEc13381B63E811538F63177CfD2B5FF925e88b

## Files

| File | Purpose |
|---|---|
| `script/EX164.s.sol` | Foundry script: read-only fork simulation (`--dry-run`, default) or broadcast `updatePoints(attacker,0)` at due time with live code/gate/economics guards. Reads `PRIVATE_KEY` and `RPC_URL` from env only. |
| `run.sh` | Guarded runner; default `--dry-run`; `broadcast` requires `CONFIRM_BROADCAST=YES`, `CONFIRM_NO_GO_OVERRIDE=YES`, `PRIVATE_KEY`. |
| `submit.sh` | Guarded `forge script --broadcast` wrapper; never stores keys. |
| `unsigned_tx.json` | Unsigned template for `updatePoints(attacker,0)` at fresh pin; replace attacker/recompute payment live. |
| `foundry.toml` | Local build config; build artifacts directed to `/tmp/ex164-broadcast-*`. |
| `lib/forge-std/` | Vendored test/script library (unlisted in verdict files). |

## Exact commands (run from this `broadcast/` directory)

```bash
# 1) Default read-only dry-run: forks fresh pin 536381573, validates code hashes, warps to gate, simulates
./run.sh --dry-run
# or: RPC_URL="https://arb1.arbitrum.io/rpc" EXECUTE_ONCHAIN=false forge script script/EX164.s.sol:EX164Script --rpc-url "$RPC_URL" -vv

# 2) Broadcast (NO-GO override; ONLY after 2026-12-27T04:00:00Z and after reviewing verdict):
export RPC_URL="https://arb1.arbitrum.io/rpc"   # or own/private Arbitrum RPC; never put keyed URLs in files
export PRIVATE_KEY="<your key from env>"        # read from env only; NEVER commit/paste into files
CONFIRM_BROADCAST=YES CONFIRM_NO_GO_OVERRIDE=YES ./run.sh broadcast
# equivalent: CONFIRM_BROADCAST=YES CONFIRM_NO_GO_OVERRIDE=YES ./submit.sh
```

## Expected dry-run output (verified; saved in `../evidence/broadcast_dryrun.log`)

```
fork timestamp 1798142187
nextDistributionTime 1798344000
vault balance wei 17078916318966944
leadingPoints wei 51769997149066
NFT totalSupply 40
SIMULATION payment wei 51769997149067
SIMULATION reward wei 171306863161160
SIMULATION net wei 119536866012093
```

Note: Foundry script logs an internal fork block number that is not the L2 block height; the
timestamp, chain id `42161`, code hashes, and balances above are the authoritative pin checks.

## Abort conditions (script enforced)

- Wrong chain id (must be `42161`) or changed `TopCutVault`/`TopCutNFT` runtime code hash.
- Broadcast before `block.timestamp >= nextDistributionTime` (gate closed; currently aborts).
- `address(VAULT).balance == 0` or `(balance + payment)/100 <= payment` (not profitable).
- Missing `PRIVATE_KEY`, `CONFIRM_BROADCAST=YES` or `CONFIRM_NO_GO_OVERRIDE=YES` (runner aborts).
- `leadingPoints` changed: script recomputes `payment = leadingPoints + 1`; if new payment makes
  `reward <= payment`, abort. If another actor has already called at the due timestamp, the epoch
  advances and the script's reward arithmetic will fail the profitability check — do not retry blindly.

## Private mempool / ordering

Arbitrum One has **no public mempool**; transactions are sent directly to the sequencer (default
`https://arb1.arbitrum.io/rpc`). There is no Flashbots Protect/MEV Blocker endpoint on Arbitrum.
Use a reputable RPC/own node with MEV protection (e.g. Alchemy MEV Protection on Arbitrum,
key-gated via env) or the direct sequencer. Submission is the same command above. The call is
atomic; a copycat can only act at/after the due timestamp by calling `updatePoints` with a higher
`msg.value` (it must exceed `leadingPoints`); ordering is a public race at the epoch boundary.

## Rollback / exit plan

- The transaction is a single atomic `updatePoints{value: payment}(attacker, 0)`; if it reverts,
  no state changes and only gas is lost.
- If it succeeds, payment + 1% reward settle atomically; no second transaction is required.
- Exit is native ETH on Arbitrum. Repatriate via Relay quote `0.000119536866012093 ETH ->
  0.000098006585181347 ETH` (impact `$0.032897`, ~5 min estimate) or accumulate and bridge via
  canonical ArbSys `withdrawEth` (`0x...0064`) + L1 Outbox (7-day challenge, uneconomic at $0.18).
- Worst-case loss: gas (`~$0.004`) + funding bridge fee (`~$0.021` on `0.0001 ETH`) + forfeited
  payment only if someone displaces/advances the epoch (`~$0.08` direct); no recurring lock.
