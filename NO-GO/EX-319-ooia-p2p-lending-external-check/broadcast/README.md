# EX-319 OOIA P2P lending — TON chain-native broadcast package

**Verdict: NO-GO (`no_go`).** The bug is live at fresh TON pin (masterchain seqno
115087679, 2026-12-30T02:29:03Z): the open Master `EQAboK...` still holds the TON DNS NFT
`satoshifriends88.ton`, balance `147,380,764` lamports, `active=1`, `offer_accept=0`. The
exact deployed Helper BOC `Xg1bx...` / Master BOC `xBf368...` local sandbox reproduction gives
**+66,382,364 lamports = +0.066382364 TON = $0.04494** on-chain (TON $0.677003), and the
domain has no observable sale/bid. Round-trip ETH<->TON fixed costs are ~$0.53–0.66, so
ETH-treasury net is about **-$0.62**. Even ignoring bridge costs the profit is far below the
**$5** threshold. Do not broadcast; the script is complete and guarded for audit/repro.

## Addresses

| Role | Address |
|---|---|
| Victim open Master | `EQAboKdDr5w2vB-Z2FoRPeunrvycBdwVOK9V4Wy6re07hF1m` (raw `0:1ba0a743...3b84`) |
| Victim NFT (TON DNS shovel) | `EQAmMafImYelUdLSex0wObfMdIMOqpIar2Zt-zEMmHg4boDi` (`satoshifriends88.ton`) |
| Native TON sentinel | `UQAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAJKZ` |
| Master code hash | `xBf368R5dVA0Tp+M0Zerf90k3R1nbz5Oq89w4PwdHf4=` (27 live instances) |
| Helper code hash | `Xg1bxARZLYHZFcJ5T20VRid4rFi+iyFRnNC8xtlXP3s=` (25 live instances) |
| Platform wallet | `EQAG0GKv1EnBZt4Idi7B8Db_2kkl7cracKQAF8zUhVncJ8ME` |

Explorer: https://tonviewer.com/EQAboKdDr5w2vB-Z2FoRPeunrvycBdwVOK9V4Wy6re07hF1m

Fresh state (`../evidence/live_state.json`):
- Master getter: owner `EQBi7wi...`, nft `EQAmMaf...`, active=1, offer_accept=0, amount=10 TON,
  loan_duration=86400, apr=2 TON, platform_fee=0.1 TON, current_helper_id=0.
- NFT owner via `get_nft_data` = victim Master; sale=None.
- Other 26 masters: 25 accepted loans (`offer_accept=1`, `make_offer` reverts 701; only lender
  benefits) + 1 open master without NFT (8M reserve; loss-making). 25 helpers all 8M reserve.
- Sandbox (`../evidence/sandbox_reproduction.log`) asserts deployed code hashes, runs the
  exact live parameters/balance, and measures attacker delta **+66,382,364 lamports**.

## Files

- `ton_attack.mjs` — chain-native script. Reads TON state via TonClient (`callGetMethod`),
  enforces code hash/state/NFT-owner checks, builds `make_offer` (op `0x2c504e2d`, 10 TON offer,
  2 TON APR, 86400 s, value 10.2 TON) and the empty-body external trigger. Dry-run prints the
  unsigned BOC summaries and sends nothing; broadcast derives WalletV4 from `TON_MNEMONIC`
  env only and never prints it.
- `package.json` — npm deps (`@ton/ton`, `@ton/core`, `@ton/crypto`); no node_modules committed.
- `run.sh` — `--dry-run` default (no key, preflight only); `--broadcast` requires
  `TON_MNEMONIC`, `CONFIRM_BROADCAST=YES_I_UNDERSTAND_EX319`, and
  `ACKNOWLEDGE_NO_GO=YES_I_UNDERSTAND_EX319_DUST`.
- `submit.sh` — explicit broadcast wrapper delegating to `run.sh --broadcast`.
- `unsigned_messages.json` — illustrative unsigned internal/external message BOCs (placeholder
  attacker address; replace with your own via script).

## Env vars (names only; never commit values)

| Env | Purpose |
|---|---|
| `TONCENTER_RPC_URL` | Optional; default `https://toncenter.com/api/v2/jsonRPC` |
| `TONCENTER_API_KEY` | Optional Toncenter API key (higher rate limit) |
| `MASTER_ADDRESS` | Optional override; default victim open master |
| `MAX_OFFER_TON` | Safety cap; default `10` |
| `ATTACKER_ADDRESS` | Optional dry-run address for helper preview / broadcast sanity check |
| `TON_MNEMONIC` | Broadcast only: 24-word TON wallet mnemonic from secure env |
| `CONFIRM_BROADCAST` | Must equal `YES_I_UNDERSTAND_EX319` |
| `ACKNOWLEDGE_NO_GO` | Must equal `YES_I_UNDERSTAND_EX319_DUST` |

## Exact commands

