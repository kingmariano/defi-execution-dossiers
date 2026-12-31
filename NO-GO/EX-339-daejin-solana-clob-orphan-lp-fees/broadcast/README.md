# EX-339 — Daejin CLOB market 883 — Solana — NO-GO broadcast/reproduction package

**Status: NO-GO.** The dossier's opportunity was live at slot 487,058,414 (2026-12-28) but has been
captured by an existing LP by fresh pinned slot 487,644,757 (2026-12-30). This package is auditable
and safe by default: `run.sh` is read-only preflight and aborts because `lp_fees = 0`.

## Addresses (Solana mainnet-beta)
- Program: `EJMhw3BibsxMj8az8DsE1D8qUpUDyPSssX2tKpWQ3jeM` (ProgramData `65f4qmrFv56i2S4rmq7MBUu7P5RJkRVFsGmDRcW1gEox`; ELF sha256 `61a2bda80eeab7d281f37799051be30984b56630ff0e23fcfd82e86bfb3ff0ba`, unchanged vs dossier)
- Market 883: `BVQYgySANQ6TVhx1vhkfdtvAYKbXCigkafRAvUTkt4Uk`
- Vault: `7244SWpLKd9VvinAtSEqtKbWNvjeM7RQRbZFEANs8JFT`
- AMM: `AyWwV2BBnWMDTiD7nv4MF3vWHpB3MJNL2wDnSFxKH8Me`
- Config: `3WRCybjfyHCWjt3i8biXUaPrz9VfqGxHRN4iReh7Jt58` (`min_liquidity = 50,000,000` raw = 50 USDC)
- USDC mint: `EPjFWdd5AufqSSqeM2qN1xzybapC8G4wEGGkZwyTDt1v`

## Current live state (fresh pin slot 487,644,757)
- `lp_fees = 0` raw USDC (dossier had 880,571,499 raw = 880.571499 USDC)
- `lp_shares = 50,000,000` raw (50 USDC LP shares, dossier had 0)
- `acc_fee_per_share = 17,761,204,380,000`
- Existing LP position `CN4brGDZZh3ZzwGqJQApntZ3PGJRGABJXjuSunvGz6BP` (owner `78m79PCcHhQ5MyuNKWPQYB4Z3Epwo6mDZJ8S4MyMYLqF`) holds 50,000,000 shares, reward_debt 886,949,133 raw, entitlement 888,060,219 raw, pending 1,111,086 raw (~$1.11) — the ~880.57 USDC orphan fees were already folded and claimed.
- Fresh LiteSVM test with deployed ELF + live accounts: a new attacker `add_liquidity(50 USDC)` succeeds but `claim_lp_fees` credits **0** raw (reward_debt set to current accrued fees), and the market already has 50 USDC LP shares. Resolved market 394 (16.916674 USDC orphan `lp_fees`, 0 shares) reverts `MarketInactive` (6020) on `add_liquidity`. No active market has orphan LP fees > 0.

## Exact commands (no keys in commands or files)
```bash
# Read-only preflight / reproduction (expected exit 3 ABORT):
./run.sh
# Optional full LiteSVM reproduction of the original dossier PoC (from research artifacts):
# copy research/.../wave_47/work/daejin/poc to /tmp and run the adapted script in evidence/.
```
Broadcast is intentionally impossible at current state. If state ever re-opened, `submit.sh` requires
`CONFIRM_BROADCAST=YES` and `SOLANA_PRIVATE_KEY` from env, plus `@solana/web3.js @solana/spl-token bs58`
installed outside this folder. `attempt_fee_capture.js` prints the instruction plan and aborts on the
same preconditions; **do not** use without re-reading the deployed IDL/account layout.

## Preflight abort conditions
1. `resolved || voided || paused` -> abort (add_liquidity returns MarketInactive 6020).
2. `lp_fees == 0` or `lp_shares != 0` -> abort (no orphan fees / already captured).
3. `lp_fees < 50 USDC` -> abort (below config min / economic floor).

## Private mempool / ordering (Solana)
Solana has no public EVM-style mempool and no Flashbots; transactions are forwarded to leaders/tpu.
Use a direct low-latency RPC / Jito bundle (`sendBundle`) or stake-weighted QUIC TPU submission to
avoid copycats; a copycat can replicate the permissionless instructions, and the first LP deposit
closes the fee-fold. At the live state, no copycat profit exists. Dossier PoC was LiteSVM-only; no
mainnet transaction was broadcast.

## Repatriation (if it were live)
Profit asset is native USDC on Solana; no token sale needed. ETH treasury -> Solana via Relay/deBridge
or CEX to acquire SOL gas + 50 USDC; Solana -> ETH via USDC->ETH on Relay/deBridge/CCTP->Ethereum then
sell, or CEX. Fixed bridge fees (~$0.2-$1)*would be material relative to $830 but still positive.

## Rollback/exit
Not applicable at NO-GO. Original path locked 50 USDC as LP principal until `resolved && AMM settled`
(`remove_liquidity` reverts before resolution); worst-case loss would be 50 USDC principal + fees.
