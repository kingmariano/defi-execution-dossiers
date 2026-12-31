# EX-158 — Vingt.io ExchangeIssuanceZeroEx / 0x AllowanceHolder residual drain — Arbitrum & BSC — NO-GO package

> **Verdict: NO-GO (category `no_go`).** Bug is live and fork-reproduced at fresh pins
> Arbitrum **536391669** and BSC **141283292** (same balances as state pins Arb 536381000 /
> BSC 141276100): `ExchangeIssuanceZeroEx` on both chains has `swapTarget = 0x0000000000001fF3684f28c67538d4D072C22734`
> (0x AllowanceHolder) and max ERC20 allowances to it. `redeemExactSetForToken` accepts
> caller-supplied `bytes[] _componentQuotes` and calls `swapTarget.call(_quote)`; a quote
> invoking `AllowanceHolder.exec(operator=helper, token, routerBalance, target=helper, data=...)`
> lets the helper call `AllowanceHolder.transferFrom(token, router, attacker, amount)` under the
> router's ephemeral allowance. Redeeming 1 wei of a SetToken whose checked component differs from
> the stolen token passes `maxAmountSell >= componentAmountSold (0)`. Fork drains every residual:
> Arb `USDC 221492 + WBTC 28 + ARB 122,754,793,083,177,044` = **$0.2480**; BSC
> `USDT 0.749597398690208136 + USDC 0.205360105346901125 + DAI 0.198269414663273290 + WBNB 0.001786893596544581 + ETH 0.000126561532771145 + BTCB 0.000006902349772610`
> = **$2.4994**; combined gross **$2.7474**. All-in net after measured gas, Dex swap fees,
> CEX funding/repatriation fees ~**$2.0748** (or ~$2.53 on-chain before CEX fees) — below
> the $5 threshold. **Do not broadcast.**

## Addresses

| Role | Arbitrum One (42161) | BNB Chain (56) |
|---|---|---|
| New ExchangeIssuanceZeroEx (target) | `0x72A476AB4085228F31562210E9B28D5C21Cb4d2E` | `0x0d098EA275531eB2C4d82773A48C31524e035E3B` |
| codehash | `0xf0af64c7…815c` | `0x34060e7a…925` |
| swapTarget = 0x AllowanceHolder | `0x0000000000001fF3684f28c67538d4D072C22734` | same |
| BasicIssuanceModule | `0xf376D483f363eA4B2A168EF39Fa5c16f3bc4dfA1` | `0x375b7d9Ef167ffCA0fCCF6A3258BeE5b25B64B16` |
| helper | `broadcast/src/VingtDrainer.sol` | same bytecode |

Explorer: https://arbiscan.io/address/0x72A476AB4085228F31562210E9B28D5C21Cb4d2E ·
https://bscscan.com/address/0x0d098EA275531eB2c4d82773A48C31524e035E3B

## Files

- `src/VingtDrainer.sol` — helper `attackArb()` / `attackBsc()`; pulls 1 wei components,
  issues 1 wei SetToken, redeems with AllowanceHolder quote, callback sends stolen tokens to caller.
- `script/EX158Attack.s.sol` — guarded Foundry script (chain 42161 or 56); `DRY_RUN=1` default
  emits `Plan` and returns; broadcast deploys helper, approves components, runs attack.
- `run.sh` — preflight (chain id, router codehash, swapTarget, non-zero residuals), dry-run
  default, broadcast gates (`CONFIRM_BROADCAST`, `ACKNOWLEDGE_NO_GO`, sender component >=1 wei).
- `submit.sh` — wrapper delegating to `run.sh --broadcast`.
- `foundry.toml`, `unsigned_txs.json`, `calldata.txt`.

## Env vars (names only)

```
CHAIN                     # arbitrum | bsc (required)
RPC_URL                   # matching chain RPC
BROADCAST_RPC_URL         # optional private route; defaults to RPC_URL
PRIVATE_KEY               # broadcast only; never dry-run; never commit/paste
CONFIRM_BROADCAST         # must equal YES_I_UNDERSTAND_EX158_NO_GO
ACKNOWLEDGE_NO_GO         # must equal YES_I_UNDERSTAND_SUB5_USD_EX158_NO_GO
```

## Commands

```bash
# Dry-run (default; no key/no broadcast)
export CHAIN=arbitrum RPC_URL="https://arb1.arbitrum.io/rpc"
./run.sh --dry-run
export CHAIN=bsc RPC_URL="https://bsc-rpc.publicnode.com"
./run.sh --dry-run

# Broadcast — NOT RECOMMENDED / NO-GO (repeat per chain/helper deployment; needs component dust)
export PRIVATE_KEY="<key-from-env>"
export CONFIRM_BROADCAST="YES_I_UNDERSTAND_EX158_NO_GO"
export ACKNOWLEDGE_NO_GO="YES_I_UNDERSTAND_SUB5_USD_EX158_NO_GO"
CHAIN=bsc RPC_URL="https://bsc-rpc.publicnode.com" ./run.sh --broadcast
```

## Preflight / abort conditions

1. Wrong `CHAIN`/chain id; missing RPC.
2. Router codehash mismatch or `swapTarget != AllowanceHolder`.
3. All tracked residual balances zero (already drained/swept).
4. Broadcast: missing gate env values, sender lacks native gas or >=1 wei of each component.
5. If owner calls `withdrawTokens` or routers are upgraded, balances drop; preflight aborts.

## Private mempool / ordering

- **Arbitrum**: sequencer orders by arrival time; sequencer feed is public. No canonical
  private mempool; use direct/private sequencer or bloXroute/Merkle if configured; tx is
  atomic and non-victim-dependent. Copycats watching sequencer feed can attempt replay but
  ordering is first-to-sequencer; submit directly to sequencer.
- **BSC**: public validator mempool; no canonical private mempool; use private RPC
  (bloXroute/Merkle/NodeReal private tx) if available, otherwise atomic single tx. A
  copycat can replicate the exact quote and drain residuals first; private submission is
  essential for any live attempt. (NO-GO anyway.)
- **Copycat risk**: high on public mempool because exploit calldata is self-contained.
  Mitigation: atomic single tx per chain + private/direct RPC; no victim action needed.

## Rollback / exit

No state recovery after a drain: router residual balances drop to dust, one-shot per chain.
If helper deployment succeeds but attack reverts, helper can be reused after approving
components; `sweep(token)` rescues output-token dust. Funding/repatriation fallback: sell
drained tokens on deep Uniswap V3/PancakeSwap pools to USDC/USDT, deposit to Binance, sell to
ETH, withdraw ETH on Ethereum; or Across (Arb/Polygon/BSC USDC routes) when amount ≥ min.
