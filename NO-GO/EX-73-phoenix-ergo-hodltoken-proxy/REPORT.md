# EX-73 — Phoenix Ergo hodlToken proxy — Ergo

**Verdict:** NO-GO · **Category:** `no_go`
**Confidence:** HIGH · **State checked at:** 2026-12-22T01:38:46Z / Ergo mainnet height **1,943,443** (block `121fc6e2…`; preflight recheck height 1,943,452 at 2026-12-22T01:56:39Z)
**Dossier:** `extractables/conditional/EX-73-phoenix-ergo-hodltoken-proxy.md` · **Broadcast package:** `broadcast/`

## 0. TL;DR

- **Bug is real in the deployed code:** the shared 585-byte `hodlToken` proxy ErgoTree has
  a branch/asset-confusion flaw (mint branch ignores `SELF.tokens`; burn branch checks only
  `buyerPKBoxOUT.tokens(0)` amount, never token id). Both exact-deployed-tree scenarios
  sign/reduce with attacker-only key in appkit: mint theft `9,999,999 COMET` and burn
  theft `9,483,000 COMET` (txids `88287b8e…`, `04e0f588…`).
- **Live gate is absent:** at pinned height **1,943,443**, the shared proxy address
  `Eusy…` has **0 unspent boxes**, balance 0; only **392** historical proxy txs and the
  latest at height **1,721,890** (2026-02-14, ~221,553 blocks/~308 days dormant). The
  bank box `9214…` is unspent and unchanged (tokens/registers identical).
- **Expected net now: $0. Max now: $0.** Realisation requires a **victim pending
  mint/burn proxy box** (front-running a user's UI transaction before the operator bot
  or refund). An unprivileged attacker cannot manufacture that box permissionlessly.
- **Even the hypothetical per-victim size is below $5 at live prices:** COMET now
  quotes **$1.8754e-7** (DefiLlama, confidence 0.9) vs dossier's $0.0000009–$0.0000079.
  A 10M COMET pending mint box yields only **$1.875** gross; a 10.9M hodlCOMET burn box
  yields **$1.778** gross. Reaching $5 gross needs ≈26.66M COMET or ≈30.64M hodlCOMET10.
- **NO-GO (`no_go`)**: no pending proxy box at two live heights, trigger is victim/orderflow
  dependent and cannot be forced, and COMET exit/bridge liquidity is UNVERIFIED. Complete
  guarded broadcast package is in `broadcast/`.

## 1. Dossier re-derivation against live state

### 1.1 Protocol, chain, addresses, code hashes

- **Protocol / category:** Phoenix Ergo (Phoenix Finance hodlCoin/hodlToken) — Farm.
- **Chain:** Ergo mainnet (ErgoScript UTXO, non-EVM; no EVM chain id). Mainnet verified by
  `/api/v1/info` height **1,943,443**, block id `121fc6e20adb979b5116bd6f4d5e8de56791ac854dc5e06c3b6541838e14be9a`,
  block time `2026-12-22T01:38:46Z`, and token registry ids. Recheck at 1,943,444 seconds
  later confirms chain live (~2 min blocks).
