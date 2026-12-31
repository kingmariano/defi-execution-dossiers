# EX-291 — UNVERIFIED / limitations

1. **Unverified source of wrapper collectors:** `0xf7f49CfC7c7935bd4aaA22706213C7AAB52aC98C`
   (collector1, 3,237 B), `0xc4D601506911539965184A6503bA641ae7A6b2D0` (collector2, 652 B),
   `0xa3A135...` and `0x3030B7...`, and distributor `0x6845ad29fd28c0783d1167e48f17762f91e1e489`
   have no verified source on Blockscout. Their runtime bytes are unchanged between PoC block
   28074945 and fresh pin, and full fork execution/trace at both pins verifies the exact call
   path and token transfers. The selector `0xf94ad07e` on `0x6845...` is unverified ABI.
2. **PulseChain OmniBridge fees/minimum/time:** 0% inbound / 0.30% outbound and ~14–19 min /
   ~12–16 min plus min 0.018 token are published measurements (from EX-27 evidence 2026-12-22),
   not live-quoted in this session; mediator contract code verified live on both chains at pin.
   Exact bridge API quote/fast-lane fee UNVERIFIED.
3. **Historical distribution counts outside blocks 27,000,000–28,435,298:** dossier's all-time
   1,975 txs / 5,633 logs / 121 >$260 / 15 >$1,100 / largest $3,984 not re-derived (Blockscout
   pagination returned repeated first page; RPC scan limited to block 27M→pin). Our recent-window
   numbers are fully derived from RPC logs (`evidence/dist_history_since_27m.json`).
4. **Future fee accrual:** LQTYStaking gains are event-driven (external `increaseF_ETH` /
   `increaseF_LUSD` from protocol activity); no on-chain schedule or off-chain fee-flow dataset
   was verified to predict the next blame/qualifying event. The $440 threshold date cannot be
   stated as exact; current trajectory ($17.31 in 10.36 days ≈ $1.67/day) is only an indicative
   ~250-day extrapolation if linear, which is contradicted by jump history.
5. **Large-size exit slippage:** computed for current pending and near-threshold sizes; PXDC/PLSX
   pool ~$1.4k and 9mm PXDC/DAI (~$3.8k, Algebra getReserves reverted) are shallow; exact
   large-PXDC exit slippage/route not simulated beyond sizing arithmetic.
6. **No private mempool:** direct RPC inclusion latency/validator access not measured; no test tx
   sent (read-only rule).
7. **CCTP/bridge/ETH gas variance:** live ETH gas 57.4m wei and PLS gas 625e12 wei are snapshot
   values; bridge onboarding gas may vary.
