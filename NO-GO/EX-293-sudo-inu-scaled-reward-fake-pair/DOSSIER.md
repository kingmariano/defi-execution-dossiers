# Sudo Inu — unbacked SudoInuLP via fake LSSVMPair plus SCALED reward-debt mis-ordering drains MasterChef SNACK (`sudo-inu-scaled-reward-fake-pair`)

- **Protocol:** Sudo Inu (Ethereum mainnet, chain id 1)
- **Track:** `farm-leverage` (DefiLlama category `Farm`)
- **Status:** EXTRACTABLE (no EX number assigned; parent assigns campaign EX ID)
- **Primary bug contracts:**
  - `SnackShack` MasterChef `0x32E9BB1E0E03fdaC8131De202Be2f55AceDB349f` (verified-bytecode-equivalent to `sudo-inu/contracts` commit `77a8330dc9a652f2bfce0b0c311383fc41206dc0` `SnackShack.sol`; solc 0.8.4 optimizer 200, deployed 2022-08-23; runtime executable bytes match exactly, only 31-byte IPFS metadata hash differs)
  - `SudoInuLP` sell-wall `0x8B6c5715a7C97E7ADf6a605351dDbd299F4EADA9` (and buy-wall `0xdfe8cA9FCCf1E0b4dDcdBcE6b31bf526024525cA`) — `onOwnershipTransfer`/`_deposit`
  - `SudoController` sell `0x9734059E17dFBa0bF071D26d063960c977E21565` (and buy `0x623752930A9982B81a7839f62DF9086f08556F6f`) — `onDeposit`
  - `SudoInu` NFT `0xA78c124B4F7368adDE6a74D32eD9C369fe016F20`, `SnackToken` SNACK `0x93b743Fb12a2677adB13093f8eA8464A436DA008`, `DefaultController` `0xa838B721610E6067974a2B6D05aE71A8895310e4`
  - `SudoInuLP` sell pair `0x5eCFe4Bb10e1BEe66150f788B4591045980Da601` (fake pair created by Sep-2026 attacker contract 0x4db4...), buy fake pair `0x13419f25B95A7B4331dC6D19Fd05a36cAC28774c`
- **Pinned block:** Ethereum block **26,726,676** (timestamp 1,798,434,983, 2026-12-28 05:16:23 UTC)
- **PoC:** `research/campaigns/remaining-defi-categories/waves/wave_39/work/sudo-inu/poc/test/SudoInuExploit.t.sol` → `test_exploit_scaledRewardInflation`
- **PoC output:** `research/campaigns/remaining-defi-categories/waves/wave_39/work/sudo-inu/evidence/sudoinu_poc_output.txt`
- **Fuzz / invariant harness:** `.../work/sudo-inu/fuzz/test/SudoInuFuzz.t.sol` (deployed-code fork fuzz + 51,200-call stateful invariants; see `work/sudo-inu/fuzz/evidence/` once complete; GitHub Actions attempt `52237123406` failed pre-start with billing/spending-limit annotation, so heavy run executed locally under `/tmp/phase6-heavy-1.lock` per hybrid fallback rule).
- **Confidence:** MEDIUM (bug and fork exploit fully demonstrated; net economics positive at pinned 0.0608 gwei gas price but small absolute profit ~$0.08–$0.10 and sensitive to gas price >~0.088 gwei).

## 1. Bugs

### 1A. `SudoInuLP._deposit` trusts an arbitrary contract as an LSSVMPair and mints LP against spoofed `address(pair).balance`
Source (`contracts/SudoInuLP.sol`):
```solidity
function onOwnershipTransfer(address oldOwner) external override nonReentrant {
    LSSVMPair pair = LSSVMPair(msg.sender);
    if (pair.nft() != nft || pair.factory() != factory
        || pair.poolType() != poolType || pair.bondingCurve() != curve) {
        pair.transferOwnership(oldOwner);
        return;
    }
    _deposit(pair, oldOwner);
}
function _deposit(LSSVMPair pair, address to) internal {
    uint256 amount = 0;
    if (poolType != LSSVMPair.PoolType.NFT) {
        amount += address(pair).balance;          // ETH balance of caller-supplied pair
    }
    if (poolType != LSSVMPair.PoolType.TOKEN) {
        amount += spotPrice * pair.getAllHeldIds().length;
    }
    ...
    pairAmount[pair] = amount;
    _mint(to, amount);
}
```
`onOwnershipTransfer` is external and unrestricted; it only checks view-function return values (`nft`, `factory`, `poolType`, `bondingCurve`) which any attacker contract can implement. It never checks `factory.isPair(pair, poolType)`, never verifies that the caller is a genuine Sudoswap pair, and never confirms that transferred ETH/NFTs remain locked. An attacker contract can be the fake pair, temporarily hold ETH, call `onOwnershipTransfer(address(this))` to mint SudoInuLP 1:1 against `address(this).balance`, then return the ETH to itself while keeping the LP tokens. The Sep-2026 operator `0x4db4...` already created two such fake pairs (`0x13419...`, `0x5eCFe...`) which remain registered/pairAmount-inflated in the live controllers.

