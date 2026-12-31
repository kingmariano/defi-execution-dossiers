# EX-319 source / state notes

## Deployed code hashes (fresh state, 27 masters / 25 helpers)

- `Master` code hash `xBf368R5dVA0Tp+M0Zerf90k3R1nbz5Oq89w4PwdHf4=` — 27 live accounts,
  exact same BOC as `../work/ooia/poc/ooia_deployed_codes.ts` (`deployedMasterCode`).
- `Helper` code hash `Xg1bxARZLYHZFcJ5T20VRid4rFi+iyFRnNC8xtlXP3s=` — 25 live accounts,
  exact same BOC as `deployedHelperCode`.
- Local sandbox test asserts both code hashes before executing.

## Bug path (deployed behavior, reproduced with exact BOC)

`helper.fc recv_external`:
```func
() recv_external(slice in_msg_body) impure {
    load_data();
    if (now() + data::accepted > data::loan_duration) {
        accept_message();
        send_give_away_nft(data::master, 0, data::owner);
        ...
        data::is_active = false;
        send_destroy(data::owner);
    }
}
```
`accepted` starts at 0; `now() ~1.798e9 > loan_duration (<=5.184e6)`, so the branch is
always true before any acceptance. No signature or sender authentication on the external
message.

`master.fc make_offer` takes `owner` from the message body without binding it to the sender
and only checks `offer_amount >= amount`, `apr_amount >= apr`, `loan_duration >= duration`
and `offer_accept == 0`. It deploys a deterministic Helper with `owner = body.owner` and
stores its address in `offers`.

`master.fc give_away_nft` checks only that the caller (helper) is in `offers`; then calls
`send_nft(data::nft, data::nft_fee, ..., user)` with `user = helper.owner` and
`send_destroy(user)`, which forwards the master's remaining balance to `user`.

Live victim master (`EQAboK...` / raw `0:1ba0a743...`):
- code hash `xBf368...`, balance `147,380,764` lamports (0.147380764 TON).
- owner `EQBi7wi_3ScxO2VKucl7DjDp7rObM0QL9pwUt7C5hQlIPBcz`,
  nft `EQAmMafImYelUdLSex0wObfMdIMOqpIar2Zt-zEMmHg4boDi` (`satoshifriends88.ton`),
  jetton_wallet `UQAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAJKZ` (native TON sentinel),
  active=1, offer_accept=0, amount=10 TON, loan_duration=86400,
  apr_amount=2 TON, platform_fee=0.1 TON, nft_fee=0.03 TON, current_helper_id=0.
- NFT owner from `get_nft_data` and TonAPI = victim master; sale=None.

Second master `EQDa6-Ej...` (`0:daebe123...`): active=1, offer_accept=1, balance
186,258,702 lamports, holds `EQDPag7...` (`HODL, FUCK MAN! #363`). It is an accepted loan:
`make_offer` reverts error 701 (`offer_already_accepted`). Triggering its existing helper
only pays the recorded `helper.owner` (lender), not the attacker. It is not attacker-profit.

Other 24 masters: active=1, offer_accept=1, balance 8,000,000 lamports reserve, NFTs they
reference are owned by other wallets (not the master); no profit. Only 2 master accounts
hold >8M lamports: victim (0.14738 TON) and accepted second master (0.18626 TON). Of two open
masters (offer_accept=0), only victim owns its referenced NFT. All 25 helpers hold only the
8,000,000 reserve with is_active=0.

## Sandbox reproduction

`live_sandbox_test.ts` uses `@ton/sandbox` with exact deployed BOC, live victim params
(balance 147,380,764, nft_fee 0.03 TON, platform_fee 0.1 TON, amount 10 TON, apr 2 TON,
duration 86400, active=1, offer_accept=0, helperId=0), and a real TON DNS NFT item.
Result (`sandbox_reproduction.log`): NFT owner becomes attacker; attacker balance delta
**+66,382,364 lamports = +0.066382364 TON**; master and helper each end at the 8,000,000
lamport reserve.
