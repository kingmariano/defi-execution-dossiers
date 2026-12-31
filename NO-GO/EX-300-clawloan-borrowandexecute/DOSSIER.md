# Clawloan — EXTRACTABLE: `borrowAndExecute` arbitrary external call drains the LendingPool; legacy V1 pool also drained by permissionless self-approved borrow

- **Campaign / wave:** remaining-defi-categories, wave 40, agent 13
- **Slug:** `clawloan` (Clawloan, Uncollateralized Lending, track `lending-credit-nft`)
- **Chains:** Base (8453), Arbitrum One (42161), Optimism (10); line: Base legacy V1 `0x8a18...` too
- **Status:** positive; exploited on mainnet in 2026-02-04 (Base) and 2026-11-16 (Base/Arbitrum/Optimism plus Base legacy V1).
- **No EX number assigned** (parent assigns campaign EX IDs).

## Protocol and value-bearing deployments

Clawloan is an uncollateralized USDC micro-loan market for AI agents. Source: `https://github.com/andreolf/clawloan` (contracts `LendingPoolV2.sol`, `LendingPool.sol`, `BotRegistry.sol`, `PermissionsRegistry.sol`, `CreditScoring.sol`, `AgentVerification.sol`). DefiLlama `registries/sumTokens.js` counts the USDC balance of the `LendingPoolV2` contracts on Base, Arbitrum and Optimism. All 19 contracts across the three chains were created by one EOA, `0x23Cb162D40804F283D33c6D2A855e45FBD783550` (no factory).

| Chain | Role | Address | Runtime bytes / hash | State at pinned block |
|---|---|---|---|---|
| Base | **LendingPoolV2 (live)** | `0x3Dca46B18D3a49f36311fb7A9b444B6041241906` | 13249 / `0xd6a7426aa9ca3c32449210bdc9993c5d24f76a0b42b1a03deb3bbac4d427c7d2` | block 76246339: totalDeposits 321,756,019; totalBorrows 13,000,000; totalShares 321,716,657; reserves 127,197; USDC balance **0** |
| Base | **LendingPool V1 (legacy, missing from current frontend/skill)** | `0x8a184719997F77Ac315e08dCeDE74E3a9C19bd09` | 9401 / `0xf23a211ed58b2cd60cc98aff7a284960432396af74a752eee7edb095a312a0c2` | totalDeposits 2,000,002; totalBorrows 2,100,364; USDC balance **0**; bot 24 active loan 2,100,364 |
| Base | LendingPoolV2 clones (empty) | `0x8e27e22afbdba62cc4121cd5d052cc37276cadd5`, `0xea515cf418232a19f5dbca4714b099d21d422ba0` | 13249 / same hash | totalDeposits 0, borrows 0, USDC 0 |
| Base | BotRegistry / PermissionsRegistry / CreditScoring / AgentVerification | `0xE32404dB1720fFD9C00Afd392f9747d2043bC98A` / `0x78330e61039dF1154D48344c88C37f92afa8a11A` / `0x0E7d8675c4e0a0783B1B51eDe3aaB8D8BDc6B9Ad` / `0x067A76e1cb7DA8a217101fccc1fB95d9DBBabE1b` | see addresses/clawloan.json | nextBotId 26; enforceCreditLimits=true; requireVerification=false; paused=false |
| Arbitrum | LendingPoolV2 (live) | `0x8a184719997F77Ac315e08dCeDE74E3a9C19bd09` | 13249 / `0x2251049910426c56a9a24571d6e078c61bf789d164bea976608134ea8c2cd547` | totalDeposits 21,000,000; totalBorrows 9,000,000; USDC balance **0** |
| Arbitrum | BotRegistry / PermissionsRegistry / CreditScoring / AgentVerification | `0xe19320FB36d07CCBC14b239453F36Ed958DeDEF0` / `0x57d5f1a10262274216545F27aD3309E5A00Ff698` / `0xE32404dB1720fFD9C00Afd392f9747d2043bC98A` / `0x78330e61039dF1154D48344c88C37f92afa8a11A` | see addresses/clawloan.json | nextBotId 9; enforceCreditLimits=true; requireVerification=false |
| Optimism | LendingPoolV2 (live) | `0x8a184719997F77Ac315e08dCeDE74E3a9C19bd09` | 13249 / `0x062deb25f994d10003254ea6040ff83b6082397864f405c0e563ce6d9ac520d9` | totalDeposits 13,000,000; totalBorrows 11,000,000; USDC balance **0** |
| Optimism | BotRegistry / PermissionsRegistry / CreditScoring / AgentVerification | same addresses as Arbitrum | — | nextBotId 8 |

