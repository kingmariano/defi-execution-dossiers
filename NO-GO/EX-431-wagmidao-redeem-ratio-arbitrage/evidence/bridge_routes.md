# EX-431 cross-chain funding and repatriation — Harmony One (HALTED)

**No live route exists.** Harmony One stopped block production at block 93,624,315 on
2026-09-10T14:41:43Z. On 2026-12-31 three independent RPCs (`api.harmony.one`,
`harmony-0.drpc.org`, `1rpc.io/one`) still return the identical latest block/hash
(`multi_rpc_probe.json`). A transaction cannot be mined on a halted chain, so neither
funding nor repatriation can execute now.

## Historical / hypothetical routes (only if the chain were restarted)

- **ETH → Harmony gas token (ONE/WONE):** historical route was a CEX withdrawal of ONE to
  a Harmony address (KYC; live fee/min unavailable because chain halted), or a bridge
  (Harmony Horizon bridge — compromised August 2022 and not a safe route; later third-party
  bridges may have delisted Harmony). No live bridge quote can be obtained for a halted
  chain; **UNVERIFIED / not usable**.
- **Harmony → ETH repatriation:** would require (1) swap 0.692 1USDC → GMI → WONE on the
  internal pairs (3.792 WONE at current reserves), (2) bridge WONE/ONE to a canonical asset
  on Ethereum. Horizon bridge is compromised/unsupported; CEX deposit of ONE requires a
  live chain and KYC; fixed costs exceed the ~$0.0033 live value. **Realizable value now =
  $0.**
- **Fallback:** none. Even if a bridge existed, 0.692 1USDC gross is <$5 and live exit is
  ~$0.0033, so no route can make this economical.

## Gas token acquisition

Target gas is paid in ONE (gasPrice 100 gwei at final block; 584,865 gas ≈ 0.0584865 ONE).
At live ONE/WONE ~$0.00088, gas is ~$0.00005; at dossier WONE $0.18122 it is ~$0.0106.
Capital is dust; flashloan is unnecessary. The binding blocker is chain halt + <$5 value,
not funding.
