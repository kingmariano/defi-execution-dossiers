# EX-307 Foundation H-02 royalty recipient — broadcast package (NO-GO; victim-gated)

**Verdict: NO-GO (`no_go`)**. The H-02 bug is live in deployed `MarketUtils` on Ethereum mainnet at
pinned block **26739869** (2026-12-30T01:34:11Z), and a fresh-pin fork test confirms it: for a
malicious collection returning royalty recipients `[attacker, seller]` with shares `[10000, 0]`,
`MarketUtils.getTransactionBreakdown` moves `sellerRev` into `creatorRev`, pays the seller 0,
pays the attacker the full price (protocol fee = 0), and transfers the NFT to the attacker.
**But there is no victim listing from an attacker-controlled collection, and the attacker cannot
manufacture one permissionlessly**: the victim must own a token from the attacker-controlled
collection, approve the market, and call `setBuyPrice` (escrowing the NFT). Existing collections
cannot be turned malicious: `RoyaltyRegistry.overrideAllowed` is permissioned to collection
owner/admin/registry owner and the fork test confirms an arbitrary attacker's
`setRoyaltyLookupAddress` reverts. Buying one's own malicious collection yields net ETH delta 0 minus
gas (circular zero). Expected profit now = **$0**; min capital with a zero-fee Balancer flashloan
would be gas-only (~$0.07), or ~$0.84 with Aave 1 ETH 5 bps fee; no victim means no execution.

## Addresses (Ethereum mainnet, chain id 1)
- NFTMarket proxy `0xcDA72070E455bb31C7690a170224Ce43623d0B6f` (2261 B; impl slot
  `0x60D0A9f06B4cd5ac1CC3824F7Dad156693dBD328`, 20,565 B)
- MarketUtils `0xB6D575c22872621F8C99ad5384E818Be22454af3` (6561 B, live keccak
  `0x563505dbb575ec5bc59fba803820ee039c0dea50e7249718c92bab222e75a332`; verified source contains
  the `creatorRecipients[i] == options.seller` loop)
- FETH `0x49128CF8ABE9071ee24540a296b5DED3F9D50443`; Treasury `0x67Df244584b67E8C51B10aD610aAfFa9a402FdB6`
- RoyaltyRegistry proxy `0xaD2184FB5DBcfC05d8f056542fB25b04fa32A95D` (impl `0xd389340d95c851655dd99c5781be1c5e39d30b31`); FNDNFT721 `0x3B3ee1931Dc30C1957379FAc9aba94D1C48a5405`
- Base sibling: market `0x7b503e206dB34148aD77e00afE214034EDF9E3fF`, MarketUtils
  `0x564a7Fa4C159713CeCFF35C366ce6766422c22Ee` (same buggy verified source at Base block 77063040)
- Explorer: https://etherscan.io/address/0xB6D575c22872621F8C99ad5384E818Be22454af3

## Files
- `script/FoundationH02Demo.s.sol` — preflight + guarded reproduction actions (`deploy`, `buy`).
  Dry-run default; broadcast requires `CONFIRM_BROADCAST=YES_I_UNDERSTAND_EX307_NO_GO` and `PRIVATE_KEY`.
- `test/FoundationFresh.t.sol` — fresh-pin fork proof at block 26739869, registry gate, and honest
  negative control. `foundry.toml` — solc 0.8.28, no external libs.
- `run.sh` — preflight, fork tests, script dry-run; explicit `--broadcast`.
- `submit.sh` — refuses unless `PRIVATE_KEY`, `CONFIRM_BROADCAST`, private RPC env are provided.
- `unsigned_txs.json` — unsigned illustrative deploy/buyV2 template (do not broadcast for profit).

## Exact commands (env names only; never put keys or key-bearing URLs in files)
```bash
cd execution-campaign/reports/EX-307-foundation-h02-royalty-recipient/broadcast
# Read-only dry-run (default)
export RPC_URL="<your Ethereum mainnet RPC>"
export ETH_FORK_RPC="<your Ethereum archive RPC>"   # optional; needed for fork test
bash run.sh
# Direct fork proof:
ETH_FORK_RPC="$ETH_FORK_RPC" forge test --match-path test/FoundationFresh.t.sol -vv
# Guarded reproduction broadcast (NO-GO; victim required; sends real txs):
export PRIVATE_KEY="<from your own env; never commit>"
export PRIVATE_RPC_URL="REDACTED"   # or https://rpc.mevblocker.io
CONFIRM_BROADCAST=YES_I_UNDERSTAND_EX307_NO_GO ACTION=deploy VICTIM=<victim-address> bash submit.sh
# Only after the victim approves+lists at price P:
ACTION=buy NFT_ADDRESS=<collection> TOKEN_ID=1 PRICE_WEI=<P> CONFIRM_BROADCAST=YES_I_UNDERSTAND_EX307_NO_GO bash submit.sh
```

