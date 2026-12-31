# EX-74 Firebird empty-vault capture — calculations

## Live state (fresh pin Polygon block 99465144, 2026-12-22T01:34:00Z)

- Vault `0x1d96B742F93CB0038ECb7Aa9643807CF2657Ce7e`: `totalSupply()==0`,
  `balance()==952,142,695,782` CAT-LP wei. Same at dossier pin 99453000.
  Recheck at blocks 99466350/99466353: `totalSupply()==0`, `balance()==952,142,695,782`.
- CAT-LP pair: totalSupply `1,517,449,090,285,365`; reserves
  `1,519.668389483416179729 DAI` + `1,520.844354 USDT0`; vault share
  `952142695782 / 1517449090285365 = 0.0006274626950436565` (0.062746%).
- Vault fees: controller `withdrawalFee()=0`, VaultMaster `withdrawalProtectionFee()=0`;
  `pendingCompound()=0` (release ended 1684405242 in 2023); strategy staked
  `952,142,695,782` LP in Polycat MasterChef `0x4ce9…` poolId 17 (`userInfo` amount matches).

## Fork-observed token flows (fresh pin & dossier pin, identical)

- Mint tiny LP inputs: `1e12 DAI wei` (0.000001 DAI) + `1000 USDT0 units` (0.001 USDT0) →
  `pair.mint` minted `998,736` LP wei.
- `deposit(1,0)` at totalSupply 0 → `1` share; `withdraw(1,0)` in next block →
  `952,142,695,783` CAT-LP.
- `pair.burn` outputs: `953,347,826,605,652,818 DAI wei` + `954,086 USDT0 units`.
- Net after mint inputs: **0.953346826605652818 DAI + 0.953086 USDT0**.

## USD valuation (DefiLlama prices, fetched 2026-12-22 ~01:49Z)

- DAI Polygon `0x8f3C…` = `$1.0001566029575002`
- USDT0 Polygon `0xc213…` = `$0.999085431192636` (live `symbol()=USDT0`; dossier called it USDT)
- Gross token value = `0.953346826605652818 × 1.0001566029575002 + 0.953086 × 0.999085431192636`
  = **$1.9057104608118873**.
- Dossier's stated net $1.9064328 assumed both ≈$1; live stable prices give $1.90571.

## Gas and costs

- Fork PoC sequence gas: **1,314,635** (single test transaction; calls only). Real EOA
  flow is **8 transactions** (DAI transfer, USDT0 transfer, pair.mint, CATLP.approve,
  vault.deposit, vault.withdraw, CATLP.transfer, pair.burn): add `8 × 21,000 = 168,000`
  intrinsic = **1,482,635 gas**. Conservative 2,000,000 gas.
- Polygon gas price at fresh pin/head: `eth_gasPrice=275,000,000,000` wei (275 gwei;
  baseFee 250 gwei). POL = `$0.0554716935`.
  - Measured 1.482635M gas = `0.407724625 POL` = **$0.022617**.
  - Conservative 2M gas = `0.55 POL` = **$0.030509**.
- Token acquisition swap (POL↔DAI/USDT0) adds ~150k gas ≈ `$0.0023` + ~0.05% fee.
- **Net after Polygon exploit gas: $1.883093** (measured); conservative 2M ~$1.87520.

## Cross-chain funding / exit (live quotes; LiFi 429 rate-limited, Relay/Across used)

- ETH treasury → Polygon native POL via Relay: `0.005 ETH` → `132.568525242253498901 POL`
  (`$7.351592`), fee total **$0.055332** (`0.000033729768087834 ETH` relayer +
  `0.000003670817755462 ETH` gas), ~2s. Capital $7.43 becomes POL (98.9% retained).
- Alternative Across WETH funding: `0.005 ETH` → `0.004996701004790108 WETH`, fee
  `0.000003298995209892 WETH` = `$0.004903`, 2s, min deposit `0.000338203463203463 ETH`
  (~$0.50). Requires POL gas for WETH→POL swap if starting empty.
- Exit Polygon → Ethereum (after swapping DAI+USDT0 → ~1.9 USDC on Polygon):
  - Across USDC `1.9 USDC` → `1.886255 USDC` on Ethereum, fee **0.013745 USDC**
    (0.723%), ~7s.
  - Across USDT0 `1.9 USDT0` → `1.888823 USDT0`, fee **0.011177** (0.588%), ~8s.
  - Across DAI route = `ROUTE_NOT_ENABLED`.
- Exit costs: Polygon swap fee ~$0.000953 + swap gas $0.002288 + Across USDC fee $0.013745
  + Ethereum swap fee ~$0.000953 + Ethereum swap gas `120k × 71,769,029 wei = $0.012801`
  = **$0.030740**. (ETH gas 71.769M wei at block 26682756; ETH $1486.3477.)
- **Net after exit: $1.852354**; after live Relay funding fee: **$1.797022**
  (after Across-only funding fee ~$1.847450). Use **$1.79702** as expected net now
  (conservative live Relay route); still **< $5**.

## Loopability / threshold

- Gross max = **$1.90571** (fixed by vault's 952,142,695,782 LP; pair reserves fixed).
  No trade-size optimization exists: the vault holds a fixed piece of the pair; you can
  only capture the stranded LP once.
- One-shot: after attacker withdraws, vault totalSupply returns to 0 and balance 0; the
  LP is burned into DAI/USDT0. A new depositor sees an empty vault (no stranded balance)
  → $0. `loopable=false`, `loops=0`, no maturity/lock.
- All-in minimum capital from ETH treasury: $7.43 using live Relay 0.005 ETH quote
  (mostly retained as POL; out-of-pocket fee $0.055); if already on Polygon:
  ~$0.001 principal + ~$0.025 gas = **$0.026**. Both well under $500.
- Worst-case loss if deposit/withdraw aborts: principal dust 0.000001 DAI + 0.001 USDT0
  ≈ $0.002 + gas ~$0.02–$0.03; optional bridge fees only if user chooses to fund from ETH.
