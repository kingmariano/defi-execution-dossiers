# EX-322 UNVERIFIED items (none changes NO-GO)

- Whether a future third party would rent an attacker-listed token is unknowable; at pin there have been 0
  `Rented` events ever, so current extractable value is $0.
- Full deployer txlist (105 txs) was not re-crawled; dossier recon lineage (single deployer, exactly 4
  contracts, no factory) was confirmed by fresh code/roles/bytecode hashes of all 4 contracts. No evidence
  of another deployment; not decisive.
- No private relay exists/documented for Robinhood Chain; sequencer ordering assumption based on chain docs
  and public RPC behavior; irrelevant because there is no protocol profit to front-run.
- Reference ETH/USD uses Chainlink on Base (no native Robinhood oracle checked); only affects nominal USD
  valuation, not the victim-gated $0 conclusion.
- Full historical `rentalOf` state for every token was not iterated (10k tokenIds); instead all `Rented`
  events (topic scan 48,028,163..149,470,150) = 0 and all 10 active rental listings' `rentalOf` = (0,0),
  which proves no active paid rental exists.
