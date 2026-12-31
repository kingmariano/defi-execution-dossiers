# EX-242 UNVERIFIED items and exact blockers

1. **BSC legacy routers live funded approvals (UNVERIFIED).** Old SpotSwapRouter
   `0x15Fa1b705D85Cf35b625d0Afa3Ab4360b92D019a` has identical runtime keccak
   `0x911e0611…03c7ea`; old SpotLimitOrderRouter `0x0bC749…` (15581 B) and `0x65Bea5…`
   (15624 B) exist. BSC live allowance/balance pairs could not be enumerated:
   - Etherscan V2 free key: `NOTOK Free API access is not supported for this chain`
     for BSC (chainid 56) for `logs.getLogs`, `account.tokentx`, `account.txlist`.
   - Public BSC RPCs limit/block `eth_getLogs`: thirdweb 1000-block max (429 above),
     Infura 5000-block max + 429, publicnode/1rpc/blockrazor reject wide ranges or
     403, nodereal/alchemy/blastapi 429.
   The dossier's sampled window 39.5M–40.0M had 26,101 Approval logs / 2,829 unique
   pairs, so a full historical scan is multi-million logs; not feasible in-session.
   Direct `balanceOf(top 8 BSC tokens)` for all three BSC legacy contracts at latest
   block = 0. **Impact:** any BSC active funded approvals could add value; if >~$5 net
   it would change verdict from NO-GO. No verified BSC funded approvals were found.
2. **Base old SpotLimitOrderRouter `0x5647B8af249d704C6F49eE5c0A5F264cBB06097a` live
   approvals (UNVERIFIED).** Same blocker: Etherscan V2 free tier `NOTOK` for chain
   8453 logs/token transfers; Base public RPC log range limits/403. Top 5 Base token
   balances at latest = 0.
3. **Exact current live active-pair count on BSC/Base** is therefore unknown; Polygon
   is fully enumerated from all Etherscan Approval logs (147 + 0 + 45) and fork-tested.
4. **LI.FI/Relay quotes** are live raw quote JSON saved in `bridge_quotes.json` at
   2026-12-30 timed snapshot; route may drift; quote uses 0.5 USDC size, linear cost
   ratio assumed for $0.505 (conservative).
5. Contract-held spam tokens on old routers have no DEX pair; DexScreener returned no
   pairs for 0x1b87…, 0x28a775…, 0x0b66…, 0x2d43…, 0x4421…, 0x537a…, 0xd3bd…; valued $0.
