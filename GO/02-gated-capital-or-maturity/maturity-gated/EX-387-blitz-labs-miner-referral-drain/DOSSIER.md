# Blitz Labs — BlitzMiner self-referral / persistent-miner payout drain (Wave 54 Agent 12 target A)

- **Protocol:** Blitz Labs (slug `blitz-labs`, DefiLlama id 1774, category Services, track services-tools; queue/audit rank 2671; `deadUrl=true`, `deadFrom=2023-12-01`)
- **Chain:** BSC (chainId 56), pinned block **142143470** (2026-12-29)
- **Target contracts:**
  - BLITZ token `0xF376807DcdbAa0d7FA86E7c9EAcC58d11ad710E4` (270,000,000 BLITZ; verified BEP20Token)
  - BlitzStaking BLITZ `0x8a6297D1DF7d0c84F0d5f600fe601b6D9Ce32f53`
  - BlitzStaking LP `0xAfCEe27282dFC68Eb4b7aEcbFdFfa1Fa8A04dbf7`
  - PancakeSwap V2 BLITZ/BUSD pair `0x000D27d4DFb3e336a6462A3435C3dd3953391bB7`
  - **BlitzMiner `0xa03a23450662Bdb4A37fCe0d5910a17EB9512e12`** (verified BlitzMiner)
  - **BlitzMiner Timer `0x27b68Da124A01b1d633e7F5DA196e12Fc0644BCa`** (unverified; decompiled)
  - Redemption vault `0x91960F075F55C02E6522B1bbBa9e4A16182459D2` (unverified; decompiled; 149,571,484.52 BLITZ / 0.000476 USDT)
  - Shared TeamFinance LockToken proxy `0x0C89C0407775dd89B12918B9c0Aa42Bf96518820` (impl `0x6dD27f2b82f78dD8A802A9228F340518280359F1`; third-party; 22.797 BNB, 0 BLITZ/LP)
  - Deployer/owner EOA `0x3E3f226455119d58574D7C4b9F0Fdaa25209dd46` (23 CREATEs; nonce 17 token, 32/33 staking, 135 timer, 136 BlitzMiner, 703 redemption)

## Bug / root cause

BlitzMiner is an insolvent "miner" Ponzi whose accounting and payout path lets a fresh unprivileged attacker capture existing BUSD pool funds and the Timer balance:

1. `Buy(address ref, uint256 amount)` pays `refRewards = amount * (REFERRAL + getBonusQuantic(ref) + getBonusPartnership(ref)) / 1000` to `ref` with **no `ref != msg.sender` guard** (self-referral allowed). Base referral is 8% (`REFERRAL=80/1000`), up to 9.1% with BLITZ tier + partnership bonus. A fresh attacker can self-refer and receive 0.4 BUSD immediately on a 5 BUSD buy.
2. The first Buy after the old Timer `moment = 1678413960` (and `lastUser = 0`) triggers `Timer.update` to transfer the Timer's entire BUSD balance **17.334261345030489875 BUSD** (plus 1% of the current Buy) into BlitzMiner. That windfall becomes part of BlitzMiner's BUSD pool, capturable through the miner accrual curve.
3. `Compound(true)` is public and converts accrued QUBIC to additional persistent miners (`miners += (qubicUsed + bonus) / 1,080,000`), increments `dailyCompoundBonus` once per ≥12h interval up to 11, and adds `qubicUsed/5` to `marketQubic`.
4. `Sell()` is public and resets `claimedQubic`/`lastCompound` but **never reduces `miners`**, so miners accrue indefinitely (8% of QUBIC per day at current `QUBIC_TO_HIRE_1MINERS=1,080,000`). The 60% `WITHDRAWAL_TAX` is skipped when `dailyCompoundBonus >= COMPOUND_FOR_NO_TAX_WITHDRAWAL` (11), so after 10 daily compounds the first Sell is untaxed and resets the counter.
5. The pool holds only 28.840898637807191730 BUSD against `totalStaked` accounting of 669,343.120586 BUSD (`totalDeposits=1414`, `totalWithdrawn=543,499.464475232415630383`), i.e. already insolvent by ~669,314 BUSD; a fresh attacker can nonetheless extract the residual 28.84 BUSD + 17.33 BUSD Timer balance over time.

## Path / PoC (fork of deployed BSC code)

Harness: `research/campaigns/remaining-defi-categories/waves/wave_54/work/blitz-labs/fuzz/test/BlitzLabsFork.t.sol`
(`test_attack_miner_extraction`, run via CI run `52481293140`; fuzz CI run `52481440641`; invariant CI run `52481740235`).

