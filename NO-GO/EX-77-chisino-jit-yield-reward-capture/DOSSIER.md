# Chisino — JIT pUSD deposit captures pending Aave yield routed through FeeDistributor on `play()`

**Campaign verdict:** EXTRACTABLE (confidence **MEDIUM** — historical real-flashloan proof at block 33181738; timing/yield-accrual gate at current pin 35090000)
**Protocol:** Chisino (`chisino`, queue rank 680, Luck Games / `nft-gaming` track)
**Chain:** MegaETH (chain id 4326)
**Current pin:** block **35090000**, hash `0xf33c736647b195ed5ab460c4ab9f45740ee2b8861295068eb056d9a9ab245b4c`, timestamp 1797887011
**Historical proof pin:** block **33181738**, hash `0x44f9e46e2f01edd152b8196f0696c1e0e3868e663c35892eeaef2df598c8aec2`, timestamp 1795978749 (the last harvest window; actual harvest tx `0xfe6efcc3325d14e83315451fd8861c4798bf1bc10af33e7485e14e499f507f11` at block 33181739)
**PoC:** `research/campaigns/remaining-defi-categories/waves/wave_14/work/chisino/fuzz/test/ChisinoJIT.t.sol`
**Evidence:** `work/chisino/evidence/chisino_poc_fuzz1000.log`; pinned state `work/chisino/recon/chisino_pinned_state.json`; traces `work/chisino/traces/0xfe6efcc...json`

## Addresses (all verified on MegaETH at block 35090000 unless noted)

| Role | Address | Notes |
|---|---|---|
| pUSD receipt token | `0x4fd02a1A80923cE1D7E70A8719421431Ea286941` | verified StableYieldWrapper (10,744 B, hash `0xa2d0beb9...`); supply 7,679.860130 pUSD; eligibleSupply 1,575.331611; pendingYieldAssets 3.442061 pUSD; owner Safe 2/5 |
| Aave yield adapter (current) | `0x99B09549CA6e0F082E449D341111290e50F5cdB2` | holds 7,683.302190 aMegUSDm (`0x5dF8...9500`); wrapper=pUSD; asset=USDm (`0xFAfD...79E7`); totalValue 7,683.302190980623913107 |
| YieldController / GameRewardsController | `0xe44ea66B1e1B60aeCb892384C632f407558f21AD` | pUSD yieldRecipient; controller role on game/vault/rewarder; harvest + 50/50 split + feePool→rewarder notify + protocol claim/donate |
| ScratchGame | `0xe237cbd7a4A758250b0906EBf2BaBa8CDd88B7C6` | `play()` costs 3 pUSD (1.5 vault + 1.25 prizePool + 0.25 Safe fee) and mints 1 ScratchTicket; triggers controller `0xa26a1ffa()`/`d0b0ce95()`/`dacfda66()`; lastHarvest 1795978750, cooldown 3600 |
| FeeDistributor / Rewarder | `0x30995ba1eFfEFd23d29d8D97410A0d4be080657b` | holds 16.524794 pUSD; pUSD transfer hook `onBeforeTokenTransfer`; `notifyDistribution(uint256)` role-gated to controller; `claim(address)` public for msg.sender |
| TicketClaimVault | `0x0C2336821E0769AD3e12Bb306992637197791589` | holds 6,042.526743 pUSD; ticket supply 3,919; deposit 1.5 pUSD; current ticket value 1.542936 pUSD; maturity threshold 3.0 pUSD (not mature) |
| ScratchTicket (ERC-721) | `0x8cEcD97933c0443E762feF39D072C2343f4fCa81` | 3,919 supply; transfer restricted by whitelist validator `0x9cb95b...`; marketplace `0xe154...` whitelisted |
| ScratchPrizePool | `0xbc8582eb31fFd0202d241620c967f5914388888a` | 1.315438 pUSD at pin; no GAME_ROLE holder at pin; Safe drained earlier via self-added game role (admin path, rejected) |
| FeePool | `0xB332b6D3579C24C1F1A789Bc232e135Dd1F4Bf0c` | 0 pUSD at pin; controller transfers its balance to rewarder and calls notifyDistribution |
| ChisinoProtocol v2 | `0xed0A1FD73C035AcaEe682a39c32132169f30e2e1` | verified source; holds 285.576658 pUSD; totalProtocolBalances 282.011303 pUSD; no GAME_ROLE holders at pin |
| StakingManager v2 / HOUSE | `0xAE804797...f559` / `0xC1D160...7352` | totalStaked 0; all 100M HOUSE held by Safe (excluded); 44.037277 pUSD epoch dividends stranded; not part of the JIT path |
| Protocol owner Safe | `0x7ACFFA20dc59b17aDa1fb90952dD3Ae361E32726` | Safe 2-of-5; owner/admin of pUSD/game/vault/protocol/marketplace; fee wallet |
| Underlying / venue (external) | USDm `0xFAfDdbb3FC7688494971a79cc65DCa3EF82079E7`; aMegUSDm `0x5dF82810CB4B8f3e0Da3c031cCc9208ee9cF9500`; Aave pool `0x7e324AbC5De01d112AfC03a584966ff199741C28` | Aave v3 flashloan premium 5 bps (0.05%) |
| Deployer lineage | EOA `0x70f25531880495A86ceC1542b5978674445B0F1E` | direct CREATE of 51 Chisino contracts in 43 runtime code-hash clusters (blocks 13,910,976–19,033,014); no factory; full table in `addresses/chisino.json` |

