# RobinFun — RobinToken V1/V1b/V2 mint-from-nothing reentrancy (fee-recipient callback) drains graduated LP

- Campaign target: `robinfun` (wave 18, agent 12, queue rank 873, audit rank 873)
- Track/category: `prediction-launchpad` / `Launchpad`
- Chain: Robinhood Chain (chainId 4663), pinned block **144,800,000**
- Verdict: **EXTRACTABLE** (confidence **HIGH**)
- Dossier path: `extractables/robinfun-mint-from-nothing-reentrancy.md`
- PoC: `research/campaigns/remaining-defi-categories/waves/wave_18/work/robinfun/fuzz/test/ReentrancyPoC.t.sol`
- Work/evidence: `research/campaigns/remaining-defi-categories/waves/wave_18/work/robinfun/` (`poc_output.txt`, harness, `rf_*.json` state/code evidence); full lineage in `research/campaigns/remaining-defi-categories/addresses/robinfun.json`

## 1. Protocol, addresses and full lineage (why the DefiLlama set was incomplete)

RobinFun is a four.meme/pump-style bonding-curve launchpad on Robinhood Chain (chainId 4663).
The DefiLlama adapter `registries/sumTokens.js` (`'robin-fun'`, `robinhood`, native ETH, owner
`0x653a69C1Fc844bf6596A322a05E07151E36F46f4`) only accounts the first factory **0x653a…**
(`RobinFunFactory`, verified, 23 tokens, 0.747574955454258511 ETH live ~ $1,138). A mandatory
deployer/lineage sweep of deployer EOA `0xf94a68B1d082B786F85e65466e9b9Ffd5fc58821` found
**9 factory versions** created by that EOA, 1,207 total contract creations:

| Version | Factory | Verified source | Tokens | Live ETH at pin 144,800,000 | Token template |
|---|---|---|---:|---:|---|
| V1 | `0x653a69C1Fc844bf6596A322a05E07151E36F46f4` | yes `RobinFunFactory` | 23 | 0.747574955454258511 | `RobinToken` 4634 B (verified, old ordering) |
| V1b | `0xD952A74C85a2221a7DaB185c62cfD7EBa8C94AFC` | no | 31 | 0.111104755998472172 | 4634 B family |
| V2 | `0xD69A9fDee44a42c8E614128FEda486128cB27222` | yes `RobinFunFactoryV2` | 7 | 0.042229207997079338 | `RobinTokenV2` 4743 B (verified, old ordering) |
| V3 | `0x9A4a94Bd3aF6acF5567A3B22f264E08B0962B8c8` | no | 2 | 0.000990000000000000 | 4743 B family |
| V4 | `0x42B1f2Fb09502b66Ae21769b3384a7788d020d73` | no | 2 | 0.000990000000000000 | 4743 B family |
| V5 | `0x1bf83b71aAA0D8Bc05884C8494E86A3e1F9f0C28` | no | 3 | 0 | 4743 B family |
| V6 | `0x5383a6f2BF7c516A143AA501dd0dEE63262E9B3F` | no | 2 | 0 | 4743 B family |
| V6b | `0xd861cb5DC71A0171E8F0f6586cADB069f3A35E4d` | no | 675 | 3.986818754968358363 | 4743 B family |
| V7 | `0x4f85392EeFCC26775dA9D9bEc36f07d1B26E434B` | yes `RobinFunFactoryV7` | 60 | 0.477839235176240115 | `RobinTokenV4` 8000 B (fixed CEI + dividend engine) |

Total live real ETH across all 9 factories = **5.367546909594408499 ETH** at pin; 805 tokens total
(`allTokens()`), 129 staking pools (all `periodFinish` past at pin; staking closed), 14 stock
dividend distributors (V7; stock tokens GME/NVDA/TSLA: `0x1b0e319c…`, `0xd0601ce1…`,
`0x322f0929…`), 5 graduated Uniswap V2 pairs, `RobinV7Deployer`
`0x29fbd7117b87bd69b7e8dbd001cb0693c2b9d8fe`, `RobinStakingETH`
`0x2ce2b3b7bc9a0093681fc280b1bf77c30db3f1a3`, and 1,191 deployer-created MEV-bot contracts
(`attack/sweep/setToken`, owner = deployer, 0 ETH; not protocol custody) plus 3 no-code creation
rows. All factories owner/treasury = `0xf94a68…`; V2+ keeper = `0x417dd1daba4c041f736faf0abf8881c35a4fb23e`
(EOA, price-band only). V7 admin/stock paths are privileged (owner/keeper).

