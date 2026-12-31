# Antseed — `AntseedPositionInit` 51 ANTS starter-pot drained by recycling permissionless 10 USDC legacy stake

- **Campaign / target:** remaining-defi-categories, `antseed` (queue rank 482, Decentralized AI, track `privacy-ai`), wave 10 agent 16.
- **Chain / protocol:** Base mainnet, chainId 8453. Antseed P2P AI inference marketplace (USDC settlement + ANTS staking/emissions).
- **Core addresses:**
  - `AntseedPositionInit` (unowned starter-pot faucet): `0xb68ad13B681319fcEB6b0A640c2fd96C0138CBc8` (live balance at block 73,360,000: **51 ANTS**; `initAmount = 1e18`, `initEndEpoch = 126`, `remainingInits() = 51`)
  - `AntseedStaking` (legacy staking, holds seller USDC): `0x3652E6B22919bd322A25723B94BB207602E5c8e6` (`MIN_SELLER_STAKE = 10_000_000` = 10 USDC, `slashing = address(0)`, 2,946.50 USDC at audit)
  - `AntseedSellerPools` (`lANTS` locked ANTS positions): `0x8Bf4d39AA13F3CB03F87D9500767fBc4D0940652` (4,879,613.13 ANTS at audit)
  - `AntseedSellerRegistry` (eligibility adapter, `stakingSource` of SellerPools): `0x99c533BCc6Ca646E543dbA835Fdbb9C2ee02Cb60` (`minSellerPoolStake = 0`, `legacyStakeEligibilityEnabled = true`)
  - ERC-8004 `IdentityRegistry` (permissionless agent registration): `0x8004A169FB4a3325136EB29fA0ceB6D2e539a432`
  - ANTS token: `0xa87EE81b2C0Bc659307ca2D9ffdC38514DD85263`; USDC: `0x833589fCD6eDb6E08f4c7C32D4f71b54bdA02913`
- **Bug class:** PRI-16 / U-03 / U-02 / U-07 — unprivileged faucet eligibility checks a recyclable temporary stake, not a historical seller; position is minted to the caller; one-time flag is only per `agentId`.

## Bug

`AntseedPositionInit.initPosition()` / `initPosition(address seller)` (`sellers/AntseedPositionInit.sol:101-131`) is deliberately unowned and intended to give each **existing legacy seller** one 1-ANTS starter position. Its only eligibility check is:

```solidity
uint256 agentId = legacyStaking.getAgentId(seller);
if (agentId == 0 || !legacyStaking.isStakedAboveMin(seller)) revert NotLegacySeller();
if (agentInitialized[agentId]) revert AlreadyInitialized();
...
positionId = sellerPools.stakeFor(msg.sender, agentId, initAmount, stakeEpochs);
```

`legacyStaking` (`AntseedStaking.sol:66-111`) has permissionless `stake(agentId, amount)` requiring only `ownerOf(agentId) == seller`, and `unstake()` returns the full USDC stake immediately when `activeChannelCount == 0` because live `slashing == address(0)`. Nothing records historical seller status or requires the stake to remain locked. `AntseedSellerRegistry.getAgentId` falls back to the legacy binding (`sellers/AntseedSellerRegistry.sol:135-139`), so `SellerPools._requireRegisteredSellerAgent` also accepts the freshly recycled agent.

Therefore any unprivileged EOA can, per iteration: (1) register a fresh ERC-8004 agent via the permissionless `IdentityRegistry.register(string)`, (2) stake 10 USDC in legacy `AntseedStaking`, (3) call `PositionInit.initPosition()` to receive a 1-ANTS locked position in its own agent pool, (4) `unstake()` the 10 USDC (no slashing, no active channels), and (5) `SellerPools.withdrawStake(positionId)`. Repeating with fresh agent IDs drains the entire 51-ANTS pot.

## Path (historical fork proof)

- Pinned Base fork block: **73,360,000** (`forge test --fork-url https://base-mainnet.public.blastapi.io --fork-block-number 73360000`). At that block: `PositionInit` holds 51.0 ANTS; `remainingInits() == 51`; `legacyStaking.slashing() == 0`; `SellerRegistry.minSellerPoolStake() == 0`, `legacyStakeEligibilityEnabled == true`; `SellerPools.currentEpoch() == 36`, `stakeActivationDelay() == 1`; `PositionInit.initEndEpoch() == 126`.
- Test contract is the attacker; it receives 10 USDC by transferring from the live `AntseedDeposits` holder via a test-only `vm.prank` (on mainnet attacker supplies its own 10 USDC), approves legacy `AntseedStaking`, and loops 51 times:
  1. `IdentityRegistry.register("ipfs://antseed-poc")` returns a fresh `agentId` (SafeMint to attacker test contract; attacker EOA needs no receiver).
  2. `legacyStaking.stake(agentId, 10_000_000)`.
  3. `PositionInit.initPosition()` returns a new position owned by attacker with `amount = 1e18` and `agentId`.
  4. `legacyStaking.unstake()` — `activeChannelCount == 0`, `slashing == address(0)` → the full 10 USDC returns to attacker.
  5. `SellerPools.withdrawStake(positionId)` — `closeEpoch = stakeStartEpoch = 37 < normalEndEpoch = 126`; early-exit slash `maxSlashBps = 5000` → attacker receives `0.5 ANTS` and `0.5 ANTS` is sent to `DEAD_ADDRESS`.
