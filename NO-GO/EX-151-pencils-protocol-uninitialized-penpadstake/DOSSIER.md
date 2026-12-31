# Pencils Protocol — uninitialized legacy PenPadStake implementation lets anyone forge a claim and take its DAPP balance

**Slug:** pencils-protocol  
**Track:** Farm, Leverage & Liquidity (`farm-leverage`)  
**Wave / agent:** wave 23, agent 7 (queue rank 1113)  
**Verdict:** EXTRACTABLE — confidence HIGH  
**Chain:** Scroll (chainId 534352), pinned block **37112455** (block hash `0x...`; see `work/pencils-protocol/evidence/pinned_state_scroll.json`)  

## Target contracts

| Role | Address |
|---|---|
| Vulnerable old PenPadStake implementation (uninitialized, holds value) | `0x5fc429110a64bc51b57ca86dce1714fd0fbec303` |
| DAPP ERC-20 on Scroll (bridged ScrollStandardERC20) | `0xb0643F7b3e2E2F10FE4e38728a763eC05f4ADeC3` |
| Pencils primary deployer | `0x536975368646c7211D99940CC418Ede1fEE637ce` |
| Pencils active PenPadStake proxy (separate, 0 ETH balance) | `0x8F53fA7928305Fd4f78c12BA9d9DE6B2420A2188` -> impl `0xCf9BeDF1922011dAe7565388B37736bBD677BB22` |
| Other old PenPadStake impl (same code, zero balance) | `0x516629ec1632bd723dbb39b2c697222b612bf416` |

`0x5fc429110a64bc51b57ca86dce1714fd0fbec303` was created directly by the Pencils deployer on Scroll at nonce 4 (runtime size 13,507 bytes; 46 selectors; verified via RPC code and Scroll explorer creation data). It is an old PenPadStake/UUPS implementation deployed directly rather than behind an ERC-1967 proxy. It was never initialized: all getters (`paused`, `totalValueLocked`, `stakedUserCount`, `penToken`, timestamps, roles) return zero/false and `initialize(...)` succeeds. It nevertheless holds **662.55628 DAPP** (`662,556,280,000,000,000,000` raw) at the pinned block.

## Bug

`initialize(address defaultAdmin, address pauser, address upgrader, address owner, address signer, uint256 minStakeAmount, uint256 percentageDenominator, uint256 stakeEndTimestamp, uint256 unlockStartTimestamp, address penTokenAddress)` is callable by anyone because the contract has no initializer guard set (it is a UUPS implementation without `_disableInitializers()` in its constructor path/storage).

Step 1 — attacker calls `initialize` with:
- `defaultAdmin = pauser = upgrader = owner = attacker`
- `signer = attacker-controlled signer address` (this receives `SIGNER_ROLE`)
- `_minStakeAmount = 1`, `_percentageDenominator = 1000`
- `_stakeEndTimestamp = 4,000,000,000`, `_unlockStartTimestamp = 0`
- `_penTokenAddress = 0xb0643F7b3e2E2F10FE4e38728a763eC05f4ADeC3` (DAPP)

Step 2 — attacker calls `claim(UserAllocationData data, bytes signature, address signer)` (`0x7a8d2fe2`). The old implementation requires:
- `data.user == msg.sender`
- `data.functionName == 0xb8b758361d5e84380ef1e632f89d8e76a8677dbc3f4b93a4f9d75d2a6048f312`
- `data.activityName == 0xf0af2647fd5e2c40950f022ae3ee616bac796de5ea6f3316e4c13c4d65ff8c9f`
- a valid ECDSA signature over the data digest recovered to an address with `SIGNER_ROLE` (`0x9f38...`/`0xb75b...` formula; see below)
- `!userClaimed[msg.sender]`, timestamps valid, not paused.

Because the attacker assigned themselves `SIGNER_ROLE` in step 1, they sign the digest with the key whose address they put in `signer` and call `claim` with `data.allocation = 662556280000000000000`. `claim` then executes `penToken.safeTransfer(data.user, data.allocation)` — i.e. transfers the whole DAPP balance of the implementation to the attacker.

The PoC uses the fixed data:
```
user            = 0x70997970C51812dc3A010C7d01b50e0d17dc79C8
allocation      = 662556280000000000000
unlockAmount    = 0
expirationTime  = 9999999999
functionName    = 0xb8b758361d5e84380ef1e632f89d8e76a8677dbc3f4b93a4f9d75d2a6048f312
activityName    = 0xf0af2647fd5e2c40950f022ae3ee616bac796de5ea6f3316e4c13c4d65ff8c9f
userDecision    = 0x00...00
vaultAddress    = 0x0000000000000000000000000000000000000001
```
The contract's ECDSA digest for these fields is `0xb75b670f5c29d7c6e9fac701bea5d6260d58a7d4a1356237565c4dbbf7d8bb0a`. Signing that digest with the test signer key used in the PoC (`0xac0974...`, address `0xf39Fd6e51aad88F6F4ce6aB8827279cffFb92266`, the standard anvil test key) and passing `signer = 0xf39F...` succeeds. On mainnet an attacker generates their own keypair, initializes with that address as signer, and computes the same digest (the digest is independent of `msg.sender`/signer and is bound to the data fields; it can be derived by simulating `claim` and reading the `ecrecover` digest, or by reproducing the contract's `abi.encode` hash).

Note: the same old implementation code is at `0x516629ec1632bd723dbb39b2c697222b612bf416` but it has zero DAPP/ETH balance, so it has no value to take. The active proxy `0x8F53fA...` uses a newer implementation (`0xCf9B...`) with no ERC-20 transfer selector and is initialized; its native balance is 0 at the pinned block.

