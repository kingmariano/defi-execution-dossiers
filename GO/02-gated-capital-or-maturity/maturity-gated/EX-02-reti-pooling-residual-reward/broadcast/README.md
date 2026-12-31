# EX-02 Reti Pooling — guarded broadcast package (Algorand mainnet)

**Verdict: GO — `maturity_gated`** (epoch-gated ~12.1 days for full capture;
within $500 all-in budget). The exploit is unprivileged: stake at a validator's
minimum entry into an empty pool, wait for an epoch boundary, call permissionless
`epochBalanceUpdate()`, then `removeStake(attacker,0)`.

**Hard rules:** never write a mnemonic/private key into any file; never paste one
into a command; read it from `ALGORAND_MNEMONIC` in env only. Default is dry-run;
`--broadcast` requires `CONFIRM_BROADCAST=I_UNDERSTAND_ALGORAND_MAINNET` and
signing is local. No transaction is ever sent by the agent.

## Pinned state

- Chain: **Algorand mainnet** (`gen=v1`, genesis hash
  `wGHE2Pwdvd7S12BL5FaOP20EGYesN73ktiC1qzkkit8=`)
- Pinned round: **68104762** (2026-12-22T00:23:00Z)
- Registry app: **2714516089** (`5Y2WY2NT3XWORLDCN7XXS4IOKXWZHZ2EUWU7DUA65DYCRMLR5NK4KADA6Y`)
  approval hash `e8f578bc97e9ba5a4bfdce0a2f446dc438c5a134defb49b94db81cd50773333c` (6331 B)
- Pool template hash: `a1a45e1c67c03ee4bcf3c6fe614b4020d70e40516002fb7378d71e4271000f37` (4577 B)
- Targets (single-pool validators, empty pool 1, gating=0, sunset=0, rewardTokenId=0):

| Validator | Pool app | Pool address | Surplus ALGO | minEntry ALGO | Commission | Net ALGO | Epoch rounds |
|---:|---:|---|---:|---:|---:|---:|---:|
| 130 | 3070282511 | `E7SRMQHCEIGCSYFSPACDJZAGRN3AAYTMP4GUBHJJJC5BHSALWOSX3MDTOE` | 37.458664 | 500 | 1% | 37.084077 | 209,353 |
| 151 | 3103283379 | `TLRYOZHMT4MKYYSQWLG7NNDOTHQLTLSXTKRJJEUHFLGXOZF2MZFEJSGWBE` | 46.913135 | 1,000 | 5% | 44.567478 | 209,353 |
| 189 | 3359579899 | `BMZ4A4KIYU4LRCPIJWMQGOZ2M7S7Y5ILD272WXF2EEPMQG5FNTYGRWJCUM` | 8.714015 | 1,000 | 4% | 8.365454 | 89,723 |
| 17 (optional*) | 2715280153 | `NN765CHHDURWYGPXUN2EEQS5HJVCO7DQG2ZHIVLHKJP5NOLCGRIQVAC3KA` | 9.834480 | 1,000 | 7% | 9.146066 | 7,777 |

\*Target 17 has reward token ASA `2601475944` ("WOOF", `rug.ninja`); it is
excluded from the default target list. If included, opt in to the ASA before
`withdraw` (`./submit.sh optin --asa 2601475944`); its token side effect/payout is
**UNVERIFIED** on devnet and value is treated as $0.

Other empty pools with surplus (e.g. validator 172 pool 6 41,470.8 ALGO, validator
45 pool 4 4,859.4 ALGO, validator 223 pools 2–6) are **not reachable** through
`ValidatorRegistry.addStake`: `findPoolForStaker` always picks the first pool
(`pool 1`) with stake room; pool 1 has room and (for 45) 200 staker slots are
full, so the tx cannot reach later pools. See `../evidence/calculations.md`.

## Env vars (names only)

| Env | Purpose |
|---|---|
| `ALGOD_URL` | Algod REST URL; default `https://mainnet-api.algonode.cloud` (use your own node for best privacy) |
| `ALGOD_TOKEN` | Optional `X-Algo-API-Token` for a private/own node (default public node needs none) |
| `ALGORAND_MNEMONIC` | 25-word Algorand mnemonic for signing (required for `--broadcast`; never store in a file) |
| `ALGORAND_ADDRESS` | Optional sender address for dry-run/status when no mnemonic is loaded; must match mnemonic if both set |
| `CONFIRM_BROADCAST` | Must be exactly `I_UNDERSTAND_ALGORAND_MAINNET` for `--broadcast` |

## Exact commands