- **Primary live addresses / boxes:**
  - Shared hodlToken proxy P2S `Eusy4qFM78PjbgGpkRiAQejEQShmfpK9ajU62VpZsnFUm3xrqQ9hezcxSFJdWQRY44V9C7d4KCfRJTqCGmoDGVxbPkQCA5FrwxWKBotkULjDyVEAdYikb3yjhhMSbcUppkQmbLdLrbVR42HRSFCBNJQWhuY5PgCvtE1fv6Bucc6GdaLv7gzMDpSTJUvE6fvgT7SmmsLu1ituufwUz4ZRVBbv8EUHd2XVzikir6bHuhUnpn4i8yMSaidRsHNQL2y7owtRjbJoStf7h5zu9TCnspw8xewGPPxdHHp1p9Spxb4vSEG5Fni328JVGUEBTvc5qW3GmngUeADZLvv6m9B5M1ucWFGeTa8BcnH9FwyxC5cszyyQz3jzsBh1CrhxvhRKsfjz783Vy1Li7CZcJj6c5MUdXiCH52QTm6DV5Bb4MjWD27CC6f9gp5gcBtTHfeXWe3ao5TwcCtfuJTHugrbj7pTE7ZF92mVeyzBLSkxemb3ArG5zWMC4D1XRDWQjXUNd9GAsdeu1Vk438WmCa3bJ4isNbRxqKdoBQdxTdoTnT6C9MWLNLVYTpy98TuDuWmWsm1eJghAnabYEBnBfvoDExi5bEAZdtwx3iHRY4XBy6MvsNiyLB2Q9Qv2gBXffs6ExaKAWLjGj8XAEkm1ASM6kN14YyecjVpXuFUbro46tkGVD8zk4cqhGD8CQkHrsmowU314jbaDZA2cwk2PZcyHgfDgqeZxYcLryLeBPwkwgkUbBRf1r4owAe4c4CrVGieB7d36ZNtsGHaP6MipuWjEEFyezxLbMw31QEtHdm`.
    - Live: **0 unspent boxes**, confirmed balance 0, 392 historical txs, latest
      `a56eeb590442bba3cbbb055f353d0bbbdb9c454c703563e8d513a1b83e2a92d1` at height 1,721,890.
  - hodlCOMET10 bank P2S `GAcYf419…` (full address in `evidence/pinned_state.json`); unspent
    box `9214b56aec284b3356e7901c8d8608b89d3122639bc8eef08f9d4c63f3558820`, value
    `1,000,000,000 nanoERG`, tokens `(singleton 0a9a8f5e…, 1)`, `(hodlCOMET10 2e59555f…,
    20,675,038,144)`, `(COMET 0cd8c9f4…, 333,439,390)`, `R4=21,000,000,000`, `R5=1`,
    `R6=1`, `R7=30`, `R8=100`, `spentTransactionId=null`, creationHeight 1,721,888,
    1,225-byte ErgoTree.
  - hodlUSD3 bank P2S `2Jz7WkUq…`; unspent box `205075ab2764179ba60549e24db0d5adcb6227988cfd3d489c3702090f4bc3db`,
    value `1,000,000,000 nanoERG`, tokens `(singleton 722d059d…, 1)`, `(hodlUSD3 b2ea8f21…,
    1,999,999,999,964,731)`, `(USD 6dc05438…, 60,724; decimals 2)`, `R4=2,000,000,000,000,000`,
    `R5=100`, `R6=100`, `R7=3`, `R8=30`, creationHeight 1,178,799.
  - hodlCOMET10 fee contract `92w49QEJ…`: 95 unspent boxes, **2,543,285 COMET + 0.095 ERG**
    (dev-gated; not unprivileged). hodlERG fee `mCbJ…`: 59 boxes, **176.353781479 ERG**.
  - hodlERG3 bank `TZPn3o…`: 5 unspent boxes, 49,876.929785986 ERG total (main bank box
    `f4460ad8…` 49,871.445214702 ERG); hodlERG proxy `aU1Fom…`: 1 dust box `0dc60486…`
    2,000,000 nanoERG, no tokens/registers. Old v1 hodlERG bank `7YEr…`: 1 box 1 ERG.
- **ErgoTree byte equality (`evidence/tree_equivalence.json`):**
  - Fixture `bank_tree` (1,225 bytes, sha256 `795d4a83…`) == live bank box 9214 tree;
    derived address matches `GAcYf419…`.
  - Fixture `proxy_tree` (585 bytes, sha256 `bf0c4e3e…`) == historical proxy input box
    `cc7b4730…` in tx `a56eeb59…`; derived address matches live proxy address `Eusy…`.
  - Fixture `fee_tree` (653 bytes, sha256 `63178495…`) == historical tx `a56eeb59…`
    output[2] tree; derived address matches `92w49Q…`.
  - Fixture `miner_tree` (105 bytes, sha256 `744c727d…`) == historical tx output[3] tree.
  - Live USD3 bank tree is 567 bytes, sha256 `e08847bf…`, derived address matches `2Jz7W…`;
    same shared proxy (585 bytes) is used by both COMET and USD3 bank families.
  - The dossier's linked Scala harness (read-only artifact) compiled the Phoenix sources
    with `$phoenixFeeContractBytes` / `$minTxOperatorFee=1,000,000` and asserted compiled
    tree bytes equal these on-chain trees; this pass re-verified byte equality to the
    on-chain fixture and re-ran the prover against the exact fixture trees.

