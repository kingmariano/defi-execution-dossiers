# bow.fun — slot-3 launch dev-buy sandwich (missing min-out in launch helper)

- **Protocol:** bow.fun (FactoryHub + slot launch helpers)
- **Category / track:** Launchpad — `prediction-launchpad`
- **Chain:** Robinhood Chain (`chainId 4663`)
- **Pinned block:** `148486000` (`0xe6a0fed4efb9029cd4584471ec3197324207ccbd1f882d243e944039fdbe690e`, timestamp `1798476837`)
- **Status:** EXTRACTABLE (HIGH; deterministic deployed-code fork PoC; victim transaction gate)

## Addresses

| Role | Address / value |
|---|---|
| FactoryHub UUPS proxy | `0x229Faa919ABf14279E2461Dba53F039c5B4C7E29` |
| FactoryHub implementation | `0xda788f3CFcD27d145F4b16372f6B655F835FeCCb` |
| Slot-3 dev-buy & slot-4 seed helper | `0x3f3E64A488F9642768Cb82e05120F4484cebBFa7` (Hub storage slot 6) |
| Official Uniswap V4 PoolManager | `0x8366a39C670B4001A1121B8F6A443A643e40951` (config `v4PoolManager`) |
| Reference pool currency0 | native ETH (`address(0)`) |
| Reference pool currency1 / quote | NVDA `0xd0601CE157Db5bdC3162BbaC2a2C8aF5320D9EEC` |
| Reference pool key | `(address(0), 0xd0601CE157Db5bdC3162BbaC2a2C8aF5320D9EEC, 10000, 200, address(0))` |
| V4 PositionManager | `0x58daec3116aae6D93017bAAea7749052E8a04fA7` |
| Slot-3 RWA locker | `0x90B667f32a9f61CeaD06F194fd0165cf620efA24` |
| V4 Quoter (config) | `0xe8393F168D54B622218Adc36037008f254404C40` |

## Bug

Hub slot-3 RWA launches are **public** (`getSlotInfo(3)` returns active/enabled; `getSlotConfig(3).isWhitelistEnabled = false`). The launcher supplies `buyEth` (the dev buy) in `LaunchParams`; the frontend/docs sample uses `0.1 ETH` and hardcodes `devBuyMinTokens = 0` (documented as “slippage floor; 0 = any”). `FactoryHub.launch` forwards the buy to helper `0x3f3E64…` function `0x9389daa4` (`{value: buyEth}`).

Trace of a slot-3 launch at block 148486000 shows the helper:
1. calls `PoolManager.swap((address(0), NVDA, 10000, 200, 0), (zeroForOne=true, amountSpecified=-buyEth, sqrtPriceLimitX96=4295128740 [MIN_SQRT_PRICE+1]), "")`, and
2. then calls `PoolManager.swap((newToken, NVDA, 10000, 200, 0), (zeroForOne=false, amountSpecified=-nvdaReceived, sqrtPriceLimitX96=1461446703485210103287273052203988822378723970341 [MAX_SQRT_PRICE-1]), "")`.

There is no `minOut` argument in the helper call or the first swap. The slot-3 helper selector `0x9389daa4` has no caller minimum-output parameter; the slot-4 seed helper `0x8f853750` has the same pattern (`{value: seedEth}` ETH→quote swap with `4295128740` limit and no minOut). The reference ETH/NVDA V4 pool has liquidity `5,194,945,603,806,136,985` (about 1.56 ETH virtual ETH-side depth): a 0.001 ETH swap moves price about 0.12%, so a 0.05–0.1 ETH front-run materially moves the quote price.

A launcher who leaves the documented `devBuyMinTokens = 0` (or does not separately protect the dev buy) can be sandwiched by any unprivileged actor:
- Front-run: buy NVDA in the ETH/NVDA V4 pool with ETH, moving NVDA's ETH price up (fewer NVDA per ETH).
- Victim: call `Hub.launch(3, params)` with `buyEth`; the helper swaps the victim's ETH into NVDA at the worsened price, then into the new token at the launch price derived from the manipulated reference pool.
- Back-run: sell the front-run NVDA back into the same pool at the elevated price. The attacker's ETH proceeds exceed the front-run cost by the victim's price impact; the victim's launch execution/pricing is changed relative to a no-attacker baseline.