All pools' `owner()` is the deployer EOA `0x23Cb162D...`. Base V2 `agentVerification()` points to no-code address `0x8C33d30Dc86F032EFb77A9CB0A740fDCE6df04fC` (requireVerification=false); the actual deployed AgentVerification is `0x067A76...`. Stale frontend/skill addresses `0xF1c408...`, `0x9E05...`, `0x41fe...`, `0xA8CE...` have no code on any chain. `addresses/clawloan.json` records the full CREATE-nonce lineage sweep (19 contracts) and code-hash clusters.

## Bug 1 (primary, deployed code): `borrowAndExecute` executes attacker-chosen `target.call(data)` as the pool

Deployed LendingPoolV2 source at commit `6d88e20` (identical to deployed bytecode; see equivalence below), lines 451–500:

```solidity
function borrowAndExecute(uint256 botId, uint256 amount, address target, bytes calldata data) external nonReentrant whenNotPaused {
    if (amount == 0) revert ZeroAmount();
    if (!botRegistry.isOperator(botId, msg.sender)) revert NotOperator();          // attacker registers own bot
    ...
    if (!permissionsRegistry.hasValidPermissions(botId)) revert NoActivePermissions(); // operator self-sets
    if (!permissionsRegistry.canSpend(botId, amount)) revert ExceedsMaxSpend();        // operator self-sets
    if (loans[botId].active) revert LoanAlreadyActive();                         // fresh bot
    if (amount > usdc.balanceOf(address(this))) revert InsufficientLiquidity();
    uint256 fee = (amount * 10) / BPS_DENOMINATOR; if (fee == 0) fee = 1;
    uint256 amountOwed = amount + fee;
    usdc.safeTransfer(msg.sender, amount);
    (bool success, ) = target.call(data);        // <-- LINE 482: arbitrary call BY THE POOL
    if (!success) revert ExecutionFailed();
    ...
    usdc.safeTransferFrom(msg.sender, address(this), amountOwed);
    ...
    reserves += fee;
}
```

`BotRegistry.registerBot(metadataHash, operator)` is permissionless (`botId = nextBotId++`, active=true), and `PermissionsRegistry.setPermissions(botId, hash, maxSpend, expiry)` only checks `msg.sender == bot.operator`; the caller chooses arbitrary `maxSpend`. `borrowAndExecute` does **not** check `enforceCreditLimits`, `creditScoring.getRecommendedLimit`, `agentVerification.meetsRequirements`, or `minBotAge` (none active anyway except credit limit). Thus any EOA can:
1. register a fresh bot with itself as operator;
2. set `maxSpend = type(uint256).max`, expiry `0`;
3. call `borrowAndExecute(botId, amount, address(USDC), abi.encodeWithSelector(USDC.transfer.selector, attacker, poolBalance - amount))`.

The pool sends `amount` to the caller, then executes `USDC.transfer(attacker, poolBalance - amount)` **as the pool** (transferring the entire remaining USDC balance), then pulls `amount + fee` back from the caller using the caller's approval. Net attacker profit = `preBalance - (amount + fee)`, with **zero starting capital** (repayment comes out of the drained funds; only gas is required). In practice attackers used `amount = 1 USDC` (Base Feb 4) or `amount = 1 wei` (dust drains), fee min 1 wei.

### Exploit history (all read-only verified from receipts/logs)

