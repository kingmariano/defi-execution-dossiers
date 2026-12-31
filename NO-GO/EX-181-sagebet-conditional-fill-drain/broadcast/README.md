# EX-181 — SageBet `Market._fillOrdersShares` conditional-fill drain (Arbitrum One, chainId 42161)

**Verdict: NO-GO (`no_go`)** — the bug is real and fork-proven at block **536389736**
(2026-12-24T20:36:00Z, hash `0xef9a3daba0c71d48a635f9b7a404c095bd8ed03843d4b251d682404162b1b854`),
but the extractable value is below the campaign's $5 GO floor:

- Fork-proven gross drain from M0–M3 = **1,823,602 raw USDC.e ($1.823602)** (same as dossier at pin; PoC
  amounts). Optimized boundary F values (453,829 / 971,240 / 972,080 / 972,283) increase gross to
  1,831,528 raw ($1.831528), still < $2.
- Active USDC.e collateral across all 53 SageBet markets = **1,920,899 raw ($1.920899)** (M0–M3 $1.920883 +
  $0.000016 dust); hard ceiling < $2. Two inactive markets hold $14.793106 (0xe8FB...) and $1.846155
  (0xD0fB...), but `isMarketActive()==false` blocks every trading path with `E1`, and `toggleMarketStatus()`
  is `onlyOwner` (Safe `0x35475f...`). No unprivileged trigger.
- Economics from ETH treasury (ETH at pin $1,537.77): gross $1.823602 − exit swap (190 raw; 0.01% pool) − Across
  native-USDC fee to Ethereum (19,698 raw = $0.019698 at latest quote; varied $0.0197-$0.025) − execution gas
  3,561,108 @ 20,098,000 wei = 0.00007157 ETH = $0.11006 − funding bridge fees + source L1 gas ~$0.057 ≈
  **$1.636 net direct** (≈$1.664 with Aave flashloan; optimized boundary F +$0.0079 → best-case ≈$1.67) (< $5).
- No privileged role, no victim, no oracle/wait; executable immediately, but profit <$5. **Do not broadcast
  for profit.** Package kept complete/guarded for auditability. Confirmation string:
  `YES_I_UNDERSTAND_EX181`.

## Addresses (Arbitrum One, chainId 42161, pinned block 536389736)

| Role | Address |
|---|---|
| Shared ConditionalTokens (Gnosis CTF) | `0x4D47db23E76c529C0651646633eef69FCe202Ef1` |
| Bridged USDC.e (6 dec) | `0xFF970A61A04b1cA14834A43f5dE4533eBDDB5CC8` |
| Native USDC (6 dec) | `0xaf88d065e77c8cC2239327C5EDb3A432268e5831` |
| M0 (balance 1,749,647 raw) | `0x7a67A8d70F3316F608519F5AAC3fAfd52e41BE7A` |
| M1 (balance 58,372 raw) | `0x5fddE22b3a6a5B15059f47844f04424D7d981915` |
| M2 (balance 56,641 raw) | `0x77da7f75A998c0Bba3dDe2507393cBAE9B56f20d` |
| M3 (balance 56,223 raw) | `0x6Cf33B87D9818a6135751646c553a8D5F59b13eF` |
| Inactive market (14,793,106 raw USDC.e, blocked) | `0xe8FB5b50E3eFC3fc61d467BBA420d3f82f96e1A1` |
| Inactive market (1,846,155 raw USDC.e, blocked; omitted by dossier) | `0xD0fB78baF051C03E5fF723A1eCC9402a26Dd3398` |
| G7 MarketFactory | `0xd350c2B3D8EB1de65Cfa68928EA135EdA88326B6` |
| Owner Safe (threshold 1) | `0x35475f6661a911c1448048344B3597bA6B13f28A` |
| Aave V3 Pool (flashloan provider) | `0x794a61358D6845594F94dc1DB02A252b5b4814aD` |
| Aave aToken USDC.e (liquidity) | `0x625E7708f30cA75bfd92586e17077590C60eb4cD` |
| Uniswap V3 USDC.e/native USDC 0.01% pool | `0x8e295789c9465487074a65b1ae9Ce0351172393f` |

Explorer: https://arbiscan.io/address/0x7a67A8d70F3316F608519F5AAC3fAfd52e41BE7A

Deployed Market runtime codehash (M0–M3, same cluster): 19,729 B
`0x14653a5413b0ad001585c0f286cc722520d0e11c9e8442b84d33c8681a5d4786` (unchanged from dossier inventory).

## Files