### 1.2 Exact bug path in deployed code

- The shared 585-byte hodlToken proxy script branches on the bank box's hodl-token delta
  (`hodlTokensCircDelta = hodlTokensIn − hodlTokensOut`), determined from
  `bankBoxIN.tokens(1)` vs `bankBoxOUT.tokens(1)`:
  - **Mint branch (`delta > 0`):** requires `buyerPKBoxOUT = OUTPUTS(1)` to be buyerPK
    with `tokens(0) == (bankBoxOUT.tokens(1)._1, delta)`; checks `txOperatorFeeBoxOUT =
    OUTPUTS(OUTPUTS.size−1)` only for `value == txOperatorFee`; it never validates the
    token ids/amounts held by `SELF` (the user proxy box) or conserves tokens in the
    change/operator output. A pending mint box holding base token COMET X is spent with
    delta=1: bank takes 1 COMET into reserve and mints 1 hodlCOMET10 unit to the victim;
    the attacker change output receives `X−1` COMET.
  - **Burn branch (`delta < 0`):** `validBurn = (hodlTokensOut − hodlTokensIn ==
    SELF.tokens(0)._2)`; `validBuyerBoxOUT` checks only `buyerPKBoxOUT.tokens(0)._2` and
    `propositionBytes == buyerPK.propBytes` — it **never checks the buyer token id**.
    `devAmount` is taken from `OUTPUTS(2).tokens(0)._2`; the last output only checks value.
    A pending burn box holding X hodlCOMET10 is spent with burn math; the bank releases
    real COMET; the victim receives a newly minted fake token (id = bank input box id,
    amount = `userAmount`), while attacker's last/change output receives the real COMET
    payout. Token conservation forces SELF's tokens or bank payout tokens into the only
    token-unconstrained outputs (notably last operator-fee/change).
- Confirmed by signed fixture transactions (no attacker-owned input, attacker key only):
  - Mint scenario `X=10,000,000 COMET` → attacker change `9,999,999 COMET` + 0.001 ERG;
    victim gets 1 hodlCOMET10; txid `88287b8eaa728531df85752e137766addf3dbc89d261e6d2aa38289b342ddc73`.
  - Burn scenario `X=10,900,000 hodlCOMET10` → expected 10,900,000 COMET; totalFee
    1,417,000; devFee 327,000; bankFee 1,090,000; user 9,483,000; attacker gets real
    9,483,000 COMET + 0.001 ERG; victim gets fake token amount 9,483,000; txid
    `04e0f588fdeffaaa3cea4c8d744e45088a4c2c05dd7f061beb28a533f53bfa14`.
- 100-run randomized harness (`FuzzHodlTokenProxy`, 50 mint + 50 burn, X∈[1,50,000,000])
  returned `FUZZ_RESULT mint_ok=50 burn_ok=50 fail=0 runs=100 seed=1592594996`.
  Independent negative controls (`Ex73Exploit negative`, exact trees):
  `tampered_mint_bank_reserve_minus1`, `tampered_burn_devfee_plus1`,
  `tampered_burn_user_amount_minus1`, and `direct_proxy_spend_without_buyer_signature`
  all rejected with `Script reduced to false`. (Overpaying the bank reserve with extra
  COMET is accepted as a donation; bank script enforces a minimum `R + delta`, not exact
  equality — not a bypass.)

### 1.3 Live state reads vs dossier

