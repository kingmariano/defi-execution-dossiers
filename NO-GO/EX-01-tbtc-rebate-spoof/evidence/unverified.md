# EX-01 UNVERIFIED blockers / caveats

1. **CEX BTC→ETH exit fee tier — UNVERIFIED.** Trading/withdrawal fees depend on
   account, volume tier, jurisdiction and KYC. The report computes exit
   sensitivity at 0.1%, 0.2%, 0.3% + $1 fixed. Exact on-chain exit is verified
   (tBTC bridge deposit fee 0.2% + Curve/Uni swaps) and is negative at all sizes.
2. **Thorchain / Chainflip BTC→ETH quotes — UNVERIFIED.** Thorchain quote
   endpoints returned empty responses and Chainflip's public quote endpoint
   required an API key/returned 400 on 2026-12-22; no live quote obtained.
3. **Off-chain tBTC wallet processing time — UNVERIFIED.** Historical time
   between redemption request and Bitcoin payout/SPV proof depends on wallet
   operators/maintainers; protocol timeout is 2,246,400 s (26 days). No
   permissionless trigger exists; if not fulfilled by timeout, Bank balance is
   refunded to `redeemer` (victim under spoof), i.e. attacker loses principal.
   This principal-at-risk tail is a decisive NO-GO risk.
4. **Watchtower veto behavior — partially verified.** `isBanned` read false for
   victim/top stakers and fork `isSafeRedemption` returned true for a fresh
   script; whether guardians would object to a large suspicious spoof is
   off-chain/manual and UNVERIFIED. Veto/refund goes to the victim redeemer.
5. **Default broadcast package pinned UTXO.** The package constants are pinned to
   active wallet main UTXO at block 26682323 (unchanged at the latest live check
   during this session). If the wallet rotates its UTXO before the user runs,
   the script aborts `STALE main UTXO`; refresh constants from
   `https://api.threshold.network/tbtc/redemption-wallet` (reverse the display
   tx hash for internal byte order) and re-run preflight.
6. **DEX quotes at exact block.** Optimizer uses pinned block 26682323 on-chain
   QuoterV2/Curve `get_dy`; live execution may differ with price movement,
   pool state and gas. Position sizes > few BTC already show negative gross via
   slippage; re-quote before any execution.
7. **Dossier T-stake display conversion.** Dossier writes 265,195.312 T for raw
   265,195,312,161,341,105,296,544,604 wei; correct value is 265,195,312.1613411
   T (18 decimals). This does not change the bug or the satoshi-denominated
   rebate caps.
8. **Maximum extraction ceiling is theoretical.** 2.4319228 BTC cap requires
   1,215.96 BTC redemption volume; DEX depth/slippage and exit costs make it
   unreachable; no claim of $109k extraction is made.
