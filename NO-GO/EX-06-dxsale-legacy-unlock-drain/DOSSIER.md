# DxSale Legacy Locker — Repeat-Unlock Drain (EXTRACTABLE, MEDIUM)

- Protocol: DxSale (DxSale Network launchpad + liquidity lockers)
- Chain: BNB Chain (BSC), chain id 56
- Primary contract: Legacy Liquidity Locker `0xEb3a9C56d963b971d320f889bE2fb8B59853e449` (`DxLockLPDep`, 5,131 bytes, runtime hash `0x9235c7867cce162f46c25b8f8cca636e89671618d8579a0d615b09d5dac3257a`)
- Related in-scope families: `addresses/dxsale.json` (17 readable chains; 24 locker contracts + 31 storage contracts + 3 captured peripheral lockers + DXSALE token). The same vulnerable bytecode exists on Ethereum at `0x1Ba00C14F9E8D1113028a14507F1394Dc9310fbD`, but its `lockFees=1e33 wei` blocks new unprivileged locks. Polygon's `0xEb3a...` is a different bytecode (`lockFees=1e38`). Newer lockers either enforce `block.timestamp > lockedTime` before clearing `locked`, or are owner-gated.
- Owner / history: original owner/deployer `0x47BAcf935066b802EAA0067eC14AB035B24eB78b` transferred ownership to attacker `0xC4574DDEF299e7E563971e200433e592EeaaFA69` in May 2026. Public reports document a May-2026 drain through ownership capture, but the legacy locker still holds residual lock records and token balances (current `lockFees() == 1 wei`), and the repeat-unlock accounting bug remains exploitable by any unprivileged locker creator.

## Bug
`DxLockLPDep.unlockToken(uint256)` (BSC `0xEb3a...`, source `waves/wave_3/work/dxsale/src/0xEb3a...raw.json`, Solidity 0.6.12) has no timestamp guard. It:

1. requires `exists` and `locked`;
2. reads `payoutAmount = DXLOCKERLP[msg.sender][n].lockedAmount`;
3. clears `locked = false` **only inside** `if (block.timestamp > lockedTime)`;
4. never zeroes `lockedAmount`;
5. requires only that the shared contract balance of `lpAddress` is `>= payoutAmount` and transfers `payoutAmount`.

Therefore a fresh caller can call `createLocker{value: 1 wei}(lpAddress, now + 365 days, p, "")`, then call `unlockToken(0)` repeatedly before `lockedTime`. Every call succeeds while the locker's shared balance covers `p`, draining all of that token held for other users (their locks stay recorded with `locked=true`, so their later unlocks fail with insufficient balance).

Note: `createLocker` in this legacy version does **not** call `token0()/token1()` and accepts any ERC-20 `_lpAddress`; it only requires `msg.value >= lockFees` (1 wei), `_locktime > now`, `_tokenAmount > 0`, and `transferFrom(msg.sender, locker, _tokenAmount)`. This makes both LP tokens and ordinary ERC-20s drainable if the attacker can obtain a nonzero balance of the target token.

## Path (PoC, unprivileged)
1. Acquire a small amount of the target pair's LP token by buying the underlying token and minting liquidity (`pair.mint`).
2. `approve(locker, p)` and `createLocker{value: 1 wei}(pair, now + 365 days, p, "poc")`.
3. Loop `unlockToken(0)` while `pair.balanceOf(locker) >= p`; each iteration transfers `p` LP to the attacker. For the PoC pair, 8 calls drain 87,783,511,147,652,264 LP wei against a pre-existing locker balance of 85,337,224,636,201,014 LP wei (attacker's own minted `p` plus the locker's balance).
4. Transfer all drained LP back to the pair and call `pair.burn(attacker)`, receiving WBNB + the paired token.
5. Unwrap WBNB to BNB.

