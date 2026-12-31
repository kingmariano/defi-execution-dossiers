# EX-328 Stealcam economics (Arbitrum block 537939499)

- ETH/USD Chainlink `0x639Fe6ab55C921f74e7fac1ee960C0B6293ba612` answer `153698000000` / 1e8 = **$1,536.98** (updatedAt 1798603241 = 2026-12-30T04:00:41Z).
- Token `19280`: `previousStealPrice = 109181765377272086 wei` = 0.109181765377272075 ETH.
- Minimum `steal(19280)` payment = `110% * prev + 0.001 ETH` = `121099941914999294 wei` = **$186.13**.
- Seller receipt at min = `prev + 45%*(payment-prev)` = `114544944819249329 wei` = **$176.05**.
- Creator payment = `5363179441977243 wei` = $8.24; protocol keep = `1191817653772722 wei` = $1.83.
- No-victim paths:
  - self-steal loses `6554997095749965 wei` = **-$10.07** before gas (fork-proven, `selfStealLossWei`).
  - atomic flashloan of ETH to self-steal loses the same 6554997095749965 wei plus Aave V3 0.05% premium (5 bps; on 0.1211 ETH = 0.00006055 ETH) -> cannot repay.
- Fresh attacker acquires token 19280 at current min (`121099941914999294 wei` = $186.13); a future victim at next min `134209936106499223 wei` yields seller receipt `126999439301174262 wei` = $195.20:
  - net vs acquisition `5899497386174968 wei` = **$9.07** before gas/bridge
  - gas estimate 266245 * 20026000 wei = 5331822370000 wei = $0.0082
  - Across Arbitrum->Ethereum fee at 0.0059 ETH = 13272820242371 wei = $0.0204
  - net after gas+bridge = **$9.04**
- Dossier's "$175.52 seller net" is the gross receipt for an *existing owner* (zero basis); it ignores that the current owner is `0xb146...` (not the user) and that a fresh attacker must acquire the token, leaving only ~$9 net per min-price victim. Even an existing owner's receipt requires a victim calling `steal`.
- Last `Stolen` event on main contract: block 429881019 (timestamp 1770542603 = 2026-02-08T09:23:23Z), ~325 days before pin; no Stolen logs in blocks 450,000,000-537,939,499. No live per-token approval: only historical Approval for token 39802, `getApproved(39802)=0`, `getApproved(19280)=0` at pin.
- Flashloan: unnecessary (no victim-free path; self-steal loses), not feasible to repay atomically. Aave V3 Arbitrum WETH aToken `0xe50f...8c8` holds `0x3294c44e55858363706` wei WETH with 5 bps premium; Balancer V2 Vault holds `0x5c0b433016be0d154` wei WETH; both only make the loss larger.
- **Realizable expected profit now = $0.00** (victim buyer gate; no live stale approval; self-steal negative).
