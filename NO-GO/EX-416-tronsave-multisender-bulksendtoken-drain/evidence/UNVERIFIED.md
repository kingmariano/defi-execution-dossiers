# EX-416 — UNVERIFIED items and exact blockers

1. **Live CEX TRX/USDT withdrawal fee & minimum** (Binance/OKX/Bitget/Kraken): exchange fee APIs returned
   HTTP 401 without authenticated credentials; withdrawal help pages are dynamic. Label `UNVERIFIED`. Blocked by
   auth requirement, not network failure. Non-decisive: gross $2.997 < $5 regardless.
2. **Live small-amount (3 USDT or ~$5 TRX) bridge quote**: routecompare/step/tronorb quote $100/$1,000 sizes only
   (live captured 2026-12-30); provider APIs require credentials or reject tiny amounts. Source-network Tron gas is
   measured from live `triggerconstantcontract` simulations (64,285 / 130,285 energy), and BTTC discontinuation is
   verified from the live JS bundle. Label small-amount quote `UNVERIFIED`. Non-decisive: fixed cost ≥ ~$1–1.9.
3. **Dossier's “observed external market energy ~15–18 SUN/energy”**: no provider URL/API/transaction evidence in
   the dossier or its evidence files; not reproduced. Live TronSave API quote for 177,885 energy / 900 s is
   **65 SUN/energy = 11.562525 TRX ≈ $3.3036** (negative vs $2.997 gross). JustLend reference in a 2026-12-11
   write-up was ~55 SUN/day with a >20 TRX deposit. The 15–18 SUN claim is `UNVERIFIED` and likely stale/wrong.
   Non-decisive: even at 18 SUN the net after exploit energy is only $2.082 and after exit transfer <$1.76; still
   <$5.
4. **Energy after state change**: `energy_used=177,885` includes dynamic energy penalty `118,391` (base 59,494)
   at pin. Dynamic factor is recomputed periodically (~6 h); the broadcast script recomputes `energy_used` live and
   caps `fee_limit` at 30 TRX (default) covering the protocol max factor. If dynamic factor rises, cost worsens.
5. **Attacker account `T9yD14Nj9j7xAB4dbGeiX9h8upPPuQyPkv`**: `getaccount` returns `{}` (unactivated). Dry-run uses
   it only as an unprivileged simulation owner. A real sender needs an existing active Tron account with TRX or
   rented/staked energy; the broadcast preflight enforces this. Not a bug blocker, but adds ~0.1 TRX activation if
   a fresh address is used.
6. **Sibling coverage**: Tronscan contract search `search=MultiSender` returned 179 contracts named
   MultiSender/Multisender/etc.; `eth_getCode` for all 179 found exactly one runtime-hash match (the target
   `TVy3...`). Tronscan does not expose bytecode-hash search, so identical-bytecode clones under unrelated names
   are not exhaustively ruled out — residual `UNVERIFIED` gap. All 12 deployer-created contracts have 0 USDT/TRX
   except target (3 USDT + 448 sun; 13 unvalued TRC10 spam assets; Tronscan `totalAssetInUsd` $2.99698).
7. **TRC10 / native 448 sun value**: 13 TRC10 assets held by target are spam tokens (Pay.bi, HX28com, BestAdsCoin
   etc.) with no price/exit in Tronscan token overview; realizable value $0. We did not exhaustively search obscure
   TRC10 OTC venues — negligible even if any bid existed. `bulksendEther([0,448])` simulation reverts (Panic 0x11),
   so native 448 sun is not proven drainable; value $0.00013 anyway.
8. **Dossier timestamp inconsistency**: dossier prose says pin block 89303487 at `1798585536000` ms
   (2026-12-29T23:05:36Z) while its saved `poc_simulation.json` records `block_timestamp=1798585590000`
   (2026-12-29T23:06:30Z). Inconsequential; our fresh pin 89310946 has timestamp `1798607973000` ms
   (2026-12-30T05:19:33Z), blockID saved raw.
