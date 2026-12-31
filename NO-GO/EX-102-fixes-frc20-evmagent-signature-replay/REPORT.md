# EX-102 — Fixes frc20 (Fixes World) — Flow Cadence

**Verdict:** NO-GO · **Category:** no_go
**Confidence:** HIGH · **State checked at:** 2026-12-24T20:04:17Z / Flow sealed height **175446548** (block id `7bdc18a5…7aeac54`)
**Dossier:** `extractables/executable_now/EX-102-fixes-frc20-evmagent-signature-replay.md` · **Broadcast package:** `broadcast/`

## 0. TL;DR

- **Bug is real, live and reproducible:** `EVMAgent.Agency.verifyAndBorrowEntrustedAccount` verifies a secp256k1 Ethereum-signed message that has no nonce/expiry/action binding, and returns the full unrestricted `auth(Storage, Contracts, Keys, Inbox, Capabilities) &Account` of the entrusted account after charging a 0.01 FLOW agency fee. The public creation signature of `0xb863a5c15d583baa` still verifies under deployed `ETHUtils` at sealed height 175446548; a fresh Flow fork test at that height drains **40.00000000 -> 0.00000000 FLOW** and the attacker gains **39.99000000 FLOW** (`fork_fresh.log`, PASS).
- **Fresh live state matches dossier sealed height 175307534:** 38 contract code hashes unchanged; 102 child accounts with counts 25 FT / 26 Market / 1 Staking / 11 EVMAgency / **37 EVMEntrustedAccount** / 2 GameWorld; entrusted total **50.77020056 FLOW**; 5 accounts hold >0.01 FLOW (the rest hold exactly 0.01 FLOW consumed by the agency fee). TVL `FixesTVL.getAllTreasuryFlowValue()=63,104.24455727 FLOW`; `fixes` token meta/pool/benchmark unchanged; all 4 live Flow-EVM COA native balances are **0 wei**.
- **Decisive economics — profit < $5 by >7×:** maximum attacker-net FLOW across all 37 accounts = 50.77020056 − 37×0.01 = **50.40020056 FLOW** = **$0.6520** at live FLOW **$0.0129356796**; plus 8,000 `fixes` FRC20 tokens valued at the pro-rata benchmark 0.00020408 FLOW/token = 1.63264 FLOW ($0.0211; not a firm bid/order book, conservative exit value $0). Total max gross **$0.6731**; victim-only PoC gross **$0.5173**. Flow tx fees are negligible (<$0.000002) but ETH↔Flow funding/exit friction ($15.38 live Relay quote minimum for 0.01 ETH) exceeds all extractable value. `expected_profit_now_usd=0.67`, `max_profit_usd=0.67`, **NO-GO**.
- **No gate / no lock:** signature has no freshness or nonce check; creation signature is permanently public; atomic single Flow tx; no principal or flashloan required (`flashloan_feasible=false`, fee 0). `loopable=false`: each account can be drained once and becomes 0; 5 profitable accounts require their own public signatures; no repeat. `maturity_days=0`.
- **Why NO-GO:** authentic but economically dust (total $0.673 << $5); cross-chain funding/exit minimum $15.38 sample exceeds it; fixes token exit illiquid/not firm; only victim $0.52. What would change the verdict: entrusted accounts holding ≥$5 (≈387 FLOW at live price, or ≥$5 of a liquid token) or a liquid exit for the token holdings; none exists live.

## 1. Dossier re-derivation against live state

**Pins / raw reads:** fresh Flow mainnet sealed height **175446548**, block id `7bdc18a5747c652fcb9eeda0c7ef669740b5646162fbf987ebda482a87aeac54`, timestamp `2026-12-24T20:04:17.998Z` (block header saved in `evidence/flow_live_state.json`). Dossier used sealed 175307534 / fork 175300000. Raw reads saved in `evidence/flow_live_state.json`, `evidence/flow_account_d2abb_contracts.json`, `evidence/flow_evm_coa_reads.json`.

