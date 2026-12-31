# Tetu Pawnshop — EXTRACTABLE: repeated `closeAuctionBid` refund drains contract-held ERC20 balances

- **Campaign / wave / agent:** remaining-defi-categories, wave 40, agent 18
- **Slug:** `tetu-pawnshop` (Tetu Pawnshop, NFT Lending, track `lending-credit-nft`, queue rank 1983)
- **Chain:** Polygon (chain ID 137)
- **Status:** positive; deterministic fork PoC passes against current deployed code.
- **No EX number assigned** (parent assigns campaign EX IDs from EX-01).

## Protocol and value-bearing deployments

Tetu Pawnshop is a permissionless ERC-20 / ERC-721 collateral auction market. All 17 deployments discovered were created by one Tetu deployer EOA `0xbbbbb8c4364ec2ce52c59d2ed3e56f307e529a94` (Polygon; 3,493 contract creations total, 1,392 runtime-code-hash clusters). The 17 PawnShop instances are the complete family (creation tx evidence in `addresses/tetu-pawnshop.json`; full deployer clusters in `work/tetu-pawnshop/recon/deployer_clusters.json`).

| Version / label | Address | Access | Code size | Meaningful liquid ERC20s at audit block (USD) |
|---|---|---|---:|---|
| **v1.0.6 main** | `0x0c9fa52d7ed12a6316d3738c80931ecbc6c49907` | open | 19,408 | tetuBAL 0.11 (~$0.07); AVA 1,000,000 has no liquidity and is excluded; TETU 0 (historically drained) |
| **v1.0.5b (PoC target)** | `0xdeabad6cf2ffc7357651d0c52739536e89870532` | open | 19,057 | **USDC.e 8.36**, UNI 1.1 (~$4.89), USDT 1.10, TETU 591.75 (~$0.01), WPOL 1 (~$0.06), tetuBAL 0.1 (~$0.07) → **~$14.48** |
| **v1.0.2a** | `0xe57527957cc0df30d9b102aadbb9ff7d04469279` | open | 18,380 | **USDC.e 5.00**, USDT 1.00001, DAI 0.0016, TETU 11.00 → **~$6.00** |
| **v1.0.3b** | `0x77e3012dd1d768b4897ab20062722c078b388297` | open | 18,535 | **USDC.e 0.113**, USDT 1.00, TETU 397.00 → **~$1.12** |
| v1.0.5c | `0xfc401021f98eab05ed6680d212dcaf700ac82dcc` | open | 19,057 | 1 SACRA (no liquidity; excluded) |
| v1.0.1a/b/c | `0xcbf113b3...`, `0xc54e7010...`, `0x93916e92...` | open | 18,380 | empty |
| v1.0.2b, v1.0.3a/c/d, v1.0.5a | see `addresses/tetu-pawnshop.json` | open | — | empty |
| v1.1.0, v1.0.0a/b/c | `0x603cd2...`, `0xbDE91d...`, `0xDE9aeB...`, `0x3CA8A3...` | restricted (`onlyAllowedUsers`) | 17,522–17,505 | v1.0.0b holds 2000 TETU (~$0.04) plus illiquid airdrops; **not permissionless** |

Aggregate liquid value in **permissionless** shops at the audit block: **~$21.67** (spam airdrops, no-liquidity tokens, and restricted instances excluded). The bug is generic across all versions and can drain every ERC-20 balance held by an open instance, token by token.

## Bug (deployed code)

Two missing state checks in every deployed version:

1. **`closeAuctionBid` never checks `_bid.open` and never marks the bid as already processed before paying.** A bid can be closed repeatedly while the contract still has the acquired token.
2. **`closePosition` does not cancel or invalidate open auction bids** (it only sets `pos.open = false` after returning collateral/deposit). When the position is closed, `closeAuctionBid`'s guard `... || !pos.open` becomes true forever.

Deployed v1.0.5b (`0xdeabad...`) source:

```solidity
function closePosition(uint id) external nonReentrant override {
    ...
    require(pos.open, "TPS: Position closed");
    _removePosFromIndexes(pos);
    borrowerPositions[pos.borrower].removeIndexed(...);
    _transferCollateral(pos.collateral, address(this), pos.borrower);
    _returnDeposit(id);
    pos.open = false;
    // no loop over positionToBidIds; open bids remain payable
}

function closeAuctionBid(uint bidId) external nonReentrant override {
    AuctionBid storage _bid = auctionBids[bidId];
    require(_bid.id != 0, "TPS: Auction bid not found");
    Position storage pos = positions[_bid.posId];
    ...
    bool isLastBid = false;
    if (positionToBidIds[pos.id].length != 0) { ... isLastBid = lastBidId == bidId; }
    require((isLastBid && isAuctionEnded) || !isLastBid || !pos.open || isAuctionOverdue,
            "TPS: Auction is not ended");        // <-- true once pos.open == false
    address lender = _bid.lender;
    lenderOpenBids[lender][pos.id] = 0;
    _bid.open = false;                           // <-- written, but never required in the guard
    IERC20(pos.acquired.acquiredToken).safeTransfer(lender, _bid.amount);
}
```

v1.0.2 and earlier send the refund to `msg.sender` (`safeTransfer(msg.sender, _bid.amount)`), so any caller can repeat the refund; v1.0.5/v1.0.6 send to `_bid.lender`, and the attacker is the lender. The same missing guard exists in v1.0.0–v1.1.0 sources (`work/tetu-pawnshop/src/TetuPawnShop_*.sol`; main v1.0.6 at `src/tetu_shop/contracts/loan/TetuPawnShop.sol` lines 322–343).

## Exploit path (unprivileged)

The attacker needs only a normal EOA/contract and working capital equal to the balance of the target token held by the Pawnshop (returned in the first refund):

