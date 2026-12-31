# EX-73 — Phoenix Ergo hodlToken proxy — guarded broadcast package (Ergo mainnet)

**Verdict context: NO-GO (`no_go`)** — the branch/asset-confusion bug in the deployed
585-byte `hodlToken` proxy ErgoTree is real (both scenarios sign against the exact
on-chain bank/proxy/fee trees with only an attacker key), but live Ergo mainnet at
pinned height **1,943,443** (2026-12-22T01:38:46Z) has **0 unspent boxes** at the shared
proxy address `Eusy...`. The path is conditional on a **victim pending mint/burn proxy
box** (front-running a user's UI transaction before the operator bot or refund). That
gate cannot be manufactured permissionlessly, so expected net now **$0**. See
`../REPORT.md`.

## What is being exploited (context; NOT live-executable now)

- Ergo mainnet (non-EVM; ErgoScript UTXO). No EVM chain id; mainnet verified by explorer
  height/block id and genesis-era token ids.
- Shared hodlToken proxy (P2S): `Eusy4qFM78PjbgGpkRiAQejEQShmfpK9ajU62VpZsnFUm3xrqQ9hezcxSFJdWQRY44V9C7d4KCfRJTqCGmoDGVxbPkQCA5FrwxWKBotkULjDyVEAdYikb3yjhhMSbcUppkQmbLdLrbVR42HRSFCBNJQWhuY5PgCvtE1fv6Bucc6GdaLv7gzMDpSTJUvE6fvgT7SmmsLu1ituufwUz4ZRVBbv8EUHd2XVzikir6bHuhUnpn4i8yMSaidRsHNQL2y7owtRjbJoStf7h5zu9TCnspw8xewGPPxdHHp1p9Spxb4vSEG5Fni328JVGUEBTvc5qW3GmngUeADZLvv6m9B5M1ucWFGeTa8BcnH9FwyxC5cszyyQz3jzsBh1CrhxvhRKsfjz783Vy1Li7CZcJj6c5MUdXiCH52QTm6DV5Bb4MjWD27CC6f9gp5gcBtTHfeXWe3ao5TwcCtfuJTHugrbj7pTE7ZF92mVeyzBLSkxemb3ArG5zWMC4D1XRDWQjXUNd9GAsdeu1Vk438WmCa3bJ4isNbRxqKdoBQdxTdoTnT6C9MWLNLVYTpy98TuDuWmWsm1eJghAnabYEBnBfvoDExi5bEAZdtwx3iHRY4XBy6MvsNiyLB2Q9Qv2gBXffs6ExaKAWLjGj8XAEkm1ASM6kN14YyecjVpXuFUbro46tkGVD8zk4cqhGD8CQkHrsmowU314jbaDZA2cwk2PZcyHgfDgqeZxYcLryLeBPwkwgkUbBRf1r4owAe4c4CrVGieB7d36ZNtsGHaP6MipuWjEEFyezxLbMw31QEtHdm`
- hodlCOMET10 bank (P2S): `GAcYf419hptD3JU2y3dB1RYkDpWov3xyy26sQdMy6XTy85zBWZ4XfA3a2QcZM4GZngKnTjTkc8C7atWmFRdQukJaAsQDaVABV4hp8KNu1YugZuYQreB8EYE4QUuGq2ciQeg9ovSPzb4auxAmBHXFR23242nEf2Z7sWrbJr8iwvbcC1uBPd6dsnhSYo6toWX163LWYK1oSgC3sfdi8f5jFTvq4jBVNSQZn4nWtfJbtdPEAtqZ3Qo1GTSknnXhttAUBHvC2qjXDxS68GpWBQtozYPzgdB3beVD1vSJ3QNFzK7uwqoWgNJEtNm3w3cuc56Hi8HoiV2Fdzz327VnXqqscwkMt4yQ2XdxCD6ypGy2K3X46g1n2CWq278THp5TRRxgpnxY3cnA5jeEq9ab6szbS168Y2w7xTUkRuoZUCqaGsP7xwecYXjdiN6nvqyMXSbZstUG2wrnkvZTHizCtLBKrxyHd44g2WUvsRMN7oubsPtFN7LBwVGmbJ3B4XDmwRgY7zLSsdzUP9BeSVFGNVHoEhB9TxDdNz9dhoDLuwZMnubzmCpfMv9nyAf9CieXrNoandWnP6m7z4dg1oWgmNNksHvFc6dsDa2hyUEAeVuPY62qWYcCoC1Mwvx7fAKELocs3a5b3FZ4wQrNVfr2wHeeeH5qWY3Ef3JVpPwyiAqRku9jVn6FNtcy2nqmvyMrykzZdgZkNnbwKe7c5WRJoDkY7aJk7FJ8PgHtYw4nz4zbsFkpFkbq3ZGAeki6BHzaTq7rYEBAus9g8xYBnrYT1XDzDkrKPkqnEgnfNsPnS7XK7D4eGGQgHwKn4SwrdCcyenC7m717Q56WkZFtrPXw13woZ6fNVN8nVsXCU1oEpUXy14pJxoEhyJgEzVzZCYJ6RSQEg7HKdCvLbEBZR4GRtDhhjxZmVD4Mc7gUHo7ZoJ3CXdB6ooEz4NupZyBwS83SkH1Bcb7m3R2qz35E1MRPVA4W2YgpVjj9kvNTr8w6734bVUR2Wp1WYbu3GYDjP2LYteANmaymmGkN1YF799tRBr8mNLVfbdJyBquMmX1eSNg1QFXZNbDihJb5WVYSRNMfC2M9zZfzVN9YN8NbSGdzXg8Nu8UDEYTLJFCdX6hZfjDatNuKwKUi4k5QQY4fhqovHR6DHK9T7vYi9AQFv5AiKVSE7pVeQy7Xuus6zv1ZQTa2RDeFQLpsEXvniPKK5jZZQXNGNTXzawmJnXiRnsj8J3gFm4MydM6XeT3xYR3hTotR4Z6a8K7X1fkXw2ej8UPoR9HXDPJA8Xcapn3TRyd4uc88FHDjbtoc6mZ8d9hERdWvuuXJ1HGTxADfNkjzmnDbFYZ9zqyRWv7hMu7rcJnJNuDKvv5iWzKE8zXxCXBFXxTcoCkWhyz6UHtyEiGiLJ1xmV4dN2rct9NaUAvUZnX61h6xRny9NqKSM9EyvMMdqZWPCGa2JcZojFi5CPWmgwXvMnTDFZ1UfzVXsxjvB5e5tSh84b9k6Ay96SQ2DvDcUD3BGcTCUMQShaxUydSYS3T91J4qhaqZFaXQqe7dXk4XMEwHreTWwRcsnL4pTXtDcCVSfVhZ7GCyC3HEV5Hwb1KGbfhgWED2XD12R6UaDdgnDxjBj9FQ3sBHTFaH1PJwV1MC2ovFDoZJundrVb4hhyVD9GTsw9bmSHUdiB7S8mB`
  - Live unspent main box id `9214b56aec284b3356e7901c8d8608b89d3122639bc8eef08f9d4c63f3558820`
  - value `1,000,000,000` nanoERG; tokens `(singleton 0a9a…, 1)`, `(hodlCOMET10 2e59…, 20,675,038,144)`, `(COMET 0cd8…, 333,439,390)`; `R4=21,000,000,000`, `R5=1`, `R6=1`, `R7=30`, `R8=100`; 1,225-byte ErgoTree.
- hodlCOMET10 token `2e59555f055c1341e64d51267a381f6dbbe572cb725cfc471b35e84bbc258b75`; COMET token `0cd8c9f416e5b1ca9f986a7f10a84191dfb85941619e49e53c0dc30ebf83324b`.
- hodlUSD3 bank `2Jz7WkUqr12yMoXa3M6MsGp5LvYsfyArvaQpN3QAvK4Y1C51TX4iUqTJdArMo1FWrK3hyYZ6evmEJbEDxF8fhDaSbDbY3aZimJcHyPWxXhDEEbpVdwzthxETMAchCDBbnCFMABvVNUgSPtJCwJmMU6EGRzDBvamsGzE3cNvWpnw5fXs74HPgLy7DA8waVKvCKxY8RHMbwvyPHdg4A5QB4PS8A55hFr31TznDsr5pq5v981fjGY4ENy4geM5QhJUgEHFLwU7JxDEruv2pQjpPSQhbe9Dc18vYqoBuoEbEiENEa2h2UhxguHHHh7LaLWAv3xm1V4C3DYBmWoRXmxXqLUAQJQ4HkMr8znRdAwAwfTeKdQZwbfepKXQ8sA5NKkU5XJirqXqKCZYjFv7J7SUQ9QYU1AiSzb9S32DX8W72SY1H4etdootMNdg3PoTUpTopoLz3p5CG8RPR9Z9MPBnKGqTAb8QH81XttEyDbTDL1u5PT4RfRwU9iczvxb3YmUEAqQKFcy7rhCssqjVq2VAX5jChd2AaoVeiL86szoxsBWNR47VTumo7NnVmsqPJixJVPJQ6xWqix18bLh7P65XZmP9R7LEW2ksDGMubJqNzuxQX4kyjqxxLwHHpvmbye6ueQMoFGJ6nyUwEeykVgaANE75CeVVzRyFbnnHPxnx31Cf6f6tTR9LTDFgXbEhsqqk4f29HQu9LxtafpGb8n2WpKyv7MqEsGmmD53FcC2vUueuANBqAkvuRXxjYJ2tAghcZGjxrGafZYPXxC`
  - live box `205075ab2764179ba60549e24db0d5adcb6227988cfd3d489c3702090f4bc3db`, value 1,000,000,000 nanoERG, tokens `(singleton 722d…, 1)`, `(hodlUSD3 b2ea…, 1,999,999,999,964,731)`, `(USD 6dc0…, 60,724; decimals 2)`; `R4=2,000,000,000,000,000`, `R5=100`, `R6=100`, `R7=3`, `R8=30`; USD token description `"Biggest shitcoin of all"` and no live market quote found (nominal only).
- Explorer: mainnet explorer `https://ergexplorer.com/` (Ergo addresses/boxes); API `https://api.ergoplatform.com/api/v1/`.

## Live state and gate (pinned 1,943,443)

- Ergo height `1,943,443` (`/info`), latest block id `121fc6e20adb979b5116bd6f4d5e8de56791ac854dc5e06c3b6541838e14be9a`, block time `2026-12-22T01:38:46Z`; recheck height `1,943,444` shortly after (chain live, ~2 min blocks).
- Shared hodlToken proxy address `Eusy...`: `/boxes/unspent/byAddress` total **0**; `/addresses/Eusy.../balance/confirmed` `nanoErgs=0`, tokens `[]`; total historical txs **392**, latest at height **1,721,890** (`a56eeb59…`, 2026-02-14) — dormant ~221,553 blocks (~308 days).
- Bank box 9214… unspent (`spentTransactionId=null`), same creation height `1,721,888`, same 1,225-byte tree as fixture `bank_tree`.
- hodlERG proxy `aU1...`: 1 unspent dust box (2,000,000 nanoERG, no tokens); hodlERG fee `mCbJ...`: 176.353781479 ERG over 59 boxes; hodlCOMET fee `92w49...`: 2,543,285 COMET + 0.095 ERG over 95 boxes (dev-gated, not unprivileged). Old hodlCOMET10 duplicate token `566e48...` sits in an ordinary wallet box, no bank.
- **No pending proxy box exists.** `./run.sh --dry-run` therefore exits 2 with an explicit ABORT. Only a user creating a pending mint/burn proxy box (or the UI/operator bot) can arm the gate; an unprivileged attacker cannot create it.

## Files

| File | Purpose |
|---|---|
| `run.sh` | Guarded wrapper; default `--dry-run` runs live read-only preflight and aborts if gate absent. `--simulate` and `--negative` run offline exact-tree harnesses. `--broadcast` requires all env gates. |
| `submit.sh` | Explicit broadcast entrypoint requiring `CONFIRM_BROADCAST=YES_EX73`; delegates to `run.sh --broadcast`. |
| `preflight_live.py` | Stdlib-only Ergo explorer read-only preflight: verifies mainnet height, bank box unspent/tokens/registers, proxy unspent box count, and aborts on 0 pending boxes. |
| `ergo_poc/` | Self-contained sbt/Scala appkit 5.0.1 harness (exact deployed ErgoTrees from `poc_data.json`). `Ex73Exploit.scala` supports `simulate`, `negative`, and `live [--broadcast]`; reads `ATTACKER_MNEMONIC` from env only. Vendored fixture resources/Java mock client are under `src/main/resources` and `src/main/java` (not build artifacts). |
| `../evidence/` | Raw Ergo explorer reads, tree byte-equality, signed-fixture/fuzz/negative logs, economics, route/market checks, UNVERIFIED blockers. |

No private key, mnemonic, or key-bearing RPC URL is stored in any file. Build `target/`/`project/target/` caches are not shipped; run `sbt` locally or from a copy.

## Environment variables (names only)

| Env | Purpose |
|---|---|
| `ERGO_API_URL` | Optional explorer API base (default `https://api.ergoplatform.com/api/v1`); public read-only. |
| `ERGO_NODE_URL` | Required for `--broadcast`; local/own Ergo node REST URL (use your own node; no key in files). |
| `ERGO_EXPLORER_URL` | Optional appkit explorer base (default `https://api.ergoplatform.com/api/v1`). |
| `ERGO_NODE_API_KEY` | Optional node API key header for a private node; never write it to a file. |
| `ATTACKER_MNEMONIC` | Required for `--simulate`, `--negative`, and `--broadcast`; read from env only, never written or printed. Must correspond to a fresh Ergo key (no funds needed for the signed PoC; tx fees come from the victim proxy box). |
| `BANK_BOX_ID` | Required for `--broadcast`; must be current unspent hodlCOMET10 bank box (`9214…` while unchanged). |
| `PENDING_BOX_ID` | Required for `--broadcast`; a real unspent pending hodlToken proxy box at `Eusy...` (none exists now). |
| `BUYER_ADDRESS` | Required for `--broadcast`; victim P2PK address encoded in pending box `R4` (must match the pending box's buyer key). |
| `CONFIRM_BROADCAST` | Must be exactly `YES_EX73` together with `--broadcast`. |
| `SBT_BIN` | Optional path to `sbt` (default `sbt` on PATH). |

## Exact commands (copy-pasteable)

```bash
cd execution-campaign/reports/EX-73-phoenix-ergo-hodltoken-proxy/broadcast

# 1) Live read-only preflight (default dry-run; no key). On current state this exits 2:
./run.sh --dry-run
# Expected output includes:
#   Ergo mainnet API=... height=1943443 blockId=121fc6...
#   bankBox=9214b56a... tokens={...} regs={...}
#   proxyAddress=Eusy... unspentBoxes=0 totalProxyTxs=392 latestProxyTxHeight=1721890
#   ABORT: no pending hodlToken proxy box at Eusy... (unspent=0)...

# 2) Offline exact-tree proof simulation (no network, no broadcast; key only in env):
export ATTACKER_MNEMONIC="<your fresh Ergo mnemonic locally>"
./run.sh --simulate
# Expected: SIMULATE_MINT_OK txid=88287b8e... outputs=4
#           SIMULATE_BURN_OK txid=04e0f588... outputs=5

# 3) Offline independent negative controls (no network, no broadcast):
./run.sh --negative
# Expected: NEG_OK tampered_mint_bank_reserve_minus1 / tampered_burn_devfee_plus1 /
#           tampered_burn_user_amount_minus1 / direct_proxy_spend_without_buyer_signature rejected
#           NEGATIVE_CONTROLS_COMPLETE

# 4) Only if a genuine pending proxy box exists (live state is NO-GO; do not run now):
export ERGO_NODE_URL="http://127.0.0.1:9053"   # your own Ergo node
export ATTACKER_MNEMONIC="<local only>"
export BANK_BOX_ID="9214b56aec284b3356e7901c8d8608b89d3122639bc8eef08f9d4c63f3558820"
export PENDING_BOX_ID="<live pending proxy box id from preflight>"
export BUYER_ADDRESS="<victim P2PK address from pending box R4>"
export CONFIRM_BROADCAST="YES_EX73"
./submit.sh
```

## Expected output / preflight checks / abort conditions

- `preflight_live.py`: aborts if height < 1,000,000, bank box spent, bank token/register state differs from the pinned singleton, or proxy unspent box count is 0. It prints `GATE PRESENT` and the pending box IDs/tokens when a real pending box exists.
- `Ex73Exploit`: `simulate` requires `ATTACKER_MNEMONIC`; no network; both signed txids must match the fixture-derived transactions. `negative` requires every tampered/unsigned control to be rejected by `Script reduced to false`; any acceptance exits non-zero.
- `live` signs only if bank/pending boxes match expected shapes and pending box holds either COMET (mint branch) xor hodlCOMET10 (burn branch); it aborts if pending box value is too low, bank tokens differ, or both token types are present. `--broadcast` additionally requires `CONFIRM_BROADCAST=YES_EX73` and a preflight pass. No broadcast is ever done by `--simulate`, `--negative`, or default `--dry-run`.

## Private mempool / MEV route

**None exists on Ergo.** Ergo has no Flashbots/MEV-Blocker/builder RPC; transactions propagate over the public P2P mempool/peer gossip (and local node mempool). Mitigation: run your own Ergo node/peer, poll the mempool/UTXO set for the victim's pending proxy box and `a56eeb`-style operator/refund tx, and submit the spend immediately to connected peers. Because the exploit transaction is unprivileged and unsigned until submission, a competing searcher or the operator bot/refund can consume the pending box first; there is no private inclusion guarantee. No copycat edge exists for a dormant chain (last proxy tx 2026-02-14) and no live pending box exists, so there is nothing to front-run now.

## Cross-chain funding / repatriation (ETH treasury)

- **ETH → Ergo (ERG gas + optional token purchase):** no canonical Ethereum↔Ergo bridge route verified live in this pass; **UNVERIFIED**. Practical fallback: CEX supporting ETH and ERG withdrawals on the Ergo network (KYC/withdrawal minimum; ERG gas is ~0.001–0.01 ERG dust for this tx), or a bridge aggregator route via Cardano/Bitcoin if live (Rosen Bridge is Ergo-centric; direct ETH support/quote not verified). Because attacker-owned capital is **0** in both signed PoCs (victim proxy box funds the miner/operator outputs; attacker receives 1,000,000 nanoERG change + stolen tokens), funding is needed only if the attacker chooses to buy/sell tokens, not to pay the exploit's own fee.
- **Ergo → ETH (repatriate stolen COMET):** COMET has a live DefiLlama price quote `$1.8754e-7` (`confidence 0.9`, 2026-12-22T01:38:40Z) but no verified ETH bridge/market depth or CEX listing; a DEX swap COMET→ERG on Ergo (ErgoDEX/Spectrum/Ergo AMM pool depth **UNVERIFIED**) then ERG→ETH bridge/CEX is required. At live price a 10M COMET pending box is only ~**$1.88** gross; even if withdrawable, cross-chain/CEX fixed costs and unverified DEX depth make repatriation uneconomic. **UNVERIFIED:** exact ErgoDEX COMET pool depth, Rosen/BTC/Cardano route quote, CEX listing/withdrawal terms.
- **Gas-token acquisition:** ERG is native on Ergo and not required from the attacker in the signed PoC; for a live broadcast from your own node you only need peer connectivity (the tx's miner-fee output comes from the victim box). If you want to buy COMET/USD3 for a test, use ERG on Ergo DEX; quote/route UNVERIFIED.

## Rollback / exit plan if a tx lands but later step fails

1. **Pending box spotted but tx not broadcast/landed:** do nothing; the operator bot or buyer refund will consume the box. No capital lost.
2. **Mint-branch tx lands:** attacker change output already holds `X-1` COMET + 1,000,000 nanoERG; victim has 1 hodlCOMET10 unit; bank reserve increased by 1 COMET. Nothing further needed; sell/transfer COMET (exit liquidity UNVERIFIED).
3. **Burn-branch tx lands:** attacker change output already holds `userAmount` COMET + 1,000,000 nanoERG; victim received fake token (id = bank input box id) and fee contract received devFee. Nothing further needed; bank state permanently changed.
4. **Tx fails/reverts:** pending proxy box remains unspent; retry or abandon. The signed tx is invalid once bank box id changes; rebuild against the new bank box (script refuses if bank box id/state differs). No attacker principal was at risk in the signed PoC (only your node/time).
5. **Worst-case loss:** if you use your own funded key/node, loss is node/network cost only (~0); any attempt to acquire COMET/ERG for exit or bridge fees risks **bridge/CEX/swap costs** which dominate the ~$1.88 per-10M-COMET gross. Do not bridge value for this NO-GO.
