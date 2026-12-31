# EX-201 NEOPIN Staking — guarded broadcast package (Kaia, chain id 8217)

**Verdict: NO-GO (`no_go`).** The bug is live and fork-verified at Kaia block **235936752** (2026-12-24T20:05:51Z), but `vNPT` has **no observable market/redemption/lending exit** (0/31 NEOPIN pairs, 0 KlaySwap V3 pools, DexScreener null), so realizable profit is **$0.00**. This package is complete for audit/reproduction and guarded staged testing. Do not expect USD profit; never broadcast unless intentionally reproducing.

## Addresses (live at pin 235936752)

| Role | Address | Explorer |
|---|---|---|
| Staking contract (`StStakeChef`-like) | `0x306ee01a6bA3b4a8e993fA2C1ADC7ea24462000c` | https://kaiascan.io/address/0x306ee01a6bA3b4a8e993fA2C1ADC7ea24462000c |
| vNPT receipt/voting token | `0xA3935a0A6546719502AA28BC32C623AB69bbE7b6` | https://kaiascan.io/address/0xA3935a0A6546719502AA28BC32C623AB69bbE7b6 |
| NPT token | `0xE06597D02A2C3AA7a9708DE2Cfa587B128bd3815` | https://kaiascan.io/address/0xE06597D02A2C3AA7a9708DE2Cfa587B128bd3815 |
| WKLAY wrapped KAIA | `0x57D1a61e4fD09fBf16E35b04959e94DCF2032974` | https://kaiascan.io/address/0x57D1a61e4fD09fBf16E35b04959e94DCF2032974 |
| NPT/WKLAY DEX pair | `0x645Be3e348758559d7be2975e2ef4307CE50456b` | https://kaiascan.io/address/0x645Be3e348758559d7be2975e2ef4307CE50456b |

State at pin: staking NPT balance `900175796338417513683006`; IPV balance `19976665007000000000000`; `vNPT.totalSupply 900033474843812749089415`; `owner() 0x24bfC8f64733e169C2c2e8B527c16AFaa080Dde9`; `poolLength()=2`; `paused()=false`; `initialized()=true`; pool0/1 lockup `172800` blocks. NPT `approve(STAKE,100e18)` reverts `ERC20: transfer amount exceeds allowance`; use `increaseAllowance`. Both immediate `leaveStaking` and `emergencyWithdraw(0)` revert `withdraw locked` until `block.number > depositBlock + 172800` (2.0 days at 1.000 s/block; maturity from pin 2026-12-26T20:05:51Z).

## Files

- `script/EX201Stake.s.sol` — Foundry staged executor. `STAGE=enter`: buys `NPT_AMOUNT_WEI` (default `100e18`) from the live WKLAY/NPT pair if needed, calls `increaseAllowance`, `enterStaking(amount)`. `STAGE=exit`: verifies `block.number > unlockBlockNumber`, calls `emergencyWithdraw(0)`, asserts NPT principal restored and vNPT retained.
- `run.sh` — guarded launcher. Default dry-run, chain-id 8217 and live-state preflight, no key needed in dry-run (local cheat-funded sender), broadcast requires `--broadcast`, `CONFIRM_BROADCAST=YES`, `PRIVATE_KEY` env only (never passed on CLI/printed).
- `submit.sh` — wrapper to `run.sh`.
- `unsigned_txs.json` — unsigned templates for buy/increaseAllowance/enterStaking/emergencyWithdraw.
- `foundry.toml`, `lib/forge-std/` (vendored, not listed in verdict files).

## Environment variables (names only; never write values in files)

- `RPC_URL` — Kaia RPC (chain id must be 8217; archive/read endpoint).
- `STAGE` — `enter` or `exit` (or pass `--stage`); default `enter`.
- `NPT_AMOUNT_WEI` — optional size, default `100e18`.
- `SENDER_ADDRESS` — optional dry-run sender (default `0x...bEEF`, cheat-funded locally only).
- `PRIVATE_KEY` — only for `--broadcast`, read from env; never stored in files or command history.
- `CONFIRM_BROADCAST` — must be `YES` for live broadcast.

## Exact commands