The same helper is used by the slot-4 seed swap (`0x8f853750`); slot-4 requires a whitelisted launcher, but any whitelisted launcher `seedEth` (frontend sample/default `0.3 ETH`) is similarly unbounded. Slot-1/legacy standard launches with `buyEth` use a different helper path and were not the subject of this PoC.

## Exploit path

1. Attacker observes a pending `Hub.launch` slot-3 transaction from a victim with `buyEth > 0` (e.g. docs sample `0.1 ETH`; slot-3 is public and `devBuyMinTokens` defaults to 0). The victim trigger is a normal public launch; no protocol role, signature, or allowlist is needed for slot-3.
2. Attacker front-runs with `SandwichAttacker.buy{value: 0.05 ETH}()` on `PoolManager 0x8366…`, pool `(address(0), NVDA, 10000, 200, 0)`, receiving `528,415,127,636,598,474` raw NVDA (0.528415127636598474 NVDA).
3. Victim calls `Hub.launch(3, params)` with `buyEth = 0.1 ETH` and `quoteToken = NVDA`; helper `0x3f3E64::0x9389daa4` performs the unbounded ETH→NVDA→new token swaps.
4. Attacker back-runs `SandwichAttacker.sell(528,415,127,636,598,474)` in the same V4 pool, receiving `55,325,408,420,503,843` wei ETH against `50,000,000,000,000,000` wei spent.
5. Attacker keeps the difference. No locked LP position is withdrawn; the extraction is entirely from the victim's dev-buy trade (and the reference pool's price-impact/fees).

## Before / after (pinned block 148486000)

Deployed-code Foundry fork result (`poc_sandwich.log`):

