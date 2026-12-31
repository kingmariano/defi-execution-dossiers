# ICHI — legacy ICHIVault first-depositor share inflation (deployed bytecode PoC)

- Campaign target: `ichi` (wave 4, agent 13, queue rank 175)
- Track/category: `farm-leverage` / Liquidity Manager
- Chain: Ethereum (same legacy 0.7.6 vault code is deployed by ICHI vault factories across 20+ chains; see `addresses/ichi.json`)
- Verdict: **EXTRACTABLE** (confidence HIGH)

## Addresses / source

| Role | Address | Evidence |
|---|---|---|
| Legacy factory (Ethereum) | `0x5a40DFaF8C1115196A1CDF529F97122030F26112` | DefiLlama adapter `projects/ichifarm/index.js`; Etherscan V2 `getSourceCode` (`ICHIVaultFactory`, solc 0.7.6, source includes `contracts/ICHIVault.sol`); created block 13,671,610 |
| Vulnerable deployed vault used for PoC | `0x2e39d3dAbF280E51a5FB20983Ae68884E5ebAE2a` | `ICHIVault` AUSD/USDT, created from old factory at block 20,630,501 (legacy factory `ICHIVaultCreated` log #94); first deposit at block 20,630,546 |
| Token0 / accepted deposit token | `0x00000000eFE302BEAA2b3e6e1b18d08D69a9012a` (AUSD, 6 decimals) | `token0()`/`allowToken0() == true`, `allowToken1() == false` on the vault |
| Token1 | `0xdAC17F958D2ee523a2206206994597C13D831ec7` (USDT) | `token1()` on the vault |
| Uniswap V3 pool | `0xe56f322182834d4b9Bc7E39d4e0f2863c19D07C6` | `pool()` on the vault |

Source verified from the factory's Etherscan `getSourceCode` response (`contracts/ICHIVault.sol`, solc 0.7.6, optimizer on 200 runs):
- `deposit()` computes `shares = deposit1 + deposit0 * min(spot,twap)/1e18`; when `totalSupply() == 0` it mints this `shares` amount with **no minimum**, no dead shares, no virtual offset.
- `withdraw()` burns `shares` and pays `balanceOf(token) * shares / totalSupply` plus proportional burned liquidity.
- There is no `MIN_SHARES` constant or zero-shares guard. The newer Algebra-Integral 0.8.20 factory family (`0x51a0D74e...` on Base, source verified) adds `MIN_SHARES = 1000`, multiplies first-deposit shares by `MIN_SHARES`, and rejects withdrawals leaving `< MIN_SHARES` — confirming the missing protection in the older deployed family.

## Bug

ERC4626-style first-depositor/donation share inflation in legacy `ICHIVault`. An attacker can be the first depositor of an empty vault (or the next depositor of a dust-supply vault), donate tokens directly to raise the vault's asset value per share, and make a subsequent victim deposit round down to **0 shares**. The victim's tokens remain in the vault and are payable to the attacker's single share when the attacker withdraws.

### Path and state delta (Ethereum fork at block 20,630,545, one block before first deposit)

State before attack:
- `vault.totalSupply() == 0`
- vault AUSD balance `0`, USDT balance `0`
- Attacker/victim funded in the fork test from the existing AUSD/USDT pool balance (test funding only; no protocol state changed for price/oracle).

Attack sequence (all calls are unprivileged external calls):
1. `attacker` calls `vault.deposit(1, 0, attacker)`.
   - `deposit0 * min(spot,twap)/1e18 = 1` → `shares = 1`; `totalSupply = 1`.
2. `attacker` calls `AUSD.transfer(vault, 20e6)` (donation).
   - vault AUSD balance becomes `20,000,001` raw units (20.000001 AUSD); supply still 1.
3. `victim` calls `vault.deposit(5e6, 0, victim)`.
   - `shares = 5e6 * 1 / (20e6 + ...) = 0` (floor).
   - `vault.deposit` executes `_mint(victim, 0)` without reverting; victim's 5 AUSD is transferred into the vault.
4. `attacker` calls `vault.withdraw(1, attacker)`.
   - `_liquidityForShares` = 0 (no positions yet); `unusedAmount0 = vault.balanceOf(AUSD) * 1 / 1 = 25,000,001`.
   - Attacker receives `25.000001 AUSD`; attacker started with 30 AUSD funded, spent 1 raw + 20 AUSD donation, receives 25.000001 AUSD → **net profit 5 AUSD**, equal to the victim's deposit.

Observed test output:
```
attacker initial shares: 1
totalSupply after attacker deposit: 1
victim shares minted: 0
attacker withdraw amount0: 25000001
attacker withdraw amount1: 0
attacker profit (AUSD units): 5000000   # 5 AUSD
```

## PoC / reproduction

- Harness: `research/campaigns/remaining-defi-categories/waves/wave_4/work/ichi/fuzz/`
  - `test/IchiInflationPoC.t.sol`
  - `foundry.toml`
  - output: `poc_output.txt` (3 tests passed; fuzz test 1000 runs)
- Run (from harness dir; key loaded from workspace `.env`, not stored in repo):
```
set -a; . <workspace>/.env; set +a
export FORK_URL="https://lb.drpc.org/ogrpc?network=ethereum&dkey=$DRPC_API_KEY"
forge test --match-contract IchiInflationPoC --fuzz-runs 1000 -vv
```
- Fork block **20,630,545**; target is the deployed vault `0x2e39d3dAbF280E51a5FB20983Ae68884E5ebAE2a` (deployed runtime bytecode, no re-implementation/model). Test asserts supply was 0 at fork, tokens/allow flags match, victim gets 0 shares, and attacker balance delta is exactly the victim's 5e6 AUSD.

## Economics

- Attacker capital required: `donation = D` + first-deposit dust. To zero victim shares at share supply `S` (S=1 in the PoC), need `donation > victimDeposit * S / denominatorShareUnit`; with S=1, any `D > V` suffices (POC: D=20 AUSD, V=5 AUSD).
- Attacker recovers D + dust + V in the same withdraw transaction; net gain = V minus gas. There is no lockup and no external price risk (the attack works without any swap/oracle manipulation).
- Realization gate: the attacker must be first depositor (or act while totalSupply is dust/very small) and a victim must deposit before the attacker withdraws. This is directly realizable by front-running a first deposit / new vault creation (`createICHIVault` is permissionless) or by monitoring factory `ICHIVaultCreated` events for freshly created vaults. A victim can also be an ordinary depositor into a vault that has only dust supply because shares are not protected.
- Scope: all legacy 0.7.6 `ICHIVault` vaults (old factories across chains, e.g. Ethereum `0x5a40...`, `0x8Dd5...`, `0xEAeC...`, and adapter 0.7.6 families on Arbitrum/Base/BSC/Polygon/etc.) share the vulnerable no-MIN_SHARES deposit/withdraw code. Newer Algebra Integral 0.8.20 vault families have `MIN_SHARES = 1000` and are not affected by this particular bug.

## Secondary risk noted (not used as the basis of this EXTRACTABLE finding)

The BailSec December 2024 audit of ICHI Vaults (`ichi-vaults` repo, `algebra-integral-ichi-vaults`) reported Issue_07 (High): share-value manipulation when `spot` and `TWAP` diverge (`deposit0` valued at `min(spot,twap)`, vault `pool0` at `max(spot,twap)`), partially resolved by adding a second auxiliary TWAP/hysteresis in the 0.8.20 family. The legacy 0.7.6 vault pricing code deployed in `0x2e39...` and other old-family vaults uses the same single-TWAP min/max formula; this could allow stealing from existing legacy vault LP positions during a TWAP lag, subject to manipulation/arbitrage costs. No fork PoC was executed for that secondary scenario here; it is recorded for follow-up.

## Discovery / lineage note

Full multi-chain address set, factory list (54 verified factory deployments across 27 DefiLlama chains + 3 docs-only factories verified; 3 dead/$0 chains excluded with endpoint errors), Ethereum deployer lineage (161 creation txs, 133 runtime clusters), and verification evidence are in `addresses/ichi.json` and `waves/wave_4/work/ichi/raw/`.
