# Papparico Finance — 1-wei first vault deposit mints 5 FPP, permissionlessly cashed out through BullishPools

- **Campaign / track:** remaining-defi-categories, `farm-leverage`
- **Target:** Papparico Finance (`papparico-finance`, queue rank 1913, category `Farm`, chain Cronos)
- **Verdict:** EXTRACTABLE (confidence MEDIUM — deployed-code proof, positive net USD at pinned gas/token prices, modest economic value)
- **Pinned state:** Cronos mainnet chain id 25, block **114413199** (`0x6d1ce8f`, hash `0x5eecb62a3b28677c36245965518ee4dee9113732086faf8dcc09382a556bbc3`, timestamp 1798433975; block gas limit 60,000,000, baseFee 375 gwei, eth_gasPrice 378.75 gwei)
- **Status:** live deployed protocol; 26 backend-listed contracts + 86 lineage rows in `addresses/papparico-finance.json`

## Addresses

Core contracts involved:

| Contract | Address | Runtime evidence |
|---|---|---|
| `PapparicoVaults` | `0x828cc5d75594e4d0d072566cc07f64e863a0d11e` | Sourcify exact_match; runtime hash `0x9f94e97e...c75686`; block 13551205 |
| `PapparicoFrequentPlayerPoints` (FPP) | `0x1e5bedf6888981773e4b860d1e8c5b87f17282aa` | Sourcify exact_match; runtime hash `0x84cedcb4...7ce6d` (current FPP, block 12911522) |
| `PapparicoBullishPools` | `0xb1cf500235da7dcd457ab5b803d6c94c1a87a234` | Sourcify exact_match; runtime hash `0x638609d3...f71766`; block 15519334 |
| `PapparicoToken` PPFT | `0x59bafb7168972ecca5e395f7da88e71ece47a260` | Sourcify exact_match |
| MERY token | `0x3b41b27e74dd366ce27cb389dc7877d4e1516d4d` | enabled Bullish pool 33423211, ratio 4150e18 / FPP, balance 982,050 MERY at pin |
| CORGIAI token | `0x6b431b8a964bfcf28191b07c91189ff4403957d0` | enabled Bullish pool 76523211, ratio 55e18 / FPP, balance 62,120 CORGIAI at pin |
| xPPFT token | `0x961105dd9be34b64a27251d72b6d8f086847bc1c` | enabled Bullish pool 32168512, ratio 5e18 / FPP, balance 53,615 xPPFT at pin; no DEX pair |
| WCRO | `0x5c7f8a570d578ed84e63fdfa7b1ee72deae1ae23` | WCRO/PPFT VVS pair `0xb036145476ad16782ec05c7ec340d7e3ce6d09b7` used for real PPFT acquisition in PoC |
| VVS Router | `0x145863eb42cf62847a6ca784e6416c1682b1b2ae` | swapExactETHForTokens used in PoC to acquire PPFT |

## Bug

`PapparicoVaults.deposit(uint256 _amount, VType _vType)` awards frequent-player points once per address with no minimum deposit or anti-sybil gate:

```solidity
if (userIds[msg.sender] == 0) {
    ++idCounter;
    userIds[msg.sender] = idCounter;
    users.push(msg.sender);
    frequentPoints.addPoints(msg.sender, calculateFrequentPlayerPoints(_vType)); // V_48M => 5 FPP
}
```

`PapparicoFrequentPlayerPoints.usePoints` is callable by `PapparicoBullishPools` (has `TARGET_BENEFIT`), and `PapparicoBullishPools.cashback(poolId, fppAmount)` converts FPP to the pool's cashback token at a fixed ratio. Thus any freshly-created address (e.g., a CREATE2 child constructor) can:

1. receive 1 wei PPFT (pre-funded by factory),
2. `approve(Vaults, 1)` and `deposit(1, V_48M)` → receives **5 FPP** (first deposit),
3. call `cashback(33423211, 5)` → receives **20,750 MERY**,
4. optionally spend leftover FPP on `cashback(76523211, 4)` → **220 CORGIAI**,
5. transfer MERY/CORGIAI to the attacker.

The root-cause check `test_rootCause_firstDepositGives5FPP_andSecondGivesNone` confirms: first 1-wei deposit gives 5 FPP; a second 1-wei deposit from the same address gives 0 additional points (so the exploit scales by fresh addresses, not repeated calls). `deposit(0, ...)` reverts (`Gt0`), and `cashback` without accrued points reverts (`NEnoughPoints`).

