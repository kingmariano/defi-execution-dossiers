# Crack & Stack — allowlisted player can forge arbitrary `RewardsCrackAndStack` payload and drain 10 TAIKO + ETH

- **Protocol:** Crack And Stack (DefiLlama `Gaming`; track `nft-gaming`; queue rank 1311; wave 27 agent 6)
- **Chain:** Taiko mainnet (chainId 167000)
- **Pinned block (exploit / PoC):** **15,716,474** (latest 15,717,382; gasPrice 10,000,000 wei = 0.01 gwei)
- **Prices at pin:** TAIKO ≈ $0.0449769; ETH ≈ $1,532.18
- **Verdict:** **EXTRACTABLE — MEDIUM** (confirmed exploit on deployed code; gate = must be one of 20,230 allowlisted player EOAs)
- **No EX number assigned** (parent assigns campaign EX IDs from EX-01)
- **PoC:** `research/campaigns/remaining-defi-categories/waves/wave_27/work/crack-and-stack/fuzz/test/CrackAndStackExploit.t.sol`
- **Log:** `work/crack-and-stack/evidence/forge_test_1000.log` (4/4 PASS, 1,000 fuzz runs)
- **Address set:** `addresses/crack-and-stack.json`

## Addresses / value

Taiko-only protocol. DefiLlama's `sumTokens` owner list is exactly 3 protocol contracts
(`0x2c301eBf…`, `0xD8F7cd7d…`, `0x12689b6d…`), all deployed directly by the sole deployer EOA
`0x199354726C0B781FF04AB8f0Bc9E3632794F1999` (nonce 887; 1,034 txs; **18 direct CREATE
contracts, 18 unique runtime codehashes; no factory/CREATE2 lineage**).

| Contract | Verified name | ETH (wei) | TAIKO | Role |
|---|---:|---:|---:|---|
| `0x12689b6ddE632E69fBAA70d066f86aC9fDd33dd1` | `CrackAndStackRewards` | **650,157,696,790** | **10,000,000,000,000,000,000 (10 TAIKO)** | Primary TVL holder + vulnerable reward sender |
| `0x2c301eBfB0bb42Af519377578099b63E921515B7` | `CrackAndStackBountySender` | 0 | 0 | legacy bounty sender |
| `0xD8F7cd7d919c5266777FB83542F956dD30E80187` | `CrackAndStackBountySenderV3` | 0 | 0 | received 10 TAIKO at block 282,379 then forwarded all 10 TAIKO to Rewards at block 337,951 |
| 13 other contracts (`BountySenderV2`, `Items`, `ItemsShop(V2)`, `Airdrop(V2)`, `Friends`, `ReferralSenderV1`, `FreeGamesRequester`, `SuperFreeGameRequester`, `ExtraFreeGamesRequester`, 3 `Disperser`s) | verified | 0 (except FreeGamesRequester 3,629,322,424,015 only owner-withdraw) | 0 | no value |

- `CrackAndStackItems` ERC-1155 balances held by all 17 protocol contracts are **0 for all ids 1..15**
  (and no NFT transfers found); the only TVL value is the **10 TAIKO + 650,157,696,790 wei ETH in
  `CrackAndStackRewards`** (10 TAIKO × $0.0449769 = **$0.44977**; ETH dust ≈ **$0.000996**; total
  gross ≈ **$0.4508**; matches DefiLlama ≈ $0.4526).
- Unverified deployer creation `0x068cc79a…` (1,429 B) is a stale TAIKO allowance-pull helper:
  selector `0x1ae4818f(address,uint256)` called twice by deployer with holder `0xbc7121…`;
  transfer logs show TAIKO moved from holder to deployer; current `allowance(0xbc7121…, helper)=0`
  and holder TAIKO balance = 34 wei; no live value.

## Bug

`CrackAndStackRewards.RewardsCrackAndStack(Job[] calldata _jobs)` is `external payable onlyAllowed
nonReentrant`. It trusts **every field** of caller-supplied `Job`/`Reward` structs and only checks
that `(job.topic, job.id)` has not been used:

```solidity
function RewardsCrackAndStack(Job[] calldata _jobs) external payable onlyAllowed nonReentrant {
    for (...) {
        Job calldata job = _jobs[i];
        if (!completedJobs[job.topic].get(job.id)) {
            for (...) {
                Reward calldata reward = job.rewards[j];
                if (reward.rewardType == RewardType.ETHER) {
                    Address.sendValue(payable(reward.receiver), reward.amount);
                } else if (reward.rewardType == RewardType.ERC20) {
                    IERC20(reward.tokenAddress).safeTransfer(reward.receiver, reward.amount);
                } ...
            }
            completedJobs[job.topic].set(job.id);   // arbitrary caller-chosen topic/id
            emit JobCompleted(job.topic, job.id);
        }
    }
}
```

There is **no server signature, merkle proof, reward entitlement ledger, recipient binding, token
allowlist, amount cap, or job-owner check**. `onlyAllowed` is the only barrier, and the owner
bulk-added **20,230 EOAs** to `allowedAccounts` (15 `bulkAllowAndDisallowAccount(address[],bool)`
transactions; all 20,230 addresses have `eth_getCode = 0x`, i.e. ordinary player EOAs; e.g.
`allowedAccounts(0xe8173A65EA3e407dac743424016bEdc2CD6cA722)=true`).

Thus **any allowlisted player EOA** can submit a crafted job that sends the contract's entire
ERC-20 TAIKO balance and ETH balance to themselves; the topic/id only need to be unused.
Non-allowlisted callers revert `"Not authorized to call this function."`.

## Exploit path (Taiko fork at block 15,716,474)

