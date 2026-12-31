# EX-50 broadcast package — BaseVol Under101 fresh-controller redeem (Base)

> **Verdict: NO-GO (category `no_go`).** The WAEP/fresh-controller fee-bypass code
> path still exists in live facets, and a historical fork at block 47,000,000
> reproduces it, but at live block 73,544,000 the Under101 vault settlement is frozen
> at epoch 359 (2026-06-26): `onRoundSettled` is keeper-only and **reverts even for
> the keeper** with `StrategyLiquidityRequestFailed: Withdraw from ClearingHouse failed`.
> The only value is holder-only fee avoidance on existing shares (24.66 USDC on one
> holder, 740.86 USDC on the owner Safe; not attacker-extractable). Calling
> `requestRedeem` burns shares into an unprocessable request. **Do not broadcast.**

## Addresses (Base mainnet, chain ID 8453)

| Role | Address |
|---|---|
| Under101 Genesis Vault diamond | `0x82b394c5d4eaC1b9755Eb33bF70AD6D08B2d59f4` |
| VaultCoreFacet (live, verified) | `0x34d0639958d6ba009f6C870A2BC7c94217045E45` |
| SettlementFacet (live, verified) | `0x31B2BF6215Cd0bf4764B64dc6ECf87c3392861d8` |
| USDC | `0x833589fCD6eDb6E08f4c7C32D4f71b54bdA02913` |
| Strategy (Under101) | `0x0033AC4970eE02a5085Cfe4801cB28438b9F8735` |
| ClearingHouse | `0xa57c9bD31d58b487A2934A4b74C00BA7Ae89646C` |
| BaseVolManager (Under101 BVM) | `0xe912575a6d93ed0cEc00f8966B6F8366e603CdB8` |
| Keeper EOA | `0x38B3Ed1018AEf0590D0fBf54a2fe3C2c78F99e5a` |
| Owner Safe (largest holder 12,645.18 shares) | `0xfc48F475E7296c9e645311B85F8F2bcb64BD8fbd` |
| PoC holder (1,000 shares, WAEP 1.0) | `0x2Dd22Fe17994341a2021442B293CF3bEc2b7C12a` |
| BaseVol Core / epoch source | `0x5B2eA3A959b525f95F80F29C0C52Cd9cC925DB74` |

Explorer links:
- Vault: https://basescan.org/address/0x82b394c5d4eaC1b9755Eb33bF70AD6D08B2d59f4
- SettlementFacet: https://basescan.org/address/0x31B2BF6215Cd0bf4764B64dc6ECf87c3392861d8
- ClearingHouse: https://basescan.org/address/0xa57c9bD31d58b487A2934A4b74C00BA7Ae89646C
- Strategy: https://basescan.org/address/0x0033AC4970eE02a5085Cfe4801cB28438b9F8735

## Files

- `script/EX50RequestRedeem.s.sol` — no-dependency Foundry script; reads
  `OWNER_ADDRESS`, `FRESH_CONTROLLER`, optional `SHARES`, `PRIVATE_KEY`, `DRY_RUN`.
  Dry-run (`DRY_RUN=1`) impersonates owner on a local fork and calls `requestRedeem`;
  broadcast mode uses `vm.startBroadcast(pk)`.
- `run.sh` — preflight + chain-id check + codehash check + settlement-frozen check +
  dry-run default; `--broadcast` requires `CONFIRM_BROADCAST=YES_I_UNDERSTAND` and,
  when frozen, `ACKNOWLEDGE_NO_GO=YES_I_UNDERSTAND_SETTLEMENT_FROZEN`.
- `submit.sh` — wrapper delegating to `run.sh --broadcast` with identical gates.
- `tx.json` — unsigned example `requestRedeem(1000000000, 0x...bEEF, 0x2Dd22...)`
  calldata; `calldata.txt` human-readable.
- `foundry.toml` — solc 0.8.24, cancun, via_ir.

## Environment variables (names only)

```
RPC_URL              # required Base mainnet read RPC (chain id 8453)
OWNER_ADDRESS        # required share owner (or approved operator broadcast key holder)
FRESH_CONTROLLER     # required fresh address != OWNER_ADDRESS (never deposited)
SHARES               # optional, default owner's full share balance (raw 6-dec units)
PRIVATE_KEY          # broadcast only (never dry-run); never commit or paste
BROADCAST_RPC_URL    # optional, default https://mainnet.base.org (Base sequencer)
CONFIRM_BROADCAST    # must equal YES_I_UNDERSTAND for --broadcast
ACKNOWLEDGE_NO_GO    # must equal YES_I_UNDERSTAND_SETTLEMENT_FROZEN when frozen
```

No key or key-bearing URL is stored in this package. Load secrets locally with
`set -a; . ./.env; set +a` and override `RPC_URL` with a full Base read RPC.

## Exact commands

From this `broadcast/` directory:

```bash
# 1. Dry-run (default; no broadcast; no PRIVATE_KEY)
export RPC_URL="<base-mainnet-rpc>"
export OWNER_ADDRESS="0x2Dd22Fe17994341a2021442B293CF3bEc2b7C12a"  # example existing holder for fork simulation only
export FRESH_CONTROLLER="0x000000000000000000000000000000000000bEEF"
export SHARES="1000000000"
./run.sh --dry-run

# 2. Broadcast — NOT RECOMMENDED / NO-GO. Only with explicit double acknowledgement:
export PRIVATE_KEY="<owner-key-in-env>"
export CONFIRM_BROADCAST="YES_I_UNDERSTAND"
export ACKNOWLEDGE_NO_GO="YES_I_UNDERSTAND_SETTLEMENT_FROZEN"
./run.sh --broadcast
```

