# EX-288 dossier vs fresh live state reconciliation

| Item | Dossier (block 114413199, 2026-12-28T04:59:35Z) | Fresh live (block 114731770, 2026-12-30T01:35:20Z) | Difference |
|---|---|---|---|
| Chain / pin | Cronos 25 / 114413199 | Cronos 25 / 114731770 | +318,571 blocks; same chain |
| Vaults codehash | `0x9f94e97e7a50a244bf4a19b9d4b7087c40ad62157043aa4faccad1c327c75686` | same | unchanged |
| FPP codehash | `0x84cedcb4945f2a6c48d3ab201248d7ac13ef455d8ffc8a267302de6b0372ce6d` | same | unchanged |
| BullishPools codehash | `0x638609d335c970c41f4711ca0a25091620c76563b60c325ed2f76ba73ef71766` | same | unchanged |
| Bullish MERY balance | 982,050 MERY | 982,050 MERY | unchanged |
| Bullish CORGIAI balance | 62,120 CORGIAI | 62,120 CORGIAI | unchanged |
| Bullish PPFT balance | 6,934,020 PPFT | 6,934,020 PPFT | unchanged |
| Bullish xPPFT balance | 53,615 xPPFT | 53,615 xPPFT | unchanged |
| Vaults idCounter | 384 | 384 | unchanged |
| FPP totalPointsUsed | 9,133 | 9,133 | unchanged |
| Vaults totalDepositedAllUsers | 16,069,704.482523197367267937032 PPFT | 16,061,277.364967299318209970792 PPFT | **−8,427.117555898049058 PPFT**; users withdrew between pins |
| Vaults PPFT balance | 16,784,110.062364035205231605243 | 16,775,382.108913179878220538775 | **−8,727.953450855327011 PPFT** | 
| MERY/CORGIAI pools enabled/ratios | MERY 4150e18, CORGIAI 55e18, both enabled | same | unchanged |
| xPPFT market claim | dossier: "xPPFT has no DEX pair" | **WRONG**: VVS xPPFT/WCRO pair `0xA99F134FC1e922Bc78Aa78c5897ce1eeF925b179` and xPPFT/USDC pair `0x647EbF6038C5D8871f7802F04EFD217c8e410FFd` exist | adds $0.5786 max gross if all 53,615 xPPFT sold, still far below $5 and needs ~2,145 children |
| Gross token value | $1.246571 at DefiLlama marks | **$1.177985** live VVS swap output (979,400 MERY + 220 CORGIAI) | −$0.068586 (live DEX price/fee impact vs DefiLlama mark) |
| Gas | $0.2855866 (23,606,406 gas) | **$0.279435** (23.6M gas × 378.75 gwei × $0.031262) | −$0.00615 |
| Net at pin | +$0.960984 on-chain | **+$0.898518 on-chain; +$0.820898 after ETH/Cronos bridge round-trip** | −$0.062466 on-chain; still <$5 |
| Verdict | EXTRACTABLE (MEDIUM) | **NO-GO** because rule requires net ≥$5; total all-enabled-pool gross $3.172604 < $5 | economic floor not met |
