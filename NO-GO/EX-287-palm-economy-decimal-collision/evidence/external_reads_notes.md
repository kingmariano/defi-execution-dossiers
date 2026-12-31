EX-287 external / evidence notes (2026-12-30)

Fresh Cardano tip pin: block 14394512, hash
ae7184954aa54b06e35200f03d2068e6abc1244d0be30b783036016839b641cc at slot 207033256,
time 1798599547 (epoch 676, Conway). Recheck dry-run block 14394729 at time 1798603803.

Files:
- live_state_fresh.json: Koios POST /tip, /address_info for staking, guard, reward,
  emissions, multisig; /address_utxos extended for staking/reward/emissions/multisig;
  /tx_info for 90177baf... and e1fdaa...; /script_info for b9a405, 219ad85, d257f3eb,
  5145396c, 88633994; /asset_info PALM; palm_holders first 1000.
- palm_holders_live.json / palm_all_holders_script_addrs_live.json: all 3110 PALM holder
  addresses; Minswap V2 pool address addr1z84q... holds 160,311,301.640656 PALM.
- palm_asset_utxos_live.json: Koios asset_utxos response (note: asset_list field was null
  in this endpoint response; not used for reserve math; pool PALM balance taken from
  asset_addresses and Dexscreener quote).
- minswap_palm_pool_utxo_live.json: a UTxO lookup attempt at the pool address matched a
  different dust UTxO at the same shared script address (asset_list []); noted as not the
  PALM pool UTxO, not used. Pool reserve math uses asset_addresses (160,311,301.640656 PALM)
  and Dexscreener live pair quote (21,770 ADA, priceUsd 0.00001676).
- dexscreener_palm_pair_live.json: raw Dexscreener pair f5808c2c...16b6 (PALM/ADA Minswap v2,
  priceNative 0.0001368, priceUsd 0.00001676, liquidity usd 5352.14, quote 21770 ADA,
  base 160,151,059 PALM, h24 volume ~3105.94 USD, pair created 2025-04-14).
- prices_live.json: DefiLlama ADA/coin price 0.121776249.
- historical_tx_cbor.json: Koios /tx_cbor raw CBOR for exploit tx 90177baf... (block
  14384875, fee 1,500,000 lovelace) and admin freeze tx e1fdaa... (block 14386104, fee
  2,005,148 lovelace).
- calculations.json: exit math, min capital, liquidation sizes, dossier reconciliation.
- dry_run_preflight.json: live script output at block 14394729: field8 = 28 zero bytes,
  status FROZEN, exploit_enabled false, staking UTxO e1fdaa...:0 147,023,327.969614 PALM,
  guard 282 UTxOs + 5,013,897.874395 PALM, reward 296,499,619 PALM, emissions
  17,246,358,173 PALM, multisig 6 UTxOs 149.863010 ADA.
- broadcast_gate_without_confirm.log: submit.sh refused exit 2.
- broadcast_refused_frozen.log: CONFIRM_BROADCAST=YES_EX287 with no tx/key refused exit 2
  because field8 zero freeze active.
- write_intent.log + broadcast/unsigned_tx_intent.json: unsigned intent output.

Dossier evidence logs read in full (all 8): 01 real exploit accepted, 02 1e6x collision
accepted, 03 10x collision accepted, 04 original accepted, 05 non-collision rejected,
06 guard field8 zero rejected, 07 admin C6 baseline accepted, 08 bogus required signers
rejected. Script bytes in live script_info exactly match dossier .cbor for b9a405 (29048 hex
chars), 219ad85 (7712), d257f3eb (11566), 88633994 (5526); 5145396c emissions cbor not in
dossier discovery folder (script_info fresh installed).

Dossier reconciliation:
- Reward vault was 222,045,657 PALM at dossier pin; live = 296,499,619 PALM (+74,453,962).
- Emissions vault was 17,320,812,135 PALM; live = 17,246,358,173 PALM (-74,453,962).
  Difference is a normal reward-release transfer; staking freeze unchanged.
- Dossier economics used DefiLlama TVL implied $6.993e-6/PALM and historical exploit
  withdrawal 2,547,464,439.519408 PALM => $17,815 nominal. Live DEX price is
  $0.00001676/PALM; Minswap pool only ~21,770 ADA (~$2,651 quote side at ADA $0.121776; Dexscreener liquidity USD 5,352 both sides). Dumping the current 147.02M PALM pool returns only
  ~10,398 ADA gross (~$1,266.24), net ~$1,264.05 after 1.5 ADA fee and $2 bridge/off-ramp.
  The $17,815 figure is not realizable at live depth.
- Dossier pin 14386449 vs fresh tip 14394512 (8,063 blocks later); staking UTxO still
  e1fdaa...:0 from admin freeze block 14386104, unchanged.

Negative controls / verification:
- `python3 palm_guard.py --dry-run` confirms live field8 zero freeze and staking UTxO.
- Broadcast wrapper refuses without CONFIRM_BROADCAST and refuses frozen even with confirm.
- Cannot spend/create a guard UTxO at Script(0x00..00): zero hash has no script preimage;
  existing 282 guard UTxOs carry credential 219ad85... which mismatches field8 (rejected by
  dossier simulation 06); guard token policy is 219ad85... itself; admin C6 needs 2-of-5
  multisig signatures (bogus required_signers rejected in simulation 08).
- No broadcast/sign/submit/transfer performed on mainnet by this package.