Expected dry-run output (measured at live block ~73,552,704):
```
EX-50 preflight
  chain_id=8453 block=73552704
  vault=0x82b394... epoch=538 current_epoch_settled=false last_settled_epoch=359
  share_price_1e6=1123301 exitCost_units=1000000 performanceFee=200000000000000000
  owner=0x2Dd22... shares=1000000000 requested_shares=1000000000 fresh_controller=0x...bEEF
  settlement_gate: keeper eth_call REVERTS: Error: execution reverted: StrategyLiquidityRequestFailed: Withdraw from ClearingHouse failed
  NO-GO: settlement frozen / keeper-only; requestRedeem burns shares into an unprocessable request.
  mode=DRY_RUN (no broadcast). Running forge script simulation...
Script ran successfully.
DRY-RUN complete. No transaction broadcast. Request would remain unsettled and unclaimable.
```

## Preflight checks and abort conditions

1. `RPC_URL` missing or chain id ≠ 8453.
2. Vault/facet runtime codehash mismatch:
   vault `0x8de949...`, VaultCoreFacet `0x6feaf7...`, SettlementFacet `0x56a4e0...`.
3. Current epoch `roundData` already settled (state changed) or epoch 359 not settled.
4. `OWNER_ADDRESS`/`FRESH_CONTROLLER` missing or equal, owner has 0 shares, or
   `SHARES` invalid.
5. Settlement status is printed; in `--broadcast`, if keeper `onRoundSettled` reverts
   (frozen), requires `ACKNOWLEDGE_NO_GO=YES_I_UNDERSTAND_SETTLEMENT_FROZEN` in addition
   to `CONFIRM_BROADCAST=YES_I_UNDERSTAND`.

## Private mempool / MEV route (Base)

- Base is an OP Stack L2 with a centralized sequencer and **no public mempool**;
  Flashbots Protect / MEV Blocker are Ethereum-mainnet services and do not provide a
  documented Base private orderflow endpoint. Submit directly to the Base sequencer
  RPC `https://mainnet.base.org` (default `BROADCAST_RPC_URL`) or a private
  provider/own node. There is no public pending-tx front-running surface, but the
  sequencer itself orders transactions and RPC operators see submissions; mitigation
  is direct sequencer submission, no public broadcast, minimal slippage, and single
  atomic tx (this action is a single `requestRedeem`).
- Copycat analysis: the action is owner-gated (`msg.sender == owner` or approved
  operator). A third party cannot submit `requestRedeem` for another holder's shares;
  there is nothing profitable to copy. If a holder broadcasts `requestRedeem` with
  `controller=owner`, a searcher cannot change the controller in that tx.

## Cross-chain funding / repatriation / gas token

- Treasury Ethereum → Base gas ETH: Across v3 SpokePool Ethereum
  `0x5c7BCd6E7De5423a257D81B442095A1a6ced35C5` → Base
  `0x09aea4b2242abC8bb4BB78D537A67a245A7bEC64`; 0.01 ETH quote fee 0.000002863 ETH
  (0.0286%), output 0.009997137 ETH, fill ~2 s, min deposit 0.00033669 ETH.
  Fallback: canonical Base L1StandardBridge
  `0x3154Cf16ccdb4C6d922629664174b904d80F2C35` → L2StandardBridge
  `0x4200000000000000000000000000000000000010` (L1→L2 minutes; withdrawal 7-day
  challenge via OptimismPortal `0x49048044D57e1C92A77f79988d21Fa8fAF74E97e`).
- Base USDC → Ethereum USDC: Across Base SpokePool → Ethereum SpokePool; 1,000 USDC
  quote fee 0.118495 USDC (0.01185%), output 999.881505 USDC, fill ~7 s, min 0.500134
  USDC. Swap USDC→WETH/ETH on Ethereum (Uniswap V3).
- Base gas token is ETH; Base baseFee at pin = 5,005,697 wei (0.005 gwei), ~$0.00074
  for 100k gas at ETH $1,482.08. Full details in `../evidence/funding_exit_routes.md`.
- Net repatriated value does not matter for attacker GO: attacker expected profit is
  $0. Holder-only illustrative net on $765.52 fee at risk is ~$764.9 after bridge/swap.

## Rollback / failure plan

- `requestRedeem` is **irreversible** for the owner's shares in this implementation: it
  burns `shares` from `owner` and records `userEpochRedeemShares[controller][epoch]`.
  There is no cancel function in VaultCoreFacet. Because settlement is frozen at epoch
  359 and `onRoundSettled` reverts, the shares become stuck and claimable = 0 until an
  owner/keeper/admin repairs ClearingHouse liquidity/role wiring and the keeper calls
  `onRoundSettled`. If that never happens, the position is lost.
- Worst-case loss = full share value at risk: 1,000 shares × 1.123299 USDC/share =
  **1,123.299 USDC** for the example holder; owner Safe's 12,645.178694 shares =
  **14,204.32 USDC** (at pinned price), plus gas/bridge. Gas alone for the request at
  pin is 195,915 × 0.005006 gwei ≈ $0.0015.
- If a broadcast somehow succeeds and settlement is later restored, the fresh
  controller receives gross minus 1 USDC exit cost (no 20% performance fee), and must
  be controlled by the owner to recover funds; do not use an address you do not own.
