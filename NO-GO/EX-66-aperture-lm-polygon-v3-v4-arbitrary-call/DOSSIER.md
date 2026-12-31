# Aperture LM — live residual arbitrary-call approval drain on Polygon (`aperture-lm`)

- **Verdict:** `EXTRACTABLE` — confidence **HIGH**
- **Protocol / category:** Aperture LM (Aperture Finance) / Liquidity Manager (`farm-leverage`)
- **Chains:** primary live finding on **Polygon** (chain id 137); the same Aperture V3/V4 instant-liquidity family was exploited on 2026-01-25 across Ethereum, Arbitrum and Base (DefiLlama hacks lists the protocol as **Aperture LM**, $3.67M). Legacy Avalanche PDN vaults and Terra Classic manager were also audited (legacy vaults are paused and hold idle-only balances with zero Homora debt).
- **Pinned block:** Polygon **99,457,318** (`0x5ed9926`); Ethereum 26,680,785; Arbitrum 535,477,906; Base 73,504,389; Avalanche 103,735,000; Scroll 37,032,500.
- **No EX number assigned** (parent assigns campaign EX IDs).

## Primary addresses

| Role | Address |
|---|---|
| Vulnerable V3/V4 instant-liquidity contract (Polygon) | `0xD83d960deBEC397fB149b51F8F37DD3B5CFA8913` (runtime 19,443 bytes, closed source) |
| Deployer / CREATE2 factory | `0xbeef63ae5a2102506e8a352a5bb32aa8b30b3112` / `0x13b0D85CcB8bf860b6b79AF3029fCA081AE9beF2` (deployment block 80,238,140, tx `0x677bf43002d63fac650d7f85814aceb0d95a72de398a4a99bdcbb447ba3e5304`) |
| Victim with live allowance and balance | `0x8470138B6B0C8125853564ece64be21b738819FB` |
| Drained token (SHIB PoS) | `0x6f8a06447Ff6FcF75d803135a7de15CE88C1d4ec` (18 decimals) |
| SHIB/WETH Uniswap V2 pair used for exit | `0x5d7ef765943857649F80907B857358d29aBa3bEB` |
| Wrapped native token on Polygon | WMATIC `0x0d500B1d8E8eF31E21C99d1Db9A6444d3ADf1270` |
| Uniswap V3 pool used by the mint flow | SUSHI/WMATIC fee 500 `0x9d5677898dc43a40e18595f5c61ec97dc2306f38` |
| Uniswap V3 factory | `0x1F98431c8aD98523631AE4a59f267346ea31F984` |

Official Aperture Finance affected V3/V4 contract list (26 contracts across Ethereum, Optimism, BSC, Unichain, Polygon, Manta, Base, Arbitrum, Avalanche, Scroll) was recovered from Revoke.cash's Aperture exploit page and BlockSec's post-mortem; all 26 are recorded in `addresses/aperture-lm.json` and `waves/wave_13/work/aperture-lm/evidence/v3v4_affected_contracts.json`.

## Bug

Aperture's closed-source V3/V4 instant-liquidity helper (`0x67b34120`) takes a user-supplied tuple containing a **target address** and **calldata bytes**, and executes a low-level call to that target from the Aperture contract's own context without constraining the target or selector. The contract previously received ERC-20 and ERC-721 approvals from users for its legitimate mint/add-liquidity/reinvest flow. Because existing infinite allowances remain in place, an attacker can set the target to a token contract and the calldata to:

```solidity
token.transferFrom(victim, attacker, amount)
```

The call is executed by `0xD83d...` itself, so `transferFrom` spends the victim's standing allowance. This is the same root cause documented by BlockSec/SolidityScan for the 2026-01-25 incident (Ethereum representative exploit tx `0x8f28a7f604f1b3890c2275eec54cd7deb40935183a856074c0a06e4b5f72f25a`). The vulnerability is still present in the deployed Polygon bytecode; the only difference for this finding is that a Polygon approver still has a live max allowance and non-zero SHIB balance at the pinned block.

## Path (unprivileged, executable now)

