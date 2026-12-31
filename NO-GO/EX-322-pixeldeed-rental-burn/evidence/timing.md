# EX-322 timing / gate / loop analysis

- Gate: a **third-party renter must call `RentalManager.rent{value: price}(tokenId, days)`** on a token
  the attacker owns and has listed. This is a victim action, not an oracle/epoch/keeper that can be
  manufactured permissionlessly.
- At fresh pin 149470150: 0 `Rented` events since deployment (blocks 48,028,163–149,470,150); 10 distinct
  active rental listings; all `rentalOf` zero. No victim has ever rented.
- Next occurrence: unknown/unscheduled; depends on external user demand. Cannot be forced; self-rental is
  a guaranteed loss of the 2.5% protocol fee (0.00025 ETH on 0.01 ETH = $0.3859) plus gas.
- Locks: none on attacker funds if they already own a token; if acquiring via cheapest buyable listing
  (0.001 ETH = $1.5437), capital is sunk into an NFT with no rental demand.
- Loopability: no loop in the profit sense. After burn, old tokenId is burned and its cells can be
  re-minted only by a fresh address (`publicClaimed` one-shot per address) as a new tokenId; each cycle
  still needs a new victim rent. Cumulative curve = $0 at all times without victims; never reaches $5.
  `loops=0`, `maturity_days=0`, no dated maturity calendar because no stream exists.
- Dated calendar (hypothetical only): T0 buy/own token + list → wait for unknown victim tx → same block
  or later burn → fresh address mintPublic to recover land → bridge ETH via Across (6 s). No deterministic
  gate date to schedule.
