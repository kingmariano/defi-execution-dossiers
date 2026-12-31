# EX-146 UNVERIFIED / caveats

No decisive UNVERIFIED blocker exists. Verified live at pin 23593683:
- FASP codehash unchanged, B0=4.83124 METIS, auto list excludes 0xDead, denominator=160, fees 2%/3%.
- Live Metis node eth_estimateGas (446,623) and eth_call on the exact AofAtom creation bytecode succeeded; lower values revert with custom error 0x1aaea462; this proves the constructor works against the real MVM_Coinbase native balance ledger.

Caveats not blocking GO:
1. Foundry fork does not emulate Metis MVM_Coinbase storage-as-native-balance mapping (fork separates eth_getBalance from 0xDead storage). Fork test proves the FASP accounting bug and negative control; live-node eth_estimateGas/eth_call proves deployment under real ledger semantics.
2. Relay/Binance quotes and gas prices are live snapshots and can move slightly before execution; net buffer above $5 is ~$2.97 (net $7.97 vs $5 threshold).
3. Exact real-world CEX withdrawal processing time (minConfirm 90 Metis blocks, Binance estimated 5 min) is venue policy, not on-chain; network status was enabled/busy=false at collection.
4. FASP owner could update autoRealizeProfitsTokenList or fees before inclusion; run.sh preflight aborts on list/fee/B0 change and AofAtom reverts if 0xDead is listed or msg.value is short.
5. No signed/broadcast transaction was created or sent by this work.
