# EX-213 calculations (Polygon pin 99625185)

- Prices (DeFiLlama, 2026-12-24T20:50Z): POL $0.056240, USDC $0.999800, ETH $1540.2910.
- Gross: 30,000 raw USDC (0.03) = $0.02999399.
- Gas: measured fork call gas open 303,455 + claim 69,055 = 372,510; intrinsic/calldata allowance -> total 430,000 gas × 280 gwei = 0.1204 POL = $0.00677133.
- Local net after gas: $0.02322266.
- QuickSwap USDC->WPOL quote 30,000 raw -> 534,306,871,604,662,313 wei WPOL ($0.03004958); exit swap gas ~150k = $0.00236209; net after exit ~$0.02091615.
- Repatriation: Across Polygon->Ethereum 29,994 raw and 500,000 raw = AMOUNT_TOO_LOW; 1,000,000 raw quote fee 29,835 raw (2.9835%); ETH->Polygon route ROUTE_NOT_ENABLED; net to ETH treasury $0.00.
- Max local net recorded: $0.0232; expected net to ETH treasury: $0.00; min capital ~$0.037.
