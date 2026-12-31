# EX-397 Dusk Domains — guarded offer builder (NO-GO)

This package is a guarded dry-run/default builder for the conditional offer-payout bug.
It is **NO-GO** at live state: `marketplace.place_offer` accepts an attacker-chosen
`seller_recipient`, but settlement requires the name owner to sign
`store.transfer_and_call` accepting the offer; the official web frontend blocks the
mismatched recipient, there are 0 live offers, and the attacker cannot manufacture the
victim signature. Expected net now **$0**.

## Addresses (Dusk mainnet, chain id dusk:1)
- Marketplace: `d8c003e0788548cb78ae029f0d7cfeb91aebc992a9ab200b31ac8967e35842b8`
  (WASM sha256 `960c3344...5923d67`, BLAKE3 codeHash `72ca21b9...e79e1` verified from live deploy tx)
- Store: `33bd9ec8c70425f1a60c8a9e2fc860f15b822a3fcd2cf72b02b515a926de2b50`
- Vault: `aaaefaf86e0df54e6cc6680d49b7abb934f3252deb4d6383d393f8dacb2c814f`
- Directory: `e6cea1e703a0bda45f96575db3009e69be5446d43a593ab8a381520b8dc6ba18`
- Policy: `338f0e85593d75df128fe17bde2c4c6b391133c8b920d7e8c7e38902bf3abad2`
- Resolver: `30f9078d7b27a4060d5c9a59840de4b6d4eb0ec0b5f0db9de22e4e1f817f0869`
- Lens: `461cc0b23e275f3971710b02367942f80f4542c772b069bd84848e4eb836a388`
- Explorer: https://explorer.dusk.network/contracts
- Node default: `https://nodes.dusk.network` (override with env `DUSK_NODE_URL`)
- Indexer default: `https://dusk.domains/api` (override with env `DUSK_INDEXER_URL`)

## Commands (dry-run default)
```bash
cd broadcast
./run.sh
# optional env overrides: DUSK_NODE_URL=... DUSK_INDEXER_URL=... ./run.sh
```
Expected output: `PREFLIGHT {...}` with live block height/hash, `fee_bps:250`, `held_lux:"0"`,
`open_offer_count:0`, `indexer_offers_count:0`, live gas price; then `TERMS`,
`NO-BROADCAST REASON`, `PREPARED_CALL` JSON (contract call with encoded `place_offer`
`fnArgs`, deposit `5000000000` lux = 5 DUSK, gas limit `130000000`, gas price from node),
and `DRY-RUN`. No private key is read.

## Guarded broadcast (not recommended; NO-GO)
The script only prepares the escrow offer; it does **not** and cannot execute victim
acceptance. Broadcast requires a local signing command because no key is stored here:
```bash
export CONFIRM_BROADCAST=I_UNDERSTAND_ACCEPTANCE_REQUIRES_VICTIM_SIGNATURE
export DUSK_RECIPIENT_HEX='<96-byte hex attacker payout public key>'
export DUSK_BUYER_AUTH_HEX='<32-byte hex attacker buyer authority>'
export DUSK_SIGNER_CMD='<your local Dusk wallet/signer command reading its own env key>'
# optional: DUSK_OFFER_AMOUNT_LUX=5000000000 (min 5 DUSK)
./submit.sh
```
The signer command receives the prepared call JSON on stdin and must submit/propagate it
as a public Moonlight contract call (`POST /on/transactions/propagate`) using its own key
env. This package intentionally contains no private key, mnemonic or key-bearing URL.
Signing command could be a local script using `@dusk/w3sper` JSR SDK with a synchronised
Bookkeeper, or the official Dusk Wallet extension (`dusk_sendTransaction` payload matches
`PREPARED_CALL`). Do not put the key in shell history or files.

## Preflight / abort conditions
- Driver sha256 != `b8408dded3b5f6a01cde070491bc798f9f6cdf709851b3526d83cd05c78c38d0` -> abort 2.
- `marketplace.config.new_orders_disabled=true` or `fee_bps != 250` -> abort 2.
- Cannot read live block or target order 10 -> abort 2.
- Offer amount < 5,000,000,000 lux -> abort 2.
- `--broadcast` without `CONFIRM_BROADCAST`, recipient/auth hex or `DUSK_SIGNER_CMD` -> refuse 3.
- Signer command non-zero exit -> abort 4, no tx acknowledged.

## Private mempool / ordering route
Dusk L1 has no public EVM-style mempool or Flashbots relay; each node keeps a local
mempool (`mempoolTxs` GraphQL) and block generators order candidate transactions by
descending `gasPrice` (`/on/graphql/query` / docs HTTP API). Submit via your own node
`/on/transactions/propagate` with a competitive gas price and single transaction.
The attacker's `place_offer` tx only escrows refundable DUSK; a copycat cannot extract
the victim's name without the victim's later signature, so front-running the offer itself
does not steal value. The victim acceptance is also a public contract call; a copycat
cannot re-use it to redirect funds because terms are fixed to the attacker's
`seller_recipient` once stored.

## Rollback / exit
If the offer is placed, buyer can call `cancel_order` before acceptance and then
`claim_refund` (or `expire_order` after deadline then claim refund) to recover the
5 DUSK escrow minus gas. Once the owner accepts, settlement is final and irreversible:
the name transfers to buyer and seller proceeds go to `seller_recipient`. At live state
no victim has accepted and 0 offers exist; do not fund this path expecting profit.