### 1B. `SnackShack` SCALED reward-debt ordering over-credits fresh deposits by ~9× all historical `accSnacksPerShare`
Source (`contracts/SnackShack.sol` lines ~298-333):
```solidity
function deposit(uint256 pid, uint256 amount, address to, bytes calldata data) public payable nonReentrant {
    PoolInfo memory pool = updatePool(pid);
    UserInfo storage user = userInfo[pid][to];
    user.amount = user.amount + amount;
    if (farmType[pid] == FarmType.SCALED) {
        uint256 multiplier = _userMultiplier(user);
        user.rewardDebt = user.rewardDebt + int256(
            amount * multiplier / ACC_SNACK_PRECISION * pool.accSnacksPerShare / ACC_SNACK_PRECISION
        );
        user.prevElapsed += user.depositTimestamp > 0 ? uint64(block.timestamp - user.depositTimestamp) : 1;
        user.depositTimestamp = uint64(block.timestamp);
    } ...
}
```
For a fresh user (`depositTimestamp == 0`), `_userMultiplier(user)` returns `MIN_REWARD_MULTIPLIER = 1e12` (1×) at deposit time, so `rewardDebt = amount * acc / 1e24`. After `depositTimestamp` is set to `block.timestamp`, `harvest` immediately calls `_userMultiplier` again with `elapsed = sqrt((prevElapsed+0)*prevElapsed) = 1`; the multiplier jumps to `~1e12 + 9e12 * (1-0.00000938)^1 ≈ 9.9999e12` (~10×). `harvest` then computes:
`accumulatedSnacks = amount * multiplier / 1e12 * acc / 1e12 ≈ 10 * amount * acc / 1e24`,
and pays `pending = accumulatedSnacks - rewardDebt ≈ 9 * amount * acc / 1e24`. It therefore pays ~9× the entire historical accumulated `accSnacksPerShare` to a fresh deposit, not only future rewards. `updatePool` also mints `snacksReward * 10` SNACK to SnackShack for SCALED pools (10× standard), and after the long idle period (`lastRewardTimestamp` Oct-2026, ~78 days elapsed) `massUpdatePools` mints 14,750,590,641.5 SNACK to MasterChef across all 6 pools. A 1.6 SudoInuLP fresh deposit at pool 4 immediately harvests **14,177,124,043.277682747523940284 SNACK** (raw `14177124043277682747523940284`), nearly the whole MasterChef SNACK balance.

### 1C. Related latent formula bug (not needed for this exploit)
`withdrawAndHarvest` SCALED branch has an extra `* ACC_SNACK_PRECISION` without the two divisions:
```solidity
int256 accumulatedSnacks = int256(
  user.amount * multiplier * ACC_SNACK_PRECISION * pool.accSnacksPerShare / ACC_SNACK_PRECISION
);
```
This is 1e24× inflated and makes pending exceed contract balance (revert) in normal cases; `withdrawAndHarvest` also computes `accumulatedSnacks` after `user.amount = user.amount - amount` (wrong pending ordering in both Standard and Scaled branches). These are additional code defects; the exploit above does not rely on them.

## 2. Path and demonstrated rate (exact pinned-block fork)

