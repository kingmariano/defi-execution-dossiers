# EX-421 dossier reconciliation

| Item | Dossier claim | Fresh live observation (pin 231435955, 2026-12-31T00:20:28Z, hash 0x27bba58bf3705784afd9194a20a2e98a72b93fb6829c0a50ce95e06f486bb22a) | Difference |
|---|---|---|---|
| Chain | Aurora mainnet chainId 1313161554 (dossier); assignment JSON and pocs/INDEX.csv say "Avalanche" | `eth_chainId` = 0x4e454152 = 1313161554 Aurora; block timestamp/live contract state on mainnet.aurora.dev | **Metadata error in assignment/INDEX chain field**: chain is Aurora, not Avalanche. Contract addresses do not exist on Avalanche. Verdict uses Aurora. |
| Pinned block | 231404000 (ts 1798657758, 2026-12-30 19:09:18Z) | 231435955 (ts 1798676428, 2026-12-31 00:20:28Z) | +31,955 blocks (~5h11m); state unchanged |
| RD4 code | runtime hash `0xdf081dfc6c8c15eb213c0074c3945969cf3a70b4c20a044800e68acde830c7a6`, 1,144 B | same hash `0xdf081dfc...`, 1,144 B (sha256 386868ef...) | identical, not upgraded |
| Deployer USDC.e | 69,978 raw ($0.069978) | 69,978 raw | identical |
| USDC allowance deployer->RD4 | 999,107,354,379,646 raw | 999,107,354,379,646 raw | identical |
| RD4 slot4 multiplier | 1,400,142,262,470,753,400 | 1,400,142,262,470,753,400 | identical |
| RD4 slot0/1/2/3 | owner=deployer, EMPYR, USDC.e, payer=deployer | same | identical |
| TLP reserves | 78,806 raw USDC / 1,211,775,817,488 raw EMPYR | 78,806 / 1,211,775,817,488 | identical |
| Deployer USDC max extractable amount claim | Dossier: "max amount under deployer balance 69,978 raw is 49,979,207 raw EMPYR -> 69,977 raw USDC (49,979,208 -> 69,978+ would revert)" | Actual floor math: `floor(49,979,921 * 1,400,142,262,470,753,400 / 1e21) = 69,978` raw USDC; `49,979,922` pays 69,979 and reverts. Exact-out input for 49,979,921 is 4 raw USDC. Fork test PASS (test_fresh_exploit_max + test_overcap_reverts). | **Dossier off by 714 raw EMPYR on max amount**: max profit is 69,974 raw net of 4 raw swap input ($0.069960 live USDC price), not 69,973 raw; max payout 69,978 leaves deployer 0 raw, not 1 raw. Minor +1 raw USDC correction; does not change verdict. |
| Gas used | 290,078 PoC internal; 374,078 4-tx conservative | Fresh fork: 289,834 internal; 373,834 with 4x21k intrinsic (test_fresh_exploit_max) | -244 gas; immaterial |
| ETH price | $1,556.4162467 at dossier pin | $1,613.21475825 live at 1798676775 | +3.65%; still positive on Aurora |
| Dossier net | $0.038369 PoC / $0.029218 conservative | Fresh on-Aurora: gross $0.069960 - gas $(373,834*70M wei=0.00002616838 ETH)*$1613.2148=$0.042215 => **$0.027744** | Slightly lower due to higher ETH price; still positive on Aurora only |
| All-in from ETH treasury | Dossier ignored bridge | Rainbow Bridge no protocol fee but L1 deposit gas >=$0.10 at live 0.628 gwei (even 100k gas=$0.101); withdrawal finalize another L1 tx >=$0.10; all-in negative (illustrative 150k+150k+gas -> -$0.276) | Dossier omitted mandatory cross-chain funding/repatriation costs; max realizable to ETH treasury = $0 |
| RD3/RD1/RD2 | RD3 dead (address(0) burn), RD1/RD2 slot4=0 | Live slot4: RD1=0, RD2=0, RD3=1,400,142,262,470,753,400; fresh fork tests confirm RD1/RD2/RD3 redeem() all revert; RD3 USDC balance=0 | confirmed |
| EMPYR token USDC | 915,000,000 raw (915 USDC) locked, no sweep | 915,000,000 raw unchanged in fresh fork; dossier 15-test suite/invariant confirms no sweep function | confirmed unreachable |
| Assignment chain metadata | group assignment says chain "Avalanche" | actual chain Aurora; pocs/INDEX.csv also says Avalanche but dossier says Aurora | reported |
