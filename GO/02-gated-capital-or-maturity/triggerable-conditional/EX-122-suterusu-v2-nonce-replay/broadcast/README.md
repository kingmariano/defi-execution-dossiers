# EX-122 — Suterusu V2 nonce-replay broadcast package (BSC, chain id 56)

Read-only dry-run is the default. Nothing is signed or sent unless you pass `--broadcast` **and** set `CONFIRM_BROADCAST=I_UNDERSTAND_BROADCAST_OWN_FUNDS` and `PRIVATE_KEY`.

## What it does
Per funded V2 pool, the runner:
1. Preflights chain id 56, proxy implementation address (`impl` slot unchanged), pool `unit`, `totalBalance>0`, pool custody balance and dry-run PnL.
2. Registers two fresh Suterusu ZK keypairs A/B in the pool (`register`), deposits `T = totalBalance` units from A (`fund`), waits for an epoch rollover (`epochLength=24` blocks, block-based epoch), generates a transfer proof A→B for `T` units, sends the identical `transfer` calldata twice in the new epoch (first call wipes `nonceSet` via `rollOver`, second replay passes `validateNonce`), waits for the next epoch rollover, generates a burn proof for B's doubled `2T` balance, and calls `burnTo(you, B, 2T, ...)` to receive `1.98*T*unit` (98% pool gain after 1% burn fee).
3. For ERC-20 pools, acquires the deposit token on PancakeSwap V2 (`swapETHForExactTokens`), approves the pool, and swaps the post-burn proceeds back to BNB via `swapExactTokensForETH`.

## Files
- `attack.js` — Node runner (reads `PRIVATE_KEY` only from env in broadcast mode; never prints it).
- `run.sh` — wrapper; installs npm deps into `/tmp` (never in this folder), loops over `POOLS`.
- `submit.sh` — guarded `--broadcast` entrypoint.
- `package.json` — JS dependency set (web3 1.5.3 + Suterusu proof libs).
- `SubmitRawTx.s.sol` — self-contained Foundry script reading `PRIVATE_KEY` via `vm.envBytes32` and `vm.startBroadcast()`; use for submitting pre-built calldata (`TX_TO`, `TX_DATA`, `TX_VALUE` env vars). Dry-run: `forge script ...` without `--broadcast`.
- `unsigned_tx_template.json` — unsigned deposit-stage template (no signature/key).
- `lib/` — vendored Suterusu JS utils/provers from commit `e31141d` (MIT; LICENSE included). Vendored, not listed in `verdict.json.files`.

## Env vars (names only)
- `RPC_URL` — BSC RPC endpoint (never commit key-bearing URLs).
- `PRIVATE_KEY` — only for broadcast; read from env, never logged.
- `CONFIRM_BROADCAST=I_UNDERSTAND_BROADCAST_OWN_FUNDS` — required for any send.
- `POOLS` — default `BNB_V2,BUSD_V2,CAKE_V2,SUTER_V2`; optional `xSUTER_V2`, `BAKE_V2` (not economic/empty).

## Commands (from this `broadcast/` directory)
Dry-run (read-only, no key needed):
```bash
export RPC_URL="https://bsc-datacenter.publicnode.com"   # use your own RPC; never put keys in files
POOL=BNB_V2 ./run.sh --dry-run
```
Broadcast (requires explicit confirmation + funded BSC wallet with BNB for native deposit/gas or token swaps):
```bash
export RPC_URL="https://your-bsc-rpc"
export PRIVATE_KEY="0x..."                    # env only; never echo or save
export CONFIRM_BROADCAST=I_UNDERSTAND_BROADCAST_OWN_FUNDS
POOLS=BNB_V2,BUSD_V2,CAKE_V2,SUTER_V2 ./run.sh --broadcast
# or: ./submit.sh
```
Recommended private ordering: submit to a protected BSC RPC (bloXroute BSC Protect, 48Club validator private tx, or NodeReal protected endpoint) by setting `RPC_URL` to that private endpoint before running `submit.sh`. BSC has a public mempool; do not submit these multi-block transactions on the public endpoint if a copycat can monitor the pool.

## Expected output at fresh pin (BSC block 141276721, BNB $457.44)
- `BNB_V2`: deposit 0.04 BNB (4 units), receive 0.0792 BNB; gross +0.0392 BNB; gas-equivalent ~0.000550 BNB; net ~+0.03865 BNB ($17.68). Fork-verified at pin: `evidence/fork_bnb_replay.log` (+0.028203772 BNB at 1 gwei gas).
- `BUSD_V2`: +1.69 USD net; `CAKE_V2`: +5.47 USD net; `SUTER_V2`: +1.10 USD net. Token exits at live Pancake V2 reserves; xSUTER/DAI excluded (no/negative exit after gas).
- Total net after swaps/gas and deBridge ETH<->BNB bridge: ~**$24.94**; min capital ~**$38.34** (0.025 ETH bridged + mainnet gas).

## Abort conditions
- Wrong chain id, changed implementation, zero `totalBalance`, `unit` mismatch, pool balance < `totalBalance*unit`.
- Sender BNB/token balance insufficient; no token liquidity.
- Replay tx lands outside the proof epoch: script aborts after tx1 if receipt block epoch mismatch; do not blindly retry with same nonce. Recovery rollback: wait next epoch, generate burn proof for B's `T` (not `2T`) balance and call `burnTo` to recover ~99% of deposit minus 1% fee and gas (see REPORT §9).
- Any receipt status 0 reverts the stage; stop and inspect.

## Explorer links
- BNB_V2: https://bscscan.com/address/0x5bb6eE37a6503fe381207c3BAC0Aa6d7B33590Fa
- BUSD_V2: https://bscscan.com/address/0x382926Ba4D92E5d7652A85Aa7085Ffb15b6b6C89
- CAKE_V2: https://bscscan.com/address/0xa19e53Af2381F34AEcA80cDcEBF6c4a3F37037a2
- SUTER_V2: https://bscscan.com/address/0x1E02013eF23C1784b3c2E2c08b1e4c253ABa2b85
- V2 impls: SuterETH 0x934cc5704165711296207b5afc87933ae0685a4c; SuterERC20 0x483665227aefcc74d02576e91909607c4fdf153a
