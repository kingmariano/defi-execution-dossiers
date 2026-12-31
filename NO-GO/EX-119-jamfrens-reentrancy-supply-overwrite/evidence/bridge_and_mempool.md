# EX-119 cross-chain funding, repatriation, and ordering analysis

## ETH → Polygon (funding)

1. **Across V3 (fast, fresh live quote at 2026-12-24T21:55Z / Ethereum block 26,703,080)**  
   - Route: Ethereum native ETH → wrap to WETH `0xC02aaA39b223FE8D0A0e5C4F27eAD9083C756Cc2` → Across Ethereum SpokePool `0x5c7BCd6E7De5423a257D81B442095A1a6ced35C5` → Polygon SpokePool `0x9295ee1d8C5b022Be115A2AD3c30C72E34e7F096` → WETH on Polygon `0x7ceB23fD6bC0adD59E62ac25578270cFf1b9f619` → swap to native POL on Uniswap V3 WPOL/WETH pool `0x86f1d8390222a3691c28938ec7404a1661e618e0` (fee 500) or `0x167384319b41f7094e62f7506409eb38079abff8` (fee 3000) / QuickSwap.  
   - **Live Across quote** (`suggested-fees`, 0.01 WETH, chain 1→137): totalRelayFee `3,730,709,003,832` wei = `0.000003731 WETH` ≈ **$0.00577** at implied $1546.98/WETH; estimated fill **2 s**; `minDeposit` `323,022,456,521,177` wei = `0.0003230 WETH` ≈ **$0.4997**; `isAmountTooLow=false`; source SpokePool `0x5c7B...`, destination `0x9295...`. Ethereum deposit gas at live 0.1393 gwei base fee ≈ $0.03–0.08.  
   - Failure modes: Across relayer/LP liquidity, SpokePool paused/upgraded, fill > expected, RPC/chain-id mismatch; fallback official Polygon PoS RootChainManager `0xA0c68C638235ee32657e8f720a23ceC1bFc77C77` (verified code 2,949 bytes on Ethereum) with POL ERC20 `0x455e53CBB86018Ac2B8092FdCd39d8444aFFC3F6` (code 8,736 bytes), or a CEX POL withdrawal (KYC/fee UNVERIFIED).
2. **Gas token acquisition:** native POL is Polygon gas. Swap bridged WETH→POL on the verified Uniswap V3 WPOL/WETH pools, or CEX withdrawal. Exploit+deploy gas at 280 gwei is ~0.493 POL (~$0.028).

## Polygon → Ethereum (profit repatriation)

- Exploit profit is **native POL** (≈4.932 POL ≈ $0.2788). Swap POL→WETH on `0x86f1d839...`/`0x16738431...`; bridge WETH Polygon→Ethereum via Across SpokePools `0x9295ee1d8C5b022Be115A2AD3c30C72E34e7F096` → `0x5c7BCd6E7De5423a257D81B442095A1a6ced35C5`.
- **Live Across quote** (4.9 WETH, chain 137→1): totalRelayFee `478,771,300,546,444` wei = `0.000478771 WETH` ≈ **$0.7406**; estimated fill **10 s**; `minDeposit` `323,022,456,521,177` wei = `0.000323022 WETH` ≈ **$0.4997**.  
  Our entire net profit (4.932 POL ≈ $0.2788 ≈ 0.0001802 WETH) is **below Across minDeposit** and the relay/swap/withdrawal costs exceed the profit; repatriation is uneconomic. Fallbacks: CEX POL deposit/withdraw (fees/KYC UNVERIFIED), official Polygon PoS bridge (RootChainManager; slow withdrawal challenge period, not suitable), or accumulate and batch later (capital carry/API risk).
- Net repatriated value after bridge/swap: **≤ $0** realistically; best case if combined with own funds and batched is still far below the $5 GO floor. Verdict remains NO-GO on both on-chain net ($0.2788 < $5) and repatriation economics.

## Private mempool / ordering / copycats

- **Ethereum:** Flashbots Protect `REDACTED` / MEV Blocker `https://rpc.mevblocker.io` are Ethereum-mainnet only; they do not protect Polygon PoS transactions.
- **Polygon PoS:** no permissionless Flashbots-style private mempool/relay verified. Options: bloXroute Protect/protected RPC on Polygon (requires account/API key; availability/terms UNVERIFIED; key must come from env), direct submission to a trusted Bor validator or own node RPC, or single atomic tx with minimal mempool dwell. Public mempool is not recommended.
- What a copycat sees: deployment of an attacker contract + `buyShares(29009,5)` then `buyShares(29009,1)` with receiver callback; a searcher could buy creator 29009 first (changing supply so our `require(supply==1)` reverts; loss limited to gas) or front-run the same sequence and pocket ~$0.28. Because the profit is dust and requires ~22.75 POL (~$1.286) capital, rational MEV extraction is unlikely, but the risk is bounded worst-case ~gas (0.49 POL ≈ $0.028) for an atomic revert; if manually split txs, the 23 POL capital is at risk.

## Worst-case loss

- Atomic `attack()` reverts on any guard/sell failure → loss = deployment+attack gas ≈ **0.493 POL ≈ $0.028**.
- If a user manually sends 23 POL and does not sweep/sell (e.g., non-atomic mishandling), worst case loses the 23.25 POL capital ≈ **$1.314**. Cross-chain funding/bridge fees add ~$0.01–0.50.
