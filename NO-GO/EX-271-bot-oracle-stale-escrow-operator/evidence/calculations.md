# EX-271 calculations (exact)

- BOT Chain pin 35483527 (2026-12-30T02:20:42Z); chainId 677; gas price 20 gwei; BOT = $3.38283 (BOTScan), DEX implied $3.4948
- Stale Pending requests 101-105: 5 × 0.018 BOT = 0.09 BOT escrow; accruedProtocolFees = 0.0706 BOT; coordinator balance 0.1606 BOT (exact reconciliation); registry stake 0.1 BOT.
- Attacker (active operator) receives 90% = 0.081 BOT = **$0.2740 gross**; protocol cut 0.009 BOT accrues.
- Gas: fork measured internal 918,250 + 8×21,000 intrinsic = 168,000 + ~20,000 calldata = **1,106,250 gas** × 20 gwei = **0.022125 BOT** = $0.0748.
- Net after all-in gas (local BOT value): 0.058875 BOT = **$0.1992**. Local BDEX exit: 0.081 WBOT -> 282,056 raw USDT ($0.282056) minus gas $0.0748 = **$0.2072**.
- ETH treasury realizable = **$0.00**: official bridge min amount 10 USD + min fee 1 USDT (live reads getMinAmountUsd=10, getMinFee=1, bridge_out_paused=false); 0.081 BOT is ~0.28 USDT << 10 USDT. Even local net ~$0.20 << $5 floor.
- Minimum local capital: 0.1 BOT stake (recoverable after 1h) + 0.022125 BOT gas = 0.122125 BOT = **$0.4131**. From ETH treasury, bridge min 10 USDT => all-in wallet capital ~$10.05 (mostly retained USDT), still << $500.
- Loopability: none (0 loops). nextRequestId 147 unchanged over 239,133 blocks / 2.08 days; only 5 one-shot stale requests; owner inactive (nonce 423, coordinator nonce 1); no new pending requests.
