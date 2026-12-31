# Gaia DAO — GaiaIDO.claim(address _recipient) sends victim's GAIA allocation to msg.sender

- **Protocol:** Gaia DAO (DefiLlama `Reserve Currency`, track `stablecoins`, queue rank 1236, wave 25 agent 18)
- **Chain:** Avalanche C-Chain (chain id 43114), single chain, live
- **Pinned block:** `103929165` (timestamp 2026-12-23; state static since 2022–2024 activity)
- **Verdict:** **EXTRACTABLE — HIGH**
- **No EX number assigned** (parent assigns campaign EX IDs from EX-01)
- **PoC:** `research/campaigns/remaining-defi-categories/waves/wave_25/work/gaia-dao/fuzz/test/GaiaAudit.t.sol`
- **Evidence log:** `research/campaigns/remaining-defi-categories/waves/wave_25/work/gaia-dao/fuzz/gaia_test.log` (and `work/gaia-dao/evidence/forge_test.log`)

## Addresses (Avalanche, all verified unless noted)

| Role | Address | Code / evidence |
|---|---|---|
| **GaiaIDO presale (primary target)** | `0x86792a4e48C4234Ce9a9B79279fe3006c632FDE3` | Verified GaiaIDO solc 0.7.5, 7,306 B, runtime hash `0xaa3a35e0...`; `owner()=0x2b4f27ED0DDBfBd8aB7C30FDCdb9F7672330FcbF` MultiSigWallet; token `0x9f6a...`, USDC `0xA7D707...`, LP `0x6Ca7...`, treasury `0x15E5...`; `initialized=true`, `finalized=true`, `cancelled=false`; `salePrice=20000000`, `openPrice=40000000`, start `1641387600`, end `1641560400`; GAIA balance **19,346,942,625 raw** = 19.346942625 GAIA; `purchasedAmount(0xe25C0E141b98A5a449fbd70CFDA45F6088486C74)=1,000,000,000` (1 GAIA); 36 buyer entries/29 unique, only this one unclaimed; created by `0x033A...` block 9166779 tx `0xc973...` |
| GAIA token | `0x9f6aEDcA032b1092E08b848FC9D6F29139370837` | Verified OlympusERC20Token with custom tax, 10,464 B; name `GAIA DAO`, symbol `GAIA`, 9 dec, totalSupply `3003495000000000000000000000002864694155313`; `policy/vault` = EOA `0x033A...` / treasury `0x15E5...`; `taxProcessor=0xc436...`; `pairs(0)=JLP`; `devTax=190896080`; balance of token contract 954,480,403 raw |
| sGAIA (sOlympus) | `0x6F9f2B703c9f0B69c19e5762480086D3C7529769` | Verified sOlympus 5,998 B; `stakingContract=0x89884...`, `initializer=0`; totalSupply 8,649,070,878,717,245 raw; staking balance 8,648,199,464,347,743; circulating 871,414,369,502; index 1,729,814,175; manager `0x033A...` |
| Staking | `0x89884B045Ed93067b28C2554a9CB877a41a8fA73` | Verified OlympusStaking 7,201 B; OHM GAIA, sOHM sGAIA; manager `0x033A...`; distributor `0xe406...`; warmup `0x39BE...`; helper `0x65f7...`; warmupPeriod=0; epoch length 28800 number 114 endTime `1645419600` (2022), distribute `3495000000000000000000000000003333485180`; contractBalance `3495000000000000000000000000874747854682` raw GAIA; `rebase()` reverts via treasury |
| Treasury | `0x15E5A559e67Cb6CAB391821635B351D43E2371b2` | Verified OlympusTreasury 13,310 B; policy Safe `0xB514...` 3/5; totalReserves `3000000000000000000000000000002984953814039`; totalDebt=0; USDC.e balance **4,807,965 raw = 4.807965 USDC** (DefiLlama TVL 4.8067); reserveTokens USDC.e/WAVAX; liquidityToken JLP; reserveDepositor GaiaIDO; reserveManager `0x033A`; reserveSpender `0x5f540613...`; rewardManager Distributor; bootstrappingReservesAllowed=true |
| Warmup | `0x39BE1EfF759750FBEe1738C73184d2d700b9fDd5` | Unverified 506 B immutable; disassembly: `sOHM()=0x6f9f...`, `staking()=0x89884...`, `retrieve(address,uint256)` checks `CALLER == staking` then sGAIA.transfer; balance 0; created by `0x033A` block 9558701 |
| Distributor / StakingHelper / TaxProcessor / supply oracle / bond calculator | `0xe40698147B2a3b6a99a3123Cac955Fe47758Ed35`, `0x65f7ABcB743eD25951Ba43c19b235b7273f25d52`, `0xc4361b28bd18acd82d708b6b2840341d5728fe59`, `0x2b299552a26bd82f0564078b1594a7494bb38541`, `0xad56b36f43c0de88154d341c28f88872383c7ad5` | Verified Distributor/Helper; unverified TaxProcessor (2,846 B, decompiled), oracle (1,530 B), bond calculator (3,170 B); all policy/owner `0x033A`; all balances 0; created by `0x033A` blocks 9558705/9558709/9166760/9558714/9558768 |
| 10 Olympus bond depositories | `0xdc867d93...`, `0x21fed4be...`, `0x3730ac7a...`, `0xe6ea8e8b...`, `0x453b4358...`, `0x4a2d9efa...`, `0xbaad2690...`, `0x0d3b880f...`, `0x811a258f...`, `0x76ce8479...` | 19,564/12,226/11,085/19,833/12,078 B runtimes; policy `0x033A`; treasury `0x15E5`; OHM GAIA; principles JLP/USDC.e/WAVAX/WETH.e/wMEMO; all initialized except baad (initialized=false, initializeBondTerms onlyPolicy); GAIA balances only 21fed 2.197574129, 3730 0.067637877, e6ea 0.425526461, others 0; created by `0x033A` blocks 9558772-10630418 |
| JLP pair (market) | `0x6Ca7AAc252FeD4894132Ae6E6d96bFc739d9FC3a` | TraderJoe JoePair 8,945 B verified; token0 GAIA, token1 USDC.e; reserves **200,074,223,005 GAIA raw / 297,083,154 USDC.e raw** at pin; price 1 GAIA = 1.4848 USDC.e; created by `0x033A` via TraderJoe factory `0x9ad6c3...` tx `0x9f44...` |
| Governance controllers | MultiSigWallet `0x2b4f27ED0DDBfBd8aB7C30FDCdb9F7672330FcbF`; GnosisSafeProxy `0xB514876feBf1deB268668388337F6509E2e8E448` | Both 3/5 owners `[0x78a109df,0x61bB89f7,0x5f540613,0x9D170d7b,0x0900478c]`; multisig owner of GaiaIDO, holds 504.993139792 GAIA; Safe policy of Treasury, threshold 3, version 1.3.0, masterCopy `0xfb1bffc9...`, modules [] |

