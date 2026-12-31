# Bunni v1 — first-depositor share inflation / donation front-run (deployed BunniHub)

**Slug:** `bunni-v1` · **Campaign:** remaining-defi-categories, Wave 11 Agent 20 (queue rank 540) · **Track:** `farm-leverage` / Liquidity Manager
**Chains:** Ethereum, Arbitrum, Optimism, Polygon (same CREATE3 BunniHub address / identical runtime) · **Primary pin:** Ethereum block **26679894** (ARB 535408668, OP 161135497, POL 99442831)
**No EX number assigned** (parent assigns from EX-01).

## Affected code / addresses

| Role | Address | Evidence |
|---|---|---|
| BunniHub v1.0.1 (active adapter family) | `0xB5087F95643A9a4069471A28d32C569D9bd57fE4` (all 4 chains) | Bunniapp/bunni-v1-contracts `deployments/*.json`; CREATE3Factory tx `0x96d94c…` salt `BunniHub-v1.0.1`; verified BunniHub source solc 0.8.15 optimizer 1e6; runtime 22,781 B, codehash `0xdbdf3c2cae70d920…` identical across ETH/ARB/OP/POL |
| BunniLens | `0xB73F303472C4fD4FF3B9f59ce0F9b13E47fbfD19` (all 4 chains) | deployments JSON; CREATE3 salt `BunniLens-v1.0.1`; 4,030 B |
| BunniMigrator | `0xdf841e93c94cE3b777271FE5E130bf54Ae63C2c9` (all 4 chains) | deployments JSON; CREATE3 salt `BunniMigrator-v1.0.1`; 2,745 B |
| Legacy hubs (v1.0.0 / v1.0.2) | `0xa048ff56741E8B43430F5CEa085405316EA4Ea52`, `0x29380c6b8B2b67a1A27e4C5B3815A842A1F4c60D` | zero `NewBunni` events on all checked chains; no value/tokens; not the vulnerable active family |
| BunniToken family | 403 CREATE3 children enumerated from `NewBunni` logs (245 ETH + 99 ARB + 27 OP + 32 POL; 140 active reserves) | Full list in `work/bunni-v1/evidence/active_bunni_tokens.json` |
| Owners | 2-of-3 Gnosis Safes (threshold 2, same 3 owners, no modules): ETH Safe `0x9a8fee232dcf73060af348a1b62cdb0a19852d13`, ARB `0x77b1825b2feb8aa3f8cf78809e7aeb18e0df719d`, OP `0xdcb55e52bf0d442a67f5965338274014168908f6`, POL `0xc522f12e884e83764435f1c2d1fc89b16f2147ec` | `getOwners()` = [0x5f35…, 0xAfD5…, 0x1bfD…], `getThreshold()=2`, `getModulesPaginated` empty |
| Deployer / CREATE3 factory | EOA `0xfbe09b7a6c6cc3a72b4ca41cdd9c88ac62bb7937` → CREATE3Factory `0x9fBB3DF7C40Da2e5A0dE984fFE2CCB7C47cd0ABf` | Etherscan V2 txlist 438 txs, 143 factory calls; v1.0.1 hub/lens/migrator salts/txs at block 15743582; 403 BunniTokens created by BunniHub |

Pinned reference pool used in PoC: Uniswap v3 USDC/WETH 0.05% `0x88e6A0c2dDD26FEEb64F039a2c41296FcB3f5640` (token0 USDC `0xA0b86991c6218b36c1d19D4a2e9Eb0cE3606eB48`, token1 WETH `0xC02aaA39b223FE8D0A0e5C4F27eAD9083C756Cc2`); fresh Bunni key ticks `-887200, 887200`.

## Bug

`BunniHub._mintShares` implements a partial first-depositor guard: when `existingShareSupply == 0` it requires `shares = addedLiquidity > MIN_INITIAL_SHARES = 1e9`. However, `withdraw()` burns shares with no minimum remaining supply, so an attacker can:

1. Permissionlessly deploy a fresh BunniToken for any BunniKey via `deployBunniToken(key)` (CREATE3 salt = key hash).
2. Make the first deposit with `addedLiquidity > 1e9` (cost is a few cents in a normal pool; e.g., ~1 USDC / ~0.001 WETH in USDC/WETH) and receive `shares = addedLiquidity`.
3. Call `withdraw(shares - 1)`: `removedLiquidity = floor(existingLiquidity * shares / totalSupply)` leaves **totalSupply = 1 share** and **position liquidity = 1 unit** (the attacker owns the only share, costing dust).
4. Donate `D ≈ victimLiquidity/2` liquidity directly to the BunniHub-owned Uniswap v3 position via permissionless `pool.mint(recipient=BunniHub, tickLower, tickUpper, D, data)`. Pool allows anyone to add liquidity to any position key; `existingLiquidity` increases while `totalSupply` stays 1.
5. When a victim calls `deposit(...)` into that BunniToken with `victimLiquidity V ≈ 2D`, `_mintShares` computes `shares = FullMath.mulDiv(1, V, D+1) = 1` (fair would be ~2), so total supply becomes 2: attacker 1 share, victim 1 share. Victim's deposit was ~2 fair shares, but gets only 1.
6. Attacker calls `withdraw(1)`: removes `(D+1+V) * 1 / 2 ≈ 0.75V` liquidity, receiving tokens worth ~0.75V while having donated only ~0.5V → **net profit ≈ 0.25V**, paid by the victim's deposit (victim's remaining 1 share is worth ~0.75V instead of V).

This is the exact known-issue documented in the repo README ("Frontrunning the first deposit may steal 1/4 of the deposit"; "smart contract integrators should be aware of this problem"). The README notes the Bunni website combines create+first deposit in one multicall and Bunni Zap has `sharesMin`, making official-UI insertion hard; however the deployed `BunniHub.deposit`/`deployBunniToken`/`withdraw` contracts themselves have no protection against a pre-seeded totalSupply=1 token or direct depositors/integrators. All calls are unprivileged.

## Fork PoC (deployed runtime bytecode, Ethereum block 26679894)

Harness: `research/campaigns/remaining-defi-categories/waves/wave_11/work/bunni-v1/fuzz/test/BunniFirstDepositor.t.sol` (+ `BunniAttackFuzz.t.sol`).

Deterministic witness `test_poc_firstDepositorInflation` (fork URL `$BLOCKPI_RPC_URL`, block 26679894):
- Deploys fresh BunniToken for key (USDC/WETH 0.05%, ticks -887200..887200) via deployed `BunniHub.deployBunniToken`.
- Attacker seeds with liquidity >1e9 and withdraws all but 1 share: `totalSupply=1`, position liquidity=1.
- Victim deposit simulation/actual: `victim addedLiquidity = 260,219,517,161`; attacker donates `D = victimLiq/2 = 130,109,758,580` liquidity to BunniHub position.
- Victim deposits `10,000,000 (10 USDC)` raw USDC + `10,000,000,000,000,000 (0.01 WETH desired; 6,771,419,711,156,074 wei used)` raw WETH; receives **1 share** (floor), loses `10,000,000 (10 USDC)` raw USDC + `6,771,419,711,156,074 (0.006771419711156074 WETH)` raw WETH.
- Attacker withdraws its 1 share: removed liquidity `195,164,637,871`; attacker net token deltas vs start: **+2,499,999 (2.499999 USDC) raw USDC, +1,692,854,927,782,511 wei (0.001692854927782511 WETH) raw WETH** (positive in both tokens).
- Test assertions: `vShares == 1`, `token.totalSupply() == 2`, `attacker USDC delta > 0`, `attacker WETH delta > 0`. `testFuzz_attackVictimAmount` fuzzes victim USDC amount `5e6..20e6` (**1,000 runs, all pass**) and asserts victim always gets 1 share while attacker profits in both tokens. `test_minInitialShares_tinyDepositReverts` confirms MIN_INITIAL_SHARES blocks dust first deposits but not the withdraw-to-1 bypass. Known-positive control `test_knownPositiveControl` fires on an unguarded sweep mock.

PoC output/log: `work/bunni-v1/evidence/bunni_test.log` (7 tests passed: deterministic 3 + 1,000-run fuzz + inherited controls).

