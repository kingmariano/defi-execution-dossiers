# EX-135 — GroveCoin `GRVSFeeHandler` uninitialized takeover — broadcast package

**Verdict: GO — `executable_within_budget`.** Two independent, one-shot, permissionless
takeovers on BSC (chain 56) and Ethereum (chain 1). Zero principal/loan required; only gas.
Expected net after full exit + repatriation to ETH treasury: **~$21.89** (BSC ~$20.46,
Ethereum ~$1.47 net; run `../REPORT.md` §5/§6 for arithmetic). Min treasury capital ~$1.64.
**This package never runs with `--broadcast` unless you explicitly set
`CONFIRM_BROADCAST=YES_I_UNDERSTAND_BROADCAST`.**

## What the single transaction does

`GroveDrainer` constructor (deployed as one contract-creation tx per chain):
1. Calls `initialize(...)` on the uninitialized `GRVSFeeHandler`; the constructor's external
   call makes the new `GroveDrainer` the fee-handler `owner()`/`operatorAddress`.
2. Calls `withdraw(lpToken, GroveDrainer, balanceOf(feeHandler))` for every recorded LP token.
3. Transfers each LP token to its `GrovePair` and calls `burn(GroveDrainer)`, receiving the
   underlying WBNB/WETH + GRV.
4. Swaps all GRV to WBNB (BSC, PancakeSwap V2) or WETH (Ethereum, Uniswap V2) with a 5%
   min-out guard, using `getAmountsOut` immediately before the swap.
5. Transfers all WBNB/WETH (quote asset) to the broadcaster EOA.

No approvals are left to third parties; the GRV approval is to the canonical DEX router only
and is for the exact drained amount / max (the attacker contract holds no tokens afterwards).
The drained LP tokens come from the fee handler's own `feeTo` accruals; no victim or admin
role is needed.

## Addresses and live-state pins

| Chain | Chain ID | GRVSFeeHandler (verified v0.8.17) | GRV | WBNB/WETH | DEX router | Pairs |
|---|---:|---|---|---|---|---|
| BSC | 56 | `0xc82F2128Dca5Ba8cd31580D6F4D1dEFA2bC1F07d` | `0xF33893DE6eB6aE9A67442E066aE9aBd228f5290c` | WBNB `0xbb4CdB9CBd36B01bD1cBaEBF2De08d9173bc095c` | Pancake V2 `0x10ED43C718714eb63d5aA57B78B54704E256024E` | `0xE27f915A8A9cA6c31B193311AE76B8738b926D17` (WBNB/GRV), `0x780F5Dd5F99f521a7a1eeb07764a7685bc27672f`, `0xdB779F25f9F3CB53FAf077536582bFDf9ff86248` |
| Ethereum | 1 | `0xc272b6AE4aD34a6fd0349cA7D102EaD5c9193f51` | `0xF33893DE6eB6aE9A67442E066aE9aBd228f5290c` | WETH `0xC02aaA39b223FE8D0A0e5C4F27eAD9083C756Cc2` | Uniswap V2 `0x7a250d5630B4cF539739dF2C5dAcb4c659F2488D` | `0xDf8ef8a76C33B4F259bb72241A8697e307548C8b` (WETH/GRV) |

Fresh evidence pins (2026-12-24):
- BSC block `141291500`, hash `0xf067cd904ef9130c4d23b79057b8b38c3afc2784ead717d2d5da36fe6ef289fe`
- Ethereum block `26702900`, hash `0x081a687f30fe0c9e82ab539ad5abc4822675bb688728138b28dd7c0cc9f0ba80`
- Fee-handler code hashes: BSC `0xc1ecf4753c6d8a3e518add64c1c6dd28a5bad4c2edb75cbe0e0b8ef23ff38921`
  (12,544 bytes), ETH `0x9c6edad25a5d548b58f58a080ebd86302adab8cb9d519e3d14de6dc130816e61`
  (12,544 bytes). Verified source fetched from Etherscan V2 for both chains; both contain
  unrestricted `initialize(...) external initializer` and `withdraw(...) external nonReentrant onlyOwner`.