- **Account/contracts unchanged:** mainnet account `0xd2abb5dbf5e08666` has **38 contracts**; SHA-256 of every contract code at height 175446548 matches `research/.../account_contract_hashes.json` (0 mismatches). Key hashes: `EVMAgent` `cb735101f6637759522ad4647cd59dcdaee6d0edea37882c091aadeb9969b9e6` (35,618 B), `ETHUtils` `58018c86e40694ca7b2d08e2c2c92d7a7d8e1f732f3e8dfbaeadcd33f50dcc64` (1,495 B), `FRC20AccountsPool` `d91ff9a7…48f3` etc. Account balance 146.86115271 FLOW.
- **Child accounts / value:** `FRC20AccountsPool` mappings at H: **25 FungibleToken, 26 Market, 1 Staking, 11 EVMAgency, 37 EVMEntrustedAccount, 2 GameWorld** (102 total). All 37 entrusted account addresses and live FLOW balances match dossier exactly; total **50.77020056 FLOW**. Accounts >0.01 FLOW: `0xb863a5c15d583baa` 40.0, `0xf516e21d1a6a2d7c` 9.0, `0xcd581a3b7062db97` 0.99 (+4000 fixes), `0x35aa33f3e8ae9c33` 0.32500056, `0xc89b47af254e5a94` 0.1352 (+4000 fixes). All other 32 entrusted accounts hold exactly 0.01000000 FLOW (fee consumes it, net 0). Only those 8,000 `fixes` FRC20 tokens exist among entrusted accounts.
- **Deployed bug path live:** `EVMAgent.verifyAndBorrowEntrustedAccount(methodFingerprint, params, hexPublicKey, hexSignature, timestamp)` builds `op=<fingerprint>,params=<joined>,address=<evmAddress>,timestamp=<ts>` and calls `ETHUtils.verifySignature`; it then looks up `agency.getAccountKey(evmAddress)` -> `Fixes:72b3407c-9bef-4246-84d6-876bcf3062fc`, `FRC20AccountsPool.getEntrustedAccountAddress(key) == 0xb863a5c15d583baa`, borrows the auth account, charges 0.01 FLOW fee, and returns full auth reference. No nonce/expiry/capability binding; replay confirmed.
- **Live signature verification:** on-chain script at H using deployed `ETHUtils` returns `evmAddress=0xee488214a27c7eeb952833f443b1b2ce0e16f3c4`, message `op=create-entrusted-account-by-social(String|String),params=Fixes|72b3407c-9bef-4246-84d6-876bcf3062fc,address=0xee488214a27c7eeb952833f443b1b2ce0e16f3c4,timestamp=1723462999885`, **valid=true**, mutated message **valid=false**. Preflight via Flow CLI also shows `signatureValid=true`, `accountKey=Fixes:72b3407c-…`, `poolMappedToVictim=true`, `agencyManagedSocial=true`, `entrustedBalanceFLOW=40.0`, `expectedAttackerReceivableFLOW=39.99`.
- **Fork proof at fresh height 175446548:** `flow-cli test poc_evm_replay_fresh_test.cdc` PASS (`evidence/fork_fresh.log`): before entrusted 40.0 / attacker 0.001; after entrusted 0.0 / attacker **39.991**; tx status succeeded. This independently reproduces dossier PoC at the fresh pin.
- **Token/TVL live:** `FixesTVL.getAllTreasuryFlowValue() = 63,104.24455727 FLOW` (same as dossier). `fixes` token: max 1,000,000,000; supplied 1,000,000,000; burned 790,743,759.50835042; burnable true; pool 42,706.66767089 FLOW; benchmark 0.00020408 FLOW/token; holders 1,801; platform treasury 115.26488722 FLOW.
- **Flow EVM COAs:** 4 entrusted accounts expose `/public/evm` `CadenceOwnedAccount` capabilities (`0x…02af265837f26b42b1`, `0x…02efc8f65ad1006f40`, `0x…02b9b19b3926d44c16`, `0x…0248f44f14e064e203`); at Flow EVM chain id **747** (`0x2eb`) block 89,492,991 all 4 native balances = **0 wei** (nonce 1, code present). Other 33 have no capability (or no COA); ERC-20 holdings of COAs not enumerated (UNVERIFIED).
- **Historical creation tx:** Flow REST returning tx `613ff8f7…` now 404 (tx history window); the same bytes/signature are verified live through deployed `ETHUtils` and the account/EVMAgent contract hashes are unchanged, so the replay premise is independently proven on live state. Dossier's saved creation tx/event evidence remains consistent.