```sh
cd execution-campaign/reports/EX-201-neopin-staking-emergency-vnpt/broadcast
export RPC_URL=<Kaia chain 8217 RPC>
# 1) Dry-run enter (default): simulates buy + approve + enterStaking, exit 0, no broadcast
./run.sh --stage enter

# 2) Intentional live reproduction (NO-GO economically; funds real NPT and locks it 2 days):
export CONFIRM_BROADCAST=YES
export PRIVATE_KEY=<env only>
./run.sh --stage enter --broadcast

# 3) After ~2 days (block.number > unlockBlockNumber), recover NPT principal:
./run.sh --stage exit --broadcast
```

`run.sh` dry-run uses `forge script ... --skip-simulation` so local cheat-funded execution succeeds without real funds. Broadcast mode uses `forge script ... --broadcast` with the key read inside the script via `vm.envUint("PRIVATE_KEY")`.

## Expected output

- Preflight: `Preflight OK: chain=8217 stage=enter owner=0x24bf... pools=2 stakingNPT=900175796338417513683006 vNPTsupply=900033474843812749089415`.
- Dry-run enter: `bought NPT with WKLAY 8060669639610408108`, `entered staking NPT 100000000000000000000`, `unlockBlockNumber <pin+172800>`, `vNPT minted balance 100000000000000000000`, `vNPT totalSupply 900133474843812749089415`; evidence `../evidence/broadcast_dryrun.log` (exit 0).
- Broadcast enter: approve/increaseAllowance + enterStaking tx; vNPT balance +amount; unlock = deposit + 172,800.
- Broadcast exit: `emergencyWithdraw(0)` succeeds only after unlock; NPT principal returned; vNPT balance unchanged (retained unbacked); `staking NPT balance 900175796338417513683006` after all users exit.

## Abort conditions

- `RPC_URL` chain id != 8217; script reverts on wrong chain.
- `owner()==0`, `poolLength()!=2`, state/codehash changed, or paused.
- Broadcast without `CONFIRM_BROADCAST=YES` or `PRIVATE_KEY`; sender balance <0.001 KAIA (needs gas plus 8.0607 KAIA for 100 NPT if not already held).
- `exit` while `block.number <= unlockBlockNumber` (reverts `withdraw locked`); no staked position; NPT principal not restored or vNPT burned unexpectedly.
- Pair orientation/reserve changed or insufficient WKLAY/KAIA; `increaseAllowance` fails.
- Any unexpected revert (`withdraw locked`, ERC20 failure, `Address: call to non-contract`).

## Private mempool / ordering

Kaia has no verified private relay/Flashbots Protect/MEV Blocker endpoint. Submit via direct/own validator node or standard Kaia RPC. The flow is two lock-gated caller-scoped transactions; a copycat cannot steal the caller's stake/principal or vNPT, only stake their own NPT and wait the same 2 days. No bundle/private-mempool dependency.

## Cross-chain funding / exit

See `../evidence/bridge_routes.json`. ETH→Kaia via CEX KAIA withdrawal (OKX fee 0.0037 KAIA, min 0.1 KAIA; other venues larger minimums) or Kaia Bridge Aggregator/LI.FI (Ethereum USDT→Stargate USDT Kaia ~$3.75/~3 min on $1k, provider minimums). Exit NPT→WKLAY on pair `0x645Be...e56b`, unwrap to KAIA, then CEX or Kaia Bridge Aggregator/LI.FI Kaia→Ethereum USDT (~$4.14/~10 min on $1k). Profit is $0 because vNPT is unsellable; principal round-trip loses ~$0.002 before fixed bridge/CEX fees.

## Rollback / exit plan

If `enter` succeeds, NPT is locked in `0x306ee...` until `block.number > depositBlock+172800`; no early exit exists (no admin key). After unlock, `exit` calls `emergencyWithdraw(0)` returning all principal; if `exit` reverts early it costs gas only. If vNPT still has no market, sell recovered NPT back to WKLAY manually on the same pair and unwrap to KAIA. No partial state risk: each stage tx is atomic; failed enter reverts without moving NPT; failed exit reverts without zeroing userInfo.