## Bug / root cause

`ScratchGame.play()` calls the controller to harvest pUSD's Aave yield on every play. The controller:

1. calls `pUSD.harvest()`, which mints the accrued Aave yield as pUSD to the fixed `yieldRecipient` (the controller);
2. splits the yield: roughly 50% to the ticket vault (`notifyYield`), roughly 50% to `FeePool`, and a tiny remainder to the prize pool;
3. transfers the entire `FeePool` balance to the `FeeDistributor` (rewarder) and calls `notifyDistribution(amount)`;
4. claims the protocol's reward share via `claimFor` and donates it to `ChisinoProtocol`.

The rewarder's share accounting is **balance-weighted at notification time**: pUSD's ERC-20 `_update` calls `rewarder.onBeforeTokenTransfer(from,to)` before each mint/burn/transfer. That hook settles accrued rewards and sets `userRewardPerTokenPaid` for the affected accounts, but it does **not** lock rewards, snapshot holders, or require a minimum holding period. `notifyDistribution(amount)` increases `rewardPerTokenStored` by `amount / pUSD.eligibleSupply()` using the *current* eligible supply. pUSD `deposit()`/`withdraw()` are permissionless, 1:1, no-fee, and return/accept USDm in the same transaction.

Therefore an attacker can flash-borrow a large amount of USDm, deposit it to mint pUSD **immediately before** triggering `play()`, own almost all of `eligibleSupply` when the controller distributes the newly harvested feePool pUSD, claim the reward, withdraw all pUSD back to USDm, and repay the flashloan — all in one transaction. Existing pUSD holders receive only the fraction corresponding to their much smaller balances. The trigger is permissionless: the attacker calls `play()` themselves (paying the 3 pUSD ticket price), and `lastHarvest + 3600` has already elapsed.

The vulnerability is an instance of **reward/incentive accounting without a pre-distribution snapshot** (universal U-07, gaming reward accounting). It is not a privileged path: no role, signature, oracle, or victim transaction is needed. The game's own ticket purchase cost (3 pUSD) is the only protocol fee; the ticket NFT is valued at zero in the proof because it is not mature/redeemable (vault ticket value 1.54 pUSD vs 3.0 pUSD maturity threshold).

## Path

1. `Aave.flashLoanSimple(attacker, USDm, X, "", 0)` (0.05% premium).
2. In `executeOperation`: `USDm.approve(pUSD)`, `pUSD.deposit(X, attacker)` → receive X pUSD. This raises `eligibleSupply` from E to E+X.
3. `pUSD.approve(ScratchGame, 3e18)`; `ScratchGame.play()`:
   - transfers 1.5 pUSD to vault, 1.25 pUSD to prize pool, 0.25 pUSD to Safe fee wallet (total 3 pUSD);
   - mints 1 ScratchTicket to attacker;
   - calls controller harvest/distribution; rewarder notifies `P` pUSD (feePool share) to current holders, of which attacker owns `X/(E+X)`.
4. `Rewarder.claim(attacker)` → transfers attacker's pUSD reward to attacker.
5. `pUSD.withdraw(pUSD.balanceOf(attacker), attacker)` → burns pUSD and returns USDm 1:1 via the Aave adapter.
6. `USDm.approve(Aave, X + premium)`; Aave pulls the flashloan repayment. Net USDm remains in the attacker contract (and the attacker holds 1 ticket NFT, counted at 0).

## Historical before/after state and PoC (block 33181738, real Aave flashloan)

Pinned state before attack: pUSD totalSupply **7,511.658211 pUSD**; totalManagedAssets **7,819.981659 USDm**; pendingYieldAssets **308.323447508373176992 pUSD**; eligibleSupply **1,573.097537 pUSD**; lastHarvest 1,781,809,873 (June 2026; cooldown long expired). At block 33181739 the next `play()` harvested the full 308.323449 pUSD. The trace for that real transaction (`0xfe6efcc...`) shows the exact split and controller calls.