### Difference table

| Dossier claim | Live observation at sealed 175446548 / EVM block 89442991 | Difference / correction |
|---|---|---|
| Sealed 175307534; 38 contracts; 102 child accounts (25/26/1/11/37/2) | Same 38 hashes unchanged; same 102 child accounts counts | No state change over 139,014 blocks (~1.6 d) |
| Entrusted 37 accounts total 50.77020056 FLOW; PoC account 40 FLOW; attacker 39.991 | Exact same 37 addresses/balances 50.77020056 FLOW; fork at new height drains 40 -> attacker 39.991 | Confirmed; live identity |
| 8,000 fixes FRC20 (2×4000) among entrusted | `0xcd58…` 4000 + `0xc89b…` 4000 fixes; no other FRC20 balances | Confirmed |
| fixes benchmark 0.00020408 FLOW/token; pool 42706.66767089; TVL 63104.24455727 | Same exact values | Confirmed |
| EVM COA native balances 0 at read | 4 live COA addresses all 0 wei at Flow EVM block 89442991; ERC20 token holdings not enumerated | Native confirmed; token holdings UNVERIFIED residual upside unknown |
| FLOW price $0.01158 (2026-12-23) | Live **$0.0129356796** (DefiLlama timestamp 1798144257; ETH $1537.5111) | +11.7% price; total gross $0.6068 -> **$0.6731**, still <<$5 |
| Dossier: "profit $0.4631 single / total $0.6068" | Live gross single $0.5173; total max $0.6731; net after optional funding/exit ≤$0 on ETH treasury | Price and fees updated; decisive blocker unchanged |
| Creation tx `613ff8f7…` publicly readable | tx 404 via REST at pin (retention), but live ETHUtils verifies the signature true & agency/pool mapping true; contract hashes unchanged | Not a contradiction; historical tx bytes not re-fetched (UNVERIFIED) |
| Secondary FRC20 burnable bypass ~18.8 FLOW total ($0.22) | Not re-executed at fresh pin; independent secondary finding | Excluded from EX-102 replay economics; even $0.24 is <$5 |

**Bug still present/reachable?** Yes: deployed `ETHUtils` verifies signature, `EVMAgent`/accounts pool mapping live, victim account holds 40 FLOW, fork tx succeeds at fresh sealed height.

## 2. Cross-chain funding and repatriation (ETH treasury)

- **ETH → Flow (Cadence, FLOW gas + account funding):** live Relay quote (`evidence/relay_eth_to_flow_evm_quote.json`, read-only dummy user) on chain 1→**747 Flow EVM**: **0.01 ETH ($15.3776) → 1,175.936433885018974317 FLOW ($15.2027)**, `totalImpact -1.14%`, min output 1,152.417705207318594830 FLOW, estimate ~1 s, deposit contract `0x4cd00e387622c35bddb9b4c962c136462338bc31`. Relay chain list includes `747 flow-evm` (Flow EVM RPC `eth_chainId=0x2eb=747`). To move native FLOW from Flow EVM → Flow Cadence use the **Flow Cross-VM Bridge** (Cadence bridge contract `0x1e4aa0b87d10b141`; EVM side factory `0x1c6dea788ee774cf15bcd3d7a07ede892ef0be40`; escrow COA `0x00000000000000000000000249250a5c27ecab3b`; FLOW bridging uses `EVMAddress` deposit/withdraw), or acquire/flows via CEX (Binance/Coinbase/Kraken FLOW withdrawal, min/fee UNVERIFIED). Funding gas token FLOW is thus possible but practical quote minimum ($15.38) exceeds total extractable value ($0.65).
- **Flow Cadence → ETH (repatriate FLOW):** exit FLOW Cadence→Flow EVM via Cross-VM Bridge, then **Relay Flow EVM (747) → Ethereum (1)**; Relay chains endpoint confirms route support (`747 flow-evm, depositEnabled=true, disabled=false`), but the exact 50-FLOW quote request was **ratelimited without API key** (UNVERIFIED live output/min/fee; first quote for 0.01 ETH Flow EVM direction showed ~1.14% impact). Fallbacks: Flow Bridge (bridge.flow.com / Superbridge Flow EVM↔Ethereum), Stargate (LayerZero; supports USDC/USDT/ETH between Flow and Ethereum/Base/Arbitrum/BNB, not native FLOW directly), CEX FLOW deposit (min/fee UNVERIFIED).
- **Net repatriated value:** maximum attacker-net FLOW 50.40020056 = **$0.6520**; + fixes benchmark **$0.0211** = **$0.6731** before exit friction. After feeding ETH→Flow (live 0.01 ETH=$15.38 minimum sample) and sending 50 FLOW back, the round trip costs far more than the $0.65 asset; net to ETH treasury is **≤ $0 / uneconomic**. On-Flow realizable value = $0.652 if a pre-existing funded Flow account is used; fixes token realizable value = $0 (no firm bid; benchmark pro-rata only).