## Path / trigger

1. Attacker swaps a tiny amount of CRO to PPFT on VVS (0.001 CRO yields ~663 PPFT; only 48 wei PPFT is needed for 48 child addresses; leftover PPFT refunded).
2. `DrainFactory` is deployed once (~1,054,856 EVM gas + 90,104 intrinsic/calldata).
3. `DrainFactory.attack(maxMeryChildren, extraCorgiChildren)` swaps `msg.value` CRO to PPFT, then for each child:
   - computes CREATE2 address from `Child` initcode,
   - transfers 1 wei PPFT to that address,
   - deploys `Child`, whose constructor calls `approve`, `Vaults.deposit(1, 4)`, one or two `BullishPools.cashback(...)` calls, and transfers tokens to `msg.sender`.
4. Loop: 47 full children each spend 5 FPP on pool 33423211 → 20,750 MERY each; then the 48th child spends 1 FPP on MERY (4,150 MERY) and 4 FPP on CORGIAI (220 CORGIAI), because 2,650 MERY is below the 4,150 MERY minimum for 1 FPP and stays stranded.
5. Tokens are sent directly to attacker.

## Before / after state at pinned block

| State | Before | After (local fork execution) |
|---|---:|---:|
| Bullish MERY balance | `982050000000000000000000` (982,050 MERY) | `2650000000000000000000` (2,650 MERY) |
| Bullish CORGIAI balance | `62120000000000000000000` (62,120 CORGIAI) | `61900000000000000000000` (61,900 CORGIAI) |
| Attacker MERY | 0 | `979400000000000000000000` (979,400 MERY) |
| Attacker CORGIAI | 0 | `220000000000000000000` (220 CORGIAI) |
| Vault PPFT balance / `totalDepositedAllUsers` | `16784110062364035205231605243` / `16069704482523197367267937032` | +48 wei deposits from the 48 child addresses |
| Vault `idCounter` | `384` | `432` (+48 first-time users) |
| FPP `totalPointsUsed` | `9133` | `9373` (+240 FPP, all 48 children × 5) |
| FPP roles | `hasRole(SOURCE_BENEFIT, Vaults)=true`, `hasRole(TARGET_BENEFIT, BullishPools)=true` | unchanged |

No vault principal or other user's funds are touched: only 48 wei PPFT is added to Vaults and the BullishPools cashback token balances (which are protocol-funded incentive balances) are reduced by 979,400 MERY and 220 CORGIAI. The 48 child deposits are locked for 48 months (attacker voluntarily leaves 1 wei each).

## Economics at pinned state

Inputs:

- CRO price: **$0.03194150045480564** (DefiLlama, timestamp 1798438973)
- MERY price: **$0.000001268831899236158** (DefiLlama, timestamp 1798430889)
- CORGIAI price: **$0.000017622681930708474** (DefiLlama, timestamp 1798438988)
- Gas price at pin: **378.75 gwei** (`eth_gasPrice`; baseFee 375 gwei), so gas cost per gas = `378.75e-9 CRO * $0.03194150045 = $1.2098e-8`
- Measured gas (`test_exploit_drainMery_andLeftoverCorgiai`):
  - factory deploy execution: `1,054,856`; deploy tx intrinsic + 4,526-byte creation calldata (276 zero / 4,250 non-zero): `21,000 + 69,104 = 90,104`; deploy total `1,144,960`
  - attack execution (48 children inside one tx): `22,440,114`; attack tx intrinsic + 68-byte calldata: `21,000 + 332 = 21,332`; attack total `22,461,446`
  - **total gas = 23,606,406**, gas cost = `8.940926 CRO` = **$0.2855866**
- Realized token value:
  - `979,400 MERY * $1.268831899e-6 = $1.2426940`
  - `220 CORGIAI * $1.762268193e-5 = $0.0038770`
  - **gross = $1.2465710**
- **Net at pin = $1.2465710 − $0.2855866 = +$0.9609844** (about +$0.959 after a conservative extra 150k-gas realization swap; the 0.001 CRO swap input is returned as ~663 PPFT dust worth ~$0.000032, so it does not change positivity).