```bash
cd execution-campaign/reports/EX-319-ooia-p2p-lending-external-check/broadcast

# Install client deps (node_modules is not committed)
npm install

# 1) Dry-run: preflight reads + unsigned BOCs, no key, no message sent
./run.sh --dry-run

# 2) Broadcast (NO-GO; dust profit <$5) — only with explicit env consent
export TON_MNEMONIC="<24-word mnemonic from secure env; never paste here>"
export ATTACKER_ADDRESS="<your TON wallet friendly/raw address>"
export CONFIRM_BROADCAST=YES_I_UNDERSTAND_EX319
export ACKNOWLEDGE_NO_GO=YES_I_UNDERSTAND_EX319_DUST
./submit.sh
```

Expected dry-run output: JSON with `master_code_hash=xBf368...`,
`master_balance_lamports=147380764`, `nft_owner=EQAboK...`, `active=1`, `offer_accept=0`,
`required_offer_ton=10`, `required_apr_ton=2`, `loan_duration_seconds=86400`,
`make_offer_body_boc_base64`, `helper_external_empty_body_boc_base64`,
`expected_sandbox_net_ton=0.066382364`, `expected_sandbox_net_usd_at_pin_price=0.04494`.

## Preflight / abort conditions (script + runner)

1. `run.sh --broadcast` refuses `PRIVATE_KEY`/`MNEMONIC` env names; only `TON_MNEMONIC` accepted,
   and requires both consent env vars. No key is echoed.
2. Master account must be `active` and code hash must equal `xBf368...`.
3. Master getter must show `active=1`, `offer_accept=0`, jetton = native TON sentinel,
   required offer <= `MAX_OFFER_TON` (default 10); NFT `get_nft_data` owner must equal Master.
4. Broadcast wallet balance must cover `offerValue + 0.05 TON`.
5. After `make_offer`, helper must become active funded >9 TON; helper getter must show
   `master == victim master` and `owner == attacker`; otherwise abort (do not external-trigger).
6. If NFT owner != attacker after trigger, script exits non-zero.

## Private mempool / ordering (TON)

TON has **no EVM-style public pending-tx mempool/Flashbots private relay**. Messages go to
validators via wallet/toncenter/tonapi or your own node. Mitigation:
- Use a dedicated/own TON node or Toncenter API key; submit step 1, wait for the helper to be
  active, then immediately submit the external message to the helper.
- The external trigger is unauthenticated and can be sent by anyone: if a copycat triggers it
  first, the helper still pays `helper.owner = attacker` and sends the NFT to attacker, so it
  cannot steal the value. A copycat could only preempt by creating its own 10 TON offer before
  ours lands (needs >= 10 TON locked and only wins if NFT has value; no observable bid).
- Worst-case loss if preempted before make_offer lands: gas for one failed attempt (~0.01–0.05
  TON, <$0.04) or, if our make_offer lands and we stop before external trigger, the 10 TON is
  recoverable by triggering or by owner cancellation (helper cancellation returns TON to
  owner and deletes offer; owner can call helper cancel). Keep cancellation path in mind.

## Cross-chain funding / repatriation (ETH treasury)

Live Binance network table (`../evidence/bridge_fees_binance.json`):
- **ETH -> TON:** native TON/GRAM withdraw is **disabled** (`TON withdrawEnable=false`,
  `depositEnable=false`). Working route: Ethereum ETH/USDT -> Binance USDT -> withdraw **USDT
  on TON** (`fee=0.30 USDT`, `min=3 USDT`, 1 conf, `withdrawEnable=true`, contract
  `EQCxE6mUtQJKFnGfaROTKOt1lZbDiiX1kCixRv7Nw2Id_sDs`) -> swap USDT->GRAM on STON.fi/DeDust
  (~0.3% + gas). Fallbacks: Symbiosis / STON.fi Omniston / Layerswap / Stargate-LayerZero
  cross-chain swap delivering USDT/GRAM to TON (published Symbiosis 0.4 ETH quote fee+gas
  $2.81, ~73s; exact $7 quote UNVERIFIED); legacy TON Token Bridge `bridge-v3.ton.org` closed
  2026-09-01 and must not be used.
- **TON -> ETH:** swap GRAM/TON -> USDT on STON.fi/DeDust (~0.3% + gas); deposit USDT on TON to
  Binance (free, 1 conf) -> sell to ETH (~0.1%) -> withdraw ETH on Ethereum (live `fee=0.00015
  ETH` ≈ $0.232, `min=0.001 ETH`, 6 conf). Fallback: Symbiosis/Layerswap TON->Ethereum
  (fee >$0.30, UNVERIFIED quote).
- **Net repatriated value:** on-chain +$0.045 cannot cover round-trip fixed costs (~$0.53
  Binance fees + swap/gas ≈ $0.66 total) => ETH-treasury net ≈ **-$0.62**. Gas token GRAM is
  acquired via the USDT-TON swap.

## Rollback / exit plan

- If `make_offer` lands but the external trigger is not sent, the offer is open; the owner can
  call helper `cancellation` (`op 0x72551da1`) via the wallet or simply broadcast the external
  check later. The 10 TON offer is not lost. If the helper is not deployed/funded, no funds
  left the wallet beyond gas.
- After the trigger, helper and master self-destruct/drain to their 8M reserves; NFT is owned
  by attacker. No protocol rollback exists. Exit is sale of GRAM (~0.066 TON profit) or the
  domain (no observable bid); do not expect $5+.
