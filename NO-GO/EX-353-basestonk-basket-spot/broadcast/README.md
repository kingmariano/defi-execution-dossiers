# EX-353 — BaseStonk FOMOO basket spot-manipulation exploit (Base 8453)

**Status: NO-GO (max extractable ~$0.30 gross, all-in net ~$0.23 < $5 threshold).**
This is a complete, guarded, reproducible execution package for auditability. Default mode is
dry-run/simulation; broadcast requires explicit `CONFIRM_BROADCAST=YES`.

## Addresses (Base mainnet, chain id 8453)

| Role | Address |
|---|---|
| FOMOO HolderRewards (target, V6) | `0xE7aF87fcc2bd6f6a41eA2Db7E66778C10e6287aA` |
| WETH (rewardToken) | `0x4200000000000000000000000000000000000006` |
| MIGGLES (slot 0 token) | `0xB1a03EdA10342529bBF8EB700a06C60441fEf25d` |
| Uniswap V2 pair WETH/MIGGLES | `0x17A3Ad8c74c4947005aFEDa9965305ae2EB2518a` |
| Morpho Blue (zero-fee WETH flashloan) | `0xBBBBBbbBBb9cC5e90e3b3Af64bdAF62C37EEFFCb` |
| ConvertPricing linked library | `0x0d4d35f12c39c61308b550360124a4e94598e516` |
| RoutedQuoteGate | `0x27538A4F1E3f7BF9d6Fa4A56d7156c67Dc843176` |
| Across V3 SpokePool (Base exit) | `0x09aea4b2242abC8bb4BB78D537A67a245A7bEC64` |

Pinned state: Base block **77058887**, hash
`0xf3fd60c51b99ec93aa12a6bb40799d5fa757267d57eca65427395b8c10395072`, timestamp
`2026-12-30T03:42:33Z` (`1798602153`). At pin: FOMOO rewards holds `195090901688071` wei WETH
(`fillableFor(0)` equal to full balance); MIGGLES/WETH pair reserves
`87206323662512299020 / 114435390206021529009224124`; ETH/USD Chainlink `$1542.85486348`.

## What the script does

`ExploitScript` (`script/Exploit.s.sol`, using `src/BaseStonkExploit.sol`):

1. Deploys `BaseStonkExploit` from your key (sender becomes owner).
2. Calls `attack()`: Morpho Blue `flashLoan(WETH, 2000 ether, "")` (verified 0 fee on fork;
   Morpho holds 93,931.3057 WETH at pin).
3. In `onMorphoFlashLoan`: buys 30 MIGGLES on the V2 pair with borrowed WETH, approves
   FOMOO rewards, donates the remaining ~2000 WETH directly to the pair (reserves unchanged),
   calls `fillBasket(0, fillableFor(0), [],[],0,0)` which pays `195090901688071` wei WETH, then
   `pair.skim(address(this))` recovers the donation.
4. Repays 2000 WETH to Morpho (fee 0), unwraps residual WETH to ETH, sends ETH + leftover
   ~19.3572 MIGGLES to owner.

Expected fork result (Base block 77058887):
- payout: `195090901688071` wei WETH; `mig_required`: `10642776722011033734` wei; `mig_left`:
  `19357223161065036561` wei; `wethProfit` = `172160385361317` wei WETH (after flashloan repay).
- Gross value ~$0.3010; optimal exact-out net before gas ~$0.2884; all-in net after gas and
  Across fee ~$0.232 (<< $5). **No broadcast recommended.**

## Environment variables (names only; never commit values)

```bash
export RPC_URL="https://mainnet.base.org"   # or any Base 8453 RPC; no key-bearing URL in files
export PRIVATE_KEY="..."                    # only in your local shell; never in files/commands
```

## Commands

### 1) Dry-run / simulation (default; does not send transactions)

```bash
cd execution-campaign/reports/EX-353-basestonk-basket-spot/broadcast
./run.sh
```

This checks chain id 8453 and runs `forge script` without `--broadcast` at fork block 77058887.
If `PRIVATE_KEY` is unset it generates a throwaway ephemeral key in-process and only simulates.
Expected output: `Done(... payout: 195090901688071, wethProfit: 172160385361317,
migglesLeft: 19357223165065036561 ...)`, total estimated gas 2,378,119, max-fee cost
0.0000255997375993 ETH.

### 2) Broadcast (only after explicit review; NOT RECOMMENDED)

```bash
CONFIRM_BROADCAST=YES ./submit.sh
```

`submit.sh` refuses unless `CONFIRM_BROADCAST=YES`, `RPC_URL`, `PRIVATE_KEY` are set and the RPC
chain id is 8453. It never passes the key on the command line; `Exploit.s.sol` reads
`PRIVATE_KEY` from env via `vm.envUint`.

## Preflight / abort conditions

- `block.chainid == 8453` in shell and Solidity.
- `fillableFor(0) > 0` (if another actor already filled slot, tx reverts atomically and only gas
  is lost).
- pair `token0() == WETH`, `token1() == MIGGLES`; getReserves returns nonzero.
- post-`skim` WETH balance `> 2000 ether` (net profit after repayment) else revert.
- The helper is `owner`-gated (`attack()` only callable by deployer); `onMorphoFlashLoan` only
  callable by Morpho.
- Worst-case loss with this atomic package: gas only (~$0.02–0.04). Do NOT use the separate
  non-flashloan "send 2000 WETH to pair" path unless fully atomic; a stuck donation would be
  sweepable by anyone (`skim`).

## Private mempool / ordering

Base is an OP Stack chain whose sequencer has no public mempool; normal RPC submissions go
directly to the sequencer. Flashbots Protect is Ethereum-mainnet only. For private submission
use your own/direct Base sequencer RPC or a private Base endpoint (e.g. bloXroute Protect Base
if you have credentials), never a public RPC if copycats matter. The exploit is single-tx atomic:
a copycat cannot interrupt the Morpho flashloan/fill/skim sequence once included, but can copy
the calldata and race if it sees the pending tx; atomic revert on changed state bounds loss.

## Rollback / exit plan

The deployment tx is harmless (helper owner-only, no funds). If `attack()` reverts, no token or
WETH is moved (single atomic transaction; Morpho flashloan reverts with it). If deployment
succeeds but attack conditions changed, simply do not call `attack()`; helper holds zero funds.
To recover any accidental tokens sent to the helper, only owner can call `attack()`, which
forwards ETH + MIGGLES to owner; no other rescue function exists.

## Explorer links

- Target: https://basescan.org/address/0xE7aF87fcc2bd6f6a41eA2Db7E66778C10e6287aA
- Morpho: https://basescan.org/address/0xBBBBBbbBBb9cC5e90e3b3Af64bdAF62C37EEFFCb
- Pair: https://basescan.org/address/0x17A3Ad8c74c4947005aFEDa9965305ae2EB2518a

## Evidence

See `../evidence/` (`fork_poc_run.log`, `live_state_raw.json`, `calculations.json`,
`dossier_reconciliation.md`, `bridge_routes_raw.json`, `siblings_summary.json`).
