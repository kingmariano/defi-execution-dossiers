# MAYZ Protocol — OTC Protocol validator admin bypass via reference input

**Status:** EXTRACTABLE (campaign EX ID to be assigned by parent)
**Target:** MAYZ Protocol (queue rank 1238, category `Indexes`, Cardano)
**Component:** MAYZ Trustless OTC sibling deployment under the same MAYZGitHub org / mayz.io brand
**Chain:** Cardano mainnet
**Pinned chain tip:** block `14368496`, absolute slot `206504031`, block_time `1798070322` (2026-12-24 UTC)

## 1. Protocol / contracts

MAYZ Protocol's index-fund core (Haskell/PlutusTx) was fully enumerated and reviewed (see
`research/campaigns/remaining-defi-categories/waves/wave_25/results/mayz-protocol.json` and
`addresses/mayz-protocol.json`). It has five live funds (GOV fund `e46f629f...`, and DAPP
funds `55155a85...`, `fba03fec...`, `23b267d4...`, `99bd60b0...`), five FundHolding validators,
two Protocol validators, two Script validators, SwapOffer, Delegation, and the closed-source
third-party RatsDAO `MAYZ Staking` script. No unprivileged extraction path was found in the
index-fund core.

The extractable path is in MAYZ's deployed **MAYZ Trustless OTC Protocol** contract, open-sourced
at `MAYZGitHub/mayz-otc-contracts` and linked from `mayz.io` / `otc.mayz.io` (Catalyst
milestone-04 deployment table):

| Contract | Script hash / address | Deployed UTxO (pinned tip) |
|---|---|---|
| OTC Protocol validator (vulnerable) | `32a39ef51a8b2abecb0f2a3f0be955327ab2543bb511d253306260dd` / `addr1wye288h4r29j40ktpu4r7zlf25e84vj58w63r5jnxp3xphgs645fj` | `34ffcbde9b1ca3a0f7cc061cfc5272438493fe78c343b0fba22e3f3e00758266#0`: `100,000,000` lovelace + `32a39ef5...ProtocolID` NFT (1) |
| OTC validator + OTC ID policy | `636910ec426ddd6bbd72bc77ce5b908b88198b2dab184d9edbb6c491` / `addr1w93kjy8vgfka66aaw2780njmjz9csxvt9k43snv7mwmvfygnwg8nw` | one already-claimed offer UTxO: 100 ADA + `OTCID` + NFT + 100 gMAYZ |
| OTC NFT policy | `0c4755ff639cb39836664990bf702fd056bb5708b98f9eddca407958` | — |
| Public admin-token UTxO (authorization source) | wallet `addr1q8nxqd7lzyfluen6slh5ggy5vnn0atqgm8at9d8sp4h9gu6r76h9vjpm78e4ffyl0rr2ccjhgvqvr0dun343wxx94ueqm6tem8` | `85705193d62c8566cca662584e80ab3046aebdd7ea55375d736bd754be2d2a3c#0`: `1,142,150` lovelace + `4a9d9a...41444d494e` (`ADMIN`) 1 |

Deployed-code equivalence proof: compiling `mayz-otc-contracts` smart-contracts at commit
`3a211ae` with Aiken `v1.1.5+a7741ec` and `--trace-level verbose` reproduces the committed
`plutus.json` protocol validator hash `454ddd49...`; applying `ProtocolParams`
`{ pp_protocol_policy_id_tx_out_ref = d56018f34bb61d4312e204ad63a37a257109dcc882fde3d35b30041e334c7221#1,
   pp_protocol_id_tn = "ProtocolID" }` yields compiledCode length 12,344 hex chars and hash
`32a39ef51a8b2abecb0f2a3f0be955327ab2543bb511d253306260dd`, identical to the on-chain
`script_info` (PlutusV3, 12,344 bytes, creation tx `34ffcbde...#0`).

## 2. Bug

`mayz-otc-contracts/smart-contracts/lib/utils.ak`, `is_admin_auth`:

```aiken
let has_admin_token =
  list.any(
    transaction.reference_inputs,
    fn(input) {
      let tokens =
        tokens(input.output.value, protocolDatum.pd_token_admin_policy_id)
      !dict.is_empty(tokens)
    },
  )
```

Admin authorization for `UpdateProtocolParams` and `UpdateProtocolMinADA` accepts **any token
under the admin policy appearing in any transaction reference input**. Cardano reference inputs
are arbitrary unspent UTxOs that any transaction may reference without spending them or obtaining
a signature. The 5 `ADMIN` tokens under policy
`4a9d9a002e5245fd5e67525d912c991bc51e34b68d6a72fb03e80756` sit in ordinary wallet UTxOs at
`addr1q8nxqd...` (e.g. `85705193...#0`, `b004ad8f...#0`, and `3a1cecb2...#1`). Any attacker can
include one of those UTxOs as a reference input and pass `is_admin_auth` with no admin signature.

