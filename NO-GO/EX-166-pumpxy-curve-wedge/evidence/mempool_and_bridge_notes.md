# EX-166 Zircuit bridge + mempool + overlap checks (2026-12-24)

## Live Zircuit canonical bridge (Ethereum mainnet block 26702887, 2026-12-24T21:09?Z)
Source: `../evidence/eth_live_bridge_state.json` (raw JSON-RPC calls).

- OptimismPortalProxy `0x17bfAfA932d2e23Bd9B909Fd5B4D2e2a27043fb1` (post-Dec-2026 OP Stack v6.1.0):
  - `superchainConfig()` = `0x097f99768A0a4a0A81bAbbCB1ea18193bA9D53cC`
  - `disputeGameFactory()` = `0x6b9e81504e961a9CDf81A06e916720fb4c273e90`
  - `ethLockbox()` = `0xE8D6969FfC224cCb695b7108CCE3A0b2d1c9070E`
  - `proofMaturityDelaySeconds()` = **604800** (7 days)
  - `disputeGameFinalityDelaySeconds()` = **302400** (3.5 days)
  - `respectedGameType()` = 1; `paused()` = 0
- Live SuperchainConfig `0x097f...`: `paused()` = 0 (unpaused); guardian `0x4a4962275DF8C60a80d3a25faEc5AA7De116A746`.
- ETHLockbox `0xE8D6...`: ETH balance = **746,304,301,730,983,027,205 wei (746.3043 ETH)**;
  Portal and L1StandardBridge ETH balances are 0 because ETH escrow moved to ETHLockbox.
- L1StandardBridgeProxy `0x386B76D9cA5F5Fb150B6BFB35CF5379B22B26dd8`:
  `otherBridge()` = L2 predeploy `0x4200000000000000000000000000000000000010`; `messenger()` = `0x2a72...`.
- Docs legacy L2OutputOracle `0x92Ef...` still reports `finalizationPeriodSeconds=604800` and stale
  `latestBlockNumber=30542773`; live Portal uses `disputeGameFactory` instead (docs partly outdated).
- Zircuit L2 predeploys `0x4200...0010` / `0007` / `0016` have code at block 39102854.
- Zircuit docs: canonical deposits ETH (L1->L2) execute after L2 tx inclusion; withdrawals require
  L1 prove/finalize after proof maturity (7d live; docs said 5h earlier). Third-party bridges listed
  in docs: Relay, Orbiter, Rhino (ETH); live quote APIs rate-limited / key-gated (UNVERIFIED quote).
- Zircuit operational context: migrated to Conduit OP Stack Aug 4 2026; best-effort availability,
  permissioned dispute games, instant upgrades by Conduit multisig (L2Beat/ethbeat Dec 2026).

## Private mempool / ordering (Zircuit)
- OP Stack rollup with centralized Conduit sequencer; block time 2 s; sampled blocks 39102850-854
  had 1 tx each (~0.5 tx/s).
- No Flashbots Protect, MEV Blocker, bloXroute, Merkle or Titan relay for Zircuit found; only public
  RPCs `https://mainnet.zircuit.com` and `https://rpc-zircuit-mainnet.t.conduit.xyz`.
- Ordering is sequencer-controlled; no reliable unprivileged backrun/sandwich placement.

## Duplicate / overlap check
- `pocs/INDEX.csv` has EX-166 only for PumpXY; no other EX report or dossier mentions PumpXY.
- No same-code PumpXY deployment found outside Zircuit in DefiLlama/GitHub sweep (dossier lineage
  verified; no cross-chain sibling).
