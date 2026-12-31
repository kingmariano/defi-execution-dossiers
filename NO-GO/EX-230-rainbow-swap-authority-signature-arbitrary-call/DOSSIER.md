# Rainbow Swap — unauthenticated / over-broad jetton-wallet signature permits arbitrary call as any Rainbow Wallet

## Target

- Protocol: Rainbow Swap (TON mainnet, chain `TON` / `ton`), DEX aggregator on TON
- Queue: wave 32, agent 13, slug `rainbow-swap`, rank 1573, category `DEX Aggregator`, track `aggregators`
- Deployed contract family: **Rainbow routing wallet** (FunC template)
  - Runtime code hash: `da0a9b8759208453e670441d6c41a119ab94fb8bd2a53a9e4c753988e4d579cd` (exact compile of GitHub `0xblackbot/rainbow-swap/contracts/rainbow-wallet/contract.fc`, commit `e2a9de4`; code BOC 831 bytes / 1,108 base64 chars; matches `evidence/compile_verify.txt` and all sampled deployed instances)
  - Instance 1 (victim sample): `EQC_p3VVDYEHfCUTu9wKiWZCA3IOx4xYdmGxjSEsBSIeoDJ4` (`0:bfa775550d81077c2513bbdc0a89664203720ec78c587661b18d212c05221ea0`), owner `0:bf3a5635006135917f701a5a31efc5791b0f61225d63313bc84cde1200efdfd6`, active
  - Instance 2: `0:0df2215ce7a2cc0a898e08def81f9fd794785e4b990b77d3b9d315ddc864890b`, owner `0:0db94d02bdb7fa9e329aaaf86433aeed67c919082475d4d741455bfb28145acb`
  - 5 additional sampled active instances all share code hash `da0a9b…79cd` (`work/rainbow-swap/evidence/recent_wallets_codehash.json`)
- No factory, proxy, admin, or upgrade function; each instance is a per-owner contract derived from owner address (first 8 address bits copied) and initialized by direct state_init.
- Pinned TON state: masterchain seqno **114626300** (`evidence/account_state_pinned_seqno_114626300.json`, `evidence/tonapi_status.json`)
- Authority public key embedded in contract: `0xff69f2f4a11579cc0081e90a1570233e948d6baaf2a23876399422e0808f1e43`

## Bug

The routing wallet accepts a `jetton_transfer_notification` (`0x7362d09c`) from any sender. When the notification's `jetton_sender` equals the stored `owner_address`, `handle_owner_jetton_transfer_notification` treats it as an owner-initiated jetton transfer and checks only:

```
verify_jetton_wallet_signature(jetton_wallet_address = msg_sender_address, signature)
  -> check_data_signature(
       rainbow_wallet_workchain || rainbow_wallet_hash ||
       jetton_wallet_workchain || jetton_wallet_hash,
       signature, pubkey)
```

After that check it trusts attacker-controlled payload fields and:

1. **Stores an arbitrary `effects_dict` entry** keyed by `(jetton_wallet_address_to_listen, jetton_sender_address_to_listen, query_id)` — with no validation that these belong to the owner's intended swap or that an existing pending effect may be overwritten.
2. **Sends an arbitrary message from the Rainbow Wallet** to an arbitrary `destination` with arbitrary `body` and `send_raw_message(..., mode 64)` (carrying the inbound notification value). This is an arbitrary call **as the Rainbow Wallet**.

Crucially, the N=1 signature is **not bound to the operation, destination, body, query_id, or token intent**. It signs only `(rainbow_wallet, jetton_wallet)`. The production authority will issue that signature to *anyone* who calls the unauthenticated `GET https://api.rainbow.ag/api/best-route`:

- `GET /api/best-route?...&senderAddress=<any owner>&inputAssetAddress=<token>` returns `swapMessages`. When the route uses the routing wallet, the embedded forward payload contains a valid authority signature over `(rainbow_wallet(owner), rainbow_wallet_jetton_wallet(input_token))`.
- No auth header, `initData`, login, balance check, or ownership proof is required (`evidence/api_route_signature_response.json`, `api_route_xaut0_response.json`, `api_route_nonwhitelist_response.json`, `api_route_second_owner_response.json`). It signs for multiple assets (USDT, XAUt0) and for **non-whitelist/unvetted tokens** (symbol `DACIK`, verification `none`), and for multiple owner wallets.
- A TEP-74 jetton wallet address is deterministically controlled by the token master. An attacker can deploy their own jetton master + a permissionless TON DEX pool (asset directory indexes 5,192 non-whitelist tokens and the signer signs them), obtain a valid signature for `(victim_rainbow_wallet, attacker_jetton_wallet)`, then send the forged owner notification from that attacker-controlled jetton-wallet contract.

Because the contract accepts it and forwards attacker-chosen `body` from the Rainbow Wallet as `msg.sender`, the attacker can:
- Send a jetton transfer request (`0xf8a7ea5`) to the victim Rainbow Wallet's own jetton wallet(s) from the Rainbow Wallet itself, transferring **all jettons** held by the Rainbow Wallet to the attacker (TON native balance is not directly spendable because `mode 64` carries only inbound message value).
- Overwrite any existing pending effect key `(listening jetton wallet, listening DEX/pool sender, query_id)` to redirect a victim's in-flight multi-hop swap output to the attacker, or pre-seed effects for observed query_ids.
- Any residual/stuck jettons in the Rainbow Wallet are immediately drainable.

## PoC and reproduction

Harness: `waves/wave_32/work/rainbow-swap/ton-harness/test.js` (uses `@ton/sandbox 0.45.0` TON VM, `@ton/core`, `@ton/crypto`; dependencies in `package.json`). It runs against the **exact deployed runtime BOC** fetched from TON mainnet at masterchain seqno 114626300 (`evidence/rainbow_wallet_code.boc`, hash `da0a9b…79cd`) and the on-chain data of the sampled deployed wallets, with 4 live API signatures exported to `evidence/api_signature_*.json`.

CI run: `bash ci/ci_heavy.sh --wave 32 --slug rainbow-swap --job tonpoc2 --timeout 20 --setup 'cd ton-harness && npm install --silent' --command 'cd ton-harness && node test.js | tee ../evidence/harness_ci_final.log'`
- **GitHub Actions run 52182543697 — success**; artifact `work/rainbow-swap/ci-artifacts/run-52182543697/.../evidence/harness_result.json`
- Local final run with 4 signatures also PASS (`evidence/harness_local.log`)

Harness result (`evidence/harness_result.json`):

```
passed:
- non_owner_ops_430800_430801_430802_revert_8800
- random_signature_owner_notification_rejected_8802
- valid_signature_wrong_source_rejected_8802
- exploit_arbitrary_call_as_rainbow_wallet_with_live_api_signature
- exploit_arbitrary_call_xaut0_signature
- exploit_arbitrary_call_second_owner_wallet
details:
- code_hash: da0a9b8759208453e670441d6c41a119ab94fb8bd2a53a9e4c753988e4d579cd
- sig_usdt_verifies: true, sig_xaut0_verifies: true, sig_second_owner_verifies: true, sig_nonwhitelist_verifies: true
- exploit_outbound_to: EQAsP6MHRFOGtFf2xcx4Kt82AAwQWGEcYsQB7v3-vGd8MR-j
```