```bash
cd execution-campaign/reports/EX-02-reti-pooling-residual-reward/broadcast

# 0) Read-only status (no key needed): verifies genesis hash, registry/pool code hashes,
#    empty pool state, gating/sunset, surplus, min entry and epoch timing.
./submit.sh status --targets 130,151,189

# 1) Dry-run stake (simulation only; needs ALGORAND_ADDRESS or ALGORAND_MNEMONIC)
export ALGORAND_ADDRESS=<your funded Algorand address>
./submit.sh stake --dry-run --targets 130,151,189

# 2) Live stake (first of the 3 payments includes 74,100 microAlgo addStakerMbr):
export ALGORAND_MNEMONIC="<25 words in shell only>"
export CONFIRM_BROADCAST=I_UNDERSTAND_ALGORAND_MAINNET
./submit.sh stake --broadcast --targets 130,151,189

# 3) Wait until after the full-capture epoch boundary (see dated calendar below).
#    Run dry-run first; it prints WAIT until eligible or expectedReward.
./submit.sh epoch --dry-run --targets 130,151,189
./submit.sh epoch --broadcast --targets 130,151,189

# 4) Withdraw principal + captured reward:
./submit.sh withdraw --dry-run --targets 130,151,189
./submit.sh withdraw --broadcast --targets 130,151,189

# Optional target 17 only: opt in ASA first, then include 17 in target list.
./submit.sh optin --asa 2601475944 --dry-run
./submit.sh optin --asa 2601475944 --broadcast
```

Equivalent direct Python invocation:

```bash
python3 reti_stake.py --step status --targets 130,151,189
python3 reti_stake.py --step stake  --dry-run --targets 130,151,189
python3 reti_stake.py --step epoch  --broadcast --targets 130,151,189   # requires CONFIRM_BROADCAST + mnemonic
```

`reti_stake.py` requires Python 3 + `algosdk` (`pip install algosdk`).

## Preflight checks and abort conditions

- Genesis hash `wGHE2Pwdvd7S12BL5FaOP20EGYesN73ktiC1qzkkit8=` and `gen=mainnet-v1.0`
  from the block header; wrong network aborts before any build/simulation.
- Registry approval sha256 and `poolTemplateApprovalBytes` box sha256 must match
  the pinned hashes above; mismatch aborts.
- For every target: pool loaded approval hash == template; `creatorApp=2714516089`;
  `validatorId`/`poolId=1` match; validator has exactly 1 pool; `numStakers=0` and
  `staked=0`; `entryGatingType=0`; `sunsettingOn=0` (or future); pool
  `minEntryStake` matches validator config; `stakers` box exists and is 12,800 B;
  surplus > 1 ALGO. Any failure aborts.
- `stake`: sender balance ≥ sum(minEntry) + 74,100 microAlgo MBR (first stake) +
  minBalance + fee buffer; already-staked pools are skipped. Payment is
  `minEntry + 74100` for first ever stake (registry keeps MBR), otherwise
  `minEntry`.
- `epoch`: sender must be present in the pool's `stakers` box; if
  `entryRound >= thisEpochBegin`, script prints `WAIT ... next eligible boundary
  round=...` and does not call (contract would pay 0). After eligibility it prints
  `timePct`, `algoAvail`, `commission`, `expectedReward` from contract formula.
- `withdraw`: sender must have balance > 0. If validator has a reward token and
  sender is not opted into that ASA, script aborts with exact opt-in command.
- `--broadcast` requires `CONFIRM_BROADCAST=I_UNDERSTAND_ALGORAND_MAINNET` and
  `ALGORAND_MNEMONIC`. Simulation must pass before any raw transaction is signed.

## Expected output (pin 68104762; live rounds advance)

`./submit.sh status` prints for each target: surplus 37.458664 / 46.913135 /
8.714015 ALGO, net 37.084077 / 44.567478 / 8.365454 ALGO, minEntry 500 / 1000 /
1000 ALGO, epoch round length 209,353 / 209,353 / 89,723, first boundary
68,249,078 / 68,249,078 / 68,189,480 (rounds), full boundary 68,458,431 /
68,458,431 / 68,279,203, checks all true.

`stake --dry-run` prints `[dry-run SIM OK] stake validators ...` with txns/payment
amount; `epoch --dry-run` prints expected reward; `withdraw --dry-run` prints
balance + totalRewarded.

## Dated calendar (from pinned round 68104762, ~2.95 s/round; ±hours)

| Time (UTC) | Action |
|---|---|
| 2026-12-22 00:23 (pin) | Preflight/status; fund Algorand account with ≥2,500.5 ALGO (budget ~$242) |
| T0 (any time before first boundary) | `stake` into validators 130, 151, 189; entryRound = stakeRound + 320 |
| First boundary **2026-12-26 ~22:40 UTC** | 130/151 first eligible; partial reward ~68.3–68.7% of net if called now; 189 first boundary **2026-12-24 ~21:50 UTC** (~94%) |
| Full-capture boundary **2027-01-03 ~02:12 UTC** (130/151) and **2026-12-27 ~23:20 UTC** (189) | Call `epoch` after these rounds for 100% of remaining surplus (one commission); full profit ≈ 90.02 ALGO gross |
| After epoch | `withdraw` returns principal + reward to Algorand account |
| Then | Swap ALGO→USDC (Pact/Tinyman ~0.30–0.36%) or withdraw to CEX; bridge/sell to ETH (see below) |