Deployer EOA `0x033A126042070Cf313a749Bd801e534920625393` (code 0, nonce 173) created all 21 core/aux contracts; full lineage with block/tx and runtime-hash clusters in `addresses/gaia-dao.json` / result `address_discovery.lineage`.

## Bug / root cause

`GaiaIDO.claim(address _recipient)` in the verified source (`work/gaia-dao/raw/gaia_ido.sol` lines ~723-729):

```solidity
function claim(address _recipient) public {
    require(finalized, "Sale is not finalized yet");
    require(purchasedAmount[_recipient] > 0, "Not purchased");
    uint256 purchased = purchasedAmount[_recipient];
    purchasedAmount[_recipient] = 0;
    IERC20(GAIA).safeTransfer(msg.sender, purchased);   // BUG: pays caller, not _recipient
}
```

The function checks and zeroes the entitlement of `_recipient` but sends the GAIA tokens to `msg.sender`. There is no requirement that `msg.sender == _recipient`, no signature/allowlist, and the sale is finalized. Any unprivileged EOA can call `claim(victim)` for any buyer with an unclaimed allocation and receive that buyer's GAIA.

On-chain at pinned block 103929165: `finalized=true`, `cancelled=false`; the 36-entry buyers array contains 29 unique addresses, total `purchasedAmount` outstanding = **1,000,000,000 raw = 1 GAIA**, solely `0xe25C0E141b98A5a449fbd70CFDA45F6088486C74`. GaiaIDO holds 19,346,942,625 raw GAIA, enough for the claim.

