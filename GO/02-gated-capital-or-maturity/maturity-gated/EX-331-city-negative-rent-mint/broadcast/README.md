# EX-331 City — Obyte DAG legacy negative-rent mint + new-City governance takeover — guarded broadcast package

**Verdict: GO · Category: `maturity_gated` (3-day governance challenge) · Chain: Obyte DAG (non-EVM Autonomous Agents).**
**Pinned state: MCI 12301618 (2026-12-30T04:21:24Z; live dry-run recheck MCI 12301638 matched). Obyte has no block number.**
**Why GO:** the dossier's headline legacy `rent` bug is real and live (old City AA `CITYC3…` holds 1,089.343063519 GBYTE + 32,148.333 CITY_OLD and the old definition nonce 2514004 still lacks positive `rented_amount` / `required_fee` checks), **but** it is gated by owning an old plot: a new attacker needs 1,375 CITY_OLD to buy one, while the only old-CITY market (Oswap `6SLF…`) holds just 506.118063225 CITY_OLD and Odex 0.00001 CITY_OLD. The dossier's **secondary permissionless path** is live and yields the GO: current City governance `DDE372D335RX2GSDZYYJY7VZXZDNXWWE` has **zero state vars / zero votes**, and the new City AA `CITY22…` blindly trusts `trigger.address == randomness_aa` plus arbitrary `trigger.data.rand` when allocating pending plots. Buy 2 new-City plots (2,750 CITY_NEW ≈ $19.82 GBYTE), vote `randomness_aa = attacker AA`, wait the 3-day challenge (259,200 s), commit, then build pairs / allocate / leave to mint 1,000 CITY_NEW per plot and sell into the new Oswap pool `DKJENT…` holding **20,562.69 CITY_NEW / 33.29 GBYTE actual balance (accounting y 33.1445 GBYTE)**. Base plan (512 plots, 8 doubling rounds) nets **$112.98** after all funding/bridge/exit/trigger costs; asymptotic max (2,048 plots) **$116.54**; min capital **$21.89**.

**NEVER broadcast blindly. No WIF/key is stored in any file here.** Default mode is read-only `--dry-run`.

## Files

| File | Purpose |
|---|---|
| `city_execute.cjs` | Node script: read-only HTTP hub preflight + plan (no deps needed); optional gated broadcast of governance/build/leave steps using `obyte@0.2.1` installed outside repo. Reads keys only from env. |
| `run.sh` | Wrapper: defaults to `--dry-run`; `--broadcast` requires `CONFIRM_BROADCAST=YES` and `CONFIRM_MATURITY_LOCK=YES`. |

## Addresses / live state (MCI 12301618)

| Role | Address / value |
|---|---|
| Vulnerable legacy City AA | `CITYC3WWO5DD2UM6HQR3H333RRTD253Q` — definition nonce 2514004; balances 1,089,343,063,519 bytes GBYTE + 32,148,333,333,336 raw CITY_OLD; 1,005 plots; `total_land` 1,005,000e9, `total_rented` 65e9, `total_bought` 1,050,000e9, `plot_price` 1,000e9, `matching_probability` 0.05, `referral_boost` 2; no positive `rented_amount`/`required_fee` checks |
| Current (fixed-rent) City AA | `CITY22RWZTXX3UDPVQEDJLXM7BQNXCGP` — balances 2,750,000,000,000 raw CITY_NEW (2,750 CITY) + 18,137,444 bytes; 1,007 plots; `constants.renounced=true`; rent case has `rented_amount > 0` and `required_fee > 0`; allocation trusts `variables.randomness_aa` (`R2OVZFLVPBY65CNRL4W6GKK34XGOOQJS` currently) |
| Current City governance | `DDE372D335RX2GSDZYYJY7VZXZDNXWWE` — **state vars = 0**; base AA `RPUA6HU7F2A4J2WG6G3U376ITKBGMY4W`; params `city_aa=CITY22…`; `governance.oscript` challenging_period = 3*24*3600 = 259,200 s; no quorum check for `randomness_aa`; any `user_land_ > 0` can add support |
| Legacy governance | `AIVNIR6L3MXRD6MVRGHZTNBALGRW3IRL` — 74 state vars, existing leaders/support; not needed |
| Shared lib / randomness AA | `3LUPAHCQMJCQDKFVZB7GFKYJMHZ5BC67` / `R2OVZFLVPBY65CNRL4W6GKK34XGOOQJS` |
| New CITY asset | `QSm+pB6VFLRcLUc1up/IlybWPUqzV6BYhG7HltgawUE=` (issuer = City AA; AA payments can mint) |
| Old CITY asset | `HoKGB+QQ8+jZ4hZHqvZwNYcsrbP0Njztxn6t4BQro4M=` |
| Old City Oswap pool | `6SLFEQMX4AJQYOEH5EUY6MFD5C6L6DKV` — 506,118,063,225 raw CITY_OLD / 5,506,481,913 bytes GBYTE; price 0.01076 GBYTE/CITY; 24h volume 0 |
| New City Oswap pool | `DKJENTNBTN3Q4733UGL2PZX2ZDK2FZ7W` — 20,562,691,568,525 raw CITY_NEW / 33,293,626,017 bytes GBYTE actual; state balances x=20,562.691568525 CITY, y=33.1445450378405 GBYTE, profits.y=149,039,759 bytes; params swap_fee=0.01, exit_fee=0.01, arb_profit_tax=0.9, alpha=0.5, pool_leverage=1 |
| Oswap ETH_2/GBYTE pool | `AGGZ6CBX77BX2T353GEF765VBXF6ROWA` — actual 579,245,004,617 bytes GBYTE / 141,424,076 raw ETH_2; params swap_fee=0.003, arb_profit_tax=0.9; buying 5.29123 GBYTE costs ~0.013112 ETH_2 (~$20.15) |
| Counterstake ETH export (Ethereum) | `0x1057ce85F19b1338E1ea0f18ab733F2191683456` (alt `0x74aF8A878317E0F6e72e302FbcDF5f3009186398`); Obyte import AAs `HMB57L2KHMXHJ5OO7ZPTBP4AA3NAATOK` (alt `UUHRSJZOQK25ICZRLPN3I2TGSDZSUM2A`) |
| Counterstake GBYTE export (Obyte) | `H2SVLDNYWYI3ISCQYH5VSTOTQBJ7PZSU` → Ethereum ERC-20 GBYTE `0x31F69dE127C8A0fF10819C0955490a4Ae46Fcc2a` |
| Counterstake USDC fallback | Ethereum export `0x4ADD6AB943e7908Bb51e7878755D0CA322C898d6` → import AA `APK5BB3FHLOPEU45D6ACELSH4UI2MEHL` → Oswap GBYTE/USDC_2 `WQA2UDP5R5FTHBNA5QMKW63QKSEMJM3SG` |
| Attestors | `JBW7HT5CRBSF7J7RD26AYLQG6GZDPFPS:5KM36CFPBD2QJLVD65PHZG34WEM4RPY2` |