| Item | Dossier (height 1,943,316) | Live (height 1,943,443 / recheck 1,943,452) | Difference / explanation |
|---|---|---|---|
| Chain height / block | 1,943,316 | **1,943,443**, block `121fc6e2…`, 2026-12-22T01:38:46Z; recheck 1,943,452 | +127 blocks (~4.2 h), chain live |
| Shared proxy `Eusy…` unspent boxes | 0 | **0** (balance 0; preflight recheck 0) | unchanged; gate absent at both pins |
| Proxy historical txs / latest height | 392 / 1,721,890 | **392 / 1,721,890** (2026-02-14) | dormant ~221,553 blocks/~308 days |
| COMET bank box 9214 | value 1e9; tokens H=20,675,038,144, R=333,439,390; R4=21e9,R5=1,R6=1,R7=30,R8=100 | **identical**, unspent, creation 1,721,888, 1,225-byte tree | unchanged since last proxy tx |
| Symbol/name of token0 | "USDT" 6 dec | live `symbol()=USDT0`, `name()=USDT0`, 6 dec, same address `0xc2132D…` | Polygon USDT address now reports USDT0; decimals/address unchanged |
| USD3 bank reserve/circulating | 60,724 USD-cents; 35,269 circulating; supply printed 50,000,000,000,000,000 | reserve **60,724**; circulating **35,269** (2e15 − 1,999,999,999,964,731); **R4/emission = 2,000,000,000,000,000** | dossier supply number inconsistent with live R4/registry; circulating matches |
| COMET price | $0.0000009–$0.0000079 (once-reported) | **$0.0000001875407315** (DefiLlama, conf 0.9, 2026-12-22T01:38:40Z) | **4.8× below dossier low, 42× below high** |
| Fee contracts | 92w49: 2,543,285 COMET + 0.095 ERG; mCbJ: 176.353781479 ERG | **same balances** (95 boxes / 59 boxes) | unchanged; dev-gated |
| Signed PoCs | txids 88287…, 04e0… signed offline | **re-reproduced now** against exact fixture/on-chain trees | same txids; not broadcast |
| Pending box gate | requires victim pending box | **still requires victim pending box; none exists** | NO-GO holds |

## 2. Cross-chain funding and repatriation (ETH treasury)

- **ETH → Ergo:** no canonical Ethereum↔Ergo bridge route was verified live; **UNVERIFIED**
  exact route/quote. Practical fallback: a centralized exchange supporting ETH and ERG
  withdrawals on the Ergo network (KYC, withdrawal minimum; availability UNVERIFIED), or
  a route via Rosen Bridge (Ergo-centric; Cardano/Bitcoin support documented; direct ETH
  support/quote UNVERIFIED) plus stablecoin swaps. Gas token is native **ERG**; the signed
  PoC requires **0 attacker-owned capital** because the victim proxy box supplies the
  buyer/miner/operator outputs and leaves 0.001 ERG change to the attacker. Only a
  broadcast node/peer connection is needed; if the user chooses to acquire tokens for
  testing, it is optional and UNVERIFIED.
- **Ergo → ETH (repatriate stolen COMET):** COMET has a live DefiLlama price
  `$1.8754e-7` but no verified direct bridge to Ethereum and no verified CEX listing.
  Path would be COMET→ERG on an Ergo DEX (pool depth/slippage **UNVERIFIED**; Spectrum/
  ErgoDEX public APIs returned 404 at check) then ERG→ETH via bridge/CEX (UNVERIFIED).
  Fallback CEX (KYC) or keep on Ergo (not ETH treasury). At live price a 10M COMET box is
  ~$1.875 gross; even modest bridge/CEX minimums or DEX slippage consume it. Net
  repatriated value **now $0** (no pending box); hypothetical per-victim net after
  unverified exit is unknown/uneconomic.
- **Token acquisition / gas:** attacker does not need to buy COMET for the mint/burn
  steal; the victim's box already holds the token. For USD3, base token is arbitrary
  "USD" (`6dc05438…`, description "Biggest shitcoin of all") with no market quote; treat
  nominal as **UNVERIFIED/effectively zero**.

## 3. Private mempool / front-running

- **No private mempool exists on Ergo.** Ergo has no Flashbots/MEV-Blocker/builder RPC or
  sequencer-private endpoint; transactions propagate via P2P gossip and local node
  mempools. Mitigation: run your own Ergo node/peer, poll the mempool/UTXO set for a new
  pending proxy box and the operator/refund transaction, and submit the spend immediately
  to connected peers. There is no private inclusion guarantee.
- **Copycat / front-run analysis:** the target is a **race against the operator bot and
  the buyer's refund**. A pending box is visible on-chain/mempool as soon as the user's
  tx is broadcast; any watcher or the operator bot can spend it. The attacker gains no
  unique edge from mempool visibility, and no pending boxes have appeared for ~308 days.
  The victim's pending box cannot be manufactured by the attacker; waiting for external
  orderflow is decisive. Current live copycat risk is moot because no gate exists.

## 4. Flashloan feasibility

