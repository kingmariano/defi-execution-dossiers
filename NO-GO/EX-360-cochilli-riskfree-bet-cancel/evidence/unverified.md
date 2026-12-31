# EX-360 UNVERIFIED items

1. **Live Pyth PNAU price update acquisition**: Pyth Base receiver proxy/impl verified and legacy dummy/VAA rejected (`InvalidUpdateData`); Hermes API `/v2/updates/price/latest` returned HTTP 401 unauthorized at check time. We could not fetch a valid current accumulator/VAA payload covering the exact 5-second open/close windows and broadcast a real `executeBet`. Fork PoC mocks only the external Pyth return values. This does not change the NO-GO: even if live Pyth execution is available, total game old TOSHI value caps below $1.1.
2. **Fast-bridge live quotes**: Relay API HTTP 429, LiFi HTTP 403; canonical Base bridge contracts verified on-chain and Ethereum gas estimate measured. Fast-bridge fee/time/min UNVERIFIED.
3. **Archive differences**: public RPC archive proof window prevented re-reading codehash at dossier pin 76,434,039; live pin 77,062,031 code/source/params verified and fork-reproduced. No evidence of code upgrade (immutable non-proxy).
4. **Other chains**: no cross-chain CoChilli deployment found in wave_46 evidence/inventory; explorer search for other chains not independently exhausted.
