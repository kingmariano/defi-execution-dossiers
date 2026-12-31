# OOIA P2P NFT Lending — unauthenticated external `check` drains open lending masters

- **Protocol:** OOIA NFT Marketplace (TON) — P2P Lending module (`Ton-Raffles/nft_p2p_lending`)
- **Chain:** TON mainnet (workchain 0)
- **Campaign target:** `ooia` (queue rank 2096, wave 42, agent 24)
- **Verdict:** EXTRACTABLE — HIGH
- **Skills used:** nemesis-auditor, state-inconsistency-auditor, feynman-auditor

## Live victim (pinned observation)

- **Victim master contract:** `EQAboKdDr5w2vB-Z2FoRPeunrvycBdwVOK9V4Wy6re07hF1m`
  (`0:1ba0a743af9c36bc1f99d85a113deba7aefc9c05dc1538af55e16cbaaded3b84`)
  - code hash `xBf368R5dVA0Tp+M0Zerf90k3R1nbz5Oq89w4PwdHf4=` = OOIA Lending `Master` (frontend `useLaunchLending.ts` `hex`, bytecode hash matches on-chain)
  - account balance `147,380,764` lamports (0.147380764 TON), `last_transaction_lt=58407913000003`
  - Getter `get_contract_data`: `active=1`, `offer_accept=0`, `amount=10 TON`, `loan_duration=86400`, `apr_amount=2 TON`
  - Holds NFT `EQAmMafImYelUdLSex0wObfMdIMOqpIar2Zt-zEMmHg4boDi`
    (`0:2631A7C89987A551D2D27B1D3039B7CC74830EAA921AAF666DFB310C9878386E`), a TON DNS domain `satoshifriends88.ton`
  - TON Center `nft/items` at the pinned read: `owner_address = 0:1BA0A743AF9C36BC1F99D85A113DEBA7AEFC9C05DC1538AF55E16CBAADED3B84` (the master), `on_sale=false`
  - Pinned TON masterchain seqno `114737058` (fetch 2026-12-28 UTC; evidence
    `waves/wave_42/work/ooia/evidence/victim_evidence_fetch.json`)
- **Second live master holding an NFT (accepted loan):**
  `EQDa6-EjJh4LqGfAO5NyrTAOMH1h6XEAk0BoT5B06d1ObG2l`
  (`0:daebe123261e0ba867c03b9372ad300e307d61e971009340684f9074e9dd4e6c`),
  code hash same `xBf368...`, `active=1`, `offer_accept=1`, owns domain NFT
  `EQDPag7aoEahOKMCPZVP4uHo8bphvf5C9AWBuvfWkOn1NEL1`.
- **Code-hash family (deployed bytecode):**
  - Lending `Master`: `xBf368R5dVA0Tp+M0Zerf90k3R1nbz5Oq89w4PwdHf4=` — 27 live instances mapped.
  - Lending `Helper`: `Xg1bxARZLYHZFcJ5T20VRid4rFi+iyFRnNC8xtlXP3s=` — 26 instances observed.
  - Other OOIA families mapped in `addresses/ooia.json` and
    `waves/wave_42/work/ooia/evidence/fee_wallet_codehash_clusters.json`
    (sale_v2 652, sale_v3 171, raffle_v3 277, raffle_v4 47, collection_offer).

## Bug

`nft_p2p_lending/contracts/helper.fc`, `recv_external`:

```func
() recv_external(slice in_msg_body) impure {
    load_data();

    if (now() + data::accepted > data::loan_duration) {
        accept_message();
        send_give_away_nft(data::master, 0, data::owner);

        if (equal_slice_bits(data::jetton_wallet, const::ton_key)) {
            send_return_fees_const(data::owner, data::paid_amount);
        } else {
            send_jettons(data::jetton_wallet, const::fee_for_transfer_jettons, data::paid_amount, data::master_owner);
        }

        data::is_active = false;
        send_destroy(data::owner);
    }
}
```

The time predicate is `now() + accepted > loan_duration`, where `accepted` is a unix
timestamp (set to `now()` in `accept`) and `loan_duration` is a duration in seconds
(frontend `lendingDurationItems` 86,400–5,184,000; e.g. victim `loan_duration=86400`).
`now() ≈ 1.79e9`, so **the branch is always true** — even before any offer is accepted
(`accepted = 0`). It should be `accepted != 0 && now() - accepted > loan_duration`.

`recv_external` has no signature/authentication of the external message; anyone can
submit an external message (e.g. `tonapi.io` / `toncenter` `sendBoc`). The branch calls:

1. `master.give_away_nft(master, query_id=0, user=helper.owner)` — the master checks
   only that the helper is in its `offers` dict, then sends the NFT to `user` and
   destroys the master balance to `user`.
2. `helper.send_destroy(helper.owner)` — returns the whole helper balance (the lender's
   offer TON) to `helper.owner`.

The helper's `owner` is taken from the `owner` field of the `make_offer` message body
and `master.make_offer` never checks it against the sender. Therefore an attacker
simply passes `owner = attacker` and is authorized by the buggy path.

