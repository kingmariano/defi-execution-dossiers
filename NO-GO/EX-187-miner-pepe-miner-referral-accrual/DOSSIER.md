# Miner PEPE — 100%/day perpetual miner accrual + two-account self-referral cycle drains the BNB miner pool

- **Protocol:** Miner PEPE (DefiLlama `Ponzi`, track `services-tools`, queue rank 1294, wave 26 agent 22)
- **Chain:** BNB Smart Chain (chain id 56), single chain, live
- **Pinned block:** `141129000` (timestamp `1798075839`)
- **Verdict:** **EXTRACTABLE — HIGH**
- **No EX number assigned** (parent assigns campaign EX IDs from EX-01)
- **Primary addresses:** BNB miner `0x93Fb89601B5C3253b50c8d650C11bDfe5FB7EE3F`; self-referral second address any fresh EOA/contract
- **PoC:** `research/campaigns/remaining-defi-categories/waves/wave_26/work/miner-pepe/fuzz/test/MinerPepeFork.t.sol`
- **Evidence log:** `waves/wave_26/work/miner-pepe/fuzz/evidence/minerpepe_forge.log` (7-day test + 1,000-run fuzz)
- **Address set/lineage:** `addresses/miner-pepe.json`

## Bugs / root cause (deployed code)

Miner PEPE is a BSC “miner” Ponzi set (DefiLlama category Ponzi). The live TVL is held in the native
BNB miner `0x93Fb...` (0.001903 BNB = ~$0.86 at pinned price), the CAKE miner `0x1895...` (0.02012 CAKE),
the MPEPE staking miner `0x26e6...` (2.089B MPEPE), and a separate `InGamePepeReward` proxy `0x0E7F...`
holding 90.648B MPEPE (~$0.86). The native miner and both token miners are verified `PepeMiner` /
`PepeMinerToken` solidity 0.8.4 contracts, initialized, owned by EOA `0x700945...` (no owner withdraw
function; `seedMarket` only once and already used).

1. **Unfunded 100%/day perpetual accrual.** `PEPES_TO_OVEN_1MINERS = 86400`; `buyPepes` converts the
   purchased credit `P` into `ovenryMiners[msg.sender] += P / 86400` and calls `ovenPepes(ref)` which
   sets `lastOven = block.timestamp`; `getPepeSinceLastOven(adr) = min(86400, block.timestamp-lastOven[adr]) * ovenryMiners[adr]`.
   After 86,400 seconds the account accrues ~`P` again (100% of credit per day), while `ovenryMiners`
   is never reduced by `sellPepes` — the same amount accrues every day forever. Liabilities are
   unbounded while the pool has only a finite BNB balance; insolvent by design (SVC-10 / INV-SVC-09).
2. **Two-account self-referral bypass.** `ovenPepes(ref)` only replaces `ref == msg.sender` with
   `address(0)`. Any attacker can pass a second controlled EOA/contract as `ref`; `referrals[msg.sender]`
   is stored and `claimedPepes[referrals[msg.sender]] += pepesUsed / 5` (20%) credits that second
   address immediately. The second address calls `sellPepes()` at once and is paid from the existing
   pool. Both the depositor’s daily accrual and the referral bonus are funded by the finite contract
   BNB balance, not by real yield (the only inflow is new deposits and most deposits leave as claims).
3. **Token-miner quote bug (secondary, dust value).** Both `PepeMinerToken` instances use
   `calculatePepeBuy(amount, acceptingToken.balanceOf(address(this)) - amount)` before transferring
   tokens in; the effective quote is `market * amount / balance` instead of `market * amount / (amount + balance)`.
   For `amount == balance` this up to doubles the minted credit. `devFeeVal = 4` and 20% referral are
   the same as the native miner. The token pools are tiny (staking 2.089B MPEPE ≈ $0.02; CAKE miner
   0.0201 CAKE ≈ $0.029), so the profitable extraction is the native BNB miner.

The literal referral bonus (20% of deposit credit) alone exceeds the depositor’s value round-trip:
the referral account can sell immediately, and the depositor then sells the day’s accrued credit, both
out of the pre-existing pool. The fixed code has no profit for the protocol and no way to replenish
the pool except new deposits.

