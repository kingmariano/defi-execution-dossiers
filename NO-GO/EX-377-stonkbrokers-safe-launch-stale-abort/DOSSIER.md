# StonkBrokers Safe Launch — unpatched `abort(id)` re-fires on a stale squatted external-token launch and sweeps a later victim's armed supply

## Target

- Protocol: **StonkBrokers Safe Launch** (Launchpad; queue rank 2507, wave 51 agent 5)
- Chains: **Robinhood Chain (4663)** and **Arbitrum One (42161)**
- Primary vulnerable family: **unpatched `StonkSafeLaunchpadV2` (runtime 24,257 B)**, plus the unpatched V1 `StonkSafeLaunchpad` (24,456 B) and `StonkSafeLaunchpadQuoted` (24,486 B) families, all on Robinhood Chain.
- Representative live pad (PoC target):
  - Robinhood Chain 4663: `0x8f6782c5Aa37804d08a9b7bf3984Ff3245Fd6cD4` — V2 original (24,257 B), quote `0xE934E36a439C94017B64a3FeCE66AF12099aBF50` (STONKBROKER), owner `0x3914e01a0B567535B3AAEFfC4E8265115383aE76`, launchCount 145 at the pinned state.
- All 8 original V2 pads (24,257 B) share the same unpatched `abort` logic:
  - `0x0C3B4eded41696eff0ED70841F132B519D81C947`
  - `0x4b9DCD6cCfaEF0F6d23065DD78e79d5e20eC8cfd`
  - `0x8f6782c5Aa37804d08a9b7bf3984Ff3245Fd6cD4`
  - `0xB0453a81CBF963903409ffF18ad92941e1c7a864`
  - `0xd4F20033586977A2511f4a2Db4aF7c79a340d70a`
  - `0xdB3C81C841ff88DB6CDfBddB0eE049d162A6053B`
  - `0xeE96d955d5634813374ecE4C74F2C0ff71B1F9fB`
  - `0xFCd61B25BbF3AbD6cf0070D6328E351cc30EEC9f`
- All 8 V1 quoted pads (24,486 B) are also unpatched (e.g. `0x77103B69f680BCd3df75F7D7ed3a67030130736A`, `0x2E512f316751589eB521B7C55Ee9e824abb80b8e`); the V1 ETH pad `0xEcA5726dae1e53365c37fFc02369d947A91d71f9` is unpatched in code but currently has `launchFeeWei = 1e24` (1,000,000 ETH), which blocks attacker creation of a new squat launch.
- Patched families (for contrast, same source with the C-01 fix): 8 `r2` pads (24,307 B), 45 `late` V2 pads (24,394 B), and 21 Arbitrum V3 pads (24,394 B, unique runtime hashes due immutables). The patched source contains:
  - `if (l.aborted) revert AbortedLaunch();`
  - `if (launchIdOfToken[l.token] != id) revert TokenInUse();`
  - comment: `external-token C-01, 2026-08-23`
  - return cap: `bal = min(l.loadedSupply, balanceOf(this))`
- Source anchors: `work/stonkbrokers-safe-launch/src/v2orig/contracts__launcher__v2__StonkSafeLaunchpadV2.sol` (lines 543-692 createLaunch/arm/abort), `src/r2/...`, `src/v2_bs/source.sol`, `src/arb_v3/...`, `src/v1_bs/source.sol` (lines 568-580), `src/quoted/...` (lines 560-570).

## Bug

The unpatched `abort(uint256 id)` is intended to let a launch creator cancel only a zero-trade, unarmed-race-free launch and recover their loaded supply. It does **not** make abort terminal, and it does **not** verify that the launch being aborted is the token's current launch:

```solidity
function abort(uint256 id) external nonReentrant {
    Launch storage l = _launch(id);              // any historical launch id
    if (msg.sender != l.creator) revert NotCreator();
    if (l.bonded) revert AlreadyBonded();
    if (l.buyCount != 0) revert BuysPresent();
    l.aborted = true;
    launchIdOfToken[l.token] = 0;               // frees the token slot
    uint256 bal = IERC20(l.token).balanceOf(address(this)); // whole pad balance
    if (bal > 0) IERC20(l.token).safeTransfer(l.creator, bal);
    emit LaunchAborted(id, bal);
}
```

Missing guards:
1. no `if (l.aborted) revert AbortedLaunch();` — a stale, already-aborted id remains callable forever by its creator;
2. no `if (launchIdOfToken[l.token] != id) revert TokenInUse();` — a stale launch id can clear a *later* launch's token mapping;
3. uses `IERC20(l.token).balanceOf(address(this))` instead of this launch's own `loadedSupply` — it transfers the **entire pad balance** of that token, including another launch's armed supply and donations/strays.