The V1 factory's verified source and the V2 factory's verified `AdditionalSources`
`src/RobinTokenV2.sol` both contain the **pre-V3** ordering:
`_transfer()` computes `bal = balanceOf[from]`, calls `_maybeSwapBack()` (external router swap and
ETH payout to `feeRecipient`) and **only afterwards** writes `balanceOf[from] = bal - value`.
The verified V4 source states the fix explicitly: *"CEI: debit the sender BEFORE any external
call (the mint-from-nothing reentrancy fix)"* and its title says *"RobinTokenV3 (fee-on-transfer
+ the mint-from-nothing reentrancy fix)"*. V1/V1b tokens (4634 B) and V2 tokens (4743 B,
verified old ordering) are the vulnerable pre-V3 templates; V3+ token templates are fixed.

## 2. Bug

In a graduated token (`dexLive == true`), a sell from a non-pair address to the pair calls
`_maybeSwapBack()` before debiting the seller. `_maybeSwapBack()` executes the router swap of
accumulated 1%-fee tokens and then sends half of the resulting ETH to the creator `feeRecipient`
via a raw call. If `feeRecipient` (and typically `creator`) is a contract, its `receive()` can
reenter `token.transfer(receiver, token.balanceOf(this))` while the outer `_transfer()` still holds
the pre-debit `bal`. The nested transfer zeroes the sender and credits the receiver; then the outer
transfer resumes and sets `balanceOf[from] = bal - value`, **resurrecting the sender's balance**.
The attacker now holds the original balance in the receiver **and** the (nearly) full balance in the
sender contract — tokens created from nothing — and can sell the duplicate tokens into the
canonical WETH pair, draining the graduation/LP WETH.

The bug is reachable by any unprivileged actor:
1. Deploy an attacker contract (e.g. `Exploiter`) that will be both `creator` and `feeRecipient`.
2. Call the permissionless V1 factory `createToken(name, symbol, initialBuyEth, feeRecipient)` —
   V1 source: `msg.sender` becomes curve creator and `feeRecipient` is caller-chosen.
3. Attract/allow a buyer to push the curve to `raiseTarget` (or buy the remainder to graduate), then
   anyone calls `graduate(token)` (permissionless) so the pair is created and `dexLive` is wired.
4. Generate ≥ $5 of fee tokens in the token contract via ordinary DEX sells (1% tax per trade; one
   ~20M-token sell produced 357,872.235… fee tokens worth > $5 in the PoC).
5. Sell a tiny amount from the attacker contract to the pair: `_maybeSwapBack()` pays fee ETH to
   `feeRecipient` = attacker contract; `receive()` reenters `token.transfer(receiver, balance)`.
6. Sell the duplicated tokens (receiver + sender contract) into the WETH pair.

## 3. PoC path and before/after state (deployed V1 factory, pin 144,800,000)

Exact test output from `ReentrancyPoC.t.sol` (`poc_output.txt`):

- V1 factory `0x653a…`, `ethUsdPrice = 161,956,000,000` ($1,619.56/ETH), `raiseTarget`
  `5,742,300,377,880,411,963` wei for a new token.
- `Exploiter` contract `ex` (creator/feeRecipient) calls `createToken{value:0.3 ether}("ReentTest",
  "REENT", 0.3 ether, address(ex))`; token created at `0x7aECBbfB870D644B4720491B8295dFD5B2f00221`.
  - After create: exploiter token balance **107,361,670,728,443,383,316,788,586** wei;
    curve `realEth = 297,000,000,000,000,000` wei (0.3 ETH less 1% trade fee).
- Victim buys with `15 ETH`: factory caps effective gross, refunds excess; curve `realEth` reaches
  `5,742,300,377,880,411,963`; `ready = true`; victim receives
  **592,638,329,271,556,616,683,211,414** wei tokens.