- `foundry.toml`, `lib/forge-std/` (vendored; unlisted) — solc 0.8.24 build config.
- `test/FreshPinProof.t.sol` — re-derives M0–M3 drain (+1,823,602 raw) and inactive-market negative control (`E1` revert) at pin 536389736.
- `test/AaveFlashProof.t.sol` — atomic Aave V3 `flashLoanSimple` for 1 USDC.e: live aToken liquidity 473,669,658,682 raw ($473,669.66), premium 5 bps = 500 raw, repay succeeds, net +1,823,102 raw after premium.
- `test/ExitLiquidity.t.sol` — direct Uniswap V3 0.01% USDC.e→native USDC swap: 1,831,528 raw in → 1,831,338 raw out (fee+impact 190 raw).
- `script/Exploit.s.sol` — Foundry script using `vm.startBroadcast` from env `PRIVATE_KEY`; preflights chain 42161, codehash, active, fee 15,000, minAmount 10,000, exact balances, sender USDC.e/ETH; executes all four markets.
- `run.sh` — preflight + dry-run default (fork proof, no key needed); broadcast requires `--broadcast`, `CONFIRM_BROADCAST=YES_I_UNDERSTAND_EX181`, `PRIVATE_KEY`, `PRIVATE_RPC_URL`.
- `submit.sh` — guarded wrapper delegating to `run.sh`.
- `unsigned_txs.json` — calldata templates (no keys).

## Environment variables (names only)

| Name | Required | Meaning |
|---|---|---|
| `RPC_URL` | yes | Arbitrum One RPC (chain id 42161); archive state supporting pin 536389736 for fork test |
| `PRIVATE_KEY` | broadcast only | Broadcaster key from env only; never echo/store |
| `PRIVATE_RPC_URL` | broadcast only | Trusted/MEV-protected Arbitrum RPC (no public pending-tx mempool) |
| `MIN_USDC_BALANCE` | no (default 464000) | Minimum sender USDC.e working capital (raw; 0.464 USDC covers M0 first) |
| `CONFIRM_BROADCAST` | broadcast only | must equal `YES_I_UNDERSTAND_EX181` |
| `FORK_BLOCK` | test no | optional fork block override for `FreshPinProof`, `AaveFlashProof`, `ExitLiquidity` (default pin 536389736 for FreshPinProof; use recent block if public RPC pruned) |

## Exact commands

```bash
cd execution-campaign/reports/EX-181-sagebet-conditional-fill-drain/broadcast
export RPC_URL="<archive Arbitrum One RPC supporting block 536389736>"
./run.sh                                       # DRY-RUN: preflight + FreshPinProof fork test (no key)
# Optional flashloan proof at a recent block:
# FORK_BLOCK=<recent block> RPC_URL="$RPC_URL" forge test --match-path test/AaveFlashProof.t.sol -vv
# Broadcast path (needs >=0.464 USDC.e + ~0.0002 ETH gas; expected net ~$1.64 < $5):
# export PRIVATE_KEY="0x..."                   # env only
# export PRIVATE_RPC_URL="<trusted Arbitrum RPC>"
# CONFIRM_BROADCAST=YES_I_UNDERSTAND_EX181 ./run.sh --broadcast
```

Expected dry-run output at pin: `test_sagebet_conditional_fill_drain_fresh_pin` PASS with total delta
`1823602` raw; `test_negative_control_inactive_market_blocked` PASS (revert `E1` on inactive 0xe8FB...).
Fork logs: `evidence/fork_fresh_pin.log`, `evidence/aave_flashloan_fork.log` (block 536391977),
`evidence/exit_liquidity_fork.log` (block 536393809).

## Abort conditions (run.sh/script enforced)

- Chain id != 42161; any of M0–M3 `isMarketActive()==false`, `fee()!=15000`, `minAmount()!=10000`, deployed
  codehash != `0x14653a54...`, USDC.e balance != pinned expected values (1,749,647 / 58,372 / 56,641 / 56,223).
- Sender USDC.e < `MIN_USDC_BALANCE` (default 464,000 raw) or sender ETH < 0.0002 ETH.
- Missing `--broadcast` or `CONFIRM_BROADCAST != YES_I_UNDERSTAND_EX181`; missing `PRIVATE_RPC_URL` on broadcast.
- Post-drain sender balance delta < 1,800,000 raw reverts inside script (state changed/unexpected fill).

## Private mempool / ordering