1. Attacker calls `0xD83d960deBEC397fB149b51F8F37DD3B5CFA8913` function `0x67b34120` with `msg.value = 100 wei`, using the normal V3 mint tuple layout but replacing:
   - target address (word 26 in the historical exploit calldata) with SHIB `0x6f8a...`;
   - inner calldata (word 29+) with `transferFrom(0x8470138B..., attacker, 807849862699880000000000)`;
   - deadline with a future value;
   - pool token/fee fields with a valid Polygon pool: token0=SUSHI `0x0b3F...`, token1=WMATIC `0x0d50...`, fee=500, ticks 8000..9000 (above current tick 7382, so the tiny 100-wei WMATIC mint requires no token0 and succeeds).
2. The contract wraps the 100 wei into WMATIC, reads the valid SUSHI/WMATIC pool, and reaches the unvalidated target call. SHIB sees `msg.sender == 0xD83d...`, which has an unlimited allowance from the victim, and transfers the full **807,849.86269988 SHIB** to the attacker.
3. The contract completes its remaining mint/approval-reset flow and returns success.
4. Attacker transfers the stolen SHIB to the Uniswap V2 SHIB/WETH pair and calls `swap(0, amountOut, attacker, "")`, receiving **0.0015197042110072 WETH**.

No owner, governance, signature, whitelist, or privileged role is used. The only precondition is the victim's existing approval and balance, both live at pinned block 99,457,318.

## Before / after state (Polygon block 99,457,318)

| Quantity | Before | After |
|---|---:|---:|
| Victim SHIB balance | `807849862699880000000000` wei (807,849.86269988 SHIB) | `0` |
| Victim allowance to `0xD83d...` | `type(uint256).max` | unchanged (`type(uint256).max`) |
| Attacker SHIB (after D83d call) | `0` | `807849862699880000000000` |
| Attacker WETH after V2 swap | `0` | `1519704211007200` wei (0.0015197042110072 WETH) |
| SHIB remaining after swap | — | `0` |
| `0xD83d...` native / SHIB balances | `0` / `0` | `0` / `0` |

PoC log: `waves/wave_13/work/aperture-lm/evidence/polygon_poc.log`.

## Economics (Polygon block 99,457,318)

| Item | Value |
|---|---:|
| SHIB drained | 807,849.86269988 SHIB |
| WETH realized via V2 pair | 0.0015197042110072 WETH |
| ETH/USD reference (Chainlink at Ethereum block 26,680,785) | $1,797.88 |
| Gross value | **$2.7322** |
| PoC gas (full two-step exploit + swap) | 788,457 gas |
| Polygon base fee at pin | 250 gwei |
| Native gas cost | 0.19711425 POL |
| POL/USDC market price at pin (WMATIC/USDC V2 reserves) | $0.056147 |
| Gas cost USD | **$0.0111** |
| **Net USD** | **$2.7212** (positive after gas; no flash loan, no capital lockup; native outlay 100 wei) |

At 2× gas price the net is still ≈ $2.71; at 10× gas price (base fee 2,500 gwei) the net is still ≈ $2.62. The trade is tiny but strictly positive after gas and is independently reproducible on a pinned Polygon fork. (Realized SHIB sale is via the 0.3% Uniswap V2 fee pool; if the pool is traded ahead of execution, slippage reduces the WETH output.)

## Scope / residual checks on other chains

Full lineage sweep found the legacy Avalanche deployer `0xbeef63...` also created:

