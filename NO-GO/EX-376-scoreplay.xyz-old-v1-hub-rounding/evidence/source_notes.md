# EX-376 — code and state anchors

- Base pin 77073274, block hash 0x160e49b9f4edb054c7ef108c8c135c2e8b54f79c3abcfc88f665a5d48a700599,
  timestamp 1798605030 (2026-12-30T04:30:30Z), baseFee 0x4c4b40 (5,000,000 wei), gasPrice 6,000,000 wei.
- Hub 0x8aCe76Ce99032d3F74a12b1258aa645D889fBD0D: 21,888 B, codehash 0x4cc633878e0d5b5eb4b2f5f9468a5d34cb7c9a41ec8a965c1da1ce686d480da3.
- kasd2 0x73a373609e0E74cF01CbA0071e89dF86C3254f28: 5,550 B, codehash 0x481f2ddc3780494929ef432c80eb38299801fd44adbef4d6970c305bc5c1a8b5, name "kasd2", symbol "fkjds", decimals 18, totalSupply 41e18.
- Delegate library 0x88962780c28F04ac9442A4C33910C99afAfBFec1: 3,023 B, codehash 0xff7ce5e18f77ead59bf4fd871158a29c25a581345f997bff7214b114ee13fbe8.
- WETH 0x4200000000000000000000000000000000000006; taxWallet 0x2b9eBaedE84f9C3F56327905b2e9189721cEe11f (EOA, 0 code, 0 WETH at pin).
- lbcs(kasd2): id=1, ethBalance 124,000,000,000,000 wei, initMcap 1, boughtBack 20e18, liquidityDeployed=false, eliminated=false, paused=false, pair 0x9efb...
- lbcs(kasd): id=0, ethBalance 408,000,000,000,000 wei, liquidityDeployed=true (buy/sell blocked), ruggedEthBalances(kasd)=284,402,250,089,996 wei (role-gated; not attacker-reachable).
- hub WETH 408,402,250,089,996 wei = 284,402,250,089,996 + 124,000,000,000,000 exactly; no other LBC bucket.
- Siblings fresh: hub 0xad83 19,486 B WETH 1,100,000,000,000 wei ETH 0; hub 0xfcab 23,143 B WETH 0 ETH 0; current prediction 0x5985 6,480 B USDC 357,970,497 raw; legacy 0x9850 6,244 B USDC 0.
- PoC harness source copied at evidence/ScorePlayExploit.t.sol; fresh fork PASS log evidence/fork_test.log.
