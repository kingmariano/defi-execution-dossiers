# EX-114 Astro — guarded broadcast package (NO-GO)

**Verdict: NO-GO (`no_go`)**. The deployed vault/game are live and bytecode-fork-verified, but the exploit is conditional on an external victim USDG deposit that does not exist at fresh pin 145,880,000 and cannot be manufactured (self-deposit loses ~$4.70). Under the $500 budget, best-case conditional net is ~$2.96 (<$5); expected net now is **$0.00**. This package is complete and guarded for auditability/re-testing; **do not broadcast**.

## Addresses (Robinhood Chain, chain id 4663)

| Role | Address |
|---|---|
| BankrollVault (ASTROLP) | `0x58D2f2D46af20C357885d540A9c02fDD791Ee1CF` |
| CrashGame | `0xcC679b67eE1AbC40C06CFE20ce4479EFFaD9A407` |
| ProvablyFair | `0x9e07AdC6EEa2eE5c781417f277634104210bA43f` |
| AccessController | `0x77b12cAA89F78be0702e4bC9613FAeaac66e70FB` |
| USDG (6 decimals) | `0x5fc5360D0400a0Fd4f2af552ADD042D716F1d168` |
| Morpho Blue (0-fee USDG flashloan, not usable for cross-tx hold) | `0x9D53d5E3bd5E8d4Cbfa6DB1ca238AEA02E651010` |
| Uniswap v3 USDG/WETH pool (exit fallback) | `0x52e65B17fB6E5BA00Ed806f37Afcd2DaA50271Ca` |

Explorer: `https://robinhoodchain.blockscout.com/address/<address>` (Cloudflare-protected from scripts; RPC is source of truth).

## Env vars (names only; keys only from environment, never in files/logs)

| Env | Purpose |
|---|---|
| `PRIVATE_KEY` | Signing key only from env (Forge `vm.envUint`); use a dummy test key for preview dry-run, never commit/echo |
| `RPC_URL` | Robinhood Chain RPC for dry-run/preview (chain id must be 4663) |
| `PRIVATE_RPC_URL` | Direct sequencer/private RPC only for `submit.sh --broadcast` (no verified private mempool on chain 4663) |
| `STAGE` | `preview` (default, read-only), `deposit`, `transfer_fresh`, `redeem` |
| `DEPOSIT_USDG` | Raw USDG 6dp; tested plan `490000000` (490 USDG); vault max 1,000,000 USDG |
| `FRESH_ADDRESS` / `FRESH_ALLOWED` | Fresh share-recipient address for same-block lock bypass; `FRESH_ALLOWED=YES` required |
| `CONFIRM_BROADCAST` | Must be exactly `YES` for `submit.sh --broadcast` |

## Exact commands

```bash
cd execution-campaign/reports/EX-114-astro-deposit-fee-jit/broadcast
export RPC_URL=https://rpc.mainnet.chain.robinhood.com   # env only; no key-bearing URL in files
# export PRIVATE_KEY=... only in your shell; dummy key is fine for preview
export STAGE=preview
export DEPOSIT_USDG=490000000

# 1) default guarded dry-run / simulation (sends nothing):
./run.sh --dry-run

# 2) optional conditional simulation/broadcast (only if NO-GO conditions flip):
# STAGE=deposit ./run.sh --dry-run
# CONFIRM_BROADCAST=YES PRIVATE_RPC_URL=<direct RPC> STAGE=deposit ./submit.sh --broadcast
```

Direct Forge equivalent (dry-run, no `--broadcast`):
```bash
forge script AstroConditional.s.sol:AstroConditional --rpc-url "$RPC_URL" -vvvv
```

## Expected dry-run output (evidence: `../evidence/broadcast_dryrun.log`)

- Chain 4663; attacker not owner/operator; vault `totalAssets=442,899,658`; `previewDeposit(490,000,000)=1,027,960,865,743,125` shares; `previewRedeem(...)=480,199,999` raw at pre-deposit price; `Script ran successfully`; **no transaction sent**.
- `STAGE=deposit` simulates `approve(USDG,vault,490e6)` then `deposit(490e6, attacker)`; requires funded attacker on fork.
- `STAGE=transfer_fresh` transfers shares to `FRESH_ADDRESS` (requires `FRESH_ALLOWED=YES`); `STAGE=redeem` redeems `DEPOSIT_USDG`-interpreted share amount from attacker after the one-block lock.

## Preflight checks and abort conditions

1. `block.chainid == 4663`; code present at USDG and vault; abort on wrong chain/missing code.
2. Sender must not equal vault `owner()` (`0x5141…`) or `operator()` (`0xcb7a…`); abort if privileged.
3. Vault `totalAssets() > 0`; abort if vault empty/upgraded/paused state changed.
4. For `deposit`: `DEPOSIT_USDG` positive and ≤ `maxDepositAmount` (1,000,000e6); attacker has ≥ amount USDG and gas ETH; wrong balance reverses/reverts harmlessly.
5. For `redeem`: shares unlocked (`lastDepositBlock(owner) < block.number` unless transferred to fresh with `lastDepositBlock=0`).
6. Dry-run first; confirm NO-GO blockers resolved (actual victim deposit exists or explicitly accept loss). Never submit publicly without considering copycats.

## Private mempool / ordering

No Flashbots Protect / MEV Blocker / builder relay verified on Robinhood Chain (Arbitrum Nitro sequencer). No private mempool route exists to our knowledge; use direct sequencer/private RPC if available and pre-sign/prepare. Same-block share-transfer bypass minimizes cross-block exposure but still races a victim tx.

## Rollback / exit plan

- If `STAGE=deposit` lands with no victim: after one block (`lastDepositBlock` clears), redeem all shares (`STAGE=redeem` with share amount); fresh fork shows net loss **−4.702003 USDG** at A=490 plus ~$2.31 bridge round-trip.
- If shares were transferred to `FRESH_ADDRESS`, only the holder of `FRESH_ADDRESS` can redeem; keep that key in env, verify `lastDepositBlock(fresh)=0`; do not lose the key.
- Emergency exit: redeem vault shares for USDG, swap USDG→WETH on Uniswap v3 pool `0x52e65B…` or bridge USDG→ETH via Relay/LI.FI (~$1.35 fee on $500); no admin function needed.