- **Hypothesis tested:** atomic flashloan of COMET/hodlCOMET/USD or ERG to build the
  exploit. **Result: unnecessary / non-atomic impossible — `flashloan_feasible=false`.**
  The signed PoCs consume no attacker-owned input; bank/proxy boxes are spent directly
  and the victim proxy box's value funds buyer/miner/operator outputs. There is no need
  to borrow principal or gas.
- **Atomic flashloan variants:** Ergo has no Aave/Balancer/Uniswap-V3-style flashloan
  market in the target path; a flashloan would also not solve the hard gate (victim
  pending proxy box must already exist in the UTXO set). Acquisition-only flashloan is
  pointless (zero required capital); LP/receipt-token flashloan and collateralized loop
  are inapplicable (no lending market / no receipt token); non-atomic funding substitute
  is simply waiting for a victim box with 0 capital. No fee math required
  (`flashloan_fee_usd=0`, provider empty).

## 5. Minimum capital and loopability

- **Minimum capital: $0** for the exploit (no attacker-owned input; only own node / peer
  connectivity; attacker receives 1,000,000 nanoERG change plus stolen token). All-in
  capital for a broadcast node is node/network cost only; well within the $500 budget
  (zero shortfall). No token acquisition, no lock, no flashloan fee.
- **Loopability: false (`loopable=false`, `loops=0`).** Binding constraint: each pending
  proxy box is an independent external victim event; no pending box exists live and none
  can be manufactured. Profit per hypothetical loop at live price: mint ~$1.875 gross
  (10M COMET box), burn ~$1.778 gross (10.9M hodlCOMET box). A single box is consumed
  once; there is no repeatable loop, no decay curve, and the stop condition is simply the
  absence of pending proxy boxes (currently zero).

## 6. Maximum profit and siblings

- **Live optimized extraction: $0** (gate absent; zero unspent proxy boxes). No size
  optimization can produce profit without a pending victim box. Bank reserves are not
  directly drainable: bank mint/burn pricing and fee checks bind (negative controls and
  off-by-one rejection), so only victim proxy boxes can be redirected.
- **Hypothetical per-victim sizes at live COMET price** (exact arithmetic in
  `evidence/calculations.md`/`.json`):

  | Scenario | Stolen COMET | Live USD at $1.8754e-7 | +0.001 ERG ($0.159/ERG) | Notes |
  |---|---:|---:|---:|---|
  | Pending mint box X=10,000,000 COMET | 9,999,999 | $1.875407 | $1.875566 | victim gets 1 hodlCOMET10; bank +1 COMET |
  | Pending burn box X=10,900,000 hodlCOMET10 | 9,483,000 | $1.778449 | $1.778608 | victim gets fake token 9,483,000; dev fee 327,000; bank fee 1,090,000 |
  | $5 gross threshold | — | needs ≈26,660,875 COMET deposited (mint) or ≈30,644,684 hodlCOMET10 burned | — | unknown future victim size; no live box |

- **Siblings table (all live-checked at the same Ergo height unless noted):**

  | Target | Chain | Address / box | TVL / balance | Est. extractable | Status / evidence |
  |---|---|---|---|---:|---|
  | hodlCOMET10 bank/proxy (primary) | Ergo | bank `9214…` / proxy `Eusy…` | bank reserve 333,439,390 COMET + 20,675,038,144 hodlCOMET10; proxy 0 boxes | **$0 now** (hypothetical per-victim ~$1.78–$1.88 for PoC sizes) | code flaw exact; gate absent; `pinned_state.json` |
  | hodlUSD3 bank/proxy | Ergo | bank `205075ab…` / shared proxy `Eusy…` | 60,724 USD raw ($607.24 nominal), 1,999,999,999,964,731 hodlUSD3; proxy 0 | **$0 now**; USD token no market quote | same proxy; nominal/unverified value; `pinned_state.json` |
  | hodlERG3 bank / proxy | Ergo | `TZPn3o…` / `aU1Fom…` | 5 boxes 49,876.929785986 ERG; proxy 1 dust box 2,000,000 nanoERG no tokens | $0 | no proxy bug for native ERG (bank pays caller directly); dossier + live balance |
  | hodlERG fee / hodlCOMET fee | Ergo | `mCbJ…` / `92w49…` | 176.353781479 ERG / 2,543,285 COMET + 0.095 ERG | $0 unprivileged | dev-gated 5-PK `atLeast(1)` distributions; `pinned_state.json` |
  | old v1 hodlERG bank | Ergo | `7YEr…` box 1 ERG | 1 ERG | $0 | legacy/drained; no active proxy path |
  | duplicate hodlUSD3 tokens `ad0d3d01…`, `96b3155a…` | Ergo | single wallet box `81c4710c…` | 2e15 raw each of duplicate tokens | $0 | no bank; ordinary wallet box; token search + box read |
  | duplicate hodlCOMET10 `566e486b…` | Ergo | ordinary wallet box | all 21B supply | $0 | no bank found; dossier + explorer registry |
  | hodlALPH PhoenixBank / PhoenixFactory | Alephium | `2B22Gru…` / `25wU9bDv…` | bank balance 7,904.901616235535439599 ALPH (latest node snapshot, no block pin); factory codeHash `8fa6b2a3…` | $0 | no proxy bug (pays callerAddress directly); factory active=false/immutable; `siblings_live.json` |