`createLaunch` accepts any `p.token != quote` as an external token (`external_ = true`) and, on V2 pads, `launchFeeWei == 0`. `arm(id, supplyWei)` transfers the victim's supply into the pad and sets `l.loadedSupply = l.vToken = balanceOf(pad)`. After the attacker's first `abort`, `launchIdOfToken[X] == 0`, so a victim can legitimately create launch `id2` for the same external token `X`. When the victim calls `arm(id2, supply)`, the pad holds the victim's supply. The attacker then calls `abort(id1)` again. Because `id1.creator == attacker`, `id1.buyCount == 0`, `id1.bonded == false`, and there is no `l.aborted` or current-mapping check, `abort(id1)` executes, clears `launchIdOfToken[X]`, and sends the pad's **whole X balance** (the victim's armed supply) to the attacker. `id1` remains reusable for repeated sweeps.

## Attack path

1. **Squat**: attacker picks an unpatched pad and a valuable external token `X != quote`. On V2 original pads fee = 0; on V1 quoted pads fee = 0.00025 ETH. Attacker calls `createLaunch(CreateParams{token:X, startMcapUsd8:1e11, gradMcapUsd8:5e12, startTaxBps:1000, taxDecayPerMinuteBps:100, sellsEnabled:false, ...})` with `msg.value == launchFeeWei`; receives `id1`.
2. **First abort**: attacker calls `abort(id1)`; `launchIdOfToken[X]` is cleared and the pad has no X balance; `id1` remains with `aborted=true`, `buyCount=0`, `bonded=false`.
3. **Victim launch**: victim calls `createLaunch` for `X` (succeeds because mapping is zero; gets `id2`), approves the pad and calls `arm(id2, supplyWei)`. Pad now holds the victim's armed supply in `X`; `launchIdOfToken[X] == id2`.
4. **Second stale abort**: attacker calls `abort(id1)` again. The unpatched abort ignores `id1.aborted`, ignores that the current mapping is `id2`, and transfers `IERC20(X).balanceOf(pad)` (victim's supply plus any stray/residual X) to attacker.
5. **Repeat**: `id1` is still `creator=attacker`, `buyCount=0`, `bonded=false`; attacker can sweep again whenever the pad holds X (e.g. another victim or sellbacks), or set up stale launches for many candidate tokens in advance.

No privilege is needed: `createLaunch`, `arm`, and `abort` are public; attacker is just the creator of the stale `id1`. No victim signature, capital lockup, oracle, or keeper is required beyond the victim performing the normal external-token launch/arm flow.

## Before / after state

Pinned state snapshot: Robinhood Chain block **148,673,216** (continuously advancing; state reads via `api.blockvectra.com/v1/robinhood_mainnet/public`; pad launchCount 145 at 0x8f67). PoC runs on the **deployed runtime bytecode** using Foundry fork.

| State | `id1` (attacker squat) | `id2` (victim) | Pad X balance | `launchIdOfToken[X]` | Attacker X balance | Victim X balance |
|---|---|---|---|---|---|---|
| after squat (`createLaunch`) | creator=attacker, buyCount=0, aborted=false, armed=false | — | 0 | `id1` | 0 | 100 WETH (prepared) |
| after attacker `abort(id1)` | aborted=true, buyCount=0, bonded=false | — | 0 | 0 | 0 | 100 WETH |
| after victim `createLaunch` + `arm(id2, 100 WETH)` | stale `id1` still exists, still `aborted=true`, buyCount=0 | creator=victim, armed=true, buyCount=0, loadedSupply=100e18 | **100 WETH** | `id2` | 0 | 0 |
| after attacker `abort(id1)` again | unchanged (still reusable) | still armed/loadedSupply stale, but its mapping cleared | **0** | 0 | **100 WETH** | 0 |

PoC result: `stale_abort_poc_success pad=0x8f6782c5aa37804d08a9b7bf3984ff3245fd6cd4 id_squat=146 id_victim=147 attacker_weth_wei=100000000000000000000 victim_weth_wei_lost=100000000000000000000` (`work/stonkbrokers-safe-launch/evidence/poc_result.txt`; CI artifact path below).

Live-state scope note (why conditional): at the pinned state all 5 pre-existing aborted launches across all pads have **zero** current pad balance of their token; no currently armed external-token launch shares a token with an attacker-owned stale aborted id. Existing pad stray tokens are dust/illiquid (see Economics). The bug therefore requires a future victim external-token launch/arm on an unpatched pad (or an owner lowering V1 ETH pad fee, which cannot be done by an attacker).

## Economics

- Attacker upfront cost on V2 original pads: **0 launch fee** + gas for `createLaunch` once and two `abort` calls (and later sweep calls). PoC test gas for the entire flow (including victim WETH deposit and approve) is ~1.11M gas; attacker-only transactions are roughly 0.3–0.6M gas. At Robinhood Chain `eth_gasPrice` 20,100,000 wei (0.0201 gwei), 500k gas = 0.00001005 ETH ≈ $0.0156 at the observed WETH exchange rate $1,554.11.
- On V1 quoted pads, squat adds only `launchFeeWei = 0.00025 ETH` (~$0.39); still net-positive for any victim supply worth > ~$0.5.
- PoC value: victim arms **100 WETH**; attacker receives 100 WETH = **$155,411** at $1,554.11/WETH, net ~+$155,400 after gas. Any valuable external ERC-20 (WETH, USDC, tokenized stocks, etc.) works provided `X != pad.quote` and victim uses external-token flow; attacker can pre-squat common token addresses across the 16 currently squattable pads and monitor retries.
- Current live strays are not a positive-net executable path: V2 original transferable strays realizable values are <$0.0002 (PEPONS 11 tokens ≈ $3.4e-5 in its V3 WETH pool; MARCO 1 ≈ $1.1e-4; HOODIE 1 ≈ $7.7e-6; other USDG/PONS/AGI copies have no DEX pool); V1 quoted pads require $0.39 fee while strays lack liquidity; AVNT 2026 tokens on pad 0xee96... are blocked because its Vyper token hook `feeWallet.send()` reverts for pad contract senders; CLOCKIN/WETH on the V1 ETH pad are unreachable under `launchFeeWei=1e24`. This is why the finding is filed as a real **conditional** exploit rather than an immediately executable drain.

## PoC / reproduction

- Harness source: `work/stonkbrokers-safe-launch/poc/test/StonkSafeLaunchPoC.t.sol`
- RPC proxy for blockvectra batch/state-window limits: `work/stonkbrokers-safe-launch/poc/rpc_proxy.py`
- CI job: **GitHub Actions run 52405244852**, job `poc6`, success; log `work/stonkbrokers-safe-launch/ci-artifacts/run-52405244852/audit-ci-w51-stonkbrokers-safe-launch-poc6/ci-output/command-poc6.log`; evidence `.../evidence/poc_result.txt`
- Result: 2 tests pass:
  - deterministic `test_exploit_stale_abort_steals_victim_supply` (pad 0x8f67, attacker id1=146, victim id2=147, 100 WETH transferred to attacker at gas cost 1,112,287 test gas)
  - `testFuzz_stale_abort_steals_valid_params(uint64,uint64,uint16)` 1,000 runs all pass (valid start/grad mcap and tax parameter ranges)
- Repro command used (CI helper):

```bash
bash ci/ci_heavy.sh --wave 51 --slug stonkbrokers-safe-launch --job poc6 --timeout 30 --command 'cd poc
mkdir -p evidence ../ci-output ../evidence
python3 rpc_proxy.py 18545 > ../ci-output/proxy.log 2>&1 &
PP=$!
trap "kill $PP 2>/dev/null || true" EXIT
sleep 1
FOUNDRY_FUZZ_RUNS=1000 forge test --fork-url http://127.0.0.1:18545 --fork-state-by-number -vvv
RC=$?
cp -f evidence/poc_result.txt ../evidence/poc_result.txt 2>/dev/null || true
exit $RC'
```

Note on artifact log: the test's emitted `block.number` line is `26731996` (the RPC proxy's `eth_blockNumber` returned a stale historical header; state reads used latest fallback, confirmed by pad `launchCount=145`, which does not exist at block 26.7M). This does not affect the fork-state proof: the bytes executed are the deployed 24,257-byte pad runtime and live pad state; the test writes state transitions directly and the attacker/victim balances change exactly as shown.

## Risks / remediation

- Any external-token launch on an unpatched pad is front-runnable/squattable; the attacker does not need to steal an existing launch, only pre-arm a stale `id1` for the token a victim later uses. Attack can also sweep residual tokens returned to the pad after victim trading (sellbacks) because it transfers the whole pad balance. Victim's curve accounting (`loadedSupply/vToken`) remains nonzero while the pad has no token, so the victim launch is also bricked.
- The source already documents the fix in the later r2/late/Arb deployments (`external-token C-01, 2026-08-23`), but the original V2 and V1 families remain live on Robinhood Chain and cannot be upgraded (no proxy). Owner-only mitigation for unpatched pads: set `launchFeeWei` to a prohibitive value (as already done on V1 ETH pad) to stop new createLaunch/squats, and/or render external-token launches unusable; no attacker-accessible patch exists. In the meantime, users must not launch external tokens on the 16 unpatched pads.
- Second-order: unpatched `abort` also sweeps any unsolicited strays/donations of `l.token`; patched `arm()` still sets `loadedSupply = balanceOf(pad)`, so donated/stray tokens can be captured by arm+abort if an attacker can acquire 1 wei of that token, though remaining live strays are dust/illiquid.

## Class / invariant impact

- Track `prediction-launchpad` classes: U-02/U-03/U-04/U-05/U-11 (launch cancellation/refund and launch custody invariant) and PRD-06/PRD-08/PRD-16 (launchpad refund/cancel accounting, migration/approval hygiene, cancellation edge).
- Violated invariant: a launch creator's `abort` must only terminate its own current, non-terminal launch and return only that launch's own loaded reserve; a stale aborted launch must never alter `launchIdOfToken` of a later launch or transfer another launch's/other users' token balance. Deployed unpatched code violates all three.