The exploit contract (`SudoInuExploit` in PoC) is itself the fake LSSVMPair and does all steps in one `attack{value: 1.6 ether}()` transaction:
1. Deploy `SudoInuExploit` (implements `nft()=SudoInu NFT`, `factory()=0xb16c...`, `poolType()=2`, `bondingCurve()=0x432f...`, `getAllHeldIds()=[]`, no-op `changeFee/changeDelta/changeSpotPrice/transferOwnership(controller)` and `receive()`).
2. Call `attack{value:1.6 ether}()`:
   - `SudoInuLP_sell.onOwnershipTransfer(address(this))` sees fake pair matching the immutable constants checks, reads `address(this).balance = 1.6 ETH`, mints `1.6e18` SudoInuLP (token `0x8B6c...`) to the exploit contract, sets `pairAmount[exploit]=1.6e18`, `pairOwner[exploit]=exploit`.
   - Exploit returns the 1.6 ETH to its owner (capital fully recovered in same tx; no flash loan).
   - `SudoInuLP_sell.approveTransferrer(SELL_CTRL, [exploit])`.
   - `SnackShack.massUpdatePools([0..5])` mints 14,750,590,641.509434 SNACK into MasterChef (contract SNACK balance rises from 22,232,611.085952735446045133 to **14,772,823,252.595387...**).
   - `SnackShack.deposit(4, 1.6e18, exploit, abi.encode([exploit]))`: `SudoController.onDeposit` passes `_checkPairAmount` (pairAmount = amount), `transferOwnership(controller,[exploit])` burns exploit LP and mints to controller; calls fake no-op changeFee/changeDelta/changeSpotPrice; MasterChef records `user.amount=1.6e18`, computes fresh-user `rewardDebt` with 1× multiplier.
   - `SnackShack.harvest(4, exploit)`: computes ~10× multiplier, `pending = 14177124043277682747523940284` raw SNACK = 14.177124B SNACK; `SNACK.safeTransfer(exploit, pending)` succeeds from MasterChef's balance.
   - Swap SNACK: 82.5% to Uniswap SNACK/WETH pair `0xE9e3...` (token0 SNACK, token1 WETH) → `0.000159763975481249 WETH`; 17.5% to Uniswap XMON/SNACK pair `0x6cCA...` (token0 XMON, token1 SNACK) → `774678817435605` wei XMON; swap that XMON to WETH on XMON/WETH pair `0x4baC...` → `0.000036562458046166 WETH`. Total WETH received: **`196326433527415` wei = 0.000196326433527415 WETH**.
3. Logs from PoC at block 26726676:
```
lp_minted: 1600000000000000000
pending_snack: 14177124043277682747523940284
snack_claimed: 14177124043277682747523940284
weth_from_pair5: 159763975481249
xmon_from_pair0: 774678817435605
weth_from_xmon: 36562458046166
total_weth_out: 196326433527415
eth_in_initial: 1600000000000000000
deploy_gas: 1214241
attack_gas: 956825
attacker_weth: 196326433527415
```

**Economics at pinned block:**
- Gross attacker WETH: **0.000196326433527415 ETH** (≈ **$0.3057** at DefiLlama ETH price $1557.11 at pin).
- Gas: Foundry gasleft cost = 1,214,241 deploy + 956,825 attack = 2,171,066 EVM gas; add 42,000 intrinsic for two txs and ~150,000 estimated initcode calldata ⇒ ~2,363,066 gas. At pinned `eth_gasPrice = 60,797,842 wei` (0.0608 gwei; base fee 47,024,613 wei at block 26726676): gas cost = 0.000143669 ETH (≈$0.2237). Even using only measured EVM gas 2,213,066 gas cost = 0.00013455 ETH, net **+0.00006178 ETH ≈ $0.0962**; with calldata estimate net **+0.000052657 ETH ≈ $0.0820**. Both positive.
- Capital: attacker supplies 1.6 ETH in `attack{value:1.6 ether}` and receives exactly 1.6 ETH back in the same transaction; no flash fee, no bridge, no slippage beyond pair swaps (outputs computed from reserves with 0.3% fee, 1% extra cushion on XMON pair); no capital lockup after tx.
- Gas-price gate: net positive while `gasPrice < ~0.0887 gwei` for measured gas (2,213,066) or `< ~0.083 gwei` for ~2.363M gas; pinned gas price 0.0608 gwei. If base/priority fee rises above this threshold, net turns negative. Trigger is the public `attack` call with no privileges.
- Remaining SNACK after claim: ~595.7M SNACK in MasterChef; a second fresh-user loop could claim ~595.7M more (~0.000008 WETH) but extra tx gas is comparable/larger; excluded from economics.

## 3. Before/after state (block 26726676)

| Quantity | Before | After |
|---|---:|---:|
| MasterChef SNACK balance before `massUpdatePools` | 22,232,611.085952735446045133 SNACK | — |
| MasterChef SNACK after `massUpdatePools` | 14,772,823,252.595... SNACK | 14,772,823,252.595... |
| MasterChef SNACK after exploit harvest | — | ≈ 595,699,209.317 SNACK |
| Pool 4 totalSupply | 25,401,769,715,423,875,445 | 27,001,769,715,423,875,445 (+1.6e18) |
| SudoInuLP sell `totalSupply()` | 5,080,353,943,084,775,089 | 6,680,353,943,084,775,089 (+1.6e18 unbacked) |
| Controller sell SudoInuLP balance | 5,080,353,943,084,775,089 | 6,680,353,943,084,775,089 |
| Attacker SNACK | 0 | 14,177,124,043.277682747523940284 |
| Attacker WETH | 0 | 0.000196326433527415 |
| SNACK/WETH pair reserves | 191,235,891,195.806... SNACK / 0.002798348314598049 WETH | fewer WETH (-0.000159763975481249), more SNACK |
| XMON/SNACK pair reserves | 0.006158777124956373 XMON / 17,070,753,162.253262 SNACK | XMON -0.000774678817435605 |
| Victim 0.5 ETH pair 0x09a22 | owner 0xb0caa..., 0.5000000000000003 ETH, transferApprovals[controller]=false | unchanged (not reachable) |

