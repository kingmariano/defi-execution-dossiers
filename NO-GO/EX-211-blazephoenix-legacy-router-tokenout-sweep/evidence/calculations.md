# EX-211 calculations (Base pin 74760000, ETH/USD $1533.35 Chainlink)

- Legacy Router 0xc08D... WETH balance = 76,749,516,707,846 wei (0.000076749516707846 WETH); code size 10,410 bytes, codehash 0x5d5217... unchanged at 74512823 and 74760000; VERSION() = 1.0.0.
- Input 1e12 wei WETH = 0.000001 WETH = $0.001533.
- Gross net WETH vs input = 76,749,516,707,846 - 1,000,000,000,000 = 75,749,516,707,846 wei = 0.000075749516707846 WETH x $1533.35 = $0.11615052.
- Gas model: 300,000 gas (deposit ~45k + approve ~46k + measured swapExactIn 180,269 + unwrap ~30k) x $9.2001e-9 = $0.002760; L1 data fee ~$0.000003. Base net if funded = $0.113387.
- Flashloan (fork-proven): Aave V3 Base Pool 0xA238... flashLoanSimple WETH 1,000,000,000,000 wei; FLASHLOAN_PREMIUM_TOTAL = 5 bps = 500,000,000 wei ($0.000000767). Repay 1,000,000,500,000 wei; receiver ends 75,749,516,207,846 wei WETH = $0.11614975 gross; net after fee $0.11614975. Unnecessary: working capital $0.00153 << $500.
- Bridge round trip (Relay live quotes):
  - Fund 0.0001 ETH from L1 ($0.153009) -> 0.000086681876354497 ETH on Base ($0.132631), loss $0.020378.
  - Execute: Base ETH = 0.000086681876354497 - 0.000001 input - 0.0000018 gas + 0.000076749516707846 WETH received = 0.000160631393062343 ETH = $0.246304.
  - Repatriate Base -> ETH: live quote 0.00015 ETH loses $0.029216; apply same fixed loss -> final ETH treasury $0.217088.
  - Net vs initial $0.153335 (Chainlink valuation; quote input USD printed $0.153009 by Relay) = +$0.063753 (JSON net_vs_start_usd).
- Min capital: input $0.001533 + gas $0.002760 + funding fee ~$0.020378 = $0.024674 (fits $500).
- Max profit if already funded on Base: $0.113387. All-in from ETH treasury: $0.063753. Both << $5 GO floor.
