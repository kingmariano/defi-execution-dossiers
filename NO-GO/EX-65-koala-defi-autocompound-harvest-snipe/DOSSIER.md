# Koala Defi — fresh depositor captures pending MasterChef rewards via NALISAutoCompound stale share price

**Campaign verdict:** EXTRACTABLE (confidence MEDIUM — fork-proven permissionless path, tiny but positive net; gas-price sensitive)
**Protocol:** Koala Defi (`koala-defi`, queue rank 625, Farm / `farm-leverage` track)
**Chain:** BNB Smart Chain (chain id 56)
**Primary pin:** BSC block **140700000**, block hash `0xedc962408c804f62b430991d5a35f4369fc28128c4d446e080679e1638874624`
**PoC:** `research/campaigns/remaining-defi-categories/waves/wave_13/work/koala-defi/fuzz/test/KoalaAudit.t.sol`
**Evidence:** `waves/wave_13/work/koala-defi/evidence/pinned_state.json`; `work/koala-defi/fuzz/` logs

## Addresses (all verified on BSC at block 140700000)

| Role | Address | Notes |
|---|---|---|
| NALISAutoCompound vault (victim / exploit target) | `0xF7FAd1cd5744e0a4c041761A9fa81b1C6F81F6Cd` | ERC-20-less share vault; `totalShares = 4,900e18`, `balanceOf() = 4,900e18 NALIS`, `getPricePerFullShare() = 1e18`, `pendingNalis(0, vault) = 1,382.1102025752 NALIS` |
| BSC MasterChef (reward custody) | `0x7b3cA828e189739660310B47fC89B3a3e8A0E564` | pool 0 staked token = NALIS; `nalisPerBlock = 0`; vault has 4,900 NALIS staked and 1,382.1102025752 NALIS accrued pending; MC holds 6,839,188.753 NALIS |
| NALIS token (BSC) | `0xB2EbAa0aD65e9c888008bF10646016f7FcDd73C3` | 18 decimals; `burnRateTax = 0` at pin |
| ApeSwap NALIS/BUSD pair (liquidity/capital path) | `0x138ACb44F9f2e4E7F3bbcB7BBb1a268068dC202C` | reserves at pin 7,166,410.535997375281020761 NALIS / 1,219.667710293886337809 BUSD; 0.2% fee |
| BUSD (BSC) | `0xe9e7CEA3DedcA5984780Bafc599bD69ADd087D56` | 18 decimals |
| Empty second NALISAutoCompound | `0xe48b8FB0cDDA4e42346e5e4B402bF538c1Cad5CA` | `totalShares = 0`, `balanceOf() = 0`, `pendingNalis = 0`; no value |

## Bug / root cause

`NALISAutoCompound.deposit(uint256 _amount)` prices new shares using the vault's current `balanceOf()` **before** realizing the MasterChef pending rewards:

```solidity
uint256 pool = balanceOf();                    // 4,900 NALIS at pin; excludes MC pending rewards
token.safeTransferFrom(msg.sender, address(this), _amount);
_amount = token.balanceOf(address(this)) - balanceBefore;
uint256 burnTax = _amount.mul(nalis.burnRateTax()).div(10000); // 0 at pin
_amount = _amount.sub(burnTax);
if (totalShares != 0) {
    currentShares = (_amount.mul(totalShares)).div(pool);   // mints at stale 1.0 PPS
} else {
    currentShares = _amount;
}
...
totalShares = totalShares.add(currentShares);
...
_earn();   // calls MasterChef.deposit(0, bal, referrer, false)
```

`_earn()` calls `MasterChef.deposit(0, bal, BURN_ADDRESS, false)`. MasterChef's `deposit` calls `payOrLockupPendingNalis(0, false)` **inside that call**, which transfers the AutoCompound vault's accrued pending NALIS (**1,382.1102025752 NALIS**) from MasterChef to the AutoCompound contract. Those tokens are now in the vault's `balanceOf()` (they remain as idle `available()` balance after `_earn` stakes only the pre-computed `bal`), but the new depositor's shares were already minted at the old price that excluded them.