Secondary latent bug in the same contract: `withdraw()` requires `cancelled`, computes `(purchasedAmount[msg.sender]/1e9)*salePrice` and transfers USDC.e **without zeroing `purchasedAmount[msg.sender]`**, so it would be repeatable if the owner ever calls `cancel()` and the contract held USDC; currently `cancelled=false` and USDC balance=0, so not live.

Other audited paths did not yield unprivileged extraction: treasury reserveSpenders/managers/rewardManagers are owner/Safe/EOA roles; `excessReserves()` underflows so `manage`/`mintRewards`/`distributor.distribute`/`staking.rebase`/`stake` revert (DoS); bond depositories hold only 2.69 GAIA with a 1 GAIA minimum bond payout (`Bond too small` hashed check) and overpriced quotes (21fed needs ~5,470 USDC per 1 GAIA), so no bond drain; `taxProcessor.distributeBondProceeds` is public but pays fixed recipients only (attacker GAIA delta 0), `distributeTaxes` guarded to token/policy; `recoverLostToken(USDC)` on e6ea callable by anyone but GAIA and JLP are explicitly excluded and no other tokens are held; warmup retrieve guarded to staking; multisig `executeTransaction` reverts for non-owner; token autoSwap threshold 15 GAIA > contract balance 0.954 GAIA.

## Path (deployed code, Avalanche fork at block 103929165)

1. Attacker EOA calls `GaiaIDO.claim(0xe25C0E141b98A5a449fbd70CFDA45F6088486C74)`. `purchasedAmount[victim]=1e9 > 0`; `purchasedAmount[victim]` is set to 0; `GAIA.safeTransfer(msg.sender, 1e9)` sends 1 GAIA to attacker.
2. Attacker approves TraderJoe router `0x60aE616a2155Ee3d9A68541Ba4544862310933d4` and calls `swapExactTokensForTokensSupportingFeeOnTransferTokens(1e9, 0, [GAIA, USDC.e], attacker, deadline)`.
3. TraderJoe JLP pair reserves 200.074223005 GAIA / 297.083154 USDC.e yields **1,399,763 raw USDC.e = 1.399763 USDC** after the token's 5% sell tax and LP fee.
4. Victim receives 0 GAIA; victim's `purchasedAmount` is now 0.

## Before / after state (fork block 103929165)

| Item | Before | After |
|---|---:|---:|
| Victim `0xe25C...` `purchasedAmount` | `1,000,000,000` raw (1 GAIA) | `0` |
| Victim GAIA balance | `0` | `0` (+0 gain) |
| Attacker GAIA balance | `0` | `1,000,000,000` raw (+1 GAIA) |
| GaiaIDO GAIA balance | `19,346,942,625` raw | `18,346,942,625` raw (-1 GAIA) |
| Attacker USDC.e balance | `0` | `1,399,763` raw (+1.399763 USDC.e) |
| GaiaIDO `finalized` / `cancelled` | `true` / `false` | unchanged |
| Victim entitlement after | — | wiped, cannot claim |

Fuzz test `testFuzz_idoClaimFromTenCallers`: 1,000/1,000 runs with 10 unprivileged caller addresses each receive exactly 1e9 GAIA and set victim purchasedAmount to 0 on deployed code.

## Economics (pinned-block prices)