The same broken predicate also affects already-accepted loans (second master): any
external caller can force `give_away_nft` to the lender before the loan term ends,
violating the documented rule that the lender cannot claim the NFT before the term
ends.

## Attack path (victim master, 10 TON open listing)

1. Victim master `EQAboK...` has `active=1`, `offer_accept=0`, and its NFT is owned by
   the master contract (`satoshifriends88.ton`).
2. Attacker calls `master.make_offer` (op `0x2c504e2d`) with `owner=attacker`,
   `offer_amount=10 TON` (>= master `amount`), `apr_amount=2 TON` (>= master APR),
   `loan_duration=86400` (>= master duration), attaching ≈10.15 TON. Master deploys a
   deterministic `Helper` with `owner=attacker`, `master_owner=victim`, and stores it in
   `offers`; the helper receives the 10 TON offer.
3. Attacker broadcasts an **unauthenticated external message** (empty body) to the
   helper (`Helper.sendCheck()` in the test wrapper). Because
   `now()+accepted > loan_duration` is true, helper sends
   `give_away_nft(master, user=attacker)` and `send_destroy(attacker)`.
4. Master sees the helper in `offers`, transfers the victim NFT to `attacker`, and sends
   its residual balance to `attacker`. The helper returns the 10 TON offer balance to
   `attacker` (minus the 8M-lamport reserve/gas).
5. Attacker keeps the NFT and receives a net lamport gain even before valuing the NFT.

No victim signature, no governance/admin, and no immediate capital cost beyond temporary
offer TON; the offer TON is returned by `send_destroy`.

## Before / after state (PoC, exact deployed BOC hashes)

Local TON sandbox (`nft_p2p_lending`, `@ton/sandbox`) loading exact frontend BOC code
cells whose hashes equal on-chain:
`Master xBf368R5dVA0Tp+M0Zerf90k3R1nbz5Oq89w4PwdHf4=`,
`Helper Xg1bxARZLYHZFcJ5T20VRid4rFi+iyFRnNC8xtlXP3s=`.

- **Before:** master `active=1`, `offer_accept=0`; NFT owner = master; attacker balance
  1,000,000,000,000,000 lamports.
- **Attack:** attacker `sendMakeOffer` (10 TON / 2 TON APR / 86,400 s, `owner=attacker`)
  then `helper.sendCheck()` (external empty message).
- **After:** NFT owner = attacker; attacker balance increased by **66,382,400 lamports**
  (0.0663824 TON) even after gas; victim master/helper drained to reserve.

PoC source/log:
- `research/campaigns/remaining-defi-categories/waves/wave_42/work/ooia/poc/Exploit.spec.ts`
- `research/campaigns/remaining-defi-categories/waves/wave_42/work/ooia/poc/ooia_deployed_codes.ts`
- `research/campaigns/remaining-defi-categories/waves/wave_42/work/ooia/evidence/poc_jest.log`
- `research/campaigns/remaining-defi-categories/waves/wave_42/work/ooia/evidence/victim_evidence_fetch.json`

PoC result: `PASS tests/Exploit.spec.ts` — attacker obtains the NFT and a positive TON
balance delta. Reproduce from `/tmp/opencode/ooia/nft_p2p_lending` with
`npx jest tests/Exploit.spec.ts --runInBand`.

## Economics

- Temporary capital: 10 TON offer (+ ~0.2 TON gas), fully returned.
- Gas/fees: <0.02 TON.
- Realized TON gain from residual master balance: **+0.0663824 TON** in the local
  reproduction; current master balance is 0.147380764 TON on mainnet, so realized gain
  is larger (~0.1 TON after 0.03 TON NFT forward fee and gas).
- NFT: `satoshifriends88.ton` TON DNS domain, additional positive value; net profit is
  positive even ignoring the NFT. TON/USD at read = $0.7104; realized lamport profit
  ≈ $0.047 before NFT value (conservative).

## Fix

1. In `helper.fc` `recv_external`: require `accepted != 0` and use elapsed time
   (`now() - data::accepted >= data::loan_duration`), plus check `data::is_active`.
2. In `master.fc` `make_offer`: bind `owner` to the signer/sender (`owner` must be
   `context::sender` or require its signature) so a third party cannot create offers
   whose proceeds/claim rights belong to an arbitrary `owner`.
3. Do not allow `give_away_nft` until an accepted loan is overdue.
4. Before patching, cancel/close open masters or pause the module; the same bug affects
   every open `Master` holding an NFT (`offer_accept=0`) and lets anyone force early
   liquidation on accepted loans (`offer_accept=1`).

## Risks / limitations

- The OOIA frontend/backend is offline; the attacker must construct the two messages
  manually (straightforward with ton-core/ton-js wrappers or a TON RPC `sendBoc`).
- Capital requirement is temporary offer TON equal to the victim's requested minimum
  (10 TON for the live victim); returned in the same transaction chain.
- The NFT itself may be illiquid; the realized TON delta is positive regardless.
