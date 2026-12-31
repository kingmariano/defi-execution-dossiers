# EX-37 broadcast package — BasedBid old BasedBidHook uint16 overflow (Ethereum mainnet)

**Verdict: NO-GO (category `no_go`).** Complete guarded package retained for the record and for the exact conditions that would flip the verdict (see `../REPORT.md`). Expected net now is **~$1.28** (gross 1,204,104,671,969,233 wei = 0.001204104671969233 ETH ≈ $1.788; gas 4,113,894 ≈ $0.51 at block 26682467 base fee 0.0839 gwei; ETH $1,485.28). Profit is below the $5 GO threshold and the residual hook claims (~6.89e9 wei ≈ $0.01) cannot fund a second loop. **Never broadcast without reading `../REPORT.md` and confirming the economics.**

## Addresses (chain id 1)
| Contract | Address | Explorer |
|---|---|---|
| Old BasedBidHook (target) | `0xe4544f99e39B0d120366814F9C84a6BeAb2350CC` | https://etherscan.io/address/0xe4544f99e39B0d120366814F9C84a6BeAb2350CC#code |
| Uniswap v4 PoolManager | `0x000000000004444c5dc75cB358380D2e3dE08A90` | https://etherscan.io/address/0x000000000004444c5dc75cB358380D2e3dE08A90 |
| WETH | `0xC02aaA39b223FE8D0A0e5C4F27eAD9083C756Cc2` | https://etherscan.io/address/0xC02aaA39b223FE8D0A0e5C4F27eAD9083C756Cc2 |
| Deployed exploit | created by `ExploitScript` | `BasedBidExploit` (see `src/BasedBidExploit.sol`) |

Pinned state used for verification: block **26682336** (`2026-12-22T00:25:35Z`, hash `0x403f3fec3b6ef28a09a1122d70c84a5a211c215eb8f242e44abd98ae575943e1`). Latest recheck block 26682467 had identical hook claims (1,204,111,561,594,564 wei) and unchanged runtime code hash `0x3fc025faafda8a240f1a6c62765bb8f694ba988ac3a80ed7574ec33e711de912`.

## Files
- `src/BasedBidExploit.sol` — deployable exploit (`BasedBidExploit`, owner-only `run()`; deploys its own ERC-20 project token and becomes pool owner; one-shot drains hook ERC-6909 native claims and returns seed + profit to owner in the same `run()` tx).
- `script/Exploit.s.sol` — Foundry script: reads live hook claim balance, computes `swapInput = claims * 18205 / 100000`, deploys contract, calls `run{value: seed}()` with `vm.startBroadcast()`.
- `run.sh` — preflight + dry-run by default; `--broadcast` requires `CONFIRM_BROADCAST=YES` and `PRIVATE_KEY`.
- `submit.sh` — private-mempool wrapper; dry-run unless `--send`.
- `unsigned_tx.json` — unsigned deployment + `run()` transaction template (creation bytecode, chainId 1, placeholder from/nonce/fees). Never signed, never broadcast.
- `lib/forge-std/` — vendored dependency (not part of authored verdict file list).

## Env vars (names only; never put keys or key-bearing URLs in files)
- `RPC_URL` — Ethereum mainnet JSON-RPC endpoint for preflight/dry-run (required).
- `PRIVATE_KEY` — only for actual signing/broadcast; export in your own shell, never write it down here.
- `PRIVATE_RPC_URL` — optional private submission endpoint; default in `submit.sh` is `REDACTED/fast` (Flashbots Protect).
- `CONFIRM_BROADCAST=YES` — explicit broadcast gate.
- `PIN_BLOCK` — dry-run fork block; default `26682336`.
- `SENDER_ADDRESS` — optional dry-run sender; default `0x000000000000000000000000000000000000BEEF`.

## Commands
```bash
cd execution-campaign/reports/EX-37-basedbid-old-hook-uint16-overflow/broadcast
export RPC_URL="<your Ethereum mainnet RPC URL>"

# 1) DRY-RUN (default; no signing, no broadcast)
./run.sh
# or: RPC_URL="$RPC_URL" PIN_BLOCK=26682336 ./run.sh --dry-run

# 2) PRIVATE-MEMPOOL BROADCAST (only after reading REPORT.md and independently deciding to proceed)
export CONFIRM_BROADCAST=YES
export PRIVATE_KEY="<your EOA private key in your own shell>"
export PRIVATE_RPC_URL="REDACTED/fast"   # or https://rpc.mevblocker.io
./submit.sh --send
```
`submit.sh --send` calls `forge script script/Exploit.s.sol:ExploitScript --rpc-url "$PRIVATE_RPC_URL" --broadcast --private-key "$PRIVATE_KEY" -vv`. It does not echo the key or RPC URL. You can also sign `unsigned_tx.json` locally (hardware wallet) and set `SIGNED_TX_FILE=/path/to/rawtx` with `PRIVATE_KEY` unset only if modifying the script; current branch still requires `PRIVATE_KEY` env due to `: "${PRIVATE_KEY:?}"` — use the Forge script path or your own wallet prompt.

