# EX-323 UNVERIFIED items (none decisive)

- Ethereum L1 deposit-tx gas units for Across not simulated (estimated conservatively 150,000 gas at live 83,697,424 wei = $0.0194; even 300,000 gas = $0.039, leaving net >$7.70 vs $5 floor). Not decisive.
- Across quotes are live `suggested-fees` responses (not executed fills; read-only rules forbid broadcasting). Quote timestamp 1798599179; fees may drift by cents. Fallbacks documented; even 10× fee keeps net >$7.50.
- Exact priority-fee inclusion on Base varies; used 1,000,000 wei priority + 5,000,000 wei baseFee (latest gasPrice 6,000,000). Even 100× gas cost < $0.40.
- Exhaustive search for unseen PizzaTreasury clones beyond the four recon lineage addresses not performed; the known four were all verified live and only one is drainable. No factory exists in the verified lineage.
- Owner of legacy treasury (EOA `0x1F53…8180`) can call `emergencyRescueToken` to move WETH at any time; this is a race/admin risk, not a blocker (inactive since deployment, still present at pin and at latest dry-run).
- Dossier USD value "~$15 / ~$15.17" implies ~$3,000/ETH; live Chainlink ETH/USD is $1,543.68, so live gross is $7.806 and net is $7.757. Reconciliation in REPORT §1.
