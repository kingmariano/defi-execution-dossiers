# fantasy.top — EXTRACTABLE: zero-price self-signed sell order plus `burnAfterPurchase=true` burns any FantasyCards NFT

- **Campaign / wave / agent:** remaining-defi-categories, wave 44, agent 21
- **Slug:** `fantasy.top` (Fantasy.top, SoFi, track `payments-fintech`, queue rank 2190)
- **Chain / pinned state:** Base (chain id 8453), block **76,381,500** (`0x48e042946a898bdd6b17af11644875824d43478783cf92b099d74b005270329f`, ts `1798466675`)
- **Status:** positive; no EX number assigned (parent assigns campaign EX IDs)
- **Verdict / confidence:** EXTRACTABLE / HIGH

## Protocol and value-bearing deployments

DefiLlama lists `fantasy.top` as SoFi, chains `["Blast"]`, TVL empty/0, `module: dummy.js`, with no address set. The original Blast V1 deployment is dead-chain excluded (all RPC/explorer endpoints fail; TVL 0; evidence below). Full discovery finds the live Base V3 deployment family, verified with Sourcify `exact_match` and confirmed by on-chain runtime code hashes at the pin:

| Role | Address | Runtime | Deployment (Base) |
|---|---|---:|---|
| `Exchange` | `0x944477131278F358285e1750c278342BE42DEc35` | 12,432 B / `0xacfd71fad5ba762fa895ba4a07d3c5b63f1ea0d38204854ef751c84aaac82ad6` | block 32374085, tx `0x55eb91a3…`, deployer `0x20E94456b5eF4FBD17EaC9059818782026784711` |
| `ExecutionDelegate` | `0xEDf7FEd543af7925Aa6417b2e0C91Ba35d64f103` | 6,557 B / `0x7593335474af56be37233fc14dc174e8d64e955acd397889452c5adffa4c98a0` | block 32374085, tx `0xf3ac61ce…` |
| `FantasyCards` | `0x806aB8Efb6b0Db382A76972AD97Fa830EEd1274E` | 8,024 B / `0x2559960c23eb27af7a368f602a722c3b8d8c75c1db3516fd37845e5af178d8e0` | block 32374085, tx `0x19e51a2b…` |
| `Minter` | `0x0edA1E0e63c665755FD9FebE1b556563164e5E19` | 18,712 B / `0xa01f85753a663fb3656a1c54db223f7f089b65e96c5b389c79a29826df5a597f` | block 32374085, tx `0x2b5a44bb…` |
| `ExecutionDelegate` old | `0x869b8A7fD9821a88906Eb0aE7A4255C044806526` | 6,557 B / same `ExecutionDelegate` hash | block 32374037, tx `0x47dfb06c…`; no card role at pin |

At the pin: `Exchange.owner()` and both `defaultAdmin()` values are the 2/4 governance Safe `0x87300D35353D21479e0c96B87D9a7997726f4c16` (owners `0x2Fb0…`, `0x5309…`, `0x70aC…`, `0xC5b8…`); `Exchange.protocolFeeBps=399`, fee recipient/treasury `0x8Ab15fE88a00b03724aC91EE4eE1f998064F2e31`; `ExecutionDelegate.paused=false`; `ExecutionDelegate.contracts(Exchange)=true` and `contracts(Minter)=true`; `FantasyCards.hasRole(EXECUTION_DELEGATE_ROLE, ExecutionDelegate)=true`; `Exchange.whitelistedCollections(FantasyCards)=true`; `whitelistedPaymentTokens(address(0))=false`, `minimumPricePerPaymentToken(address(0))=0`, `minimumPricePerPaymentToken(WETH)=1e14`. `FantasyCards.tokenCounter()=759,343` (IDs 0–759,342 minted; some already burned, e.g. token 1 reverts `ERC721NonexistentToken`). Core contracts hold 0 ETH. The Minter `defaultAdmin` remains deployer EOA `0x20E9…` (not used in this bug).

Lineage sweep: deployer `0x20E9…` has Base nonce 832 at the pin; CREATE nonce sweep (0..832) plus `eth_getCode` finds exactly 10 code-bearing creations: this core family, the old `ExecutionDelegate`, three 605-byte `OrderLib` libraries (nonces 2/3/11), pre-core `RestrictedToken` "Fantasy WETH"/`FWETH` (nonce 0, 0 ETH, not Base WETH), and `MultiSend` (nonce 37, 0 ETH). No factories. Base deployer `0x70aC…` (the V1 Blast deployer and Safe co-owner/pauser) has nonce 1 and 0 contract creations on Base. Full lineage: `research/campaigns/remaining-defi-categories/waves/wave_44/work/fantasy.top/evidence/lineage.json`.

