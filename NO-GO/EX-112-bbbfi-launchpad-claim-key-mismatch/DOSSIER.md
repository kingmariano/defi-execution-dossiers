# BBBFi Launchpad — `claim()` guard/beneficiary key mismatch (unbounded mint)

**Status:** EXTRACTABLE (HIGH confidence). Realized historically on XDC mainnet; still live.
**Protocol:** BBBFi Launchpad (`BBBPumpFun`, DefiLlama module `bbbpump/index.js`)
**Track:** `prediction-launchpad` (Launchpad / bonding curve)
**Chain:** XDC Network (chain id 50)
**Primary contract:** `0x2E24BFdE1EEDa0F1EA3E57Ba7Ff10ac6516ab5Ec` (`BBBPumpFun`, verified source)
**Related family (same selector / same bug):** `0x759c1d3432832834237d5693f979ff842dd222e4`, `0x4743c9ce6172e8e978d345e0872b3bce00a37188`, `0x19ba186ae80897b9565109ddae8d58ef26a88ff5`, `0x3ff5ed2b7352d57790cbfe312c80cc5f97daf103`, `0x5f3fdf68f68d10b5b83670a061cd34d9edfe75cd`, `0xb15179b1d4b1dd2ce5c93ea2ca7e54b1c716e0bc`, `0xb4f33ea79264496e6f338b6fb65db57950f2dcb4`
**PoC:** `research/campaigns/remaining-defi-categories/waves/wave_18/work/bbbfi-launchpad/fuzz/test/BBBFiExploit.t.sol` (fork block `110665727`; output `.../work/bbbfi-launchpad/poc_output.txt`)

## 1. Bug

`BBBPumpFun.claim(uint256 index, address account)` (verified source `contracts/BBBPumpFun.sol` lines 563–570):

```solidity
function claim(uint256 index, address account) external {
    if (!claimed[msg.sender][index]) {            // guard keyed by msg.sender
        DropToken memory dropToken = getDropToken(index);
        (uint256 claimAmt, , , ) = getClaimAmt(index, account); // amount keyed by account
        PointToken(dropToken.token).mint(msg.sender, claimAmt); // minted to msg.sender
        claimed[account][index] = true;           // write keyed by account
    }
}
```

The guard checks `claimed[msg.sender][index]`, while the write sets `claimed[account][index]`. When
`account != msg.sender`:

* `getClaimAmt(index, account)` returns the snapshot holder's drop share for `account`
  (`dropAmt * getPastVotes(account, snapshotId) / getPastTotalSupply(snapshotId)`);
* the tokens are minted to `msg.sender` (the attacker);
* `claimed[account][index]` is set, but `claimed[msg.sender][index]` remains `false`, so the attacker
  can call the same function again with the same (or any other) snapshot holder as many times as
  desired, minting the same amount each time.

Passing `account = msg.sender` only claims once; passing any snapshot holder with non-zero mBBB
votes at the drop's `snapshotId` gives an unlimited mint of that graduated launch token.

Related facts:
* `snapshotId` is recorded in `moveLiquidity()` when the bonding curve reaches `maxXdc` and graduates
  into a Uniswap-V2 `WETH/token` pair; `dropAmt = 4%` of the pre-graduation supply is reserved for
  mBBB snapshot holders.
* For SHIFU (drop index 20, graduated at snapshotId 19, block 104,999,932):
  `snapshotTotalSupply = 1,055,357,273,721,302,484,754,893,424`,
  `dropAmt = 178,885,438,199,983,175,712,701`, top snapshot holder
  `0x4A559132f7105fF9DA5dD199cEc6Ed9402F2B358` has `906,843,729,851,611,000,000,000` votes,
  so `claimAmt = 153,712,057,549,386,603,473,318` wei SHIFU (**153,712.0575 SHIFU per call**).
