# EX-369 — UNVERIFIED items and exact blockers

1. **Exhaustive off-Polygon implementation sweep — partially UNVERIFIED.**
   The dossier's `recon/children.json` enumerates 156 BSC + 135 Polygon + 45 Arbitrum children and reports no
   other uninitialized implementation with material KOM balance. We independently re-verified the primary
   Polygon implementation (`0x3cD886...`) live at pinned block 99,932,000 and at latest 99,935,764, and the
   same-hex BSC address is a separate KOM token proxy (impl `0x1ec2f188...`). We did not re-run an exhaustive
   storage scan of all 336 child contracts across BSC/Arbitrum/Robinhood. Blocker: no chain-wide eth_getCode /
   storage indexer with archive state; label any non-primary sibling extractable `UNVERIFIED`.

2. **Kommunitas manual bridge processing — counterparty/off-chain UNVERIFIED.**
   Polygon `KommunitasBridge` (`0xf58489b6...`) `bridge()` is live (`paused=false`) and permissionlessly burns
   the caller's Polygon KOM (`burn(uint256)`), but destination BSC `releaseKom()` is `onlyExecutor`; the
   official page states self-service swap is disabled and requests are processed manually by the Kommunitas
   team in 3–4 days. No on-chain guarantee or written confirmation that the team will process an exploited
   balance was obtained. `executorNumber` on the Polygon side is 0 and `dstToken`/`dstBridge` are zero on the
   Polygon proxy (they are configured on BSC side). Blocker: BSC bridge instance/executor set was not read in
   this package (BSC RPC read was not needed to establish that release is onlyExecutor).

3. **CEX exit — NOT VERIFIED & not permissionless.**
   CoinGecko shows TokoCrypto KOM/USDT at ≈$0.00055298 (24h volume ≈$159k). We did not verify TokoCrypto /
   MEXC deposit support for the new BSC KOM contract, deposit minimums, withdrawal fees, KYC/AML treatment of
   tokens drained from an uninitialized implementation, or that an account can deposit/sell 30,458 KOM.
   Blocker: exchange account/KYC and off-chain compliance; no on-chain observable bid.

4. **Live bridge L1 gas / exact Across quote — partially UNVERIFIED.**
   Across `/suggested-fees` quotes were captured live for 10 USDC ETH→Polygon (fee 0.005755 USDC, fill 1 s)
   and 1 USDC Polygon→ETH (fee 0.016877 USDC, fill 7 s). L1 calldata gas (~$0.02) is an estimate, not a live
   signed tx simulation. Even with zero bridge cost, the best permissionless on-chain exit is ≈$0.36 net for
   30,458 KOM, still <$5.

5. **Polygon private mempool access — endpoint/credentials UNVERIFIED live.**
   Polygon's 2026 Private Mempool is paid/request-access; bloXroute `polygon_private_tx` requires a prepaid
   account/auth header (`api.blxrbdn.com`, `polygon_private_tx`). We did not create an account, so the exact
   private submission path was not executed end-to-end. Public RPC submission exposes calldata to copycats who
   can front-run `init()` with their own fake factory.

6. **Source verification — VERIFIED on Polygon.**
   Sourcify v2 reports `full_match`/`exact_match` runtime for chain 137 `0x3cD886...` and the implementation
   source is saved raw in `kommunitas_impl_sourcify.json`. Bridge implementation source exact-match saved in
   `kommunitas_bridge_sourcify.json`. No blocker here.