## 3. Private mempool / front-running

- **Non-EVM Cadence Flow has no private mempool / Flashbots-style relay.** The exploit runs on Flow Cadence (`EVMAgent`, `FRC20AccountsPool`); Flow EVM's existence does not apply. Mitigation: submit directly to a Flow access node or own node (`flow transactions send` via configured mainnet host), keep the transaction atomic (signature verify + fee + withdraw + deposit all in one tx), use low compute limit and execute promptly after preflight; no public searcher-mempool equivalent, but the access node/consensus proposer sees the tx before inclusion.
- **Copycat/front-run analysis:** the creation signature/public key/timestamp are permanently public; anyone can build the same `replay_entrusted.cdc` transaction for victim `0xb863a5…` and race to drain its 40 FLOW. Because the transaction is atomic, no intermediate state can be sandwiched; the race is first-included-tx wins. Since the account balance is only 40 FLOW ($0.52), rational MEV competition is minimal, but worst-case if a copycat wins or tx fails after funding a Flow account = funding/account setup cost (e.g. 0.01 ETH ~$15.38 quote / small FLOW account reserve) and tx fee, with zero upside; the attacker's private key is never exposed by the exploit. Mitigation: preflight, direct node, immediate submission / small dedicated payer account; no private relay exists.

## 4. Flashloan feasibility

| Hypothesis | Provider / interface / asset / amount / fee / repayment | Result |
|---|---|---|
| 1. Atomic flashloan of required asset | No principal is required: victim FLOW is in `0xb863a5c15d583baa`; attacker only needs a Flow account payer with tiny FLOW for tx fee/compute (~<0.0001 FLOW = <$0.000002; account min reserve ~0.001 FLOW); Flow Cadence has no EVM flashloan provider for Cadence FLOW, and borrowing is unnecessary | **Flashloan unnecessary** — capital is dust (<$0.01 on Flow); even if atomic Flow tx, no loan required; `flashloan_feasible=false`, fee $0. |
| 2. Acquisition-only flashloan | No token acquisition: `verifyAndBorrowEntrustedAccount` returns auth account; victim FLOW withdrawn directly. No same-tx buy/sell | **Not applicable / unnecessary** |
| 3. LP/receipt/PT token | No LP/receipt/PT token exists for entrusted accounts; `EntrustedStatus`/COA are internal resources not transferable | **Not applicable** |
| 4. Flashloan + collateralized loop | No loop: each of 5 accounts with balance >0.01 FLOW can be drained once; after drain balance 0 and 0.01 fee consumes the 32 dust accounts; total capped 50.4002 FLOW. No leverage changes this | **Not applicable; loopable=false** |
| 5. Cross-chain / non-atomic | Single atomic Flow tx; no non-atomic funding needed except getting FLOW into a payer account (Relay/CEX/Cadence bridge) | Not needed; min capital on Flow ~0.02 FLOW (<$0.01) if account exists; practical cross-chain funding $15.38 live quote |
| **Final determination** | — | **Unnecessary (capital is dust)**; flashloan unavailable/irrelevant on Cadence; fee $0; profit capped $0.673 total. |

## 5. Minimum capital and loopability

