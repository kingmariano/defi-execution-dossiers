# EX-233 — Scrooge DEX Aggregator router refund sweep — guarded broadcast package

**Dry-run is the default. This package never signs or broadcasts unless you explicitly set `CONFIRM_BROADCAST=YES` and supply `PRIVATE_KEY` from env. No key or key-bearing RPC URL is in any file.**

## Files
- `unsigned_txs.json` — 53 unsigned transactions for the 53 stranded router token balances at pin block 149466882. Each has chain_id 4663, to = ScroogeRouter, value=0, data = `swap(target=V2 router, data=0xc45a0155, tokenIn, amountIn=0, tokenOut=WETH, minOut=0, feeBps=0, recipient=0x…bEEF)`.
- `foundry.toml`, `script/SweepScrooge.s.sol` — Foundry script reading `TARGET`, `CALLDATA`, `EXPECTED_CHAIN_ID`, `PRIVATE_KEY`, `CONFIRM_BROADCAST` from env; `vm.startBroadcast(pk)`; refuses unless confirmed and chain id matches.
- `run.sh` — default `--dry-run` does read-only `eth_call` via `cast call --from 0x…bEEF`; `--broadcast` requires `CONFIRM_BROADCAST=YES` + `PRIVATE_KEY`.
- `submit.sh` — guarded broadcast wrapper.

## Addresses (fresh pin 2026-12-30)
- Chain: Robinhood Chain, chain id **4663**, native ETH gas, explorer https://robinhoodchain.blockscout.com
- ScroogeRouter: `0x7668b4F9E949E392DC3A1B562bf03086Fd35bb82` (10,601 B, codehash `0xd72b21b3dce1128f5114ab617a1f5ca62e5093b893e5eb97613ad1e1c5a614a0`)
- Allowlisted V2 target used: `0x89e5DB8B5aA49aA85AC63f691524311AEB649eba`; view calldata `0xc45a0155` = `factory()`; tokenOut WETH `0x0Bd7D308f8E1639FAb988df18A8011f41EAcAD73`.
- Owner `0xd2DD276fA11947FdF3ABBA35344dDF3B6bA751dC`; feeRecipient `0xd21Ba2Ac73E7e825F929D4b2f70228E806f439aE`; pendingOwner 0; ponsFactory `0x7eD598BcEf8bd9Edd8C97A195C6d13f40801EC7e`; router ETH balance 0; all 53 token balances unchanged from dossier pin.

## Exact commands
```bash
EX=execution-campaign/reports/EX-233-scrooge-dex-aggregator-router-refund-sweep
TX=$(jq -c '.transactions[] | select(.token_symbol=="USDG")' "$EX/broadcast/unsigned_txs.json" | head -1)
export RPC_URL="https://rpc.mainnet.chain.robinhood.com"   # or private/sequencer endpoint env value
export EXPECTED_CHAIN_ID=4663
export TARGET=$(echo "$TX" | jq -r .to)
export CALLDATA=$(echo "$TX" | jq -r .data)

# Read-only preflight (no key, no signature, no broadcast)
"$EX/broadcast/run.sh" --dry-run
# Expected output: 0x000…0000 (uint256 userOut=0) and "DRY-RUN OK: no transaction signed or broadcast"
```
The call succeeds as long as the router still holds the token balance; it sweeps the entire pre-existing balance to the recipient. Check `balanceOf(router)` for the chosen token matches the `token` entry's fresh balance before broadcasting.

### Guarded broadcast (only if you choose to broadcast from your own wallet)
```bash
set -a; . ./.env; set +a          # PRIVATE_KEY only in env/.env (gitignored)
export RPC_URL="..."              # Robinhood sequencer/direct RPC env value; no keys in files
export CONFIRM_BROADCAST=YES
export PRIVATE_KEY
"$EX/broadcast/submit.sh"         # or: "$EX/broadcast/run.sh" --broadcast
```
Broadcast runs `forge script script/SweepScrooge.s.sol:SweepScrooge --rpc-url "$RPC_URL" --broadcast -vvvv`; the script reads `PRIVATE_KEY` from env (`vm.envUint`), checks confirmation + chain id + target code.

## Preflight / abort conditions
1. chain id must be 4663.
2. `code` at ScroogeRouter must be 10,601 B / codehash `0xd72b21b3…14a0`; `owner()` / `feeRecipient()` / `ponsFactory()` / `targets(V2 router)=true` unchanged. Abort on mismatch.
3. Router native balance must be 0 (no extra ETH path value); chosen token `balanceOf(router)` must be > 0 and match the pin amount (if 0, someone swept first → call sends 0 / no value; abort).
4. `run.sh --dry-run` must return success; revert → abort.
5. Because exit quotes are $0.003–$0.015 per top token and gas ~$0.005/token, skip if quoted ETH value <= gas cost (see REPORT.md §5).

## Private-mempool / ordering route
Robinhood Chain is an Arbitrum Orbit L2; transactions are ordered by the chain sequencer and there is no verified Flashbots Protect/MEV Blocker relay. Submit directly to the sequencer RPC (set `RPC_URL` to private/sequencer endpoint env value). Robinhood docs (Dec 2026) state an optional priority fee can be added for earlier ordering; do not set it by default. Public mempool exposure is limited to sequencer feed inclusion; a copycat seeing calldata can replay the same zero-input `swap` and take the router's pot first (max ~$0.18 gross). No approval/allowance is exposed (amountIn=0), so no victim-allowance front-run. If a private endpoint is unavailable, accept bounded copycat risk or do not send (economics are below $5 anyway).

## Rollback / exit plan
- Single atomic `swap` call per token; if it reverts, no state change, only gas lost. If it lands, router balance that token becomes 0 and tokens are at broadcaster address; no second tx to complete.
- You can also sweep up to 8 tokens in one `ScroogeMulti.multiSwap` call (verified fresh fork; 1,309,052 gas for 8 tokens) — use `unsigned_txs.json` entries as reference; any token with no exit quote should not be swept because gas exceeds value.
- After landing, tokens are mostly illiquid copycat/airdrop assets; only 36/53 have live ETH quotes totaling $0.177206 (before gas). Repatriating to Ethereum via canonical Arbitrum bridge requires 7-day challenge + L1 claim gas, and partner bridges have minimums/fees > gross; exit is not economically meaningful.
