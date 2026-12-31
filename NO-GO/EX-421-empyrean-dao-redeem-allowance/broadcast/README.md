# EX-421 Empyrean DAO — guarded execution package (Aurora mainnet, chainId 1313161554)

**Verdict: NO-GO (`no_go`).** This package is complete and reproducible for audit, but **do not execute**: max gross extraction is **$0.06996** (69,974 raw USDC.e net of 4 raw swap input), below the $5 GO floor and below all-in cross-chain funding/repatriation cost. On Aurora alone, fresh net is **+$0.02774** after 373,834 gas at 70,000,000 wei and ETH $1,613.21.

Everything is dry-run by default. No key is required for preflight/fork-sim. Broadcasting requires `CONFIRM_BROADCAST=YES_BROADCAST_EX421` **and** `PRIVATE_KEY` from env **and** `--broadcast`.

## Live targets (pin 231435955, 2026-12-31T00:20:28Z, hash `0x27bba58b...`)

| Role | Address | Live state |
|---|---|---|
| RD4 redeem (exploit) | `0x134DADF075cB331f22934D318D5D463C9c0Fb932` | runtime 1,144 B, keccak `0xdf081dfc6c8c15eb213c0074c3945969cf3a70b4c20a044800e68acde830c7a6`; slot4 multiplier = 1,400,142,262,470,753,400; owner/deployer payer `0xD6b8...` |
| USDC.e (6 dp) | `0xB12BFcA5A55806AaF64E99521918A4bf0fC40802` | deployer balance **69,978 raw**; allowance deployer→RD4 **999,107,354,379,646 raw** |
| EMPYR (9 dp) | `0xE9F226a228Eb58d408FdB94c3ED5A18AF6968fE1` | TLP price ~$0.000065/EMPYR; token contract holds locked 915,000,000 raw USDC unreachable |
| Trisolaris TLP pair | `0x6e46c69FE35eF5BB78D7f35d92645C74245a6567` | token0 USDC, token1 EMPYR; reserves **78,806 raw USDC / 1,211,775,817,488 raw EMPYR** |
| Deployer/payer EOA | `0xD6b8CB253FD756c9f8570b07867968E336D39619` | holds 69,978 raw USDC.e |

Explorer: `https://explorer.aurora.dev/address/0x134DADF075cB331f22934D318D5D463C9c0Fb932` · `https://explorer.aurora.dev/address/0x6e46c69FE35eF5BB78D7f35d92645C74245a6567`

## Commands (copy-pasteable; env names only)

```bash
cd execution-campaign/reports/EX-421-empyrean-dao-redeem-allowance/broadcast
chmod +x run.sh submit.sh

# 1) Read-only preflight (default, no key needed, no tx signed/sent)
RPC_URL="https://mainnet.aurora.dev" ./run.sh

# 2) Local fork simulation at pin 231435955 (no broadcast, uses forge test)
RPC_URL="https://mainnet.aurora.dev" ./run.sh --fork-sim

# 3) Broadcast (NO-GO — do not run; requires explicit gates and key from env only)
export RPC_URL="https://mainnet.aurora.dev"
export PRIVATE_KEY="<your 0x key>"
export CONFIRM_BROADCAST="YES_BROADCAST_EX421"
./run.sh --broadcast
# or: CONFIRM_BROADCAST=YES_BROADCAST_EX421 ./submit.sh
unset PRIVATE_KEY CONFIRM_BROADCAST
```

Env vars: `RPC_URL` (keyless; default `https://mainnet.aurora.dev`), `PRIVATE_KEY` (broadcast only), `SENDER` (optional dry-run), `CONFIRM_BROADCAST`. Key-bearing RPC URLs are refused by `run.sh`.

## Expected output (fresh fork / preflight)

- Preflight: `deployer_usdc_raw=69978 allowance_raw=999107354379646`; script logs max EMPYR 49,979,921 raw, expected payout 69,978 raw, expected net 69,974 raw ($0.06996 gross, $0.02774 net after gas).
- Fork sim: 3 tests PASS (`test_fresh_exploit_max`, `test_negative_controls`, `test_overcap_reverts`); fresh gas 289,834 internal + 4×21,000 intrinsic = 373,834; attacker USDC 4 → 69,978; deployer 69,978 → 0; over-cap 49,979,922 EMPYR reverts; RD1/RD2/RD3 revert; locked 915 USDC untouched.

## Abort conditions (enforced in `run.sh` + Solidity preflight)

- Chain id ≠ 1313161554 (Aurora).
- RD4 runtime codehash ≠ `0xdf081dfc...`; RD4 slot4 multiplier changed/0 (disabled).
- Deployer USDC balance ≠ 69,978 raw (already drained/changed) or allowance < 69,978 raw.
- TLP reserves changed from 78,806 / 1,211,775,817,488.
- Exact-out max EMPYR no longer costs 4 raw USDC or payout math no longer 69,978 raw.
- Broadcast sender USDC < 4 raw or ETH gas < 0.00001 ETH.

## Private mempool / ordering

Aurora mainnet has **no verified Flashbots-style private relay**. The 4-step EOA sequence cannot be hidden from block producers; a copycat can replicate it for $0.000004 + gas and drain the deployer before you. If executing anyway, submit directly to a trusted Aurora RPC/own node with fresh nonce and tight timing; a helper contract could make steps atomic but deployment/callback gas exceeds the $0.0699 gross. Worst-case loss if front-run after buying EMPYR: 4 raw USDC ($0.000004) + gas up to ~$0.042 (plus bridge costs if funded cross-chain).

## Rollback / exit plan

If a partial sequence lands and another agent drains the deployer, do not continue: `RD4.redeem()` reverts on insufficient deployer balance, leaving only the 4 raw USDC swap loss and gas spent. There is no protocol position to unwind; EMPYR bought on TLP can be sold back for dust (~$0.00003) if desired. If gas/ETH rises above break-even (0.116 gwei at current ETH) or deployer allowance is revoked, abort — do not top up.
