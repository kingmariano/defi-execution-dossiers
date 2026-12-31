# EX-293 Sudo Inu — fake LSSVMPair + SCALED rewardDebt exploit (Ethereum mainnet, chain id 1)

**Verdict: NO-GO (`no_go`).** The bug is live at Ethereum block **26739841** (2026-12-30T01:28:35Z):
SudoInuLP sell `0x8B6c5715…A9` accepts a fake LSSVMPair contract via public
`onOwnershipTransfer` and mints 1:1 SudoInuLP against the caller's ETH balance; SnackShack
`0x32E9BB1E…49f` SCALED pool 4 computes a fresh user's `rewardDebt` with a 1x multiplier but
immediately harvests at ~10x, letting a fresh fake pair claim nearly the entire MasterChef SNACK
balance. At fresh block a fork test with 1.70 ETH mints/LP/harvests **15,066,811,183.704 SNACK** and
swaps to **0.0002070608 WETH**; with the Balancer V2 zero-fee flashloan the same path returns profit
**0.00020706 WETH ~ $0.319 gross**.

**Why NO-GO:** net after ~$0.193 Ethereum gas is **~$0.125**, far below $5. The absolute lifetime
exit liquidity of both accessible SNACK pools is only **0.00307172 WETH = $4.729** at the pinned
ETH price even with infinite SNACK and zero gas (Uniswap V3 SNACK/WETH 1% pool has zero active
liquidity and returns 0 WETH in a fork swap; Sushi pair is dust). Emissions are 189.1M SNACK/day,
worth <$0.005/day at current reserves, and daily gas exceeds that; cumulative value never reaches
$5 (also capped below $5 by reserves at ETH ~$1540).

**NEVER broadcast from this repo. No keys/mnemonics are stored in any file.**
Dry-run is default and needs no key (uses `SIMULATOR` via `vm.prank`). Live broadcast requires
`--broadcast`, `CONFIRM_BROADCAST=YES`, `CONFIRM_NO_GO_OVERRIDE=YES`, and `PRIVATE_KEY` from env.

## Addresses (Ethereum mainnet chain id 1, verified at block 26739841)

| Role | Address / value |
|---|---|
| SnackShack MasterChef (pool 4 SCALED) | `0x32E9BB1E0E03fdaC8131De202Be2f55AceDB349f` (codehash `0x7dd1e0ba…2b939`) |
| SudoInuLP sell-wall | `0x8B6c5715a7C97E7ADf6a605351dDbd299F4EADA9` (codehash `0xe44d61dd…d1a5ae`) |
| Sell controller | `0x9734059E17dFBa0bF071D26d063960c977E21565` (codehash `0xf30dd3bc…e7f25`) |
| SNACK token | `0x93b743Fb12a2677adB13093f8eA8464A436DA008` (codehash `0x12192327…f16686`) |
| Balancer V2 Vault (0-fee WETH flashloan) | `0xBA12222222228d8Ba445958a75a0704d566BF2C8` (WETH balance 1215.5008 WETH, fee 0) |
| WETH | `0xC02aaA39b223FE8D0A0e5C4F27eAD9083C756Cc2` |
| SNACK/WETH Uni V2 pair (t0 SNACK, t1 WETH) | `0xe9E3803B70037BA6606F91b1be3065665D58E57E` |
| XMON/SNACK Uni V2 pair (t0 XMON, t1 SNACK) | `0x6cca892667b10EebcE01e9302348EFAdEf51326C` |
| XMON/WETH Uni V2 pair (t0 XMON, t1 WETH) | `0x4bacAaAbe3e96959ddf3269D3092D5cea88fEFe9` |
| XMON | `0x3aaDA3e213aBf8529606924d8D1c55CbDc70Bf74` |
| SudoInu NFT | `0xA78c124B4F7368adDE6a74D32eD9C369fe016F20` |

Explorer links: `https://etherscan.io/address/0x32E9BB1E0E03fdaC8131De202Be2f55AceDB349f`,
`https://etherscan.io/address/0x8B6c5715a7C97E7ADf6a605351dDbd299F4EADA9`.

## Files

| File | Purpose |
|---|---|
| `script/Exploit.s.sol` | `SudoInuFlashAttack` (Balancer zero-fee WETH flashloan + fake pair mint + SnackShack deposit/harvest + SNACK swaps + repayment/profit transfer) and guarded `Exploit` Foundry script with preflight checks. |
| `run.sh` | Guarded launcher (default dry-run; broadcast requires explicit confirm + NO-GO override + key). |
| `submit.sh` | Alias for `run.sh`. |
| `unsigned_txs.json` | Unsigned deployment initcode + `start(1.70 ether, 8600)` calldata template. |
| `foundry.toml` | Foundry config. |
| `lib/forge-std/` | Vendored script library (not listed in `verdict.json.files`). |