- Result (`PositionInitDrain.t.sol`, test `test_PositionInitDrain` **PASS**, gas `79,121,334` for all 51 iterations):
  - `PositionInit` ANTS balance: **51e18 → 0**.
  - Attacker liquid ANTS received: **25.5e18** (0.5e18 × 51); `DEAD_ADDRESS` received **25.5e18**.
  - Attacker USDC balance returns to its start value after every iteration (10 USDC fully recycled; no capital locked).
  - Attacker owns 51 lANTS positions during the loop (burned by withdrawals); instead of withdrawing early, it may keep the positions locked to epoch 126 (~630 days) to receive the full **51 ANTS** principal.

## Economics

- Capital at risk: only the 10 USDC stake, fully recovered each iteration (slashing is unset on the live legacy contract; no active channels are opened); no WHITELIST/allowlist/historical-seller check.
- Irreversible cost: gas for ~4 transactions per iteration (~204 transactions total on Base at low gas).
- Profit: the entire protocol-funded `AntseedPositionInit` pot, currently **51 ANTS**. 25.5 ANTS (~$7.74 at the live DefiLlama coins-API ANTS price $0.3036, fetched 2026-12-21) is liquid immediately; the remaining 25.5 ANTS is burned as disclosed early-exit slash unless the attacker waits to epoch 126 for the full 51 ANTS (~$15.48). Net positive after gas at current Base gas prices.
- The one-time guard is `agentInitialized[agentId]`, and `agentId` is not bound to a persistent seller identity; both `seller` and `agentId` can be rotated at will with fresh ERC-8004 registrations.

## PoC

- `research/campaigns/remaining-defi-categories/waves/wave_10/work/antseed/fuzz/test/PositionInitDrain.t.sol` — `test_PositionInitDrain()` **PASS** at Base block `73360000` (run log: `work/antseed/fuzz/test_output.txt`).
- Reproduction:
  ```bash
  cd research/campaigns/remaining-defi-categories/waves/wave_10/work/antseed/fuzz
  forge test --fork-url https://base-mainnet.public.blastapi.io --fork-block-number 73360000 -vv
  ```
- No protocol source overrides are used; the test forks Base mainnet and calls the deployed Antseed addresses directly. `foundry.toml` pins solc 0.8.24.

## Related live issues (secondary, not promoted)

- **Live `AntseedChannels` is older than the repo source and lacks the `closeRequestedAt` guards in `topUp`** (repo `payments/AntseedChannels.sol:220` adds `if (channel.closeRequestedAt != 0) revert CloseAlreadyRequested()`; live Sourcify `exact_match` for `0xBA66...F09d` omits it; live constants also differ: `PLATFORM_FEE_BPS=400`, `TOP_UP_SETTLED_THRESHOLD_BPS=6500`). A buyer can request close, wait the 15-minute grace period, then have a seller `topUp` to a larger ceiling; the stale `closeRequestedAt` lets the buyer immediately `withdraw` the new reserve. This is a live Sherlock H-1 state-machine bug but the direct on-chain effect only returns the buyer's own deposited USDC (`releaseLock`), so on-chain profit requires an unpatched seller node extending off-chain service while close is pending (official seller node reportedly has an off-chain mitigation); it is not an on-chain principal drain, so it is recorded as a secondary/conditional service-risk finding rather than a second EXTRACTABLE.
- `AntseedSellerRegistry.minSellerPoolStake == 0` makes `isStakedAboveMin` true with zero pool stake (eligibility/Sybil only; `UsageAccounting` requires `poolPower >= 1`, so no reward extraction without stake); dust-emission capture (Sherlock L-1) remains acknowledged but is unprofitable at current live weighted denominators; same-epoch withdrawal/pool-weight accounting edge is uneconomic and low confidence.
- Legacy `AntseedSellerRewardsPool` (36.6M ANTS) / `AntseedLegacyEmissionsEscrow` (16.7M ANTS) / `DiemStakingProxy` (8,220 USDC + 138k ANTS) were reviewed; no unprivileged drain found (legacy V2 registry pins `channels()=0`, claims are per `msg.sender`, policy reconstructs locked balance; Diem reward accounting capture/claim paths are caller-scoped and slash/recycling conditions checked). One Diem legacy contract (`0x1f228613...`) still holds seller USDC/ANTS and is included in the address set; full source review found no unprivileged path in the timebox.

## Risks / limitations

- PoC's 10 USDC funding uses a fork-only `vm.prank` from the live `AntseedDeposits` contract; on mainnet the attacker supplies its own 10 USDC (recoverable each loop), so this does not change the path/economics.
- `IdentityRegistry.register` uses `_safeMint`; an attacker contract must implement `onERC721Received` (the PoC test contract does); an EOA needs no hook.
- Fix: replace the temporary-stake check with a historical-seller snapshot/allowlist (or a one-time per-address claim bound to a minimum stake locked through claim), and bind eligibility to an immutable seller identity rather than a rotatable current legacy binding.
