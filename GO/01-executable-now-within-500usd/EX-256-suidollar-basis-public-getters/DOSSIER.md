# SuiDollar Basis — unauthenticated public Treasury balance & NAVI AccountCap getters drain vault funds

**Protocol:** SuiDollar Basis (`suidollar-basis`, Basis Trading / `basis-options`; queue rank 1673)
**Verdict:** **EXTRACTABLE — HIGH**
**Wave / agent:** 34 / 13
**No EX number assigned** (parent assigns campaign EX IDs)

## Chain and deployments

Sui mainnet only. State pinned at checkpoint **360689393** (`4n6hbv9zfEg1ZEJypng4Jo9hxv8FMfLjR6YBUPtsWFWe`, 2026-12-28T00:43:20Z).

| Component | Address / value |
|---|---|
| SuiDollar package v1 (original ID, publish tx `Fk1vQmtsRQcKiRewq1KBzjo4QNP6JEEfSqcvJfc9anpe`, 2024-11-01) | `0xe8087c2b86351ce15e8d72e83a39c5772c0b1d054015ae9671305e686cef5034` (module `suidollar` 2,417 B, sha256 `94136f68b59973465ef6300fd791962b7cc063782825f74e981ae532e5275394`) |
| SuiDollar package v2 (upgrade tx `7cMCqoK8WmymwYocZrs1TRxkVWM8YsUPwkk5ttjuJMFZ`, 2025-03-10, sender/UpgradeCap owner `0xeef2e9481ad4c4e4664f09398c5bbaa0c2357fc82ccddb924f5e7961e67efbbe`) | `0x13f41b997e6da86c71a4d68f489b017a3148e7b87124d7ac745108e7162d7efb` (modules `suidollar` 2,533 B sha256 `dd418602…`, `suidollar_navi_incentive_v3` 1,837 B sha256 `b1463558…`) |
| UpgradeCap | `0x4481cba0f77cccff1983a6282ef8dfce2798876ad943b0006760f55cb6f061ed` (owner `0xeef2e948…`) |
| Privileged operator `BLUEFIN_ADDRESS` | `0xee9130d916e7ef613be9a7b9368b13fe539f0471a2a2fa84481944ab5b73cbd1` |
| Shared `MyStruct` (holds NAVI `AccountCap`) | `0x34817dc91fa3a32500a4e461fb71f5b6c095417cba3d19ec00de0cf79e14eee2` (nested AccountCap id/owner `0x70b4dc08a774a57f7b3f67a66f05fdd6720519e1086f9a846f274a74ff5a28f6`) |
| Shared `FeeConfig` (`fee_percentage=25`) | `0xaa29fad064e1964f78d3529704a04f1c76a003c11bfe297aa43f3efa86fa5e44` |
| Shared `Treasury<USDC>` (was drained) | `0x2bacbc6b3f00c2c2193a11b35fefdb6fa05257233b4d81be4f7930a5eaca5281` |
| Shared `Treasury<SUI>` / `Treasury<wUSDC>` / `Treasury<WETH>` (all zero) | `0x6ca3fa89…8315…`, `0x67c4e948…`, `0xe34f0361…` |
| Attacker exploit package (third-party) | `0x38ca3d7bb578eed8df4cccab2bca7d473b66d045d745bf8fe870f7e000ff2e24` (`attack::drain_flash`) |
| Exploit sender | `0xb261d7867fa11fafa10ba5fdca0aa8b01707b5f7e3a2fe4c0e6bae5659650be6` |
| NAVI v3 integration objects | storage `0xbb4e2f4b…42fe`, USDC pool `0xa3582097…55a8`, Incentive v3 `0x62982dad…6c80`, active CERT/vSUI RewardFund `0x7093cf75…3b5c` |

## Bug

The v2 upgrade added three **public**, unauthenticated getters to `suidollar::suidollar`:

