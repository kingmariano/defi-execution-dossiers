# EX-320 calculations and dossier reconciliation

## Pinned state (BSC block 142,280,124, hash 0xdd62bb298a0248ee53d05bcad23509d9b48de289329f8352a73494e427916d64, 2026-12-30T01:30:52Z)
- V1 proxy `0x3C3f2049cc17C136a604bE23cF7E42745edf3b91`, EIP-1967 impl slot = `0x1698E1C459c64bcf8f44D9116260080d15d79E09` (unchanged).
- Code hashes: proxy keccak `0x170511dae00c45892a2a14176dff2e3394e90bdb22345b410ed38a69d3e0e6d8` (1596 B), impl keccak `0x8366dba760933d184ba4d244de820b6d9c3ac20f940e75b0be0cbc4584990cc6` (12970 B), LotteryNFT keccak `0xadfd419bba46ec6880ab2f4f2bb5f71db40fc65e9ea9f823724d00fdd2de2375` (9517 B).
- V1 CAKE balance = `817465310335513216964` wei = 817.465310335513216964 CAKE.
- issueIndex = 499; totalAmount = 35,413.25 CAKE; totalAddresses = 537; lastTimestamp = 1619619097.
- All six issue-499 unclaimed winning tickets still `getClaimStatus == false`, reward `9623165759637800000` wei (9.623165759637802 CAKE) each:
  - 2164676 owner 0x9b4e5fd5ec3aa361da20c5f993b8b7f136aab227, owner code len 0, nonce 12
  - 2168392 owner 0x4d35586dd94da4b85836a3af8c5dc8ef98f25423, owner code len 0, nonce 8241
  - 2171178 owner 0xc198389faaee84940c79b7c441a7a99019df6f32, owner code len 0, nonce 197
  - 2176941 owner 0x5baf7bea3f252f9aa1ed70c2e506e72e49b4a3f9, owner code len 0, nonce 14355
  - 2176951 owner 0x5baf7bea3f252f9aa1ed70c2e506e72e49b4a3f9
  - 2176967 owner 0x5baf7bea3f252f9aa1ed70c2e506e72e49b4a3f9
- `getApproved(token)` = 0 for all six. `isApprovedForAll(owner, operator)` = false for OpenSea conduit/Seaport/Pancake NFT on all four owners.

## Exploit arithmetic
- `totalReward = 84 × 9623165759637800000 = 808345923809575200000` wei = 808.3459238095752 CAKE.
- Residual V1 balance = `817465310335513216964 − 808345923809575200000 = 9119386525938016964` wei = 9.119386525938016964 CAKE.
- 85 copies = 817,968.27... > V1 balance -> `BEP20: transfer amount exceeds balance` revert (fork log `forge_live_verify.log`).
- Caller gate: every loop iteration requires `msg.sender == lotteryNFT.ownerOf(_tickets[i])`; non-owner call reverts `not from owner` (fork PASS).
- Why 84 not 85: `floor(817.465310335513216964 / 9.623165759637802) = 84`.

## Economics if the caller already owned a ticket (theoretical)
- Live CAKE price at evidence collection: $1.476264695 (DefiLlama coins.llama.fi `coingecko:pancakeswap-token`, ts 1798596933).
- Gross market value: 808.3459238095752 × 1.476264695 = **$1,193.3325**.
- PancakeSwap V2 CAKE/USDT pair `0xa39af17ce4a8eb807e076805da1e2b8ea7d0755b` reserves at pin: 253,633.786661495243143270 CAKE / 375,296.223871453773804886 USDT. Fee 0.25% (9975/10000; verified against live router getAmountsOut at latest block `142291553`: exact formula match 1,187.168280636827703337 USDT).
- Output at pin = `375296223871453773804886 × 808345923809575200000×9975 / (253633786661495243143270×10000 + 808345923809575200000×9975) = 1,189.320142211173791735 USDT` (**$1,189.32**).
- Relay quote BSC USDT -> Ethereum ETH for 1,189.320142211173791735 USDT: 0.767213908924283434 ETH, output USD $1,184.140726, total impact $3.948470 (0.33%). `evidence/relay_quote_cake_exit.json`.
- BSC gas: multiClaim ~1,434,584 gas at 0.05 gwei = 0.0000717 BNB ≈ $0.033; swap+approve ~$0.01. Use $0.04.
- Max net if ticket already owned = **$1,184.09**.
- If one could buy the ticket at its legitimate entitlement 9.623165759637802 CAKE ($14.21) + gas $0.04: nominal capital ≈ **$14.25**, net ≈ $1,169.88 — but this purchase is NOT permissionlessly available.

## Actual expected profit now for any external attacker
- **$0**. There is no permissionless acquisition of the ERC-721 ticket: all six unclaimed tickets are held by four EOAs, there is no ticket liquidity pool/lending market/flashloan, no active approval, no on-chain listing/order, and prior report EX-92 (ZoomSwap IoTeX, same bug family) reached the identical NO-GO for the same owner gate.

## Dossier reconciliation
| Item | Dossier (block 141,963,268) | Live (block 142,280,124) | Difference |
|---|---:|---:|---|
| V1 CAKE balance | 817.465310335513216964 | 817.465310335513216964 | none |
| impl | 0x1698... | 0x1698... | none |
| ticket 2176941 claimed | false | false | none |
| unclaimed winners | 6 | 6 | none |
| CAKE price | $1.485550175 | $1.476264695 | −0.62% |
| gross USD | $1,200.84 | $1,193.33 at market; $1,189.32 after DEX; $1,184.09 after Relay | dossier omitted DEX+bridge |
| acquisition | "buy from owner at entitlement (~$14.30)" | impossible without owner cooperation; no approval/listing | dossier's assumption wrong: not permissionless |
| profit now | implied positive | $0 for external attacker; $1,184.09 only if already owner | NO-GO |
