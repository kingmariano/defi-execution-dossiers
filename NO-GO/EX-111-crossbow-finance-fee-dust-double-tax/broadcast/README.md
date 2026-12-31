# EX-111 — Crossbow Finance fee-dust double-tax undercharge — Robinhood Chain

**Live verdict: NO-GO (`no_go`).** This package is a guarded reference for auditing/reproducing the
deployed-code bug. It never broadcasts by default.

## What the bug is

`ManifoldCoreRH` (impl `0xa04ba0cB6F3F85aaFc408bFdb0fe31C03A155De7`, keccak
`0x20724833ce29ab749e310e36796efe767367a195ef526b931246073c0bef98fc`, 78,334 bytes;
factory `0x27658bD271449cD7467Cdb0FD6E6C32F789E9eFB`, generation 0, `perfFeeBps=2000`) charges the
performance fee on in-kind exits in `_chargeInKind` and pays it from loose dust in
`_collectFeeFromDust` (source lines 1703-1717): it adds the **collected fee** to both `withdrawnUSD`
and `taxedUSD`, then `_chargeInKind` adds the full `newProfit` to `taxedUSD` again (line 1556). The
fee leg is therefore double-counted in `taxedUSD`, permanently shielding `r×F = r²×P` (r=20%, so 4%
of realised profit P) from the next outbound fee. It is a **vault-owner fee underpayment on the
owner's own profit**, not third-party principal theft; owner surfaces are owner-only.

At fresh pin **145903774** all 52 vaults (52 VaultDeployed logs; immutable implementation; code hash
unchanged) have no open profit: 3 active vaults are underwater (b3a: contributed $2,517.396,
withdrawn $1,509.173 + live position value $633.629 = $2,142.80; API net -$322; 7a676e: value
$278.46 vs $299.973; 46659a: value $73.45 vs $99.990), closed vaults have value 0/no positions/dust
and already-paid taxes matching historical net (`withdrawn - contributed - taxed <= 0`). The
default vault's live in-kind exit incurs `taxedUSD` delta = 0 and zero treasury fee (fork-proven).
Expected net now is **$0**.

## Commands (from this `broadcast/` directory)

No secrets are stored here. Export `RPC_URL` and (only for broadcast) `PRIVATE_KEY` locally.

```bash
export RPC_URL=https://rpc.mainnet.chain.robinhood.com   # or your Alchemy/archive RPC
# 1) Default dry-run preflight (expected ABORT at live state; no tx signed/sent)
./run.sh --dry-run
# 2) Fresh-pin fork tests (use FORK_BLOCK=latest-5 if the pin has been pruned)
FORK_BLOCK=145903774 ./run.sh --fork-sim
# 3) Dry-run script simulation only if a vault truly has newProfit >= $125 (pass live position value)
EX111_VAULT=0x<vault> EX111_POSITION_VALUE_USD=<usd18> EX111_STAGE=withdrawInKind ./run.sh --dry-run
# 4) Broadcast ONLY with explicit gate, owner key in env, profitable live vault, and dust
export CONFIRM_BROADCAST=YES_BROADCAST_EX111
export PRIVATE_KEY=0x...   # env only; never put in a file
EX111_VAULT=0x<b3a-or-other-owned-vault> EX111_POSITION_VALUE_USD=<usd18> EX111_STAGE=withdrawInKind ./run.sh --broadcast
# Then later outbound to realize the omitted fee leg:
EX111_VAULT=0x<same> EX111_STAGE=pullDust EX111_TOKEN=0xCEC185eB182c47d1bA1EFc84e6959e18cd620Be4 ./run.sh --broadcast
```

`./submit.sh --stage withdrawInKind` requires `CONFIRM_BROADCAST=YES_BROADCAST_EX111`.
Env vars: `RPC_URL`, `PRIVATE_KEY`, `CONFIRM_BROADCAST`, `EX111_STAGE`, `EX111_VAULT`,
`EX111_POSITION_VALUE_USD`, `EX111_MIN_PROFIT_USD` (default 125e18), `EX111_TOKEN_ID`,
`EX111_TOKEN`, `EX111_AMOUNT`, `EX111_PREFLIGHT_ONLY`, `FORK_BLOCK`, `FORK_URL`.

