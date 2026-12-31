# EX-132 PFWA legacy market 0 calculations (Robinhood Chain pin 145911552, ETH $1540.48)

- Gross pool / payout: **941718365738548 wei = 0.000941718365738548 ETH = $1.4507** (verified live at pin and fork claim).
- Purchase cost: **0 wei** (`costToBuy(1)=0`, `costToBuyWithFee(1)=0`; buy(1) with msg.value 0 mints 1 wei NO).
- Gas: buy `eth_estimateGas` 143,242; claim measured internal 62,872 -> ~90,000 tx gas; total ~233,242 gas at Base/RH gas price 20,076,000 wei (0.020076 gwei) = **0.0000046826 ETH = $0.0072**. Dossier ~120k-180k assumed; live buy estimate alone is 143k, so modeled total ~233k is safe.
- Entry bridge ETH->Robinhood quote 0.0005 ETH: fee 0.000004629 ETH ($0.0071), output 0.000495371 ETH, 2 s, min deposit 0.000323497 ETH. Min capital = min deposit + fee = **0.000328126 ETH = $0.5055** (fits $500).
- Exit bridge Robinhood->Ethereum quote 0.000941718365738548 ETH: fee 0.000015058 ETH = **1.599%** ($0.0232), output 0.0009266607 ETH, 6 s. On net after gas (~0.000937036 ETH) proportional fee ~0.000014983 ETH.
- **Net after gas and exit bridge = 0.000922053 ETH = $1.42**. This is **$3.58 below the $5 GO floor** before any consideration of the privileged resolver gate.
- Gate: `resolveMarket(0,1)` reverts for random caller ("Factory: unauthorised resolver" in dossier; confirmed eth_call revert at pin); only owner 0x4209... or relayer 0x4f77... may call. Outcome deterministically NO per dossier GeckoTerminal data (not independently re-queried; UNVERIFIED external outcome data), but even a NO resolution only yields the $1.42 above; if resolved YES attacker loses only gas (0 principal at risk).
