# EX-06 — DxSale legacy locker — BSC broadcast package

**Verdict: NO-GO (category `no_go`).** The bug is live and permissionless, but the
current live state only yields dust: optimized net is about **+$0.022** at the
pinned state (gross $0.085 before gas, gas ~$0.063 at 0.05 gwei and BNB $440.96);
the reference dossier size yields +$0.017. Do not waste gas on this as an economic
action. This guarded package is complete for reproducibility and review. No keys
or key-bearing RPC URLs are stored in this folder.

## Files

| File | Purpose |
|---|---|
| `script/DxSaleExecutor.s.sol` | Foundry script with `STAGE=1|2|3`; reads `PRIVATE_KEY`, `STAGE`, `BUY_WEI` from env; `vm.startBroadcast()`. |
| `run.sh` | Preflight (chain id 56, code length/hash, `lockFees()==1`, locker LP>0, optional private RPC), dry-run default, `CONFIRM_BROADCAST=YES` + `--broadcast` gate. |
| `submit.sh` | Guarded alternative for `unsigned_tx.json` (stage-1 buy); preflight + dry-run default + same confirmation gate. |
| `unsigned_tx.json` | Unsigned stage-1 swap tx template (chainId 56, router, value 0.00002 BNB, calldata; sample attacker address). |
| `foundry.toml` | Foundry config for the script (solc 0.8.24, via_ir). |

## Addresses / pin

- Chain: BSC mainnet, chain id **56**
- Legacy locker `DxLockLPDep`: `0xEb3a9C56d963b971d320f889bE2fb8B59853e449` (5131 bytes; runtime hash `0x9235c7867cce162f46c25b8f8cca636e89671618d8579a0d615b09d5dac3257a`; `lockFees()==1`; owner `0xC4574DDEF299e7E563971e200433e592EeaaFA69`)
- Reference dust pair (MysterySister/WBNB Pancake LP): `0xa81ba90dC89269ca30dc8518b525ca0194E24919`; token `0xA135845d026EAd657ADC0B96060a472E77b299b0`; WBNB `0xbb4CdB9CBd36B01bD1cBaEBF2De08d9173bc095c`; router `0x10ED43C718714eb63d5aA57B78B54704E256024E`
- Pinned block: **140736150** (`0x8637696`), hash `0x663d3ebd4a465bd6ded636a4065d2f8ea3f9fdd86d84dd462666cf9a5c6772d1`, timestamp `2026-12-22T00:23:02Z`; gas price `50,000,000 wei` (0.05 gwei); gas limit 80,000,000
- Explorer: `https://bscscan.com/address/0xEb3a9C56d963b971d320f889bE2fb8B59853e449`; tx: `https://bscscan.com/tx/<txhash>`

## Env vars (names only; never commit values)

- `RPC_URL` or `BSC_RPC_URL` — public/archive BSC RPC (default public `https://bsc-dataseed.binance.org`; publicnode used for fork proof)
- `PRIVATE_KEY` — **only** for actual signing/broadcast; never in files; use a throwaway funded key if truly executing
- `STAGE` — `1` (buy), `2` (wait >10 s, add liquidity + createLocker + unlock loop), `3` (wait >10 s, burn + unwrap)
- `BUY_WEI` — stage 1 BNB amount; default in script `20000000000000` (0.00002 BNB, optimized); dossier reference `50000000000000` (0.00005 BNB)
- `CONFIRM_BROADCAST=YES` — required together with `--broadcast`
- `PRIVATE_RPC_URL` — optional private-mempool endpoint (value not committed); `BLOXROUTE_AUTH_HEADER` name if using bloXroute Cloud API
- `TX_JSON` — optional path for `submit.sh` (default `unsigned_tx.json`)

## Exact commands (dry-run default; 3 sequential transactions with >10 s cooldown waits)

```bash
export RPC_URL=https://bsc-dataseed.binance.org
export STAGE=1 BUY_WEI=20000000000000
./run.sh                       # dry-run: forge script without --broadcast
# To broadcast stage 1 only:
# PRIVATE_KEY=... CONFIRM_BROADCAST=YES ./run.sh --broadcast
sleep 15
STAGE=2 ./run.sh               # dry-run stage 2; broadcast only with PRIVATE_KEY + CONFIRM_BROADCAST=YES
sleep 15
STAGE=3 ./run.sh

# Guarded submit.sh for unsigned_tx.json (edit from/data recipient first)
TX_JSON=./unsigned_tx.json ./submit.sh            # preflight + dry-run
# PRIVATE_KEY=... CONFIRM_BROADCAST=YES ./submit.sh --broadcast
```

For the private mempool route, export `PRIVATE_RPC_URL` (see below). Example
private-mempool submission using the bloXroute Cloud API is documented at
`https://docs.bloxroute.com/bsc/submit-transactions/bsc-private-transactions`
(`bsc_private_tx` JSON-RPC with `transaction` raw bytes, `mev_builders:["all"]`,
`Authorization: <BLOXROUTE_AUTH_HEADER>`); the keyless Protect RPC is
`https://bsc.rpc.blxrbdn.com`.