PoC `test_JIT_rewards_real_flashloan` (X = 20,460 USDm, actual Aave v3 flashloan):

| Item | Before | After / result |
|---|---:|---:|
| pUSD pendingYieldAssets | 308.323447508373176992 | 0 (harvested) |
| pUSD totalSupply | 7,511.658211493483425244 | end state 7,679.860129591973891441 (after +20,460 deposit, +308.323 harvest, −20,600.121 attacker withdraw) |
| pUSD eligibleSupply | 1,573.097537042299867836 | 22,033.097537 during distribution → back after withdraw |
| Controller harvest / pUSD | — | 308.323449337801852140 pUSD minted to controller |
| Vault share / FeePool share / prize share | — | 154.129005877483816960 / 154.129005877483816961 / 0.065437582834218219 pUSD |
| FeePool → Rewarder notifyDistribution | — | 154.129005877483816961 pUSD |
| Attacker reward earned and claimed | — | **143.121530390103736434 pUSD** |
| Attacker flashloan principal repaid | 20,460 USDm borrowed | 20,470.23 USDm owed (0.05% = 10.23 USDm) |
| Attacker net USDm after repayment | 0 | **+129.891530390103736434 USDm** |
| Ticket NFT held | 0 | 1 (valued at 0 in economics) |

Direct-capital model (`test_JIT_rewards_historical_direct_model`) independently reproduces `reward earned = 143.121530390103736434 pUSD`, ticket cost = 3 pUSD, modeled flash fee = 10.23 USDm, net after fee = **129.891530390103736434 USDm**. The fuzz test (`testFuzz_historical_JIT_profit`, 160-bit amount bound 500–250,000 USDm; 1,000 runs in the evidence log) passes with net > 0 for the full tested range; at the low end 500 USDm yields ~30.75 USDm net after fee and ticket.

Gas is negligible on MegaETH: block base fee 1,000,000 wei (0.001 gwei); ~1.75M test gas = 1.75e-6 ETH (≈$0.005 at ETH ~$3,000). The net remains ~$129.89 even at 1,000× gas.

## Current pinned state (block 35090000) and timing gate

At the current pin, `lastHarvest = 1,795,978,750` (Nov 29 2026); current timestamp `1,797,887,011`; cooldown 3,600s has elapsed. The same deployed code is still live, but pendingYieldAssets is only **3.442061388650021666 pUSD** because no time has accumulated since the last harvest (eligibleSupply 1,575.331611 pUSD; rewarder currently holds 16.524794 pUSD of earlier liabilities).

`test_current_state_direct_capital_is_loss` uses the reward-share optimum X=754 USDm and the same deployed contracts: reward earned **0.555297810360057568 pUSD**, ticket cost **3 pUSD**, net vs capital **−2.444702189639942432 USDm** (counting the ticket as zero and before any flash fee). A real 20,460 USDm flashloan at the current pin cannot even repay (shortfall ~11.63 USDm, `ERC20InsufficientBalance` on repayment); the 754 USDm variant has the same negative net.

Break-even math (P = feePool share ≈ 0.4999·Y, E = 1,575.33 existing eligible pUSD, flash fee f = 0.0005, ticket cost c = 3 pUSD):

- Attacker gross reward for flash amount X: `P·X/(E+X)`.
- Flash fee: `f·X`; net (ticket zero) = `P·X/(E+X) − f·X − 3`.
- Optimal `X* = sqrt(P·E/f) − E`; maximum net = `P − 2·sqrt(P·E·f) + f·E − 3`.
- Setting max net = 0 gives **P ≈ 6.86 pUSD**, i.e. **pendingYieldAssets Y ≈ 13.7 pUSD** for a flashloan attacker (with current E). Using own capital (no flash fee), large X makes gross approach P, so threshold is **Y ≈ 6.0 pUSD** (for practical X, a few pUSD more). The ticket's 1.54 pUSD accounting value is not usable because it is not mature/redeemable (3.0 pUSD threshold); ignoring it is conservative.
- Current pending Y = 3.442 pUSD; at the observed post-harvest accrual of ~0.156 pUSD/day, Y=6 is ~16 days and Y=13.7 is ~66 days away; the historical window accrued at ~2.18 pUSD/day (Y was 308). **Trigger:** an Aave yield accrual/harvest window opens when pendingYieldAssets crosses the break-even (currently ~6–14 pUSD); the attacker can then self-trigger with `play()`. Earlier harvest before break-even only resets the clock; the strategy is to deposit only for the trigger transaction, so capital has no lockup while waiting.

## Additional audited surfaces (no other current unprivileged extraction)

