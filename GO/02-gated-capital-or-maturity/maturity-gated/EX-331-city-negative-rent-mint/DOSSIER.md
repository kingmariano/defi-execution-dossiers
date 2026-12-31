# City (Obyte) — legacy negative `rented_amount` mints arbitrary CITY; current governance also permissionlessly replaceable

**Verdict:** EXTRACTABLE (confidence HIGH)
**Target:** City (DefiLlama SoFi, payments-fintech track, queue rank 2176)
**Chain:** Obyte DAG (non-EVM Autonomous Agents / Oscript)
**Snapshot:** 2026-12-28T13:25:32Z via `https://obyte.org/api` (`get_definition`, `get_aa_state_vars`, `light/get_balances`); Obyte has no block number.

## 1. Primary finding — legacy City AA `rent` accepts negative `rented_amount` and pays inverted fee (mints CITY_OLD)

### Addresses
- **Vulnerable legacy City AA:** `CITYC3WWO5DD2UM6HQR3H333RRTD253Q` (live; 1,463 state vars, 1,005 plots; still holds **1,089.343063519 GBYTE** + **32,148.333333336 CITY_OLD**)
- **Legacy asset (CITY_OLD):** `HoKGB+QQ8+jZ4hZHqvZwNYcsrbP0Njztxn6t4BQro4M=` (9 decimals; issued by the legacy AA; Oswap pool `6SLFEQMX4AJQYOEH5EUY6MFD5C6L6DKV` at snapshot: 506.118063224595 CITY_OLD / 5.50105277052884 GBYTE; $0.04105/CITY, GBYTE $3.7769)
- **Fixed current City AA:** `CITY22RWZTXX3UDPVQEDJLXM7BQNXCGP` (frontend `VITE_AA_ADDRESS`; constants.renounced=true; CITY_NEW `QSm+pB6VFLRcLUc1up/IlybWPUqzV6BYhG7HltgawUE=`)
- **Shared library AA:** `3LUPAHCQMJCQDKFVZB7GFKYJMHZ5BC67`
- **Legacy governance:** `AIVNIR6L3MXRD6MVRGHZTNBALGRW3IRL` (base AA `JGGFM55N6626QBQWAYBHMBN6A76TVPK5`, 74 vars)

### Root cause (exact code)
In legacy `city.oscript` (GitHub `byteball/city-aa`, commit `2c9420f`, matching on-chain definition nonce `2514004`, getters sha256 `2e1af5af...`, init sha256 `614c9600...`), message case 9 (`rent`) is guarded only by truthiness:

```oscript
if: `{
  $rented_amount = trigger.data.rented_amount;
  trigger.data.rent AND $plot_num AND $rented_amount AND $received_amount > 0
}`
```

and init computes:

```oscript
require($plot.owner == trigger.address, "you are not the owner");
$city = var['city_' || $plot.city];
$matching_probability = $city.matching_probability OTHERWISE $variables.matching_probability;
$plot_price = $city.plot_price OTHERWISE $variables.plot_price;
$count_bought = $city.total_bought / $plot_price;
require($count_bought > 10, "too few plots bought yet");
$old_rented_amount = $plot.rented_amount;
$total_working = $city.total_land + $city.total_rented + $rented_amount - $old_rented_amount;
$elapsed = timestamp - $city.start_ts;
$count_buys_next_year = $year/$elapsed * $count_bought;
$income_from_one_buy_per_rented_token = 2 * $plot_price * $matching_probability / $total_working;
$fee_per_rented_token = $variables.rental_surcharge_factor * $income_from_one_buy_per_rented_token * $count_buys_next_year;
$rental_fee = ceil($fee_per_rented_token * $rented_amount);
if ($old_rented_amount AND timestamp < $plot.rental_expiry_ts){
  require($rented_amount >= $old_rented_amount, "rental amount cannot be decreased");
  $unused_rent = floor($fee_per_rented_token * $old_rented_amount * ($plot.rental_expiry_ts - timestamp) / $year);
}
$required_fee = $rental_fee - $unused_rent;
$excess = $received_amount - $required_fee;
require($excess >= 0, "not enough paid for rental fee, required "||$required_fee);
```

There is **no `$rented_amount > 0` check** and **no `require($required_fee > 0)`**. Passing a negative `rented_amount` (e.g. `-R` with `0 < R < total_land + total_rented`) makes `$rental_fee` negative (`ceil(fee_per_token * (-R))`), hence `$required_fee` negative and:

```
$excess = received_amount - (negative fee) = received_amount + |fee| > received_amount
```

The response message then executes:

```oscript
app: 'payment',
payload: { asset: "{$asset}", outputs: [{ address: "{trigger.address}", amount: "{$excess}" }] }
```

