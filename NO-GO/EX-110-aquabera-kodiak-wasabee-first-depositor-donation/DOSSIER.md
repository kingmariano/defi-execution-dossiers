# AquaBera — Kodiak/Wasabee ICHIVault zero-share first-deposit donation attack

- Campaign target: `aquabera` (wave 18, agent 12, queue rank 874, audit rank 874)
- Track/category: `farm-leverage` / `Liquidity Manager`
- Chain: Berachain (chainId 80094), pinned block **30,505,400**
- Verdict: **EXTRACTABLE** (confidence **HIGH**)
- Dossier path: `extractables/aquabera-kodiak-wasabee-first-depositor-donation.md`
- PoC: `research/campaigns/remaining-defi-categories/waves/wave_18/work/aquabera/fuzz/test/KodiakDonation.t.sol` and `WasabeeDonation.t.sol` (plus `AquaBeraProbe.t.sol`)
- Work/evidence: `research/campaigns/remaining-defi-categories/waves/wave_18/work/aquabera/` (`poc_output.txt`, `aq_*.json` state/deployer evidence, harness); full lineage in `research/campaigns/remaining-defi-categories/addresses/aquabera.json`

## 1. Protocol, addresses and authority

AquaBera is the Berachain deployment of ICHI-style concentrated-liquidity vaults over three
venues. The DefiLlama adapter `projects/aquabera/index.js` enumerates `ICHIVaultCreated` logs
from three factories and values each vault with `getTotalAmounts()` (TVL = vault deposits):

| Family | Factory (all `owner` = Gnosis Safe `0x9Fbba6c87923af2561A2391198166b51Cf5736E8`, 2/7) | Vault code | Vaults | Live ETH-equivalent at pin |
|---|---|---:|---:|---:|
| Kodiak (UniV3-style) | `0x8cCd02E769e6A668a447Bd15e134C31bEccd8182` (`KODIAK`, 4972 B) | 21,078 B (24 distinct hashes) | 24 | ~$1,007 |
| Honeypot (Algebra) | `0x1bf5e51eCacdfEA65ae9276fd228bB8719ffcA7E` (`HPOT`, 4219 B) | 21,291 B (AccessControl roles) | 7 | ~$181 |
| Wasabee (Algebra) | `0x7d125D0766C968353454b7A67bB2D61a97E5665d` (`WASABEE`, 4219 B) | 20,054 B (Ownable) | 8 | ~$243 |

- Full 39-vault set enumerated via `allVaults(i)` on each deployed factory at pinned block
  `30,505,400`; total ~$1,431 (DefiLlama `$1,425`). Deployer EOA
  `0x9a45122d496983bdfde3ae464c92b4610ad690fe` created 65 contracts (factories, libs, guards,
  `StrategyRegistry`, `ProxyAdmin`, rebalancer/strategy peripherals; all 0 native ETH). A fourth,
  unused `KODIAK_AUX` factory `0x7f659c9010e5566a2628d1eaf0cebf149be3dc06` has 0 vaults.
- Vault owner is the 2/7 Safe (Kodiak/Wasabee); `feeRecipient` is the 2/5 Safe
  `0x73d1385B5965E7c438BD39D14651982BF8a52438`. No proxy/initializer on the vaults. The
  `StrategyRegistry` `0x50893df23638db2607a3d398eac6c65cdf847bb7` is uninitialized (`initialize()`
  succeeds in `eth_call`) but empty (`getVaultCount() = 0`, `getStrategyTypeCount() = 0`) and is not
  referenced by vault custody/authority.
- Key documented periphery: Deposit Guard `0xc0c6D4178410849eC9765B4267A73F4F64241832`,
  VaultSlippageCheckV2/V2_1/V3 `0xf0d8…`/`0x3650…`/`0x355f…`, `ICHIVaultDeployer` lib `0x89EC…`,
  `UV3Math` lib `0xcfEA…`.

