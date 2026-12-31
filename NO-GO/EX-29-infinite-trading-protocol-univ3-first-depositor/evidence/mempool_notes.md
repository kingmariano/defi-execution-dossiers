# Base private-mempool / front-running notes (chain id 8453)

Base is an OP Stack L2 with a sequencer-only transaction path. Per Base documentation
(https://docs.base.org/specifications/transactions/transaction-ordering, fetched 2026-12-22):

- "Base has no public peer-to-peer mempool. Base nodes do not gossip pending transactions to
  their peers. A node that is not the sequencer forwards the transactions it receives to the
  sequencer instead of sharing them with other nodes."
- "Your submission path can see it. The RPC provider, wallet, or relayer you submit through
  receives your transaction before the sequencer does. Some share or sell that order flow to
  searchers."
- "Transactions are not encrypted. The sequencer sees every transaction in plaintext and orders
  it using the rules on this page."
- "To limit who sees your pending transactions, submit them through an RPC endpoint you trust."

Therefore there is no Flashbots Protect (Ethereum mainnet only) or public Ethereum-style
mempool on Base. Private submission route: submit directly to the trusted Base sequencer RPC
(the user's own `RPC_URL`, ideally their own node / dedicated provider endpoint) with
`eth_sendRawTransaction` / `cast send`; do not broadcast through a public socialized mempool or
share raw tx JSON with third-party orderflow sellers. Mitigations: atomic single-tx execution
where possible (not possible for either EX-29's victim-triggered harvest or EX-30's external
owner), keep the exploit path private, pre-arm / pre-check immediately before submission, and
avoid exposing signed transactions to public relays. A provider-level "Optimized Submission"
private path (e.g. Chainstack/other paid Base private route) may reduce orderflow visibility
but still reaches the sequencer in plaintext; exact endpoint availability is account-dependent
and is therefore not encoded in this package (UNVERIFIED).
