# EX-283 JVault self-referral — broadcast package (GO, maturity_gated; TON)

**Verdict: GO / `maturity_gated`.** Live state at masterchain seqno **115,081,690** (root hash
`7499ff77…b84abb`, 2026-12-30T01:48:38Z): JVault pool 256 **SEN**
`EQBrVXHv6utS_Of5gIvSl-8RRXF_CXc052Bx61RbP9SSTVCd` has no on-chain `referrer != staker` check.
The live pool code hash is **`272fb30783d3d916c9934543b9e0454b8c66c766908fb863b97b9ea769d8b629`**
(admin SET_CODE updates at 2026-12-29 04:01/14:48Z after the dossier's `d97ee5…` pin); a sandbox
test against the **live code BOC** still accepts self-referral and reproduces the exact double-dip
(3/3 PASS, `denom=140800, honestGot=22726, attackerTotal=27271, noRef=25000`). The exploit adds
20% weight (`revenue_share=2000 bps`) to the attacker's stake and dilutes all other stakers.

**Economics and caveat:** the pool currently has `tvl=153.0125 SEN` (~$35) against a live reward
stream of **833.069 SEN remaining** at 16.341 SEN/day until **2027-02-19T01:17:00Z**. Executing
the self-referral stake with **W=65 SEN** costs ~24.80 TON (~$16.83) and produces ~281.43 SEN
rewards + 58.5 SEN principal return on instant unstake, exiting to ~90.52 TON → **gross $44.59,
net ~$43.59 after a conservative $1.00 gas/bridge budget**. The **exploit-attributable incremental**
(self-ref vs honest stake at same W) is only ~$3.90 gross / ~$2.90 net; the GO relies on the total
live permissionless stream path (documented in REPORT.md §0/§10). **The real exit pool (STON.fi
SEN/TON) is shallow:** 221.18 TON / 646.48 SEN, 0.30% fee, 24h volume ~$8.27. Enter small, exit at
minority of pool; max total plan W=484 gives ~$70 net but capital ~$449 and more slippage.

## Prerequisites (required before staking)
1. **Referrer wallet initialized.** The JVault ReferrerWallet SET_DATA payload is co-signed by JVault's
   backend for any connected wallet; use https://jvault.xyz/staking/v2/profile → **Deploy referrer
   wallet** for the owner address you will stake from (~0.1 TON gas, sends 0.05 TON to factory).
   The script derives the deterministic referrer wallet address and aborts if it is not active with
   `revenue_share=2000 bps` (`get_storage_data` stack[1]=0x7d0). Without it the referral is silently
   ignored (per JVault docs). This off-chain co-sign is the main externality (confidence MEDIUM).
2. **TON gas + capital.** Fund the owner wallet with ~0.5 TON gas plus ~26 TON for 65 SEN + buffer.
   Bridge route from ETH treasury: Ethereum USDT → **USDT0/TENET Legacy Mesh** (0.03% + LayerZero
   messaging gas, ~4 min; usdt0.to/transfer source=ethereum destination=ton token=usdt0) → TON native
   USDT (`EQCxE6mUtQJKFnGfaROTKOt1lZbDiiX1kCixRv7Nw2Id_sDs`), then swap USDT→TON on STON.fi
   `EQCGScrZe1xbyWqWDvdI6mzP-GAcAWFv6ZXuaJOuSqemxku4` (1.78M USDT / 2.64M TON, 0.10% fee). Fallback:
   CEX USDT/TON withdrawal (memo required) — the official TON Bridge is retired/closed (Sep 1 2026).
3. **SEN acquisition.** Script requires the owner's SEN jetton wallet to hold 65 SEN. Buy on
   STON.fi pool `EQC5nAIZ8ymDEwITWbdEB8P4aLMAZugbnI9i_YZg7opOA7dk` (TON/SEN, reserves 221.18 TON /
   646.48 SEN, 0.30% total fee; buying 65 SEN costs ~24.80 TON incl. 0.3% fee/impact). Use the
   STON.fi UI/router with minOut protection; do not buy through a public price without slippage cap.

## Addresses (TON mainnet; explorers https://tonviewer.com / https://tonscan.org)
- Pool 256 SEN: `EQBrVXHv6utS_Of5gIvSl-8RRXF_CXc052Bx61RbP9SSTVCd` (live code hash `272fb30783d3d916c9934543b9e0454b8c66c766908fb863b97b9ea769d8b629`; storage `version=17`, `tvl=tvl_with_multipliers=153.0125 SEN`, min 1 SEN, max 100,000 SEN, lock period 2,592,000 s = 30d at 1x, deposit commission 0 bp, instant-unstake commission 1,000 bp = 10%, `unstake_fee=0.3 TON`, rewards commission 200 bp, whitelist none)
- Factory/admin: `EQAYS3AO2NaFr5-wl1CU8QMiCxrP0OEXYn82iqnuST9FKo9I`; creator `EQB0GnRMM7RIisRCgkhCK7MnYaZubZv64ZvVa7jgM6ZUUEBA`
- SEN minter: `EQA7MUqI2jT7y9_SiVJu3IMFmsMme0zLojFxLET3CzOqXzaA`; pool reward jetton wallet: `EQDBMypC7KEXJTiNAYjEEEd0z_BNoLCcHEC6is0JaXGuyjSF` (balance 1,623.600735 SEN ≥ remaining 833.069)
- ReferrerWallet code hash: `0f79b3d9731534f59b2e4a8845ccdc60653de25b2b3e7539c99864ef982bf59e`; fixture initialized wallet `EQCoKuGCu6bh8AK1l67iGxqQhDrxplzycWK6cEZHjxkq1ghE` (owner `EQCovSj8…`, share 2000 bps)
- STON.fi SEN/TON pool: `EQC5nAIZ8ymDEwITWbdEB8P4aLMAZugbnI9i_YZg7opOA7dk`; STON.fi USDT/TON pool: `EQCGScrZe1xbyWqWDvdI6mzP-GAcAWFv6ZXuaJOuSqemxku4`
- USDT on TON: `EQCxE6mUtQJKFnGfaROTKOt1lZbDiiX1kCixRv7Nw2Id_sDs`; USDT0 Ethereum OFT adapter docs: `0x6C96dE32CEa08842dcc4058c14d3aaAD7Fa41dee` (Ethereum chain 1; verify on usdt0.to before use)

## Files
- `run.sh` — installs `@ton/ton`/`@ton/core` into `/tmp/ex283-ton-deps` (outside report), runs dry-run preflight by default.
- `submit.sh` — refuses unless `CONFIRM_BROADCAST=YES_I_UNDERSTAND_EX283_GO`, `TON_MNEMONIC`, and `PHASE=stake|claim|unstake` are set; then invokes `run.sh`.
- `ton_script/execute.ts` — read-only preflight/plan + optional guarded broadcast for phases **stake** (SEN jetton transfer to pool with `STAKE_JETTONS(lock_period=2592000, referrer=owner)`), **claim** (stake wallet `CLAIM_REWARDS` + referrer wallet `CLAIM_REWARDS` for pool 256), **unstake** (instant `UNSTAKE_JETTONS force=true` paying 10% + 0.3 TON). No keys printed; reads `TON_MNEMONIC` only in broadcast branch. Uses `TON_RPC_URL` for broadcast (set keyed/private endpoint if public is rate-limited) and `TON_HTTP_URL` for read-only preflight (default `https://toncenter.com/api/v3`).
- `ton_script/wrappers/` — minimal `@ton/core` contract wrappers copied from the dossier harness (StakingPool, StakeWallet, ReferrerWallet, JettonWallet, constants).
- `ton_script/referrer_code.b64` — live ReferrerWallet code BOC (hash 0f79…) to derive the user's deterministic referrer wallet address.
- `ton_script/package.json`, `tsconfig.json`; `plan.json` — machine-readable plan, addresses, expected output, abort/stop conditions.

## Exact commands
```bash
cd execution-campaign/reports/EX-283-jvault-self-referral/broadcast
bash run.sh                                  # DRY-RUN reference-free preflight (no signing, no sends)
# optional precise owner planning:
# TON_OWNER_ADDRESS="<your TON address>" bash run.sh
# Broadcast phases after deploying referrer wallet + funding + buying SEN:
# export TON_MNEMONIC="<24 words from your own env/secret store>"   # never echo/commit
# CONFIRM_BROADCAST=YES_I_UNDERSTAND_EX283_GO PHASE=stake   bash submit.sh
# (wait; claim periodically or at stream end 2027-02-19T01:17:00Z)
# CONFIRM_BROADCAST=YES_I_UNDERSTAND_EX283_GO PHASE=claim   bash submit.sh
# CONFIRM_BROADCAST=YES_I_UNDERSTAND_EX283_GO PHASE=unstake bash submit.sh   # instant 10% + 0.3 TON
```
Env names only: `TON_MNEMONIC`, `TON_OWNER_ADDRESS`, `TON_HTTP_URL`, `TON_RPC_URL`, `CONFIRM_BROADCAST`, `PHASE`, `STAKE_SEN`, `EX283_DEPS_DIR`. Never put keys/mnemonics/API keys in files or commands saved in logs.

## Expected dry-run output (abridged; exact values at fresh pin)
`pool=EQBrVXHv... codeHash=272fb307... version=17 tvl=153.0125 SEN ...`
`streams=1/1 rewardWallet=1623.600735 SEN remaining=833.069114 SEN speed=16.34113017/day end=2027-02-19T01:17:00.000Z remainingDays=50.9780`
`STON.fi pool=EQC5nAI... reserves TON=221.178639788 SEN=646.477602409 spot=0.342129 TON/SEN fee=0.30%`
`PLAN: stake W=65 SEN ... cost~24.799 TON (~$16.83); expected total rewards~281.43 SEN; instant unstake 58.50 SEN; exit~90.521 TON; gross~$44.59; net after conservative $1.00 gas/bridge~$43.59; ... maturity=2027-02-19T01:17:00.000Z`
`DRY_RUN COMPLETE: no transaction signed/sent...`

## Abort conditions
- Pool code hash != `272fb307…d8b629`; pool id != 256; version != 17; whitelist present; rewards_commission != 200; stream inactive/ended/remaining changed materially; reward wallet balance < remaining stream.
- STON.fi SEN reserve/spot changed materially (recompute expected output; abort if exit < cost or `< $5` net); pool tvl/weight materially higher (dilution lowers share; abort if projected net < $5).
- Referrer wallet not active or `revenue_share != 2000`; no `PHASE`; missing `TON_MNEMONIC`/confirmation; insufficient SEN/TON balance; RPC/HTTP error.
- Treat owner/admin code-change risk as high: pool admin/factory can `SET_CODE` (two upgrades occurred Dec 29); re-run preflight immediately before each phase and abort on any hash change.

## Private mempool / ordering
TON has no public EVM-style pending-tx mempool/bundler or Flashbots/MEV-Blocker private relay. Messages go to validators via the RPC/own node; use a direct/dedicated RPC or own lite server (`TON_RPC_URL`), avoid public RPC broadcast, and split/claim with generous gas. Copycat risk: a competitor observing the stake can stake their own SEN and dilute stream share (pool TVL is only 153 SEN); the stake is not secret-critical (no theft of principal), but execute early in the stream and monitor `tvl_with_multipliers`; private ordering is limited on TON, so keep position small and check preflight immediately before sending. Claim/unstake are owner-authorized by the stake wallet (only owner wallet can send messages), so copycats cannot steal your stake wallet rewards.

## Exit / rollback plan
- **Recommended at stream end:** `PHASE=claim` for stake wallet + referrer wallet (SEN rewards to owner wallet), then `PHASE=unstake` force=true (returns 0.9×principal immediately; 0.3 TON fee), then sell all SEN on STON.fi `EQC5n…` (TON out, use minOut) → keep ~0.5 TON gas → swap rest TON→USDT on STON.fi USDT/TON `EQCGScrZe…` → bridge USDT TON→Ethereum via USDT0/TENET Legacy Mesh (0.03% + LayerZero gas, ~4 min) → optionally Uniswap V3 USDT→ETH. Fallback: CEX TON/USDT withdrawal (memo mandatory).
- **Regular unstake alternative:** request unstake at stream end, wait 30 days (`UNSTAKE_REQUEST` then `UNSTAKE_JETTONS force=false` after maturity) to keep full principal instead of 10% penalty; script currently implements instant force unstake. If you change your mind before maturity, stake wallet supports `CANCEL_UNSTAKE_REQUEST` (not scripted) while request is pending.
- **If stake lands but claim/unstake fails:** retry at next block; funds remain in initialized stake wallet; `UNSTAKE_JETTONS force=true` recovers 90% principal at any time; no admin action required. If pool code changes/fixes referral, existing stake/rewards still recoverable; referral rewards already accrued in referrer wallet can be claimed.
