# EX-149 calculations — Robots.Farm FreeOpen sweep (Robinhood Chain)
Pinned fresh block **145905804** (hash `0xa1d308af...f13f3`, exact timestamp see live_state_pin.json), RPC `https://rpc.mainnet.chain.robinhood.com`; raw state `live_state_pin.json`.

Wait exact timestamp from live_state: see JSON. Live state:
- `pendingCount(FreeOpen) = 0`; `pendingCount(Legacy) = 4` (batch IDs 3531732240114956, 3879567108302074, 5193164364862785, 2595990917681052; player Legacy, crateId 3, n=25, revealed=false).
- FreeOpen OIL balance **130,150 OIL** (dossier said 132,650 at old block; difference −2,500 OIL = one crate3 open at block 145659099).
- FreeOpen ERC-1155 balances across all 109 historical item ids = **0** (raw balanceOfBatch in `live_state_pin.json`).
- Farm: owner 0xe67B..., keeper 0xf1f4..., crateCost [100,350,900,2500] OIL; robotValue [100,500,3000,20000,150000] OIL; eggChanceBps [2000,3000,4500,6500]; Farm OIL balance 31,024,403.8935; Legacy OIL 5,890,000.
- `eggRecipe(2004000092 mythic egg) = [1004000001, 1004000003, 1004000004]`; mythical egg rarity 4.
- Curve `0xA646...`: getReserves = (2.007940064628794624 ETH virtual quote, 836,678,359.874541158335223059 OIL); trackedQuote = 0.329135811741495378 ETH; realQuoteReserve = 0.327940064628794624? see live_state_pin.json; feeBps=100, creatorTaxBps=100; phantomQuote=1.68 ETH; graduated=false; spot = 2.00794/836.678M = **2.3999e-9 ETH/OIL = $3.67e-6/OIL** at ETH $1529.06 (dossier wrongly used real reserve 0.329/836.678M = 3.93e-10 ETH/OIL).

## Exit realization (fork verified at pin)
- Stolen historical bundle IDs [1003000001, 1002000004, 1001000004, 1001000005, 1000000001, 2004000092]: no direct market/order book; `sellRobot(part)` reverts `FARM: class?`.
- Mythic egg cannot be hatched without burning 3 recipe parts [1004000001, 1004000003, 1004000004] which are **not in the stolen bundle**. Fork test `test_EggAndRecipeLiquidationPath` (synthetic item balances via vm.store, deployed code) shows: without recipe parts `hatchEgg` reverts; with recipe parts → robot 3004000001 → `sellRobot` pays **150,000 OIL** → curve `sell(150000e18,0,attacker)` returns **352,721,303,021,668 wei = 0.000352721303021668 ETH**, matching exact curve math (gross 359,919,696,960,884 wei, 1% fee + 1% creator tax = 7,198,393,939,216 wei).
- Value at DefiLlama ETH $1529.058909: **$0.53933** gross for the mythic robot path. Gas: fork measured attack calls 821,794 gas + intrinsic/calldata ~80k → ~900k (0.000018002 ETH ≈ $0.0275); add egg exit steps ~480k gas → 1.4M gas total = 0.0000280028 ETH ≈ **$0.04282**. Conditional best-case net after gas ≈ **$0.4965**; minus Robinhood→Ethereum bridge ~1–2% / fixed ~$0.013 → ~$0.48. **< $5**.
- Realizable value of stolen bundle *without* recipe parts = **$0** (no observable market for raw parts/egg; egg cannot hatch).
- Expected value per crate3 drop: eggChance 6500 bps × weighted robot value (686*100+188*500+76*3000+32*20000+18*150000)/1000 = 0.65×3730.6 = 2424.89 OIL ≈ **$0.00890**, below gas ~$0.03. Mythic egg probability 0.65×1.8% = **1.17%** per crate3 batch; legendary egg 2.08%; only legendary/mythic eggs exceed gas.

## Trigger / activity
- Fresh pin: no pending FreeOpen batch; historical Blockscout recent txs show single EOA `0xE95d...` opens crate3 then reveals within ~5s every 1–3 days (recent open/reveal at blocks 145659099/145659154 on 2026-12-24; previous 144343128/144343174 etc). `/commit` endpoint live (HTTP 200, returns batchId,h,sig for any caller); `/reveal` endpoint live (409 "batch already revealed" on old batch; not tested on pending because none at pin).
- Need an external user to open a FreeOpen batch and leave it pending; cannot manufacture another user's pending batch. Non-atomic, external trigger.

## Flashloan
No principal needed (only gas ~$0.046; FreeOpen pays 2,500 OIL crate cost). Gas cannot be flashloaned; exploit requires external pending batch and multi-tx sequence; LP/receipt/PT/collateral loop not applicable. `flashloan_feasible=false`.

## Bridges (LiFi via r.jina.ai, 2026-12-24 ~20:25Z)
- ETH→Robinhood: 0.01 ETH → 0.009969653099 ETH via Across, 2 s; fees 0.000025 fixed + 0.000000695 relayer + 0.000004652 relayer gas; L1 gas est 0.000023808 ETH; total ~$0.083 on $15.38 (~0.54%).
- Robinhood→ETH: 0.001 ETH → 0.00099023 ETH via LayerSwap, 19 s; fees fixed 0.0000025 + LayerSwap 0.00000726 + source gas 0.00000357; ~1.5–2% total. Fallback canonical Orbit/Arbitrum withdrawal ~7-day challenge + L1 claim.