1. Use an allowlisted EOA (PoC uses `vm.prank(0xe8173A65EA3e407dac743424016bEdc2CD6cA722)`;
   verified on-chain `allowedAccounts(...) == true` at pin).
2. Call `RewardsCrackAndStack` with one job (topic `777001`, id `777002`) and two rewards:
   - `Reward{rewardType=2 (ERC20), receiver=attacker, amount=10e18, tokenId=0, tokenAddress=TAIKO}`
   - `Reward{rewardType=0 (ETHER), receiver=attacker, amount=650157696790, tokenId=0, tokenAddress=0}`
3. Contract transfers 10 TAIKO + 650,157,696,790 wei ETH to attacker and marks the arbitrary
   topic/id complete. No further entitlement exists; leaving attacker with all contract value.

## Before / after state

| State | Before | After |
|---|---:|---:|
| Rewards TAIKO | 10,000,000,000,000,000,000 | **0** |
| Rewards ETH | 650,157,696,790 wei | **0** |
| Attacker TAIKO | 0 | **10,000,000,000,000,000,000** |
| Attacker ETH | 0 (in test) | **650,157,696,790 wei** |
| `hasSentReward(777001,777002)` | false | **true** |

## Economics (net positive after gas)

- Gross: **10 TAIKO = $0.44977** + 650,157,696,790 wei ETH = **$0.000996** → **$0.45077**.
- Gas: 189,318 gas measured for exploit call; Taiko gasPrice 10,000,000 wei (0.01 gwei) →
  189,318 × 1e7 = 1.89318e12 wei = **0.000001893 ETH ≈ $0.00290**.
- **Net ≈ $0.4479** with zero capital (only gas). No locked capital, no flash loan, no oracle.
- Gate: attacker must control **one of 20,230 allowlisted EOAs** (owner-granted player list; all
  code=0 EOAs; not addable permissionlessly at pin). If a malicious/lost-key player acts, this is
  a single-transaction theft; broadcaster can be any allowlisted key.

## Supporting / secondary observations

- `test_control_unallowed_reverts`: non-allowlisted `0x…BEEF` call reverts with
  `Not authorized to call this function.` and leaves Rewards 10 TAIKO intact.
- `test_pinned_state` asserts allowlist and exact balances. `testFuzz_amount_up_to_balance`: 1,000
  runs for amount 1..10e18 all transfer exactly `amt` TAIKO to attacker (1000/1000 PASS).
- Other contracts audited and found non-extractable unprivileged: `ItemsShop.purchaseAndMint`
  / `ItemsShopV2.CrackAndStackPurchase/Gift` require price payment and send proceeds to recipient
  (owner/Rewards), no pool custody; `Friends.signup()` is public payable with 1 ETH signup fee,
  onlyOwner withdraw; `ExtraFreeGamesRequester.RequestExtraFreeGames(referrer)` is payable and
  forwards only `msg.value` to referrer; `CrackAndStackFreeGamesRequester.CrackAndStackFreeGames()`
  is permissionless at `requestPrice=0` and emits `FreeGameRequested(msg.sender,block.timestamp)`
  with no cooldown/rate-limit — **off-chain game-server trust boundary** (backend may grant free
  games from event spam); no on-chain value transfer from that event; `BountySender*` and
  `Airdrop*` use the same `onlyAllowed` arbitrary-call model but currently hold 0 ETH/TAIKO/items.
- `CrackAndStackBountySenderV3` allowlist/claim flows can mint arbitrary ERC-1155 items via
  `items.mint` if allowlisted; items currently have zero value and zero holdings in protocol.

## Risks / gates

- **Role gate:** exploiting requires an allowlisted player address. All 20,230 bulk entries are
  code=0 EOAs (no public contract proxy); allowlist membership is owner-only and not
  permissionlessly obtainable at pin. If campaign treats any allowlist as privileged-insider-only,
  verdict downgrades to unresolved/non-extractable waiver; but these are external player
  accounts (not admin/governance/insider), so recorded EXTRACTABLE with **MEDIUM** confidence and
  explicit role gate.
- **Pre-existing state:** requires Rewards TAIKO balance ≥ 10e18 at pin (confirmed); if owner/LPs
  drain first, amount reduces. No proxy/upgrade.
- **Dead frontend:** crackandstack.com is NXDOMAIN/Cloudflare 1016, Wayback only 308; no
  frontend/API contract substitution finding; `FreeGamesRequester` off-chain event path remains
  trust-only and not claimed as on-chain EX.

## Falsifier

At Taiko block ≥ 15,716,474, any one overturns this verdict:
1. `allowedAccounts(0xe8173A65EA3e407dac743424016bEdc2CD6cA722)=false` and no allowlisted EOA can
   call `RewardsCrackAndStack` (or only owner/backend signer is allowlisted and no external user
   key can be allowlisted — insider-only);
2. `RewardsCrackAndStack` reverts for a manually supplied `Reward[]` (requires server signature,
   binds receiver/amount/token/topic/id to caller, or enforces a cap);
3. Rewards TAIKO balance < 10e18 or ETH balance < 650,157,696,790 wei;
4. Net gain after gas ≤ 0 (at pin, gas ≈ $0.0029 << $0.4508 gross).

## Files

- `research/campaigns/remaining-defi-categories/waves/wave_27/work/crack-and-stack/fuzz/test/CrackAndStackExploit.t.sol`
- `research/campaigns/remaining-defi-categories/waves/wave_27/work/crack-and-stack/evidence/forge_test_1000.log`
- `research/campaigns/remaining-defi-categories/waves/wave_27/work/crack-and-stack/evidence/state_snapshot.json`
- `research/campaigns/remaining-defi-categories/addresses/crack-and-stack.json`
- `research/campaigns/remaining-defi-categories/waves/wave_27/results/crack-and-stack.json`