## Exact commands

```bash
export RPC_URL=<your Ethereum archive RPC>          # env only; no key in files
# Dry-run at pinned block 26739841 (no key; simulates from SIMULATOR):
./run.sh --dry-run 26739841

# Live broadcast (NOT recommended; NO-GO package) via private mempool:
export RPC_URL=REDACTED            # Flashbots Protect (or https://rpc.mevblocker.io)
export CONFIRM_BROADCAST=YES
export CONFIRM_NO_GO_OVERRIDE=YES
export PRIVATE_KEY=...                              # read from env only; never commit
./run.sh --broadcast
```

Expected dry-run output (see `evidence/broadcast_dryrun.log`):
```
Preflight OK: chain=1 MC_SNACK=22232611085952735446045133 Vault_WETH=1215120474843396731528 flashFee=0
DRYRUN_PROFIT_WETH 207060824531375
MC_SNACK_LEFT 54300974551400433847505628
```

## Preflight checks and abort conditions

`run.sh` and `Exploit.s.sol` abort unless:
- RPC chain id == 1; SnackShack / SudoInuLP / SNACK / sell controller codehashes match pinned values.
- MasterChef SNACK balance > 0 (not already drained); Balancer flashloan fee == 0 bps; Vault WETH
  balance >= 1.70 WETH; all three pair reserves non-zero; token orders as pinned.
- After deposit, `pendingSnacks <= MC SNACK balance` (otherwise `ABORT: pending exceeds MC SNACK
  balance; reduce FLASH_WETH`) — expected if state moved sharply; whole Balancer tx reverts atomically.
- Broadcast only: `CONFIRM_BROADCAST=YES`, `CONFIRM_NO_GO_OVERRIDE=YES`, `PRIVATE_KEY` from env.

## Attack sequence (atomic in one transaction)

1. Balancer V2 Vault `flashLoan` sends 1.70 WETH (fee 0). Contract unwraps WETH to ETH.
2. Calls `SudoInuLP_sell.onOwnershipTransfer(address(this))` while holding 1.70 ETH; the wrapper
   trusts the fake pair's `nft/factory/poolType/bondingCurve` views and mints 1.70e18 unbacked LP.
3. Wraps ETH back to WETH for repayment; approves the sell controller for the fake pair.
4. `massUpdatePools(0..5)` mints 15.121B SNACK to MasterChef (SCALED pools mint 10x).
5. `deposit(4, 1.70e18, this, abi.encode([this]))` burns/transfers LP via the controller;
   `harvest(4, this)` pays 15,066,811,183.70 SNACK (~10x historical acc vs 1x rewardDebt).
6. Splits SNACK 86% to SNACK/WETH pair and 14% through XMON/SNACK → XMON/WETH; receives
   0.0002070608 WETH; repays 1.70 WETH to Vault; sends profit WETH to sender.

## Private mempool / ordering

Ethereum mainnet: use **Flashbots Protect** (`REDACTED`) or **MEV Blocker**
(`https://rpc.mevblocker.io`); equivalent command:
`forge script script/Exploit.s.sol:Exploit --rpc-url "$RPC_URL" --broadcast --slow -vv`
with `RPC_URL` set to the private endpoint. Do not broadcast via a public mempool. The exploit is
permissionless and anyone seeing the deposit/harvest calldata can copy it with a fresh fake pair;
private submission avoids mempool front-running. Failure reverts the entire flashloan atomically;
worst-case loss is gas (~0.000126 ETH ≈ $0.19 at pinned base fee).

## Cross-chain funding and repatriation (ETH treasury)

- **ETH → target chain:** not required — Ethereum mainnet (chain id 1) is the treasury chain.
- **Target chain → ETH:** not required — profit is WETH on mainnet, unwrap to native ETH via WETH
  `withdraw`; no bridge, no bridge time/minimum, only Ethereum gas and internal DEX slippage.
- **Gas token:** native ETH on mainnet; ~0.000126 ETH at pinned base fee (49.28M wei).

## Rollback / exit plan

- Every step is inside one transaction; if any preflight/harvest/swap/repayment check fails the
  whole transaction reverts (flashloan included) and only gas is lost.
- If `pendingSnacks > MC balance` (state changed/oversized deposit), reduce `FLASH_WETH` (e.g.,
  1.60 or 1.50) after re-running dry-run; the contract aborts before harvest.
- If a copycat drains MC SNACK first, preflight `MC SNACK balance > 0` aborts; do not retry.
- NO-GO: do not broadcast unless you intentionally accept the ~$0.13 net and the fact that gross
  value is <$5.
