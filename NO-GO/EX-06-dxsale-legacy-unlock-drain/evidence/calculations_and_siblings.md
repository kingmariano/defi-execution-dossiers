# EX-06 DxSale — live re-derivation, economics, sibling scan, negative controls, UNVERIFIED

## Live pin and source/bytecode

- BSC block **140736150** (`0x8637696`), time `2026-12-22T00:23:02Z`, hash
  `0x663d3ebd4a465bd6ded636a4065d2f8ea3f9fdd86d84dd462666cf9a5c6772d1`,
  gasLimit `80,000,000`, baseFee `0` (`raw/pinned_block_140736150.json`).
- Locker `0xEb3a9C56d963b971d320f889bE2fb8B59853e449`: runtime code length **5131 bytes**,
  keccak `0x9235c7867cce162f46c25b8f8cca636e89671618d8579a0d615b09d5dac3257a`
  (matches dossier); `lockFees() = 1`; `owner() = 0xC4574DDEF299e7E563971e200433e592EeaaFA69`;
  `lockerNumberOpen() = 13244` at pin/latest (dossier enumeration had 13,242; two
  new locks on dust pair `0x5DD844...` appeared after the dossier snapshot; MysterySister
  pair LP balance is unchanged). Verified source copied at
  `source/DxLockLPDep_0xEb3a_verified.sol` (Etherscan V2 `DxLockLPDep`, solc
  0.6.12+commit.27d51765, 8,121 chars); source matches the dossier's `unlockToken`
  code: `locked=false` only inside `if (block.timestamp > lockedTime)`, `lockedAmount`
  never zeroed, only shared `balanceOf(this) >= payoutAmount` checked.

## Live state at pin (raw JSON: `live_reads_pinned_140736150.json`)

- MysterySister/WBNB pair `0xa81ba90dC89269ca30dc8518b525ca0194E24919`:
  - token0 `0xA135845d026EAd657ADC0B96060a472E77b299b0`, token1 WBNB
  - reserves `273045993679036476991045` token / `1714158513678680308` wei WBNB
  - totalSupply `671046270921793038989`
  - locker LP balance `85337224636201014` (unchanged vs dossier pin 140573747)
  - token balance of locker = 0 WBNB (only LP)
- Gas price live: `50,000,000 wei` (0.05 gwei).
- BNB price: CoinGecko `$440.96` (Llama `$440.76`) captured 2026-12-22 ~00:23 UTC.

## Live fork reproduction (block 140736150; `fork_live_140736150.log`)

Command: anvil `--fork-url https://bsc-rpc.publicnode.com --fork-block-number 140736150 --port 39602`,
then `ETH_RPC_URL=http://127.0.0.1:39602 forge test --via-ir --match-test "test_live_exploit_mystery|test_negative_controls" -vv`
(harness copy in `/tmp`, output saved in evidence).

- `locker_lp_before = 85,337,224,636,201,014`
- `tokens_bought = 5,958,217,663,975,555,346`
- `wbnb_for_liquidity = 28,005,888,362,978`
- `minted_lp = 10,972,938,893,456,533`
- `unlock_calls = 8`; `locker_lp_after = 8,526,652,382,005,283`;
  `attacker_lp_after_drain = 87,783,511,147,652,264`
- `burn_wbnb_out = 224,047,106,903,817`; net wealth delta **+146,041,218,540,838 wei**
  before gas; test gas `2,150,011`.
- **Negative controls (same fork):**
  `unlock_without_locker_ok = 0` (no locker → revert);
  `non_owner_changeFees_ok = 0` (onlyOwner guard works);
  `createLocker_zero_fee_ok = 0` (requires msg.value >=1 wei);
  `createLocker_past_time_ok = 0` (requires locktime > now);
  `owner = 0xC4574DDEF299e7E563971e200433e592EeaaFA69`.
  These confirm the bug is specifically missing timestamp/`lockedAmount` handling
  in `unlockToken`, not a missing access check.

## Economics arithmetic (all numbers exact, USD at BNB $440.96)

