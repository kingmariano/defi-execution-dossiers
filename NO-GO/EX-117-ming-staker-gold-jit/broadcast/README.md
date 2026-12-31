# EX-117 — MING Staking JIT staker-gold capture — BNB Smart Chain (chain id 56)

## What this package does

Single atomic deployment transaction of `MingJitDrainer` with `msg.value = 0.003 BNB`. Its payable constructor:
1. swaps `0.003 BNB -> MING` through PancakeSwap V2 router `0x10ED43C718714eb63d5aA57B78B54704E256024E` (3% buy tax included),
2. approves and deposits all MING into `Staking 0x9515533189751237D92A77068a61D1D100ABD966`,
3. calls permissionless `Treasury 0x427992090a24122Df5b77b5cC259804af7Ad8844.pushStakerGold()` (pushes 344 XAUT units to Staking and updates the accumulator),
4. calls `Staking.claimYield()` (receives 283 XAUT units = 0.000283 XAUT),
5. calls `Staking.emergencyUnstake(stakedMing)` (90% MING returned, 10% burned to DEAD, no lockup),
6. sells MING back to WBNB/BNB through the router,
7. transfers all XAUT and leftover native BNB to the deployer EOA (`msg.sender`).

All steps are in one transaction, permissionless, no keeper/victim/oracle/role dependency.

## Pinned live state (checked 2026-12-24T19:52:20Z at BSC block 141275823, hash `0x317ac485ce7782797033c89d2b3fbcbd8b9a913e601ccb2e20c4f345ab5e6ff5`)

- `Treasury.stakerGoldHeld()` = `344` XAUT units; `Treasury` XAUT balance = `344` units; native BNB `0.021920` (changed from pinned dossier `0.013010`).
- `Staking.totalStaked()` = `1,177,948,242,172,761,597` wei (1.177948 MING); `Staking` XAUT balance = `1,608` units.
- `MING` `0x35771285a60B2aA5d4f5AcB917cc019Ee1DF7777`; `XAUT` `0x21cAef8A43163Eea865baeE23b9C2E327696A3bf` (6 decimals).
- MING/WBNB pair `0x14BaCB4C10578c6D561b22244b3f5bF0dF1764c8`: reserves `20,410.943909671503290254 MING` / `10.650609189505644519 WBNB`.
- Codehashes unchanged from old pin 141042287 to fresh pin 141275823: Treasury `0x84b9489d58d39c70e79386944b078d872a754390fa2bea4028e08baf2e544bb2` (17,577 bytes), Staking `0xf80c9db646f4362e5de0ce417016e17e3f76f8b41efeb31e72e73fb5c9a6f9ed` (13,344 bytes).
- Gas price at pin: `0.05 gwei`; dry-run deployment estimate `988,349` gas (`0.0000494 BNB`), fork test measured `855,301` gas.
- Expected at 0.003 BNB: `+283 XAUT units` (0.000283 XAUT) and `-0.000472144216789542 BNB` round-trip BNB delta; at live prices BNB `$456.305`, XAUT `$3,617.96`: in-chain net after gas/exit fee `~$0.782`; all-in ETH-treasury net after bridge `~$0.683`. Dust vs `$5` floor.

## Files

- `src/MingJitDrainer.s.sol` — `MingJitDrainer` (atomic constructor executor) + `MingJitDrainScript` (`forge script` entrypoint, reads `PRIVATE_KEY` from env, sends 0.003 BNB).
- `test/MingJitDrainerFork.t.sol` — fork test asserting gold 344 consumed, XAUT gain 283 units, exact BNB delta, no leftover MING.
- `unsigned_tx.json` — unsigned raw deployment tx (`from`/nonce placeholders, exact creation `data`, value `3000000000000000` wei, gasLimit `988,349`).
- `run.sh` — preflight + dry-run simulation (no `--broadcast`).
- `submit.sh` — requires `CONFIRM_BROADCAST=YES`, re-runs preflight/simulation, broadcasts single atomic tx through `PRIVATE_RPC_URL`.
- `foundry.toml` — solc 0.8.24, optimizer 200, evm_version `cancun` (BSC supports PUSH0-era opcodes; pinned Treasury code executes under cancun).

## Required env vars (names only — never commit values)

- `RPC_URL` — BSC chain 56 RPC for preflight/simulation (no key-bearing URLs in files).
- `PRIVATE_RPC_URL` — private submission route; default `https://bsc.rpc.blxrbdn.com` (bloXroute Protect). Alternatives: 48Club `https://rpc.48.club` / `https://privacy.bsc-rpc.com`; Pancake MEV Guard `https://bscrpc.pancakeswap.finance`.
- `PRIVATE_KEY` — funded BSC deployer key, read from env only.
- `CONFIRM_BROADCAST` — must be exactly `YES` for `submit.sh`.
- Optional `FORK_BLOCK=141275823` for pinned dry-run.

## Exact commands