At pinned block **142143470**:
1. Attacker EOA `0xA77AC` is funded with 5 BUSD (model change: BUSD transfer from Binance whale `0xF977...` supplies capital; attacker holds 5 BUSD in reality) and approves BlitzMiner.
2. `Buy(attacker, 5e18)` (self-referral) — attacker receives **0.4 BUSD** immediate referral; `Timer.update` moves 17.334261345030489875 BUSD + 0.01 BUSD timer fee into BlitzMiner; `Compound(false)` sets `miners`, `dailyCompoundBonus=1`, `lastCompound=now`.
3. 30 days, each `vm.warp(now + 1 days)` then public `Compound(true)` — miners grow; `dailyCompoundBonus` reaches 11.
4. 30 days, each `vm.warp(now + 1 days)` then public `Sell()` — first Sell untaxed (60% tax waived, bonus resets), subsequent Sells 60% taxed; 5% fee to owner wallets; attacker receives payouts.

### Measured before/after (pinned BSC block 142143470)

| Item | Before | After |
|---|---:|---:|
| Attacker BUSD | 0 (then funded 5 BUSD capital) | **25.130936404310119954 BUSD** |
| Attacker net BUSD profit vs 5 BUSD capital | — | **+20.130936404310119954 BUSD gross** |
| Gas (62 tx incl. approve, 9,789,397 gas @ 0.05 gwei, BNB $461.90) | — | 0.00048946985 BNB = **$0.226086123715** |
| Attacker net after gas | — | **+19.904850280595119954 BUSD** |
| BlitzMiner BUSD | 28.840898637807191730 | **24.542595346721765908** |
| Timer BUSD | 17.334261345030489875 | **0** |
| Referral payout | — | 0.4 BUSD |
| MarketQubic / miners | 10.045342650238861462 / 0 | grown per public Compound/Sell rules |

## Economics

- Capital: 5 BUSD (attacker must hold/acquire BUSD and approve; no flash loan needed, no admin role, no signature, no oracle).
- Gross profit **+20.13 BUSD**, net after gas **+19.90 BUSD** (460% on 5 BUSD over 60 days at pinned pool state).
- Gate: **capital + timing + dormant pool** — attacker needs 5 BUSD and 60 daily calls (1 Buy + 30 Compound + 30 Sell; BSC block time/timestamps must advance one day per accrual because `getQubicSinceLastCompound` caps at 86400s). Trigger: first Buy after old Timer moment (already true at pin) plus 10+ daily Compound calls to set `dailyCompoundBonus=11`. If competing users sell the remaining BUSD first, payout caps at current BUSD balance and could shrink; at pin no activity since 2022 (`lastAutomateCallTime` 0x637cd2ac).

## Risks / notes

- Read-only fork PoC; no mainnet broadcasts/private keys.
- Attacker capital seeding uses `vm.prank(BUSD_WHALE)` to transfer 5 BUSD; this is a model change for capital supply only. Net is computed against the 5 BUSD initial capital (final 25.13 minus 5 = +20.13 BUSD).
- Other Blitz contracts were checked and did not yield unprivileged extraction: BLITZ token has no mint and owner/fee-only controls (0.3% tax); staking reward period ended at block 22,046,896 (withdraw only own stake; fuzz round-trip <=0); redemption `manage` owner-only and only 0.000476 USDT backing at 0.01 USDT/BLITZ; TeamFinance locker holds 22.797 BNB (no BLITZ/LP) with no unprivileged sweep/recover/withdraw and owner TeamFinance EOA.
- Owner/admin rug paths (`CHANGE_OWNERSHIP`, `CHANGE_QUANTIC`, tiers/referral, fee wallet changes) are privileged EOA 0x3E3f and excluded from unprivileged extraction.

## Reproduction

```bash
cd research/campaigns/remaining-defi-categories/waves/wave_54/work/blitz-labs/fuzz
BSC_RPC=https://bsc.publicnode.com forge test --match-test test_attack_miner_extraction -vv
BSC_RPC=https://bsc.publicnode.com forge test --match-test "testFuzz_" --fuzz-runs 1000 -vv
BSC_RPC=https://bsc.publicnode.com FOUNDRY_INVARIANT_RUNS=500 FOUNDRY_INVARIANT_DEPTH=100 forge test --match-contract BlitzLabsInvariantTest -vv
```

CI evidence: `waves/wave_54/work/blitz-labs/ci-artifacts/run-52481293140/` (poc), `run-52481440641/` (fuzz), `run-52481740235/` (invariant). Result JSON: `waves/wave_54/results/blitz-labs.json`. Address discovery: `addresses/blitz-labs.json`. No EX number assigned (parent assigns campaign EX IDs from EX-01).