## Before / after state (PoC, BSC fork pinned block 140573747)
- Locker LP before: `85,337,224,636,201,014` LP wei (`0xa81ba90dC89269ca30dc8518b525ca0194E24919` MysterySister/WBNB pair, 0.0127% of pair supply).
- Minted LP locked: `10,972,938,893,456,533` LP wei (from `0.00005 BNB` token buy + `28,005,888,362,978 wei` WBNB liquidity).
- Unlock calls: `8`; locker LP after: `8,526,652,382,005,283` (remainder below payout); attacker LP after drain: `87,783,511,147,652,264`.
- `pair.burn` output: `35,749,318,500,057,113,489` MysterySister units + `224,047,106,903,817` wei WBNB.
- Attacker wealth: start `1,000,000,000,000,000,000` wei → end `1,000,146,041,218,540,838` wei; **net +146,041,218,540,838 wei (0.000146 BNB)** before gas. Forge gas used: `2,138,906`; at current BSC gas price `0.05 gwei` (50,000,000 wei) gas cost ≈ `106,945,300,000,000` wei, leaving ≈ **+39,095,918,540,838 wei (~0.000039 BNB) net** at the pinned block. Gas cost is close to the gross profit; at materially higher gas prices this specific dust pair is non-profitable.

## Economics and scope of accessible value
- Full BSC legacy locker enumeration (`recon/eb3a_summary.json`, `recon/eb3a_value.json`): 13,242 lock records from 6,855 wallets; 8,069 unique lock tokens; 1,271 nonzero balances (1,266 Cake-LP + 5 other tokens). Aggregate WBNB underlying across WBNB Cake-LP pairs is `236.19966316436467 BNB`.
- However most value sits in pairs whose paired tokens block transfers to the pair / burn (nxOwner/newun "Handling Request"/"please wait", 100% burn/fee math, or maxTx chunks so small that repeated partial burns cost more gas than the recoverable WBNB). The 5 non-LP token balances are dust relative to their pools (e.g. 153,602 $Bicurious vs ~7.7e9 pool reserve).
- The PoC pair above is one of 28 both-way-transferable small pairs found by scanning all WBNB pairs at the pinned block; it has the largest locked WBNB share among them (~0.000218 BNB). A listed BNB amount of 236 BNB therefore overstates what an unprivileged actor can economically acquire/redeem today; the code-level bug is live and permissionless, but current realizable value is dust. It would become valuable again if any high-value pair's token restrictions were lifted or a clean pair gained value.

## Reproduction
```bash
# fresh BSC anvil pinned at latest block
anvil --fork-url https://bsc-dataseed.binance.org --fork-block-number <block> --port 39602 --silent
cd research/campaigns/remaining-defi-categories/waves/wave_3/work/dxsale/fuzz
ETH_RPC_URL=http://127.0.0.1:39602 forge test --via-ir --match-test test_exploit_mystery -vv
```
- Harness: `research/campaigns/remaining-defi-categories/waves/wave_3/work/dxsale/fuzz/test/DxSaleMysteryPoC.t.sol`
- Log: `research/campaigns/remaining-defi-categories/waves/wave_3/work/dxsale/evidence/poc.log`
- Discovery/evidence: `research/campaigns/remaining-defi-categories/waves/wave_3/work/dxsale/evidence/discovery.md`
- Addresses/lineage: `research/campaigns/remaining-defi-categories/addresses/dxsale.json`

## Risks / caveats
- The May-2026 exploit was an ownership-capture event and public reports already describe the legacy drain; this dossier records both the historical event and that the residual locker is still live with `lockFees=1 wei` and the same bug. It does not claim the May-2026 loss as newly extractable.
- The PoC uses `vm.warp`/`vm.roll` to pass MysterySister's 10-second per-address transfer cooldown; an on-chain attacker simply waits >10 seconds between token transfers. No admin role, private key, or protocol privilege is used; only `vm.deal` for the attacker's starting 1 BNB capital.
- BSC Etherscan V2 free plan blocks `getcontractcreation`; lineage relies on BscScan creator labels, owner() calls, runtime code hashes, and the public incident transaction annex. No guessed addresses.
- Gas economics are tight for the current dust pair; confidence is MEDIUM because exploitability of the code path is proven but current extractable USD value is negligible.