```bash
cd execution-campaign/reports/EX-117-ming-staker-gold-jit/broadcast
export RPC_URL="<BSC chain-56 RPC>"                 # never put key-bearing URL in files
export PRIVATE_RPC_URL="https://bsc.rpc.blxrbdn.com" # or 48Club / Pancake MEV Guard
export PRIVATE_KEY="<your funded low-balance BSC key>"
export FORK_BLOCK=141275823
./run.sh --dry-run                # preflight + simulation only, no broadcast
# review output: Script ran successfully, CREATE MingJitDrainer with value 0.003 BNB, gas ~988,349
CONFIRM_BROADCAST=YES ./submit.sh # broadcasts ONE atomic deployment tx (irreversible)
```

Manual dry-run (simulation only):

```bash
forge script src/MingJitDrainer.s.sol:MingJitDrainScript \
  --fork-url "$RPC_URL" --fork-block-number 141275823 --slow -vvvv
```

Note: a value-bearing tx cannot be simulated from a zero-balance dummy key on a remote fork; fund the sender with 0.003 BNB + gas on the fork (or use a real low-balance key) for `--fork-url` dry-run. The fork test reproduces the full path with `forge test --fork-url "$RPC_URL" --fork-block-number 141275823`.

## Preflight / abort conditions (enforced by `run.sh` and `submit.sh`)

Abort on any of:
- `cast chain-id` != `56`;
- Treasury codehash != `0x84b9489d58d39c70e79386944b078d872a754390fa2bea4028e08baf2e544bb2`;
- Staking codehash != `0xf80c9db646f4362e5de0ce417016e17e3f76f8b41efeb31e72e73fb5c9a6f9ed`;
- `Treasury.stakerGoldHeld()` == 0 or != 344 (gold already pushed/consumed or changed — re-simulate and re-price);
- `Staking.totalStaked()` == 0 or Staking XAUT balance < 344 units;
- sender BNB balance < 0.0032 BNB (0.003 value + gas);
- simulation reverts.

## Expected output

- Deployer EOA receives `283` XAUT units (`0.000283 XAUT`, 6 decimals) and txs' leftover BNB after round-trip: `0.003 BNB` spent, `0.002527855783210458 BNB` returned by MING sale → net BNB delta `-0.000472144216789542 BNB`; plus gas `~0.000057 BNB`; in-chain net after 0.05% XAUT pool fee `~$0.782` at live prices.
- Exit XAUT: 0.000283 XAUT -> USDT on PancakeSwap V3 XAUT/USDT pool `0x83A0A8A723262651Ae9C54BBbA929F167443bC59` (fee `500` = 0.05%, ~$1.195M liquidity, fee cost ~$0.000512); or XAUT/WBNB pool `0xA8552bd2bd061885ab04C0CbfDC8493744D9318d` (fee 0.25%). Then bridge WBNB/USDT BSC -> ETH via LI.FI `gasZipBridge` (~0.25% + ~$0.005 BSC gas; evidence quote 0.002528 WBNB -> 0.000740759 ETH, 8s).

## Explorer links

- Treasury: https://bscscan.com/address/0x427992090a24122Df5b77b5cC259804af7Ad8844
- Staking: https://bscscan.com/address/0x9515533189751237D92A77068a61D1D100ABD966
- MING token: https://bscscan.com/token/0x35771285a60B2aA5d4f5AcB917cc019Ee1DF7777
- XAUT: https://bscscan.com/token/0x21cAef8A43163Eea865baeE23b9C2E327696A3bf
- MING/WBNB pair: https://bscscan.com/address/0x14BaCB4C10578c6D561b22244b3f5bF0dF1764c8

## Private mempool / ordering

BSC is EVM with public mempool risk: a searcher who sees `pushStakerGold()`+deposit+claim calldata in public pending tx can copy the atomic bundle with higher gas and consume the 344 pending XAUT units first. Use `PRIVATE_RPC_URL` with bloXroute Protect (`https://bsc.rpc.blxrbdn.com`, or authenticated `bsc_private_tx`), 48Club (`https://rpc.48.club` / `https://privacy.bsc-rpc.com`), or Pancake MEV Guard (`https://bscrpc.pancakeswap.finance`). Exact submission command is in `submit.sh`: `forge script src/MingJitDrainer.s.sol:MingJitDrainScript --rpc-url "$PRIVATE_RPC_URL" --broadcast --slow -vvvv`. Never submit via public RPC. Copycat sees the deploy+constructor calldata only when revealed; if it wins the race, your tx reverts atomically and you lose only gas (~$0.02-$0.03) plus funding/bridge fees (~$0.05).

## Rollback / exit plan

- Atomic constructor: if gold was already pushed or copycat wins, `pushStakerGold`/`claimYield` reverts and the whole CREATE reverts; no MING/WBNB is left stuck and no principal is lost beyond gas.
- If the tx lands, XAUT and leftover BNB are in your EOA; no lockup/cooldown. Sell XAUT on Pancake V3 XAUT/USDT (0.05%) or XAUT/WBNB (0.25%); if a swap fails or quote moves, hold/retry XAUT (Tether Gold is liquid) or use a CEX fallback.
- No admin/owner function or withdrawal is required; do not call `requestUnstake` (24h delay path) — the constructor uses instant `emergencyUnstake` with 10% burn.