- **146 Avalanche contracts** (19 680-byte ERC-1967 proxies: active manager + 16 PDN vaults + extra zero-value Aperture product proxy + old unconfigured zero-value vault; 3 vault implementations; manager implementation; adapter; oracle; 4 linked libraries; 129 runtime codehash clusters). The 16 active vaults are **paused since 2023** and hold idle stable/asset balances only; all 16 Homora positions have zero collateral and zero borrow; the 61 vault selectors were called by an unprivileged attacker across all 16 vaults and the 28 manager selectors were fuzzed with no gain.
- **Terra Classic** code_id 5025 manager `terra1ajkmy2c0g84seh66apv9x6xt6kd3ag80jmcvtz` (holds 66,000,010 uusd) and code_id 5026 manager `terra1jvehz6d9gk3gl4tldrzd8qzj8zfkurfvtcg99x`; local artifact SHA-256 hashes exactly match on-chain `data_hash` (`48e50c...` and `2f5545...`). Admin-gated execute paths, verified Wormhole VAA replay-guarded processing, and user-funded `InitiateOutgoingTokenTransfer` leave no unprivileged path to the 66 uusd balance.
- **15 Arbitrum contracts** created directly by `0xbeef...`: Aperture Staking V1 position/vesting/claim contracts; value-bearing ones include `0xf9bb...` (3,894.772551 USDC + 917,345.538655 APTR, 590 positions), `0x5ec344...` (95,181.884806 APTR), `0xa68a...` (5 USDC+5 USDT), `0x3488...` (0.1 ETH+0.908 USDC), `0xa404...` (0.939 USDC). Staking deposits are terminated (`terminationTimestamp` 1,725,490,136 < current), position claim/end functions revert for non-owners, `withdraw`/`withdrawAll`/`setTerminationTimestamp` are owner-only (Safe `0x1453...`), and standard ERC-721 transfer/approve checks reject unapproved callers.
- **Aperture V3/V4 affected contracts across 10 chains:** all 26 official addresses have live code and zero native balance/common-token balances; live approval scans found no valuable live allowances on Ethereum (only paused TRU `0x18ce...` `ERC20Pausable: token transfer while paused` and empty Uniswap V3 positions), Arbitrum (189 empty Uniswap V3 positions), Base (51 empty Uniswap V3 positions; top-324 major-token holders had zero allowance), Avalanche (empty positions), Scroll (dust WETH 0.000001994 WETH + empty position), and Polygon (the SHIB finding above). Optimism, BSC, Unichain and Manta official addresses were code/value checked, but free explorer log APIs blocked exhaustive historical approval-log enumeration; that is a residual discovery limitation for those chains, not a blocker for the live Polygon hit.

## Risks / limits

- The victim may revoke the SHIB approval or move the SHIB balance before the transaction lands.
- Polygon L1 base fee can spike; the finding remains net-positive up to roughly a 25,000× base-fee multiple at the current WETH value.
- The exit swap has price impact in a thin SHIB/WETH Uniswap V2 pool; PoC measures the actual realized WETH output, not a mark-to-market estimate.
- The vulnerability is in a closed-source contract; behavior is proven directly against the deployed Polygon bytecode on a fork, using the calldata layout reconstructed from the historical exploit trace and adapted to a valid Polygon V3 pool.
- Other users/victims may have other live approvals; this dossier reports one verified live instance, not an aggregate bound.

## Reproduction

```bash
cd research/campaigns/remaining-defi-categories/waves/wave_13/work/aperture-lm/fuzz
forge test --fork-url https://polygon.gateway.tenderly.co \
  --fork-block-number 99457318 \
  --match-test test_live_polygon_shib -vvv
```

Files:

- PoC: `waves/wave_13/work/aperture-lm/fuzz/test/PolygonExploitPoC.t.sol`
- Log: `waves/wave_13/work/aperture-lm/evidence/polygon_poc.log`
- Economics: `waves/wave_13/work/aperture-lm/evidence/economics.json`
- Residual scan: `waves/wave_13/work/aperture-lm/evidence/v3v4_residual_scan.json`
- Legacy state: `waves/wave_13/work/aperture-lm/evidence/state_pin_103735000.json`
- Legacy row/fuzz/invariant logs: `rows.log`, `fuzz_1000.log`, `invariant_2000.log` in the same evidence directory
- Address set: `addresses/aperture-lm.json`
- Sources: BlockSec "17M Closed-Source Smart Contract Exploit: Arbitrary-Call Vulnerability in SwapNet and Aperture Finance" (2026-01-28); Aperture Finance X incident notice 2026-01-25; Revoke.cash Aperture exploit page.