Reference size (dossier, `BUY_WEI=50000000000000`):
- gross = `146,041,218,540,838 wei = 0.000146041218540838 BNB = $0.06440`
- gas = `2,150,011 * 50,000,000 wei = 107,500,550,000,000 wei = 0.00010750055 BNB = $0.04740`
- net = `38,540,668,540,838 wei = 0.000038540669 BNB = $0.01699`

Optimized size (tested buy sizes 1e13..1e14 wei; `opt_buy_sizes_140736150.log`):
- best tested `BUY_WEI=20000000000000` (0.00002 BNB):
  - minted LP `4,389,174,672,501,275`; `unlock_calls=20`; gross net before gas
    `192,840,988,472,940 wei = 0.000192840988 BNB = $0.08504`
  - test gas `2,788,522`; account for 3 separate EOA stage transactions instead
    of 1 test tx: add ~60,000 gas → `2,848,522` gas → `142,426,100,000,000 wei =
    0.0001424261 BNB = $0.06280`
  - **optimized net = `50,414,888,472,940 wei = 0.000050414888 BNB = $0.02223`**
- Other tested: buy 1e13 net `$0.00212` (39 loops); buy 3e13 net `$0.02192`
  (13 loops); buy 5e13 net `$0.01699`; buy 8e13 gross 99.24e12 wei (5 loops,
  ~`$0.006`); buy 1e14 gross 68.04e12 wei (4 loops, negative after gas).
- Mathematical cap: locker's entire LP share underlying WBNB =
  `85,337,224,636,201,014 / 671,046,270,921,793,038,989 * 1,714,158,513,678,680,308
  = 217,990,228,815,238 wei = 0.000217990229 BNB = $0.09612` gross. After token
  acquisition tax/price impact and gas, max net is about **$0.022**; the
  protocol's own recorded `$0.000218 BNB` WBNB share caps the whole pair well below $5.

## Minimum capital (optimized buy 0.00002 BNB)

- buy principal `0.00002 BNB` + matching WBNB `~0.0000112 BNB` + createLocker fee
  `1 wei` + gas `0.0001424261 BNB` = `0.0001736261 BNB = $0.07656`.
- Reference buy 0.00005: `0.00005 + 0.000028005888 + 1 wei + 0.00010750055 =
  0.000185506439 BNB = $0.08180`. Both fit the $500 budget (~$499.92 unused).
- Flashloan: unnecessary (capital is $0.08 dust); no atomic flashloan needed or
  beneficial; any flashloan fee/provider > profit. Non-atomic no need.

## Loopability / binding constraint

- Within one `createLocker`, `unlockToken(0)` can be repeated while
  `pair.balanceOf(locker) >= payoutAmount`; for MysterySister no token maxTx/blacklist,
  only 10-second per-address transfer cooldown between stages (wait 11–15 s).
- Stop condition: locker residual LP `< payoutAmount`. Repeating with a smaller
  payout can drain residual but each extra call costs ~45–50k gas; optimized 20
  calls captures ~97.7% of locker LP; further calls lose money to gas.
- Not meaningfully loopable across protocols: once MysterySister trio drained,
  only other pairs; each has its own dust/restriction. No >24 h lock; maturity 0.

## Dossier correction — sibling scan (important re-derivation)

Dossier said the MysterySister pair (0.000218 BNB locked WBNB, net ~$0.000039 BNB)
had "the largest locked WBNB share among both-way-transferable small pairs". Live
re-scan of all 96 pairs with >$1 nominal locked quote value (`sibling_scan_100pairs.json`,
`sibling_params_top100.json`) found higher **nominal** targets the dossier missed
because its scan script transferred 1% of the locker LP worth of tokens in a single
shot, which reverts on maxTx-capped tokens; it also ignored non-WBNB quote pairs:

| Target | Chain | Pair token | Nominal locker value (WBNB/USDT) | Live status / decisive blocker | Evidence |
|---|---|---|---|---|---|
| GTK/WBNB `0x81aC...60FB` | BSC | `0xfd65...6752` | $60.97 WBNB (0.1382 BNB) | `_maxTxAmount=1.618e18` raw; **burn cap** = 1.618e18/1.4077e23*0.1748 BNB = $0.000886 WBNB per `pair.burn` call < ~$0.0015–0.003 gas; also reverse transfer of >small chunks hits swapAndLiquify/ds-math-sub-underflow. Not extractable. | `live_reads...json`, `sibling_scan_100pairs.json`, fork test `explore` |
| MNP/WBNB `0xeDcA...f711` | BSC | `0xf9B9...119B` | $23.29 WBNB (0.0528 BNB) | `_maxTxAmount=1e18`; burn cap $0.000427 WBNB/call < gas; full mint/burn test hit `Pancake: TRANSFER_FAILED` on oversized burn; 54k small burn calls gas > value. Not extractable. | `fork_test_live.log`/explore log, params |
| FUH/USDT `0x6c11...7f16` | BSC | `0x5513...D09a` | $90.00 USDT | Token's `swapAndLiquify` triggers on every transfer from non-official pair; official FUH/WBNB pair `0xCe193...` has 0 reserves → `PancakeLibrary: INSUFFICIENT_LIQUIDITY`; any pair→EOA or burn token transfer reverts. Blocked. | `live_reads...json` |
| OPRAH/WBNB `0xdc47...9025` | BSC | `0x5e9b...8345` | $2,615 nominal | `_maxTxAmount=3e13`, but only 1 wei transfer succeeds (`SafeMath: subtraction overflow` for >1); burn cap 1 wei → dust. | scan3/fork |
| DONG/WBNB `0x3327...a1ea` ($2,631), plus ~20 pairs `Handling Request`/`please wait`/`Trading is not enabled`/`ONLY SELL 1 Sale PER 30 MIN`/blacklist | BSC | various | $5–$4,000 nominal each | Token transfer/sell to pair reverts (`Handling Request` nxOwner, `please wait` newun, `Trading not enabled`, owner `TIME` bool, blacklist); honeypot, not extractable. | sources fetched; `sibling_scan_100pairs.json` |
| Other passed dust pairs (MysterySister 0xa81b, 0x65f5..., 0xedca..., etc.) | BSC | various | ≤$1 individually after caps | Burn cap/maxTx; MysterySister is best realizable at ~$0.022 net. | fork + scan |

Full sibling rows are in `sibling_scan_100pairs.json` (100 pairs with nominal USD
≥ ~$0.5, live outcomes and blockers) and `sibling_params_top100.json` (live
`_maxTxAmount`, fees, reserves at scan time). No sibling has realizable net ≥ $5.

## ETH treasury routes / exit check

See `../broadcast/README.md` section "ETH treasury routes". No bridge fee can be
covered by $0.022; net repatriable = $0. Live LiFi quote **UNVERIFIED** (API 429
rate limit on 2026-12-22). Smallest practical bridge/CEX route min ~$5–$20, time
2–20 min.

## UNVERIFIED / caveats

- Non-LP residual balances (dossier-reported 5 tokens, e.g., 153,602 Bicurious dust)
  were not independently re-enumerated across all 8,069 token addresses in this
  session (blocker: full 8k-token multicall re-scan not run; dossier recon artifacts
  `eb3a_summary.json`/`eb3a_pairs.json` copied); any such direct ERC20 drain would
  require a non-dust token; dossier evidence says dust relative to pools. This does
  not change the realizable <$5 verdict; **UNVERIFIED** exact live non-LP balances.
- GTK/MNP full optimized multi-tx exploit not completed end-to-end because the burn
  maxTx cap/gas proof above already makes each burn call unprofitable (max WBNB out
  $0.000886 and $0.000427 vs gas ~$0.0015–0.003 at 0.05 gwei; plus 100k+ calls for
  the full share). Marked UNVERIFIED for exact optimum but decisively < gas.
- Public RPC fork pinned block verified via publicnode; `bsc-dataseed.binance.org`
  returned missing trie node for historical account at block 140736150, so
  publicnode was used for fork reads; raw pinned block hash matches BSC.
- EOA staging script gas was measured via Forge on the fork; 3 separate tx overhead
  (~60k gas) is an estimate; net remains ~$0.02 either way.
- No keys/secrets/mnemonics appear in any file; test private key was ephemeral shell
  env only for dry-run script self-test, never written.
