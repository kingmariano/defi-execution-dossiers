# Ethereum Classic Stable Dollar (Djed Legacy Deployments) — zero-supply reserve-coin drain

**Campaign:** remaining-defi-categories (wave 17, agent 19)
**Target:** `ethereum-classic-stable-dollar` (queue rank 837)
**Chain:** Ethereum Classic (chain id 61)
**Pinned block:** 25,981,500 (timestamp 2026-12-23T10:11:55Z, hash `0x454f62af2a480f73c6628abb2f7e360c651d06c13d5d5b245b8e24642c608e22`)
**Severity:** High (direct value extraction from six live value-holding deployments; ~2.98 ETC / ~$14.6 at risk; small absolute value)
**Confidence:** High (code trace + deployed-state fork PoC at pinned block)

## Addresses

Main ECSD deployment (not directly drainable by this path; sRC = 303.009991 > 0):

- Djed main: `0xCc3664d7021FD36B1Fe2b136e2324710c8442cCf` (ERC20 children: StableCoin `0x5A7Ca94F6E969C94bef4CE5e2f90ed9d4891918A`, ReserveCoin `0x3bA6cC216604d917D1f0007C377C16f8cE720098`; oracle `0x2fd961e20896e121EC7D499cC4F38462e286994A`; HebeSwap ref `0x148a40ddb8cb3edd76319e81be3fe6c072853b2a`)
- Deployer EOA: `0xBf7bA8c120AF5881219d98326Fbea39168735470`

Vulnerable legacy deployments (same deployer, same Djed code family, all created by the deployer on ETC mainnet, all have `stableCoin.totalSupply() == 0` and `reserveCoin.totalSupply() == 0` and hold ETC):

| Djed contract | ETC reserve at pin | PoC attacker profit | StableCoin / ReserveCoin children |
|---|---:|---:|---|
| `0x621e39a1A4e64f6C3279e55d6EAc97B7Ee8A37b5` | 0.003047226621416765 | 0.002984055722156024 ETC | `0xbbe2...877` / `0x9390...d52` |
| `0xC45C9E450a1Cbe0A9EF675A8d1a0aDd454E5e6FD` | 0.012626586294416244 | 0.012419725000004297 ETC | `0xe91b...f4d` / `0x6b14...40f` |
| `0x0699c23A6CAB375DA8368702372f5EC005371Ee0` | 1.000000000000000000 | 0.982480043750000626 ETC | `0xf1ec...a66` / `0x8453...2b6` |
| `0x5F510FBB62F4c5b9edcA9fD86cF47eF43207ed6A` | 1.000000000000000000 | 0.982480043750000626 ETC | `0x0dd5...2e1` / `0xa12e...c01` |
| `0x44336c9E7376293fACe767Dc8E85910BeE71C792` | 1.000000000000000000 | 0.982480043750000626 ETC | `0xcb79...04e` / `0x8a0e...175` |
| `0x847CceD1eF8Dde95FaB8Eb11B281aAA23Dd014D6` | 0.015152648023335864 | 0.014867520432938432 ETC | `0xc015...348` / `0x1888...861` |

Total reserve: **3.030826460939169 ETC**. Total PoC profit: **2.977711432405101 ETC** (≈ **$14.64** at the live ETC price $4.917/ETC; remaining ~3% is the protocol fee/treasury fee retained). Seed capital: 0.001 ETC per contract (6,000,000,000,000,000 wei total). Gas on ETC is ~1–2 gwei; each exploit is two calls (~250k gas total), so gas cost is < 0.0005 ETC. No flash loan, keeper, oracle print, victim, or privileged role required — executable now.

## Bug

Djed's reserve coin (RC) price uses `rcInitialPrice` whenever `reserveCoin.totalSupply() == 0`:

```solidity
function rcBuyingPrice(uint256 _scPrice, uint256 _currentPaymentAmount) internal view returns (uint256) {
    return reserveCoin.totalSupply() == 0
        ? rcInitialPrice                 // 1e18 = 1 ETC per whole RC, regardless of accumulated equity
        : Math.max(rcTargetPrice(...), rcMinPrice);
}
```

On the six legacy deployments, `stableCoin.totalSupply() == 0` (so `L = 0`) and `reserveCoin.totalSupply() == 0`, while the contract already holds ETC reserve (`R > 0`). Because:
- `rcBuyingPrice` returns `rcInitialPrice = 1e18` (1 ETC per whole RC) for the first RC buyer;
- `rcTargetPrice` on sale is `E * 1e6 / sRC`, where `E = R - L = R` (since `sSC = 0`), and `sRC` is only the tiny amount the attacker just minted;
- `sellReserveCoins` burns the attacker's RC and pays `value = amountRC * rcTargetPrice / 1e6 = R` minus fees;
- `isRatioAboveMin` after the sale is trivially satisfied because `stableCoin.totalSupply() == 0` makes the right-hand side zero;
- the `thresholdSupplySC` bypass (`stableCoin.totalSupply() < thresholdSupplySC`) also disables the tx-limit and max-ratio checks.

