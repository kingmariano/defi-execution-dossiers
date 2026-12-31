# EX-174 UNVERIFIED / caveats
- USDC.e assumed $1.00; Relay oracle valued 1.399763 USDC.e at $1.400422.
- Relay ETH->AVAX live quote was captured at 0.01 ETH ($15.344); smaller funding sizes were not quoted. All-in net uses the 0.01 ETH quote costs conservatively; leftover WAVAX is an asset, not burned.
- Relay fee.gas is treated as an additional user-paid L2/AVAX gas cost in the conservative all-in number; if it is already embedded in output amount, target-chain net is ~$1.33 instead of ~$1.26. Both are <$5.
- The fork test/forge script were run against Avalanche archive state via a throttled local proxy to api.avax.network because public endpoints rate-limited bursts. Raw block/state calls at pin 104003209 saved in live_reads_pin104003209.json.
- No transaction was signed, broadcast, approved, or submitted; no funds moved.