If you call `epoch` at the first boundary, you receive the partial fraction and
must call again in a later epoch (a second commission is taken); waiting for the
full boundary is profit-maximising. Full maturity is >24 h: `maturity_gated`.

## Cross-chain funding / repatriation (ETH treasury)

- **ETH → Algorand (funding):**
  1. Primary CEX route: send ETH on Ethereum to a CEX ETH deposit address (L1 gas
     ~$0.01 at pin), sell ETH→ALGO (maker/taker 0.1%–0.6%; best-tier ~$0.24 on
     $242 at 0.1%), withdraw native ALGO to your Algorand address (withdrawal fee
     ~0.001 ALGO, minutes). KYC required; failure mode: withdrawal pause / KYC
     limit / price slippage; fallback below.
  2. Fallback non-custodial: Allbridge Core USDC Ethereum→Algorand (documented
     route; Ethereum CCTP/interface `0xb12e04683a4FC4c7c59429aa5150e0713f9B3e40`;
     service fee typically ~0.1% + relayer fee; relay minutes). **Exact quote could
     not be fetched on 2026-12-22: `https://core-rest-api.allbridge.io/chains`
     returned HTTP 500** → route/fee UNVERIFIED. Then swap USDC→ALGO on Pact
     USDC/ALGO pools (e.g. app `3662410374`, TVL ~$104k, fee 30–36 bps; at $242
     price impact <0.3%) or Tinyman v2.
- **Gas token:** ALGO is native. Keep ~0.2 ALGO (min balance 0.1 ALGO + tx fees);
  no opt-in needed for ALGO. Staker MBR 74,100 microAlgo is left in registry.
- **Algorand → ETH (repatriation):** after `withdraw` (~2,590 ALGO incl. reward):
  1. Primary CEX route: send ALGO to CEX (~0.001 ALGO), sell ALGO→ETH/USD
     (0.1%–0.6% best-tier ~$0.26), withdraw ETH to Ethereum L1 (fixed withdraw
     fee ~0.0003–0.001 ETH ≈ $0.45–$1.50; minutes–hours). All-in assumed ~$1.50
     round trip in the report; **exact CEX account fee is UNVERIFIED**.
  2. On-chain fallback: swap ALGO→USDC on Pact/Tinyman (~0.30–0.36% ≈ $0.75),
     bridge USDC Algorand→Ethereum via Allbridge (quote UNVERIFIED/API down;
     ~0.1% + relayer), swap USDC→WETH on Uniswap V3 0.05% (gas ~$0.5).
- **Net repatriated value:** primary 3-pool basket gross 90.017 ALGO ($8.69);
  less 4% APY opportunity cost 2.638 ALGO ($0.25), tx fees 1.08 ALGO ($0.10),
  MBR $0.007, funding/repatriation ~$1.50 ⇒ **≈$6.82 expected net**. At 0.6%
  retail CEX fee each way (~$2.90 trade fees + fixed) net falls near/below $5;
  use best-tier CEX/DEX route. Min all-in capital ≈ **$241.8** (2,500 ALGO
  principal + fees; < $500).

## Private mempool / front-running (Algorand)

**Algorand has no private mempool, Flashbots-style relay, or sequencer private
endpoint.** Transactions gossip to the public network before inclusion (~3 s
rounds). Mitigations:

1. Run your own algod (or a low-latency private node) and submit immediately;
   set `ALGOD_URL` to your node. Prepare unsigned/signed transactions offline
   (`--dry-run`), then submit in a single burst.
2. Stake as early as possible before the epoch boundary; do not preannounce the
   target/pool. If a copycat stakes first, reward is shared pro-rata by stake
   balance; you can still `removeStake` to recover principal if the expected
   profit turns negative.
3. Split across the three target pools; monitor `stakers` box and validator
   config. Validator owner/manager can call `removeStake(attacker,0)` to refund
   your principal and deny the bonus (no principal theft); percentToValidator is
   fixed and cannot be raised, but gating/sunsetting changes only affect new
   stakes.
4. `epochBalanceUpdate()` is permissionless and pays the current sole staker even
   if a third party calls it; the only race is being the first staker.

## Failure / rollback

- Stake tx fails: your submitter account only loses the ~0.001–0.1 ALGO tx fee;
  no principal moves. Re-run `status` and `stake --dry-run`.
- Stake lands but you change your mind: call `withdraw` after advance/anytime;
  `removeStake(sender,0)` returns principal + any already-credited reward
  (validator owner can also remove you with principal refund).
- Epoch tx fails / too early: script prechecks eligibility; retry after the
  boundary. If `epoch` ran at a partial boundary, call again after the next
  boundary to collect the remainder (second commission applies).
- Withdraw fails due to ASA reward token (target 17): opt in to ASA
  `2601475944` first, then retry `withdraw`.
- If an existing staker/app change invalidates empty-pool preconditions, abort;
  do not stake.