- `graduate(token)` (V1 path, pair was virgin): pair
  `0x19A15A5c554f4C434b9Ec363CD52518b2E0e7637` holds
  **5,557,064,881,819,753,513 wei WETH** (5.5570648818 ETH) + `300,000,000e18` tokens.
- Exploiter sells 1/3 of its balance directly to the pair → token contract accrues
  `357,872,235,761,477,944,389,295` wei fee tokens (> $5 threshold).
- Exploiter arms `receive()` and calls `sellDirect(pair, 1e12)` (1e12 wei token). `_maybeSwapBack()`
  pays creator ETH to `ex`; `receive()` reenters:
  - `RECEIVER` token balance after trigger: **71,574,447,152,295,588,877,859,058** wei
  - Exploiter contract token balance after trigger: **71,574,447,152,294,588,877,859,058** wei
  - Before trigger exploiter contract held only **107,361,670,728,443,383,316,788,586** it had already
    sold 35.787B, leaving **71,574,447,152,295,588,877,859,058**; after trigger, the pair also got
    the 1e12 outer transfer while both parties hold the duplicated ~71.57M tokens. Total attacker
    token holdings after trigger ≈ **143.149M tokens** vs ~71.574M before trigger (net minted
    ~71.574M tokens).
- Selling duplicated tokens (`RECEIVER` and EOA) via the canonical router:
  - Pair WETH reserve final: **3,490,599,314,492,175,493 wei** (3.490599 ETH), down from
    **5.5570648818 ETH** → **2.0664655673 ETH drained from the pair**.
  - Attacker-side initial ETH (20 ETH EOA + 1 ETH Exploiter): **21,000,521,579,347,623,474 wei**.
  - Attacker-side final ETH (EOA 20,605,352,291,847,514,712 + Exploiter 1,327,929,313,214,741,575 +
    RECEIVER 863,779,262,518,207,791): **22,797,060,867,580,464,078 wei**.
  - **Attacker net ETH delta: +1,796,539,288,232,840,604 wei = +1.796539288 ETH**.
  - Victim final ETH: 14,499,696,587,999,583,876 wei (started 20 ETH; spent/lost ~5.5 ETH) and
    still holds 592.638M tokens now heavily diluted by duplicated attacker tokens (victim value
    destroyed).

## 4. Economics

- PoC attacker-side profit = **+1.796539288 ETH** on a victim-funded raise (~5.5 ETH); at the
  factory's ethUsdPrice $1,619.56, that is **≈ $2,910**. Attacker capital at risk is tiny
  (0.3 ETH initial buy; the 1.5 ETH/1 ETH test funding is only for gas/initial buy), no flash loan
  required. Scale: for a pair with WETH reserve `R` and attacker acquiring token balance `X` and
  duplicating it, the realized extraction is positive whenever third-party buyers contribute to the
  curve/LP; attacker can repeat multiplication with additional fee accrual/triggers.
- Victim loss: victim paid the curve `5,742,300,377,880,411,963` gross-equivalent ETH less refund
  (net spend ≈ 5.5 ETH) and receives a diluted token position; the pair lost ~2.066 ETH to the
  attacker's duplicated-token sales, and the attacker net kept ~1.797 ETH.
- Fee mechanics: 1% DEX tax (`FEE_BPS=100`) accumulates in the token contract; `SWAP_THRESHOLD_USD
  = $5` (`5e8` 8-dec) gates the auto-swap. Selling ~$500-equivalent of tokens (our 1/3 sale) is
  enough to arm the trigger. Gas on Robinhood Chain is negligible relative to ETH profit.

## 5. Gate / realizability (stated exactly)

- **Gate**: attacker must create a new token through a pre-V3 factory (V1/V1b/V2) with
  `feeRecipient = attacker contract`, have at least one third-party buyer purchase enough curve
  tokens to reach/graduate the raise (or attract enough trading volume to graduate), and have
  accumulated fee tokens worth ≥ $5 for the auto-swap payout to call the attacker contract.