a 0.001 ETC seed buys ~0.0009825 whole RC at 1 ETC/RC, and selling that RC immediately values it against the **entire pre-existing ETC reserve** (e.g. 1 ETC), paying the attacker ~0.9825 ETC.

This is the classic "reserve currency initial price when reserve supply is zero" issue (Djed class STB-05/STB-01) on the legacy deployments. The main ECSD deployment has `reserveCoin.totalSupply() == 303,009,991` (303.009991 RC), so `rcBuyingPrice` uses `max(E/sRC, rcMinPrice)` and the same sequence loses fees (tested: -3.23e15 wei on a 0.0001 ETC round trip).

## Exact path

1. Attacker starts with 0.001 ETC and an address able to receive ETC (EOA or contract).
2. Call `Djed.buyReserveCoins{value: 0.001 ether}(attacker, 0, attacker)`.
   - `scPrice(msg.value)`: `sSC == 0`, so returns oracle target price `69,389,154,998,905,322`.
   - `rcBuyingPrice=1e18` (sRC==0) → `amountRC = amountBC * 1e6 / 1e18` (≈982 raw RC units).
   - `amountBC = value - protocolFee - fUI - treasuryFee` (fee 1.5% on older four, 1.25% on the two latest legacy) > 0, `amountRC > 0`.
   - Mint RC to attacker; `isRatioBelowMax` bypassed because `stableCoin.totalSupply() == 0 < thresholdSupplySC`.
3. Call `Djed.sellReserveCoins(amountRC, attacker, 0, attacker)`.
   - `scPrice(0)` = oracle target (sSC==0).
   - `rcTargetPrice = R(0) * 1e6 / amountRC`, so `value = amountRC * rcTargetPrice / 1e6 = R(0)` (the full contract balance including the attacker's seed).
   - `amountBC = value - fees`; RC burned; ETC transferred to attacker; `isRatioAboveMin` passes with `sSC == 0`.
4. Net: attacker receives ~98.2%–98.5% of the contract's entire ETC reserve; contract is left only with the retained ~1.5%–2% fee.

## State before/after (D3 `0x0699...` at pinned block, 1 ETC reserve)

| | Before | After exploit |
|---|---:|---:|
| Djed ETC balance | 1.000000000000000000 ETC | ~0.015 ETC (retained fee only) |
| SC total supply | 0 | 0 |
| RC total supply | 0 | 0 (attacker minted then burned) |
| Attacker ETC | start | start + 0.982480043750000626 ETC |
| Treasury fee recipient `0xBC80...` | 4.2576 ETC | + ~0.0025 ETC (from fee on sale) |

## Economics

- Seed cost: 0.001 ETC per contract (6e15 wei total; recoverable inside `value`, so net cost is just gas + fee).
- Gross extraction: all six reserves, 3.030826460939169 ETC.
- Net attacker profit after protocol fee: 2.977711432405101 ETC ≈ $14.64 at $4.917/ETC.
- Gas: ~250k gas total for buy+sell per contract, ~1 gwei on ETC → ~0.00025 ETC per contract, < 0.002 ETC total. Net is strongly positive.
- Capital lockup: none (atomic per contract two-call sequence; no cooldown, no flash loan needed).

## PoC

- Test: `research/campaigns/remaining-defi-categories/waves/wave_17/work/ethereum-classic-stable-dollar/fuzz/test/EcsdExploit.t.sol`
- Run: `ETC_RPC_URL=https://geth-at.etc-network.info forge test --match-path test/EcsdExploit.t.sol -vv`
- Result: all six `test_exploit_D1..D6` passed at block 25,981,500 with the exact profits above; `test_main_contract_notDrainableByReserveSeed` passed with a loss of `3230585661661` wei on the main ECSD contract.
- Live-state check at latest ETC block (25,981,801): all six deployments still hold the same reserves and have `sSC = 0`, `sRC = 0`.

## Risks / caveats

- The path only drains the six legacy deployments (~3.03 ETC); the main ECSD contract holding 312.18 ETC is not drainable by this path because its RC supply is nonzero (303.009991 RC) and its main SC supply is 1,498.899987. The legacy deployments are deployer-created siblings from the same Belus-ECSD code family; they were not listed in the DefiLlama adapter currently (DefiLlama TVL counts the main Djed reserve), but they are live value-holding deployments from the target lineage and are unprivileged-extractable.
- Permissionless; no role/allowlist/whitelist gate on `buyReserveCoins`/`sellReserveCoins`; oracle is live (though stale) and returns a valid price.
- The main contract's stale HebeSwap ETC/USDT feed (last resolve 2025-04-07) is a separate risk; not directly extractable from the main contract at current state and not counted as an EX path.

## Reproduction summary

1. Use an ETC archive/state endpoint at block 25,981,500 (or latest; state unchanged). `geth-at.etc-network.info` served the fork; `etc.etcdesktop.com` matched code sizes at latest.
2. Call `buyReserveCoins{value: 0.001 ether}(attacker, 0, attacker)` and then `sellReserveCoins(<attacker RC balance>, attacker, 0, attacker)` on any of the six addresses above.
3. Compare attacker ETC before/after; expect ≈ reserve × (1 − fee) gain.
