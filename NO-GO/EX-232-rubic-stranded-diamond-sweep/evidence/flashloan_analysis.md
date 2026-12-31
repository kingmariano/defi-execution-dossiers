# EX-232 flashloanability workbook (fresh state 2026-12-30)

Required upfront principal for every sweep call = **0 wei / 0 tokens**:
- The facet path `TransferWithBytesFacet.startBridgeTokensViaTransferWithBytes` / `TransferFacet.startBridgeTokensViaTransfer` never calls `transferFrom(msg.sender, …)` in the deployed code (`LibAsset._depositAndAccrueTokenFee` only checks `balanceOf(address(this)) >= amount`; old transferFrom is commented out). `GenericSwapFacet.swapTokensGeneric` spends the diamond's own balance.
- `msg.value` = 0: zero-fee integrator `0x51c276f1392E87D4De6203BdD80c83f5F62724d4` record read live via `integratorToFeeInfo(address)` selector 0x7cd5083f returns word0=1 (isIntegrator=true), words1-4=0 (fixedFee=0, tokenFee=0, RubicFixedCryptoShare=0, RubicTokenShare=0) on all 10 chains.
- Fresh `eth_call` from unprivileged 0x…bEEF at each fresh pin succeeds with no balance/allowance; fresh fork test at Hemi 6060654 and Metis 23707052 sweeps from 0x…bEEF (zero pre-balance) and asserts exact token delta; control with integrator=address(1) reverts with FunctionDoesNotExist/ fee check and leaves balance intact.

Hypothesis results:
1. **Atomic flashloan of required asset:** Not needed and strictly value-destructive. Required borrow = 0. Any flashloan of X adds fee f>0 and repayment X+f in same tx, while sweep already works with 0 input. Repayment path would have to come from swept tokens; fee would reduce already <$5 gross. Exact arithmetic: principal 0, flashloan fee 0, net = gross - gas. No lender address is invented; no borrow is made.
2. **Acquisition-only flashloan:** Not applicable/not needed: attacker acquires no token or position; all value is already in the diamond. Borrow=0, fee=0.
3. **LP/receipt/PT token flashloan:** Not applicable: no LP/receipt/PT token is required or staked; the exploit consumes diamond custody only.
4. **Flashloan + collateralized loop:** Not applicable: no yield/loop; each diamond balance is a one-time pot (fresh balances equal dossier pin; after sweep=0). Looping cannot create token balance; would only add fees/gas.
5. **Cross-chain / non-atomic substitute:** No dependency across chains or blocks; each sweep is an atomic single tx on its chain. Non-atomic substitute unnecessary. The only cross-chain need is funding native gas tokens for each chain (see bridge section) and repatriating proceeds, which adds fixed costs > value.

Final determination: **unnecessary — capital is exactly $0; fee $0** (verified by live zero-input eth_calls and fresh forks). Gas token needed per chain is dust ($0.0000006 Hemi … $0.115 Linea), and total on-chain gas at fresh prices is $0.1373.