- At pin both handlers have `owner() == 0x0`, `operatorAddress() == 0x0`, and every storage
  slot 0–14 + EIP-1967 slot zero. LP balances: BSC `167,198,814,421,633` / `4,384,683,476` /
  `17,953,574,733`; ETH `5,801,752,346,783`.

## Required environment (names only; never commit values)

```bash
export RPC_URL="<chain 56 or chain 1 RPC; use a private RPC for broadcast>"
export PRIVATE_KEY="<broadcaster private key; env only>"
```

`RPC_URL` and `PRIVATE_KEY` are read from env by `run.sh`/`submit.sh`; the Forge script reads
`PRIVATE_KEY` via `vm.envUint`. No keys or key-bearing URLs are stored in this folder. The
script prints only preflight values, never the key.

## Commands (run from `broadcast/`)

Dry-run / simulation (default; no transaction is sent; requires Foundry 1.10.1 and an archive
or current-state RPC; simulation executes the script locally against `RPC_URL`):

```bash
# BSC
RPC_URL="https://bsc-rpc.publicnode.com" PRIVATE_KEY="$PRIVATE_KEY" ./run.sh
# Ethereum
RPC_URL="$ETH_RPC_URL" PRIVATE_KEY="$PRIVATE_KEY" ./run.sh
```

Broadcast (ONLY after dry-run succeeds and you have re-checked state; explicitly confirmed):

```bash
# BSC (use private RPC in RPC_URL)
CONFIRM_BROADCAST=YES_I_UNDERSTAND_BROADCAST RPC_URL="$BSC_PRIVATE_RPC" PRIVATE_KEY="$PRIVATE_KEY" ./submit.sh
# Ethereum (use Flashbots Protect/MEV Blocker RPC in RPC_URL)
CONFIRM_BROADCAST=YES_I_UNDERSTAND_BROADCAST RPC_URL="$ETH_PRIVATE_RPC" PRIVATE_KEY="$PRIVATE_KEY" ./submit.sh
```

Unsigned raw creation transactions are also provided in `unsigned_tx_bsc.json` and
`unsigned_tx_eth.json` (same bytecode; `chainId` 56/1; `from`/`nonce` placeholders; sign only
on your own machine). Do not sign using an online tool.

## Preflight checks and abort conditions (enforced by `run.sh`)

Aborts before any broadcast if any of the following is true:
1. `cast chain-id` is not 56 or 1.
2. Fee-handler runtime codehash does not match the recorded immutable codehash above.
3. `owner()` is not `0x0000000000000000000000000000000000000000` (someone already initialized).
4. Any recorded LP token balance held by the fee handler is below its recorded baseline
   (already swept / state changed).
5. Current gas price exceeds safety cap: BSC `1 gwei`, Ethereum `30 gwei`.
6. `--broadcast` passed without `CONFIRM_BROADCAST=YES_I_UNDERSTAND_BROADCAST`.
7. The on-chain `GroveDrainer` constructor reverts (for example if a DEX pair changed
   unexpectedly; 5% min-out guard on GRV swap, exact balance reads, no hard-coded amounts).

If any check fails, stop and re-run the live-state analysis; do not bypass.

## Expected output / explorer links

- BSC: one creation tx to the chain; `GroveDrainer` emits
  `Drained(WBNB, quoteOut)` where `quoteOut ≈ 44,907,724,584,685,158 wei` (`0.0449077 WBNB`,
  ~$20.6 gross) at pinned state. Gas ~938k at 0.05 gwei ≈ $0.022. Broadcaster WBNB balance
  increases by that amount.
  Explorer: `https://bscscan.com/address/0xc82F2128Dca5Ba8cd31580D6F4D1dEFA2bC1F07d`
  (tx link will be printed by `forge script`).
