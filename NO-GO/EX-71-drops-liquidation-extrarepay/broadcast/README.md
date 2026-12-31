# EX-71 — Drops NFTLiquidationG1 `extraRepayAmount` seizure — guarded broadcast package

**Verdict context: NO-GO (`no_go`)** — the bug is live and fork-proven, but realizable net is
**~$0.78** (1 USDT borrowed against seized cETH, after ~$0.22 gas) because D1-ETH cash is **8 wei**.
The paper cETH claim is **0.149626622228254040 ETH (~$221.36)** but cannot be redeemed until a
third-party cash inflow arrives; self-supplying cash is circular and yields zero profit minus gas
(negative control in `../evidence/fork_tests_26682631.log`). See `../REPORT.md`.

## What the transaction path does

Ethereum mainnet (chain id 1). `NFTLiquidationG1.liquidateWithSingleRepayFresh` trusts caller-supplied
`cTokenRepay`: a malicious cToken returns `borrowBalanceCurrent=0`, sets `extraRepayAmount=repayAmount`,
and calls the real `D1-ETH.liquidateBorrow{value: 1 wei}(victim, D1-ETH)`. The Comptroller adds
`extraRepayAmount` when computing seized collateral, transferring **401,124,466 cETH** to the attacker
for **1 wei** of real ETH. The proxy guard is bypassed with dummy `D1-USDC`.

Our single-tx `DropsAttackRunner` constructor:
1. deploys `MalTokenDrops` + `MalCTokenDrops` (funded with 1 wei);
2. calls `NFTLiquidationProxy.liquidateWithSingleRepay(VICTIM, D1-USDC, MalCToken, totalRepay-1)`;
3. optionally calls `Comptroller.enterMarkets([D1-ETH])` and `D1-USDT.borrow(1,000,000)` from
   MalCToken (seized cETH is collateral) and transfers the 1 USDT to the EOA owner.

At pin 26682631: victim cETH `422,236,280` -> `1`; attacker cETH `401,124,466`; protocol reserve
`21,111,813`; D1-ETH cash `8 -> 9 wei` (the 1 wei real repay); D1-USDT cash `1,000,000` units (1 USDT).

## Files

- `script/Ex71Drops.s.sol` — Foundry script (`EX71_STAGE=drain|redeem`; `EX71_PREFLIGHT_ONLY=1`
  read-only; `vm.startBroadcast(pk)` only after env key; hardcoded codehash/state guards).
- `test/Ex71Fork.t.sol` — fork dry-run tests at block 26682631: exploit+borrow, negative redeem
  (error 14 no debt / 3 with 1 USDT debt), negative self-supply circular control.
- `run.sh` — guarded launcher: default `--dry-run`; chain-id check; codehash/state preflight;
  fork-sim mode; NO-GO economic guard on broadcast; never prints RPC_URL.
- `submit.sh` — explicit broadcast entrypoint requiring `CONFIRM_BROADCAST=YES_BROADCAST_EX71`.
- `unsigned_tx.json` — unsigned creation tx template (no keys/nonce/signature; zero owner placeholder).
- `foundry.toml` + vendored `lib/forge-std/` (not listed in verdict `files`).

## Addresses and explorer links

| Role | Address | Explorer |
|---|---|---|
| Liquidation proxy (vulnerable caller) | `0x11FF91f17E43C2C5C241850d261CaE5Febb9B439` | https://etherscan.io/address/0x11FF91f17E43C2C5C241850d261CaE5Febb9B439 |
| Proxy implementation `NFTLiquidationG1` | `0x55666407d146e19B0Ca5F618Ee29566C157c5d95` | https://etherscan.io/address/0x55666407d146e19B0Ca5F618Ee29566C157c5d95 |
| Pool 1 Comptroller (Unitroller) | `0xB70FB69a522ed8D4613C4C720F91F93a836EE2f5` | https://etherscan.io/address/0xB70FB69a522ed8D4613C4C720F91F93a836EE2f5 |
| Comptroller impl `ComptrollerG3LiquidationMain` | `0xbE36092d081B25BE69777fA05C51F96fC6D91f23` | https://etherscan.io/address/0xbE36092d081B25BE69777fA05C51F96fC6D91f23 |
| D1-ETH cToken (collateral seized) | `0xD72929e284E8bc2f7458A6302bE961B91bccB339` | https://etherscan.io/address/0xD72929e284E8bc2f7458A6302bE961B91bccB339 |
| D1-USDC dummy collateral | `0x7489c6BaAba57d9a431642b26E034aCD191039f7` | https://etherscan.io/address/0x7489c6BaAba57d9a431642b26E034aCD191039f7 |
| D1-USDT cToken ($1 cash borrow) | `0xb4F88dc4783D7395bBC1B8cE64C66580Cde3c13A` | https://etherscan.io/address/0xb4F88dc4783D7395bBC1B8cE64C66580Cde3c13A |
| USDT token | `0xdAC17F958D2ee523a2206206994597C13D831ec7` | https://etherscan.io/address/0xdAC17F958D2ee523a2206206994597C13D831ec7 |
| Victim borrower | `0xAc9d7336eC3DF01596bD3bF20Ff53ACc66bb4761` | https://etherscan.io/address/0xAc9d7336eC3DF01596bD3bF20Ff53ACc66bb4761 |
| Oracle | `0x79B994AeA4Fd6Dea9b6EE807c2704Fa36219b5f6` | https://etherscan.io/address/0x79B994AeA4Fd6Dea9b6EE807c2704Fa36219b5f6 |

