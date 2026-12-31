# EX-368 — Kava Football Club `depositToken` sandwich — guarded broadcast package

**Verdict: NO-GO (`no_go`) — conditional on an external public victim; do not broadcast blindly.**
`EventCenter.depositToken(uint256,address)` swaps via the Kapaswap/Equilibre USDT/LION pair with
`amountOutMin = 0`, but there is no profit without a third-party victim transaction. At fresh pin
**24,179,200** (Kava EVM, chain id 2222):
- 1,000 USDT public victim + 500 USDT front-run: **+67.261779 USDT** conditional gross (fork-proven).
- No victim: **−27.543674 USDT** per 500 USDT round trip.
- Self-manufactured "victim" (attacker calls depositToken): **−115.616479 USDT** loss.
- `EventCenter` emitted 0 logs over the prior 3,700 blocks (~1.7 h); a victim cannot be manufactured
  or forced. There is no private mempool/bundle or cross-tx atomic flashloan on Kava EVM.

## Attack sequence (only with an observed public victim tx)

1. On a fork/private node, detect a pending public `EventCenter.depositToken(amount, USDT)` victim tx.
2. Tx 1: attacker calls `KavaSandwich.frontRun(usdtIn)` — pulls USDT from operator, transfers to pair,
   receives LION (pair charges 0.4% swap fee sent to `0xd25004207F7b11BF0f4677c9250C059Fb45dAaD4`).
3. Victim's `depositToken` executes its unbounded USDT→LION swap at the worse price and credits the
   victim fewer LION.
4. Tx 2: attacker calls `KavaSandwich.backRun(minUsdtOut)` — sends all LION to pair (5% LION transfer
   tax burns/forwards ~5%, net 95% reaches pair), swaps back to USDT and sends USDT to operator.

## Addresses (Kava EVM, chain id 2222)

| Role | Address |
|---|---|
| EventCenter proxy (beacon proxy) | `0xa07deE8FF35fE2e2961a7e1006EAdA98E24aE82E` |
| EventCenter beacon | `0xe6cf47212b7ec22799c52e6c0ebe3f022ea3870f` |
| EventCenter implementation | `0x62aC688aa6A6937A2f728E9baC0c6154824E1994` |
| Implementation code hash | `0x01d815f55a25f0ea4c92bfca429efa7300f4860086bb114b8b294e3adfe7bb67` |
| Proxy code hash | `0x13a09e8662be97d480bce3134e76708d34c6142af963477d0ed0069e67d7e1df` |
| USDT (6 dec) | `0x919C1c267BC06a7039e03fcc2eF738525769109c` |
| LION (18 dec, 5% transfer tax) | `0x990e157fC8a492c28F5B50022F000183131b9026` |
| USDT/LION pair (token0 USDT, token1 LION) | `0xa3c6a2f6d67354f43A0b5eC9E46467822750968C` |
| Equilibre router / pair fee receiver | router `0xA7544C409d772944017BB95B99484B6E0d7B6388`; fee `0xd25004207F7b11BF0f4677c9250C059Fb45dAaD4` |
| Stargate Kava USDT pool / Ethereum USDT pool | `0x41A5b0470D96656Fb3e8f68A218b39AdBca3420b` / `0x933597a323Eb81cAe705C5bC29985172fd5A3973` |

Explorer: https://kavascan.com/address/0xa07deE8FF35fE2e2961a7e1006EAdA98E24aE82E

## Env vars (names only — never commit values/keys)

| Env | Purpose |
|---|---|
| `PRIVATE_KEY` | 0x key read only by Forge `vm.envUint`; never printed |
| `KAVA_RPC_URL` or `RPC_URL` | Kava EVM read/simulation RPC (chain id 2222) |
| `STEP_CODE` | `deploy` \| `front` \| `back` |
| `HELPER_ADDRESS` | deployed `KavaSandwich` address (required for front/back) |
| `USDT_IN` | front-run USDT raw6; default `500000000` (500 USDT) |
| `MIN_USDT_OUT` | back-run min USDT raw6; default `0` (raise in live use) |
| `CONFIRM_BROADCAST` | `YES` for live broadcast only |
| `ACKNOWLEDGE_VICTIM_DEPENDENCY` | `YES` — confirms NO-GO victim dependency acknowledged |
| `VICTIM_TX_HASH` | hash of observed public victim `depositToken` tx (required for broadcast) |

## Exact commands

