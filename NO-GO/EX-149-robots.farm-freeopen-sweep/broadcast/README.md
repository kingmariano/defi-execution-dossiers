# EX-149 broadcast package — Robots.Farm FreeOpen cross-batch sweep (Robinhood Chain, chain id 4663)

**Verdict: NO-GO (`no_go`). Do not broadcast for profit.** The permissionless cross-batch sweep bug is live in deployed code at fresh pin **145905804** (`0xa1d308af...f13f3`, 2026-12-24T20:38:20Z): `Farm.revealBatch` is permissionless and `FreeOpen.revealAndClaim(ownBatchId,serverSeed,ids)` transfers FreeOpen's entire ERC-1155 balance of each caller-supplied id to `batchUser[ownBatchId]=attacker`. But at pin **`pendingCount(FreeOpen)=0`** and FreeOpen item balances are **0** across all 109 historical ids. Trigger requires an external user's pending FreeOpen batch; conditional best-case net is **~$0.48 (<$5)** even if a mythic egg drops and attacker already owns its 3 recipe parts; raw stolen bundle has no observable exit (realizable $0). Robinhood has no public mempool but also no private bundle endpoint.

## Addresses (Robinhood Chain, chain id 4663)
| Contract | Address | Codehash / notes |
|---|---|---|
| FreeOpen | `0x76F6DAb224225Ab5F9c7a5C5F14BC34af08aDd29` | `0xfd291db82ef08a30b4c337b1fbcfc8591ed40ff1d73d2b566b7c9c5ac235cb68`, paused=false, interval=86400s, maxCrate=3, OIL=130,150 |
| Farm | `0x8F0A83Ef95c253FcEd8fEdC440e70fF378155830` | `0xa11452c9a448ca2049d4f200592fa968c129f8baae9c46c6582d398690bd5d5f`, keeper `0xf1f4a172...`, owner `0xe67B...` |
| Items (ERC-1155) | `0xb9754377F3F07d2750F41B4f5A72792d0F1D24f0` | `0x9ee947...e899f3` |
| OIL / Credits | `0xa3647aa0d193306b96286270f8675398a4bfef6d` | PonsV2 token, curve `0xA646B7b5E7Fe2fe68C34867aC11d417a5Aa00A6F` |
| Legacy (sibling) | `0xE2CA6b88D6C7678EB046e06B1b96Ae063386a02f` | proof-gated; 4 pending crate3 batches at pin, not sweepable via FreeOpen |

Explorer: https://robinhoodchain.blockscout.com/address/0x76F6DAb224225Ab5F9c7a5C5F14BC34af08aDd29 and https://robinhoodchain.blockscout.com/address/0x8F0A83Ef95c253FcEd8fEdC440e70fF378155830

## Files
- `script/RobotsFarmSweep.s.sol` — default dry-run (`DRY_RUN=true`) simulates a synthetic victim batch + permissionless reveal + attacker own batch sweep locally with cheatcodes (no broadcast). Broadcast mode reads `PRIVATE_KEY`, `STAGE=open|claim` and env parameters; `open` calls `FreeOpen.open` with keeper-signed payload from `POST https://robots.farm/commit`; `claim` calls `Farm.revealBatch(victimBid,victimSeed)` then `FreeOpen.revealAndClaim(ownBid,ownSeed,ids)`.
- `run.sh` / `submit.sh` — default `--dry-run`; chain-id 4663 + codehash/paused/pending preflight; broadcast requires `CONFIRM_BROADCAST=YES`, `ACKNOWLEDGE_NO_GO=YES_BELOW_5USD_THRESHOLD`, `PRIVATE_KEY`; `STAGE=claim` aborts if `pendingCount(FreeOpen)==0`.
- `test/RobotsFarmForkVerification.t.sol` — pinned fork tests: `test_FreshSweepBug` PASS at 145905804, `test_Control_WrongSeedReverts` PASS (`FARM: seed?`), `test_EggAndRecipeLiquidationPath` PASS (recipe-gated hatch → robot 3004000001 → 150,000 OIL → curve sell 0.000352721303 ETH).
- `unsigned_tx.json` / `calldata.json` — 3 unsigned EOA tx templates (example values placeholders; no keys/signatures).
- `foundry.toml`.