Explorer links: https://explorer.obyte.org/address/CITYC3WWO5DD2UM6HQR3H333RRTD253Q · https://explorer.obyte.org/address/DKJENTNBTN3Q4733UGL2PZX2ZDK2FZ7W · https://city.obyte.org

## Exact commands (keys from env only)

```bash
cd execution-campaign/reports/EX-331-city-negative-rent-mint/broadcast

# 1) Read-only preflight + plan (no key needed; no transaction):
./run.sh --dry-run
./run.sh --plan

# 2) Broadcast (only after preflight + reviewing the 3-day lock):
# install dep outside repo: npm install --prefix /tmp/ex331-tx obyte@0.2.1
export CONFIRM_BROADCAST=YES
export CONFIRM_MATURITY_LOCK=YES
export NODE_PATH=/tmp/ex331-tx/node_modules
export OBYTE_ADDRESS_A="<attested account A>"
export OBYTE_ADDRESS_B="<attested account B with different username>"
export OBYTE_WIF_A="<env only; never store>"
export OBYTE_WIF_B="<env only; never store>"
export OBYTE_ATTACKER_AA="<deployed custom Obyte AA address>"
./run.sh --broadcast buy-plot-a
./run.sh --broadcast vote
# wait 259,200s + 1s with no higher-support counter-vote; monitor NEW_GOV state
./run.sh --broadcast commit
./run.sh --broadcast allocate <plot_num>
./run.sh --broadcast build-a "<plot1>,<plot2>"
./run.sh --broadcast build-b "<plot1>,<plot2>"
./run.sh --broadcast leave-a <plot_num>
# then swap minted CITY_NEW -> GBYTE in small chunks via Oswap pool DKJENT (see REPORT §9)
```

Env names only: `OBYTE_ADDRESS_A/B`, `OBYTE_WIF_A/B`, `OBYTE_ATTACKER_AA`, `OBYTE_RAND`, `OBYTE_HUB_HTTP`, `OBYTE_HUB_WS`, `NODE_PATH`, `CONFIRM_BROADCAST`, `CONFIRM_MATURITY_LOCK`. Never store WIFs in files. The script aborts unless both confirmations are `YES`, and refuses to broadcast if preflight checks fail.

Expected dry-run output (`evidence/broadcast_dryrun.log`): JSON with `checks_ok: true`, MCI ~12301638, old definition nonce 2514004 present, `old_rent_vulnerable: true`, `new_city_fixed_rent: true`, `new_governance_state_empty: true`, old pool CITY raw 506,118,063,225, new pool CITY raw 20,562,691,568,525, new pool base bytes 33,293,626,017, `gbyte_usd` ~3.8171, `old_pool_city_shortfall_for_plot_raw` 868,881,936,775 (868.88 CITY short of the 1,375 CITY plot price). `--plan` prints maturity ~T0+259,201s and expected profits.