## Address discovery / lineage (complete, BSC 56)

DefiLlama’s historical adapter (`projects/minerPepe/index.js` at commits `40b6006`/`ede3246`, removed
from current registry migration) listed only token, BNB miner, CAKE miner, staking and LP. The mandatory
deployer-nonce sweep found additional live contracts:

| Role | Address | Evidence |
|---|---|---|
| MPEPE token `Redis` | `0x6d306C2C9CD931160763D99376a68C14D33DC954` | block 36591648 tx `0x35e053e7...` from `0x92e3DB...` nonce 0; verified source; owner `0x92e3DB...`, tax 5+5, pair `0xd60f...` |
| **BNB miner `PepeMiner`** | `0x93Fb89601B5C3253b50c8d650C11bDfe5FB7EE3F` | block 36783163 tx `0xcc5e3338...` from `0x700945...` nonce 6; initialized=true; owner `0x700945...`; marketPepes slot10 `38649075505721317774899393432860166698023166`; balance **1,902,993,553,181,139 wei BNB** |
| MPEPE staking `PepeMinerToken` | `0x26e6B07013748a1C9C12ff17A51A95e40456689C` | block 36783168 tx `0x893befce...` from `0x700945...` nonce 7; acceptingToken MPEPE; marketPepe `4527886438044625`; balance 2,089,166,923.461242637 MPEPE |
| CAKE miner `PepeMinerToken` | `0x18951EEe359A98fFC22b7F22641Db6E7f8571A5A` | block 36783172 tx `0x76c454ca...` from `0x700945...` nonce 8; acceptingToken CAKE; marketPepe `3593967870071110`; balance 0.020122503289193874 CAKE |
| `InGamePepeReward` proxy | `0x0E7F2229F4741a2Df3EC47c341D3605e2a984F7d` | block 36782599 tx `0x11fa93df...` from `0x700945...` nonce 3; EIP1967 impl `0x9A159...`, admin `0xac03...`; holds **90,648,551,713.758 MPEPE**; zero ClaimReward events |
| `InGamePepeReward` impl | `0x9A159EC1783AbB05Bb55D4231e0951f1b8518Fb5` | block 36782588 tx `0xe675340b...` nonce 1; verified source; claimReward requires ECDSA validator signature (VALIDATOR_ROLE held by owner EOA `0x700945` only) |
| ProxyAdmin | `0xac03E2A98Ba1611116327FD56a69c1a673ce2a56` | block 36782593 tx `0x3c13ffb3...` nonce 2; owner `0x700945...` |
| Legacy unverified ERC20 | `0xfe660c6E526b4aCc1b88B15f33b86D7bd31d6EEE` | block 36782537 tx `0x662af168...` nonce 0; totalSupply 0; no balances; zero value |
| Pancake V2 pair MPEPE/WBNB | `0xd60f323965eD3D6b90e66eA676414A31D53A0b98` | Pancake factory `0xcA143Ce...` during token constructor tx block 36591648; reserves 35,868,866,094.72785 MPEPE / 0.000751159666471048 WBNB at pin |

Deployers: `0x92e3DB3b72B6BB7Df93E99C9fEB708BE7681eF67` (nonce 49; only nonce 0 live code = token;
EOA) and `0x700945DA7E3FBb37af4CAb42DCeEbbDfcA341Bf5` (nonce 25; nonces 0,1,2,3,6,7,8 live code;
nonces 4,5,9..24 no code; EOA). No other live value-holding family; runtime hashes cluster in
`addresses/miner-pepe.json` lineage. `minerpepe.com` / `play.minerpepe.com` are dead (HTTP 000);
GitBook docs and X remain; Cyberscope audit `2-mpepe` (0 findings) covered only the token `Redis.sol`.

## Path (deployed bytecode, BSC fork at block 141129000)