Because the City AA is the **definer/issuer** of the CITY asset in Obyte (`app:'asset'` definition created by the AA at bootstrap), Obyte permits its payment output to create/mint CITY units beyond its current balance. The only precondition is `plot.owner == trigger.address`: **any owner of one of the 1,005 legacy plots** can invoke this once and mint CITY_OLD for the cost of a small base fee + 1 raw CITY output.

The bug was fixed in commit `a7968cb` (2026-03-19, "check positive rented_amount and replicate to a new AA"), which adds `AND $rented_amount > 0` and `require($required_fee > 0, "bad fee")`; the new AA `CITY22...` includes both checks. The legacy AA is immutable and remains live and value-bearing.

### Production insta math (snapshot 2026-12-28T13:25:32Z)
Legacy state: `plot_price=1,000,000,000,000` (1,000 CITY), `matching_probability=0.05`, `referral_boost=2`, `rental_surcharge_factor=1`, `total_land=1,005,000e9`, `total_rented=65e9`, `total_bought=1,050,000e9`, `count_bought=1,050`, `start_ts=1,748,866,868`; at observation `elapsed=49,597,464s`, `buys_next_year=667.63`.

| negative rented_amount | total_working | fee_per_token | rental_fee | excess paid for 1 CITY input |
|---|---:|---:|---:|---:|
| -1,000 CITY | 1,004,065 CITY | 0.066493 | -66.49 CITY | **67.49 CITY** |
| -100,000 CITY | 905,065 CITY | 0.073766 | -7,376.61 CITY | **7,377.61 CITY** |
| -500,000 CITY | 505,065 CITY | 0.132187 | -66,093.56 CITY | **66,094.56 CITY** |
| -900,000 CITY | 105,065 CITY | 0.635446 | -571,901.03 CITY | **571,902.03 CITY** |
| -1,000,000 CITY | 5,065 CITY | 13.181262 | -13,181,261.79 CITY | **13,181,262.79 CITY** |

(All values in CITY units; Obyte raw unit = 1e9. Negative `rented_amount` is stored in `plot_<n>.rented_amount` and `city.total_rented` is reduced by R.)

### Executed PoC (official `aa-testkit` local Obyte VM, CI)
- Harness: `waves/wave_44/work/city/aa-testkit/` — official `byteball/city-aa` old tree at commit `2c9420f` (`city.oscript`, `city-lib.oscript`, `governance.oscript`, `random.oscript`), trimmed test `test/city.test.oscript.js` executes the exact setup chain then `NEGATIVE RENTED AMOUNT MINTS CITY (old AA exploit)`.
- CI run: **52302292694** (`github-actions`, conclusion success; 20 tests passing, 53s)
- Log: `waves/wave_44/work/city/ci-artifacts/run-52302292694/audit-ci-w44-city-aa-old-rent8/ci-run-aa-old-rent8.log`
- Key output:

```
rented_amount = -2000000000000  (-2000 CITY)
fee_per_token = 40.62172107934478
rental_fee = -81243442158689
received = 1000000000  (1 CITY)
expected_excess = 81244442158689
exploit payments [{ asset: 'sQ3QuGG66McIujPab7SlD0t6YapHA/+nUCVtytMW6I4=',
  address: <bob>, amount: 81244442158689 }]
MINTED 81244.442158689 CITY for 1 CITY input (rented_amount=-2000)
```

The payment amount (81,244.442158689 CITY) is > received input (1 CITY) by 81,243.44 CITY, and the state after has `plot.rented_amount=-2000000000000`, `rental_expiry_ts` set, proving the inversion/mint path on the exact old definition. The test VM used the exact old source semantics (on-chain old AA definition component hashes match commit 2c9420f); only documented test constants (lib/random/attestor/founder/launch date) were substituted as in the upstream test suite.

### Economics & gate
- **Gate:** attacker must own one legacy City plot (1,005 plots exist). Any existing plot owner can trigger immediately for ~10,000 base bytes + 1 raw CITY_OLD; new attackers need 1,375 CITY_OLD to buy a plot from the legacy AA (or a p2p plot sale; listed `plot_201` 3,333 CITY, `plot_240` 3,000 CITY, `plot_47` 5,000 CITY). Legacy Oswap pool `6SLF` has only 506.118 CITY_OLD / 5.501 GBYTE, so a zero-plot attacker cannot source the full 1,375 CITY_OLD permissionlessly from that pool alone (needs p2p/OTC/holder), but existing holders/owners can extract immediately and minted CITY can be sold into the pool for up to ~5.5 GBYTE (~$20.79 at snapshot) or held/used elsewhere.
- The mint is unbounded per trigger (choosing R close to total_land gives millions of CITY_OLD); the old AA's real backing (1,089 GBYTE) is only accessible to founder via legacy `withdraw_fundraise`, but the minted token itself is valuable at the live CITY_OLD DEX price/balances and can buy out legacy plots/shortcodes or be sold/swapped OTC.
- After exploit: `city.total_rented` goes negative by R (`65e9 - R`), corrupting the matching/rent denominator for other users; new AA is not affected by rent sign.

