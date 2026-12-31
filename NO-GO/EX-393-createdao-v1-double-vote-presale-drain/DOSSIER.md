# CreateDAO — v1 double-voting governance takeover drains live DAOForum presale ETH

**Protocol:** CreateDAO (DAO Service Provider, `services-tools` track; DefiLlama id 6410; queue/audit rank 2713; wave 55 agent 8)
**Verdict:** **EXTRACTABLE** — confidence **HIGH** (fork-proven on deployed code; net positive, low absolute value)
**Chains:** Base (chain id 8453) primary exploit; v1 live on Arbitrum, Base, Gnosis, Polygon, Unichain, World Chain (+ Sepolia testnet); v2 live on Ethereum, Arbitrum (+ Sepolia)
**Pinned blocks:** Base **76,714,816** (exploit/state); Ethereum **26,734,708**; Arbitrum **537,691,823**; Gnosis **50,035,134**; Polygon **99,885,102**; Unichain **67,784,841**; World Chain **39,598,205**

## Addresses

### Exploit target — Base v1 deployment family (`DAOFactoryProxy` 0x8d2D2fb9388B16a51263593323aBBDf80aee54e6, owner 0x983332bB0b689Ed97907F658525d19F4D876D96c)

| Role | Address | Code / state at pinned block |
|---|---|---|
| v1 `DAO` (governance) | `0x2FE3973e226269a83aC17bEeE782af7AfEf05407` | 276 B EIP-1967 proxy (impl `0xB145c8d584CedDccD4f94F66C89756A0631c75C6`), nonce 2 (one presale clone created) |
| v1 `DAOStaking` | `0x2479ae09301D6e31538A45EF5126d8A5fE0E45bc` | 276 B proxy (impl `0xD2F83f224fb0F80b2aCeDe80B434233Dcf12ea5F`); `totalStaked = 1,785,151.0 DFT` |
| v1 `DAOToken` (DFT, 18 dp) | `0xde076c66eAd84c962248E19CD0099cE36B9B5b38` | 276 B proxy (impl `0xaaFac8c7e69454227175CCa3b6b530a54F0bD328`); totalSupply 100,000,000 DFT; creator 100,000 DFT; treasury 94,499,999 DFT; presale 499,550 DFT; staking 1,785,151 DFT |
| v1 `DAOTreasury` | `0xbd8DFA2Aa2EC5C9b452569cF0F9a76069ADaFAa3` | 286 B proxy (impl `0x9242a33dc5e6C7b010866BDDb1e2C5c4931F5a4D`); ETH = 0 before exploit |
| v1 `DAOPresaleProxy` (DAOForum DFT presale) | `0x2aA298C4CEe1f388228372a74675E242A570d236` | 195 B proxy (impl `0x2A19401B1586173766F6E9bb8E186519c23b7bC8`), created by DAO at nonce 1; **ETH balance = 450,000,000,000,000 wei = 0.00045 ETH**; `totalEthRaised=450,000,000,000,000`, `totalEthPaidOut=0`, `getTokensSold=450e18`, token balance 499,550 DFT, initialPrice 1e12/decimal, paused=false |

### v2 family (verified non-extractable; audited sibling)

- **DAOFactory v2** `0xc852E5Cb44C50614a82050163aB7170cB88EB5F9` on Ethereum, Arbitrum, Sepolia (6488 B; CREATE2 by `0xeB61B05Ad0DDffB6Db15ff84aa44ab0Cb06e5699`); implementations: token `0x4516F43c475A4c469367A1AfD2998FC30CF8C3B6`, governor `0xC6Ee7F3D2D3BbA67d0a2a6562d5b6A416e390141`, timelock `0xf8354d8F218cE905ddf3a24c88F3358ece319373`. 8 DAOs on Ethereum, 8 on Arbitrum, 9 on Sepolia.
- **Ethereum Zenland DAO timelocks** hold real assets but are not permissionlessly reachable: `0xcF3f26F73AEc469dfc5a0940b157214fD730B0FB` (4.555 USDC + 5.93 USDT), `0xA9790aC657BD38C8Ef2568c1642b02d2B96F20dD` (26.84 USDC + 216.72 USDT) — ZEN tokens have zero DEX liquidity; creator holds 1,003,000 / 5,000,000 ZEN.
- **Arbitrum DAOForum v2 timelock** `0x27c58eeF1f6442b03864c67B08143a067Fa525E8` holds 9,300,000 DFR and Uniswap v4 position NFT tokenId 188048 (`0xd88f38f930b7952f2db2432cb002e7abbf3dd869`, liquidity 7,071,014,999,960,591) worth ~559.68 USDC + 89,336.08 DFR (~$1,119 at pool price). DFR totalSupply 10,000,000; threshold/quorum = 100,000 DFR; the pool has only 89,366.57 DFR and 2/3 Safe `0x90ef4a…` holds 493,000 DFR, so an unprivileged attacker cannot reach threshold; v2 Governor/Timelock role graph is closed (no DEFAULT_ADMIN_ROLE holder, proposer/canceller = governor, executor = address(0), minDelay 3h/1d).

