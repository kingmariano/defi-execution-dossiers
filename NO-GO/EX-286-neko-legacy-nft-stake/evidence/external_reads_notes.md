EX-286 external / negative-control evidence notes (2026-12-30)

Fresh NEAR block pin: 231,295,805 hash Go6xuft9iGjNtYXztbTHg5RQiJRaTqaMySG7C6M7LJcQ
ts 1798594318500091833 gas_price 100,000,000 yocto/gas. Later dry-run block 231,310,486
confirmed identical custody/code hashes.

Files:
- live_state_fresh.json: raw view_account/view calls (code hashes, supplies, balances,
  token owners 1203/1204/220, record owners).
- codehash_verification.json: local WASM SHA-256 base58 equals live code_hash for
  stake.nekotoken.near, ft.nekotoken.near, nft.goodfortunefelines.near.
- poc_rerun_result_2026-12-30.json + poc_rerun.log: local near-sandbox rerun of the
  exact-WASM pinned-state PoC on 2026-12-30; 20/20 assertions true; GFF 1203/1204/220
  moved to alice.near; no mainnet tx.
- gff_live_approvals_decoded.json: decoded fresh GFF state prefix 0x02 (1608 tokens) shows
  49 tokens with marketplace approvals (29 tradeport, 20 paras, 6 mintbase, 2 nekomarket,
  2 apollo42, 2 asac, 2 astromarket, 2 megapont); zero of the 1039 tokens in stake/ft
  custody have any approval.
- tradeport_apollo_gff_listings_live.json: 19 active Tradeport asks (min 5 NEAR) and 10
  active Apollo42 asks (min 10.8 NEAR); get_market_data bids=None; Apollo42 offers prefix6
  had 84 keys total and zero for nft.goodfortunefelines.near.
- fewandfar_gff_listings_live.json: 17 active/stale FewAndFar sales for GFF, asks 20-54
  NEAR, created 2022-2023; every sale has bids={}.
- gff_recent_100_transfers.json / gff_recent_non_staking_transfers.json: latest 100 GFF
  transfer events via NearBlocks (block 218,368,592 to 230,771,022, 2026-10-03 to
  2026-12-27). 6 non-staking transfers verified via /v3/txns: direct nft_transfer,
  nft_transfer_call to intents.near (bridge), and an intents nft_withdraw; zero marketplace
  buy/sale transactions.
- gff_holders_live.json: NearBlocks holders page 1 (116 holders total; stake 844, old-ft 195
  first two entries; page 2 rate-limited 429 at fetch time; exact custody counts obtained
  directly from chain in live_state_fresh.json).
- prices_live.json: DefiLlama NEAR $2.244885384, NEKO $4.898439375913273e-6.
- calculations.json: all-in gas/min capital/nominal/exit math.

Negative controls / what was checked:
- `node near_exploit.js --selftest`: local random-key Borsh/ed25519 sign/verify PASS.
- `CONFIRM_BROADCAST= ./submit.sh`: refused exit 2 (broadcast_gate_without_confirm.log).
- Confirmed dossier claims: 844 + 195 GFF, 7,010,367.034546621 + 8,979,120 NEKO,
  code hashes, token 1203 owner record, token 220 owner record, all unchanged vs pin.
- Dossier missing: NFT marketplace exit liquidity was not verified; live evidence shows
  asks only, no bids/offers for GFF and zero recent sales, so realizable value is $0, not
  the dossier's 1 N/0.1 N/31.2 N sale scenarios.
- Dossier claim "1,039 GFFs at risk" is accurate custody count but not realizable USD.