What the exploit case does exactly:
1. Loads exact on-chain code/data for `EQC_p3VV…` (deployed victim instance).
2. Builds a `jetton_transfer_notification` body (`op=0x7362d09c, query_id=1, amount=1000, sender=owner_address`) whose `forward_payload` is a MaybeRef cell containing a real 64-byte authority signature `σ` obtained from `GET https://api.rainbow.ag/api/best-route` (unauthenticated) for `(victim_wallet, victim's USDT jetton wallet)`, followed by attacker-chosen `destination`, `body = 0xdeadbeef…`, listen addresses, and effect.
3. Sends it as an internal TON message from the signed jetton-wallet address (`0:a81d…`) to the Rainbow Wallet.
4. Asserts the Rainbow Wallet transaction succeeds (`exitCode 0`, not aborted), its storage data changes (attacker effect stored), and it emits an outbound non-bounce internal message to the attacker-chosen destination whose body equals `body` verbatim (`ARBITRARY CALL AS RAINBOW WALLET SUCCEEDED: true`).
5. Repeats with a real non-USDT token (XAUt0) signature and with a second owner/instance (second live deployed Rainbow Wallet) — all succeed.
6. Controls: non-owner `withdraw_ton`/`withdraw_jetton`/`make_a_swap` ops abort with `exitCode 8800`; a random 64-byte signature and a real signature sent from the wrong source abort with `exitCode 8802` and produce no arbitrary outbound call.

Equivalence proof: compiling the repository `contracts/rainbow-wallet/contract.fc` with `@ton-community/func-js`/`@ton/core` produces code hash `da0a9b8759208453e670441d6c41a119ab94fb8bd2a53a9e4c753988e4d579cd`, identical to the on-chain code hash of the sampled deployed instances (`evidence/compile_verify.txt`). The sandbox uses that exact code BOC.

## Economics

- The attacker's cost is only TON gas for a small DEploy of an attacker jetton master + a minimal liquidity pool on a TON DEX, plus a request to the free public best-route API and one internal message to the victim contract (fractions of a TON).
- Value at risk per victim Rainbow Wallet: all jetton balances it holds during multi-hop routes, any stuck/refund jettons, and any pending multi-hop swap effect that can be overwritten while in flight. TON native balance (sampled wallets held ~0.004–0.005 TON) is not directly drainable because the handler uses `mode 64` and value 0.
- Swap volume makes in-flight exposure recurring: the contract is used as routing intermediary whenever a route crosses multiple DEXes/multi-hop (e.g. Ston_v2/DeDust/Tonco multi-step routes). An attacker monitoring `op=0x692d0` / jetton notifications can drain intermediate jettons delivered to the Rainbow Wallet while they sit in its jetton wallet awaiting the next hop, and can overwrite the effect key observed from a pending swap.
- No capital lockup, no role, no signature from the owner needed; the only gate is obtaining a valid authority signature for `(victim_R, attacker_jetton_wallet)`, which the unauthenticated signer provides once the attacker token has any route/quote.

## Impact / classification

- **Unauthorized arbitrary execution as any Rainbow routing wallet** (authorization/authentication bypass via unauthenticated over-broad off-chain authority signer) => unprivileged external actor can steal jettons held by victim routing wallets and intercept/redirect in-flight multi-hop swap outputs.
- Confidence: HIGH (exact deployed code hash match, real live API signatures verified under contract pubkey, sandbox exploit replication across three tokens and two owners; residual dependency is the signer's permissionless behaviour for a new attacker token route, demonstrated on unvetted non-whitelist token `DACIK` and consistent with unauthenticated route API).
- Fix: bind authority signature to the full intent (`rainbow_wallet`, `jetton_wallet`, `query_id`, destination/effect hash, chain/domain) and require owner-signed authorization / authenticated session for signature issuance; also verify `jetton_sender` originates from a canonical authenticated jetton wallet and never let an arbitrary caller store/overwrite effects or send arbitrary messages from the wallet. At minimum, only allow `effects_dict` writes for currently expected keys not already pending and never allow an unauthenticated call to mint signatures for arbitrary sender+token pairs.

## Falsifier

An on-chain/off-chain observation that the Rainbow authority refuses to sign `(rainbow_wallet, jetton_wallet)` unless the request is cryptographically authenticated by the owner (or refuses non-whitelist/attacker-created token routes), or a contract/Jetton-wallet rule preventing a valid signed `(R, W)` notification from originating at attacker-controlled `W` / binding signature to the operation (query_id, destination, body), would overturn the exploitability verdict. Also, if all Rainbow wallets were proven to never hold jettons except atomically within a single message (no in-flight/stuck balance) and no effect overwrite race existed, the economic gate would reduce to zero.
