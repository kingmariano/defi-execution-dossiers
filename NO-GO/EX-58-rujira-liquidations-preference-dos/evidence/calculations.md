# EX-58 calculations (pinned THORChain height 29200458, 2026-12-22T01:16:41Z)

## Live state (8-dp USD value fields)
- Accounts: 505 total, 180 non-empty (dossier: 181), 3 with adjusted_ltv >= 1 (dossier: 23), 0 with
  any liquidation preferences (dossier: 0). The 3 liquidatable accounts are the same 3 overlapping
  the dossier's 23; 20 formerly-liquidatable accounts are now below 1.0 (oracle value moves / one
  emptied).
- Aggregate non-empty debt value: `38,466,663,644,771.6 / 1e8 = $384,666.64` (dossier $389,842.58,
  -1.33%); full collateral value: `77,568,239,158,950.77 / 1e8 = $775,682.39` (dossier $779,334.97,
  -0.47%).
- 3 liquidatable accounts: debt $68.4650, full collateral $69.1284, owner count 3, all prefs empty.
  Each has adjusted_ltv = debt / (0.7 * full collateral) >1: 1.5751, 1.5473, 1.4099.
- 2 raw-underwater accounts: debt $2.36052 vs full collateral $2.14955 -> shortfall $0.21098.
- Ghost-vaults: 30 vaults, aggregate deposit pool size 69,670,115,943,518 raw units across denoms,
  aggregate debt pool 38,493,713,709,169 raw units (close to ghost-credit debt). code_id 211 unchanged
  hash aeeee4ce...; code 69/216/220 hashes unchanged.

## Why there is no positive-net extraction
- Preference `SetPreferenceMsgs` is owner-only (`ensure_eq!(account.owner, info.sender)`).
- `Account` requires `CheckAccount` with `adjusted_ltv < adjustment_threshold = 0.9`. Thus an account
  that is already liquidatable (ltv >= 1) cannot be armed now; attacker can only arm an account they
  own and control while safe.
- Collateral ratios = 0.7; max safe borrow at adjusted_ltv 0.9 is debt <= 0.9 * 0.7 * C = 0.63 C
  (for a debt denom whose collateral ratio is also 0? borrowing stable against crypto collateral:
  debt <= 0.63 C). Liquidation threshold adjusted_ltv >= 1 requires debt >= 0.7 C, i.e. collateral
  must fall by ~10% from the max-LTV point (0.63/0.70 = 0.90).
- If the borrower sends borrowed funds out, their remaining collateral C is still > borrowed amount
  at threshold (threshold full collateral = debt / 0.7 = 1.43 debt). Abandoning the account keeps the
  borrowed 0.63 C but loses C > 0.63 C -> net loss ~0.37 C versus initial capital, and loses the
  residual equity they could have recovered in a normal liquidation. They cannot reclaim collateral
  without repaying debt (no special path). The DoS only freezes liquidators/lenders; it does not
  transfer value to the borrower. No third party can set preferences on another's account.
- 3 currently liquidatable accounts are not attacker-controlled and cannot be armed. Normal
  liquidation of them (not this bug) is the intended protocol path; liquidator fee 0.5% of ~$68
  debt is ~$0.34 max before solver/gas costs, not an exploit of this bug.
- Live flashloan/liquidation gate not manufacturable: THORChain oracle is enshrined/native (not
  attacker-manipulable); trigger needs future ~10% collateral decline or interest accrual; persistent
  preference state across blocks prevents atomic flashloan repayment/loop.

## Minimum capital / trigger math (for verdict.json)
- If attacker already has an owned ghost-credit account: arming preference tx cost ~0.02 RUNE
  ($0.0089 at $0.4462/RUNE) or 0 fee if Cosmos tx fee accepted; ~$0.01.
- From scratch: create account + fund dust collateral (~$1.00) + borrow/send + arm preference:
  ~0.08–0.1 RUNE gas (~$0.036–0.045) + ~$1 collateral = ~$1.04–1.05 all-in. No positive ROI;
  worst-case loss if default = collateral minus borrowed (~$0.37 on $1) + gas.
- No flashloan feasible/needed: no atomic path; non-atomic substitute loses money; flashloan fee $0.
- Loopability: no loops (0); each account can only arm own preference and cannot extract; no
  permissionless trigger.