## Expected output
- Preflight: `chain_id=1`, matching hook code hash, `hook_erc6909_native_claims_wei=1204111561594564` (must be > 1e12).
- Dry-run: `Script ran successfully.`, `Estimated total gas used for script: 4113894`, `SIMULATION COMPLETE.` (no transactions sent). See `../evidence/dry_run.log`.
- Broadcast: two transactions from your EOA: (1) deploy `BasedBidExploit`; (2) `run()` with seed `221208509788290` wei (script recomputes from live claims). In `run()`, hook claims are burned down to `~6.89e9` wei; WETH reward is unwrapped and **all residual ETH (seed + profit) is sent back to the owner in the same tx**. Expected gross profit `1,204,104,671,969,233` wei (`0.001204104671969233 ETH`), net after gas `~$1.28` now.
- Explorer: check deployment and `run()` tx on https://etherscan.io/address/0xe4544f99e39B0d120366814F9C84a6BeAb2350CC (hook claim balance can be checked via PoolManager `balanceOf(hook,0)`).

## Abort conditions (run.sh enforces most)
- chain id != 1 on preflight or broadcast RPC.
- Old hook runtime code hash != `0x3fc025faafda8a240f1a6c62765bb8f694ba988ac3a80ed7574ec33e711de912`.
- Hook `PoolManager.balanceOf(hook,0)` <= 1e12 wei, or has fallen since preflight.
- `CONFIRM_BROADCAST != YES` or `PRIVATE_KEY` unset in broadcast mode.
- Any Forge simulation revert; any unexpected token/hook behaviour.
- No public-mempool submission: use `PRIVATE_RPC_URL`; public submission exposes the exploit to copycats and is not recommended.

## Cross-chain funding / repatriation (ETH treasury)
- Target chain is **Ethereum mainnet**, same as the treasury chain. **ETH → chain: no bridge required**; acquire ETH on mainnet (CEX withdrawal, L1 bridge from L2 via canonical bridge or Across/Stargate). Gas token is **ETH**, already held. Minimum working capital `~0.0002212 ETH` seed (returned in same tx) + gas `~0.000345 ETH`; all-in `~$0.84`.
- If funding from an L2/other chain: bridge ETH via **Across** (fast, ~minutes, fees ~0.05–0.2%) or canonical rollup bridge (slow, ~7 days for optimistic L2), or bridge USDC via **Stargate** and swap to ETH on mainnet (Uniswap v3 WETH/USDC). Fallbacks: CEX withdrawal to mainnet ETH. Time to mainnet inclusion ~1–15 min for fast bridges.
- **Chain → ETH: no bridge/swap**; profit is native ETH returned to the owner EOA by `run()`. WETH is unwrapped inside the exploit. Nothing remains locked; self-minted project tokens remain in the exploit contract (valued at zero).
- Slippage/MEV/bridge failure risks are negligible for this package because no bridge or DEX sale is needed; the only bridge risk arises if you fund from another chain.

## Private mempool / front-running
- Named route: **Flashbots Protect** (`REDACTED/fast`) or **MEV Blocker** (`https://rpc.mevblocker.io`), configured as `PRIVATE_RPC_URL`; `submit.sh --send` uses Forge `--broadcast` to that private endpoint.
- Because the script sends two txs (deploy + `run()`), best practice is a same-block **Flashbots bundle** (`eth_sendBundle` to `https://relay.flashbots.net` with both signed raw txs; requires your own Flashbots auth key/header, not included here) so a copycat cannot see the deployment and drain claims first. `run()` is owner-only, so a copycat cannot call your deployed contract, but can copy the bytecode after seeing it. With private sequential RPC submission the exposure window is one block; profit is tiny so copycat incentive is low.
- If you submit to a public mempool, a searcher can copy the exploit or front-run the `run()` tx and take the claims; do not do this.

## Rollback / failure plan
- If tx 1 (deploy) succeeds and tx 2 (`run()`) reverts: only gas is lost; the contract holds no ETH (seed was attached to `run()` and is returned on revert). You may retry `run()` from the owner with the seed if hook claims remain >1e12.
- If another actor drains the hook claims before your tx: preflight/`run()` aborts on `claims too low` or reward solvency; only gas lost.
- If `run()` succeeds: seed + profit are transferred to owner atomically; there is no second step and no funds left in the contract except 1e12 self-minted project tokens (zero value). No approval/allowance is left to any contract.