Arbitrum One is an L2 with a centralized sequencer; there is no public Ethereum-style pending-tx mempool and no
canonical Flashbots Protect / MEV Blocker Arbitrum builder relay (bloXroute/other Arbitrum protected RPC support
UNVERIFIED). Submit via a trusted/MEV-protected Arbitrum RPC in env `PRIVATE_RPC_URL` (or direct sequencer
`https://arb1.arbitrum.io/rpc`); never use a public mempool for a signable profitable tx. Copycat analysis: the
conditional `limitOrderSell` sequence is fillable by anyone who sees it; a copycat could replicate the same
self-backed pair and take the same ~$1.82 from the four markets before us. Mitigation: keep it atomic in one
sender tx (script bundles sequentially; EOA-only immutable target) and submit privately; worst-case loss if
front-run is gas (<$0.15) because M0–M3 balances are consumed by copycat and our post-drain guard reverts.

## Cross-chain funding and repatriation (ETH treasury)

- **ETH → Arbitrum One:** native ETH is gas token. Across 0.001 ETH → 0.000995414 ETH, fee 0.000004586 ETH
  (~$0.0070), ~2s, minDeposit 0.000324 ETH. Canonical fallback: Arbitrum One Delayed Inbox on Ethereum
  `0x4Dbd4fc535Ac27206064B68FfCf827b0A60BAB3f` (~10-15 min, L1 gas only) or CEX withdrawal.
- **Capital USDC.e:** Across Ethereum USDC → Arbitrum USDC.e: 1.0 USDC → 0.994104 USDC.e, fee 0.005896 USDC
  ($0.0059), ~1s, minDeposit 0.500104 USDC. Alternative: bridge ETH and swap to USDC.e on Arbitrum, or use Aave
  flashloan so no upfront USDC.e principal is needed (only ETH gas).
- **Arbitrum → ETH treasury:** Across does **not** route USDC.e directly (`Route is not enabled`). Exit path:
  swap USDC.e → native USDC on Uniswap V3 0.01% pool `0x8e295789c9465487074a65b1ae9Ce0351172393f`
  (17.03M USDC.e / 10.37M USDC; 1,831,528 raw → 1,831,338 raw, loss $0.00019), then Across native USDC
  Arbitrum → Ethereum USDC: 1,823,412 raw → 1,803,714 raw, fee 19,698 raw ($0.0197; another earlier quote was
  25,035 raw), fill ~7s, minDeposit 500,118 raw. Alternative: swap USDC.e→WETH via Uniswap V3 0.05%
  `0xC31E54c7a869B9FcBEcc14363CF510d1c41fa443` (136.1M USDC.e reserve), then Across WETH/ETH → ETH
  (0.00115 ETH → 0.001131905 ETH, fee 0.000018095 ETH ≈ $0.0279, fill 6s). Fallback canonical 7-day
  withdrawal via Arbitrum Outbox (L1 claim gas). Net at target size ≈ **$1.80 on Ethereum before gas**.

## Rollback / partial-failure plan

- All market calls are reversible only by revert; no user funds besides working USDC.e and gas are at risk.
  If M0 succeeded but M1 fails, the M0 gain (+1,705,604 raw less 10,000 cost) is already in sender; stop and
  bridge/exit remaining USDC.e; do not retry partially filled markets without fresh state read.
- If a self-backed conditional bid is left unfilled, it stays as a resting bid backed by outcome tokens in the
  Market; the sender can `cancelOrder` only with exact `prevBestOrderId`, or sell outcome tokens via `marketSell`.
- Worst-case loss: ~$0.15 gas + $0.464 working capital if a transient revert strands approvals/tokens; all
  USDC.e remains owned by sender/market contracts, recoverable by order cancellation/trading.

## Non-negotiable NO-GO facts

1. Bug real and live at fresh pin 536389736 (same as dossier pin 536135000 inventory); M0–M3 drain verified
   on fork (+1,823,602 raw; optimized boundary +1,831,528 raw).
2. Active USDC.e across all 53 markets is only 1,920,899 raw ($1.920899); inactive 0xe8FB (14.79 USDC) and
   0xD0fB (1.85 USDC, omitted by dossier) are owner-gated (`isMarketActive=false`, toggle onlyOwner Safe).
3. All-in net from ETH treasury ≈ **$1.64** direct (gross $1.82 − gas $0.110 − swap/bridge $0.020 − funding ~$0.057),
   far below the $5 GO threshold; min capital fits $500 but economics fail.
4. Flashloan is feasible (Aave V3 USDC.e, 473.67M liquidity, 5 bps = $0.0005 on 1 USDC) but unnecessary for
   capital because direct working capital is $0.464; flashloan cannot raise revenue above the $1.9209 collateral cap.