Pool 2–5 same-flaw proxies (checked, no current shortfall borrower with ETH collateral): pool2
`0xfaD844e28b309269bF7D11A7BC6B2ed993175598` (cash 0.0001735 ETH), pool3
`0x17A78cEA1aBAd58A4F6d87DC94A4a748f2965b20` (0.04655 ETH cash, 0 borrowers with cETH),
pool4 `0x6b724474f3DE82FE4D37001bbe7235eEC1dE6035` (`seizeGuardianPaused=true`, 0.7765 ETH),
pool5 `0xAa95c2d1B3F78e86C41b22f3d202D15200a23E23` (1 wei cash, shortfall borrower has 0 cETH).

## Environment variables (names only)

`RPC_URL` (required; chain id must be 1), `PRIVATE_KEY` (required only for `--broadcast`; optional for
dry-run simulation; never stored in files), `FORK_URL` (optional fork-sim RPC; default RPC_URL),
`FORK_BLOCK` (optional; default `26682631`), `EX71_STAGE` (`drain` default or `redeem`),
`EX71_BORROW_USDT` (`0` default or `1000000` = 1 USDT; cannot exceed D1-USDT cash),
`EX71_RUNNER` (required for `redeem`), `EX71_REPAY_USDT` (optional repayment units for `redeem`),
`CONFIRM_BROADCAST=YES_BROADCAST_EX71`,
`EX71_ALLOW_NO_GO=YES_I_UNDERSTAND_NO_GO` (required broadcast override while D1-ETH cash < claim).

Never place a key or key-bearing RPC URL in any file; `.env` is not shipped.

## Exact commands

Run from this `broadcast/` directory:

```bash
# 1) READ-ONLY PREFLIGHT + DRY-RUN (default; no key needed, never broadcasts)
export RPC_URL="https://ethereum-rpc.publicnode.com"   # public read RPC for dry-run only
./run.sh --dry-run --stage drain

# 2) LOCAL FORK SIMULATION at pinned block 26682631 (no signing/broadcast; uses synthetic test ETH)
FORK_URL="https://ethereum-rpc.publicnode.com" FORK_BLOCK=26682631 ./run.sh --fork-sim

# 3) OPTIONAL dry-run forge simulation with sender env key (never --broadcast here)
export PRIVATE_KEY="0x..."   # local only
./run.sh --dry-run --stage drain

# 4) PRIVATE-MEMPOOL BROADCAST (NO-GO override required at current state)
export RPC_URL="REDACTED"     # Flashbots Protect; alternative https://rpc.mevblocker.io
export PRIVATE_KEY="0x..."                     # local only
export CONFIRM_BROADCAST="YES_BROADCAST_EX71"
export EX71_BORROW_USDT=1000000                # best current liquid route: borrow all 1 USDT
export EX71_ALLOW_NO_GO="YES_I_UNDERSTAND_NO_GO"
./run.sh --broadcast --stage drain
# direct equivalent:
# EX71_PREFLIGHT_ONLY=0 EX71_STAGE=drain EX71_BORROW_USDT=1000000 forge script \
#   script/Ex71Drops.s.sol:Ex71Drops --rpc-url "$RPC_URL" --broadcast --slow -vvvv

# 5) LATER REALIZATION ONLY AFTER THIRD-PARTY CASH RAISES D1-ETH getCash >= 149,626,622,228,254,040 wei
export EX71_STAGE="redeem"
export EX71_RUNNER="0x<deployed DropsAttackRunner address from step 4 logs>"
export EX71_REPAY_USDT=1000000                 # if 1 USDT was borrowed; approve is done by the script
./run.sh --broadcast --stage redeem
```

