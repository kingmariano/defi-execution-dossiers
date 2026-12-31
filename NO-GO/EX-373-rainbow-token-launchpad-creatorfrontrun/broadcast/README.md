# EX-373 Rainbow Token Launchpad creator-fee front-run — broadcast package (NO-GO `no_go`)

**Status: NO-GO**, confidence HIGH. The deployed Base factory `0x48033c4a1c834AA1aEf91ef6FBfa8fD68fb54229`
(19,991 bytes, codehash `0x27d7da3e3bb7aa7bc2e6b86adfcaa8c6517b1cbbf40e6f3bb7ecd7f69f6e0a8b`,
Sourcify V3 exact match) still lacks a `creator == msg.sender` binding in `launchRainbowSuperToken`,
so a caller-supplied `creator` controls the CREATE2 salt/creator allocation while `tokenFeeConfig[token].creator`
is set to `msg.sender` (attacker). A fresh Base fork at block **77095776** (hash
`0xbce0b290cc1960953808a89bf61013568928129188b0c6e4c8720644eaa9eebc`, 2026-12-30T05:45:30Z)
confirms the front-run: attacker becomes fee creator (50% of LP fees) and the victim's duplicate
launch reverts.

**But this is NOT an executable opportunity now:** the attack requires a **victim's pending
`launchRainbowSuperToken` parameters** plus **future real trading volume**. The latest
`RainbowSuperTokenCreated` event on Base is block **36783927** (2025-10-13T12:06:41Z), **442.7 days
(14.5 months)** before pin; checked sibling deployments (Ethereum, Optimism, Arbitrum, Polygon, Ink,
Unichain) likewise have no launches since Sep–Oct 2025. Base is an OP Stack L2 with a centralized
sequencer and **no public pending-tx mempool**. Existing tokens' creator fees cannot be hijacked:
`tokenFeeConfig.creator` is fixed, `claimCreatorFees`/`claimProtocolFees` revert for an attacker, and
CREATE2 collisions prevent overwriting. The PoC's `0.01 WETH` came from a synthetic attacker-funded
2 ETH trade, not external value. **Expected net now $0; min capital $0** (gas-only, no principal).

## Addresses (Base, chain id 8453)

| Role | Address |
|---|---|
| RainbowSuperTokenFactory (historical V3) | `0x48033c4a1c834AA1aEf91ef6FBfa8fD68fb54229` |
| Owner Safe (threshold 1, 3 owners) | `0xe4aeb08ccef4b9740289d752f3677c59d7536e65` |
| WETH / default pair token | `0x4200000000000000000000000000000000000006` |
| Uniswap V3 SwapRouter02 | `0x2626664c2603336E57B271c5C0b26F421741e481` |
| NonfungiblePositionManager | `0x03a520b32C04BF3bEEf7BEb72E919cf822Ed34f1` |
| Uniswap V3 factory | `0x33128a8fC17869897dcE68Ed026d694621f6FDfD` |
| Latest launch token (block 36783927) | `0x3Af92c97F9B25F1092CFb6D4479Fd79D7879D02A` (fee creator `0x5237f36aacf2a0cb0d47c47b2933b9d029b4b141`) |
| Separate Liquid Protocol factory (excluded) | `0x04F1a284168743759BE6554f607a10CEBdB77760` |
| Factory WETH balance at pin | `377261526983912417 wei` (0.3772615 WETH; creator/protocol-claimable only) |
| Explorer | https://basescan.org/address/0x48033c4a1c834AA1aEf91ef6FBfa8fD68fb54229 |

Factory live parameters at pin: `POOL_FEE() = 10000` (1%), `TICK_SPACING() = 200`,
`defaultPairToken() = WETH`, `creatorLPFeeBps = 5000` (50% of LP fees), `protocolBaseBps = 500`,
`creatorBaseBps = 50`, `airdropBps = 50`, `defaultFeeConfig` live tuple
`(5000,500,50,50,false,0x0,0x0)`; sample token `0x0d12…` totalSupply `1e27`.

## Files

- `script/RainbowFrontrun.s.sol` — preflight + guarded front-run script. Default is dry-run (reads
  codehash/owner/fees and logs `NO-GO`, sends nothing). Armed branch requires
  `CONFIRM_BROADCAST=YES_I_UNDERSTAND_EX373_NO_GO`, `PRIVATE_KEY`, and explicit
  `VICTIM_CREATOR` / `VICTIM_TOKEN_NAME` / `VICTIM_TOKEN_SYMBOL` / `VICTIM_TOKEN_SUPPLY` /
  `VICTIM_TOKEN_TICK` / `VICTIM_TOKEN_SALT` (optional `VICTIM_MERKLE_ROOT`) env vars; it calls
  `launchRainbowSuperToken` with `creator = VICTIM_CREATOR`.
- `run.sh` — live `cast` preflight (chain id, factory size/codehash, owner, POOL_FEE, TICK_SPACING,
  WETH balance) then dry-run `forge script`; explicit broadcast branch only with confirmation.
