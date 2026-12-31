# fan.fun — duplicate subscriber entries in `claim()` steal subscriber decay fees (EXTRACTABLE)

## Protocol / chain / addresses
- **Protocol:** fan.fun (`fan.fun`, SoFi / SocialFi creator-key subscriptions), DefiLlama slug `fan.fun`
- **Chain:** HyperEVM / Hyperliquid L1, chain ID 999
- **Core contract:** `0x1Ce2521E11D1FF489BE872a4091fE423F4E4eA44` (verified `Keys`, Solidity 0.8.28, optimizer off, cancun; runtime 22,858 bytes)
- **Deployer/owner/fee destination:** `0x25b652a90eE7DB85a021b25Cb4F663D7bC1Cdd0e` (EOA, nonce 1, only creation tx is Keys)
- **Relevant functions:** `buyKeys(address,uint256)`, `sellKeys(address,uint256)`, `claim(address,address[])`, `claim(address[],address[][])`, `subscriberInfo`, `totalSupplies`, `getValidBalance`
- **Fee params:** `protocolFeePercent = 200` (2%), `decayProtocolFeePercent = 1000` (10%), `decaySubscriberFeePercent = 1000` (10%); `PERIOD_DURATION = 1 days`

## Bug
`claim(creator, subscribers[])` accepts a caller-supplied `subscribers` array and never checks uniqueness or completeness. Its first loop decays each listed subscriber (one key per elapsed day) and records `subscriberRemainingKeys[i]`. Its second loop sets:

```
totalRemainingKeys += subscriber.balance       // per array entry, duplicates counted repeatedly
subscriberFee = (subscriberFeeAmount * subscriberRemainingKeys[i]) / totalRemainingKeys
(call) subscribers[i].call{value: subscriberFee}
```

Two coupled errors:
1. **Duplicate entries** of the caller's own address each get a full `remaining/totalRemainingKeys` share, while `totalRemainingKeys` counts those duplicates too; this inflates the attacker's share from `1 / sum(unique remaining keys)` to `N*copies / (N*copies + others)`. The first loop is idempotent for duplicates after the first occurrence (balance becomes 0 for subsequent zero-balance entries), but the fee-distribution loop pays **every duplicate entry** its `subscriberRemainingKeys[i]` share, so the attacker is paid `copies` times for the same 1 remaining key.
2. **Omitted remaining holders** are not counted in `totalRemainingKeys`, so an attacker can also exclude honest remaining keyholders to take 100% of the subscriber fee. Duplicates are the live-exploit form because they can be combined with the decayed subscribers that must be included to produce `totalDecayedKeys`.

Any external actor can call `claim` with an arbitrary list. No owner/role/whitelist is required.

## Attack path (live exploit pattern)
1. Attacker first acquires **1 key** of a creator with `unlockedBuys[creator] == true` via `buyKeys(creator, 1)` paying `getBuyPriceAfterFee(creator,1)`. In the live bot pattern the attacker already held 1 valid key at pinned block 5,450,487 (separate prior buy); our fresh-attacker PoC calls `buyKeys` in the test before `claim`.
2. Attacker calls `claim(creator, subscribers[])` (or the batch wrapper `claim(address[],address[][])`, selector `0x4bd6d0ac`, which loops into the same function) where `subscribers` contains:
   - the creator address and other subscribers with decayed balances (needed to generate `totalDecayedKeys`),
   - the attacker's own address **repeated N times** (N = 1,695 in the live bot transaction).