## Expected output (dry-run)
Preflight prints `chain=1`, code sizes, impl slot, `RoyaltyRegistry.overrideAllowed(existing)=false`.
Fork test logs `seller_delta_wei 0`, `attacker_delta_wei 0`, `attacker_owns_nft 1`,
`registry_override_allowed_existing_false_0 0`, `attacker_set_override_success_0 0` and `[PASS]`.
Script prints `DRY_RUN: preflight OK. VERDICT NO-GO ...`. No transaction signed or broadcast.

## Abort conditions
- chain id != 1; Market/impl/MarketUtils/FETH code size or impl slot changed; MarketUtils getter
  changed; FETH getter changed; `overrideAllowed(FND_NFT721)=true` unexpectedly; `CONFIRM_BROADCAST`
  or `PRIVATE_KEY` missing for broadcast; `ACTION` invalid; for `buy`, missing `NFT_ADDRESS`/`PRICE_WEI`
  or sender lacks ETH for price; victim listing not verified on-chain.

## Cross-chain funding / repatriation
- **ETH -> target chain:** target is Ethereum mainnet (the treasury chain); no bridge. Fund the
  executing EOA with native ETH for gas (measured deploy+list+buy path ~1.124M gas = 0.0000444 ETH
  = **$0.07** at pin base fee 39,448,459 wei and ETH $1546.10). Seller pays their own listing gas.
- **Target chain -> ETH:** proceeds are native ETH on Ethereum; no bridge or swap required. If
  starting from another chain, bridge to Ethereum via canonical rollup bridges, Stargate/LI.FI, or
  CEX withdrawal.
- **Net repatriated value:** $0 now (no victim listing); if a victim existed, profit is the NFT's
  external resale value minus gas/flashloan fee (attacker's price is recovered same tx).

## Private mempool / ordering
Ethereum mainnet: use **Flashbots Protect** `REDACTED` or **MEV Blocker**
`https://rpc.mevblocker.io`. Exact command:
```bash
export PRIVATE_RPC_URL="REDACTED"   # or https://rpc.mevblocker.io
CONFIRM_BROADCAST=YES_I_UNDERSTAND_EX307_NO_GO ACTION=buy ... bash submit.sh
```
Submit the deploy and buy txs privately; do not use the public mempool. A copycat who front-runs the
`buyV2` tx would pay the victim's price and receive the NFT while the attacker (creator recipient 0)
still receives the price as royalty — so the attacker is not drained, but the NFT goes to the
copycat. Private submission avoids tipping the victim listing; use atomic deployment/buy if desired.
For flashloan-funded buys use Balancer V2 Vault `0xBA12222222228d8Ba445958a75a0704d566BF2C8`
(WETH balance 1,215.46 WETH, fee 0 bps at pin) or Aave V3 Pool
`0x87870Bca3F3fD6335C3F4ce8392D69350B4fa4E2` (aWETH 405,054.60 WETH, premium 5 bps): borrow WETH,
unwrap to ETH, `buyV2{value: P}`, receive ETH payout `P`, wrap to WETH, repay `P` (+ `0.0005*P` for
Aave). With no victim listing there is nothing to buy.

## Rollback / exit plan
- `deploy` only deploys an attacker-controlled ERC-721 and mints token 1 to the `VICTIM` address;
  worst-case loss is deployment gas (~$0.056) plus optional mint/buy. If no victim ever lists,
  abandon; there is no recovery needed (collection has no value).
- If `buy` is broadcast and a victim listing exists, the attacker's ETH is returned in the same tx as
  creator payout (protocol fee 0) and the attacker receives the NFT; if resale is impossible the
  attacker holds an NFT of unknown value. Worst-case loss = gas (~$0.07) + flashloan fee ($0 with
  Balancer, ~$0.77 per 1 ETH with Aave) + any failed-tx gas; never send more than the listed price.