The deployed Kodiak and Wasabee vault bytecode accepts **zero-share deposits** and uses
`MIN_SHARES = 1000` on the first deposit. This is exactly the pre-fix condition described in
BailSec's December 2024 ICHI Vaults audit (Issue_19 explicitly discusses 1,000 shares) and later
fixed in `cryptoalgebra/AlmVault` commit `9f5f362a` ("Rounding Error Allows Theft of User Deposits
via Donation Attack") by raising `MIN_SHARES` to `1e6` and adding `if (shares == 0) revert
InvalidDeposit();`.

## 2. Bug

`ICHI/ AquaBera` vault `deposit(deposit0, deposit1, to)` computes

```
shares = deposit1 + deposit0PricedInToken1;
if (totalSupply() != 0) shares = shares * totalSupply() / poolValue;
else                    shares = shares * MIN_SHARES;   // deployed MIN_SHARES = 1000
_mint(to, shares);
```

There is **no `require(shares > 0)`** in the deployed Kodiak/Wasabee templates. `MIN_SHARES` is
only 1,000. An attacker can:

1. Become first depositor of an empty vault by depositing 1 wei of the allowed token1. The vault
   mints exactly `1000` wei shares (`S = 1000`).
2. Donate `D = 1001 * V` of token1 directly to the vault (vault `getTotalAmounts()` now includes the
   donation).
3. Have a victim deposit `V`. Victim shares = `floor(V * S / (1 + D + V)) = floor(V*1000 / ~1002V) = 0`,
   accepted without revert; victim's `V` stays in the vault.
4. Call `withdraw(1000 shares)`. The attacker receives `D + V + 1` and the victim's `V` is lost.

This is the same first-depositor/donation class as the campaign's ICHI EX-12, but on a distinct
deployed protocol/factory family and with `MIN_SHARES=1000`. The `shares==0` floor is the direct
defect; `MIN_SHARES=1000` is too small to make the attack uneconomic (donation factor ~1000, not
~1e6).

## 3. Path and state delta (deployed-code fork PoCs)

All calls are unprivileged; no private keys, no broadcasts. Pinned Berachain block
`30,505,400`, native deployed Kodiak/Wasabee factory runtimes, `evm_version = cancun`.

### Kodiak PoC (`KodiakDonation.t.sol`, token1 = HENLO)

- Factory `0x8cCd02…` `createICHIVault(WBERA, false, HENLO, true, 10000)` deploys a fresh Kodiak
  vault `0x0fA7bcE3a4875Ed433311Ea0d83F2C2e9Efe3D02` (empty, `totalSupply=0`).
- Attacker `deposit(0, 1 wei HENLO, attacker)` → **1,000 wei shares** (proves MIN_SHARES=1000).
- Attacker donates `D = 1,001,000,000,000,000,000,000,000,000,000 wei HENLO` = 1001×V with
  `V = 1,000,000,000,000,000,000,000,000,000 wei` (1e9 HENLO).
- Victim `deposit(0, V, victim)` → **0 shares** (tx succeeds; `balanceOf(victim)=0`).
- Attacker `withdraw(1000, attacker)` returns
  `1,002,000,000,000,000,000,000,000,000,001 wei HENLO` = `D + V + 1`.
- State delta: vault `totalSupply 0 → 1000 → 0`; `victim shares 0`; attacker PnL
  **+1,000,000,000,000,000,000,000,000,000 wei HENLO** = victim loss exactly. Vault ends with 0
  token and 0 supply.

### Wasabee PoC (`WasabeeDonation.t.sol`, token1 = WBERA)

- Factory `0x7d125D…` `createICHIVault(WETH, false, WBERA, true)` deploys fresh Wasabee vault
  `0x075EeC37E48E3c170af4e06106f0af79400A50a4`; first deposit 1 wei WBERA → 1000 wei shares.
- Donation `D = 1001 * V` with `V = 100,000e18 wei WBERA`; victim deposit `V` → **0 shares**.
- Attacker withdraws `100200000000000000000000001 wei WBERA`; PnL = `100000000000000000000000`
  wei WBERA (= V), victim loss V.

### Existing deployed vault state probe (`AquaBeraProbe.t.sol`)

- Live deployed Kodiak vault `0xa4eF88d79072CBb070Be4Ad9D90A5dEd4D8FA8e0` (WETH/STONE allowToken0,
  `totalSupply = 196,498,244,874,311,501` share wei) on `deposit(1,0,attacker)` returns **0 shares
  and does not revert**, confirming the missing zero-share guard in the already-deployed runtime.
- Empty Honeypot vault `0x6fD17545d7787FDF7E8Ce6911D2D206a46d764A4` (`totalSupply=0`, leftover
  uncollected fees `14,282,916,176,078,467` WBERA) accepts a first deposit (1000× MIN_SHARES) but
  `withdraw` does not collect the leftover fees (`withdraw o0` = deposit only); `collectFees()`
  permissionless returns `0,0`. Honeypot's AccessControl template additionally reverts post-first
  deposits with `"RNA"` in our fork test, so we do **not** claim Honeypot is exploitable under this
  path. Kodiak/Wasabee lack `RNA` and the guard.

## 4. Economics

Let victim deposit value be `V` (token1 units). Attacker must temporarily donate
`D = 999*V + 1`-ish (exact: `D > 999V - 1`; our PoCs use `D = 1001V`). The donation and victim
deposit are recovered in the same `withdraw`; net PnL before financing/gas is `+V`.

- **Own capital**: attacker locks `D ≈ 1000V` for one transaction and realises `+V`; return on
  deployed capital ≈ 0.1% per successful victim, plus gas. No external oracle/price condition.
- **Flash loan** at fee `f`: profit = `V - f*(1000V)`. Profitable iff `f < 0.1%`. At Aave-style
  0.05% flash fee, net = `+0.5V`. At a 0-fee Balancer flash, net = `+V`.
- **Measured PoC values** (DefiLlama coins prices at audit time; Kodiak HENLO $9.72e-8, WBERA
  $0.0641):
  - Kodiak HENLO: `V = 1e27 wei = 1e9 HENLO ≈ $97.2`; `D = 1.001e30 wei HENLO ≈ $97,300`; at 0.05%
    flash fee ≈ `$48.6` cost, net **≈ $48.6** (own-capital net ≈ $97.2 minus gas).
  - Wasabee WBERA: `V = 1e23 wei = 100,000 WBERA ≈ $6,410`; `D ≈ 100.1M WBERA ≈ $6.42M`; at 0.05%
    flash fee ≈ `$3,208` cost, net **≈ $3,202** (own-capital net ≈ $6,410).
- Profit scales linearly with victim `V`; gas on Berachain is small relative to these values.
- The foundry PoC uses `deal` funding (test-only) and does not model flash-loan fees; the fee
  arithmetic above is the economics.

## 5. Gate / realizability (stated exactly)

- **Gate**: attacker must be first depositor of an empty (or dust-supply) Kodiak/Wasabee vault, and
  a victim must deposit after the attacker donation and before the attacker withdraws.
- **How the gate is reachable**: `createICHIVault` on both factories is permissionless and is part
  of the adapter/protocol surface (we called it successfully at the pinned block). Attackers can
  create a fresh vault for an existing Kodiak/Wasabee pool (PoCs used WBERA/HENLO fee 10000 and
  WETH/WBERA), or monitor `ICHIVaultCreated` events for new vaults and race first deposit.
  The live Kodiak vault `0x04fd6a…` (WBERA/HENLO, ~$933) shows third-party-created/new vaults
  attract real deposits; a fresh mirrored vault has the same factory code and is listable.
- **Live-state notes (not overclaimed)**: all 39 current vaults have `totalSupply ≥ 1.3e16` share
  wei except the empty Honeypot vault `0x6fd…` on a different AccessControl template (`RNA` guard);
  the existing empty/Honeypot and dust vaults are **not** directly exploitable for meaningful value
  at the pin. The vulnerability is in the live permissionless factory + deployed template; the
  exploit requires creating/targeting a fresh empty vault and a victim deposit. This is the same
  realizability gate accepted for campaign EX-12 (ICHI first-depositor inflation).

## 6. Fix / mitigation

In the ICHI vault template:
- Require `shares > 0` for every deposit (reject zero-share mints):
  `if (shares == 0) revert InvalidDeposit();` when `totalSupply() != 0`.
- Raise `MIN_SHARES` to at least `1e6` (or use virtual shares/assets offset) as done in
  `cryptoalgebra/AlmVault` `9f5f362a`; this makes donation factor `>1000×` and flash-loan
  economics negative for normal fee levels.

## 7. Reproduction

```bash
cd research/campaigns/remaining-defi-categories/waves/wave_18/work/aquabera/fuzz
forge test --match-contract "AquaBeraProbe|KodiakDonation|WasabeeDonation" -vv
# output saved in ../poc_output.txt; checks:
#   Kodiak:  attacker shares=1000; victim shares=0; attacker HENLO PnL +1e27 wei
#   Wasabee: attacker shares=1000; victim shares=0; attacker WBERA PnL +1e23 wei
#   Probe:   deployed 0xa4eF... deposit(1,0) returns shares=0 (no revert)
```

No mainnet broadcasts, no private keys; all reads/forks at Berachain block 30,505,400.
