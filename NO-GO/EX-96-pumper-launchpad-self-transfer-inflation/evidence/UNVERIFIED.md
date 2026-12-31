# UNVERIFIED items — EX-96

- **Ethereum-side inbound funding gas ($0.62 estimate):** computed as an assumption from ~2 Ethereum transactions (USDT approval + LayerZero send/swap) and 0.03% Legacy Mesh fee on ~$5; no live Ethereum gas/RPC quote was captured in this package. Even at $0 inbound cost, max net = $2.71 < $5, so verdict does not depend on this estimate.
- **Stable gas for full 47-pool + 3-reward sweep (68.04M gas):** extrapolated from measured fork tests (pool drain 1,147,670 gas for TARGET; reward path 2,931,547 gas for V8; fixed control 43,251 gas). Pools with smaller balances may use slightly less/more; a 2x error still leaves net < $5.
- **No Flashbots-style private relay documented on Stable:** public docs describe deterministic single-slot finality and base-fee-only ordering; `eth_maxPriorityFeePerGas` returned `0x7735940` at pin. Per-validator private submission channels / Enterprise Guaranteed Blockspace API access not verified.
- **Sourcify verified source match:** six runtime variants (7787/7897/8065/8127/8130/8450 bytes) recorded in dossier evidence and fresh code-size check matched all 54 tokens at pin; exact bytecode recompilation from source was not re-run here.
- **Outbound LayerZero quote** is exact for EID 30101 / destination placeholder at block 51825312; final fee depends on destination address/extra options and can change slightly.
