# EX-287 — Palm Economy decimal-concatenation Merkle collision (Cardano) — broadcast package

**Status: NO-GO (`no_go`) — admin freeze active.** The immutable PlutusV3 staking validator
`b9a405b0268cca62832c0ab8cd04bbe0c64cff0213d9390608c9187d` at
`addr1wxu6gpdsy6xv5c5r9s9t3ngyh0svvn8lqgfajwgxpry3slg86ahe3` is vulnerable (real exploit tx
`90177bafbace1b7a430c7e6487ca9ddfec528ad74a724f41901a3821c7d4db4a`, block 14384875, drained
2,547,464,439.519408 PALM), but at live tip (block 14394512 / 14394729) datum field8
(guard credential) is `Script(00000000000000000000000000000000000000000000000000000000)`
from admin 2-of-5 multisig tx
`e1fdaa0cce5d9559e1aa5af7a098fdaff0abf57fb85c9e5a86d25bc905a714a5` (block 14386104).
Normal user staking/unstaking/claim/exploit actions fail the guard check. The freeze is
not a code fix: a 2-of-5 admin action that restores field8 to the real guard script
`219ad85cb7cb300f3d315e5b8469de05ae79e8135c318d1d0d0de690` (or redeployment) re-enables
the exploit, but that action is privileged and cannot be manufactured permissionlessly.

## Files

- `palm_guard.py` — read-only Koios preflight + Plutus inline-datum CBOR parser + guarded
  intent/broadcast wrapper. Default `--dry-run`; `--write-intent` emits
  `unsigned_tx_intent.json`; `--broadcast` requires `CONFIRM_BROADCAST=YES_EX287`, an
  unfrozen guard credential, `CARDANO_TX_BODY_FILE` and a signing key from env
  (`CARDANO_SIGNING_KEY` or `CARDANO_SIGNING_KEY_FILE`), and `cardano-cli` installed.
- `run.sh` — default dry-run preflight (writes `unsigned_tx_intent.json`).
- `submit.sh` — guarded broadcast wrapper (refuses while frozen and without confirmation).
- `unsigned_tx_intent.json` — unsigned transaction intent emitted from live preflight
  (`exploit_enabled=false` because frozen).

## Exact commands

```bash
cd execution-campaign/reports/EX-287-palm-economy-decimal-collision/broadcast
./run.sh                                        # read-only preflight, no key, no broadcast
python3 palm_guard.py --dry-run                 # prints tip, staking UTxO, datum field8, vaults
python3 palm_guard.py --write-intent            # writes unsigned_tx_intent.json
# guarded broadcast only after admin unfreezes and after building an exploit tx body:
CONFIRM_BROADCAST=YES_EX287 \
CARDANO_TX_BODY_FILE=/path/to/exploit_body.cbor \
CARDANO_SIGNING_KEY_FILE=/path/to/payment.skey \
./submit.sh
```

Env var names only: `KOIOS_API_URL`, `CONFIRM_BROADCAST`, `CARDANO_TX_BODY_FILE`,
`CARDANO_SIGNING_KEY` or `CARDANO_SIGNING_KEY_FILE`.

## Preflight / abort conditions (enforced by `palm_guard.py`)

- Fetches Koios `/tip` and `/address_info` for the staking address.
- Parses inline datum CBOR; extracts field0 (total staked), field5 (Merkle root), field8
  (guard credential). Live field8 = 28 zero bytes -> `status=FROZEN`, `exploit_enabled=false`.
- **Broadcast is refused (exit 2)** unless `CONFIRM_BROADCAST=YES_EX287`, field8 equals the
  real guard script hash `219ad85c…d0de690` (unfrozen), `CARDANO_TX_BODY_FILE` exists,
  key env is set, and `cardano-cli` is available. Key is never printed and any temp key file
  is 0600 and deleted.
- Live vault snapshot printed: staking UTxO `e1fdaa…:0` 5 ADA + singleton + 147,023,327.969614
  PALM; guard 282 UTxOs + 282 guard tokens + 5,013,897.874395 PALM; reward 296,499,619 PALM;
  emissions 17,246,358.173 PALM; multisig 6 UTxOs 149.863010 ADA.

## Exploit path (for the unfrozen case)

Historical exploit transaction `90177baf…` was accepted on-chain at block 14384875 (fee
1.5 ADA). The staking validator hashes a user state leaf by concatenating decimal digits of
`(stake_amount, reward_debt)` without a delimiter. Real user state
`(254746443, 95194083)` concatenates to `"25474644395194083"`; forged state
`(2547464439519408, 3)` concatenates to the same string, so the same Merkle proof verifies
and the validator pays the forged amount from the pooled staking UTxO. The dossier's Aiken
UPLC simulation logs under
`research/campaigns/remaining-defi-categories/waves/wave_39/work/palm-economy/evidence/`
show the real tx accepted, collision splits 1e6x and 10x accepted, original accepted,
non-collision rejected, admin freeze mutation `06_guard_field8_zero_REJECT.log` rejected,
and admin C6 baseline accepted / bogus required-signers rejected. Script bytes were
re-verified live (`script_info` matches dossier CBOR for b9a405, 219ad85, d257f3eb,
88633994).

To build a new exploit tx body after an admin unfreeze an operator must: (1) parse the
current staking datum and Merkle map state; (2) obtain/own a guard UTxO with an attacker
stake leaf at the real guard script; (3) compute a decimal-split collision of their leaf
with a larger forged amount; (4) build the Cardano Plutus tx with the prebuilt validator
witness, spend guard+staking inputs, output attacker PALM and recreated staking UTxO; (5)
simulate with Aiken/`cardano-cli` and submit. This package's Python wrapper validates the
gate and signs/submits a supplied body via `cardano-cli`; transaction construction itself is
not runnable while frozen and is documented in REPORT §9.

## Private mempool / ordering

Cardano has **no EVM-style private mempool or Flashbots relay**. Transactions are
gossiped to stake pools/peers through the Cardano P2P/ledger mempool and become public
before inclusion. The exploit tx spends the attacker's own guard UTxO and own Merkle leaf
state, so a copycat cannot directly replay/steal the tx outputs without the attacker's
signature/inputs; however the public tx reveals the method and admin/owners could freeze
again or front-run an unfreeze window. Mitigation: submit via own relay/block-producer
connection, minimal time between unfreeze detection and submission, single atomic tx with
fee/collateral precomputed, no split transactions.

## Exit / repatriation

If unfrozen and exploited, the attacker receives PALM; live exit is the Minswap V2
PALM/ADA pool (`addr1z84q0denmyep98ph3tmzwsmw0j7zau9ljmsqx6a4rvaau66j2c79gy9l76sdg0xwhd7r0c0kna0tycz4y5s6mlenh8pq777e2a`)
with ~160.31M PALM and ~21,770 ADA (~$5.35k liquidity; Dexscreener pair
`f5808c2c…16b6`). Dumping 147.02M PALM returns ~10,398 ADA gross (~$1,266 at ADA $0.121776; net ~$1,264 after 1.5 ADA fee + ~$2 off-ramp)
before fees/bridge. Repatriation: swap PALM→ADA on Minswap v2, then CEX ADA→ETH
(Kraken/Coinbase/Binance; KYC; fee/time UNVERIFIED) or a Cardano→Ethereum bridge
(quote/contract UNVERIFIED). ETH→Cardano gas funding: CEX ETH→ADA withdrawal to a
Cardano wallet. Current expected net is $0 because the gate is frozen.
