# EX-49 — UNVERIFIED items and exact blockers

1. **RiskPoolUSDM Solidity source ↔ deployed bytecode compiler equivalence — UNVERIFIED.**
   - Blocker: both `0xe777FF5F...` and `0xf132F417...` are unverified on Etherscan
     (`getsourcecode` returns no source), and the workspace recon contains only the
     interface `IRiskPoolUSDM.sol`, not the implementation `RiskPoolUSDM.sol`.
   - What is verified instead: pinned runtime bytecode codehash
     `0x0d9b2fa2ed679b6a3d4b41c52d9fb500aec8ae29499737b526f7c24ae8216fdb` (9,320 bytes),
     selector `0x42a19304` (`address,uint256 nonpayable`) present on both pools; arbitrary
     caller `eth_call` succeeds; Foundry fork at block 26682350 transfers real USDM to an
     arbitrary address; error strings `"UnoRe: insufficient balance"` and
     `"UnoRe: Insufficient USDM balance"` match the dossier's source model.
   - Residual risk: hidden additional bytecode branches not exercised; cannot be ruled out
     without verified source. No such branch is needed for the proven transfer path.

2. **Mountain Protocol direct USDM redemption route — UNVERIFIED.**
   - Blocker: not tested (requires KYC/whitelist and unknown minimum). Not needed for the
     dust amount; Curve DEX route was executed on fork.

3. **Curve pool exact fee parameter / off-chain price vs realized value — UNVERIFIED.**
   - Blocker: `get_dy` quote and fork `exchange` were executed at pinned block; exact USD
     value depends on ETH/USD Chainlink at pin and DefiLlama USDM snapshot (timestamp
     1797895274, ~1.1 h before pin). The fork realized 0.000080147738488365 ETH, used for
     net math; no off-chain price is required to execute.

4. **Future USDM deposits/inflows to the two pools — UNKNOWN.**
   - Blocker: cannot predict future staker deposits or USDM rebase accrual. At pinned
     block there is no path to loop; cumulative profit is capped at current balance minus
     `MIN_LP_CAPITAL` unless new USDM arrives.

5. **Priority fee / inclusion price at broadcast time — NOT PINNED.**
   - Blocker: gas is priced at pinned `baseFeePerGas = 66,569,555 wei`; live base fee may
     differ. Even at 10× base fee (~0.67 gwei) full-exit gas would be ~$0.88, making the
     dust extraction net-negative. The verdict is NO-GO under both assumptions.