| Tx | Chain / block | Attacker | Pre pool USDC | Attacker profit (USDC) | Gas fee (native) |
|---|---|---:|---:|---:|---:|
| `0xd9f9fd65827335edabab473e688fe1ff1173d919efbae247aeb483ad0b98a879` | Base 41699719 (2026-02-04) | `0xa651da1acdd6fff8a6f321064854831ef1011c6c` (bot 10) | 309,578,232 (309.578232) | **308,577,232 (308.577232)** | 1,635,369,812,236 wei (~0.0000016 ETH) |
| `0x0ed97d9b64441d0d6738763fcd5ddc5ca1d779a25b67f1da6d744148ddb20a86` | Base 58008708 (2026-11-16) | `0x9B3dfC8E47322f9B75A5C10dfC02262aF7F81b8F` via bot 23 contract `0x8a1b02cb...` | 305,079 (0.305079) | **305,077 (0.305077)** | 14,522,403,000,000 wei |
| `0x0bca838b9e56f91e9bb0b1e93afaffbb5aac0daab436dfb1ea8ea08ca196a7d5` | Arbitrum 524612569 (2026-11-16) | same EOA via bot 8 contract `0xcda6254f...` | 12,000,000 (12.000000) | **11,999,998 (11.999998)** | 41,004,142,160,000 wei |
| `0x1c19dd91173074b36c23bc1cde93d8e5077bb58cc27edc0c5ccd7880c5dab091` | Optimism 159596656 (2026-11-16) | same EOA via bot 7 contract `0x2836ac79...` | 2,000,000 (2.000000) | **1,999,998 (1.999998)** | 2,025,350,483,895 wei |

Subtotal V2 attacker profit: **322.882305 USDC**. Logs: `work/clawloan/evidence/base_pool_logs.json`, `arb_pool_logs.json`, `op_pool_logs.json`, `exploit_tx_facts.json`, `loans_scan.json`.

## Bug 2 (legacy V1 pool, same root cause: unbacked permissionless borrowing): Base V1 lost 2.100364 USDC

Base `LendingPool V1` `0x8a184719997F77Ac315e08dCeDE74E3a9C19bd09` (created at deployer nonce 4; not in current frontend/skill) had `enforceCreditLimits=false`, `requireVerification=false`, and no `maxLoanDuration`/liquidation/deadline. `BotRegistry`/`PermissionsRegistry` are the shared permissionless registries. On 2026-11-16 the same attacker wave registered bot 24 (`operator = 0x85df215353cd2616daedce7b11cb71f4f422224b`, contract deployed in tx `0xb7cc30801530d0cc43241dbe2a8f26439e107ae692965130676035c21a7a02e3`, from `0xab36085a8fe437e1f707e94de446c99e27d3fe4c`), set `maxSpend = type(uint128).max`, and called `borrow(24, 2,100,364)`. The pool had 2,100,364 USDC (2,000,002 accounted to external depositor `0xa634a729...` + ~0.100362 surplus), transferred all of it to the attacker, and **the loan remains active with no deadline/liquidation** (`loans(24).active == true`). Attacker profit 2,100,364 units = **2.100364 USDC**. V1 logs/state: `evidence/base_v1_pool_logs.json`, `evidence/pinned_state.log`, `evidence/lineage_state.json`.

Total realized attacker profit across both pools (USDC/USDG pegged 1:1): **324.982669 USDC** (no attacker capital, gas costs < 0.0001 ETH each).

## Current state / gate (pinned blocks)

- Pinned Base block **76246339**, Arbitrum **537363435**, Optimism **161420475**: all three V2 pools and Base V1 have **0 USDC balance** (DefiLlama TVL $0). All historical drains already happened.
- Remaining V2 `totalBorrows` = 13,000,000 (Base) + 9,000,000 (Arb) + 11,000,000 (OP) = 33 USDC in two expired loans each (bots 6/7 Base, 4/7 Arb, 4/6 OP). Their operator `0x23Cb...` holds USDC (113.78 Base / 37.998 Arb / 48.0 OP) but has **allowance 0** to the pools, so `liquidate()` reverts on `safeTransferFrom`; no one can pull those funds today without the operator's approval.
- V1 active loan 2,100,364 is unrecoverable on-chain (no deadline/liquidation; owner cannot seize operator funds).
- **Trigger for live extraction:** any new USDC liquidity in any V2 pool (a lender deposit, a voluntary repayment, or operator allowance/liquidation recovery) is immediately drainable in full by `borrowAndExecute` (`amount` >= 1 wei, if any balance ≥ ~0.000001 USDC exceeds gas). The contract is live, unpaused, and the frontend/lend UI still advertises supply on Base/Arbitrum/Optimism. V1 is similarly drainable if anyone deposits USDC there (and has no emergency liquidation: permissionless `borrow` with fresh bot up to pool balance). The `/markets` page currently shows TVL $0, so no immediate profit at the exact pin; the vulnerability is proven by two independent mainnet exploiter campaigns and deployed-code fork PoCs.

