# EX-290 — Siblings, duplicates and overlap check

## Same-protocol / same-bug targets (live at pin 99926447)
All live extractable pairs share the same `DeFiBasket` `0xee13C86EE4eb1EC3a05E2cc3AB70576F31666b3b` and the same `createPortfolio` `_safeMint` callback → `ownerOf(nftId)` read bug. There is no separate deployment or factory family; 15,056 Wallet clones are per-NFT wallets created by this same contract (`tokenCounter=15056`, 45-byte EIP-1167 clones), not independent targets. The live scan found 43 owner/token pairs across 40 owners and 12 tokens; top three are:
| target (owner/token) | chain | address | balance/allowance (stealable) | USD | status |
|---|---|---|---:|---:|---|
| USDC native owner `0x153066...` | Polygon | token `0x3c499c...` | 667,728 units | $0.6676 | live, fork-verified, optimal |
| amDAI owner `0x164df5...` | Polygon | token `0x27f8d0...` | 0.01 amDAI | $0.0100 | live, marginal after gas |
| jEUR owner `0x9b6131...` | Polygon | token `0x4e3dec...` | 0.007284 jEUR | $0.0077 | live, marginal after gas |
| remaining 40 pairs | Polygon | 10 tokens | dust | $0.0246 total | live, below marginal gas ($0.0048/pair) |

Full 43-row table: `evidence/live_allowances.json`.

## Cross-chain / other deployments
- DefiLlama protocol API (`picnic`, adapter `defi-basket/index.js`) lists **Polygon only**; dossier's address-discovery pass found no other chain deployments (creation txs and bytecode lineage tied to Polygon deployers `0x13be...`/`0xeb81...`). No sibling chain table rows apply.
- The successor product "jam" (usePicnic/jam deployments) is a distinct router not sharing this allowance bug (per dossier discovery; not re-audited here).

## Duplicate / overlap against 416 pocs/INDEX.csv and EX-01…EX-223 reports
- `pocs/INDEX.csv` row EX-290 is the only row naming Picnic/this address; no other EX ID targets `0xee13...` or `DeFiBasket`.
- Grep of all `execution-campaign/reports/EX-*/` files for `0xee13C86EE4eb1EC3a05E2cc3AB70576F31666b3b` / `0xee13c86`: **0 hits** (no prior EX report overlap).
- Known batch duplicates checked and **not related**: EX-400/EX-401 vs EX-51 (`Keys` contract), EX-371 vs EX-150 (Poolz vesting). Neither touches Picnic.
- No prior campaign repo overlap known for this Polygon address.
