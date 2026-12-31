# EX-282 Hand of God HogVault harvest JIT — broadcast package (NO-GO; reproduction only)

**Verdict: NO-GO (`no_go`)** at Sonic block **84,793,680** (timestamp `1798594525` = 2026-12-30T01:35:25Z).
The permissionless EOA-only JIT deposit → harvest → withdraw path is real and fork-proven, but the
maximum gross extraction is **$0.0213** (net ≈ **$0.0159** after 3.2M gas at 55 gwei and 1 bp SwapX
fees), far below the **$5** threshold. Future GHOG emissions to this strategy are capped at ~$1.38
under current allocation (12+ years even at 100% capture ignoring fees), so no time-accruing GO.
Do not broadcast this as a profit operation.

## Addresses (Sonic chain id 146; explorer https://sonicscan.org)
- HogVault (`HOGOS_ac`): `0x95857D206f12384913B90dD88257A35901F3651D` (8,021 B, codehash `0x0faed083f2d17702c7b23be09cac86a6d4a1ede44afa5bef8aa723a91f497347`)
- Strategy `HogAutoCompound`: `0xA5dFe9fB3E56845c31cd9C086a604aD86cb57e52` (8,670 B, codehash `0xdb749295f8cc30aebbe27d6c24e453a001f09d3f31674e8fe59b1481f9a8ef67`)
- HOGLP pair (OS/HOG stable): `0x784DD93F3c42DCbF88D45E6ad6D3CC20dA169a60` (15,564 B)
- GHOG: `0x0e899dA2aD0817ed850ce68f7f489688E4D42D9D`; OS: `0xb1e25689D55734FD3ffFc939c4C3Eb52DFf8A794`; HOG: `0xB3804bF38bD170ef65b4De8536d19a8e3600C0A9`
- GHogRewardPool: `0xa7141905e2972c295577882552bede5406daf5ec`
- Sibling GHogVault (harvest reverts at fresh pin): `0xbb501dc65deebccff621f5688e6dc417daa43b04`, strategy `0x05974c4fD29c05906cE08891DE502AEb859FCCc8`

## Files
- `script/EX282NoGoDemo.s.sol` — preflight; dry-run by default; sends nothing. Broadcast branch (only with
  `CONFIRM_BROADCAST=YES_I_UNDERSTAND_EX282_NO_GO` + `PRIVATE_KEY`) executes approve → deposit →
  EOA `harvest()` → withdraw on `DEMO_HOGLP_WEI` HOGLP already held by sender. EOA-only harvest is mandatory
  (`require(!Address.isContract(msg.sender), "!contract")`).
- `foundry.toml` — solc 0.8.20, build output redirected to `/tmp`.
- `run.sh` — preflight (chain 146, code sizes 8021/8670/15564/4973, vault strategy, paused=false, supply/balance/GHOG) + dry-run simulation by default.
- `submit.sh` — refuses unless explicit confirmation, `PRIVATE_KEY`, and `RPC_URL` env are set.
- `tx_unsigned.json` — unsigned illustrative template only (not signed, not broadcast).

## Exact commands
```bash
cd execution-campaign/reports/EX-282-hand-of-god-hogvault-harvest-frontrun/broadcast
export RPC_URL="https://sonic-rpc.publicnode.com"   # or own/private Sonic RPC
bash run.sh                                         # DRY-RUN preflight + simulation; no tx sent
# Reproduction only after reading REPORT.md (NO-GO; dust):
# export PRIVATE_KEY="<from your own env, never commit>"
# export DEMO_HOGLP_WEI="<amount of HOGLP you already hold>"
# CONFIRM_BROADCAST=YES_I_UNDERSTAND_EX282_NO_GO bash submit.sh
```
Env names only: `RPC_URL`, `PRIVATE_KEY`, `CONFIRM_BROADCAST`, `DEMO_HOGLP_WEI`.

## Expected dry-run output
`Preflight OK: chain=146 vault_size=8021 strategy_size=8670 supply=3339375921397854251833 balance=7311564497691976380982 strategyGHOG=29957095246151913708`
then `DRY_RUN: preflight OK. ... DUST ... VERDICT NO-GO.` No transaction is sent.

## Abort conditions
- chain id != 146; code size changed for vault/strategy/HOGLP/GHOG/OS/HOG; vault strategy != constant;
  strategy `paused()==true`; `block.timestamp < lastHarvestTime + harvestInterval`; strategy GHOG balance 0;
  HOGLP totalSupply 0; RPC/decode failure; `DEMO_HOGLP_WEI` missing or sender HOGLP balance below it when armed.

## Private mempool / ordering
No documented Flashbots/MEV Blocker/bloXroute/Merkle/Titan private relay or sequencer private endpoint exists
for Sonic; Sonic is an EVM L1 with public validator/RPC propagation. Use a dedicated/private Sonic RPC or own
node (`RPC_URL`), random submission timing, and preflight simulation. The value is dust (<$0.03), so a copycat
cannot profit after gas; deposit is not secret-critical and harvest credits all current shares pro-rata, so a
copycat harvest does not steal the depositor's share (it can only dilute if it deposits between ours and harvest,
bounded by dust).

## Rollback / exit plan
Vault `deposit`/`withdraw` are `nonReentrant`; if any tx reverts, state is unchanged. If `deposit` lands but
`harvest` fails, the attacker may call `vault.withdraw(shares)` directly (returns principal minus 0.5% MasterChef
+ 0.1% strategy withdraw fees); no admin action needed. If approval lands alone, revoke using standard ERC-20
`approve(vault, 0)`. Do not leave approvals active.