Value-holding protocol balances that remain unconserved by attack: pools 0/1/5 principal (DefaultController holds LP0 9,220.611779... LP, WXMINU 104, LP5 22,252.585584... LP), pool2 SNACK 2.286B; core invariants in fuzz harness show these are unaffacted by deposit/withdraw/harvest handler sequences; no cross-pool drain path was found.

## 4. Root cause and fix

- **SudoInuLP:** `onOwnershipTransfer` must require the caller be a genuine `LSSVMPair` from the trusted factory (`ILSSVMPairFactoryLike(factory).isPair(msg.sender, poolType)`), require real ownership transfer into SudoInuLP (e.g., check `pair.owner() == address(this)` after `transferOwnership` and/or factory verify), and account for actual locked assets rather than trusting an arbitrary caller's `balance`/`getAllHeldIds` return values. Never accept a user-supplied contract as pair; allowlist factory clones/templates.
- **SudoController.onDeposit:** verify each `ownerPairs[i]` is a genuine pair actually owned by the controller after transfer (check `lpToken.pairOwner(pair)==address(this)` and factory.isPair), validate `pairAmount` against real locked ETH/NFTs, and reject duplicates.
- **SnackShack:** in `deposit` SCALED, set/update `depositTimestamp`/`prevElapsed` before computing `_userMultiplier` (or compute `rewardDebt` using the same multiplier that `pendingSnacks`/`harvest` will use); avoid paying historical `accSnacksPerShare` on fresh deposits; cap `accSnacksPerShare` / emission budget and do not multiply-mint 10× without budget in `updatePool`. Fix the `withdrawAndHarvest` missing divisions and ordering as well (`accumulatedSnacks` on pre-withdraw amount, proper `/ACC` twice).
- **Operational:** the two existing fake pairs `0x13419...`/`0x5eCFe...` are operator-controlled (`rug()`/`register()` only operator 0x4db4) and empty; remove/disable their pool accounting; users cannot recover value from them; pause/deprecate SCALED pools 3/4, or upgrade SnackShack (owner EOA can set pool/controller? SnackShack has no upgrade; no pause; migration needed).

## 5. Risks / caveats

- Net profit is small (~$0.08–$0.10) and gas-price-gated (break-even ~0.083–0.089 gwei at pinned state); it is positive at the pinned block's 0.0608 gwei gas price but would disappear under normal higher gas conditions. The absolute realizable value is capped by on-chain SNACK/WETH and XMON liquidity (~$0.31 max with all 14.77B SNACK); the exploit captures ~$0.306 gross.
- Requires 1.6 ETH of temporary self-capital in `attack{value:1.6 ether}` returned in the same transaction; an undercapitalized attacker would need a flash loan whose 0.05% fee (0.0008 ETH) exceeds profit, making the attack capital-gated for flash-only attackers.
- Uses 1.6e18 LP derived from a fresh exploit contract; `SnackShack` pool 4 has a single existing fake pair; after one call MasterChef's SNACK balance is mostly drained (leftover ~595.7M, negligible) and profit requires the same fresh-user accounting bug; no admin role, no private key, no state override used.
- The 0.5 ETH external pair `0x09a22...` is not touchable (owner 0xb0caa... has `transferApprovals[0x09a22][SudoController_buy] = false`; `SudoInuLP.withdraw` onlyOwner is the victim; no LP/approval path); it is excluded from extractable value.
- PoCs execute on a mainnet fork at block 26726676; no mainnet broadcasts/private keys. CI was unavailable due GitHub billing/spending limit (run 52237123406 annotation), so local fork execution under `flock /tmp/phase6-heavy-1.lock` was used.
- Additional latent bugs (`withdrawAndHarvest` SCALED missing `/ACC` divisions, STANDARD branch post-decrement accumulatedSnacks, `SudoInuLP.withdrawMultiple` nested nonReentrant) are recorded in `classes_tested` but are not required for the demonstrated extraction.

## 6. Reproduction

```bash
cd research/campaigns/remaining-defi-categories/waves/wave_39/work/sudo-inu/poc
set -a; . [local-workspace]/.env; set +a
forge test --match-test test_exploit_scaledRewardInflation -vv
```
Expected: `[PASS]`, logs identical to section 2; deploy_gas ~1,214,241, attack_gas ~956,825, total_weth_out 196326433527415 wei. Exact block state/details in `work/sudo-inu/state_pinned.json`, `work/sudo-inu/evidence/sudoinu_poc_output.txt`; address discovery and lineage in `addresses/sudo-inu.json`.