```move
public fun get_balance<CoinType>(treasury: &mut Treasury<CoinType>): &mut Balance<CoinType> {
    &mut treasury.balance
}

public fun get_fee_balance<CoinType>(treasury: &mut Treasury<CoinType>): &mut Balance<CoinType> {
    &mut treasury.fee_balance
}

public fun get_account_cap(me: &MyStruct): &AccountCap {
    &me.navi_account
}
```

`check_allowed(ctx)` (sender == `BLUEFIN_ADDRESS`) protects every value-moving entry point (`withdraw`, `withdrawFees`, `userWithdraw`, `depositNavi`, `withdrawNavi`, `borrow`, `repay`, `claimRewards`). The three getters were added so the sibling `suidollar_navi_incentive_v3` module could access private fields, but were declared `public` instead of `public(package)` or authority-gated.

Sui PTBs accept `&mut` return references from a `public` Move call and allow later commands to consume them. Therefore any sender can:

1. call `suidollar::get_balance<USDC>(&mut Treasury<USDC>)` on the shared Treasury object and receive `&mut Balance<USDC>`;
2. call `sui::balance::split` on it for the full `balance::value`, repeat with `get_fee_balance` and `sui::balance::join`;
3. convert the `Balance` to `Coin` with `sui::coin::from_balance` and `sui::transfer::public_transfer` to themselves.

For the NAVI position, `get_account_cap` returns `&AccountCap` directly from the shared `MyStruct`. NAVI's `incentive_v3::claim_reward_with_account_cap` / `withdraw_with_account_cap` accept `&AccountCap` (immutable reference) as the sole authority and pay the returned `Balance` to the caller, so the leak turns the `MyStruct`-wrapped capability into a public capability.

## Exploit path (already executed on-chain)

On **2026-08-02T14:16:29.784Z**, tx `5qQ4ZMVxicvxbwVtVmSugLF2k1urYtqxtMwwMfVWHNY4` called attacker package `0x38ca…::attack::drain_flash<USDC,USDC>`:

1. `attack::drain` → `suidollar::get_balance<USDC>(Treasury<USDC>)` splits all 30,783,399 micro-USDC (`30.783399 USDC`), then `get_fee_balance<USDC>` splits the remaining 10 fee micro-USDC and joins it (`30,783,409` total micro-USDC).
2. The attacker swaps the 30,783,409 micro-USDC via Cetus pool `0x51e883ba…cd2ab` (`SwapEvent atob=true amount_in=30783409 amount_out=44662349131 fee=15392`).
3. A DeepBook v3 flash loan of 1 SUI (`1,000,000,000` MIST, event `FlashLoanBorrowed`) is returned; the remaining **44,662,349,131 MIST = 44.662349131 SUI** is transferred to the attacker as `Coin<SUI>` `0x19a5a9e82a56d4071414a6ddd744b0b97be71e6f8002caedf9876d65a25b6bcb`.

### Before / after state (`Treasury<USDC>`)

| | Version | balance | fee_balance |
|---|---:|---:|---:|
| Before exploit | 656394200 | `30783399` (30.783399 USDC) | `10` (0.000010 USDC) |
| After exploit | 957025854 | `0` | `0` |

The residual existed because the team's 2025-10-21 sunset used 55 `userWithdraw` calls and left 30.783409 USDC of dust in the shared Treasury (DefiLlama marked the adapter dead on 2025-10-21). All four Treasury objects (`USDC`, `SUI`, `wUSDC`, `WETH`) now hold 0/fee 0.

## Live remaining value (same bug class)

The public `get_account_cap` leak is still live. Navi storage user info for account `0x70b4…28f6` shows **no open collateral or loans** (`collaterals=[]`, `loans=[]`), but unclaimed NAVI v3 CERT (vSUI) rewards remain in three rules:

| Pool | Rule | Option | user_total_rewards (raw) | claimed (raw) |
|---|---|---:|---:|---:|
| USDC | `0xae82946d…ab9da` | 1 (supply) | 8,131 | 0 |
| USDC | `0xcff23ed9…8318d` | 3 (borrow) | 7,148,344 | 0 |
| SUI | `0xd483f186…07e5a` | 1 (supply) | 84,687,175,687 | 0 |
| SUI | `0x5b10e899…c437` | 3 (borrow) | 0 | 0 |

