# EX-226 PerpieWallet re-init drain — broadcast package (NO-GO; audit reproduction only)

**Verdict: NO-GO (`no_go`)**. `PerpieWallet.initialize(address)` on the Arbitrum One proxy
`0x4D2D89B3Cd32CA55E133e739b7435886afDc2e93` (impl `0xE162acce45F3f0aEd6Fee337dA6159900dfF5A07`)
has no one-shot `initializer` guard, so any caller can become `owner()` and call `executeTransactions`
to move the wallet's residual ETH. At pinned block **537906413** the wallet holds only
**497,297,518,491,915 wei = 0.000497297518491915 ETH ≈ $0.7646** (Chainlink ETH/USD $1,537.4625);
gross ceiling < $5, net after Across bridges ≈ **$0.66**. The bug is real (and was already exploited
on 2026-12-23), but the remaining value is far below the $5 campaign threshold. Do not run this for
income; the package exists so the path is auditable and reproducible.

## Addresses (Arbitrum One, chain id 42161)
- PerpieWallet proxy (EIP-1967 impl slot `0x3608...2bbc`): `0x4D2D89B3Cd32CA55E133e739b7435886afDc2e93` (2,188 B, codehash `0x20ac2e7d...a9506df`)
- Implementation `PerpieWallet`: `0xE162acce45F3f0aEd6Fee337dA6159900dfF5A07` (2,972 B, codehash `0xe8c803f4...f8f763`)
- Factory: `0x656c1A62f0Ef1907560Bcdb59938E08d770cfE06` (5,731 B; nonce 2 = exactly one CREATE2 wallet ever)
- Current `owner()`: `0xf8De7f08429D091F3FF2E05d7C20fAE2c588E41c` (already taken over in tx `0x3f7f...2a9d`)
- Explorer: https://arbiscan.io/address/0x4D2D89B3Cd32CA55E133e739b7435886afDc2e93

## Files
- `script/PerpieAtomicDrain.s.sol` — preflight + dry-run simulation by default; deploys one
  `PerpieAtomic` helper and calls `run(wallet, attacker, value, 1, sig)` so `initialize(owner)` and
  `executeTransactions` happen atomically in a single tx (no ownership race). Reads `PRIVATE_KEY`
  and `RPC_URL` only from env; never prints keys.
- `foundry.toml` — solc 0.8.28, no dependencies; artifacts land in `forge_out/`, `forge_cache/`,
  `forge_broadcast/` (delete these after running if desired).
- `run.sh` — chain/code/owner/nonce/balance preflight; dry-run by default (`forge script` without
  `--broadcast`); local EVM stubs Arbitrum precompile `0x6C` (`getCurrentTxL1GasFees`) to 0 via a
  cheatcode etch because revm does not model Arbitrum's L1-gas precompile. On real Arbitrum the
  precompile is native and the wallet's `gasless` modifier refunds the real L1 fee to `tx.origin`.
- `submit.sh` — explicit broadcast wrapper; requires `CONFIRM_BROADCAST=YES_I_UNDERSTAND_EX226_NO_GO`,
  `PRIVATE_KEY`, and `RPC_URL`.
- `tx_unsigned.json` — unsigned illustrative templates (not signed, not broadcast).

## Exact commands (env names only; never paste keys into files or shell history)
```bash
cd execution-campaign/reports/EX-226-perpie-wallet-reinit/broadcast
export RPC_URL="<your Arbitrum One RPC URL>"   # e.g. your own node/private RPC; do not hardcode key-bearing URLs
bash run.sh                                    # DRY-RUN: preflight + fork simulation, sends nothing
# Only if you deliberately want to reproduce on-chain (NO-GO; dust):
export PRIVATE_KEY="<your key from a secure env/keystore>"
export CONFIRM_BROADCAST=YES_I_UNDERSTAND_EX226_NO_GO
bash submit.sh
# or: forge script script/PerpieAtomicDrain.s.sol:PerpieAtomicDrain \
#        --rpc-url "$RPC_URL" --broadcast --skip-simulation -vvvv   (after setting env)
```
Env names: `RPC_URL`, `PRIVATE_KEY`, `CONFIRM_BROADCAST` (all read from env only).

## Expected dry-run output
Preflight lines showing chain=42161, wallet code size 2188, owner `0xf8De7f08...`, nonce 1,
balance `497297518491915`; then `DRY_RUN: preflights OK... VERDICT NO-GO.` and
`DONE: owner taken and residual ETH sent to attacker` in the local fork trace. The dry-run script
`run-latest.json` lands under `forge_broadcast/` (dry-run only, nothing sent).

## Abort conditions (hard-coded in script and run.sh)
- RPC chain id != 42161; `RPC_URL` empty.
- Wallet proxy codehash != `0x20ac2e7d...a9506df`; EIP-1967 implementation slot != `0xE162...5A07`.
- `nonce() != 1`; `balance < 400,000,000,000,000 wei`; attacker is already `owner()`.
- `CONFIRM_BROADCAST` missing or wrong for `--broadcast`; `PRIVATE_KEY` missing for live broadcast.
- Note: because Arbitrum precompile `0x6C` is not modeled in Foundry's local EVM, broadcast mode uses
  `--skip-simulation`; if you want an extra pre-send check, run `cast call`/`eth_estimateGas` against
  the live RPC before calling submit.sh. The 50e12 wei buffer covers historical L1 gasless refunds
  (~2.7e12 wei total for both calls per `evidence/arb_etherscan_history.json`).

## Private mempool / ordering
Arbitrum One has no public pending-transaction mempool: transactions go to the centralized sequencer
queue (FCFS/priority-gas auction), and there is no Flashbots Protect or MEV Blocker relay for
Arbitrum One (both are Ethereum mainnet only as of Dec 2026 docs). Use a trusted/private RPC or your
own node via `RPC_URL`. The `PerpieAtomic` helper collapses `initialize` + `executeTransactions`
into one atomic transaction, so a searcher cannot take ownership between the two steps. If a
copycat lands `initialize(anyone)` before our tx, our helper's `initialize(attacker)` succeeds again
(the bug is re-callable) and still drains in the same tx — ownership is overwritten to attacker.
Worst-case loss if the tx reverts/races is gas only (~$0.004–$0.01).

## Rollback / exit plan
- No token approvals, no bridge positions, no lock. The helper tx is atomic: if any step reverts, no
  wallet state changes and only gas is spent.
- If tx1 (helper deployment) lands but tx2 fails, nothing is lost except deployment gas; the helper
  holds nothing and can be ignored.
- After a successful drain, attacker receives native ETH on Arbitrum; bridge back to Ethereum via
  Across (see REPORT §2) or keep as Arbitrum gas. No approvals to revoke.
