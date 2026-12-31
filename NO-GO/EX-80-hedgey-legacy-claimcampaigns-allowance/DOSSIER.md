# Hedgey — legacy ClaimCampaigns `0xbc452f…` still leaves arbitrary tokenLocker allowances; residual PEX/USDC/WPOL on Polygon is drainable (extractable, no EX number assigned)

## Protocol / scope
- **Campaign target:** `hedgey` (Hedgey; Payments category; track `payments-fintech`; queue rank 685, wave 14 agent 18).
- **Primary finding contract:** legacy `ClaimCampaigns` **`0xBc452fdC8F851d7c5B72e1Fe74DFB63bb793D511`** (runtime 7,555 B, code hash `0x725bc4ce48b9a71a…` on Ethereum/Arbitrum/Optimism/Polygon/Avalanche/Base/BSC/Linea).
- **Affected chain / pinned block / PoC:** Polygon (137), block **99,458,377** (0x5EEF... hash not needed; all reads below at this block); PoC `waves/wave_14/work/hedgey/fuzz/test/HedgeyPolygon.t.sol` (`test_polygonLegacyClaimCampaignsDrainsResiduals`).
- **Main protocol contracts (audited, no exploit found):** current six locker proxies on 11 chains (`0x2CDE…` TokenVestingPlans, `0x1bb6…` VotingTokenVestingPlans, `0x1961…` TokenLockupPlans, `0x73cD…` VotingTokenLockupPlans, `0xA600…` TokenLockupPlans_Bound, `0xdE84…` VotingTokenLockupPlans_Bound); `ClaimCampaigns` v2 `0x8A2725a6…`; `DelegatedClaimCampaigns` v1 `0x5Ae97e47…`; `Hedgeys` NFT `0x2AA5d15E…`; `HedgeyDAOSwap` `0x912F211B…`; OTC/streaming contracts. See `addresses/hedgey.json` and `work/hedgey/evidence/`.
- **Ethereum deployer lineage:** `0x1247f361…` (current lockers), `0x320bcb68…` (old lockers + voting/bound + BatchPlanner + obsolete ClaimCampaigns v0), `0x5a4bc2bd…` (legacy ClaimCampaigns `0xbc452f…`), `0x6f3b8f4a…` (ClaimCampaigns v2), `0x3ae7931e…` (DelegatedClaimCampaigns v1), `0x01cf911d…` (streaming/batch), `0x26adb982…` (Hedgeys/OTC/DAOSwap), `0x0d94087e…` (non-transferable NFT/OTC), `0xde29e8d8…` (TokenVestingLock/BatchCreator), `0xad4f48cd…` (TimeLockedIndex).

## Bug: `createLockedCampaign` approves a caller-supplied tokenLocker; `cancelCampaign` never revokes it
The deployed legacy `ClaimCampaigns` source (verified at `0xbc452f…`) has:

```solidity
function createLockedCampaign(bytes16 id, Campaign memory campaign, ClaimLockup memory claimLockup, Donation memory donation) external nonReentrant {
    ...
    require(claimLockup.tokenLocker != address(0), 'invalide locker'); // no allowlist
    TransferHelper.transferTokens(campaign.token, msg.sender, address(this), campaign.amount + donation.amount);
    ...
    SafeERC20.safeIncreaseAllowance(IERC20(campaign.token), claimLockup.tokenLocker, campaign.amount);
    campaigns[id] = campaign;
}

function cancelCampaign(bytes16 campaignId) external nonReentrant {
    Campaign memory campaign = campaigns[campaignId];
    require(campaign.manager == msg.sender, '!manager');
    delete campaigns[campaignId];
    delete claimLockups[campaignId];
    TransferHelper.withdrawTokens(campaign.token, msg.sender, campaign.amount); // no allowance reset
}
```

Any address can be `claimLockup.tokenLocker`. An attacker:
1. Deposits `amount` of a token that the legacy contract already holds pooled balances of (from other campaigns or residual airdrops), approving enough for `TransferHelper.transferTokens`.
2. Calls `createLockedCampaign` with `manager = attacker`, `claimLockup.tokenLocker = attacker`, `tokenLockUp = Locked`, and then `cancelCampaign` in the same transaction/block. `cancelCampaign` returns the attacker's deposit but leaves `allowance(ClaimCampaigns, attacker) = amount`.
3. Calls `token.transferFrom(ClaimCampaigns, attacker, amount)` as the approved tokenLocker and pulls the contract's **pre-existing pooled balance** of that token (up to `amount`).

The legacy contract has no `usedIds`/allowlist/reentrancy guard against this sequence; the only requirement is owning `amount` of the token temporarily or sourcing it for the atomic create+cancel.

This is the same class as the April 2024 Hedgey exploit (`0xBc452f…`, documented by Hedgey/CUBE3/CertiK); the contract was never re-deployed/replaced on most chains and still has the vulnerable bytecode. The replacement production contracts (`0x8A2725a6…` and `0x5Ae97e47…`) add `tokenLockers[tokenLocker]` allowlisting and `allowance == 0` checks in `cancelCampaigns`, so they are not affected by this path.

## Exact exploit path (Polygon PoC, block 99,458,377)
`test_polygonLegacyClaimCampaignsDrainsResiduals` (attacker `0x…BEEF`; `_drain` called for USDC then WPOL):