## Bug

CreateDAO **v1-core** uses a custom governance implementation whose voting weight is read from live staking state with **no snapshots and no vote lock**:

- `DAOStaking.getVotingPower(account)` = current `stakedAmount[account] * timeMultiplier / 10000` (no checkpoint).
- `DAOStaking.unstake(amount)` is callable immediately after voting and returns the tokens.
- `DAOProposals.vote(proposalId, support)` only checks `!proposal.hasVoted[msg.sender]` and adds the caller's *current* `getVotingPower(msg.sender)`; `hasVoted` is per address.
- `DAOExecutor.execute(proposalId)` checks `totalVotes = forVotes+againstVotes`, `totalStaked = staking.totalStaked()` **at execution time**, requires `(totalVotes*10000)/totalStaked >= core.quorum (5000 = 50%)` and `forVotes > againstVotes`.

Therefore the same DFT tokens can be staked, voted, unstaked, transferred to a fresh address, restaked, and voted again. CreateDAO's own v1-core README explicitly states this vulnerability and deprecates v1 ("vulnerable to a Sybil / Double-Voting attack").

A second v1 amplification bug exists in `DAO._authorizeUpgrade`: `DAOExecutor.execute` sets `core.executingProposal = true` before external calls, and `_authorizeUpgrade` skips the owner check whenever `executingProposal` is true. During any ETH transfer from the treasury to an attacker contract, the attacker can re-enter `DAO.upgradeToAndCall(arbitraryImpl, data)` and seize the DAO with arbitrary implementation code. The exploit below does not need this extra step (it directly passes a `Transfer` proposal), but the upgrade path can be used after any passed ETH-transfer proposal to take full DAO control.

## Path (unprivileged, public capital only)

1. Attacker starts with 1.4 ETH (transient public capital; recovered after voting).
2. Call `DAOPresale(0x2aA…).buy(tokensBought, block.timestamp)` with `msg.value = 1.4 ETH`. `calculatePurchaseAcrossTiers(1.4e18)` = **464,358.7627776124 DFT** (≤499,550 presale inventory). Presale ETH becomes 1.40045 ETH.
3. `DFT.approve(staking, max); staking.stake(tokensBought)`. `getVotingPower(this) = 464,358.76 DFT ≥ 1e18` (v1 `minProposalStake`).
4. Create two proposals as the attacker:
   - `dao.proposePresaleWithdraw(presale)` (proposalType PresaleWithdraw), and
   - `dao.proposeTransfer(address(0), attacker, expectedTreasuryEth)` where `expectedTreasuryEth = address(presale).balance - presale.calculateSellReturn(tokensBought)` = 449,999,999,935,192 wei.
5. Vote `true` on both proposals from attacker; **immediately `unstake(tokensBought)`**; transfer the 464,358.76 DFT to second address `VOTER2`; from `VOTER2` stake, vote `true` on both proposals, unstake, transfer DFT back.
   - Each proposal now has `forVotes = 928,717.5255552248 DFT`, `againstVotes = 0`, while `totalStaked` at execution is the pre-existing 1,785,151 DFT (attacker unstaked). Quorum ratio = 928,717.5255552248 / 1,785,151 = 52.02% ≥ 50%.
6. Approve presale to pull DFT; call `presale.sell(tokensBought, 0, block.timestamp+1)`. Sell returns **1.400000000000064808 ETH**, recovering the entire 1.4 ETH purchase capital (plus 64,808 wei rounding dust); presale ETH left = 449,999,999,935,192 wei.
7. Wait 3 days (`block.timestamp >= proposal.endTime`). Anyone may call `dao.execute(pidWithdraw)`: `DAOPresale.withdrawToTreasury()` sends all 449,999,999,935,192 wei to `DAOTreasury`. Then call `dao.execute(pidTransfer)`: `DAOTreasury.transferETH(attacker, 449,999,999,935,192)` sends ETH to attacker.
8. Net: attacker recovers the 1.4 ETH purchase capital and **extracts the pre-existing 450,000,000,000,000 wei (0.00045 ETH)** from the presale; DFT balance returns to 0, `tokensSold` returns to 450, `totalStaked` back to 1,785,151 DFT.

### Live before / after state (Base block 76,714,816; CI fork run 52488445027)