* For BTST (drop index 663, snapshotId 18), holder `0x9192Bb68BEa12D68eE9C297B9E62C8e3cdcFE16F`
  yields `claimAmt = 5,676,841,943,813,321,461,426` wei BTST per call (verified in fork test).

The same `claim(uint256,address)` selector `0xddd5e1b2` and identical guard pattern are present in
the seven older `BBBPumpFun` family contracts created by the same deployer (`0x2475Dcd4Fe333bE814Ef7C8f8CE8A1E9B5FcDEA0`).
The fork test confirmed repeated claims with `account = 0x2475Dcd4...` on three older deployments
(`0x19ba...`, `0x5f3f...`, `0xb151...`); their claim functions leave `claimed[msg.sender] == false`
while minting to the caller.

## 2. Path (no privilege, no capital beyond gas)

1. Pick a graduated drop index whose `snapshotId != 0` (SHIFU index 20 or BTST index 663 on
   `0x2E24...`; old pumps have indices 1/2).
2. Pick a snapshot holder `account` with non-zero `getPastVotes(account, snapshotId)` (for SHIFU:
   `0x4A559132f7105fF9DA5dD199cEc6Ed9402F2B358`; for BTST: `0x9192Bb68BEa12D68eE9C297B9E62C8e3cdcFE16F`).
3. From attacker contract `A`, repeatedly call `BBBPumpFun.claim(index, account)`. Each call mints
   `claimAmt` of the drop token to `A`. `claimed[A][index]` stays `false`.
4. Swap the minted drop tokens into the locked Uniswap-V2 `token/WETH` pair
   (`0x70C0d7A6493C4510039932EC28A5a3934B65BeCA` for SHIFU, `0x36882f8fB918e4Fc98153bec7e323A4a8032c322`
   for BTST) with `pair.swap(0, amountOut, A, "")`, receiving WETH (1:1 XDC) and optionally unwrapping.

## 3. Before / after state (fork block 110,665,727; latest state unchanged from 2024–2025 txs)

| State | Before | After PoC (1,000 repeats) / historical |
|---|---:|---:|
| Attacker SHIFU | 0 | 153,712,057,549,386,603,473,318,000 wei (153,712,057.55 SHIFU) after 1,000 claims |
| SHIFU `totalSupply` | current 37,808,558,635.079735… tokens (initial graduation supply ~8.94M; inflated by repeated mints) | historical 245,910+ additional claims minted into existence |
| SHIFU/WETH pair WETH reserve | 115.632485297109724002 WETH (current, before PoC) | PoC: -0.466827014070470876 WETH; historical: initial 1,000,000 → 115.632485 (999,884.3675 drained) |
| SHIFU/WETH pair SHIFU reserve | 37,806,816,467.073814 tokens | PoC adds 153,712.0575 SHIFU; historical exits added ~37.8B SHIFU |
| BTST/WETH pair WETH reserve | 5.580005923511840243 WETH (initial 10,000) | historical net -9,994.419994 WETH |
| Attacker WETH after PoC | 0 | 466,827,014,070,470,876 wei (0.466827 WETH) |
| `claimed[attacker][20]` | false | **false** (guard never set); `claimed[victim][20]` = true |

## 4. Economics (historical realized and current runnable PoC)

Historical (already executed on-chain):
* SHIFU/WETH pair: initial WETH reserve **1,000,000 XDC**. From block 104,999,932 to 109,899,308,
  355 swaps sent **999,884.3675147028 WETH** out (WETH in = 0). The first exploit tx
  `0x499ade6b251f030c1f83bb3e6cb4fe6039caa7a45c3ffcfc50dc8e09202e4a2f` (block 104,999,932)
  performed 514 claim mints of 153,712.0575 SHIFU and swapped for 949,864.3865 WETH; the second
  `0x7df08f5d75b48a152db9f0ab65d2ebb1c76051dca3d03e143cbd0be80481a835` (block 105,129,391)
  performed 483 claim mints and swapped for 38,233.0029 WETH. The remaining pair WETH is
  115.632485297109724002.