- **Minimum capital:** using an existing funded Flow account, attacker needs only a payer with ~0.001 FLOW storage minimum + tiny transaction fee (~0.0001 FLOW) = **~$0.00002–$0.0001**; even creating/funding from scratch via Relay live quote minimum sample **0.01 ETH = $15.38** gives 1,175.94 FLOW (much more than needed) — min capital ≤$15.38 practical, fits **$500**. But profit $0.673 < $5; capital is not the blocker.
- **Loopability:** **false, loops=0.** Each call borrows one entrusted account determined by its `accountKey` from the public creation signature and returns its auth account; after withdrawal the victim balance is 0 and the 0.01 FLOW fee consumes any remaining 0.01 dust account (net 0). 5 accounts hold >0.01 FLOW and can each be drained once if their individual public creation signatures are obtained (only victim signature in PoC; total upper bound still 50.4002 FLOW). No repeat, no decay loop, no compounding. Binding constraint is **profit < $5 / tiny total value**, plus cross-chain friction; stop condition is all >0.01 accounts drained (5 tx).

## 6. Maximum profit and siblings

- **Maximum current extraction (verified live):** 37 entrusted accounts total 50.77020056 FLOW; attacker net after 0.01 FLOW fee per profitable account (5 accounts) = **50.40020056 FLOW** = **$0.6520** at $0.0129356796/FLOW. victim-only PoC = 39.99 FLOW = **$0.5173**. 8,000 `fixes` FRC20 tokens at pro-rata benchmark 0.00020408 FLOW/token = 1.63264 FLOW = **$0.0211** (benchmark is token treasury pool / total existing, not an order book; no firm bid verified, conservative exit $0). **Total max gross $0.6731; net to ETH treasury ≤$0 / negative after funding/exit fees.** No flashloan fee.
- **Caps:** only EVMEntrustedAccount children are reachable via `verifyAndBorrowEntrustedAccount`; 50.7702 FLOW in 37 accounts is the hard cap (50.4002 after fees). Treasury pools (59,202 FLOW), platform treasury (115 FLOW), staking reward (~3,218 FLOW), lottery jackpot (~683 FLOW), EVMAgency balances (~12 FLOW), GameWorld accounts (~2 FLOW) are not reachable via this signature replay; public/social creation signatures cannot borrow them. TVL $816 at live FLOW? (63,104 FLOW × $0.01294 ≈ $816) is not extractable here.
- **Sibling / target table:**

| Target | Chain | Address | TVL / liquidity | Estimated extractable | Status | Evidence |
|---|---|---|---:|---:|---|---|
| Victim entrusted account | Flow Cadence | `0xb863a5c15d583baa` | 40.00000000 FLOW | 39.99000000 FLOW = $0.5173 | LIVE, replay fork PASS; drained once | `flow_live_state.json`, `fork_fresh.log` |
| Other profitable entrusted accounts (4) | Flow Cadence | `0xf516e21d1a6a2d7c` 9 FLOW; `0xcd581a3b7062db97` 0.99 FLOW +4000 fixes; `0x35aa33f3e8ae9c33` 0.32500056 FLOW; `0xc89b47af254e5a94` 0.1352 FLOW +4000 fixes | 10.4502 FLOW +8000 fixes total | net after fees 10.4102 FLOW + token benchmark = $0.1558 total | LIVE; need each public creation signature; not in PoC | `flow_live_state.json` |
| 32 dust entrusted accounts | Flow Cadence | all other EVMEntrustedAccount addresses | 0.01000000 FLOW each | 0 (0.01 agency fee consumes balance) | Not profitable | `flow_live_state.json` |
| EVMAgency / GameWorld / Market / FT / Staking child accounts | Flow Cadence | 11 agency / 2 gameworld / 26 market / 25 FT / 1 staking | ~12.09 FLOW agencies; ~2 FLOW gameworld; 59,202 FLOW token pools; 3,218 FLOW staking; 683 FLOW lottery | 0 via verifyAndBorrowEntrustedAccount | Not accessible by replay; different account types | `flow_live_state.json` |
| Secondary FRC20Converter burnable bypass (same dossier) | Flow Cadence | `FRC20Converter.SystemBurner.burnAndSend` / `FRC20Indexer.burnFromTreasury` | ~18.8 FLOW total positive net across 113 tokens; best `ordinals` 0.796 FLOW | ~$0.24 total; <$5 | Separate unprivileged finding; not re-run at fresh pin | Dossier; excluded |
| EX-161 Fixes Launchpad (same account) | Flow Cadence | `FixesTradablePool.sellTokens` reentrancy | RDB pool 301.3->69.5 FLOW; attacker +221.53 FLOW +118,766 RDB (~$2.47) | different bug / same protocol; not duplicate of EX-102; already <$5 class | Live sibling dossier, no execution report yet | `siblings_overlap.json` |
| Flow EVM COAs (4) | Flow EVM (747) | `0x…02af26…42b1`, `0x…02efc8…6f40`, `0x…02b9b1…4c16`, `0x…0248f4…e203` | 0 wei native each at EVM block 89,492,991; ERC20 holdings unenumerated | 0 known | Native dust; token holdings UNVERIFIED | `flow_evm_coa_reads.json` |