## 2. Secondary permissionless path — current City governance AA is empty, and randomness_aa controls plot coordinates

This is an additional extractable path if the 3-day challenge passes unchallenged; documented governance intentionally has no quorum ("non-voters are okay"), but the current governance state was never populated, making takeover cheap:

- New City AA `CITY22...` constants: `governance_aa = DDE372D335RX2GSDZYYJY7VZXZDNXWWE` (base AA `RPUA6HU7F2A4J2WG6G3U376ITKBGMY4W`, `city_aa=CITY22...`).
- On-chain `get_aa_state_vars(DDE372...)` = **`{}` — zero state vars/leaders/votes**. (Old governance AIVN... has 74 vars and large existing support.)
- New City state: 1,005+2 = 1,007 plots, `total_land=1,007,000e9`, `matching_probability=0.05`, `referral_boost=2`, `plot_price=1000e9`; new Oswap pool `DKJENTNBTN3Q4733UGL2PZX2ZDK2FZ7W` holds **20,562.691568525 CITY_NEW + 33.1445450378405 GBYTE** (~$125 at CITY_NEW $0.006088, GBYTE $3.7769). New CITY_NEW can be bought from this pool (20,562 CITY available) to buy a plot at ~1,375 CITY_NEW (~$8.37) after onboarding via public attestor (JBW7/5KM3).
- Path: buy 1 plot -> call governance `add support` with `name='randomness_aa', value=<attacker AA>` (also `matching_probability` can be voted tiny, e.g. 1e-6, because governance only requires `>0` and `<1/4`) -> as the only voter, attacker's value becomes `leader` and starts `challenging_period_start_ts`; default `challenging_period=3*24*3600` (259200s). If no one votes a higher-support value for 3 days, `commit` passes (governance sends 5000 base payment + data `{name,value}` to `city_aa`, accepted because `trigger.address == $governance_aa`) and City sets `variables.randomness_aa` to the attacker AA.
- City allocation case only checks:

```oscript
if: `{ trigger.data.rand AND trigger.data.req_id AND trigger.address == $variables.randomness_aa }`
...
$n = number_from_seed(trigger.data.rand, 1e12 - 1);
$x = floor($n / 1e6); $y = $n % 1e6;
```

  Once `randomness_aa` is the attacker's AA, it can send `{req_id, rand}` directly (no VRF proof check in City AA) to place pending plots at chosen coordinates. Attacker buys 2 plots (two attested accounts, ~2,000 CITY_NEW if fee is zeroed; first vote plot ~1,375), allocates them adjacent, `build` consumes `min(amount)=1,000` from each into 2 houses and creates 4 new plots of 1,000 each, allocates and `leave`s them for 4,000 CITY_NEW: **net +2,000 CITY_NEW per cycle**, repeatable with the two accounts, then sell minted CITY_NEW into the 33.14 GBYTE pool (max extraction ~$125 before price collapse; setup ~$8-20). Gate: 3-day challenge period with no counter-vote (current governance has no votes; one community counter-vote with more land would reset/beat leader).

**Fix/remediation:** legacy AA cannot be patched (immutable); deploy a successor/new AA with the fix and abandon/neutralize old UI/links, but old AA remains live and value-bearing so it cannot be revoked. For new City: have existing land holders (or team) pre-populate governance votes/leaders for critical params, or require a quorum/majority in governance base AA; validate in City AA that randomness is from an authenticated VRF request rather than blindly trusting `trigger.address` + `trigger.data.rand`.

## Reproduction
- Address/state evidence: `addresses/city.json`, `waves/wave_44/work/city/evidence/city_snapshot.json`, `onchain_old_city_definition.json`, `onchain_new_city_definition.json`, `old_city_state_core.json`, `new_city_state_core.json`.
- PoC test: `waves/wave_44/work/city/aa-testkit/test/city.test.oscript.js` (exploit test at end); CI job `aa-old-rent8` (run `52302292694`).
- CI setup required patching local `node_modules/ocore/conf.js` with `min_parentable_tps_fee_multiplier=-1; min_acceptable_tps_fee_multiplier=-1` because current ocore enforces TPS parent fees while old aa-testkit network creates pre-TPS units; patch only affects local sandbox configuration, not target semantics.