```bash
cd execution-campaign/reports/EX-368-kava-football-club-deposit-token-sandwich/broadcast
set -a; . ../../../../.env; set +a
export RPC_URL="${KAVA_RPC_URL:?set a Kava EVM RPC (chain id 2222)}"
export PRIVATE_KEY="${PRIVATE_KEY:?key in env only}"

# 1) DRY-RUN default: 7 fork tests at block 24179200 + script preflight (no tx)
./run.sh --dry-run

# 2) ONLY after observing a real public victim depositToken tx and reviewing ordering:
export STEP_CODE=deploy
DRY_RUN=0 CONFIRM_BROADCAST=YES ACKNOWLEDGE_VICTIM_DEPENDENCY=YES \
VICTIM_TX_HASH="0x<victim-tx-hash>" ./submit.sh --broadcast
# export HELPER_ADDRESS=<from deploy receipt>; export STEP_CODE=front; approve + frontRun
# ... victim tx lands ...
# export STEP_CODE=back; export MIN_USDT_OUT=<min>; backRun
```

## Expected output (dry-run)

`forge test --fork-url "$RPC_URL" --fork-block-number 24179200 -vv` -> **7/7 PASS**:
- pin reserves USDT `9638921871`, LION `1156643312389432468144316`;
- LION transfer tax verified 5% (`9500e18` received of `10000e18` sent);
- baseline victim 1,000 USDT credited `108323949448210736015828` LION;
- 500 USDT front / 1,000 USDT victim: front LION `56822808432389995396450`, victim
  `98394764162915978381330`, back USDT `567261779`, **profit `67261779` raw = 67.261779 USDT**;
- no-victim round trip: final `472456326` raw -> loss `27543674` raw (27.543674 USDT);
- self-deposit negative control: final `1384383521` raw of 1,500 USDT -> loss `115616479` raw.

## Preflight checks / abort conditions

1. Chain id must be 2222; EventCenter implementation codehash must equal `0x01d815...`.
2. `submit.sh --broadcast` aborts unless `CONFIRM_BROADCAST=YES`, `ACKNOWLEDGE_VICTIM_DEPENDENCY=YES`,
   non-empty `VICTIM_TX_HASH`, and `STEP_CODE` set.
3. Script aborts in live mode without those env confirmations/helper for front/back.
4. Do not front-run unless the victim tx is actually observed in the pending mempool and you can land
   immediately adjacent; otherwise abort. Check pair reserves immediately before `front`; if depth moved
   materially, recompute `USDT_IN`/profit or skip.
5. If front-run profit projected at live reserves is < gas + expected loss, abort.

## Private mempool / ordering / copycats

- **No private mempool or bundle endpoint exists on Kava EVM** (Cosmos SDK/CometBFT; ~1.7–2 s blocks).
  Mitigation: submit through your own/dedicated low-latency Kava RPC/validator path, pre-sign both legs,
  and monitor pending txs; public RPC gossip exposes the front leg to copycats who can front-run it or
  race the back-run. There is no Flashbots Protect/MEV Blocker for Kava.
- Copycat analysis: a searcher seeing the 500 USDT front leg can either copy the front-run (worsening
  the victim price and taking your spread) or back-run your front leg before the victim (causing your
  round trip loss ~27.54 USDT). Worst-case loss on committing the front leg without a victim is
  ~27.54 USDT per 500 USDT plus 5% LION inventory exposure (~$500 in LION/USDT before back-run if back
  tx fails) and gas.

## Rollback / exit plan

- If front tx lands but no victim arrives: immediately call `backRun(minOut)` to unwind. At pin this
  costs ~27.54 USDT on 500 USDT front (0.4% pair fee + 5% LION tax + price impact). Do not hold LION.
- If the helper back-run fails/reverts: operator can call `backRun` again; helper holds only LION and
  operator is immutable; no admin elsewhere. LION can also be sold manually on the USDT/LION pair
  (remember 5% transfer tax).
- If front reverts: no position, gas only (~0.2–0.5m gas at 1 gwei = 0.0002–0.0005 KAVA ≈ $0.00001).
- If victim beats front or front doesn't land before victim, skip/back out only if a front leg exists.
- Bridge/funding: Stargate USDT Ethereum pool `0x933597a3...` -> Kava pool `0x41a5b047...` (147,077
  USDT liquidity verified on-chain); KAVA gas via Equilibre USDT/WKAVA pair `0xbe87f2e8...` + WKAVA
  `withdraw(uint256)` or Squidrouter; reverse route Kava USDT -> Ethereum USDT. Exact Stargate fee is
  UNVERIFIED (~$1–$5 assumed).