* BTST/WETH pair: initial WETH **10,000 XDC**, 188 swaps, WETH in 42,274.68795678607, WETH out
  52,269.107950862555 → **net 9,994.419994076485 WETH** extracted; first big tx
  `0xcc2074eecd6baf97d54d239ed3a93e8dd0323a25d91c42c89f493ac6a72022ca` block 85,819,032
  sent 16,837.2112 WETH out.
* Combined net historical extraction: **1,009,878.7875087793 XDC**; at the DefiLlama XDC price
  $0.0256209/XDC (2026-12-23) ≈ **$25,874**.

Current runnable PoC (fork block 110,665,727):
* 1,000 repeated `claim(20, 0x4A55...)` calls + one pair swap:
  * SHIFU minted: 153,712,057,549,386,603,473,318,000 wei
  * WETH out: 466,827,014,070,470,876 wei (0.466827014 XDC)
  * measured gas (claim loop + swap, `gasleft` delta): 28,334,738 gas
  * gas cost at current XDC effective gas price 13.5 gwei: 0.382518963 XDC
  * **net +0.084308051 XDC (≈ $0.00216)**, before tx base overhead; scaling further reduces marginal
    output because the pair is already deeply imbalanced (37.8B SHIFU vs 115.6 WETH).
* At lower gas prices (XDC minimum gas price 0.25 gwei) the same loop costs ~0.007 XDC and profits
  ~0.46 XDC per 1,000 claims; at 13.5 gwei the positive region is around ~1,000–5,000 claims.
  Trigger is not capital/timing/oracle: anyone can run the loop; the only gate is gas price.
* Residual value in vulnerable family pairs still reachable with the same bug:
  SHIFU 115.632485 WETH + BTST 5.580006 WETH + old-family pairs 3.490547 WETH
  (0.490547 on 0xE31Caa…, 1 each on 0x34569e…, 0xbe57e3…, 0x5724a2…) = **124.703038 WETH ≈ 124.70 XDC**.
  BBBPump's native XDC balance 36,122.83 XDC is ungraduated bonding-curve reserve and is **not**
  reachable through `claim` (snapshotId=0 for those 668 drops; `getClaimAmt` returns 0).

## 5. Risks / caveats

* Residual pair liquidity is largely drained (already exploited). The PoC shows positive net only
  marginally at the current 13.5 gwei effective gas price; the historical extraction is unambiguous
  and large. The bug remains live and unpatched (contract is non-upgradeable, source verified).
* The write `claimed[account][index] = true` also lets an attacker set any third party's claimed flag,
  permanently blocking that holder's legitimate claim (griefing side effect).
* Secondary non-value issues observed: `OptimizedIterableSet.add/remove` is inherited publicly by
  BBBPumpFun (anyone can mutate displayed active-index set; no funds), and MegadropBBB `price=0`
  lets anyone call `drop()`/`_snapshot()` and advance the snapshot clock (no direct value path).
* No admin/owner role is needed. Owner `0x2475...` and foundation are not involved in the exploit.

## 6. Reproduction

```bash
cd [local-workspace]/research/campaigns/remaining-defi-categories/waves/wave_18/work/bbbfi-launchpad/fuzz
# pick a recent block available on the public XDC RPC (state is static since 2025):
FORK_BLOCK=$(cast block-number --rpc-url https://erpc.xinfin.network)
export FORK_BLOCK=$((FORK_BLOCK-20))
forge test --match-path test/BBBFiExploit.t.sol -vv \
  --fork-url https://erpc.xinfin.network --fork-block-number $FORK_BLOCK
```

Result in `poc_output.txt`: 4/4 tests passing (`test_claimBug_repeatWithVictimAndDrain`,
`test_claimBug_secondGraduatedToken_BTST`, `test_historical_drain_evidence`, `test_oldFamily_sameClaimBug`).