Marginal extra CORGIAI children were specifically measured to shun unprofitable looping: 10 extra 275-CORGIAI children consumed `4,572,210` gas (`457,221` gas/child = `$0.005531` cost) while paying `$0.004846` (net **−$0.000685/child**). Therefore the optimal attack stops at 48 children (one shared pass yields MERY + 220 CORGIAI) and does not drain the remaining 61,900 CORGIAI or 6,934,020 PPFT (the PPFT pool requires ~970 addresses at 7,150 PPFT each and is gas-negative; xPPFT has no DEX pair/price and also requires ~2,144 addresses, gas-negative).

The permissionless nature and positive net at the pinned block satisfy the campaign's "positive-net secondary finding" rule. The finding is intentionally classified **MEDIUM** confidence because the absolute profit is small (~$0.96) and gas/token prices can flip it; it remains a real deployed-code extraction at the pinned state.

## PoC / reproduction

- Harness: `waves/wave_39/work/papparico-finance/fuzz/test/PapparicoFPP.t.sol` (Foundry 1.10.1, solc 0.8.19, optimizer 200, evm_version paris)
- Full local fallback log: `waves/wave_39/work/papparico-finance/evidence/local-full.log` — **6/6 tests PASS** in 534 ms (with warm local caching RPC proxy), including:
  - `test_pinnedState` (asserts block, Vaults totals, PPFT/MERY/CORGIAI balances, FPP roles/ratios)
  - `test_rootCause_firstDepositGives5FPP_andSecondGivesNone` (real 0.001 CRO → VVS swap, approve, two deposits)
  - `test_depositZeroReverts_and_cashbackWithoutPointsReverts`
  - `test_exploit_drainMery_andLeftoverCorgiai` (48 children, balances and gas logs above)
  - `test_exploit_extra_corgiai_marginal_gas_only` (marginal gas comparison)
  - `test_exploit_with_one_extra_corgiai_child`
- Run command at pin: `FORK_URL="https://cronos.drpc.org" forge test -vv` (local fork only, no broadcasts; `FORK_URL` may point to any Cronos archive RPC; a local caching proxy was used because public endpoints rate-limited during concurrent audits).
- CI attempt via `ci/ci_heavy.sh --wave 39 --slug papparico-finance --job poc`: GitHub Actions run **52240135402** failed before job start with billing error (`recent account payments have failed or your spending limit needs to be increased`), identical to other wave-39 CI attempts; local locked fallback executed the same harness. Note: the first local run was queued behind other agents' lock; with the RPC proxy cache the suite runs in <1 s.
- Equivalence: fork executes the exact deployed runtime bytecode at block 114413199; Vaults/BullishPools/FPP are Sourcify exact_match with runtime code hashes recorded in `addresses/papparico-finance.json` and `recon/sourcify_meta.json`. No reimplementation is used for target logic; the only test-added contracts are the attacker `DrainFactory`/`Child`.

## Risks / limitations

- **Economic:** ~$0.96 net at pin; if gas price rises above ~$0.004/gas‑unit equivalent or MERY price falls >~70%, exploit turns unprofitable. The MERY pool is the only profitable target; CORGIAI full pool is gas-negative at pin, PPFT pool is gas-negative, xPPFT has no market.
- **State:** MERY pool will be left with 2,650 MERY dust (below 4,150 MERY/1 FPP); CORGIAI pool leaves 61,900 CORGIAI; the exploit is repeatable whenever new cashback tokens/funds are added to enabled pools with a positive ratio.
- **Privilege/trust:** Papparico deployer `0x383766...` is the admin/operator of core contracts (EOA-controlled roles; `hasRole(DEFAULT_ADMIN_ROLE, deployer)=true`). Admin can disable pools (`setPoolEnabled`) or change ratios; not needed for the exploit at pin because MERY/CORGIAI pools are enabled with balances. No governance approval or whitelist is needed by attacker.
- **No private keys / no mainnet tx** were used; all execution was on a local fork.

## Fix direction

Require a minimum deposit value or cap FPP per unit deposited (e.g., only award FPP proportional to `depositValue` above a threshold, or require KYC/allowlist/one-time nonce with real cost), and/or make `PapparicoBullishPools.cashback` verify that the FPP was earned from value above the cashback value. Also add per-address cooldown/anti-sybil for first-deposit points.
