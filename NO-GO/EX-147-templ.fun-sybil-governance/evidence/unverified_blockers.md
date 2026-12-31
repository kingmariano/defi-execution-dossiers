# EX-147 UNVERIFIED / caveats

No decisive UNVERIFIED blocker exists; all NO-GO blockers are verified.

Verified:
- Live state at pin 74786291 unchanged: memberCount=3, entryFee=101 BITCOIN, Treasury=402.6 BITCOIN, proposal 2 Succeeded (state=2), BITCOIN balance pair etc.
- Fork proof: 4 memberships + self-referral + MemberPool claims drain Treasury to 0 and pay owner 729.737175 BITCOIN; exact maturity is createdAt+259200s (3 days); proposal 2 executes and pays 0xCe700 377.35 BITCOIN.
- Live-node exact swap quotes via Aerodrome Slipstream fork at pin: buy 432.7875 BTC costs 0.002202169357 WETH; sell 729.737175 BTC yields 0.003660333001 WETH; net after gas $2.22 << $5.
- Dossier's "Uniswap pair has 1,008,622 BITCOIN" is misleading: live pair has only 12.33972 USDC; QuoterV2 sell of 280-433 BTC returns only 1.019153 USDC and buying 432.7875 BTC costs 4.104546 USDC.

Caveats not blocking NO-GO:
1. Base gas units for the full multi-tx path are estimated (3.5M for 4-join, 1.2M for 1-join); actual could vary ±30%, changing net by <$0.02 and never reaching $5.
2. Existing 3 members may buy extra memberships to dilute/reverse a 4-vote majority; this would only worsen attacker economics and is not counted.
3. Relay quotes and ETH/BTC/METIS USD prices are live snapshots; verdict is NO-GO by a large margin (2.2 vs 5), price would need >2.2x or treasury ~2.3x to flip.
4. Live proposal 2 could be executed by anyone at any time; race losses are modeled both ways in calculations.json.
5. No signed/broadcast transaction was created or sent by this work.