- **GAIA market value:** JLP reserves 200,074,223,005 raw GAIA / 297,083,154 raw USDC.e → 1 GAIA = 1.4848 USDC.e. Actual swap of 1 GAIA returns **1.399763 USDC** (5% GAIA sell tax + DEX fee/slippage included).
- **Cost:** only Avalanche gas. `eth_gasPrice=20,000,000,150 wei` (20 gwei); claim test gas 149,815 (`≈ 0.002996 AVAX ≈ $0.0175` at AVAX `$5.8361`); with approve+swap ~450k gas ≈ `0.009 AVAX ≈ $0.0525`.
- **Net:** **+$1.35** (1.399763 USDC proceeds − ~$0.05 gas) on zero starting capital; no flash loan, bridging or lockup. Gate: victim must still have unclaimed `purchasedAmount > 0`; currently true and attacker is first mover. Remaining 18.35 GAIA in GaiaIDO is not claimable by unprivileged callers (`purchasedAmount` for all addresses other than victim = 0; owner-only `withdrawRemainingGAIA()`).
- **Latent `withdraw()`:** if owner cancels (onlyOwner) and USDC were present, `withdraw()` can be called repeatedly because `purchasedAmount` is not zeroed; currently not live (`cancelled=false`, USDC balance=0).

## Why this is unprivileged

`claim(address _recipient)` is `public`, has no `onlyOwner`/role/signature, only checks `finalized` and `purchasedAmount[_recipient] > 0`, and transfers to `msg.sender`. The attacker needs only an EOA and tiny Avalanche gas. No governance, issuer, oracle, or private key is required. The bug is a beneficiary-binding failure in the exit/claim path (universal U-04/U-03, STB-10 residual-value class).

## PoC / reproduction

```bash
cd research/campaigns/remaining-defi-categories/waves/wave_25/work/gaia-dao/fuzz
AVAX_RPC=https://avalanche-c-chain-rpc.publicnode.com forge test --match-path test/GaiaAudit.t.sol -vv
```

Tests (all PASS at fork block 103929165):
- `test_ido_claim_steals_victim_allocation` — attacker GAIA +1,000,000,000; victim +0; purchasedAmount 0.
- `test_ido_claim_and_swap_to_usdc_profit` — 1 GAIA swapped via TraderJoe supporting-fee router -> 1,399,763 raw USDC.e.
- `testFuzz_idoClaimFromTenCallers(uint8)` — 1,000 runs, all 10 caller addresses get 1 GAIA.
- `test_bond_eth_deposit_drains_cheap_gaia` — expected revert `Bond too small` (e6ea cheap quote blocked by minimum payout > 0.425 GAIA balance).
- `test_taxproc_distributeBondProceeds_public_and_flow` — attacker delta 0, fixed recipient receives.
- `test_warmup_retrieve_only_staking` — non-staking caller revert.

## Risks / limitations

- **Small absolute value:** only 1 GAIA (1.399763 USDC) is claimable by this bug; remaining 18.35 GAIA in GaiaIDO requires owner `withdrawRemainingGAIA()`. JLP USDC reserve is 297.08, so max swap value is bounded. Still net positive after gas (~$1.35) with zero capital lock.
- **First-mover/victim race:** if victim 0xe25C claims first, `purchasedAmount` becomes 0 and path closes; current state at block 103929165 is unclaimed.
- **Governance roles:** owner is MultiSigWallet 0x2b4f (3/5 same owners as Safe 0xB514); owner can `withdrawRemainingGAIA`, `updateCoreAddresses`, `cancel` etc, but does not need to act for this path. Token/staking/taxProcessor policy is EOA `0x033A...`; all privileged paths excluded.
- **No readable chain blocker:** Avalanche publicnode archive/state verified; full discovery and 24-contract lineage in `addresses/gaia-dao.json`.

## Fix direction

Use the intended `_recipient` as transfer destination: `IERC20(GAIA).safeTransfer(_recipient, purchased)`, or require `msg.sender == _recipient`; zero `purchasedAmount[msg.sender]` in `withdraw()` after paying and track cancelled-refund state; add reentrancy guard (already has one on claim/withdraw) and verify token balance deltas.
