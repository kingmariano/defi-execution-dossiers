# EX-322 — all arithmetic (fresh pin Robinhood Chain 149470150, ts 2026-12-30T01:46:08Z)

Inputs (`rpc_state.json`, `marketplace_events.json`, `bridge_quotes.json`):
- Reference ETH/USD (Chainlink Base at block 77023950) = **$1,543.68**
- Protocol contracts at pin: NFT 15,389 B, Marketplace 4,790 B, MergeController 5,873 B, RentalManager 5,641 B;
  **all four ETH balances = 0**. Treasury EOA has 81,705,724,109,590 wei; Deployer EOA 334,940,225,442,008 wei (not protocol funds).
- Fresh state: `currentPhase=4`, `nextTokenId=1631`, `adminPhaseCellsMinted=1000`, all 10,000 grid cells occupied;
  `rentalOf` for all listed tokens = `(0,0)`.
- Event scan blocks 48,028,163..149,470,150:
  - `Rented`: **0 events ever**
  - `ListedForRent`: 14 events; `RentalListingCancelled`: 1 (token 44 at block 64298893) → **10 distinct active rental listings**
    (tokenIds 47, 57, 88, 246, 303, 337, 507, 607, 1501, 1548; all `ownerOf` set, `rentalOf` zero).
  - Marketplace: 50 `Listed`, 3 `ListingCancelled`, 3 `Sold` → **37 distinct active listings**;
    cheapest buyable = 0.001 ETH (tokens 530, 784; owner == seller). Token 1142 listed at 0.001 ETH is stale (seller != current owner).
- Gas at pin: baseFee `20,006,000 wei`; latest `eth_gasPrice 20,004,000 wei`. Using 20,006,000 wei.

Nominal victim case (NOT live):
- Rent example from dossier: pricePerDay = 0.01 ETH, 1 day, renter pays **0.01 ETH** = $15.4368.
- Protocol fee 250 bps = 0.00025 ETH = $0.38592 to treasury.
- Owner proceeds 97.5% = **0.00975 ETH = $15.0509**.
- Attacker gas (list ~80k + burn ~100k + fresh-address mint ~120k = ~300k gas): 300,000 × 20,006,000 wei
  = `6,001,800,000,000 wei` = 0.000006002 ETH = **$0.00927**.
- Nominal net **if a third-party victim voluntarily pays** = 0.009743998 ETH ≈ **$15.0416**.
- Subtract bridge round-trip (Across 1→4663 fee 5,294,872,664,491 wei = $0.00817; 4663→1 fee
  21,570,147,742,325 wei = $0.03330) + L1 funding tx gas (~$0.02) ≈ $0.061 → ~$14.98 still victim-gated.

Realizable now:
- No renter has ever paid (`Rented` count 0). There is no protocol pool (0 ETH).
- Attacker cannot force `rent()`: it is payable and requires `msg.value >= pricePerDay*numDays` from a third party.
- Self-rental control (`test_self_rental_is_net_loss`, fork PASS): attacker pays 0.01 ETH, receives 0.00975 ETH,
  net **−0.00025 ETH = −$0.38592** protocol fee, plus gas. Repeated self-rental loses 2.5% per loop.
- Therefore **expected profit now = $0**, **max extractable protocol value = $0**, **realizable value = $0**.
- Min capital if attempting to acquire a token: cheapest buyable listing 0.001 ETH ($1.5437) + gas ~$0.01 ≈ **$1.55**
  (or gas only if a token is already owned). Still << $500; capital is not the blocker.
- Time/loop cumulative curve: each cycle requires a new paying victim and re-mint to a fresh address
  (`publicClaimed` is one-shot); with no victim probability, profit stays $0 for all time; never reaches $5.
  Not loopable (`loops=0`); `maturity_days=0`.

Sibling / duplicate:
- Single deployer `0x99eAA018…` created exactly 4 contracts (NFT, Marketplace, MergeController, RentalManager); no factory/other-chain deployment known from recon. Merge/split path has `_requireNotRented` guard; direct `burnForMerge` does not. No sibling extraction value.