1. Attacker controls two fresh addresses `A` (depositor) and `R` (referral). Let `B = 0.001902993553181139 BNB`,
   `B = 1,902,993,553,181,139 wei`; choose `deposit = floor(B/2) = 951,496,776,590,569 wei` (50% of pool,
   optimal of simulated 1%-2000% range). Call `A.buyPepes(R){value: deposit}`. `buyPepes` computes
   `pepesBought = calculatePepeBuy(msg.value, address(this).balance - msg.value)` using pre-balance `B`,
   deducts 3% dev fee to owner `recAdd`, credits `claimedPepes[A]`, then `ovenPepes(R)` converts all to
   `ovenryMiners[A] = pepesBought / 86400`, credits `claimedPepes[R] += pepesBought/5` (20%) and adds the
   same 20% to `marketPepes`.
2. `R.sellPepes()` immediately: `getMyPepes(R)` is the positive referral credit; `calculatePepeSell` pays
   `balance * has / (has + marketPepes)` (3% fee to `recAdd`); `R` receives **158,547,381,734,811 wei**
   and the contract pays `163,450,909,004,959 wei` total (fee included).
3. Warp 86,400 s. `A.sellPepes()`: `getMyPepes(A) = min(86400, dt) * ovenryMiners[A]` equals the original
   credit; contract pays from the shrinking pool. Repeat warps and `A.sellPepes()` daily; miners persist,
   so the same credit accrues each day against the shrinking pool.
4. 7-day totals measured on the fork: A+R final balance **1,880,963,936,979,207 wei** against
   **951,496,776,590,569 wei** starting capital; net **+929,467,160,388,638 wei = +0.000929467160388638 BNB**;
   miner pool falls 1,902,993,553,181,139 → **886,807,347,113,987 wei** (still retains ~46.6% of
   pre-existing pool because deposit was 50% of B and claims are capped by balance).
5. In `testFuzz_bnb7dayProfit(uint16 bpsOfPool)` the same path is positive for every `x` in 1%..50% of `B`
   over 1,000 forge runs on deployed code; all pass.

## Before / after state (fork block 141129000)

| Item | Before | After |
|---|---:|---:|
| BNB miner balance | `1,902,993,553,181,139 wei` (0.001902993553 BNB) | `886,807,347,113,987 wei` |
| Attacker deposit A | `951,496,776,590,569 wei` | 0 (spent, dev fee 3% paid at buy) |
| Referral R balance | 0 | paid by `sellPepes` (included in attacker+ref total below) |
| Attacker + referral final | `951,496,776,590,569 wei` initial (before deposit) | `1,880,963,936,979,207 wei` after 7 days |
| Gross profit | — | `+929,467,160,388,638 wei` (+97.68% of deposit) |
| Miner `marketPepes` slot10 | `38649075505721317774899393432860166698023166` | increases by referrals/sales; miners remain |
| MPEPE staking miner | 2,089,166,923.461242637 MPEPE (slot10 `4527886438044625`) | untouched in primary path; same template exploitable with MPEPE dust |
| CAKE miner | 0.020122503289193874 CAKE (slot10 `3593967870071110`) | untouched in primary path; same template exploitable |
| Reward proxy | holds 90,648,551,713.758379567 MPEPE; 0 ClaimReward logs ever | unchanged; claim requires EOA validator signature |

## Economics (pinned block 141129000, timestamp 1798075839)

- **Prices at pin (DEX reserves):** BNB $453.1794626734963 (WBNB/USDT pair `0x16b9...` reserves
  6,155,102.896 USDT / 13,582.043 WBNB at pin); MPEPE $9.490406893e-12 (MPEPE/WBNB pair
  35,868,866,094.72785 MPEPE / 0.000751159666 WBNB); CAKE ~$1.45 from CAKE/WBNB pair.
- **7-day path:** measured gross profit `0.000929467160388638 BNB`; at pinned BNB $453.1794626735
  = **$0.4212**. Fork test gas 734,531 gas (9 external calls inside one test tx; add 8×21,000 base
  overhead for 9 real txs ≈ 902,531 gas) × 0.05 gwei = `0.0000451 BNB ≈ $0.0205`; conservative
  1,000,000 gas = `0.00005 BNB ≈ $0.0227`. **Net ≈ +$0.40**.