The OTC Protocol datum stores `pd_token_admin_policy_id = 4a9d9a...`, so the check is live.

`validate_update_min_ada` then computes:

```aiken
let protocolDatum_Out_Control = ProtocolDatum { ..protocolDatum_In, pd_min_ada: new_min_ada }
let protocol_Out_Value_Control =
  protocol_In.value |> add_lovelace(-protocolDatum_In.pd_min_ada + new_min_ada)
```

The protocol UTxO holds exactly `pd_min_ada = 100,000,000` lovelace (100 ADA) plus the
ProtocolID NFT. Lowering `pd_min_ada` to `2,000,000` lovelace (2 ADA, above ledger min-UTxO for
one NFT) leaves 2 ADA + NFT in the protocol output and releases 98 ADA. There is no check that
the released ADA goes to an admin; the attacker simply adds an output paying 98 ADA to itself.

## 3. Path / before-after state

**Before (pinned tip):**
- Protocol UTxO `34ffcbde...#0` at `addr1wye288...`: value `100,000,000` lovelace + `32a39ef5...ProtocolID` (1); datum `pd_min_ada = 100,000,000`.
- Admin-token UTxO `85705193...#0` at `addr1q8nxqd...`: value `1,142,150` lovelace + `4a9d9a...ADMIN` (1), unspent.
- Attacker: no admin signature, no ADMIN token.

**Transaction (unprivileged):**
- Inputs: Protocol UTxO `34ffcbde...#0` (redeemer `UpdateProtocolMinADA { new_min_ada: 2_000_000 }`); fee UTxO.
- Reference inputs: `85705193...#0` (public admin-token UTxO).
- Outputs: Protocol UTxO at same address with `2,000,000` lovelace + ProtocolID NFT and datum with `pd_min_ada = 2_000_000`; attacker output `98,000,000` lovelace minus fee.
- Extra signatories: attacker only (no protocol admin).

**After:** attacker gains ~`97,800,000` lovelace net of a ~0.17-0.2 ADA fee; protocol UTxO
remains with 2 ADA + ProtocolID NFT. The same bypass also allows `UpdateProtocolParams`
(change `pd_admins`, `pd_mayz_policy_id/tn`, `pd_mayz_deposit_requirement`), because
`validate_update_params` uses the same `is_admin_auth` and only pins `pd_min_ada`.

## 4. Economics

- Gross extraction: `100,000,000 - 2,000,000 = 98,000,000` lovelace = 98 ADA.
- Cardano tx fee: ~0.17-0.25 ADA (one script input, one reference input, 2 outputs).
- Net: ~97.75 ADA, no capital, oracle, or timing gate. Positive net.
- Secondary: full OTC protocol parameter takeover (set `pd_mayz_deposit_requirement = 0`,
  replace admins), which removes the 100 gMAYZ anti-spam deposit for future OTC positions.
- The separate OTC validator UTxO (`addr1w93kjy...`) holds 100 ADA + 100 gMAYZ, but its
  `UpdateOTCMinADA`, `CloseOTC`, and `CancelOTC` require the datum creator signature
  (`63dbd9c0...`) and are not affected by the protocol admin bypass; its `ClaimOTC` requires
  the OTC NFT and underlying tokens and the offer was already claimed (underlying absent).

## 5. PoC

Harness: `research/campaigns/remaining-defi-categories/waves/wave_25/work/mayz-protocol/poc/`

- `poc_test.ak` — Aiken tests calling the exact `protocol_utils.validate_update_min_ada`
  used by the deployed validator:
  - `poc_admin_bypass_via_reference_input` — passes with admin-token UTxO as reference input,
    no admin signature, 98 ADA paid to attacker. Result: **True**.
  - `negative_control_no_admin_ref` — same tx without the reference input. Result: **False**.
- `aiken_check_output.json` — `2 passed, 0 failed`.
- `hash_equivalence.txt` — Aiken v1.1.5 build + parameter application reproduces deployed
  script hash `32a39ef5...`.
- `reproduce.sh` — clones the public repo and runs the test.

## 6. Risks / limitations

- The finding is in MAYZ's sibling OTC deployment (MAYZGitHub, mayz.io, otc.mayz.io), not in
  the Haskell index-fund contracts; the index-fund core was reviewed and has no matching
  reference-input admin path.
- The extractable value is protocol-owned min-ADA (98 ADA), not user deposits. It is still an
  unprivileged, permissionless value transfer from a live MAYZ-controlled contract.
- Fix: require admin signature or spend the admin-token UTxO (not reference it), or check a
  dedicated admin token name/quantity in a spent input / output; do not treat reference inputs
  as authorization.