Total claimable = **84,694,332,162 raw = 84.694332162 CERT/vSUI** (vSUI 9 decimals; ≈ **$52** at ~$0.61–$0.62). `get_user_claimable_rewards` computes `user_total_rewards - user_rewards_claimed` and `calculate_user_reward` adds `ray_mul(user_balance, index_diff)`; because user effective balances are 0, the stored totals are the full claimable amounts. Active RewardFund<CERT> `0x7093cf7549d5e5b35bfde2177223d1050f71655c7f676a5e610ee70eb4d93b5c` holds `397,362,574,944,836` raw vSUI (>> claimable).

Exploit PTB path: `suidollar::get_account_cap(&MyStruct 0x3481…)` → `incentive_v3::claim_reward_with_account_cap<CERT>(Clock 0x6, Incentive 0x6298…, Storage 0xbb4e…, RewardFund 0x7093…, [USDC/SUI coin type strings], [rule ids], Result(0))` → `coin::from_balance` → `transfer::public_transfer` to attacker.

## Economics

- Historical extraction: 30.783409 USDC drained; swapped to 44.662349131 SUI; gas `computationCost 100000 + storageCost 14774400 - storageRebate 13648536 = 1,225,864 MIST` (0.001225864 SUI ≈ $0.00084) plus nonrefundable 137,864 MIST already included in net gas. Net ≈ **$30.78** at implied swap price (44.662349131 SUI = 30.783409 USDC). Flash loan repaid atomically with no fee observed.
- Live remaining claim: ≈ **$52** in vSUI for gas-only PTB interaction; no capital lockup, KYC or allowlist.

## PoC / reproduction

- Read-only reproduction script: `research/campaigns/remaining-defi-categories/waves/wave_34/work/suidollar-basis/poc/repro.py`
- Executed output: `.../poc/repro_output.txt` (asserts v2 public getters, exploit tx status/swap/Coin<SUI>, Treasury<USDC> before/after versions and all-zero current Treasuries, NAVI UserInfo empty, reward tables 84,694,332,162 claimable vs 0 claimed, RewardFund ≥ claimable).
- On-chain exploit tx: `5qQ4ZMVxicvxbwVtVmSugLF2k1urYtqxtMwwMfVWHNY4` (public Sui mainnet; full transaction/effects snapshot in `.../evidence/exploit_tx_5qQ4.json`).
- Harness source / disassembly: `.../evidence/suidollar.move`, `suidollar_v2.disasm.txt`, `attacker_attack_module.disasm.txt`, `suidollar_summary.json`.

## Risks / notes

- The historical exploit is atomic and needs only gas; the live reward claim needs a PTB caller with no privileged role. Both rely on the same v2 upgrade design mistake (`public` instead of `public(package)` / capability-gated getters).
- Upgrade authority is a single address (`0xeef2…`, UpgradeCap `0x4481…`) with no timelock/multisig; a future upgrade by this key can change any behavior (U-01/BAS-12).
- Protocol is sunset (`suidollar.io` GoDaddy parked; DefiLlama dead since 2025-10-21). Do not treat zero TVL as safety: the code is still callable and NAVI rewards remain claimable.
- Skills: nemesis loop exposed v1→v2 getter/auth asymmetry; state-inconsistency-auditor mapped Treasury/AccountCap coupled state + NAVI reward tables; feynman-auditor verified the cross-module helper purpose and confirmed the on-chain exploit.

**Falsifier:** a pinned Sui package/state proof showing `get_balance`, `get_fee_balance` or `get_account_cap` are not `public`, that tx `5qQ4…` did not zero `Treasury<USDC>` version 656394200 (30,783,399 + 10), or that NAVI user `0x70b4…` claimed ≥ 84,694,332,162 raw vSUI / all RewardFund<CERT> balances are zero.