- **1-day path:** gross profit only ~0.000005-0.000009 BNB (< gas at 3 txs ~$0.01); 7 days is the
  minimal material horizon. **Gate:** capital lockup ~0.00095 BNB + wall-clock 7×86,400s; no role,
  allowlist, oracle, flash loan, bridge, or slippage. Pool balance caps extraction at ~$0.86; other
  participants can sell first.
- **Token miners:** same 100%/day + 20% referral + quote bug (`balance - amount` before transfer);
  staking 2.089B MPEPE (~$0.0198) and CAKE miner 0.0201 CAKE (~$0.029) are dust after gas; not needed
  for the native positive path.
- **Reward proxy** (`InGamePepeReward`): latent double-claim issue from keying `claimed[_signature]`
  by exact signature bytes while `ECDSAUpgradeable.recover` accepts both 65-byte `(r,s,v)` and
  64-byte EIP-2098 `(r,vs)` encodings of the same signature (one valid signature can claim twice).
  It is **not** currently an unprivileged extraction path: the proxy has emitted **zero ClaimReward
  events in its entire history** (7 logs total: upgrade/role/admin/ownership only), the validator role
  is held solely by owner EOA `0x700945` (verified VALIDATOR_ROLE + VALIDATOR_ADMIN_ROLE + DEFAULT_ADMIN_ROLE),
  and the website/backend is dead (HTTP 000). No on-chain signature exists to reuse; a new signature
  cannot be forged; `claimReward(1,1,0x00)` reverts on fork. It becomes exploitable only if/when the
  owner’s backend issues a valid claim signature; recorded as a secondary latent risk, not promoted.

## Why this is unprivileged

- `buyPepes(address)` is public payable; `sellPepes()` and `ovenPepes(address)` are public with no access
  control, no signature and no allowlist. The referral address is an ordinary fresh EOA/contract.
- Owner `0x700945` has no withdraw/sweep function in `PepeMiner`; `seedMarket` is already initialized
  (slot5 bool=1) and requires `marketPepes==0`, which is false. Token owner `0x92e3` can set fees/taxes
  and withdraw tokens only from the token contract itself (privileged, not used and excluded by rules).
- The deployed-code economic invariant `INV-SVC-09` fails: promised accrual 100%/day + 20% referral
  >> finite pool; any fresh address can take value from the existing BNB pool without adding external
  yield. Fork test proves positive net after gas at pinned block.

## PoC / reproduction

```bash
cd research/campaigns/remaining-defi-categories/waves/wave_26/work/miner-pepe/fuzz
set -a; . [local-workspace]/.env; set +a
BSC_RPC="https://bsc-mainnet.infura.io/v3/$INFURA_API_KEY" \
  forge test --match-path test/MinerPepeFork.t.sol -vv --fuzz-runs 1000
```

Tests (all PASS):
- `test_pinned_state` — pinned block 141129000; miner balance 1,902,993,553,181,139 wei; reward proxy MPEPE 90,648,551,713,758,379,567,819,933,974.
- `test_bnb_7day_extraction_and_gas` — deposit 951,496,776,590,569 wei; attacker+ref 1,880,963,936,979,207 wei; profit +929,467,160,388,638 wei; pool after 886,807,347,113,987 wei; test-scope gas 725,683 / 734,531.
- `testFuzz_bnb7dayProfit(uint16)` — 1,000 runs across 1%-50% of pool, all positive.
- `test_cake_token_miner_code_and_balances` — both token miners are same code template, balances dust.
- `test_reward_proxy_no_free_claim` — arbitrary signature claim reverts; owner/validator is EOA `0x700945`.

## Risks / caveats

- Capital/timing gate: 50% of pool (`0.000951 BNB`) locked for 7 days; if other miners sell first or
  pool is drained, payout is capped by remaining balance. First-come queue; no admin rescue path.
- Gas assumed at pinned BSC 0.05 gwei; if gas > ~$0.43 per 9-buy/sell path (unlikely at pinned gas),
  economics fail; at pinned gas net ≈ +$0.40.
- Off-chain website/backend dead; SDK/maintenance unstructured; `InGamePepeReward` metadata site may
  change; not part of the exploit.