3. First loop decays the old subscribers: live tx block 5,450,488 decays 140 keys (`totalSupplies` 165 → 25): creator 33 balance → 21 decayed, 12 remaining; `0xfb3001...` 110 → 98 decayed, 12 remaining; `0xae7e30...` 10, `0xdc6b53...` 10, `0xfd113e...` 1 all decay to 0 (21 more decayed).
4. `totalDecayedValue = getSellPrice(creator, 140)` at pre-decrement supply 165 = `228,666,666,666,666,664` wei; `protocolFeeAmount = 22,866,666,666,666,666` wei (10%, sent as `protocolFeeAmount - 1` = `22,866,666,666,666,665` wei); `subscriberFeeAmount = 22,866,666,666,666,666` wei (10%); `creatorAmount = 182,933,333,333,333,332` wei.
5. Remaining keys are creator 12 + `0xfb3001...` 12 + attacker 1. Because the attacker's address is listed 1,695 times, `totalRemainingKeys = 12 + 12 + 1695 = 1719`. Each attacker array entry receives `floor(22,866,666,666,666,666 * 1 / 1719) = 13,302,307,543,145` wei, so 1,695 copies receive `22,547,411,285,630,775` wei = **98.6%** of `subscriberFeeAmount`, while the attacker holds only 1 of 25 remaining valid keys (fair share 1/25 = 4% = ~`914,666,666,666,666.64` wei). The remaining subscribers/creator share the rest.
6. Live tx evidence (HyperEVM block 5,450,488; tx `0xa8b6f478acf4a9f1f45c694aacde8b6270a0c493a209b29d49828da7a88849e7` from `0xc0D155B7b967D7EBF8F2A64efab3386367892E37` to `Keys`): calldata selector `0x4bd6d0ac` (`claim(address[],address[][])`) decodes to creator array `[0x6159fbe050ca486bb0b09406240b13b73e9a4b1e]` and one subscriber list of length **1,700** containing exactly 6 unique addresses: `0xc0D155...` **1,695 times**, creator `0x6159fbe0...` once, and four other holders (`0xfb3001...`, `0xae7e30...`, `0xdc6b53...`, `0xfd113e...`) once each. Receipt: `gasUsed 27,490,814`, `effectiveGasPrice 100,000,000` wei (0.1 gwei), 1,701 logs.
   - Same caller repeats this pattern across creators: block 5,450,258 tx `0x662872220cfcb85e0c2ec52ab4d21bd1989ef7e1b111f3c30cf23cd45068081d` creator `0x11a677640329663de3d770703c9b9a515995f5b6` with 1,698 attacker copies (1700 entries, 3 unique); block 5,450,290 tx `0x0f7013cfa2e323a3e15e3fe4f0dee2f38cda1c6cfd99885849214a8f4f160919` creator `0xae7e30f77799c65541814ba8af68bc1b605a6962` with 1,695 attacker copies; block 5,450,339 tx `0x8869bee743723c1499c81f6d71c11ec15986ce925d18fc394efcf593dbf8837e` creator `0xa748e1bcbb1e48038acda54fd81e4f8d6d1bb34d` with 1,698 attacker copies.

## Before / after state (live tx block 5,450,488; pinned read block 5,450,487)
| State | Before claim | After claim |
|---|---:|---:|
| `totalSupplies[0x6159...]` | 165 keys | 25 keys |
| `subscriberInfo[creator][creator]` | balance 33, lastPurchase 1796048686; valid 12 | balance 12 (21 decayed) |
| `subscriberInfo[creator][0xfb3001...]` | balance 110, lastPurchase 1789396004; valid 12 | balance 12 (98 decayed) |
| `subscriberInfo[creator][0xae7e30...]` | balance 10; valid 0 | balance 0 (10 decayed) |
| `subscriberInfo[creator][0xdc6b53...]` | balance 10; valid 0 | balance 0 (10 decayed) |
| `subscriberInfo[creator][0xfd113e...]` | balance 1; valid 0 | balance 0 (1 decayed) |
| attacker `0xc0d155...` `subscriberInfo` | balance 1, lastPurchase 1797868140; valid 1 | balance 1 (no full day elapsed) |
| `totalDecayedKeys` | 0 | 140 |
| `totalDecayedValue` | — | 228,666,666,666,666,664 wei HYPE |
| `protocolFeeAmount` / adjusted sent | — | 22,866,666,666,666,666 / 22,866,666,666,666,665 wei HYPE |
| `subscriberFeeAmount` | — | 22,866,666,666,666,666 wei HYPE |
| `totalRemainingKeys` (with duplicates) | — | 1,719 |
| attacker subscriber fee received | 0 | 22,547,411,285,630,775 wei HYPE (1,695 duplicates) |
| attacker key cost (PoC fresh buy) | — | 2,145,400,000,000,000 wei HYPE (`getBuyPriceAfterFee(creator,1)` at block 5,450,487) |
| attacker gas (live tx) | — | 27,490,814 gas × 0.1 gwei = 2,749,081,400,000,000 wei HYPE |