- **What caps total:** (1) the victim box gate (0 boxes), (2) COMET price collapse to
  ~$1.875e-7 making PoC-sized boxes <$5, (3) no direct bank drain, (4) unverified COMET
  DEX/CEX exit and bridge liquidity. Cross-chain siblings on Alephium/hodlERG are safe;
  no other live hodlToken proxy boxes found (token search `hodl` shows only the known
  token ids; proxy address unspent=0).

## 7. Timing, locks and maturity

- **Gate:** a **victim pending hodlToken proxy box** (user UI mint or burn) at `Eusy…`.
  It is a future off-chain user action; cannot be triggered permissionlessly. When it
  appears, the attacker must observe mempool/UTXO and get the spend included before the
  operator bot or buyer refund (a timing/orderflow race, no guaranteed private relay).
- **Next gate / event:** none scheduled; no oracle/epoch/keeper/liquidation/NAV date.
  Proxy dormant since height 1,721,890 (2026-02-14), ~308 days as of pin.
- **Locks >24h:** none; `maturity_days=0`, no maturity date. The signed transaction is
  atomic and consumes the victim box immediately; no attacker lockup.
- **Dated calendar:** T0 = observe pending proxy box (unscheduled, currently never);
  T0+s = sign/build exact tx and submit to peers; T0+block = inclusion/bank state change;
  T0+next = sell/transfer COMET if any exit liquidity (UNVERIFIED). Without T0, nothing
  executes; waiting is uneconomic because gate is absent and per-victim gross <$5 at
  current COMET price for dossier-size boxes.

## 8. Risk assessment

| Risk | Likelihood | Impact | Mitigation | Residual |
|---|---|---|---|---|
| Smart contract: code path wrong / reduction failure | L | H | Re-ran exact deployed trees; two signed PoCs, 100-run fuzz, 4 independent negative controls; exact live byte equality | L |
| Gate/victim: no pending proxy box exists and victim never acts | H | H | None — external user orderflow; preflight aborts on unspent=0; cannot manufacture permissionlessly | **H (decisive NO-GO)** |
| MEV/front-run: operator bot/refund/copycat spends box first | H | M | Own node/mempool polling, immediate submission; no private mempool on Ergo | H race residual |
| Token/market: COMET price collapse/liquidity; USD token no value | H | M | Live DefiLlama price $1.875e-7; treat USD3 nominal $0; per-victim gross <$5 at PoC size | H |
| Exit/bridge: no verified COMET exit; ETH↔Ergo route UNVERIFIED | H | M | Keep on Ergo or avoid; cross-chain route not claimed; UNVERIFIED blockers documented | H |
| Execution: node/RPC/key handling, wrong box/network | L | M | Preflight mainnet height/bank check; env-only `ATTACKER_MNEMONIC`; regex-free address checks; dry-run/negative modes; no keys in files | L |
| Code/state change: bank box spent or tokens/registers changed | L | M | `preflight_live.py` checks unspent bank id/tokens/registers; Scala aborts if box/token shape differs | L |
| Counterparty/admin: fee contracts/dev-gated funds, oracle/upgrades | L | L | Fee contracts require fixed dev distribution + `atLeast(1)` of 5 PKs; Ergo P2S immutable; no admin role used | L |
| Regulatory/legal: token exit/KYC/sanctions if using CEX | M | L | No CEX/bridge action in package; permissionless Ergo PoC; user consults jurisdiction; no securities claim | L |
| Worst-case loss including node/bridge fees | L | L | Attacker principal $0; only own node/peer cost (~0) or optional funding risk; do not bridge for NO-GO | L |

