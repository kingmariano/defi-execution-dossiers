# EX-167 Life DAO stale-RFV redemption — broadcast package (NO-GO)

**Chain:** Avalanche C-Chain, chain ID **43114**, native gas AVAX.  
**Fresh pinned block:** **104005344** (`0xbdcb3bc73e3400e0d149659bb9e31774ffbc2e7e179b369e401b91c11f4459dd`,
2026-12-24T20:38:37Z).  
**Target contract:** old `LifeRedistribution` `0x921E40DbFdA4B3C7339f6F7D197e2C021160eC8b`.  
**Input token:** LF `0x5684a087C739A2e845F4AaAaBf4FBd261edc2bE8`.  
**Output token:** USDC.e `0xA7D7079b0FEaD91F3e65f86E8915Cb59c1a4C664`.  
**Pool:** TraderJoe MIM/LF pair `0xd7cDC2e47aB29a6b651704e39374Bb9857F02e02`.

> **NO-GO.** The stale RFV=558 redemption is real, permissionless and fork-proven at
> pin 103874586 (fresh state identical at 104005344): buy 34,972,401 raw LF (0.034972401 LF) for
> 2,871,635,267,887,521 wei MIM (0.002871635 MIM), redeem for all 195,145 raw USDC.e
> (0.195145 USDC.e). But single-chain net after gas is only **~$0.15** (far below $5), and
> funding/repatriation from the Ethereum treasury is uneconomic (Avalanche Bridge min $3 in /
> $12 out; net negative). One-shot, not loopable.

## Files

- `script/LifeDaoDrain.s.sol` — `simulate()` (default, no key, fork simulation with a
  cheat-funded actor) and guarded `run()` (`CONFIRM_BROADCAST=YES` + `PRIVATE_KEY` from env).
- `test/LifeDaoDrain.t.sol` — fork tests: live state + V2/nLF sibling checks, exact exploit, and
  two negative controls (over-drain reverts; second redemption after drain pays 0).
- `unsigned_tx.json` — 4-step EOA sequence templates (no signatures, no keys).
- `run.sh`, `submit.sh` — guarded wrappers (dry-run default; broadcast refused without env confirm).
- `foundry.toml`, `lib/forge-std/` — vendored test lib (not listed in verdict files).

## Commands

```bash
cd execution-campaign/reports/EX-167-life-dao-stale-rfv-redemption/broadcast
# 1. Dry-run fork simulation (no key, no broadcast)
RPC_URL="<archive Avalanche RPC>" ./run.sh --dry-run

# 2. Fork tests (pin 103874586; set RPC URL to an archive-capable endpoint)
RPC_URL="<archive Avalanche RPC>" PIN_BLOCK=103874586 forge test -vv

# 3. Guarded real broadcast (NO-GO; audit reproduction only)
export CONFIRM_BROADCAST=YES
export PRIVATE_KEY=...   # from env only; never write into files
export RPC_URL="<Avalanche RPC>"
./run.sh --broadcast
# or: CONFIRM_BROADCAST=YES ./submit.sh
unset PRIVATE_KEY
```

Without `CONFIRM_BROADCAST=YES`, `run()` reverts with
`Refusing: set CONFIRM_BROADCAST=YES and run with --broadcast` (evidence:
`../evidence/broadcast_guard_refusal.log`). `simulate()` never reads `PRIVATE_KEY`.
Do not paste key-bearing RPC URLs into commands or files; export `RPC_URL` from your shell.

## Expected output (fresh pin state; fork test at pin 103874586)

- `USDC.balanceOf(0x921E...) = 195145` (0.195145 USDC.e), `RFV() = 558`.
- `lf_out = 34972401` raw LF; `mim_in = 2871635267887521` wei MIM.
- Execution result: `mim_spent = 2871635267887521`, `usdc_received = 195145`,
  `redist_usdc_after = 0`, `lf_left_attacker = 0`.
- Measured call gas (within test): `sequence_call_gas = 270118`, of which `swap_call_gas = 88806`.
  For 4 separate EOA transactions add 4 × 21,000 intrinsic = 354,118 total gas; at the pinned
  20 gwei base fee this is 0.00708236 AVAX ≈ $0.04167 at $5.883878/AVAX.
  Evidence: `../evidence/fork_test_pin_103874586.log`, `../evidence/calculations.json`.

## Preflight checks and abort conditions

- Abort if `REDIST.RFV() != 558` (owner may `setRfv`), `USDC.balanceOf(REDIST) == 0` (already
  drained or owner sweep), `LF.decimals() != 9`, `USDC.decimals() != 6`, pair reserves do not
  match live values, or pair `token0/token1` are not MIM/LF.
- Abort if actor lacks `MIM >= mimIn` or AVAX gas; `run()` checks MIM balance before broadcast.
- Abort if `block.chainid != 43114`.
- Note owner `0xf64355CCb38874DBDAAe3d604D306A8bA2c8388a` can `transfer(owner, USDC.balanceOf,
  USDC)` or `setRfv(0)` at any time; the residual is only 0.195145 USDC.e.

## Private mempool / ordering route

Avalanche C-Chain has no Flashbots/MEV-Blocker style public private relay integrated here. The
exploit is 4 sequential EOA transactions (not atomic across transactions because the EOA calls
MIM transfer → pair swap → LF approve → redistribution swap). A copycat/validator could observe
the LF purchase and call `LifeRedistribution.swap` first to take the 0.195145 USDC.e residual.
Mitigation: submit directly through a private/own Avalanche RPC or bundle all steps in one helper
contract (`LifeDaoDrain`-style helper) to make it atomic; because the value is dust (~$0.15) the
ordering risk is not economically worth defending beyond direct submission. The PoC test uses a
single-context execution (270,118 call gas) and could be deployed as an atomic helper, but helper
deployment adds ~0.6–0.8M gas (~$0.08–$0.10), cutting net roughly in half.

## Rollback / exit plan

- After step 1 (MIM transfer to pair) but before step 2, MIM sits in the pair as excess input
  balance; anyone could potentially `sync()`/`skim()` it, so do not split steps across blocks.
  Use the script (broadcast in one forge run) or an atomic helper for safety.
- After step 2, LF is in the actor EOA; it can be redeemed via steps 3-4 later (state permitting)
  or sold back to the MIM/LF pair.
- After step 4, USDC.e is in the actor EOA; swap to AVAX/USDC on TraderJoe if desired; cross-chain
  repatriation is uneconomic (see REPORT §2).
- This package never signs or broadcasts by itself; all execution requires the user's own key and
  explicit env confirmation.
