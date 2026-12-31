# EX-366 evidence provenance

All reads were made read-only at Base mainnet block 77072284 (hash 0xe0a64d63...a6fd75b, 2026-12-30T04:27:12Z) unless labelled dossier pin 76524117. RPC used: Base public read endpoint (`https://mainnet.base.org`) via env-free public URL for read-only queries; no keys/URLs with keys are stored. Fork tests used `forge test` on a local fork at 77072284 with deployed protocol bytecode; SPIKE B20 precompile was substituted with an exact-balance ERC20 mock only because local revm lacks Base's B20 precompile (documented in unverified.json).