## Before / after state (Ethereum block 26679894, fresh BunniToken key)

| State | Before | After seed+withdraw | After donation | After victim deposit | After attacker withdraw |
|---|---:|---:|---:|---:|---:|
| BunniToken totalSupply | 0 | 1 | 1 | 2 | 1 (victim) |
| BunniHub position liquidity | 0 | 1 | ~V/2+1 | ~1.5V | ~0.75V |
| Attacker share balance | 0 | 1 | 1 | 1 | 0 |
| Victim share balance | 0 | 0 | 0 | 1 | 1 |
| Victim loss | 0 | 0 | 0 | ~V/4 | ~V/4 |

## Economics

- **Victim loss / attacker gain (deterministic PoC):** **$5.0033 net** at 2026-12-21 prices (1 USDC=$1, ETH=$1,478.75); attacker gains **2.499999 USDC + 0.001692854927782511 WETH (~$5.0033)**; victim deposits 10 USDC + 0.006771419711156074 WETH (~$20.013) and retains 1 share worth ~$15.01, net loss ~$5.0033 (~25% of deposit).
- **Attacker capital:** initial seed deposit (a few cents of USDC/WETH for >1e9 liquidity; ~$1-2 in the PoC) + donation D (~$10.00, recovered in withdraw). Net profit ≈ victim deposit liquidity /4 minus gas and rounding; scales linearly with victim deposit (e.g., a 10,000 USDC victim deposit loses ~2,500 USDC).
- **Gate:** requires a victim to call `BunniHub.deposit` on a key whose BunniToken has `totalSupply == 1` after attacker seeds/donates. Realizable by front-running a first deposit that is not atomic with token deployment (separate `deployBunniToken` and `deposit` txs), by any integrator/direct user that does not use `sharesMin`, or by pre-seeding a key that users deposit into. Official Bunni website multicall (`deployBunniToken`+`deposit`) and Bunni Zap `sharesMin` mitigate the official UI path; the contract-level bug remains deployable on all 4 chains at identical BunniHub runtime code. No existing holder funds are stolen without a new victim deposit; existing 403 tokens have min active supply 56 wei (0xc712… on Ethereum) and no zero-supply token with material donated liquidity (263 zero-supply tokens; one has 1 wei liquidity + 1 wei tokensOwed0/1).
- **Source of profit:** victim depositor's principal; classic first-depositor share inflation via permissionless Uniswap v3 position donation.

## Reproduction

```bash
cd research/campaigns/remaining-defi-categories/waves/wave_11/work/bunni-v1/fuzz
set -a; . <workspace>/.env; set +a
flock /tmp/phase6-heavy-1.lock -c \
  'forge test --fork-url "$BLOCKPI_RPC_URL" --fork-block-number 26679894 \
   --match-contract "BunniFirstDepositorTest|BunniAttackFuzzTest" -vv'
```

Read-only fork only; no mainnet transactions. Full multi-chain state/token enumeration is in `work/bunni-v1/evidence/state_pinned.json` and `active_bunni_tokens.json`; address lineage in `addresses/bunni-v1.json`.

## Risks / limits / remediation

- **Confirmed on deployed code:** tests fork deployed BunniHub `0xB508…` at block 26679894 (solc 0.8.15 optimizer 1e6, verified source matching repo; runtime code hash identical across 4 chains); no model-only harness; MIT-tier victim deposit is a future-action gate, not immediate theft from existing LPs.
- **Official UI mitigation:** Bunni README documents the issue and says website multicall + Zap `sharesMin` prevent practical exploitation through the official UI; however direct hub calls and integrators remain exposed (README explicitly warns integrators). Treat as conditional EXTRACTABLE.
- **Remediation:** require a minimum remaining share supply on withdraw (or lock dead shares like Uniswap v2 MINIMUM_LIQUIDITY / raise MIN_INITIAL_SHARES and enforce remaining supply >= MIN_INITIAL_SHARES), disallow first deposit + withdraw-to-1, and/or require `sharesMin` in BunniHub.deposit as well as BunniZap; migrate official users to a fixed BunniHub deployment.