- **StakingManager / HOUSE**: all 100M HOUSE is held by the Safe `0x7ACF...`, which is excluded from pUSD eligible supply; totalStaked = 0 and circulating HOUSE = 0. `stake` cannot be funded permissionlessly; the 44.037 pUSD epoch dividends sit unattributed. No unprivileged reward path.
- **ChisinoProtocol v2/v1**: verified source; no GAME_ROLE holders at pin; v2 holds 285.576658 pUSD of protocol bankroll; v1 holds 45.305026 pUSD with GAME_ROLE revoked. Donation/score paths are role-gated or only accept transfers; no caller payout.
- **TicketClaimVault**: 6,042.526743 pUSD backing 3,919 tickets; `redeem` (selector `0x0aa06f27`) requires ownership/approval and maturity (`targetAssets`/maturity threshold 3.0 pUSD); ticket value 1.542936 pUSD and all tickets are not mature at pin. Marketplace listing prices (0.5 pUSD) are secondary-market transfers, not vault redemption. No double-claim/unbacked redemption found.
- **ScratchGame RNG / prizePool**: `fulfillRandomness` (`0x0695a252`) is fulfiller-only (EOA `0x9175...`, EIP-7702 delegated to Simple7702Account); `play`/`playBatch` debit exact 3 pUSD per ticket; prizePool has no GAME_ROLE holder at pin (Safe previously added itself and drained ~2,? pUSD as admin — privileged, rejected), so prize payouts are not an unprivileged source.
- **Marketplace / transfer validator**: ticket transfers go through whitelisted validator (`0x9cb9...`) or owner/approved; marketplace `buyListing` pays seller + 0.01 pUSD Safe fee; no arbitrary-call/approval drain found in traces.
- **pUSD deposit/withdraw**: 1:1, no fee, nonReentrant; round-trip is lossless except ticket/gas; no first-depositor or adapter migration path (migrationPending=false, effectively unpaused).

## Reproduction

```bash
cd research/campaigns/remaining-defi-categories/waves/wave_14/work/chisino/fuzz
forge test --match-path test/ChisinoJIT.t.sol -vv
# 4 tests: historical direct model, historical real Aave flashloan, current-state loss, fuzz
forge test --match-path test/ChisinoJIT.t.sol --match-test testFuzz_historical_JIT_profit --fuzz-runs 1000 -vv
```

The test file creates forks directly from `https://mainnet.megaeth.com/rpc` at block 33181738 and block 35090000. The real-flashloan test deploys `JITBorrower`, calls Aave `flashLoanSimple` on USDm, and asserts net profit >100 USDm; the current-state test asserts net <0 at block 35090000.

## Risks / caveats

- **Timing gate:** at the current pin the attack is negative; it becomes positive only once pending pUSD yield accumulates past ~6 pUSD (own capital) / ~13.7 pUSD (flashloan) or equivalent after a harvest. This is a wait/accrual trigger, not a privileged role or user action.
- **Competition / one-shot:** any other player's `play()` (or a competing attacker) harvesting the same window removes the pending yield; the first caller after distribution wins the feePool share. Attackers should use a private bundle or monitor pendingYieldAssets and play atomically.
- **Flash liquidity / flash fee:** Aave USDm pool had >2.4M USDm liquidity at the historical block; 20,460 USDm was verified. At smaller pools/amounts, optimal X scales as above; 0.05% fee is small relative to 50% yield capture at historical yield.
- **Ticket cost / prize risk:** ticket cost 3 pUSD is real; ticket NFT value 1.54 pUSD is ignored because not mature; any prize from randomness is ignored (upward optionality only, and prizePool currently lacks a GAME_ROLE holder).
- **Underlying protocol risk:** Aave adapter/pUSD owner can migrate adapter or change yieldRecipient (privileged); pUSD is currently unpaused and migrationPending=false. Profit assumes pUSD remains solvent and adapter `canCover` holds (it does at pin).
- **No admin paths counted:** Safe 2-of-5, deployer/controller roles, prizePool admin drain, adapter migration, and rewarder role-gated functions are not part of this finding.

## Suggested mitigation

- Snapshot/weight reward accrual to balances held before the harvest window (e.g., record eligible balances at the last distribution epoch and only pay holders present at that snapshot; require a minimum holding age / cooldown for newly deposited pUSD to become reward-eligible).
- Alternatively separate the game-triggered harvest from immediate holder reward notification (accrue yield into a vesting stream over time, or delay `notifyDistribution` by at least one epoch), so a same-transaction deposit cannot own the newly notified balance.
- Consider charging a small deposit/withdraw fee for pUSD held under one block or introducing a time-weighted reward index so flash deposits cannot capture yield.
