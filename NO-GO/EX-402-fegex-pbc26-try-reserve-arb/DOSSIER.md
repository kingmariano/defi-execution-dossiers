# Fegex — FEGexV2 BSC TRY pool stale free-reserve price lets anyone arb PancakeSwap TRY into P_bc26 for net-positive BNB (EXTRACTABLE / MEDIUM confidence)

- **Target:** Fegex (`fegex`, queue/audit rank 2776, wave 56 agent 14, category Services / track `services-tools`), Ethereum + BNB Chain.
- **Primary bug class:** stale/off-market AMM reserve price (`U-06` price/NAV/rate, `U-02` value custody, `U-03` unprivileged entry, `U-04` exit, `U-05` LP/share conservation, `U-08` rounding/fee-on-transfer; `SVC-09` on-chain infrastructure price integrity).
- **Affected deployment (BSC mainnet, block 142184222, hash `0xee09d4084edec9cf5a0c4da8a34e394677fe9e7d147d7b1b57d4e2098b584ae2`):**
  - FEGexV2 pool **`0xbc26Fac021Ee15dEE618c5B67c17a2Fc6eFA430D`** (P_bc26), runtime 24,558 B, codehash `0x96982ea9fe7b660077cc57ef16a0e069d1240231fa3b17024a524bada6ee8c34`, created by Fegex deployer `0x3B30Bac3c331168e40FC6338BA2295A2F3adDe52` (BSC CREATE nonce 363), source verified Sourcify/Etherscan (`FEGexV2`).
  - Pool `Token()` = `0xc12eCeE46ed65D970EE5C899FCC7AE133AfF9b03` (TRYfinance TRY, external token, 20,234 B BSC runtime); `Wrap()` = `0x87b1AccE6a1958E522233A737313C086551a5c76` (fBNB wrapper).
  - External market source: PancakeSwap V2 WBNB/TRY pair `0xf4F8758Baa31525760f23E572914d7800e82B52D` and Router02 `0x10ED43C718714eb63d5aA57B78B54704E256024E`.
- **Root cause:** At the pinned block P_bc26's internal free-settlement reserve (`getBalance(Token)` / `getBalance(Wrap)`) values TRY far above the only external TRY market. Stored free reserves are:
  - `getBalance(TRY) = 707,951,832,946,855,948` units (0.707951832946855948 TRY);
  - `getBalance(fBNB) = 995,814,709,563,578` wei fBNB (0.000995814709563578 BNB).
  - Pool marginal price = 0.000995814709563578 / 0.707951832946855948 = **0.0014066 BNB/TRY** (the underlying fBNB balance is `3,162,917,422,956,784,594` vs `_totalSupply2 = 3,161,753,234,919,122,292`, so actual unowned fBNB is 1,164,188,037,662,302 wei and the stored record is stale lower by 168,373,328,098,724 wei; the first SELL resyncs it).
  - PancakeSwap WBNB/TRY pair reserves = `4,296,193,074,458,186` WBNB wei / `7,018,423,687,500,953,703` TRY units = **0.0006121 BNB/TRY**.
  - The pool therefore overpays for TRY by ~2.30x the external market. `SELL` accepts up to 10% of `inRecord.balance` (`MAX_SELL_RATIO = 1e17`) per call and pays the caller in native BNB after unwrapping fBNB; it can be called repeatedly while the free reserve is stale.
- **Exploit path (single constructor transaction, no role/allowance from any victim):**
  1. Attacker EOA deploys `BscTryArb` with `0.0002 BNB` (`msg.value`) in the constructor.
  2. Constructor calls PancakeSwap Router02 `swapExactETHForTokensSupportingFeeOnTransferTokens` for path `[WBNB, TRY]`, receiving `311,448,202,194,093,790` TRY raw units from the pair; TRY's 2% transfer fee (1% burn + 1% reward) leaves `305,250,382,970,431,325` TRY in the constructor.
  3. Constructor approves P_bc26 and loops five `SELL(ATTACKER, amount, 0)` calls where `amount = getBalance(TRY) * 9 / 100` capped by balance:
     - Five sells of `63,715,664,965,217,035`, `69,335,960,056,133,864`, `75,452,015,756,725,376`, `82,107,562,614,610,365`, `14,639,179,577,744,685` TRY raw units (total 305,250,382,970,431,325 TRY).
     - Because `BscTryArb` is still executing its constructor, `extcodesize(msg.sender)`/`extcodehash(msg.sender)` is zero (`noContract` passes). Each `SELL` unwraps fBNB and sends BNB to the attacker EOA (`to=0x000...BEEF`); five receive calls pay `75,570,755,006,757 + 82,234,485,406,996 + 75,581,527,370,116 + 69,466,808,861,593 + 11,219,668,552,085 = 314,073,245,197,547` wei BNB.
     - Pool free reserves after: `getBalance(TRY) = 1,007,127,733,296,175,695` units; `getBalance(fBNB) = 829,364,081,964,097` wei fBNB. Pool TRY balance after last sell = `9,657,285,945,191,926,565` raw; pool actual fBNB balance after last sell = `3,162,599,340,199,092,708`.
  4. Attacker EOA spent 0.0002 BNB and received 0.000314073245197547 BNB from Fegex in the same deployment tx; **gross profit = 114,073,245,197,547 wei (0.000114073245197547 BNB)**.