- Worst-case loss with the provided package is **$0 attacker principal** (node/connectivity
  cost only); if a user voluntarily bridges/buys tokens for exit, worst-case loss is the
  bridge/swap fee and illiquid COMET/USD value, not the exploit principal.

## 9. Execution package

- Files (`broadcast/`):
  - `README.md` — full commands, env names only, addresses, expected output, abort
    conditions, private-mempool route (none on Ergo), cross-chain/funding notes, rollback.
  - `run.sh` — guarded wrapper: default `--dry-run` runs live read-only preflight and
    aborts exit 2 on 0 pending boxes; `--simulate` and `--negative` run offline exact-tree
    harness; `--broadcast` requires all env gates.
  - `submit.sh` — broadcast-only wrapper requiring `CONFIRM_BROADCAST=YES_EX73`.
  - `preflight_live.py` — stdlib-only Ergo explorer read-only preflight (mainnet height,
    bank box unspent/tokens/registers, proxy unspent count, pending candidates).
  - `ergo_poc/` — sbt/Scala appkit 5.0.1 project: `build.sbt`, `project/build.properties`,
    `src/main/scala/Ex73Exploit.scala` (simulate/negative/live), Java mocked client, and
    fixture resources (`poc_data.json`, node responses). No keys/mnemonics; no build cache
    is shipped.
- **Exact commands** (also in `broadcast/README.md`):
  ```bash
  cd execution-campaign/reports/EX-73-phoenix-ergo-hodltoken-proxy/broadcast
  ./run.sh --dry-run                 # live preflight; ABORT exit 2 at 0 proxy boxes
  export ATTACKER_MNEMONIC="<local only>"
  ./run.sh --simulate                # SIMULATE_MINT_OK / SIMULATE_BURN_OK, no broadcast
  ./run.sh --negative                # NEG_OK ×4, no broadcast
  # only if a genuine pending proxy box exists:
  export ERGO_NODE_URL="<own Ergo node>"; export BANK_BOX_ID=...; export PENDING_BOX_ID=...
  export BUYER_ADDRESS=...; export CONFIRM_BROADCAST=YES_EX73
  ./submit.sh
  ```
- **Env vars (names only):** `ERGO_API_URL`, `ERGO_NODE_URL`, `ERGO_EXPLORER_URL`,
  `ERGO_NODE_API_KEY`, `ATTACKER_MNEMONIC`, `BANK_BOX_ID`, `PENDING_BOX_ID`,
  `BUYER_ADDRESS`, `CONFIRM_BROADCAST`, `SBT_BIN`. No secrets in any file.
- **Expected output / evidence:**
  - `./run.sh --dry-run` on live state: preflight prints height/block/bank state,
    `proxyAddress=Eusy... unspentBoxes=0 totalProxyTxs=392 latestProxyTxHeight=1721890`,
    then `ABORT: no pending hodlToken proxy box...` exit 2
    (`evidence/preflight_live_abort.log`).
  - `./run.sh --simulate`: `SIMULATE_MINT_OK txid=88287b8e... outputs=4`,
    `SIMULATE_BURN_OK txid=04e0f588... outputs=5` (`evidence/simulate_run.log`).
  - `./run.sh --negative`: `NEG_OK` for tampered reserve/devFee/user and unsigned direct
    proxy spend (`evidence/negative_controls.log`).
  - Original linked harness logs: `evidence/poc_run.log`, `evidence/fuzz_run.log`.
- **Private-mempool submission command:** none exists on Ergo; use own node/peer
  (`ERGO_NODE_URL`) and submit signed tx directly; see README.
- **Rollback/exit:** signed tx unspent until mined; if broadcast fails or box consumed
  first, retry against new bank box or abandon; no attacker principal at risk. If tx
  lands, attacker change output already holds stolen COMET + 0.001 ERG; no second tx
  needed; exit liquidity UNVERIFIED. If using a funded/bridged key, worst-case loss is
  node/bridge costs and any voluntarily acquired tokens, not exploit capital.