Files: `run.sh`, `submit.sh`, `foundry.toml`, `script/Ex111Crossbow.s.sol`,
`test/Ex111Fork.t.sol`, `unsigned_tx.json` (unsigned template; no tx signed), vendored
`lib/forge-std/` (unlisted).

## Addresses / explorer links (Robinhood Chain id 4663)

- Vault implementation `0xa04ba0cB6F3F85aaFc408bFdb0fe31C03A155De7`
- Factory `0x27658bD271449cD7467Cdb0FD6E6C32F789E9eFB`
- PoC vault `0xb3a6416e1d673547c8eBBeA4803B39078632cdf1` (owner `0x9a7246bf2E1D6C4ad00F4aE254019Be96d7AD5CD`)
- Treasury `0x8680f51Da765288EA163Cd971f0D535A41e37851`; cbBTC `0xCEC185eB182c47d1bA1EFc84e6959e18cd620Be4`;
  USDG `0x5fc5360D0400a0Fd4f2af552ADD042D716F1d168`; TSLA `0x322F0929c4625eD5bAd873c95208D54E1c003b2d`
- Explorer: https://robinhoodchain.blockscout.com/address/0xb3a6416e1d673547c8eBBeA4803B39078632cdf1
- Morpho Blue (Robinhood) `0x9D53d5E3bd5E8d4Cbfa6DB1ca238AEA02E651010` (flashloan provider tested)

## Expected output

- `./run.sh --dry-run` prints contributed/withdrawn/taxed/owner, computed newProfit=0 and exits 1
  with `ABORT: no live profitable vault: newProfit below $125 threshold ... NO-GO`.
- `./run.sh --fork-sim` runs 4 passing tests: fresh-pin bug reproduction (with documented $8 profit
  storage model change: taxed_delta 9.6 = 8 + 1.6; fee 1.6002 USD; later pullTokens undercharge
  0.3200 USD), live b3a underwater negative control (taxed delta 0, treasury fee 0), non-owner
  reverts on owner surfaces, Morpho Blue 1,000 USDG zero-fee flashloan repays and 100M USDG reverts.

## Abort conditions

- chain id ≠ 4663; missing `RPC_URL`; computed `newProfit < EX111_MIN_PROFIT_USD` (live b3a = 0);
  no dust; owner mismatch; missing `CONFIRM_BROADCAST` or `PRIVATE_KEY`; stage invalid.

## Private mempool / ordering

Robinhood Chain is an Arbitrum Nitro L2 with a **private sequencer mempool** (docs "Priority Gas
Auction", active 2026-12-17): pending transactions are not publicly visible; each 100 ms block is
ordered by EIP-1559 priority tip (ties by arrival), with a 12 s queue timeout; reverts still pay
gas/tip. No Flashbots/MEV Blocker relay is documented for this chain; submit directly to the
sequencer via `https://rpc.mainnet.chain.robinhood.com` (or your own node/Alchemy endpoint), set a
sufficient `maxPriorityFeePerGas` if racing, and note L1 data fee + base fee (minimum 0.02 gwei).
For this finding all value-moving surfaces are owner-only (only the vault owner can call
`withdrawInKind`/`pullTokens`), so a copycat cannot steal the call; risk is only that the owner's own
strategy lacks profit.

## Rollback / exit plan

`withdrawInKind` is a full exit of the position to the owner; if the later `pullTokens` fails the
dust remains in the vault and can be retried by the owner. There is no third-party loss to unwind.
At live state the script aborts before any signature.

## Explorer/verification

Fork evidence: `../evidence/fork_fresh_pin.log`. Live state: `../evidence/live_state.json`,
`../evidence/api_snapshots.json`. Full analysis: `../REPORT.md`.