Blast V1 (dead-chain exclusion): Sourcify chain 81457 still reports `exact_match` deployment for old `FantasyCards` `0x0AAADCf421A3143E5cB2dDB8452c03ae595B0734` (block 2844397), `ExecutionDelegate` `0xA11Bf3A1b86A977e3beAb2a2E20c67ffDE9DEF7e` (block 2844398) and `Minter` `0x86b58ca576c24F79aD1e5459aee01d40BEA22828` (block 2844398), all from deployer `0x70aC9FA233435d1b764DF4e6d2F5C94eB0551918`; the repo's sanity-check script also names old `Exchange` `0x56BFb3a51A7A2D4F685e5107CEE05a58A0F1ad61` (Sourcify 404). Blast RPC/explorer probes all fail (`rpc.blast.io` NXDOMAIN, publicnode/blastapi 403, blast.drpc.org 400, blastscan.io 403, etc.) and DefiLlama `chainTvls.Blast.tvl=[]` (TVL 0). Evidence: `work/fantasy.top/evidence/blast_dead_chain_probe.txt`.

## Bug: `_buy(..., burnAfterPurchase=true)` trusts the self-signed seller order and never checks NFT ownership

`Exchange._buy` (`src_v3/Exchange/src/Exchange.sol`) does:

```solidity
require(sellOrder.side == OrderLib.Side.Sell, ...);
require(sellOrder.expirationTime > block.timestamp, ...);
require(sellOrder.trader != address(0), ...);
require(sellOrder.price >= minimumPricePerPaymentToken[sellOrder.paymentToken], ...);
require(sellOrder.salt > 100_000, ...);
...
address sellOrderSigner = ECDSA.recover(sellOrderDigest, sellerSignature);
require(sellOrderSigner == sellOrder.trader, "invalid signature");
...
_executeFundsTransfer(msg.sender, sellOrder.trader, sellOrder.paymentToken, sellOrder.price);
...
if (burnAfterPurchase) {
    require(whitelistedCollections[sellOrder.collection], "Collection is not whitelisted");
    executionDelegate.burnFantasyCard(sellOrder.collection, sellOrder.tokenId, sellOrder.trader);
}
```

All order fields are attacker-chosen as long as the attacker signs their own order (`sellOrder.trader = attacker`). Using `paymentToken = address(0)` (ETH sentinel) and `price = 0` satisfies the minimum-price check because `minimumPricePerPaymentToken[address(0)] == 0`. In `_executeFundsTransfer`, `msg.value >= 0` passes, and `_transferTo` returns immediately when `amount == 0` before checking the payment-token whitelist. The attacker therefore pays 0 and no token transfer occurs.

