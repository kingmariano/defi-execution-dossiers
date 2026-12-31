# EX-148 broadcast package — Procyon PCYAutoCompound JIT (Cronos, chain id 25)

**Verdict: NO-GO (`no_go`). Do not broadcast for profit.** The state-accounting bug is live at pinned block **113833000** (hash `0x1aa91ec7...c1d55f`, 2026-12-24T19:48:52Z): `PCYAutoCompound.balanceOf()` omits `pendingPCY(0,vault)=222,152.548921018567786695 PCY`; deposit mints shares before `_earn()` realizes rewards, and immediate withdraw charges 5%. Expected net is only **$0.53662** on the verified 8 WCRO path and max **$0.56394** even optimized near the $500 capital budget; **below the $5 GO floor**, and bridge/repatriation fixed costs consume most/all of it. The vault is EOA-only (`notContract`), so atomic flashloans are impossible; capital is dust.

## Addresses (Cronos chain id 25)
| Role | Address |
|---|---|
| PCYAutoCompound vault | `0x63A3F0a1DC1944FfA8C8fA7cc1F9fb212ce69E9D` |
| ProcyonFarming (MasterChef) | `0x27e85F98B48D447D0148AFeCa7b149b0E69c2c2e` |
| PCY token | `0xAd421C4F5F091f597361080d47B6f44ED44F155a` |
| WCRO | `0x5C7F8A570d578ED84E63fdFA7b1eE72dEae1AE23` |
| USDC | `0xc21223249CA28397B4B6541dfFaEcC539BfF0c59` |
| WCRO/PCY pair | `0xFa7Eb59bf6c92796d897e6C252BD6a2a862A408b` |
| PCY/USDC pair | `0xf0AE7f424d0ef955C38B613df5cadB2A64288E6A` |
| WCRO/USDC pair (flash source) | `0x9c6b6Ba26E78c73713BDbBEE02fDa1671326b3a4` |
| Old vault sibling | `0x762051d44D68199774a651b5958e385639B76719` |

Explorer: https://explorer.cronos.com/address/0x63A3F0a1DC1944FfA8C8fA7cc1F9fb212ce69E9D and https://explorer.cronos.com/address/0x27e85F98B48D447D0148AFeCa7b149b0E69c2c2e

## Files
- `script/ProcyonJit.s.sol` — forge script. Dry-run (`DRY_RUN=true`) cheat-funds `SENDER` with WCRO slot for local simulation; broadcast reads `PRIVATE_KEY` from env via `vm.startBroadcast(pk)` and requires the EOA to already hold `CAPITAL_WEI` WCRO (wrap CRO first via `cast send 0x5C7F8A570d578ED84E63fdFA7b1eE72dEae1AE23 "deposit()" --value <wei>`). Steps: buy PCY on WCRO/PCY pair, approve vault, deposit (realizes 222k pending PCY after share mint), withdraw shares (5% fee), sell 28–31% PCY to WCRO pair and remainder to USDC pair.
- `run.sh` / `submit.sh` — default `--dry-run`; chain-id 25 + codehash + paused + pending preflight; broadcast requires `CONFIRM_BROADCAST=YES` and `ACKNOWLEDGE_NO_GO=YES_BELOW_5USD_THRESHOLD` and `PRIVATE_KEY` env.
- `test/ProcyonForkVerification.t.sol` — pinned fork proof and controls (8 WCRO, optimized 500 WCRO, old-vault sibling, contract/flash-swap borrower revert `contract not allowed`).
- `unsigned_tx.json` / `calldata.json` — unsigned EOA step templates (no keys/signatures). Steps 1–7 must be separate EOA txs because vault rejects contract callers.
- `foundry.toml`.

## Env vars (names only; never commit values)
`RPC_URL`, `SENDER` (dry-run), `CAPITAL_WEI` (default 8000000000000000000 = 8 WCRO), `SPLIT_BPS` (default 2800; 3100 for 500 WCRO optimization), `PRIVATE_KEY` (broadcast only), `BROADCAST_RPC_URL`, `CONFIRM_BROADCAST=YES`, `ACKNOWLEDGE_NO_GO=YES_BELOW_5USD_THRESHOLD`.

## Commands (from this `broadcast/` directory)
```bash
export RPC_URL="https://cronos.drpc.org"   # or own Cronos RPC; never embed key-bearing URL in files
export SENDER="0x000000000000000000000000000000000000bEEF"
./run.sh --dry-run

# Pinned fork proof (requires archive state at block 113833000):
forge test --match-contract ProcyonForkVerificationTest --fork-url "$RPC_URL" --fork-block-number 113833000 -vv

# Broadcast ONLY with explicit override (NOT recommended; NO-GO):
# export PRIVATE_KEY="<env-only>"
# export BROADCAST_RPC_URL="https://cronos.drpc.org"
# CAPITAL_WEI=8000000000000000000 SPLIT_BPS=2800 CONFIRM_BROADCAST=YES ACKNOWLEDGE_NO_GO=YES_BELOW_5USD_THRESHOLD ./submit.sh --broadcast
```
Expected dry-run output: preflight prints `chain_id=25`, codehash match, `paused=false`, pendingPCY>0, then `Script ran successfully` and `DRY-RUN complete. No transaction signed or broadcast.` (claim `evidence/broadcast_dryrun.log`). Expected fork test logs: 8 WCRO final 11.533939769640656986 WCRO + 0.435316 USDC, gross_usd_e6 550260, gas 927635; 500 WCRO final 503.708861151491918364 WCRO + 0.456513 USDC, gross_usd_e6 577147; controls revert `contract not allowed`.

## Abort conditions
- `cast chain-id` != 25.
- Vault codehash != `0x9c3516e1633b24f497fe0c99362973c905cec42902d9e6d7c88ec15f9469144f` or MC codehash != `0x33653fe207cbd275aad63928d522e17bae70cd7671da2e159ce27a51882d83f8`.
- `vault.paused() == true`; `pendingPCY(0,vault) == 0` (or below 1,000 PCY); zero shares/PCY out; broadcast mode EOA WCRO balance < `CAPITAL_WEI`; missing env confirmation.

## Private mempool / bridge / rollback
- **Private mempool:** no verified Flashbots/MEV Blocker/bloXroute relay for Cronos chain 25; treat as public mempool. Anyone can call public `vault.harvest()` (1% callFee ≈ 2,221 PCY ≈ $0.02 > gas) or deposit first to destroy/steal the JIT. Use trusted direct RPC only; residual race unavoidable.
- **Bridge:** ETH→Cronos via LiFi/Relay depository (live quote 0.01 ETH→462.578 CRO, ~1 s, ~$0.28 loss; fallback Crypto.com bridge/app); Cronos USDC.e→ETH via LiFi/Relay (live quote 1 USDC.e→0.000625 ETH, ~4 s, ~$0.047 loss; fallback hold CRO/USDC or Crypto.com). WCRO is not directly bridgeable in Relay; swap to USDC.e or unwrap to CRO.
- **Rollback/exit:** if buy succeeds but deposit reverts, sell PCY back (0.3% swap fee + slippage) and unwrap/keep CRO; if deposit succeeds but withdraw fails, shares sit in `userInfo[attacker]` and can be withdrawn after unpause or after 7 days (fee-free, locked); do not add capital. If broadcast partially completes, inspect tx receipts before resuming; never reuse a nonce/key improperly.
- No keys/signatures/key-bearing URLs are stored in this package.