## 10. Verdict and reasoning

- **NO-GO · category `no_go` · confidence HIGH.** Decisive facts: (1) the deployed
  shared hodlToken proxy bug is real and exact-tree reproducible; (2) at pinned Ergo
  height **1,943,443** (and recheck 1,943,452), the proxy address has **0 unspent boxes**,
  latest proxy tx height **1,721,890** (~308 days dormant); (3) the exploitation gate
  requires a **victim pending mint/burn proxy box** and a mempool/orderflow race the
  attacker cannot manufacture permissionlessly; (4) expected net now **$0**, max now
  **$0**; (5) even hypothetical dossier-size victim boxes are **$1.78–$1.88 gross** at
  live COMET $1.8754e-7 (<$5 threshold) and COMET exit/bridge liquidity is UNVERIFIED.
- **What would change the verdict:** a live unspent pending hodlToken proxy box at
  `Eusy…` (preflight `GATE PRESENT`) containing enough value (at live COMET, ≈26.66M
  COMET for mint or ≈30.64M hodlCOMET10 for burn to clear $5 gross), plus verified
  COMET→ERG/ETH exit liquidity and a private/own-node submission path that beats the
  operator bot; then the package's `live` path could be evaluated as executable within
  the victim/mempool gate. Nothing about current chain state meets this.
- **Residual caveats for parent:** status is conditional on victim/orderflow and dormant
  chain; the signed txids are offline fixtures, not on-chain exploits; no pending box
  exists; COMET DEX depth/CEX/bridge quotes and USD3 token value are UNVERIFIED; no
  secrets in files (research fixture mnemonic was used only via env for offline test, not
  copied into outputs).

## 11. Evidence index

- `evidence/pinned_state.json` — fresh pin height/block, bank/USD3 boxes, proxy gate 0,
  fee balances, token registry, balances, recheck heights.
- `evidence/raw_ergo_live.json` — selected raw Ergo explorer API responses (`/info`,
  `/blocks`, `/boxes/unspent/byAddress`, `/addresses/.../balance`, proxy tx history,
  bank/USD3 boxes, tokens, historical tx `a56eeb59…` + input boxes).
- `evidence/tree_equivalence.json` — exact byte/sha256/address equality between fixture
  vectors and live/historical on-chain boxes (bank 1,225 B, proxy 585 B, fee 653 B,
  miner 105 B; historical tx input/output checks).
- `evidence/poc_run.log` — Scala appkit PoC signing both scenarios against exact trees
  (`MINT_EXPLOIT_SIGN_OK`, `BURN_EXPLOIT_SIGN_OK`).
- `evidence/fuzz_run.log` — 100-run randomized script-reduction harness pass
  (`mint_ok=50 burn_ok=50 fail=0`).
- `evidence/simulate_run.log` — clean broadcast-package `simulate` run (same txids,
  outputs=4/5, no broadcast).
- `evidence/negative_controls.log` — independent rejection controls (tampered reserve/
  devFee/user amount; direct proxy spend without buyer signature) all `Script reduced to false`.
- `evidence/preflight_live_abort.log` — live preflight at height 1,943,452: bank intact,
  proxy unspent 0, ABORT exit 2.
- `evidence/broadcast_gate_without_confirm.log` — `--broadcast` without
  `CONFIRM_BROADCAST=YES_EX73` aborts exit 1.
- `evidence/siblings_live.json` — hodlERG3/USD3/feeds/old v1 bank, duplicate tokens,
  Alephium PhoenixBank/PhoenixFactory live snapshot.
- `evidence/market_and_routes.json` — DefiLlama COMET/USD/ERG prices, price history,
  DEX API checks, cross-chain route UNVERIFIED notes.
- `evidence/calculations.json` / `.md` — price/fee math, per-victim USD at live price,
  $5 threshold units, no-live-gate net.
- `evidence/unsigned_mint_exploit.json` / `unsigned_burn_exploit.json` — unsigned tx
  output token flows from the exact fixture PoCs (no keys).
- `evidence/unverified_blockers.md` — exact UNVERIFIED blockers (COMET DEX depth/CEX,
  ETH↔Ergo route, USD3 value, future victim box, Alephium block pin, live path).