1. At the pinned block, legacy `0xbc452f…` holds:
   - Native USDC `0x3c499c542cEF5E3811e1192ce70d8cC03d5c3359`: **30,000 units = 0.03 USDC** (`balanceOf` 30000).
   - WPOL `0x0d500B1d8E8eF31E21C99d1Db9A6444d3ADf1270`: **100,000,000,000,000,000 wei = 0.1 WPOL**.
   - (Also `0xc2132D05…` USDT0 20,000 units = 0.02 USDT0 at pin; not included in the passing PoC.)
2. For each token, the PoC supplies the attacker with `residual` tokens from a whale (fork `vm.prank(Binance 8 / Binance)` capital provisioning), approves `0xbc452f…`, and calls `createLockedCampaign` with a unique id, `campaign.manager = attacker`, `campaign.tokenLockup = 1 (Locked)`, `claimLockup.tokenLocker = attacker`.
3. `cancelCampaign` returns the deposit to the attacker; `allowance(ClaimCampaigns, attacker)` remains `residual`.
4. Attacker calls `token.transferFrom(0xBc452f…, attacker, residual)` and receives the legacy contract's pre-existing residual balance. After the call the attacker holds **2×residual** (own deposit returned + drained residual). The legacy contract balance for both tokens drops to **0**.

PoC output (from `polygon_poc.log`):
```
[PASS] test_polygonLegacyClaimCampaignsDrainsResiduals()
token: ... USDC  residual_drained: 30000  attacker_balance_after: 60000
token: ... WPOL  residual_drained: 100000000000000000  attacker_balance_after: 200000000000000000
```

## Economics (Polygon snapshot)
- USDC 0.03 × $0.999869 = **$0.03000**; WPOL 0.1 × $0.056316 = **$0.00563**; total drainable residual = **$0.03563** (plus 0.02 USDT0 ≈ $0.02 not included in the passing PoC).
- Polygon gas at snapshot: base fee/gas price **276 gwei**; PoC execution gas **1,143,392** for both tokens = 0.3156 POL ≈ **$0.01777** at POL $0.05632. Net ≈ **+$0.0179** (single-chain, no bridging, no flash loan; attacker capital is returned in the same create+cancel sequence).
- Base also has residual NEGED 7,920 (~$0.074 at Blockscout exchange rate) / USA 1; those remain separate from this Polygon PoC. Ethereum/Arbitrum/Optimism/Avalanche residuals are zero-liquidity spam (HDSF/BIGCAT/TACO/SEAL/STAAV, no DEX pairs). BSC legacy token holdings could not be enumerated with free explorers (`eth_getLogs`/account APIs require paid plan; BscScan Cloudflare-blocked; archive RPC unavailable), but native BNB balance of `0xbc452f…` is 0 on BSC and its runtime hash is identical to the drained Ethereum deployment.
- No admin/role/signature/timing gate beyond holding the temporary `residual` token amount; `cancelCampaign` has no same-block restriction, and on Polygon the create/cancel/drain sequence executes atomically in one test transaction.

## Main protocol audit summary (why the primary target contracts are not the finding)
- Forge fork at Ethereum block **26,681,509** against deployed bytecode (not a model): 11/11 tests pass, 7 fuzz properties at 1,000 runs each — lockup/vesting plan redemption conservation (`testFuzz_tokenLockupConservation`, `testFuzz_tokenVestingConservation`), segment/combine conservation, Hedgeys NFT early/double-redeem protection, ClaimCampaigns v2 cancel leaves zero allowance and rejects arbitrary lockers, DAOSwap no-profit unlocked/future-lock paths and third-party swap isolation.
- Known-positive control `test_knownPositive_mockVulnAllowanceDrained` deploys a mock legacy-allowance contract and the same harness drains 1,000 mock tokens; `test_legacyClaimCampaignsPathStillLive` reproduces the exact path against real `0xbc452f…` on the Ethereum fork.
- All 11 DefiLlama chains + zkSync Era verified by `eth_getCode`/runtime hash (see `work/hedgey/evidence/hedgey_multichain_hashes.json`); core lockers hold material value (~$73.5M at snapshot prices on Ethereum alone), but no unprivileged drain was found in the current locker/NFT/claim/OTC logic.
- Full current-claim/DAOSwap analysis: `work/hedgey/fuzz/fuzz_run1.log`, `work/hedgey/fuzz/polygon_poc.log`.

## Reproduction
```sh
cd [local-workspace]/research/campaigns/remaining-defi-categories/waves/wave_14/work/hedgey/fuzz
forge test --fork-url https://polygon-bor-rpc.publicnode.com --fork-block-number 99458377 \
  --match-contract HedgeyPolygonTest -vv
forge test --fork-url "$BLOCKPI_RPC_URL" --fork-block-number 26681509 --match-contract HedgeyForkTest --fuzz-runs 1000 -vv
```
Expected: `HedgeyPolygonTest` 1/1 pass, draining 30,000 USDC units + 0.1 WPOL; `HedgeyForkTest` 11/11 pass with 1,000-run fuzzes.

## Risks / limitations
- The extraction value is tiny (cents; Polygon residual dust after the 2024 exploit) and is a **legacy known-bug residual**, not a fresh bug in current Hedgey lockers/claims. It is reported because it is live bytecode, unprivileged, and net-positive after gas at the pinned Polygon state.
- The BSC legacy instance's ERC20 token list could not be enumerated with free tooling; only native balance 0 and identical runtime code were verified. Do not assume BSC residual is zero.
- The PoC funds the attacker's temporary deposit with `vm.prank(whale)` in the fork; this is capital provisioning only. On mainnet an attacker can use any owned/borrowed residual-sized token balance (no flash loan required; deposit is returned by `cancelCampaign`).
