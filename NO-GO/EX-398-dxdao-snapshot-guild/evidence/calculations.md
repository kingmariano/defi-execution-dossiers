# EX-398 calculations (pin 50049288, 2026-12-30T04:37:20Z; prices 2026-12-30T05:43:46Z)

- ETH price $1571.02952695; xDAI/WXDAI $1.0000049721 (DefiLlama).
- Guild native balance: `2,049,985,300,000,000,000` wei = **2.0499853 xDAI = $2.049995**.
- Guild WXDAI: `50,000,000,000,000,000` wei = 0.05 WXDAI (no permission).
- Existing totalLocked: `71,000,000,000,000,000` wei. Vault xDXD: same.
- Pair reserves (DXswap xDXD/WXDAI): xDXD `413,125,503,139,819,717`; WXDAI `221,741,649,741,041,957`.
- Minimum lock to exceed 50% of post-lock totalLocked: `L = totalLocked + 1 = 71,000,000,000,000,001` wei xDXD.
  - Post-lock totalLocked = `142,000,000,000,000,001`; execution threshold = floor(totalLocked*5000/10000) = `71,000,000,000,000,000`; attacker votingPower L = `71,000,000,000,000,001` >= threshold.
  - Creation threshold after lock = floor(totalLocked*500/10000) = `7,100,000,000,000,000`; L >> threshold.
- Acquisition quote: `amountIn = floor(rW * L * 1000 / ((rT - L)*997)) + 1e6 = 46,155,665,326,619,848` wei WXDAI = **0.0461556653 xDAI = $0.0461559**.
- Immediate net after drain (no token liquidation): `2,049,985,300,000,000,000 - 46,155,665,326,619,848 = 2,003,829,634,673,380,152` wei = **2.0038296347 xDAI = $2.0038396**.
- After 4h lock expiry, sell back L xDXD into pair reserves (new rT = rT-L, new rW = rW+cost):
  `out = floor(newW * L * 997 / (newT*1000 + L*997)) = 45,926,551,260,844,574` wei WXDAI.
  Round-trip loss = 229,114,065,775,274 wei = 0.0002291141 xDAI ($0.000229).
  Total net with recovery = **2,049,756,185,934,224,726 wei = 2.0497561859 xDAI = $2.0497664**.
- Gas: fork test gas 1,394,720 (concrete exploit; 1,000-run fuzz mean ~1,294,781). At `eth_gasPrice` 2,591,019 wei (0.00259 gwei) = 3,613,? wei = **0.00000361 xDAI ($0.0000036)**. At a conservative 100 gwei it would still only be 0.1395 xDAI (~$0.14).
- Aave V3 Gnosis flashloan fee (5 bps) on 46,155,665,326,619,848 WXDAI: `ceil(amount*5/10000) = 23,077,832,633,310` wei = 0.0000230778 WXDAI ($0.0000231); repay 46,178,742,899,253,158 wei. Balancer V2 flashloan fee 0, fork-tested PASS.
- Relay bridge quotes (live; full JSON in bridge_quotes.json):
  - ETH->Gnosis native xDAI: 0.005 ETH -> `7.771869210221936207 xDAI` (~3 s; total impact -$0.0883 at quote).
  - Gnosis->ETH WXDAI->ETH: `2.049756185934224726 WXDAI` -> `0.00127852645299817 ETH` (at ETH $1571.03 = **$2.0086**; quote-time impact -$0.0565).
  - Full cycle: 0.005 ETH in -> after exploit/recovery 9.821625396156160933 xDAI -> `0.006150473954951994 ETH` = **$9.66245** at ETH $1571.03; input 0.005 ETH = $7.85515; **all-in ETH treasury net = $1.80743**.
- Minimum capital:
  - Local wallet: 0.0461556653 xDAI principal + ~0.00000361 xDAI gas = **0.04615928 xDAI ($0.04616)**.
  - Cold ETH treasury: 0.005 ETH ($7.855) Relay funding quote supplies 7.77 xDAI (far above the 0.046 xDAI needed; exact minimum is lower but fixed Relay fee ~0.00009-0.00012 ETH). Both far below $500.
- Verdict arithmetic: gross $2.049995, local max $2.049766, all-in treasury net $1.8074 < $5 threshold. One-shot: guild native becomes 0; no loop.