- **Duplicate/overlap check:** grep of all dossiers/`pocs/INDEX.csv`/prior EX-01..83 reports: only EX-102 covers `fixes-frc20`/`verifyAndBorrowEntrustedAccount`/`0xb863a5…`; EX-161 is same Flow/Fixes protocol but different contract bug (Fixes Launchpad); EX-102 has no prior execution report duplicate; no other EVMEntrustedAccount signature-replay dossier.

## 7. Timing, locks and maturity

- **Gate:** none. `verifyAndBorrowEntrustedAccount` ignores timestamp freshness (only includes timestamp string in signed message; no comparison with block time), has no nonce/consumed-signature map; creation signature permanently public since block 84394222 (2024-08-12). Live victim balance 40 FLOW at H; signature verifies live; account mapping live. Can be executed immediately in one atomic Flow transaction.
- **Locks/maturity:** none; `maturity_days=0`, `maturity_date=""`. No >24 h lock; no way/need to shorten.
- **Dated calendar:** T0 (now): preflight (`./run.sh --dry-run`) -> fund Flow payer (existing account or Relay ~1 s/CEX) -> `./run.sh --broadcast` signs & submits `replay_entrusted.cdc` -> Flow finality (~1–2 s) -> attacker receiver gets 39.99 FLOW (victim 40 -> 0; 0.01 fee to agency). Exit: bridge/Cadence→EVM/CEX/Relay; uneconomic at $0.52.

## 8. Risk assessment

| Risk | Likelihood | Impact | Mitigation | Residual |
|---|---|---|---|---|
| Smart contract: protocol upgrades EVMAgent/ETHUtils/AccountsPool adding nonce/expiry/consumption, emergency pause, hidden guard | L | M | 38 contract hashes verified unchanged at H; signature verified live in deployed ETHUtils; preflight script; fork PASS; admin keys 3/4 still active (GCP KMS, no timelock) could patch | Admin could fix/upgrade anytime; low likelihood before tiny tx; bug is a contract logic design issue |
| Market: FLOW price/exit liquidity; fixes FRC20 illiquid and benchmark not firm bid | H (for $5 threshold) | L | Count only FLOW at live $0.0129357; token benchmark excluded conservatively; total $0.65 << $5 regardless | Price would need >7.6× to reach $5 on 50.4 FLOW; token exit effectively $0 |
| Execution: Flow tx fee/payer sequence, access-node failure, wrong account/receiver, key handling | L | L | run.sh dry-run preflight, chain/network mainnet, env keys only, atomic tx, abort if signature invalid/balance 0; Flow CLI build/send | Loss limited to ~0.001 FLOW fee/account reserve (<$0.0001) if using existing account; if bridging 0.01 ETH quote, up to ~$15.38 at risk |
| MEV/front-running/copycat: public signature/key; anyone can race to drain victim; no private mempool on Flow | M | L | Direct access node/own node; atomic tx; preflight then immediate submission; small payer; value tiny so low incentive; no secret to protect | Copycat can win 40 FLOW; worst-case loss = funding/tx fees not principal |
| Bridge: Relay Flow EVM route / min / rate limit; Cross-VM Bridge storage fees; CEX min/fee; wrapped asset | H (funding/exit friction) | M | Live Relay ETH→Flow EVM quote 0.01 ETH→1175.9 FLOW (1.14% impact); Cross-VM Bridge documented; CEX fallback; do not bridge more than needed | Practical minimum/fee > extractable $0.65 => net to ETH treasury ≤$0; exact 50-FLOW exit quote UNVERIFIED (rate limit) |
| Regulatory/legal: exploiting public signature replay / protocol bug; KYC/AML/sanctions; disclosure | L | M | Authorized security research; coordinate responsible disclosure; comply local law; no fake KYC | Protocol is live game; legal/ethical review |
| Counterparty/admin: Fixes admin keys (GCP KMS keys 3/4 active) can upgrade/withdraw protocol contracts; no timelock | L | M | Verified current code/hashes; small window; do not deposit/entrust funds | Admin can patch/disable; no impact on a single ~$0.5 replay tx |
| Token behavior: FLOW standard native token; fixes FRC20 custom token with potential transfer/fee quirks; 0.01 fee charged before withdrawal | L | L | Count FLOW only; preflight fee/balance; token benchmark excluded; fork exact 39.991 delta | fixes transfer/exit not tested; negligible value |