## Env vars (names only; never commit values)
`RPC_URL`, `PRIVATE_KEY` (broadcast only), `BROADCAST_RPC_URL`, `CONFIRM_BROADCAST=YES`, `ACKNOWLEDGE_NO_GO=YES_BELOW_5USD_THRESHOLD`, `STAGE=open|claim`, `OWN_BATCH_ID`, `CRATE_ID`, `OWN_PLAYER_SEED` (uint), `OWN_H` (uint), `OWN_SIG` (0x hex), `OWN_SERVER_SEED` (uint), `VICTIM_BATCH_ID`, `VICTIM_SERVER_SEED` (uint), `IDS` (comma-separated item ids).

## Commands (from this `broadcast/` directory)
```bash
export RPC_URL="https://rpc.mainnet.chain.robinhood.com"
./run.sh --dry-run     # local fork simulation only; PRIVATE_KEY ignored

forge test --match-contract RobotsFarmForkVerificationTest --fork-url "$RPC_URL" -vv
# For pinned fresh pin state (must run soon after pin while RPC retains state):
forge test --match-contract RobotsFarmForkVerificationTest --fork-url "$RPC_URL" --fork-block-number 145905804 -vv

# Off-chain flow if ever overriding NO-GO (NOT recommended):
# curl -s -X POST https://robots.farm/commit -H 'content-type: application/json' -d '{}'
# export STAGE=open OWN_BATCH_ID=... CRATE_ID=0 OWN_PLAYER_SEED=... OWN_H=... OWN_SIG=0x...
# CONFIRM_BROADCAST=YES ACKNOWLEDGE_NO_GO=YES_BELOW_5USD_THRESHOLD ./submit.sh --broadcast
# After observing a pending victim batch, POST https://robots.farm/reveal {"batchId":"<victimBid>"} for seed;
# export STAGE=claim VICTIM_BATCH_ID=... VICTIM_SERVER_SEED=... OWN_BATCH_ID=... OWN_SERVER_SEED=... IDS=...
# CONFIRM_BROADCAST=YES ACKNOWLEDGE_NO_GO=YES_BELOW_5USD_THRESHOLD ./submit.sh --broadcast
```
Expected dry-run output: preflight prints `chain_id=4663`, codehash match, `paused=false`, `pendingFreeOpenBatches=0`, `FreeOpen_OIL=130150000000000000000000`, then `Script ran successfully` / `DRY-RUN complete. No transaction signed or broadcast.` Fork test expected logs in `evidence/fork_fresh_pin_145905804.log`: 3 passed; dropped ids, attacker receives all, `sellRobot_on_stolen_item_success: NO / revert FARM: class?`; egg path curve_eth_out_wei 352721303021668.

## Abort conditions
- `cast chain-id` != 4663; FreeOpen codehash != `0xfd291d...` or Farm codehash != `0xa11452...`.
- `FreeOpen.paused() == true`; broadcast `STAGE=claim` with `pendingCount(FreeOpen)==0` (no victim pending batch) or wrong/missing victim seed/ids; missing explicit env confirmations; no private key in env.
- Do not execute if predicted drops are low-rarity / expected value < gas (~$0.03) or no crypto/on-chain exit for recipe-gated items.

## Private mempool / bridge / rollback
- **Private mempool:** Robinhood Chain is a single-sequencer Arbitrum Orbit L2; no public pending-tx mempool and no documented private bundle endpoint. Submit directly to sequencer `https://rpc.mainnet.chain.robinhood.com` (or own node); optional Priority Gas Auction tip. Sequencer/others with `/reveal` observability can race; first `revealAndClaim` with own batch sweeps; no exclusivity.
- **Bridge:** ETH→Robinhood via LiFi/Across (live quote 0.01 ETH→0.009969653 ETH, ~2 s, ~$0.083 total; fallback canonical Orbit/Arbitrum Delayed Inbox ~10 min); Robinhood→Ethereum via LiFi/LayerSwap (live quote 0.001 ETH→0.00099023 ETH, ~19 s, ~1.5–2%; fallback canonical withdrawal ~7-day challenge + L1 claim). Profit OIL→ETH on Pons curve first (150k OIL→0.000352721303 ETH, 2% fee/tax).
- **Rollback/exit:** if own `open` succeeds but victim already revealed, own batch remains claimable later for attacker's own drops (only gas lost); if attacker revealed victim batch but failed to sweep, victim's `revealAndClaim` reverts at Farm (`FARM: done`) and items remain in FreeOpen for any own-batch holder to sweep — sweep immediately or accept loss to copycat. Do not send repeat txs blindly; verify receipts/state.
- No keys/signatures/key-bearing URLs are stored in this package.