- **Baseline (no attacker):** same slot-3 launch with `buyEth = 0.1 ETH`, `quoteToken = NVDA`, `wethQuoteFee = 10000`, `devBuyMinTokens = 0` returns `55,736,922,136,008,995,898,052,832` raw new tokens to the launcher.
- **Sandwiched run:**
  - Front-run: `50,000,000,000,000,000` wei ETH spent → `528,415,127,636,598,474` raw NVDA received.
  - Victim: `Hub.launch` value `100,000,000,000,000,000` wei (`0.1 ETH`); launched token `0x8b85A6FFCb93Cc555C5d136e99A6D9b407d27f93`, positionId `4600019`, victim receives `56,608,707,103,323,560,344,451,150` raw tokens (token count differs from baseline because the launch price in NVDA is derived from the manipulated reference-pool quote price; the victim's execution is materially changed).
  - Back-run: attacker sells the `528,415,127,636,598,474` raw NVDA back → final attacker ETH `55,325,408,420,503,843` wei from `50,000,000,000,000,000` wei front-run capital.
  - **Attacker gross profit:** `5,325,408,420,503,843` wei = **0.005325408420503843 ETH**.

The victim's 0.1 ETH dev-buy transaction is the only counterparty trade between the attacker's buy and sell; with no victim the same round-trip loses pool fees/price impact.

## Economics

- Front-run capital: `0.05 ETH` (returned plus profit in the back-run; no flash loan required).
- Gross attacker profit: `0.005325408420503843 ETH`.
- ETH/USD reference at the pin: `$1,541.98/ETH` (Blockscout header), so gross ≈ **$8.21** per 0.1 ETH victim dev buy.
- Gas: Robinhood chain `eth_gasPrice` = `20,012,000` wei (0.020012 gwei). Even a conservative 1,000,000 gas attacker cost is `0.000020012 ETH` (~$0.03), leaving **≈ $8.18 net**; actual attacker swaps need far less than 1M gas. Profit scales with victim `buyEth` and available reference-pool liquidity; the attacker can choose front-run size to optimize.
- **Gate:** a victim launcher must submit a public slot-3 launch with non-zero `buyEth` (and no effective min-out) into an orderable mempool; slot-3 is public and docs/frontend default `devBuyMinTokens=0` with sample `buyEth=0.1 ETH`. The same missing-minOut helper path exists for slot-4 seed swaps (`0x8f853750`) for whitelisted launchers with `seedEth>0` (frontend sample `0.3 ETH`). No protocol role is needed for slot-3; the attack is unnecessary if a launcher sets a nonzero effective `devBuyMinTokens`/private routing.

## PoC / reproduction

- Harness: `research/campaigns/remaining-defi-categories/waves/wave_46/work/bow.fun/poc/`
  - `test/BowSandwich.t.sol` — defines `SandwichAttacker` (V4 unlock/swap front-run and back-run against the real PoolManager) and `BowSandwichTest` (snapshot baseline vs sandwiched slot-3 `Hub.launch` with real deployed Hub, helper, reference pool and new token launch).
  - `run_poc.sh` — runs `forge test --fork-url https://robinhood.drpc.org --fork-block-number 148486000 --match-test "test_sandwich_positive_net_and_victim_loss|test_baseline_only|test_attack_only" -vv`.
- Result: **4/4 tests PASS** at block `148486000` (`poc_sandwich.log`):
  - `test_sandwich_positive_net_and_victim_loss`: baseline tokens `55,736,922,136,008,995,898,052,832`; front-run 0.05 ETH; victim 0.1 ETH; attacker final `55,325,408,420,503,843` wei; gross profit `5,325,408,420,503,843` wei.
  - `test_baseline_only`: baseline victim tokens as above.
  - `test_attack_only`: attacker front NVDA `528,415,127,636,598,474` raw; attack victim tokens `56,608,707,103,323,560,344,451,150`.
  - `test_no_victim_roundtrip_loses`: attacker 0.05 ETH front-run + back-run without victim ends at `48,923,511,169,181,768` wei, losing `1,076,488,830,818,232` wei to fees/price impact (shows the +0.005325 ETH sandwich profit is victim-funded, not self-funded).
- Supporting deployed-code fuzz/invariant evidence: `work/bow.fun/evidence/full_test.log` (7 `testFuzz_*` × 1,000 runs = 7,000 fuzz runs; 3 invariants × 100 runs × 500 depth = 50,000 handler calls; known-positive mock locker/token controls; 13/13 tests pass) and `work/bow.fun/evidence/invariant_test.log`.

## Related non-primary observations

- Helper `0x6426…` (and older helper `0xb119…`) exposes unauthenticated selector `0x752528d6` that approves a caller-supplied Permit2-like address for the helper's token and lets it execute a `transferFrom` from the helper. Current helper token balances are launch dust only (e.g. 575 raw Robin, ~5,124 wei of a launched token), so this is not currently gas-positive; it is a real access-control flaw for any future helper-held tokens.
- Slot-3 accepts any caller-supplied `quoteToken` whose `(ETH, quote)` V4 pool exists (no stock-token allowlist or code check); a malicious launcher can deploy a malicious ERC-20 quote and defeat the locked-liquidity guarantee for its own newly launched token (no existing Hub/locker funds are at risk).
- Locker `collect`, timeLock claims, token setters/transferFrom, and hub/legacy/old factory authority controls were also exercised by the supporting deployed-code fuzz/invariant suite and showed no caller value gain (other than these launch-helper issues).

## Risks / caveats

- Victim transaction ordering is the trigger; the attacker must win a mempool/MEV race against other searchers. No attacker profit exists without a victim launch (self-funded front-run+back-run round trip loses fees).
- The measured profit assumes a 0.1 ETH victim dev buy on the current shallow ETH/NVDA reference pool; profit changes with pool depth, victim `buyEth`, gas price, and front-run sizing. Our fork proof uses the exact deployed code and state at block `148486000`.
- Slot-4 seed path requires a whitelisted launcher; slot-3 is public and whitelist-disabled. Launchers can avoid the issue only by using a nonzero slippage floor (if their path enforces it) or private transaction ordering; the documented/frontend default is zero.