- **Worst-case loss:** if using an existing Flow account: Flow transaction/account fee ~<0.0001 FLOW (~$0.000002), no principal at risk. If funding via 0.01 ETH Relay quote ($15.38) and a copycat wins / tx fails / funds stuck: worst-case loss up to **~$15.38** (plus CEX/bridge fees), against maximum gain **$0.673** — risk/reward decisively negative. No principal locked by exploit.

## 9. Execution package

`broadcast/` files:
- `README.md` — exact addresses, env var names only, commands, expected output, abort conditions, bridge/private-mempool analysis, rollback/exit.
- `run.sh` — guarded runner: default `--dry-run` runs read-only Flow CLI preflight script; `--broadcast` requires `CONFIRM_BROADCAST=YES` + `FLOW_ADDRESS` + `FLOW_PRIVATE_KEY` + `FLOW_RECEIVER`; writes a mode-0600 temp `flow.json`/key file in `mktemp -d` from env and traps deletion; never prints keys; `--build` builds unsigned tx only.
- `submit.sh` wrapper, `flow.json` (mainnet network, no accounts/keys), `tx/replay_entrusted.cdc`, `scripts/preflight.cdc`, `unsigned_tx.json` (args/placeholder, no key).
- **Exact commands (env names only):**
```sh
cd execution-campaign/reports/EX-102-fixes-frc20-evmagent-signature-replay/broadcast
export FLOW_CLI=<path-to-flow-cli-v2.19+>   # env name only; defaults to "flow"
./run.sh --dry-run                          # read-only preflight, no key needed
# Preflight output live: signatureValid=true, accountKey=Fixes:72b3407c-..., poolMappedToVictim=true,
# agencyManagedSocial=true, entrustedBalanceFLOW=40.00000000, expectedAttackerReceivableFLOW=39.99000000
# Only if intentionally testing (NO-GO; do not send real funds lightly):
export FLOW_ADDRESS=<your_flow_address>
export FLOW_PRIVATE_KEY=<your_flow_private_key>
export FLOW_RECEIVER=<your_receiver_address>
./run.sh --build                            # unsigned tx build only (no broadcast)
export CONFIRM_BROADCAST=YES
./run.sh --broadcast                        # signs and sends replay_entrusted.cdc (real broadcast gate)
```
- **Preflight/dry-run evidence:** `evidence/broadcast_preflight_dryrun.log` (live preflight JSON as above); `evidence/broadcast_guard_abort.log` shows `--broadcast` without `CONFIRM_BROADCAST=YES` aborts.
- **Abort conditions:** `--broadcast` without `CONFIRM_BROADCAST=YES`; missing `FLOW_ADDRESS`/`FLOW_PRIVATE_KEY`/`FLOW_RECEIVER`; preflight signature invalid / agency mapping false / entrusted balance 0; wrong network; receiver missing FlowToken receiver capability; Flow CLI error/revert. Note `run.sh` preflight prints full result before creating temp credentials.
- **Simulation evidence:** `evidence/fork_fresh.log` (Flow CLI fork test at height 175446548 PASS), `evidence/flow_live_state.json` (on-chain signature verify), `evidence/poc_evm_replay_fresh_test.cdc` (fork test source).
- **Private mempool:** none on Flow Cadence; use direct access node/own node; atomic tx; no public-mempool Flashbots route. Rollback: Flow transaction is atomic; if failed, only payer fee lost; if funds landed on receiver, bridge/CEX out (uneconomic) or hold. No partial state if any step reverts.