## Expected output (dry-run stage 1 at pin)

- `preflight: chain=56 locker_code_len=5131 locker_code_hash=0x9235...257a lockFees=1 lockerLP=85337224636201014 gasPrice=50000000 stage=1`
- Forge simulation: `swapExactETHForTokensSupportingFeeOnTransferTokens(0,[WBNB,TOKEN],<attacker>,deadline)`, value `20000000000000`, estimated gas ~325k, `SIMULATION COMPLETE. To broadcast ... add --broadcast`.
- Stage 2 expected (buy 0.00002 BNB): `minted_lp=4389174672501275`, `unlock_calls=20`, attacker LP after = 87.78e15 (own 4.389e15 + drained 83.39e15), locker loses ~83.39e15 LP leaving ~1.95e15; gross net before gas `192,840,988,472,940 wei` = `0.000192840988 BNB`.
- Stage 3 expected: `burn_token_out` ~`35749935078076032644` raw token units (token0), `burn_wbnb_out` ~`0.000224 BNB` (224e12 wei, token1), final net ~`+$0.022` after gas; dossier reference buy 0.00005 yields `unlock_calls=8`, `net_profit_wei=146041218540838` before gas (~`+$0.017` after gas).


## Abort conditions (enforced)

1. RPC chain id != 56.
2. Locker code length != 5131 or code hash != `0x9235...257a`.
3. `lockFees() != 1 wei`, pair token orientation changed, locker LP == 0, or pair reserves empty.
4. `STAGE` missing/not 1,2,3 or `BUY_WEI` outside `(0, 0.001 BNB]`.
5. `--broadcast` without `CONFIRM_BROADCAST=YES`, or no `PRIVATE_KEY` for broadcast.
6. Stage 2 with no attacker TOKEN balance (e.g., <10 s cooldown not passed) / insufficient attacker BNB for matching WBNB + 1 wei fee.
7. Stage 3 with no attacker LP.

## Private-mempool / ordering route (BSC EVM)

BSC has a public mempool; do **not** submit the drain sequence to a public RPC if
you care about front-running/copycatting. Exact private routes:

- **bloXroute Protect RPC (keyless family):** `https://bsc.rpc.blxrbdn.com` — set `PRIVATE_RPC_URL`; docs: `https://docs.bloxroute.com/protect-rpcs/bsc-protect-rpc`
- **48 Club Privacy RPC:** `https://rpc.48.club` or `https://privacy.bsc-rpc.com` / personal `https://{prefix}.rpc.48.club` — private routing to 48Club Puissant builder; docs: `https://docs.48.club/privacy-rpc`
- **PancakeSwap MEV Guard:** `https://bscrpc.pancakeswap.finance` (powered by 48Club)
- **bloXroute Cloud API `bsc_private_tx`:** POST raw tx to `https://api.blxrbdn.com` with `Authorization: <BLOXROUTE_AUTH_HEADER>`; `mev_builders:["all"]`
- **Merkle/BlockRazor:** `https://bsc.merkle.io` / `https://rpc.blockrazor.io` (builder proxies)
- Submission command: `PRIVATE_RPC_URL=<url> PRIVATE_KEY=... CONFIRM_BROADCAST=YES STAGE=1 ./run.sh --broadcast` (repeat stages 2/3 after >10 s waits). For `submit.sh`, `cast send ... --rpc-url "$PRIVATE_RPC_URL" --chain 56 --async`.

Copycat analysis: the sequence is public calldata once broadcast; a searcher can
see `createLocker` + `unlockToken` in stage 2 and copy the drain for the same pair
(needs its own tiny LP; could front-run stage 2 and consume locker LP). Private
submission prevents this; with dust economics the risk is below fees anyway.

## ETH treasury routes (for completeness; dust cannot support bridge fees)

- **ETH → BSC:** easiest is Binance CEX: deposit ETH/USDT, withdraw BNB on BEP20 to your address (withdrawal fee ~0.0005 BNB, minutes; requires account/KYC). On-chain fallback: bridge USDC/ETH via Stargate/LayerZero or Celer cBridge to BSC, then swap to BNB/WBNB on PancakeSwap V2 (`0x10ED43C718714eb63d5aA57B78B54704E256024E`); fee ~0.05–0.6% + source/dest gas (~$1–$5), 2–20 min, minimum ~$5–$20. Failure modes: bridge contract pause/liquidity, relayer delay, slippage on BSC route. Gas token BNB is acquired on BSC from the bridged stablecoin via PancakeSwap or CEX withdrawal.
- **BSC → ETH:** unwrap WBNB→BNB, swap dust to USDT on PancakeSwap (needs > gas/dust minimum), bridge USDT/ETH via Stargate/Celer to Ethereum, swap to ETH; or CEX deposit BNB/withdraw ETH. Fee/time/min symmetric (~$1–$5, 2–20 min, min ~$10). **Net repatriable value: $0** — $0.022 gross cannot cover any bridge/CEX minimum. Live bridge quote **UNVERIFIED** (LiFi API returned 429).