The burn call then passes `sellOrder.tokenId` (any token ID, including a victim's) and `sellOrder.trader` (the attacker) into `ExecutionDelegate.burnFantasyCard`. That function only checks the caller is an approved contract and that `revokedApproval[from] == false`; it never checks `from == ownerOf(tokenId)` or that `from` owns the token. `FantasyCards.burn(tokenId)` is only gated by `EXECUTION_DELEGATE_ROLE` and calls OpenZeppelin `_burn(tokenId)` with no owner/approval check.

The same call works through `batchBuy` (multiple signed orders in one transaction, same `burnAfterPurchase` flag), and the order hash (`cancelledOrFilled[orderHash]`) can be made fresh with any `salt > 100_000`.

## Exploit path (minimal)

1. Attacker EOA `A` constructs an `OrderLib.Order`: `trader=A`, `side=Sell`, `collection=FantasyCards`, `tokenId=V` (any existing victim token ID), `paymentToken=address(0)`, `price=0`, `expirationTime=now+1 days`, `merkleRoot=0`, `salt=100001` (or any fresh value > 100000).
2. Attacker signs the EIP-712 digest (domain `Exchange` version `1`, chain 8453, verifying contract `Exchange`).
3. Attacker calls `Exchange.buy(order, signature, true)` with `msg.value=0` (satisfies `onlyEOA`: `msg.sender == tx.origin`), or wraps multiple orders in `batchBuy`.
4. `_executeFundsTransfer` transfers 0 ETH and 0 tokens; `burnAfterPurchase` passes because `FantasyCards` is whitelisted; `executionDelegate.burnFantasyCard(FantasyCards, V, A)` sees `contracts[Exchange]=true` and `revokedApproval[A]=false`; `FantasyCards.burn(V)` burns the token regardless of owner. The attacker does not need to own, approve or even hold any Fantasy card.

## Before / after state (pinned Base block 76,381,500; fork PoC)

| Variable | Before | After |
|---|---|---|
| `FantasyCards.ownerOf(759342)` | `0xb5e00621963ce9a051C938D246bC6aA3012D8dD8` (balance 319) | reverts `ERC721NonexistentToken(759342)`; owner balance 318 |
| `Exchange.cancelledOrFilled(orderHash)` | `false` | `true` (`0xfb478d0050ac6acdf6fdd3afa96ab3fb9023c8902fa6387161a5d66b5e05343f`) |
| Attacker ETH | 1 ETH in fork (gas priced at 0 for the assertion) | 1 ETH (0 paid to Exchange/owner/treasury; only gas in reality) |
| Attacker NFT balance | 0 | 0 (burn is destruction, not transfer) |
| Protocol/core ETH | 0 each | 0 each |

The PoC test `test_poc_arbitraryBurnOfVictimNFTForZeroPayment` passes in CI run **52312057828** (3/3 tests PASS in 2.25 s) and asserts the code hashes, before/after owner and balance, the missing token, filled order hash, and zero ETH paid. Control `test_control_nonBurnBuyPathRevertsForAttacker` uses the same attacker self-signed order with `burnAfterPurchase=false` and shows the normal transfer path reverts, confirming the burn branch is the broken path.

## Economics and severity

- **Attacker:** no positive token/ETH gain; only gas cost (212,840 gas for the single-burn fork call; at Base gas prices this is negligible, and the same attacker can burn all existing token IDs via repeated/batched calls). This is a permissionless destruction/griefing primitive, not a direct value-transfer profit.
- **Victim:** loses an irreplaceable ERC-721 card permanently; no approval or user action is required, and revoking `ExecutionDelegate` approvals does not help because `revokedApproval` is checked against `sellOrder.trader` (the attacker), not the victim. `tokenCounter` is unchanged, so the burned ID can never be re-minted.
- **Gate:** none beyond being an EOA and paying gas; no privilege, capital, oracle, timing, or victim interaction.

## Risks / limitations

- Only existing token IDs can be burned; token IDs must be valid (`_burn` reverts for nonexistent tokens), and the timestamp must be before `expirationTime`.
- `ExecutionDelegate.paused()` is false, `FantasyCards` is whitelisted on `Exchange`, and `ExecutionDelegate` has the card role at the pin. An admin pause/unwhitelist/role revoke could stop the path in the future, but none is in place now.
- `onlyEOA` prevents contract callers, but every EOA can execute directly.

## Fix

In `ExecutionDelegate.burnFantasyCard`, require the token owner to match the `from`/trader whose approval is checked (e.g. `require(IERC721(collection).ownerOf(tokenId) == from)`), or check owner directly in `Exchange._buy`'s burn branch. Also require a non-zero payment token/price or otherwise prevent zero-value buy orders from reaching the burn path, and keep the collection whitelist restricted to the official FantasyCards contract.

## Reproduction

- Harness: `research/campaigns/remaining-defi-categories/waves/wave_44/work/fantasy.top/fuzz/`
- Command: `cd fuzz && BASE_RPC=https://base-rpc.publicnode.com forge test -vvv`
- GitHub Actions CI: run `52312057828` (`ci/heavy.sh --wave 44 --slug fantasy.top --job poc`), 3/3 PASS. Artifacts: `work/fantasy.top/ci-artifacts/run-52312057828/audit-ci-w44-fantasy.top-poc/ci-output/command-poc.log` and `ci-run-poc.log`.
- Result JSON: `research/campaigns/remaining-defi-categories/waves/wave_44/results/fantasy.top.json`
- Address lineage/state evidence: `addresses/fantasy.top.json`, `work/fantasy.top/evidence/state_pin.json`, `work/fantasy.top/evidence/lineage.json`.