Immediately calling `withdraw(shares)` redeems at the now-higher `balanceOf() / totalShares`, paying the new depositor a pro-rata slice of the pre-existing 1,382.1102025752 NALIS pending rewards. Existing shareholders absorb the loss.

There is no access control on `deposit`/`withdraw` beyond `notContract` (`msg.sender == tx.origin && !isContract(msg.sender)`), which an ordinary EOA satisfies.

## Path

1. Prepare capital: either already hold NALIS, or swap BUSD → NALIS on the ApeSwap NALIS/BUSD pair (or use another venue). For a fresh BUSD-only attacker, ~6.2 BUSD buys ~36,173 NALIS (optimal region).
2. `NALIS.approve(NALISAutoCompound, max)` (one-time EOA transaction).
3. `NALISAutoCompound.deposit(X)` from an EOA. This mints `X` shares at 1.0 PPS and triggers MasterChef to transfer 1,382.1102025752 pending NALIS into the AutoCompound contract.
4. `NALISAutoCompound.withdraw(shares)` from the same EOA. `balanceOf()` is now `(4,900 + X + 1,382.1102025752) NALIS` (subject to integer rounding), `totalShares = 4,900 + X`, so the attacker receives `X + X·1,382.1102025752/(4,900 + X)` NALIS.
5. Optionally swap the NALIS profit back to BUSD on the ApeSwap pair.

Because `notContract` requires `tx.origin == msg.sender`, the calls cannot be placed in one deployed attacker contract transaction; the approval/deposit/withdraw are ordinary EOA transactions (can be privately bundled by a builder). No victim transaction or privileged role is needed.

## Before / after state (BSC block 140700000 fork, deterministic PoC)

### Pinned state before attack

| Variable | Value |
|---|---:|
| `MasterChef.pendingNalis(0, AutoCompound)` | `1,382,110,202,575,200,000,000` wei = **1,382.1102025752 NALIS** |
| `AutoCompound.totalShares()` | `4,900,000,000,000,000,000,000` = 4,900 NALIS |
| `AutoCompound.balanceOf()` | `4,900,000,000,000,000,000,000` = 4,900 NALIS |
| `AutoCompound.available()` | `0` |
| `AutoCompound.getPricePerFullShare()` | `1,000,000,000,000,000,000` (1.0) |
| NALIS/BUSD pair reserves | `7,166,410.535997375281020761` NALIS / `1,219.667710293886337809` BUSD |
| BNB/BUSD reference pair (0x58F8…) | `7,918.829567604328105944` WBNB / `3,470,321.334595402978033480` BUSD → BNB ≈ **438.23 BUSD** |
| BSC gas price (`eth_gasPrice`) | `50,000,000` wei = **0.05 gwei** |

### BUSD-capital PoC (`test_PoC_AutoCompound_snipe_BUSD_roundtrip`)

Attacker starts with **6.2 BUSD** (deal in fork; public capital equivalent) and no NALIS.

| Step | Value |
|---|---:|
| BUSD in | `6,200,000,000,000,000,000` = 6.2 BUSD |
| NALIS bought on pair | `36,173.014433413519699560` NALIS |
| Shares minted | `36,173.014433413519699560` |
| `pendingNalis(0, AutoCompound)` after deposit | `0` (harvested into vault) |
| NALIS after withdraw | `37,390.239246249487928400` |
| **NALIS profit** | **`1,217.224812835968228840` NALIS** |
| BUSD after selling all NALIS back to pair | `6,382,068,765,130,932,248` wei = **6.382068765130932248 BUSD** |
| **Gross BUSD profit before gas** | **`0.182068765130932248` BUSD** |
| Vault `balanceOf()` before (incl. pending claim) | `6,282.1102025752` NALIS |
| Vault `balanceOf()` after attacker withdraw | `5,064.885389739231771160` NALIS |
| Existing holders' loss | `1,217.224812835968228840` NALIS (= attacker NALIS profit) |