- **Economics (pinned block, conservative):**
  - BNB price from Pancake WBNB/USDT pair at block 142184222: `6,171,166.406680893614284297 USDT / 13,444.489871687201021419 WBNB = 459.01 USD/BNB`.
  - Gross profit = `0.000114073245197547 BNB × 459.01 = $0.05236`.
  - Gas: traced CREATE execution gas = `1,014,575`; actual deployment tx adds 53,000 intrinsic + calldata, conservatively **1,200,000 gas**. At pinned-block BSC median gasPrice `50,000,000 wei` (0.05 gwei; 109 txs in block 142184222 have median 50,030,000 wei and min 0), gas cost bound = `1,200,000 × 50,000,000 = 60,000,000,000,000 wei = 0.00006 BNB = $0.02754`.
  - **Net bound after gas = `114,073,245,197,547 - 60,000,000,000,000 = 54,073,245,197,547 wei = 0.000054073245197547 BNB = $0.02482`.** Using actual ~1.07M gas gives ~0.0000596 BNB (~$0.0274) net.
  - No flash loan, bridge, capital lockup, or victim signature. The 0.0002 BNB working capital is returned atomically in the same tx. Profit is small (dust) but strictly positive after conservative gas; it remains positive up to ~0.100 gwei gas price (`114.07e12 / 1.2e6 = 95.06e6 wei`), and BSC block median was 50.03e6 wei.
- **Proof of Concept / reproduction:**
  - Harness: `research/campaigns/remaining-defi-categories/waves/wave_56/work/fegex/fuzz/test/FegexAudit.t.sol`
  - Contract: `BscTryArb` (lines near BSC section) — constructor performs the Pancake buy + 5 Fegex sells and sends BNB to beneficiary.
  - Test: `test_exploit_pbc26_try_arb_profitable_bsc()` — asserts:
    - `ATTACKER.balance` gain `>= 100,000,000,000,000` wei;
    - gross > `1,200,000 × 50,000,000` gas bound;
    - net margin `>= 50,000,000,000,000` wei;
    - P_bc26 free TRY increased and free fBNB decreased.
  - Command (from `work/fegex/fuzz`):
    `ETH_RPC=https://mainnet.gateway.tenderly.co BSC_RPC=https://bsc-mainnet.public.blastapi.io forge test --match-test test_exploit_pbc26_try_arb_profitable_bsc -vvvv`
  - Result: **PASS**, gas 1,035,512; trace in `work/fegex/evidence/exploit-trace.log`; full deterministic suite 15/15 PASS (`work/fegex/evidence/deterministic.log`); fuzz 10×1000 runs PASS (`fuzz-1000.log`); invariant 1000 calls PASS (`invariant-1000.log`). CI `ci/ci_heavy.sh` attempt failed with GitHub Actions `startup_failure` (run 52535007150, no jobs/logs; all repo runs in window startup_failure); local fork fallback ran deployed bytecode at pinned blocks, documented honestly.
- **Secondary findings / why not the primary:**
  - **ETH TRY reward path:** TRY ETH token (`0xc12e...`, 18,414 B) has `txNumber=3e18`, `trans100=5e18`, `rewardPool=219,891,208,477,536,680` at ETH block 26736284. A constructor (`TryRewardExploitEth`) calls two zero-value `transfer(self,0)` calls (during construction `isContract(from)` false), triggers the 5th-transfer reward, then sells 0.219891 TRY into Fegex P_a404; gross +51,816,112,121,810 wei ETH (~$0.155 at ETH ~$3,000) but at ETH block 26736284 basefee 94,376,688 wei the ~450k-gas constructor costs ~0.0000424 ETH, and at quoted gasPrice 0.159 gwei costs ~0.0000716 ETH → **net negative** at current gas; not primary.
  - **BSC TRY reward split path:** TRY BSC `txNumber=4e18`, `trans100=1e19`, `rewardPool=350,885,445,127,809,072`, `minTransferAmount=1e18`; requires buying >1 TRY and five taxable transfers >1 TRY after burn; gross split path (0.00085 BNB buy + 5 transfers + 0.35 TRY sold to P_bc26 + rest Pancake) was ~+0.000289 BNB before gas, but depends on third-party TRY reward and is not needed for the cleaner P_bc26 arb.
  - Other Fegex pools checked: P_baa (FEG/fUSDT) `SELL` reverts (fUSDT balance 79.04e18 < `_totalSupply2` 233.17e18; wrap record underflow/`ERR_DIV_INTERNAL`); P_314e FEG/fBNB cross-market gross ~0.000058 BNB before gas/EV; P_8974 f$GOLD low value; P_1a3e RICH small free reserve; P_a404 ETH TRY price is not above Uniswap; P_f1e47/P_dc802 ETH FEG arb gross dust below gas; P_42fdd INU external pair has only 4.86e-9 WETH dust.
- **Risks / limits:**
  - Profit is dust (~$0.025 net) and gas-price sensitive; BSC validators/median gas at pin is 0.05 gwei, some block txs paid 0 and min 0; if gas price rises above ~0.095 gwei for 1.2M gas, margin vanishes.
  - The pool state changes after one extraction (price converges); cumulative extraction from P_bc26 is bounded by its free fBNB reserve (`995,814,709,563,578` stored / `1,164,188,037,662,302` actual free before) and cannot be repeated for the same profit indefinitely. Front-running by another arb bot is possible but not a blocker.
  - Off-chain Fegex frontend/DNS/UI is unverified and not claimed safe; this dossier covers on-chain Fegex contracts only.
- **Suggested fix:** Pause/deprecate P_bc26 or rebalance/withdraw free reserves; do not rely on stale stored `_records` free balances for pricing—read actual unowned reserves (`balanceOf - _totalSupply`) on every trade (the first SELL resyncing the record is itself evidence), or use an external price oracle/TWAP with output caps; set `MAX_SELL_RATIO` / liquidity caps or migrate liquidity to a pool with fresh price discovery. Review all FEGexV2 pools with fee-on-transfer/rebasing tokens (`fUSDT`, TRY, f$GOLD) for stale `_records` and underflowing wrap accounting (P_baa currently bricks all SELLs).
