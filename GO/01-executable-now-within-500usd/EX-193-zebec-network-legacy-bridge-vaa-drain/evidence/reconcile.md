# EX-193 dossier vs fresh live reconciliation (2026-12-24)

| Item | Dossier | Fresh live | Difference / impact |
|---|---|---|---|
| Snapshot slot / block | Solana 485,302,333 | scan 485,559,022; proof 485,573,753–843; BSC block 141,298,785 | state unchanged for program hashes and all bridge vault balances/counts |
| Program code | AJnd sha256 b7ba…de1e; zbcK 7fc6…0ed85; BSC Messenger source verified | exact same AJnd/zbcK ELF sha256 and Messenger keccak 0fba…2fdc at fresh reads | no upgrade/pause |
| BSC Messenger | arbiter_fee 0.002 BNB, messageFee 0, public selector 0x6b0724c7, nonce 30→? example count | arbiter_fee 2e15 wei, messageFee 0, selector present, owner 0xdf28…6031, storage slot0 nonce 390; eth_call succeeds with 0.002 BNB and reverts at 0.0019 BNB | fee gate confirmed; next VAA nonce 391 |
| AJnd BNB vaults | 4 profitable full balances 0.05 + 0.01953334 + 0.0189 + 0.01 = 0.09843334 BNB; plus dust 0.001 + 0.0001 | live full = 0.09953334 BNB (6 vaults). Active stream `withdraw_state.amount` locks 100,000 raw in 0.05 vault and 1,000,000 raw in 0.01953334 vault; drainable excess = 0.049 + 0.00953334 + 0.0189 + 0.01 = 0.08743334 BNB; dust drainable 90,000 + 10,000 raw | Dossier overstates drainable BNB by 0.011; two profitable vaults are partial; dust remains below cost. Negative control error 6015 StreamedAmt proves the limit. |
| Gross exit | $44.99 (mark ~$457/BNB) | 8,743,334 raw Portal BNB → 40.282730 USDC via Jupiter (implied $460.73/BNB) | -$4.71 vs dossier |
| Old ZBC | 199.9 ZBC unpriced/illiquid | 199.900632997 ZBC; DefiLlama $0.001409 mark, but Jupiter 400 not tradable and DexScreener pairs null | $0 realizable (no exit) |
| Native SOL in vaults | counted in ~$69.09 total (~0.0107 SOL) | 13 vaults × 890,880 lamports = 11,581,440 lamports ($0.704); proof vault lamports unchanged | not extractable via instant_token_transfer; excluded |
| Solana rent per drain | 0.01345 SOL (~$0.80; 0.0094656+0.00100224+0.00203232+0.00095352) | live rent 2575 lamports/byte: TX 1232=3,502,000; processed_vaa 16=370,800; data_storage 164=751,900; txn_status 9=352,775; signature_set 59=481,525; posted_vaa 232=927,000 = 6,386,000 lamports = 0.006386 SOL ($0.3885) | dossier rent ~2.1× high |
| Cost per drain | $1.72 | $1.3168 (0.002 BNB $0.9226 + BSC gas $0.0020 + rent $0.3885 + Sol fees $0.0037) | -$0.403/drain |
| Net | $38.11 for 4 drains (no bridge) | on-chain $35.0156; all-in $34.5299 after $0.2942 funding + $0.1915 exit/repatriation buffer | still GO >$5 |
| 2w1Q bridge | excluded/unproven | 0.23911205 WSOL + 0.01906667 BNB + ZBC + 0.01 USDTbs; deployed program upgraded at slot 173,953,592 to Xstream ABI; old selectors absent (InstructionFallbackNotFound 101) | UNVERIFIED upside not counted |
| Tx size / real broadcast | single tx assumed | 5-instruction single tx is ~1940 B > 1232 limit; split proof succeeds in 3 txs 739/813/651 B | broadcast package fixed to split txs |
