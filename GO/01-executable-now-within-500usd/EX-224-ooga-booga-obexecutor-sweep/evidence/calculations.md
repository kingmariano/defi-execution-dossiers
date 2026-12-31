# EX-224 calculations (Berachain pin 30789254; exit/ETH pin 26740056)

- ETH/USD Chainlink at 26740056: **$1539.485918**
- BERA/USD Kyber live (1 WBERA -> 0.066040 USDC.e): **$0.06604**
- Swept rswETH raw `25967953823087152` (0.025967953823087152); OFT sharedDecimals=6 removes dust -> sent/received `25967000000000000` = 0.025967 rswETH (dust `953823087152` wei ≈ $0.0016 left on Berachain).
- Curve get_dy(1->0, 25967000000000000) = `28084434332492368` wei WETH = **0.028084434332492368 ETH = $43.24**.
- LayerZero quoteSend at pin (200k lzReceive options): `39854997307021697024` wei BERA = **39.854997 BERA = $2.6320**.
- Funding: LiFi 0.0018 ETH -> 41.432744783862980292 BERA; source gas 0.000007615407947015 ETH; total funding cost **$2.7828**.
- Ethereum exit gas: 400,000 gas * 60 Mwei = `0.00002400` ETH = **$0.0369**; Berachain gas budget 0.005 BERA ≈ $0.0003.
- Leftover BERA after LZ fee/gas = 1.572747; returned at live 1 BERA->ETH quote `40935235479859` wei/BERA = 0.00006438 ETH = **$0.0991**.
- **rswETH-only net = 0.0280844343 + 0.0000643808 - 0.0018 - 0.0000076154 - 0.000024 = 0.02631720 ETH = $40.51**.
- Side tokens converted to BERA (best live Kyber/Quoter routes): pumpBTC 7.919277 + MIM 0.436680 + EUL 0.267713 + LBTC 0.392281 + PENDLE 0.003221 + AIBERA 0.007476 = **9.026647 BERA** (AMM-only conservative pumpBTC 7.308046 -> total 8.415417 BERA); minus 0.003 BERA swap gas; reproduced to ETH at 0.000040935235 ETH/BERA => **$0.57 (AMM-only $0.53)**.
- **Expected net now (rswETH core, headline) = $40.51**; **Max at current state incl side tokens = $41.08**.
- Min capital: 0.0018 ETH + gas funding/exit = `0.00183162` ETH = **$2.82** (0.0015 ETH path if side tokens subsidize LZ fee = $2.36); << $500 budget.
- Worst-case loss: gas + 0.0018 ETH funding if nothing sweeps (~$2.82) and if swept rswETH burns but LayerZero destination delivery fails, loss of swept rswETH value (~$40.5) + fee (~$2.63), no further principal.