### Direct-NALIS PoC (`test_PoC_AutoCompound_snipe_direct_NALIS`)

With `X = 42,600 NALIS` supplied from an existing NALIS balance, immediate deposit→withdraw yields `1,239.534623783232 NALIS` profit (vault falls from `6,282.1102025752` to `5,042.575578791968` NALIS). This approaches the pending-reward cap of 1,382.1102 NALIS as X grows.

### Fuzz coverage

`testFuzz_AutoCompound_shareSniping(uint256 x)` fuzzes X from `1e15` wei to `250,000 NALIS` against deployed BSC state at block 140700000 and asserts for every run: `final NALIS > X` and `profit ≤ 1,382.1102025752 NALIS`. 1000 runs passed (`work/koala-defi/fuzz/fuzz_autocomp_1000.log`). Six deployed roundtrip fuzz tests (BSC/Polygon MasterChef/TheBush) passed 100 runs each with delta ≤ 0 (`fuzz_bsc_roundtrips_100.log`, `fuzz_poly_roundtrips_100.log`).

## Economics

- **Maximum extractable value:** the entire unharvested pending reward balance of the vault = **1,382.1102025752 NALIS**. At the pinned pair price (`1,219.667710293886337809 BUSD / 7,166,410.535997375281020761 NALIS = 0.0001701946 BUSD/NALIS`), that is **≈ $0.2352**.
- **Gross profit with 6.2 BUSD capital:** **$0.18207** (PoC includes the 0.2% ApeSwap fee twice and price impact of the ~36k NALIS round trip).
- **Gas cost:** pinned BSC gas price `0.05 gwei`; BNB ≈ 438.23 BUSD. The sequence is approve (~46k), buy swap (~110k), deposit (~250–300k), withdraw (~200–300k), sell swap (~100k) plus 5×21k intrinsic gas. At a conservative **1,200,000 gas** total: `1,200,000 × 50,000,000 wei = 6e13 wei = 0.00006 BNB ≈ $0.0263`. Net ≈ **$0.1558** per run with ~6.2 BUSD working capital returned in the same sequence (no lockup, no flash loan). With pre-held NALIS, only approve/deposit/withdraw (~600k gas ≈ $0.013), net ≈ **$0.20**.
- **Sensitivity:** the extraction is gas-price sensitive. At the pinned 0.05 gwei BSC gas price it is clearly net positive; if gas rises above ~0.4–0.5 gwei (or if BNB/BUSD rises ~8× without a corresponding NALIS price rise), the BUSD-capital route turns negative. Direct-NALIS route tolerates higher gas (~0.6–0.8 gwei). No flash-loan or external protocol fee is required.
- **Capital gate:** only ~6.2 BUSD of public capital (returned in the same block/sequence). A third party could race the pending harvest or a competing deposit, but the permissionless `harvest()` call fee is only 0.25% of 1,382 NALIS = 3.455 NALIS (~$0.00059), below gas, so a rational standalone harvester will not front-run; another sniping depositor can take the reward first, as with any one-shot state opportunity.

## Secondary legacy issue (not basis of this EX; holder-only, negligible residual)