| Quantity | Before | After |
|---|---:|---:|
| Attacker ETH (test contract, starts 2 ETH funded) | 2.000000000000000000 ETH | **2.000450000000000000 ETH** |
| Attacker DFT / staked DFT | 0 / 0 | 0 / 0 |
| Presale ETH | 450,000,000,000,000 wei | 0 |
| DAOTreasury ETH | 0 | 0 |
| Presale DFT inventory | 499,550 DFT | 499,550 DFT |
| DFT `tokensSold` | 450 DFT | 450 DFT |
| Staking `totalStaked` | 1,785,151 DFT | 1,785,151 DFT |
| Attacker net profit (pre-gas) | — | **450,000,000,000,000 wei = 0.00045 ETH** |

### Economics

- **Profit:** 0.00045 ETH ≈ **$1.40** at ~$3,100/ETH (pinned 2026-12-29).
- **Gas:** Foundry CI test consumed **1,998,351 gas** for the full sequence of calls; with separate transaction intrinsic costs (~10–12 txs) ~2.0–2.3M gas total. Base baseFee at pin ≈ **0.005 gwei** (`eth_gasPrice` 0.006 gwei), so L2 execution gas ≈ `2.3e6 × 6e6 wei ≈ 1.4e13 wei = 0.000014 ETH` plus small Base L1 data fee (same order or less). Profit ≈ **30–40× gas**; even at 0.05 gwei gas = 0.00012 ETH, still net positive (~3.7×).
- **Capital:** 1.4 ETH is required only transiently for ~minutes (buy DFT → stake/vote/unstake → sell DFT back; recovered same day). The 3-day voting period locks no attacker capital (DFT sold back after voting, before execution). Even counting 1.4 ETH for 3 days at 5% APR (~$0.00005/day ≈ $0.0006 total), net remains ~$1.39.
- **Preconditions / risks:** original staker's 1,785,151 DFT stake must remain at execution to serve as quorum denominator; if it is unstaked, attacker can simply leave 1 wei of DFT staked (or adapt `totalStaked` denominator) and still pass. If presale ETH is withdrawn/consumed by a third party before execution, profit shrinks to zero; at pinned state no one else controls withdrawal except governance. The v1 factory is deprecated but still live and active on all six mainnet chains (Base 9 DAOs, Arbitrum 5, Polygon 5, Gnosis 2, Unichain 1, World Chain 1); no other live v1 DAO holds external value (all 23 v1 treasuries have 0 ETH and only their own illiquid token; ShillDAO presale holds 0 ETH; all token DEX liquidity is 0 per DexScreener/Uniswap). v2 DAOs hold ~$1,373 of real assets but are protected by snapshot ERC20Votes + timelock and have no DEX-listed tokens.

## PoC and reproduction

- Harness: `research/campaigns/remaining-defi-categories/waves/wave_55/work/createdao/fuzz/test/CreateDAOExploit.t.sol`
  - `test_exploit_v1_doubleVote_presaleDrain()` — PASS (gas 1,998,351; profit asserted == 450,000,000,000,000 wei)
  - `testFuzz_buySell_roundtrip(uint256)` — PASS (1,000 fuzz runs; direct buy/sell round-trip only rounding dust <1e12 wei, presale not drained)
  - `test_known_positive_control()` — PASS (deliberately vulnerable sink detected by the same harness)
  - `CreateDAOV2.t.sol::test_ethereum_v2_state_and_auth()` — PASS (v2 factory/role/value checks at Ethereum block 26,734,708)
- GitHub Actions CI (isolated VM): final combined run `52488445027` job `full` (Base fork block 76714816, 1,000 fuzz runs, exploit + fuzz + v2 auth tests all PASS; artifacts `waves/wave_55/work/createdao/ci-artifacts/run-52488445027/`, log `audit-ci-w55-createdao-full/ci-run-full.log`).
- Reproduce locally:
```bash
cd research/campaigns/remaining-defi-categories/waves/wave_55/work/createdao/fuzz
forge test --fork-url "$BASE_RPC" --fork-block-number 76714816 \
  --match-path test/CreateDAOExploit.t.sol -vv --fuzz-runs 1000
forge test --fork-url "$ETH_RPC" --fork-block-number 26734708 \
  --match-path test/CreateDAOV2.t.sol -vv
```

## Risks / remediation

- v1-core README acknowledges the double-voting flaw; v2-core fixes it with ERC20Votes checkpoints and OpenZeppelin Governor. The v1 contracts remain live and factory `createDAO` still accepts new DAOs on all six chains; the remaining presale ETH dust and any future v1 treasury deposits are at risk.
- Secondary v1 execution-time upgrade reentrancy: set `core.executingProposal=false` before external calls, or restrict upgrades to factory-registered implementations only.
- Recommended: pause/deprecate v1 factory via owner, sweep/withdraw presale dust via a benign governance migration, and migrate old DAOs; no admin/insider path is used by this exploit.