## 10. Verdict and reasoning

**NO-GO — `no_go` (confidence HIGH).** The bug is fully authentic and live: fresh-pin signature verification true, 38 contract hashes unchanged, live state identical, fork test at height 175446548 drains 40 FLOW (`39.991` net) to attacker. But the **decisive verified blocker is economics**: total attacker-net FLOW across all reachable entrusted accounts is **50.40020056 FLOW = $0.6520** at live FLOW $0.0129356796; plus 8,000 fixes FRC20 at pro-rata benchmark $0.0211 (not a firm bid; conservative exit $0) = **$0.6731 total gross**, far below **$5** (7.4× short). Victim-only = $0.5173. There is no loop, no flashloan needed, no lock/maturity; practical ETH→Flow funding/exit quote minimum **$15.38** (0.01 ETH live Relay quote) exceeds the entire extractable value, and the fixes token has no verified firm exit. **What would flip to GO:** entrusted accounts holding ≥$5 of liquid value (~387 FLOW at live price or ≥$5 of an exit-liquidity token) or a liquid exit for a larger token balance/more reachable accounts, plus a verified bridge route with fees < profit; current live state does not satisfy this. Also note a separate secondary burnable bypass in same dossier (~$0.24) and EX-161 Fixes Launchpad (~$2.47) are also <$5 and not part of this replay. Residual caveats: exact Relay Flow EVM→ETH 50 FLOW quote rate-limited (UNVERIFIED; route support verified); CEX min/fee UNVERIFIED; creation tx bytes not retrievable via REST at pin (signature verified live on deployed contract); COA ERC20 holdings unenumerated; only victim creation signature verified (upper bound total 50.77 FLOW).

## 11. Evidence index

- `evidence/flow_live_state.json` — pinned sealed height 175446548 block header, address maps (all 102 child accounts), all 37 entrusted accounts with live FLOW + FRC20 balances + COA addresses, 38 contract SHA-256 hashes compared to dossier (0 mismatches), fixes token meta, TVL, live `ETHUtils.verifySignature` result for victim message (valid true/mutated false).
- `evidence/flow_account_d2abb_contracts.json` — raw Flow REST account response with all 38 contract codes/keys at height.
- `evidence/flow_evm_coa_reads.json` — Flow EVM chain id 747, block 89,492,991, raw balance/code/nonce for 4 live COA addresses (all 0 wei).
- `evidence/fork_fresh.log` — Flow CLI fork test output at height 175446548 (before/after balances, PASS).
- `evidence/poc_evm_replay_fresh_test.cdc` — fresh-height fork test source.
- `evidence/calculations.json` — exact gross/net arithmetic, accounts >0.01, fixes benchmark, funding quote, flashloan determinations.
- `evidence/prices_llama.json` — DefiLlama live prices (FLOW $0.0129356796, ETH $1537.5110788).
- `evidence/relay_eth_to_flow_evm_quote.json` — live Relay ETH→Flow EVM quote 0.01 ETH → 1175.936 FLOW (-1.14%).
- `evidence/relay_flow_evm_to_eth_quote.json` — attempted Flow EVM→ETH quote; saved rate-limit response (UNVERIFIED exact fee/min).
- `evidence/siblings_overlap.json` — grep/overlap results across dossiers/reports.
- `evidence/broadcast_preflight_dryrun.log` — Flow CLI read-only preflight output.
- `evidence/broadcast_guard_abort.log` — guard abort log (`--broadcast` without confirmation).
- **UNVERIFIED blockers/caveats:** exact 50-FLOW Flow EVM→ETH Relay quote (rate-limited no key); CEX FLOW deposit minimum/fee; historical creation tx retrieval via REST (404) though signature verified live; COA ERC20 token balances; all 37 individual creation signatures (only victim verified; upper bound 50.77 FLOW); secondary FRC20 burnable bypass not re-executed at fresh pin.