## Economics (net positive)
- **Live tx:** gross subscriber fee `22,547,411,285,630,775` wei = 0.0225474 HYPE; key cost ~0.0021454 HYPE; gas 0.00274908 HYPE; **net after gas = 17,652,929,885,630,775 wei ≈ 0.017653 HYPE ≈ $1.18 at $66.7/HYPE** (attacker also keeps its 1 key).
- **Deterministic fork PoC at pinned block 5,450,487:** fresh attacker buys 1 key for `2,145,400,000,000,000` wei. After the buy `totalSupplies=166`, `getSellPrice(creator,140)=229,600,000,000,000,000` wei, `subscriberFeeAmount=22,960,000,000,000,000` wei. With N=100 copies, `totalRemainingKeys=124`, each copy gets `185,161,290,322,580` wei, total attacker fee `18,516,129,032,258,000` wei; net = `16,370,729,032,258,000` wei = 0.016371 HYPE ≈ $1.09 pre-gas. With N=1 (honest entry), totalRemainingKeys=25, fee = `918,400,000,000,000` wei, net = **-1,227,000,000,000,000 wei** (negative). Fuzz over N=3..40: 1000/1000 runs `feeReceived > cost` and `net > 0`.
- No capital lockup beyond one key; repeatable across all unlocked creators and as often as decayed keys exist.

## PoC path / reproduction
- Harness: `research/campaigns/remaining-defi-categories/waves/wave_11/work/fan.fun/fuzz/test/FanFunExploit.t.sol`
- Foundry config: `.../fuzz/foundry.toml` (`evm_version = "cancun"`, no optimizer)
- Run:
  ```
  cd research/campaigns/remaining-defi-categories/waves/wave_11/work/fan.fun/fuzz
  forge test --fork-url https://rpc.hyperlend.finance --fork-block-number 54504487 \
    --match-test test_DuplicateClaimTurnsLossIntoProfit -vv
  # PASS gas 3,513,370; fairNet<0, exploitNet>0, exploitFee>15*fairFee, exploitFee>cost+0.01 HYPE
  forge test --fork-url https://rpc.hyperlend.finance --fork-block-number 54504487 \
    --match-test testFuzz_DuplicateFeeCapture --fuzz-runs 1000 -vv
  # PASS runs: 1000, 0 failed (1.72s)
  ```
- Deployed-bytecode equivalence: fork executes the deployed Keys address `0x1Ce252...` at block 5,450,487 directly; Etherscan V2 verified source `src/Keys.sol` corresponds to the deployed `Keys` contract compiled with Solc 0.8.28, optimizer off, cancun.

## Risks / limits
- **Severity: HIGH** (unprivileged theft of subscriber decay fees from other remaining keyholders; live exploit already running; bounded by the 10% `decaySubscriberFeePercent` share of decayed key value and gas/cost per claim).
- Works on any creator with `unlockedBuys[creator] == true` and at least one subscriber whose `lastPurchaseTimestamp` is >1 day old; attacker needs to know/enumerate subscriber addresses (all `KeySubscription` logs are public). If another remaining keyholder is also duplicated or the attacker is only remaining holder, their share changes, but the attacker can always omit other holders to get 100%.
- Not admin/governance/owner path: owner `0x25b6...` can only set fee params/fee destination; the exploit uses unprivileged `buyKeys` + `claim`.
- Fix: deduplicate `subscribers` in `claim` (or compute the denominator over unique holders/all remaining supply and pay each unique address once), reject duplicate entries in calldata, and do not distribute pro-rata only over caller-supplied list entries.