## State delta (pinned block 37112455, Scroll)

| Account | Before | After |
|---|---:|---:|
| `0x5fc429110a64bc51b57ca86dce1714fd0fbec303` DAPP | 662,556,280,000,000,000,000 raw | 0 |
| attacker `0x70997970C51812dc3A010C7d01b50e0d17dc79C8` DAPP | 0 | 662,556,280,000,000,000,000 raw |
| DAPP totalSupply | 14,684,670.276053418747698399 DAPP | unchanged (transfer, no mint) |
| attacker ETH | minus gas only | minus gas only |

Verified on anvil fork at block 37112455 and in the Foundry fork PoC: the transaction emitted a DAPP `Transfer` from the old implementation to the attacker and the old implementation's DAPP balance became 0.

## Economics

- DAPP at pinned block: Ethereum canonical token $0.00007882; Scroll DAPP/WETH pool (`0x9761fab940dac9cdc40ad83f1ad11a6377e0bf09`, GeckoTerminal) price **$0.0000391444**, pool reserve ~$144.72.
- Gross proceeds: `662.55628 DAPP × $0.0000391444 ≈ $0.02594`.
- Capital required: 0 (no flash loan, no bridging; only two Scroll txs: `initialize` + `claim`).
- Gas: claim test tx used 125,104 gas (test showed 125k); initialization with 10 args is roughly ≤300k gas; total ≲425k gas. Scroll gas price observed ~120,107 wei = 0.000120107 gwei; gas cost `425,000 × 120,107 wei ≈ 5.1e10 wei = 0.000000051 ETH`; at ETH ≈ $1,939 that is ≈ **$0.00010** (even at 1M gas < $0.00025).
- Pool 1% fee and price impact on $0.026 into a $145 pool are negligible (~$0.00026 fee / ~0.02% impact). Net positive ≈ **$0.0255**.
- No oracle/timing gate: once initialized, the forged claim succeeds immediately; only requirement is the victim contract holds DAPP at the pinned block.

This is a real, permissionless positive-net extraction, albeit small (dust-sized residual value). It is reported as EXTRACTABLE (HIGH) per the campaign rule that positive-net secondary findings be promoted rather than softened into a negative.

## PoC

`research/campaigns/remaining-defi-categories/waves/wave_23/work/pencils-protocol/fuzz/test/PencilsProtocol.t.sol::test_exploit_uninitialized_penpad_drains_dapp`

Reproduction:
```bash
cd research/campaigns/remaining-defi-categories/waves/wave_23/work/pencils-protocol/fuzz
set -a; . [local-workspace]/.env; set +a
forge test --fork-url "https://lb.drpc.org/ogrpc?network=scroll&dkey=$DRPC_API_KEY" \
  --fork-block-number 37112455 \
  --match-test test_exploit_uninitialized_penpad_drains_dapp -vv
```
The Foundry fork harness executed all 8 tests (5 fuzz suites x 1,000 runs = 5,000 fuzz runs + state + exploit + known-positive control) on Scroll block 37112455: **8/8 PASS** (`work/pencils-protocol/fuzz/evidence/scroll_fuzz.log`). The same sequence was executed on a local anvil fork of Scroll at block 37112455 using anvil account 1 (`0x7099...`) as attacker and account 0 (`0xf39F...`) as the attacker-set signer: `initialize` succeeded, `claim` emitted the DAPP transfer of 662,556,280,000,000,000,000 raw and the implementation's DAPP balance dropped to 0.

## Other value-holding Pencils contracts checked (for context)

- 15 pToken upgradeable proxies (pWETH/pSTONE/pweETH/pSolvBTC/pDAPP/pSCR/pUSDe etc.) hold the residual ~$44 TVL; `VaultEthV6` has floor-rounded deposit/withdraw (fuzz round-trip and donation tests show no attacker profit), proxies are initialized, and admin/implementation upgrades are privileged to EOA `0x71bEe9da...`.
- “VestFactoryEarlyUser”/“VestFactoryOther” factories hold ~440,054 DAPP; claim functions require a valid signer-role ECDSA signature bound to EIP-712/digest and beneficiary; forged-signature fuzz calls revert; admin can withdraw unclaimed tokens (privileged rug risk, not permissionless).
- Active PenPadStake proxy `0x8F53...` has 0 ETH balance (stale `totalValueLocked` / `stakedUserCount=5979`, stake deadline passed), no reachable value; attacker withdraw/refund/stake fuzz finds no gain.
- Scroll DAPP token `0xb0643...` is standard bridged `ScrollStandardERC20`; totalSupply 14,684,670.276053418747698399 DAPP; no public mint.
- Miner S3 NFTs, ScrollBadge/Attester contracts, and Uniswap V3/V2 stack hold no protocol value; no other uninitialized value-holding implementation found on Scroll or Ethereum deployments.

## Files

- Result JSON: `research/campaigns/remaining-defi-categories/waves/wave_23/results/pencils-protocol.json`
- Address / lineage file: `research/campaigns/remaining-defi-categories/addresses/pencils-protocol.json`
- Pinned state/lineage: `research/campaigns/remaining-defi-categories/waves/wave_23/work/pencils-protocol/evidence/pinned_state_scroll.json`
- Foundry harness: `research/campaigns/remaining-defi-categories/waves/wave_23/work/pencils-protocol/fuzz/test/PencilsProtocol.t.sol`
- Fuzz log: `research/campaigns/remaining-defi-categories/waves/wave_23/work/pencils-protocol/fuzz/evidence/scroll_fuzz.log`