1. Acquire the Pawnshop's deposit token (`0.01 TETU` for the live shops; returned on `closePosition`) plus `B` units of the target ERC-20 (e.g., `B = 8.36 USDC.e`; could be flash-borrowed or swapped).
2. Call `openPosition(collateralToken, 1 wei, 0, targetToken, 0, duration=1, fee=0, minAuctionAmount=0)` — `acquiredAmount = 0` forces an **auction bid** path instead of an instant deal.
3. Call `bid(posId, B)` — the shop pulls `B` target tokens from the attacker into its own balance and records the attacker as lender (`_bid.open = true`).
4. Call `closePosition(posId)` as borrower — collateral and `0.01 TETU` deposit are returned; the open bid is **not** cancelled (`pos.open = false`).
5. Call `closeAuctionBid(bidId)` once — returns the attacker's own `B` tokens (working capital fully recovered).
6. Call `closeAuctionBid(bidId)` again — because `_bid.open` is not checked and `!pos.open` is now true, the shop transfers `B` target tokens to the attacker **from its pre-existing balance**. Repeating drains the shop's entire target-token balance (the number of successful repeats is bounded by the contract's token balance; a third call reverts on insufficient balance after all `B` is drained).

Before/after in the pinned PoC (`0xdeabad...`, USDC.e):

| State | Shop USDC.e (6 decimals) | Attacker USDC.e | Attacker TETU deposit |
|---|---:|---:|---:|
| Before `openPosition` | 8,360,000 | 8,360,000 (funded working capital) | 0.02 TETU funded |
| After `openPosition` + `bid` | 16,720,000 | 0 | 0.01 TETU in shop |
| After `closePosition` | 16,720,000 | 0 | 0.01 TETU returned |
| After 1st `closeAuctionBid` | 8,360,000 | 8,360,000 | 0.01 TETU |
| After 2nd `closeAuctionBid` | **0** | **16,720,000** | 0.01 TETU |

Net attacker profit = **8,360,000 USDC.e = 8.36 USDC ≈ $8.36**. The attacker's working capital is returned on the first refund, so the only net new value is the shop's pre-existing balance.

## PoC and reproduction

- **Harness:** `work/tetu-pawnshop/poc/test/TetuDrain.t.sol` (`test_exploit_closeAuctionBid_repeat_drains_shop_USDC`)
- **Config:** `work/tetu-pawnshop/poc/foundry.toml`
- **Trace / evidence:** `work/tetu-pawnshop/poc/poc-trace.log` — `forge test -vvvv --match-test test_exploit` passed at **Polygon block 99826181**, emitting `DrainResult(blockNumber: 99826181, shopBefore: 8360000, shopAfter: 0, attackerProfit: 8360000)`.
- **Reproduce locally:**
  ```bash
  cd research/campaigns/remaining-defi-categories/waves/wave_40/work/tetu-pawnshop/poc
  forge test --match-test test_exploit -vvvv
  ```
  The test forks Polygon `https://polygon-bor-rpc.publicnode.com` at the latest block, verifies the pinned shop USDC.e balance `8,360,000`, funds attacker working capital from existing QuickSwap pairs (USDC.e pair `0x6e7a5FAF...`, TETU pair `0x22E2BDaB...`), executes the six steps above, and requires `shopAfter == 0` and `profit == 8,360,000`.
- **Pinned block:** Polygon `99826181`. Shop address `0xdeabad6cf2ffc7357651d0c52739536e89870532`, implementation code size 19,057 bytes, runtime hash `0x847e73dded9d4a22e697403daa41469a02b187187cade1264b15a082853e39aa`; verified source matches deployed bytecode (Etherscan V2 + Polygon RPC).

## Economics

- **PoC net USD:** +$8.36 (8.36 USDC.e) with ~0.0005 MATIC–equivalent gas on Polygon (<$0.01), no flash-loan fee if attacker supplies the working capital (returned immediately). Net positive.
- **Maximum aggregate extractable from permissionless instances at pinned state:** ~$21.67 in liquid ERC-20s (v1.0.5b ~$14.48 including 8.36 USDC.e + 1.1 UNI; v1.0.2a ~$5.998; v1.0.3b ~$1.120; main v1.0.6 ~$0.073 tetuBAL). Illiquid/spam airdrops, no-liquidity tokens (AVA, SACRA, WGC, PIG, etc.), and `onlyAllowedUsers`-restricted instances (v1.0.0a/b/c, v1.1.0) are excluded. A single attacker contract can repeat the exploit once per token per shop; each requires a separate position/bid and deposit (returned).
- **Capital/lockup:** working capital `B` is returned in the first `closeAuctionBid`; no capital lockup after the second call. A flash loan could scale it to any token balance.

## Risks / limitations

- The target ERC-20 must be transferable normally (standard ERC-20 balances; the shops' meaningful holdings are USDC.e, USDT, UNI, DAI, TETU, WPOL, tetuBAL).
- The first `closeAuctionBid` returns only the attacker's own bid; the drain is bounded by the contract's current balance per token. Working capital must be sourced beforehand.
- Restricted instances cannot be entered: `openPosition`/`bid`/`closePosition`/`closeAuctionBid` are gated by `onlyAllowedUsers` (`controller.isAllowedUser` false for the attacker); they are not counted in economics.
- The historical absence of TETU in the main v1.0.6 shop (0 balance) is consistent with prior use/draining of this same flaw; the exploit itself is proven live on the v1.0.5b instance.

## Suggested fix

Add `require(_bid.open, "TPS: Auction bid closed")` in `closeAuctionBid` and/or a `processed` flag; in `closePosition`, cancel/refund open bids or forbid closing with open bids; ensure `_bid.open = false` is written before external transfer and checked on entry (CEI + effect guard). 