- **Reachability**: V1 `createToken` is permissionless and takes caller-chosen `feeRecipient` (no
  role/whitelist); `buy` and `graduate` are permissionless. Any unprivileged actor can deploy the
  `Exploiter` contract and launch a token; buyers on a live launchpad are the victim class. The
  token template is the live verified V1 RobinToken (`0x653a…` factory), not a model or fork.
- **What the gate is not**: it is not a privileged/admin path. The existing graduated V1/V1b token
  (`ROBINFUN` `0x56a98d…`) has an EOA feeRecipient (`0xf94a…`), and existing graduated V2/V6b
  tokens (`SHERWOOD`, `PUD`, `BIRD`) have feeRecipients that are deployer-owned MEV bot contracts
  (`0x7a86…`, `0xfe0a…`, `0x0fac…`; `attack/sweep/setToken` owner-only, owner `0xf94a…`), so those
  specific historical LPs cannot be re-entered by a third party without a new victim token. The
  vulnerability is nevertheless live in the deployed factories and token template: any new launch
  via V1/V1b/V2 is exploitable against its buyers, and the exploit is a direct drain of the
  graduated WETH pair.
- **V7/V6b graduation pre-seed check**: separate tests (`PreSeed.t.sol`, `PreSeedV6b.t.sol`) on
  deployed V7 token `0x75433a…` and V6b token `0xabb96a…` at pin 144,800,000 showed pre-seeding the
  Uniswap pair before `graduate()` does **not** profit (attacker net −1.5407 ETH / −1.5138 ETH in
  baseline/no-seed and seeded scenarios), consistent with V7 `_provideLiquidity`/rebalancing; no
  finding there.

## 6. Secondary observation (not promoted; privileged trigger)

`RobinStakingETH` `0x2ce2b3b7bc9a0093681fc280b1bf77c30db3f1a3` (verified source) is
**insolvent in ETH rewards** at pin: `totalEthOwed() = 1,120,449,571,596,060,720` wei
(1.1204495716 ETH), while the contract balance is `20,242,336,236,645` wei (0.0000202423 ETH) and
`rewardPool() = 0`. Root cause is in `notifyRewardAmount`: `rewardsDistribution` (the team EOA
`0xf94a68…`) can re-arm the reward stream using ETH already owed/accrued to earlier positions
(`rewardPool()` subtracts only `totalEthOwed`, not ordinary accrued-unclaimed rewards), so repeated
re-arm without new funding creates unfunded reward promises; later stakers' ETH payouts fail and
are credited to `ethOwed`. This requires the privileged `rewardsDistribution` EOA; staking is
closed (`periodFinish=1789994889 < current`), and no unprivileged actor can trigger or extract
this. Recorded for completeness; not the basis of the EXTRACTABLE verdict.

## 7. Fix / mitigation

- Follow the V4/RobinTokenV3 fix: debit `balanceOf[from]` before `_maybeSwapBack()` (and before any
  external call) in `_transfer`; keep `_swapping` only for nested auto-swap logic, not as a
  substitute for CEI.
- Reject/deploy only V3+ token templates from all factories (upgrade/disable V1/V1b/V2 factories
  and redeploy migration for their live curves); add `nonReentrant` to token transfers or guard
  `feeRecipient` callbacks. Do not allow a creator-controlled `feeRecipient` to be a contract with
  arbitrary `receive()` while pre-debit state is observed.

## 8. Reproduction

```bash
cd research/campaigns/remaining-defi-categories/waves/wave_18/work/robinfun/fuzz
forge test --match-contract ReentrancyPoC -vv
# output saved in ../poc_output.txt; key lines:
#   WETH reserve post grad: 5557064881819753513
#   receiver token bal after trigger: 71574447152295588877859058
#   exploiter token bal after trigger: 71574447152294588877859058
#   WETH reserve final: 3490599314492175493
#   attacker-side net ETH delta: 1796539288232840604
```

Pinned block 144,800,000 via `https://robinhood.drpc.org`, `solc 0.8.26`, `via_ir=true`,
`evm_version=cancun`; no broadcasts/private keys. Supplemental fuzz:
`forge test --match-contract RoundTripFuzz --fuzz-runs 1000 -vv` (1,000 runs, V1 buy/sell
round-trip never creates ETH; factory solvency `balance >= totalLiveRealEth + treasuryEscrow`).
