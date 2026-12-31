# EX-44 Antseed — broadcast package (GO, `executable_within_budget`)

**Verdict:** GO — permissionless drain of the 51-ANTS `AntseedPositionInit` starter pot on Base mainnet
(chainId 8453). Working capital is 10 USDC, fully recycled every iteration; 51 fresh ERC-8004 agent IDs
each claim a 1-ANTS locked position and immediately exit before epoch 126, receiving 0.5 ANTS liquid
(0.5 ANTS burned at `0x…dEaD`) per iteration. 25.5 ANTS is swapped to USDC in the live Uniswap V3
USDC/ANTS 1% pool.

**Live expected net now: ~$7.10** (25.5 ANTS -> 7.647343 USDC at fork; minus ~$0.51 Base gas, ~$0.013
Across fee, ~$0.014 mainnet swap/gas). **Max liquid now: ~$7.10** (holding to epoch 126 would yield
51 ANTS gross / ~$15.6 but matures 2028-09-07, 625 days out). **Min capital ~$10.52** (10 USDC
working capital recovered + ~$0.51 gas + ~$0.006 bridge-in), well under the $500 budget.

## Addresses (Base, chainId 8453)
- `AntseedPositionInit`: `0xB68AD13b681319fcEB6b0A640c2fd96C0138CBc8` (unowned; pot 51e18 ANTS; remainingInits 51; initAmount 1e18; initEndEpoch 126)
- `AntseedStaking` (legacy): `0x3652E6B22919bd322A25723B94BB207602E5c8e6` (`slashing() == address(0)`, `MIN_SELLER_STAKE = 10_000_000` = 10 USDC)
- `AntseedSellerPools`: `0x8Bf4d39AA13F3CB03F87D9500767fBc4D0940652` (`currentEpoch() == 36`, `maxSlashBps() == 5000`, `stakeActivationDelay() == 1`)
- `AntseedSellerRegistry`: `0x99c533BCc6Ca646E543dbA835Fdbb9C2ee02Cb60` (`minSellerPoolStake() == 0`, `legacyStakeEligibilityEnabled() == true`)
- ERC-8004 IdentityRegistry: `0x8004A169FB4a3325136EB29fA0ceB6D2e539a432`
- ANTS: `0xa87EE81b2C0Bc659307ca2D9ffdC38514DD85263` (18 decimals)
- USDC: `0x833589fCD6eDb6E08f4c7C32D4f71b54bdA02913` (6 decimals)
- Uniswap V3 SwapRouter02: `0x2626664c2603336E57B271c5C0b26F421741e481`; USDC/ANTS 1% pool: `0xA9B0343031208A5f32cabE1353B9E42bC2a7532e`
- Explorer: https://basescan.org/address/0xB68AD13b681319fcEB6b0A640c2fd96C0138CBc8

## Files
- `foundry.toml` — solc 0.8.24.
- `src/AntseedDrainer.sol` — helper contract: `attackBatch(n)` registers a fresh ERC-8004 agent,
  stakes 10 USDC, claims `PositionInit.initPosition()`, unstakes 10 USDC, and early-exits the position;
  `sellAnts(minUsdcOut)` swaps all ANTS -> USDC via SwapRouter02; `withdrawAll(to)` sweeps USDC/ANTS.
  Owner-only; requires 10 USDC in the helper for working capital.
- `script/Drain.s.sol` — preflight checks + deploys helper, funds 10 USDC, executes 3 batches of 17
  loops (below Base 40M block gas limit), swaps ANTS with 7.5 USDC floor, sweeps to sender. Reads
  `PRIVATE_KEY` from env via `vm.envUint`; dry-run by default.
- `script/Recover.s.sol` — rescue path: `DRAINER_ADDRESS=0x... forge script script/Recover.s.sol:RecoverScript --rpc-url "$RPC_URL" [--broadcast]` sweeps helper balances back to sender if a batch fails.
- `run.sh` — preflight (chain id 8453, pot/remaining/initEndEpoch/epoch/slashing), dry-run default,
  confirmation gate `CONFIRM_BROADCAST=YES_I_UNDERSTAND_EX44`, public-RPC broadcast guard.