- `submit.sh` — refuses unless confirmation, `PRIVATE_KEY`, `RPC_URL`, and victim params are set.
- `tx_unsigned.json` — unsigned illustrative fork-repro front-run calldata (dummy victim
  `0x…0B0b`, salt 6, predicted token `0x12943242…B9e63`); **not a live victim and not broadcast**.
- `foundry.toml` — solc 0.8.25, cancun, no dependencies.

## Exact commands (env var names only; never put keys in files)

```bash
cd execution-campaign/reports/EX-373-rainbow-token-launchpad-creatorfrontrun/broadcast
export RPC_URL="https://base-rpc.publicnode.com"  # or trusted/private RPC
bash run.sh
# DRY-RUN expected tail:
#   PREFLIGHT_VERDICT: NO-GO - requires victim pending launch; latest launch event 2025-10-13; no public Base mempool.
#   DRY_RUN OK: NO transaction broadcast. No victim params supplied; NO-GO stands.

# NOT RECOMMENDED — only meaningful for an observed pending victim launch:
export PRIVATE_KEY="<load from your own env; never commit or echo>"
export VICTIM_CREATOR="0x..." VICTIM_TOKEN_NAME="..." VICTIM_TOKEN_SYMBOL="..."
export VICTIM_TOKEN_SUPPLY="..." VICTIM_TOKEN_TICK="..." VICTIM_TOKEN_SALT="..."
CONFIRM_BROADCAST=YES_I_UNDERSTAND_EX373_NO_GO bash submit.sh
```

## Expected output / abort conditions

- Dry-run preflight prints `Preflight OK: chain=8453 factory=0x48033c4a... size=19991 codehash=0x27d7... owner=0xe4aEb... POOL_FEE=10000 TICK=200`, factory WETH balance
  `377261526983912417`, `NO-GO`, and `DRY_RUN OK: NO transaction broadcast`.
- Abort (no tx) if chain id != 8453; factory code size != 19,991 or codehash !=
  `0x27d7da3e…f6e0a8b`; owner != Safe; POOL_FEE != 10000; TICK_SPACING != 200; defaultPairToken != WETH;
  armed branch missing confirmation/PRIVATE_KEY/victim params.
- Measured fork launch/front-run gas: ~4.6M–46.9M test gas for full factory launch + swap scenario;
  a single front-run launch is ~5–6M gas. At Base baseFee `0.005 gwei` (pin) this is < $0.05,
  but there is no revenue without a victim; do not broadcast.

## Cross-chain funding/repatriation (if ever used)

- **ETH → Base**: Across native ETH Ethereum→Base (SpokePool
  `0x5c7BCd6E7De5423a257D81B442095A1a6ced35C5`), live quote 0.001 ETH → `0.000998008218642615 ETH`,
  fee `0.000001991781357385 ETH`, ~2s, minDeposit `0.000318317247701749 ETH`. Fallbacks: Relay
  (`0.002 → 0.001985206445047636`), canonical OP Superchain bridge (~minutes), CEX; Base gas token is
  native ETH.
- **Base → ETH**: Across Base→Ethereum quoted 0.01 ETH → `0.009878568739584767 ETH`, fee
  `0.000121431260415233 ETH` (1.21%), ~6s, minDeposit `0.000468214430595275 ETH`; fallbacks:
  Relay/LiFi, canonical 7-day withdrawal, CEX. With $0 expected profit there is nothing to repatriate.
- **Flashloan**: not applicable; required asset/principal is $0 (launch is nonpayable and mints LP
  from token supply). Base WETH/USDC lenders (Aave V3, Balancer, Uniswap V3) cannot manufacture a
  victim launch or external volume. `flashloan_feasible=false`, fee $0.
  Verified hypotheses: atomic flashloan of required asset (asset = $0 none), acquisition-only
  (no acquisition), LP/receipt/PT flashloan (factory's locked LP NFT `tokenPositionIds` is not a
  transferable/borrowable receipt), collateralized loop (none), cross-chain substitute (same factory
  dormant on all checked chains).

## Private mempool / ordering / rollback

- Base is an OP Stack L2 with a centralized sequencer and **no public pending-tx mempool** like
  Ethereum; pending victim calldata is not broadly visible. There is no verified Flashbots Protect /
  MEV Blocker endpoint on Base; if a victim existed, mitigation would be a private RPC / own node and
  priority fee, atomic single tx. Any observer of the victim's calldata or intent can copy the call
  and land first, stealing the fee-owner entitlement; the competition is a pure race and cannot be
  manufactured.
- **Rollback/exit**: dry-run sends nothing. An armed front-run tx is one atomic factory call; if it
  reverts, only gas is lost. If it succeeds, attacker becomes fee owner of the victim-address token
  and receives no tokens/funds immediately; there is no principal locked, and creator fees only
  accrue after permissionless `collectFees(token)` and third-party trading volume, then
  `claimCreatorFees(token, recipient)` by the stored fee creator. Do not broadcast as an income path.