- `NALISLockerDistribution` legacy contract `0xABCe974eF3385A07bBa8298E9bE55fA05e207471` (code hash cluster `d63545b07026bcc6`, source at `work/koala-defi/src/bsc/NALISLockerDistribution_0xabce...__NALISLockerDistribution.sol`) has `transferLock(address _account)` which copies `ILocker(oldLocker).lockOf(msg.sender)` to any fresh `_account` without consuming `msg.sender`'s old lock (`totalLock = 143.106875668840029598 NALIS`, NALIS balance only `3.588197002110540474 NALIS` — already underfunded). It only works for a pre-existing old-locker beneficiary (old locker `0x4a1D6e3611bd3F5353C8Ecc24fC3efcD7FD6939D` `lock()` disabled since `startReleaseBlock = 9,352,000` passed), so a fresh attacker cannot use it, and residual extractable value is **3.5882 NALIS ≈ $0.00061** (< gas). The three newer distribution contracts `0x26048bC543A119693b40411fCa806C442B42f202`, `0x20eeE46eEF3FAb4464AB0eE3b269bC61cdeDf5e4`, `0xdfd50987Fa99a0AC18504c23E0c9d7333cf7E7e3` use the fixed no-argument `transferLock()` (hash cluster `532cc2605a022b7d`) and cannot duplicate locks; their 8,871.5 NALIS balance is safe from this path. Not promoted.

## Other families audited (no other unprivileged extraction found)

- BSC MasterChef `0x7b3c…` and legacy `0x68c6…`; Polygon MasterChef `0xf694…`: reward debt updated before deposit/withdraw; `nalisPerBlock = 0`; deployed round-trip fuzz (NALIS, WBNB, WPOL) shows attacker balance delta ≤ 0; deposits return only their own principal (≤ 100%, fees apply).
- TheBush V1/V1_5/Reverted (BSC/Polygon): standard single-pool staking; `updatePool` called before user amount changes; deployed round-trip fuzz on BSC `0x5D57…` / `0xB911…` and Polygon `0xcC16…` shows LP/reward balances ≤ initial. BSC V1_5's `if (pendingTA > 0)` TB-payment bug forfeits user rewards (contract keeps them); no attacker gain.
- NALISLocker old/new lockers: standard vesting; `lock()` disabled; no fresh lock creation. NALISReferral: operator-gated record functions, owner drain only. Wheel: spin distribution EV per unit < 1 (0.019–0.981), bankroll 3,437 LYPTUS, no deterministic unprivileged extraction. BingoStacking: deposit only, owner withdraw after endBlock. IKO presales: status completed, claim restricted to recorded `existinguser` with `userInvested` cleared after claim. KoalaMarket: `executeTrade` ignores ERC-20 return and allows arbitrary payment tokens, but existing open trades use standard WBNB/NALIS; fresh attacker without payment reverts. Bridge: `create` accepts orders, `complete/withdraw` onlyTrusted. NFT/KoalaMarket/Timelock owner/admin paths are privileged and rejected.

## PoC and reproduction

```bash
cd research/campaigns/remaining-defi-categories/waves/wave_13/work/koala-defi/fuzz
forge test --match-test test_PoC_AutoCompound_snipe_BUSD_roundtrip -vv
forge test --match-test test_PoC_AutoCompound_snipe_direct_NALIS -vv
forge test --match-test testFuzz_AutoCompound_shareSniping --fuzz-runs 1000 -vv
```

Fork: `https://bsc-rpc.publicnode.com` block `140700000` (deployed runtime executed directly; no model/etch). Logs: `fuzz_autocomp_1000.log` (1000 runs), `fuzz_bsc_roundtrips_100.log` (4 tests ×100 runs), `fuzz_poly_roundtrips_100.log` (2 tests ×100 runs), `fuzz_poc_controls.log` (6 fixed PoC/control tests).

## Risks / caveats

- Very small absolute profit (~$0.16 net with BUSD capital at pinned gas); suitable for an automated searcher or an actor already holding NALIS, not a large-capital extraction.
- One-shot: after any depositor triggers the harvest, `pendingNalis(0, vault)` becomes 0 and the stale-price opportunity disappears. The state at pin still has 1,382.11 NALIS unharvested.
- `notContract` requires EOA transactions; deposit/withdraw cannot be atomic inside a contract, so a private bundle/adjacent blocks are advisable; another sniping depositor can compete for the same 1,382 NALIS.
- Gas price above ~0.4 gwei erodes the BUSD round-trip route; direct NALIS route tolerates higher gas.
- No privileged role, signature, oracle, or victim transaction is required.