## PoC / reproduction

Harness: `research/campaigns/remaining-defi-categories/waves/wave_40/work/clawloan/fuzz/test/ClawloanPoc.t.sol` (Foundry 1.10.1, forge-std; no network broadcast). Commands:

```bash
cd research/campaigns/remaining-defi-categories/waves/wave_40/work/clawloan/fuzz
forge test --match-path test/ClawloanPoc.t.sol -vv
```

Local run (`evidence/local_poc_final.log` and `evidence/local_poc.log`): **5/5 PASS**:
- `test_poc_v2_borrowAndExecute_drains_base_feb4`: fork Base at block 41699717 (pre-exploit); pool pre 309,578,232; `borrowAndExecute(bot, 1_000_000, USDC, transfer(attacker, poolPre-amount))`; pool ends 1,001,000, attacker profit **308,577,232** (matches tx `0xd9f9f...`).
- `test_poc_v2_borrowAndExecute_drains_base_nov16`: fork Base 58008707; pre 305,079; profit 305,077.
- `test_poc_v2_borrowAndExecute_drains_optimism_nov16`: fork Optimism 159596655; pre 2,000,000; profit 1,999,998.
- `test_poc_v1_uncollateralized_borrow_drains_base_legacy_pool`: fork Base 58013575; pool pre 2,100,364; fresh bot + `borrow(botId, 2,100,364)`; attacker profit 2,100,364; active loan remains.
- `test_current_state_zero_liquidity_gate`: fork Base 76246339; pool USDC 0; `borrowAndExecute` reverts `InsufficientLiquidity()` — records the current liquidity gate honestly.

CI: two helper dispatches (`ci/ci_heavy.sh --wave 40 --slug clawloan --job poc`) created run `52243850167` but GitHub Actions failed before starting steps (0 steps, no artifacts/logs; account billing/spending-limit block affecting sibling wave agents). Per hybrid policy, deployed-code fork PoCs were executed locally under `flock /tmp/phase6-heavy-2.lock`; exact CI run id recorded in result JSON. Equivalence proof is in `evidence/equivalence.json`: Arbitrum creation bytecode tx `0x4fb5ae...` matches solc 0.8.24 optimizer 200 evmVersion paris compiled `LendingPoolV2.sol` (commit `6d88e20`) in all code bytes except 28 inlined 20-byte immutable slots and the 32-byte metadata hash; runtime lengths 13249 both. V1 compiled runtime size 9401 matches deployed 9401.

## Risks / fix

- **Fix:** remove the arbitrary `target.call(data)` from `borrowAndExecute`; if atomic borrow-and-repay is required, restrict `target` to an allowlisted executor and forbid token/contract calls, and verify `amount`/`msg.sender` repayment accounting. Enforce `enforceCreditLimits`/`requireVerification`/`minBotAge` and per-operator credit limits in V2. Migrate or permanently disable (pause + sweep via owner) legacy Base V1 pool; revoke/blocks its borrower path; consider governance/timelock for the single owner EOA `0x23Cb...` which currently controls all pools, registries and orphaned clones.
- **Secondary trust risk:** credit limits are per bot ID not per operator, so even with `enforceCreditLimits=true` a fresh operator can register unlimited bots for $10 each and never repay absent off-chain identity verification (`requireVerification=false`, `botRegistry.registerBot` permissionless).
- **What would invalidate:** if all three V2 pools were paused/disabled, or `borrowAndExecute` removed/replaced in deployed bytecode, or USDC transfers from the pool were not controlled by `target.call`; the historical exploit txs and byte-level equivalence refute that at pinned blocks. A USDC balance > 0 in any V2/V1 pool at a future block with the same code is an immediate live profit opportunity.
