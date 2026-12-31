# EX-175 MAYZ Trustless OTC — reference-input ADMIN authorization bypass (Cardano mainnet)

**Dry-run by default. No signing/broadcast happens unless you pass `--broadcast` with `CONFIRM_BROADCAST=YES` and `MNEMONIC` in env.**

## What it does
Builds (dry-run) or signs/submits (broadcast) one Cardano transaction that spends the protocol UTxO `34ffcbde9b1ca3a0f7cc061cfc5272438493fe78c343b0fba22e3f3e00758266#0` at `addr1wye288h4r29j40ktpu4r7zlf25e84vj58w63r5jnxp3xphgs645fj` with redeemer `UpdateProtocolMinADA { new_min_ada: 2_000_000 }`.

Authorization passes because `is_admin_auth` accepts any token under `pd_token_admin_policy_id = 4a9d9a002e5245fd5e67525d912c991bc51e34b68d6a72fb03e80756` appearing in a **reference input**. The script attaches unspent admin-wallet UTxO `85705193d62c8566cca662584e80ab3046aebdd7ea55375d736bd754be2d2a3c#0` (contains 1 `ADMIN` token) as a reference input without spending it and with no admin signature.

Effect:
- protocol output keeps the ProtocolID NFT + `2,000,000` lovelace (2 ADA) and updated inline datum `pd_min_ada = 2,000,000`;
- attacker change receives **97.408743 ADA** (100 ADA input − 2 ADA − 0.591257 ADA fee);
- admin-token UTxO is untouched; anyone can use any of the 3 unspent ADMIN UTxOs as reference.

Expected package economics at pin 14372353 (ADA ≈ $0.129): gross 98 ADA, fee 0.591257 ADA, net on-chain **97.408743 ADA ≈ $12.56**; after CEX funding/repatriation (~$0.78 upfront, ~$0.54 roundtrip costs) expected net **≈$12.07**, min capital ≈ **$0.78** (5 ADA collateral returned on success). GO.

## Addresses / script
- Protocol validator hash: `32a39ef51a8b2abecb0f2a3f0be955327ab2543bb511d253306260dd` (PlutusV3, 6,172 bytes)
- Protocol address: `addr1wye288h4r29j40ktpu4r7zlf25e84vj58w63r5jnxp3xphgs645fj`
- Protocol input: `34ffcbde9b1ca3a0f7cc061cfc5272438493fe78c343b0fba22e3f3e00758266#0`
- Admin token policy: `4a9d9a002e5245fd5e67525d912c991bc51e34b68d6a72fb03e80756` / asset name `ADMIN` (`41444d494e`)
- Reference admin UTxO candidates (all unspent at pin): `85705193...#0`, `b004ad8f...#0`, `3a1cecb2...#1` at `addr1q8nxqd7lzyfluen6slh5ggy5vnn0atqgm8at9d8sp4h9gu6r76h9vjpm78e4ffyl0rr2ccjhgvqvr0dun343wxx94ueqm6tem8`

## Files
- `mayz_protocol_update_min_ada.py` — preflight + unsigned tx builder (default) / guarded signer+submit.
- `run.sh` — wrapper; default dry-run, `--broadcast` requires `CONFIRM_BROADCAST=YES`.
- `requirements.txt` — `pycardano==0.13.0`.
- `README.md` — this file.

## Install dependency
```bash
python3 -m pip install -r execution-campaign/reports/EX-175-mayz-protocol-otc-admin-bypass/broadcast/requirements.txt
```

## Dry-run (no key, no signing)
Use an address that already has a pure-ADA UTxO ≥5 ADA (e.g. your funded wallet address) only to size the tx; nothing is signed or sent:
```bash
cd execution-campaign/reports/EX-175-mayz-protocol-otc-admin-bypass/broadcast
export ATTACKER_ADDRESS="addr1q..."
python3 mayz_protocol_update_min_ada.py --out /tmp/mayz_preflight.json
./run.sh --attacker-address "$ATTACKER_ADDRESS"
```
Abort conditions enforced before building:
- script bytes hash to `32a39ef5...` (PlutusV3, 6,172 bytes);
- protocol UTxO `34ffcbde...#0` is unspent, holds exactly `100,000,000` lovelace + 1 `ProtocolID` NFT and inline datum `pd_min_ada=100,000,000`;
- an unspent `ADMIN`-token UTxO exists at the admin wallet;
- attacker address has a pure-ADA UTxO ≥ 5 ADA for collateral (collateral returned on success).

## Broadcast (fund 5 ADA collateral first)
Fund the attacker address with ≥5 ADA. **Note Kraken's Cardano withdrawal fee is 1 ADA and minimum withdrawal is 5 ADA including fee**, so to receive ≥5 ADA from Kraken request e.g. 6 ADA (receives 5 ADA). Do not put the mnemonic in a file or command history.
```bash
export MNEMONIC="<your 24-word mnemonic>"
export CONFIRM_BROADCAST=YES
./run.sh --broadcast
# or:
python3 mayz_protocol_update_min_ada.py --broadcast --out /tmp/mayz_broadcast.json
```
`--broadcast` refuses to run unless `CONFIRM_BROADCAST=YES` and `MNEMONIC` are set. The script signs locally (default HD path `m/1852'/1815'/0'/0/0`) and submits raw CBOR to `KOIOS_URL` (default `https://api.koios.rest/api/v1`, override with env). It never prints the mnemonic/private key.

Expected result:
- transaction hash printed (`SUBMITTED tx_hash=...`);
- protocol UTxO recreated at `addr1wye...` with 2 ADA + ProtocolID NFT and `pd_min_ada=2,000,000`;
- attacker change output ≈97.408743 ADA (plus 5 ADA collateral UTxO still yours).

## Private mempool / ordering
Cardano has no global public EVM-style mempool: transactions are submitted to a node and propagated to stake pools; there is no Flashbots/MEV-boost private relay. Mitigation: submit directly via your own node/block-producer or a reliable wallet backend; the transaction is atomic and consumes a single long-dormant UTxO (unspent since block 11,839,318, 2025-05). If an admin or copycat concurrently consumes `34ffcbde...#0` or sends the tx with a different redeemer, the loser gets a phase-1 UTxO-already-spent failure (gas/collateral not lost on phase-1 failure); worst-case phase-2 failure loses 3.82 ADA of the 5 ADA collateral (return 1.18 ADA).

## Explorer links
- `https://cardanoscan.io/transaction/<txhash>`
- `https://cexplorer.io/tx/<txhash>`

## Revisit / rollback
- If transaction fails phase-1 (UTxO spent, bad fee), nothing changes; rebuild/abort.
- If transaction fails phase-2 (validator returns false), collateral total = 150% × max_tx_fee = 3.82 ADA is forfeited; collateral return 1.18 ADA returns; do not retry until cause checked.
- On success no rollback needed: protocol `pd_min_ada` is now 2 ADA; attacker keeps ≈97.41 ADA change + 5 ADA collateral. Sell/repatriate via Kraken: deposit ADA (15 confirmations ≈5 min) → sell ADA/ETH (~0.8% tier-1 taker) → withdraw ETH to L1 (0.00014 ETH fee).