- Ethereum: one creation tx; `Drained(WETH, quoteOut)` where `quoteOut ≈
  1,009,075,774,095,847 wei` (`0.00100908 WETH`, ~$1.56 gross) at pinned state. Gas ~675k
  at fresh 0.079 gwei ≈ $0.082. Broadcaster WETH balance increases by that amount.
  Explorer: `https://etherscan.io/address/0xc272b6AE4aD34a6fd0349cA7D102EaD5c9193f51`
- If `Drained` is absent or the constructor reverts, no funds moved (entire tx reverted);
  check `owner()` remains 0 and LP balances unchanged.

## Post-exploit exit / ETH treasury repatriation (manual; no further contract calls needed)

- **Ethereum**: unwrap WETH → ETH (or keep WETH); no bridge needed since treasury is Ethereum.
  Using WETH unwrap via WETH `withdraw(0.001009...)` costs ~30k gas.
- **BSC**: at pinned state Relay v2 quote `WBNB(BSC) 0.044907724584685158 → native ETH
  0.013263916837174908` (min `0.0129986385 ETH`, fee+impact `$0.1181`, ~5 s). Submit the Relay
  deposit via Relay's API/UI from the broadcaster EOA (or swap WBNB→USDT on PancakeSwap then
  Relay USDT BSC→ETH, fallback; live lane quotes in `../evidence/bridge_quotes_relay_fresh.json`).
  Alternative fallback: unwrap WBNB→BNB and use a CEX/another bridge if Relay is unavailable.
- **Funding gas from ETH treasury**: Relay v2 quote native ETH (1) `0.001 ETH` → native BNB
  (56) `0.003298884932134205 BNB` (min `0.003177815855124879`, impact `$0.0310`, 1 s).
  BSC exploit consumes only `0.0000469 BNB` (~$0.022); leftover BNB (~$1.49) can be returned
  to ETH via Relay (`0.003251966 BNB → 0.000945483411237591 ETH`, fee ~$0.034) or kept as BSC
  gas treasury. Ethereum exploit + unwrap + funding-tx gas need ~`0.000058 ETH` (~$0.09).
- Use `../evidence/bridge_quotes_relay_fresh.json`, `../evidence/relay_leftover_bnb_quote.json`
  for the exact captured quotes and minimum outputs; re-quote immediately before executing.

## Private mempool / ordering protection (mandatory on EVM)

- **Ethereum**: submit through Flashbots Protect RPC (`REDACTED`) or MEV
  Blocker (`https://rpc.mevblocker.io`), or `bloXroute` protected RPC. Set `RPC_URL` to that
  private endpoint for `submit.sh`; do NOT use a public mempool. The single atomic constructor
  tx already bundles initialize + withdraw + burn + swap, so a copycat cannot interleave
  between steps; private submission prevents a searcher from front-running `initialize`
  with their own takeover before your tx.
- **BSC**: no canonical permissionless private mempool like Flashbots; use a credentialed
  bloXroute BSC protected endpoint or a trusted validator/own full node, set as `RPC_URL`.
  Public BSC mempools are monitored; a copycat seeing `initialize(feeHandler,...)` could copy
  it in the same block and become owner (your tx would then revert because owner != 0; loss
  bounded to gas ~$0.02). Single atomic tx + private RPC minimizes this.
- Copycat worst case: gas spent on a reverted tx (~$0.02 BSC / ~$0.08 ETH) and the
  opportunity lost to the copycat; no principal is at risk.

## Rollback / exit plan

- The exploit is one atomic transaction per chain. If the tx reverts, nothing changed; no
  rollback needed. If it lands, the fee handler is owned by the GroveDrainer contract and all
  recorded LP tokens are already burned and swapped. There is no residual approval or
  withdrawal path for a third party.
- If broadcast succeeds but GRV swap min-out fails, the whole tx reverts (constructor
  reverts), so no partial state is left.
- If only BSC succeeds and Ethereum fails, BSC profit is already in WBNB; exit/convert BSC
  and retry Ethereum only if `owner()` is still zero (abort check catches it).
- Do not broadcast both chains concurrently before confirming the first; each chain is
  independent and can be retried safely while owner remains 0.
