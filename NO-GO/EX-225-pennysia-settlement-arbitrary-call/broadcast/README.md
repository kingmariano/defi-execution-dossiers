# EX-225 Pennysia Settlement SYNC arbitrary-call — broadcast package (NO-GO)

**Verdict: NO-GO (`no_go`)**, confidence HIGH. `PennysiaSettlement`
`0x3Aad97E5a91b8e43b7Dc830aCEb004307678795E` (18,818 B, codehash
`0xfdfa6d9caa67893b522eb6ae94bb708ca63be742d565d11fd597e94eba9b130d`) trusts attacker-supplied
`spendAs`/`venue`/`callData` in `executeSwap` SYNC routes, but at fresh block 26740056
`swapEnabled()=false` and `sodaxOpenEnabled()=false`; `executeSwap` reverts `SwapDisabled()` (0x0a4f9ef2).
Owner is Safe `0xF2DBC9404e7e4dA11c3BaAAb876a77526e648E91` (3/3, 3 EOA owners, modules empty, no
guard). There is no permissionless re-enable and no funded approved victim. **Do not broadcast.**

## Addresses (Ethereum mainnet, chain id 1)
- PennysiaSettlement: `0x3Aad97E5a91b8e43b7Dc830aCEb004307678795E` (18,818 B)
- Owner Safe: `0xF2DBC9404e7e4dA11c3BaAAb876a77526e648E91` (threshold 3/3)
- Owners: `0x55e5C86512046A7B10F1baFBB3C41343b3E0Ff9F`,
  `0xde27198Fb1b7E232ff062956d42Cd77A0Acd6038`, `0xd5453291671e4080b435bF71377Fa65865BA2288`
  (all code-less EOAs)
- Tokens: USDC `0xa0b86991c6218b36c1d19d4a2e9eb0ce3606eb48`; wstETH
  `0x7f39c581f595b53c5cb19bd0b3f8da6c935e2ca0`; YUNO correct
  `0x4b4f5286e0f93e965292b922b9cd1677512f1222` (dossier `0x04b4...` has no code)
- Historical exploit tx: `0x2716c50e450272240f68f2827bcb4a336c2ac520951e0e530154566c295b732d`
  block 26399314; owner kill switches: `SwapEnabledUpdated(false)` block 26400237,
  `SodaxOpenEnabledUpdated(false)` block 26400266.
- Explorer: https://etherscan.io/address/0x3Aad97E5a91b8e43b7Dc830aCEb004307678795E

## Files
- `script/PennysiaSettlementDemo.s.sol` — preflight (chain, size, owner, flags) + guarded exploit
  construction (`FakeToken`, `PennysiaAttacker`) kept auditable; default dry-run; refuses/aborts while
  `swapEnabled=false`; armed path requires `VICTIM`, `VICTIM_TOKEN`, `VICTIM_AMOUNT` env vars and would
  only run if owner re-enabled.
- `foundry.toml` — solc 0.8.36, no dependencies.
- `run.sh` — preflight checks chain=1, code size=18818, owner=Safe, threshold=3, swapEnabled=false,
  sodaxOpenEnabled=false; aborts if state changed.
- `submit.sh` — refuses unless `CONFIRM_BROADCAST=YES_I_UNDERSTAND_EX225_NO_GO`, `PRIVATE_KEY`, `RPC_URL`
  are set; still simulates/refuses while disabled.
- `tx_unsigned.json` — unsigned illustrative `executeSwap` template (reverts now).

## Exact commands
```bash
cd execution-campaign/reports/EX-225-pennysia-settlement-arbitrary-call/broadcast
export RPC_URL="https://ethereum.publicnode.com"    # or trusted node
bash run.sh                                          # DRY-RUN preflight; sends NOTHING
```
Do not run `submit.sh` / `--broadcast` while NO-GO. If the owner ever re-enables and a funded allowance
appears, re-audit first, use Flashbots Protect `REDACTED` (or MEV Blocker) for
submission, and only then consider an armed run.

## Expected output (dry-run)
`Preflight OK: chain=1 Settlement=0x3Aad...795E size=18818 owner=0xF2DB...8E91 threshold=3
swapEnabled=false sodaxOpenEnabled=false`, `VERDICT NO-GO...`, and Forge logs showing owner Safe,
`swapEnabled=false`, `sodaxOpenEnabled=false`, `DRY_RUN: no transaction sent`.

## Abort conditions
- chain id != 1; code size != 18818 (or codehash changed); owner != Safe; threshold != 3;
  `swapEnabled` or `sodaxOpenEnabled` becomes true (state changed -> re-audit);
  `CONFIRM_BROADCAST`/`PRIVATE_KEY` absent on armed path; any preflight RPC failure.

## Private mempool / ordering
Ethereum mainnet has private routes: Flashbots Protect `REDACTED` (send raw via
`eth_sendRawTransaction` or `eth_sendPrivateTransaction`), MEV Blocker `https://rpc.mevblocker.io`,
bloXroute/Merkle/Titan builders. They are irrelevant until the path is enabled; do not submit now.
If a future owner re-enables, a public-mempool tx would be copyable/front-runnable because the fake-token
calldata pattern is visible; use private submission and a single atomic tx.

## Rollback / exit plan
Nothing can be broadcast now: `executeSwap` reverts atomically at the first `swapEnabled` check, so
there is no state change and worst-case cost is gas (~$0.17 at 2.18M gas × ~50 Mwei). No funds, tokens,
collateral, or bridge exposures are locked. If a future re-enable is observed, re-run full state and
allowance checks before any action; abort if no funded approved holder exists.
