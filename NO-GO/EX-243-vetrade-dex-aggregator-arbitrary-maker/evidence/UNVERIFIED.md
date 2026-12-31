# EX-243 UNVERIFIED items and exact blockers

1. **0xeb7a7d6f6c5ecfe01e404de005c92175e3afc2e1 (VTHO holder, 227,320.65 VTHO ≈ $83.0
   at fresh pin) is out of scope / only partially checked (UNVERIFIED).** It is a
   deployer-created contract (code 11,261 B, code_hash 0xd640…) with owner =
   deployer `0xe7c01247…`, views freeBalance/totalDeposits/totalCredits/TOKEN=VTHO,
   selectors suggest betting/bankroll (`bets`, `getRound`, `MAX_PAYOUT`, `oracleSigner`,
   `sponsor`). `withdraw(1)` from attacker reverts (0xbcc7b31a). No permissionless sweep
   found, but a full audit of this separate contract was not performed; it is not the
   VeAggregate2 exploit path in EX-243.
2. **VeChain cross-chain quote for ETH↔VET/VTHO (UNVERIFIED exact quote).** LI.FI
   chain list (64 EVM chains) and Relay chain list (59 chains) at snapshot do not
   include VeChain 100009. Realistic routes are CEX (Binance/Coinbase VET/VTHO
   deposit/withdraw, KYC, fixed fees) or Wanchain-style bridge (support/quote not
   verified live). Either fixed cost dwarfs gross $0.000121.
3. **Cause of D747 native balance change 0.04 → 0.03 VET** between dossier block
   26788592 and pin 26806432 is UNVERIFIED. No VET→BVET actionType=2 event observed in
   D747 logs 26788592..26806432; could be another native transfer/refund path.
4. **Legacy 0x036F VET balance change 2406.47 → 611.76 VET** (2 owner-origin events
   txOrigin 0xe7c0… in range); cause UNVERIFIED. Selector 0x07c1f9ed on 0x036F is a
   no-op (0 events/transfers). Even if all 25 proxies' 624.05 VET were drainable, that
   is $2.53 gross < $5.
5. **Implementation 0x1dd94c… is unverified source** (24,550 B); decompile from dossier
   `work/vetrade-dex-aggregator/evidence/heimdall_1dd94C_decompiled.sol` and fresh
   read-only simulations (4 events, 1 transfer) prove behavior; no source equivalence.
6. **VeChain gas fee model:** we computed gas cost as gasUsed × block baseFeePerGas
   = 113,190 × 0x9184e72a000 (10,000,000,000,000 wei) = 1.1319 VTHO. If the user sets
   gasPriceCoef>0 fee only rises; base fee lower bound is used.
