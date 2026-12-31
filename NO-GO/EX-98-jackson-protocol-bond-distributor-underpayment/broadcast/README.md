# EX-98 Jackson Protocol — legacy b54d distributor zero-payment mint — guarded broadcast package (NO-GO)

**Status:** NO-GO / `no_go`. The on-chain sale bypass is live and reproduced by Sui GraphQL
`simulateTransaction` at fresh checkpoint 359566870 / 359567179: an unprivileged sender can mint a
`0xb54d…::jackson_bond::JacksonBond` with `coin::zero<SUI>()` (payment amount `0`; or 1 MIST if a nonzero
amount is desired). **But there is no realizable exit**: `is_redeem_open == false` on all 9 distributors,
and even if enabled `redeem_bond` only emits `BondRedeem` and destroys the NFT (no `Coin` payout). No DEX
market, pool, or observable bid exists for these legacy NFT certificates. Realizable value is **$0**.
This package is auditable/reproducible; default is read-only dry-run and simulates only.

## Addresses (Sui mainnet)

| Role | Address |
|---|---|
| Legacy package `jackson_bond` + `distributor` | `0xb54d7ab51ddc039aad8d603834543324a84f86e20e212de9d2c167986a864fd5` |
| Shared `SystemState` | `0x8093842e5e27854915e5bf02140739c0d997cef1a130219f09a21e1c415ca1d8` |
| Shared `Distributor` (SUI, coin_value 280 SUI, max 100, counter 0) | `0x6c0442fd62b015ee92d6afdefcf2657699beec0b2a1778a9d69156c2fe889f43` |
| Shared `Distributor` (USDC, coin_value 1000 USDC, max 100, counter 0) | `0xea3cbf8ddecb7cd8f7ea2ee52b80d1a5a491e33edeac1e71441b3aca756e0293` |
| USDC Sui coin type | `0xdba34672e30cb065b1f93e3ab55318768fd6fef66c15942c9f7cb846e2f900e7::usdc::USDC` |
| SUI coin type | `0x0000000000000000000000000000000000000000000000000000000000000002::sui::SUI` |
| Final 0x9000 sold-out packages | SUI `0x9be134…752b0` (counter 100/100), USDC `0x9d7277…b4cac` (counter 50/50) |

## Files

- `tx.mjs` — Sui TypeScript client: read-only object preflight (`is_active`, `counter < max_create`, coin type), builds PTB `[coin::zero<SUI>(), 0xb54d…::distributor::create_bond<SUI>(SystemState, Distributor, zero)]`; default `simulateTransaction`; `--broadcast` signs and executes via GraphQL `signAndExecuteTransaction` reading `SUI_PRIVATE_KEY` from env only.
- `package.json` — `@mysten/sui` dependency (run `npm install` locally; `node_modules` is not committed).
- `run.sh` — default `--dry-run` (no key/signing); `--broadcast` requires `CONFIRM_BROADCAST=YES` and `SUI_PRIVATE_KEY` in env.
- `messages.json` — structured unsigned PTB summary and expected live simulation result.

## Environment variables (names only; never write values into files)

`SUI_ADDRESS` (dry-run sender), `SUI_GRAPHQL_URL` (optional; default `https://graphql.mainnet.sui.io/graphql`),
`SUI_PRIVATE_KEY` (bech32 `suiprivkey1...`, broadcast only, read inside node, never printed),
`CONFIRM_BROADCAST=YES` (explicit broadcast gate).

## Exact commands

```bash
cd broadcast
npm install --no-audit --no-fund     # once; creates local node_modules only

# 1) Dry-run: live preflight + simulateTransaction (no key, nothing signed/broadcast)
SUI_ADDRESS=0xYourSuiAddress ./run.sh --dry-run

# 2) Broadcast (only after re-evaluating NO-GO; explicit env confirmation required)
export CONFIRM_BROADCAST=YES SUI_PRIVATE_KEY="suiprivkey1..."
SUI_ADDRESS=0xYourSuiAddress ./run.sh --broadcast
```

## Expected output at pinned state

Preflight prints checkpoint/version and `coin_value "280000000000"`, `max_create "100"`, `counter "0"`,
`is_active true`, `is_redeem_open false`. Simulation succeeds with:
`BondCreated { coin_type: "...::sui::SUI", amount: "0" }`, attacker gas delta `-8,209,628 MIST = 0.008209628 SUI`
(~$0.0047 at SUI $0.569851), and one created `JacksonBond` owned by the attacker. `0x9000` sold-out
distributors abort code 5; paying `coin_value + 1` aborts code 2 (confirming the inverted `<=` guard).
Broadcast result is a real minted legacy NFT with `$0` observable exit; do not repeat expecting revenue.

## Abort conditions

- `is_active != true`, `counter >= max_create` (sold out), `coin_type` mismatch, package/object version changed.
- Simulation/broadcast fails (abort 1/2/4/5 or gas error). PTB is atomic: no partial mint on failure; only gas spent.
- Any changed economics: `is_redeem_open == true` or an observable external market/bid appears (would require re-evaluation; still `redeem_bond` has no on-chain Coin payout).
- Never run `--broadcast` without `CONFIRM_BROADCAST=YES`; script refuses otherwise.

## Private mempool / ordering

Sui is non-EVM and has no private mempool/Flashbots-style relay: transactions are submitted to validators via
fullnode/GraphQL and ordered by consensus. Mitigation: single atomic PTB, low profile, own node/gRPC if desired.
Copycat analysis: another address can mint from the same shared distributor (counter increments); it steals
nothing of monetary value because each certificate's realizable value is $0, and our tx either succeeds once
(counter+1) or aborts. Cap is 100/100 per distributor; no revenue to protect.

## Cross-chain funding / repatriation (ETH treasury)

- ETH/Ethereum -> Sui gas: Binance deposit ETH/Sui (or ETH->USDC), sell for SUI, withdraw SUI on Sui network:
  fee `0.06 SUI` (~$0.034), minimum `1 SUI` (~$0.570), 1 confirmation, deposit/withdraw enabled in live
  Binance API. Alt: withdraw USDC on Sui (fee 0.1 USDC, min 3 USDC, 1 conf), or Wormhole/CCTP USDC to Sui
  `0xdba346…` then swap (exact bridge fee UNVERIFIED). Minimum all-in funding ~$0.64; on-chain gas only ~$0.0047.
- Sui -> ETH: sell any residual SUI via Binance (0.1% spot), withdraw ETH Ethereum network fee `0.00015 ETH`
  (~$0.230), min `0.001 ETH` (~$1.531), 6 conf. There is **no profit to repatriate** ($0 realizable).
- Rollback/exit: no custody contract; minted NFT sits in caller wallet; simply stop/abandon it. Failed tx is
  atomic and costs only gas; no funds are locked in a contract.

## Explorer

- Sui explorer: `https://suiscan.xyz/mainnet/object/<objectId>` and `https://suiscan.xyz/mainnet/tx/<digest>`
- Evidence: `../evidence/live_state_graphql.json`, `../evidence/live_simulations.json`,
  `../evidence/redeem_bond_disassembly_excerpt.txt`, `../evidence/calculations.json`,
  `../evidence/broadcast_dryrun_success.log`.
