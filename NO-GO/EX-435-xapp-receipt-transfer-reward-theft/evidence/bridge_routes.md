# EX-435 cross-chain funding and repatriation (ETH treasury)

Fresh checks on 2026-12-31 (`raw_evm_rpc_probes.json`, `bridge_routes_fresh.json`).

## Chain liveness first

- CrossFi Tendermint latest height **10,748,935**, block time **2026-09-15T22:00:11.471677161Z**,
  `catching_up=false`; stalled 106.1 days at check.
- Canonical EVM RPC `https://rpc.mainnet.ms` → HTTP **525**; `xfiscan.com` → HTTP **403**;
  thirdweb `https://4158.rpc.thirdweb.com` → JSON-RPC error `-32603`; `crossfi-rpc.publicnode.com`
  → HTTP 404; `crossfi.drpc.org` → "Not Found"; `1rpc.io/crossfi` → "unknown network";
  Blast API CrossFi → "Blast API is no longer available".
- Therefore no bridge/bridge deposit can be credited on CrossFi now: any ETH→CrossFi funding
  would be sent into a halted chain and stranded.

## ETH → CrossFi (gas token XFI + working capital USDC/XUSD)

1. **Official CrossFi native bridge:** `bridge.crossfi.org` HTTP **521**;
   `get.crossfi.org` redirects to `getmpx.crossfi.org` HTTP **521**; `xfibridge.crossfi.org/evm-to-cosmos`
   HTTP **521**. Docs search result page title says "CrossFi Bridge | Coming soon" and CrossFi
   docs describe XFI bridge between CrossFi and Ethereum/BSC/Base/Arbitrum but the live hosts are
   unavailable. **No IBC fallback:** `GET /ibc/core/client/v1/client_states` → `client_states: []`,
   total `"0"`; `GET /ibc/core/connection/v1/connections` returns no connections.
2. **deBridge:** CrossFi docs/xApp pages say Get XFI/bridge uses deBridge; deBridge deployed-contracts
   docs list CrossFi among EVM chains (legacy DeBridgeGate). However the live DLN API
   `GET https://dln.debridge.finance/v1.0/supported-chains-info` (saved raw in
   `bridge_routes_fresh.json`) returns chains Ethereum, Optimism, BSC, Polygon, Tempo, Robinhood,
   Arc, Base, Arbitrum, Avalanche, Linea, Solana, Cronos, HyperEVM, TRON, Injective, MegaETH,
   **without CrossFi (4158)**. Live deBridge route/fee/min on CrossFi is **UNVERIFIED** and cannot
   settle while CrossFi is halted.
3. **CEX fallback:** crossfi.org lists MEXC and HTX among XFI venues (also Uniswap/PancakeSwap
   for XFI on other chains). Route: ETH/USDT on Ethereum → CEX → withdraw XFI to CrossFi `0x...`
   address. KYC required; live deposit/withdrawal status, fee and minimum are **UNVERIFIED**
   (venue APIs require auth / chain is halted); time 5–30 min. Fixed withdrawal fee/minimum
   likely ≥ $1–10, which exceeds the ~$4 exit value.

## CrossFi → ETH (profit repatriation)

- Profit is native XFI (max 145.502950933771649672 XFI) at the staking contract.
- **Best on-chain exit at pinned reserves (if chain resumes):** wrap XFI → WXFI 1:1 (WXFI
  implementation `0xdf7358...` code hash `0x4deaec...` has `deposit()` 0xd0e30db0 and
  `withdraw()` 0x2e1a7d4d; native XFI bank balance of WXFI contract = 1,196,586.901027801436289820
  equals WXFI totalSupply 1,196,586.901027801436289820) then swap WXFI→USDC via xSwap V2 pairs:
  - direct USDC/WXFI pair `0x8d1afcee42c72fb3344e87a5abc5a1b7bbd20cb1` (reserves 19,251.749077 USDC /
    702,845.887699 WXFI) → **3,972,715 raw USDC = $3.971877**.
  - two-hop WXFI→XUSD `0x90b7...` → USDC `0xae5B...` → **4,002,337 raw USDC = $4.001493**.
  - optimized split between the two USDC routes → **$4.030293** (after 0.30% fee and price impact).
  - WETH/WXFI pair `0xbbf79b...` mark at ETH $1603.6665 → $4.132072 before any bridge/exit cost;
    WETH is a deBridge wrapped token with no direct USD pool, so not cash.
- **Bridge back to Ethereum:** CrossFi official bridge dead (521); DLN omits CrossFi; IBC empty.
  CEX deposit of USDC/XFI on CrossFi is UNVERIFIED/dead while halted. Even if a bridge worked,
  fixed bridge/CEX fees and minimums (~$1–10) exceed the ~$4 exit; **net repatriated value ≤ $0**.
- **Fallback:** keep XFI/USDC on CrossFi until chain resumes and a bridge/CEX route is live, or
  sell on another chain only after bridging — no economic path at this size.

## Gas-token acquisition

- XFI is native gas (18 decimals); fresh fee-market params: `base_fee = min_gas_price = 500000000000`
  wei (500 gwei), `min_gas_multiplier = 0.5`, no L1 data fee (CrossFi L1/Cosmos-EVM).
- Estimated 1.5M gas → 0.75 XFI ≈ **$0.003465**; add ~1 XFI buffer ($0.00462) if buying upfront.
- USDC/XUSD working capital required is ~$6.85 (see economics_calc.json), so all-in on-chain
  min capital ≈ **$6.86** before any CEX/bridge fixed fees; well under the $500 budget.
- Since no bridge/CEX route can deliver funds to the halted chain, `token_acquirable=false`
  in the live sense; this does not change the NO-GO.

## Net repatriated value after all costs

At current state **$0** (chain halted, no exit/bridge can settle, all-in gross exit < $5 even if
live). Worst-case loss if funding is attempted now: the full bridge/CEX transfer amount (funds
stranded on a halted chain) plus fixed fee; do not fund.