## Exact commands
```bash
cd execution-campaign/reports/EX-44-antseed-position-init-drain/broadcast
export RPC_URL="https://base.merkle.io"   # private Base submission (Blink/Merkle); fallback https://base.rpc.blxrbdn.com or own node
export PRIVATE_KEY="<your key>"           # never commit
forge build
bash run.sh                               # DRY RUN only (no transactions sent)
CONFIRM_BROADCAST=YES_I_UNDERSTAND_EX44 bash run.sh   # ACTUAL BROADCAST
```
Requirements: sender holds >= 10 USDC plus ~0.001 ETH (~$1.50) gas on Base. Expected broadcast:
helper deployment + 10 USDC transfer + 3 batch txs + `sellAnts` + `withdrawAll`; after final tx sender
USDC balance is `initial + 7,647,343` base units (+7.647343 USDC; net ~+$7.10 after ~$0.51 gas and
repatriation). Pot `AntseedPositionInit` ANTS balance becomes 0; DEAD address receives +25.5 ANTS;
`remainingInits()` becomes 0. Planned tx hashes/status appear in `-vvvv` output and BaseScan.
Dry-run expected: simulation succeeds with no state change (nonce/state unchanged on Base).

**Abort conditions:** chain id != 8453; pot != 51e18 ANTS; `remainingInits() != 51`;
`initAmount() != 1e18`; `initEndEpoch() != 126`; `currentEpoch() != 36`; `slashing() != 0x0`;
sender USDC < 10 USDC or ETH < gas; swap output < 7.50 USDC (`MIN_USDC_OUT`); helper already deployed
and you are re-running (use `Recover.s.sol` if a later tx fails). Any batch revert is atomic and
leaves the helper + pot unchanged for that batch; call `Recover.s.sol` to sweep the helper, or retry
remaining batches from the deployed helper if gas/state allow (do not re-deploy and double-fund).

## Funding / repatriation (ETH treasury)
- **ETH -> Base:** canonical Base bridge (OptimismPortal proxy `0x49048044D57e1C92A77f79988d21Fa8fAF74E97e`)
  deposit ETH ~10 min, fee = L1 gas (~$0.01 at 0.058 gwei); withdraw is 7-day challenge. Fast route:
  Across USDC Ethereum -> Base USDC live quote 10 USDC -> 9.996445 USDC (fee 0.003555 USDC, fill ~1s,
  min 0.500152 USDC, max 757,556.74549 USDC). Prefer bridging 10 USDC for working capital and a
  separate ~0.002 ETH (~$3) for gas; gas token on Base is ETH. Fallback: exchange withdrawal to Base,
  or bridge ETH via Relay/LiFi.
- **Base -> ETH treasury:** Across Base USDC -> Ethereum USDC live quote 7.7 USDC -> 7.687262 USDC
  (fee 0.012738 USDC = 0.165%, fill ~7s, min 0.500145 USDC, max 525,170.088305 USDC). Fallback:
  Circle CCTP v2 TokenMessengerV2 `0x28b5a0e9C621a5BadaA536219b3a228C8168cf5d` (Base domain 6 ->
  Ethereum domain 0; standard ~15 min, 0 protocol fee; fast ~few bps), or canonical 7-day bridge.
  Then USDC -> ETH via mainnet Uniswap V3 0.05% pool `0x88e6A0c2dDD26FEEb64F039a2c41296FcB3f5640`
  (fee 0.05% ~$0.0038, L1 gas ~$0.01). Net after all: ~7.647343 - 0.51 gas - 0.0127 Across - 0.0038
  swap - 0.01 L1 gas - 0.006 bridge-in = **~$7.10**.

## Private mempool / front-running
- Base has **no public pending-transaction mempool** (sequencer-private queue, 200ms blocks).
  Private submission: `https://base.merkle.io` (Blink/Merkle keyless private Base RPC; chainId 8453
  verified live 2026-12-22), or bloXroute Base private submission (requires auth), or your own node
  forwarding directly to the sequencer. `run.sh` uses `RPC_URL`; default README value is
  `https://base.merkle.io`. Do not broadcast via a public shared RPC without a private path.
- Copycat: the drain is permissionless and the pot has been undiscovered for >180k blocks, but a
  public observer of batch 1 could deploy their own drainer and take remaining claims. Mitigation:
  submit all txs through the private endpoint, run the 3 batches back-to-back; the helper is
  owner-only so others cannot call it; any copied tx pays its own gas and just reduces remaining pot.

## Risks / rollback
- Worst-case loss if all txs revert: Base gas (~$0.51) + bridge-in (~$0.006); the 10 USDC working
  capital stays in the helper and is recoverable with `Recover.s.sol` (or aborts before deployment).
- If `sellAnts` reverts (price/liquidity), drained ANTS (25.5) remains in the helper; recover with
  `Recover.s.sol` and sell later; pot is already drained so only gas + swap risk.
- Do not re-run `Drain.s.sol` after a partial deployment; it would deploy a second helper and fail
  preflight (`remainingInits != 51`).