## Preflight / abort conditions

- New governance state non-empty (someone already voted/committed or leader exists) — abort unless checking support first; do not blindly overwrite.
- `randomness_aa` changed from `R2OV…` before takeover (community action) — abort and re-plan.
- New pool CITY_NEW reserve < ~10,000 CITY or GBYTE reserve < ~10 GBYTE — economics changed; recompute.
- Buyer address not attested with a distinct username; `build` needs two distinct usernames and two plots within 600s; abort on any AA bounce (state unchanged for bounced trigger).
- Vote dropped/leader changed during challenge (any higher-support vote resets `challenging_period_start_ts`); do not commit until `challenging_period_start_ts + 259200 < timestamp` and leader is your AA.

## Private mempool / ordering (non-EVM Obyte DAG)

Obyte has **no private mempool, no miners/builders, no Flashbots/MEV Blocker/bloXroute/Merkle/Titan**. Units are signed by the author and publicly propagate to hubs/peers; AAs execute deterministically. Mitigation: preflight at fresh MCI, submit directly to a trusted hub over TLS (`obyte.org/bb`), keep keys local/env-only, space triggers by waiting for AA responses, never announce the plan. Copycat risk: once your governance `add support` is public, any new-City land holder can see `randomness_aa` leader and counter-vote with more land (existing holders have thousands of land) or copy your plan after commit; once `randomness_aa` is yours, the mint is only usable by your AA address (only `trigger.address == randomness_aa` can allocate), so a copycat cannot steal your randomness control, but a community counter-vote can block the commit. No sandwich/ordering MEV on Obyte swaps; pool price impact is explicit in the bonding curve and arb tax makes large single swaps expensive — split swaps into <=500 CITY chunks spaced >1s or alternate addresses to avoid the 90% intra-trade arb tax.

## Cross-chain funding and repatriation (ETH treasury)

- **ETH → Obyte:** Counterstake ETH export `0x1057ce85F19b1338E1ea0f18ab733F2191683456` (alt `0x74aF…`) → Obyte import AA `HMB57L2KHMXHJ5OO7ZPTBP4AA3NAATOK`; live widget assistant reward 0.001 ETH (~$1.54), 2 active assistants, transfer ~20–30 min; exact live Counterstake API quote is **UNVERIFIED** (HTTP 403/JS shell). Then swap ETH_2 → GBYTE on Oswap pool `AGGZ6CBX77BX2T353GEF765VBXF6ROWA` (live state x=575.366 GBYTE base, y=140,716,818.272968 raw ETH_2 = 1.40717 ETH; swap_fee 0.003, arb_profit_tax 0.9; buying 5.29123 GBYTE in 10 chunks costs ~0.013112 ETH_2 ≈ $20.15 incl fees). Gas token GBYTE comes from the same swap. Fallback: Counterstake USDC export `0x4ADD…` → import AA `APK5BB…` → Oswap GBYTE/USDC_2 pool `WQA2UDP5R5FTHBNA5QMKW63QKSEMJM3SG` (24h volume ~$1,013; live reserves from Oswap API); or Biconomy/CEX GBYTE.
- **Obyte → ETH:** swap extracted GBYTE → ETH_2 via Oswap `AGGZ…` (0.3% fee, split chunks), then Counterstake GBYTE/ETH export AA `H2SVLDNYWYI3ISCQYH5VSTOTQBJ7PZSU` to Ethereum (alt export ERC-20 GBYTE `0x31F69dE127C8A0fF10819C0955490a4Ae46Fcc2a`); ~1% assistant reward + ~20–30 min + Ethereum claim gas ~$0.03 at 0.086 gwei. Fallback: Biconomy GBYTE/USDT CEX or Oswap GBYTE/USDC_2 → USDC export. All-in funding + exit costs budgeted ~$5.37 on the max plan (see REPORT §2/§6); net repatriated value on 512-plot plan ≈ **$112.98**.

## Rollback / exit plan

- Governance `add support` / `commit` / plot buys only change AA state; if a trigger bounces, no state changes for that trigger and you can retry; your two purchased plots remain yours (pending/land) and can be put on sale or left for 1,000 CITY each (minus any loss vs 1,375 buy price).
- If a counter-vote beats your `randomness_aa` leader during the 3 days, you lose the challenge: cost at risk is the 2 plots' purchase price (~$19.82 worth of GBYTE) plus gas/bridge (~$2); no funds are locked in a contract beyond your own plots, and you can retry with more land or abandon. Worst-case loss ≈ $22–23.
- If governance passes but you stop mid-build: you still own pending/land plots and City AA can mint their 1,000 CITY_NEW face value via `leave` once allocated; sell into pool for partial recovery. Stop selling when pool GBYTE reserve falls below your gas/bridge buffer; do not hold unbacked CITY_NEW after the pool is drained.