## Expected output

- `./run.sh --dry-run --stage drain` prints chain_id=1, codehashes OK, `victim cETH=422236280`,
  `D1-ETH cash=8 wei`, `seized_claim=149626622228254040 wei`, `D1-USDT cash=1000000 units`,
  `expected_net_now_usd=-0.2213` with `EX71_BORROW_USDT=0` or `+0.7775` with `EX71_BORROW_USDT=1000000`,
  then `EX71 preflight-only OK (no transaction signed or sent)`.
- `./run.sh --fork-sim` runs 3 tests and prints:
  `attacker seized cETH 401124466`, `seized claim ETH wei 149626622228254040`,
  `USDT received units 1000000`, `redeem error code with 1 USDT debt 3`,
  `redeem error code no debt (cash 8 wei) 14`,
  `self-supply final ETH delta wei -321495291` (3/3 pass).
- Broadcast with `EX71_BORROW_USDT=1000000` deploys runner (one tx) and logs runner/malCToken
  addresses, `seized` amount, and 1 USDT balance at the sending EOA. Keep the runner address for
  later `redeem`.

## Abort conditions (hard checks in `run.sh` / script)

- `cast chain-id` != 1; any proxy/impl/comptroller/D1-ETH/D1-USDC codehash mismatch.
- `proxy.extraRepayAmount()!=0`, `isNFTLiquidation()==false`, `seizeGuardianPaused()==true`,
  victim cETH balance `==0`, or D1-USDT borrow cap/cash `EX71_BORROW_USDT > D1-USDT getCash`.
- Broadcast while D1-ETH cash < seized claim requires explicit
  `EX71_ALLOW_NO_GO=YES_I_UNDERSTAND_NO_GO` (default aborts as NO-GO); sender ETH balance must
  exceed 0.001 ETH gas cushion; missing `CONFIRM_BROADCAST=YES_BROADCAST_EX71`.
- `redeem` stage aborts if `EX71_RUNNER` missing/not contract/owner mismatch, or D1-ETH cash < claim,
  or redeem would revert (error 14 no cash / error 3 collateral locked by USDT debt).
- Slippage/revert limits: none needed (no swap in exploit); if any tx reverts, no state change
  except gas. If the exploit tx succeeds but borrowing fails, transaction reverts atomically.

## Private mempool / MEV route (mandatory on Ethereum)

- Preferred: **Flashbots Protect RPC** `REDACTED` (no API key) set as `RPC_URL`;
  alternative **MEV Blocker** `https://rpc.mevblocker.io`. For explicit bundles use
  `eth_sendBundle` to `https://relay.flashbots.net` with target block number.
- Command pattern: `RPC_URL=REDACTED CONFIRM_BROADCAST=YES_BROADCAST_EX71 \
  EX71_BORROW_USDT=1000000 ./run.sh --broadcast --stage drain`.
- Do **not** submit to a public mempool: the exploit is copyable by any searcher targeting the same
  victim; our runner is single-tx (deployment + exploit + borrow atomically), which eliminates the
  multi-tx window, but public mempool still leaks it. A copier racing you merely wastes your gas
  (~$0.22) and can seize the same 401m cETH / 1 USDT before you.
- Rollback/exit: if exploit tx lands, cETH is owned by `malCToken` (owned by runner, owner = your
  EOA). There is no immediate ETH exit at 8 wei cash; hold the claim and call `redeem` only after
  cash arrives (needs repaying 1 USDT if borrowed). If tx reverts, only gas lost.

## Cross-chain funding / repatriation

Ethereum mainnet is the treasury chain: **ETH -> chain route: none** (native ETH; 0 bridge fee,
instant, no minimum; gas token is ETH). **Chain -> ETH route: none needed** — liquid profit is
1 USDT already on Ethereum; optional USDT->WETH/ETH via Uniswap V3 fee100 pool
`0xc7bBeC68d12a0d1830360F8Ec58fA599bA1b0e9b` (0.01%) or fee500 pool
`0x11b815efB8f581194ae79006d24E0d814B7697F6` (0.05%) then `WETH.withdraw`, but gas ~$0.2 exceeds
the ~$0.0001 swap fee benefit on $1. No bridge and no cross-chain fallback needed.

## Recommended action

**Do not broadcast at current state.** Full package is complete and reproducible; only a
third-party D1-ETH cash inflow >= claim (~0.1496266 ETH) changes the realization math, or an
increase in D1-ETH cash / new shortfall BTC/ETH collateral in pool 1 or another unpaused pool with
cash would have to be re-evaluated.
