# DevvE — Fias vesting proxy arbitrary-allocation drain (unprivileged existing-investor theft)

**Campaign:** remaining-defi-categories · **Wave 47 / Agent 6** · **Queue rank 2310** · **Target:** `devve` (DevvE, Launchpad, prediction-launchpad track)
**Verdict:** `EXTRACTABLE` · **Confidence:** HIGH (deterministic fork PoC on deployed code) · **Pin:** Ethereum block **26,729,567**
**PoC:** `research/campaigns/remaining-defi-categories/waves/wave_47/work/devve/fuzz/test/FiasVestingDrain.t.sol`
**CI proof:** GitHub Actions run **52329364556** (job `poc`, success); logs under `work/devve/ci-artifacts/run-52329364556/`.

## 1. What was found

DevvE's launchpad vesting product for the LitCraft **FIAS** token (created by the same DevvE deployer `0x2537CC0De834D6bf54cdb48C4597cD160C7977C7` as the DEVVE staking/treasury proxies, using the same `DevvE_LAUNCHPAD` EIP-712 signer `0xeee499c5691439cd88d0419EC216D1c4bAc942f7`) has two coupled access-control bugs that allow **any existing whitelisted investor to drain 100% of the FIAS held by every live Fias vesting proxy**, without any owner/admin role:

1. `addInvestorDetails(uint amount, Signer _signer)` / `addAirdrop(uint airdropamount, Signer _signer)`:
   - the EIP-712 `Signer` type hash covers only `(userAddress, contractAddress, id, timestamp)` — **`amount` is not signed**;
   - the nonce/registration checks are keyed by `msg.sender` (`usedNonce[msg.sender][timestamp]`, `isUserAdded[msg.sender]`), but the allocation is written to `Investors[_signer.userAddress]` / `AirDrops[_signer.userAddress]`, with **no `msg.sender == _signer.userAddress` check**.
   - An attacker who controls any address appearing in a historical signer signature (all investors do; the signatures are public in on-chain calldata) can submit that signature from a second, fresh address with an **arbitrary `amount`**, inflating their own `Investors[attacker]` allocation up to the contract balance.

2. `withdrawTokenfunction(Signer _signer)` / `withdrawAirdropfunction(Signer _signer)`:
   - validates `getSigner(_signer) == signer` and `!usedNonce[msg.sender][_signer.timestamp]`, but **never checks `_signer.userAddress == msg.sender`**, and uses a different user's historical signature as a replayable authorization;
   - reads `Investors[msg.sender]` / `AirDrops[msg.sender]` and transfers the inflated amount to `msg.sender` with `safeTransfer`.
   - Because the nonce is keyed by `msg.sender` and not by the signature/signer address, any other user's public historical signature (with any timestamp not yet consumed by the attacker) authorizes the attacker's withdrawal.

The deployments are initialized (owner `0x9915b9023ff3213651aeE223A29335C9dBAFC317`, token FIAS `0x1d64231E179f074BAA3f22d44a6Ca3a2670b2709`, TGE June 2024, vesting finished November 2024). No owner action is needed.

## 2. Affected live contracts (Ethereum, pinned block 26,729,567)

| Contract | Implementation | FIAS balance (raw) | FIAS |
|---|---|---:|---:|
| `FiasSAFTVestingProxy` `0x7A9ECcc3ED80bd0f028044e1fdEA05ee5655A4C8` | `0x7c701512FFC8C912bE92A4f054d93cf5AD87e452` | 1,025,586,049,883,640,000,357 | 1,025.58604988364 |
| `FiasPrivateVestingProxy` `0x2e76e0B3bb0A71EC913e12a99e5B8CC2F71207Fd` | `0xe53b5021d5d3864f811d6b2d982d5c099238056a` | 223,169,185,050,960,000,119 | 223.16918505096 |
| `FiasDevvDropVestingProxy` `0xC2A0dB4d8dd48db343CFe4Ae151AC975F5A08a75` | `0xfd24629ebd30F82F8c4a1a6bC098fd2321b44BDb` | 7,324,211,111,111,112,170 | 7.32421111111111 |
| **Total** | | **1,256,079,446,045,711,112,646** | **1,256.07944604571** |

Other family proxies (`FiasPublicVestingProxy` `0xbd6202be3a7618f48b912b0f2f0e226005a81dc1`, old `FiasDevvDropVestingProxy` `0xcc439b2ddda74591d8f0779e6ac4d8fd033f4b3a`) hold 0 FIAS at the pin; the same bug applies if funded.

## 3. Root cause (deployed source, exact lines)

`FiasPrivateVesting` / `FiasSAFTVesting` / `FiasPublicVesting` (impl `0xe53b...`, `0x7c70...`, `0xf33f...`):

```solidity
// addInvestorDetails: amount NOT in EIP712 hash; nonce/flag checked on msg.sender,
// but allocation written to _signer.userAddress
function addInvestorDetails(uint amount, Signer memory _signer) public nonReentrant {
    require(!usedNonce[msg.sender][_signer.timestamp], "Nonce : Invalid Nonce");
    require(getSigner(_signer) == signer, "Invalid Signer");
    require(!isUserAdded[msg.sender], "User already added");
    usedNonce[msg.sender][_signer.timestamp] = true;
    isUserAdded[msg.sender] = true;
    InvestorDetails memory investor;
    investor.totalBalance = amount;            // arbitrary caller amount
    investor.vestingBalance = investor.totalBalance;
    ...
    Investors[_signer.userAddress] = investor; // writes victim/attacker record
    totalAllocatedamount += investor.totalBalance;
}

// withdrawTokenfunction: no msg.sender == _signer.userAddress check; no signer replay
// protection across users; reads Investors[msg.sender] and transfers to msg.sender
function withdrawTokenfunction(Signer memory _signer) external nonReentrant {
    require(isStart = true, "wait for start date"); // assignment bug too
    require(block.timestamp >= TGEStartDate, "TGE has not started yet");
    require(!usedNonce[msg.sender][_signer.timestamp], "Nonce : Invalid Nonce");
    require(getSigner(_signer) == signer, "Invalid Signer");
    usedNonce[msg.sender][_signer.timestamp] = true;
    uint256 lineartoken = withdrawTokens(); // uses Investors[msg.sender]
    require(lineartoken > 0, "wait for start date");
    token.safeTransfer(msg.sender, lineartoken);
}

// EIP712 Signer type hash (no amount, no action/function binding)
"Signer(address userAddress,address contractAddress,uint256 id,uint256 timestamp)"
```

`FiasDevvDropVesting` (`0xfd24...`) has the same structure in `addAirdrop`/`withdrawAirdropfunction` (`AirDrops[_signer.userAddress]` written, `AirDrops[msg.sender]` withdrawn, amount not signed).

The vesting module overpays by `nextAmount` at full vest (`totalamount = nextAmount + balance` while `vestingBalance` was not reduced by `nextAmount` at allocation), which is why the exploit sets `amount = balance * 100 / 117` to sweep the whole balance with `intermediaryPercentage = 17`.

## 4. Exploit sequence (proven)

Use real historical calldata signatures (public on Etherscan):
- `ALICE = 0x83A7cb0f21F68Aa0c8ae01EE7D404042F1d06608` (existing investor, has historical `addInvestorDetails` signatures on `0x2e76` at tx `0x33eeab38...` block 20069441 and on `0x7a9e` at tx `0xda8efd98...`, and an `addAirdrop` signature on `0xc2a0` at tx `0x5b995530...` block 20073724).
- Second signatures from other investors: `0x6f54C4f9D906c3559F57DB4940B0327e91F56bC1` on `0x2e76` (ts 1718170134885), `0x2d9940f1518AEae86eA66cb64D617f26d09F81A1` on `0x7a9e` (ts 1718120183946), `0x742Ae95F13d68Cd6C8E7832573c65C8B7FE1617f` on `0xc2a0` (ts 1718170119659).

Steps (identical pattern for each proxy):

1. From a fresh helper address `BOB` (only used to keep `usedNonce[BOB][ts]`/`isUserAdded[BOB]` clean), call `addInvestorDetails(amount, aliceSig)` (or `addAirdrop` for `0xc2a0`), with `amount = contractFiasBalance * 100 / 117`. The signer check passes because `aliceSig` is a real historical signature; the contract writes `Investors[ALICE].totalBalance = amount` (overwriting ALICE's old allocation) and marks `usedNonce[BOB][ts]`, `isUserAdded[BOB]`.
2. From `ALICE` call `withdrawTokenfunction(otherUserSig)` (or `withdrawAirdropfunction`). `getSigner(otherUserSig) == signer` passes; `usedNonce[ALICE][otherTs]` is false (nonces are per-`msg.sender`), so the call succeeds; it reads `Investors[ALICE]` and transfers `amount + floor(amount*17/100)` ≈ the entire contract balance to ALICE.

The fork test executes all three proxies at block 26,729,567 and observes:

| Proxy | Before (raw FIAS) | After (raw FIAS) | ALICE gain (raw FIAS) |
|---|---:|---:|---:|
| `0x2e76` Private | 223,169,185,050,960,000,119 | 1 | 223,169,185,050,960,000,118 |
| `0x7a9e` SAFT | 1,025,586,049,883,640,000,357 | 1 | 1,025,586,049,883,640,000,356 |
| `0xc2a0` DevvDrop | 7,324,211,111,111,112,170 | 0 | 7,324,211,111,111,112,170 |

Total drained: **1,256,079,446,045,711,112,644 raw FIAS = 1,256.079446045711112644 FIAS** from the three contracts.

## 5. Reproduction

```bash
cd research/campaigns/remaining-defi-categories/waves/wave_47/work/devve/fuzz
ETH_RPC=<archive ethereum rpc> forge test -vv --match-contract FiasVestingDrainTest
# CI: bash ci/ci_heavy.sh --wave 47 --slug devve --job poc --timeout 30 \
#     --command 'cd fuzz && forge test -vv --match-contract FiasVestingDrainTest'
```

Test file: `research/campaigns/remaining-defi-categories/waves/wave_47/work/devve/fuzz/test/FiasVestingDrain.t.sol` (pin `PIN=26729567`; tests `test_exploit_private_vesting_drain`, `test_exploit_saft_vesting_drain`, `test_exploit_devvdrop_vesting_drain`, plus staking control `test_staking_unprivileged_claim_reverts`).

Also in `test/DevvEInvariants.t.sol`: 1,000-run fuzzes over DEVVE mint authorization and Staking/indexed `stakeTokens`/`unStake`/`upgradeStakeTokens` forged-signature paths (`testFuzz_*`), all pass (no non-minter mint, no forged stake/unstake/upgrade mutation), and a fuzz proving the vesting inflated amount can be drawn for arbitrary amount up to the balance cap.

## 6. Economics / realizability

- **Direct loss:** 1,256.079446045711112644 FIAS (ERC-20, 18 decimals) held by the three vesting proxies; recovered by any existing investor for gas of a few hundred thousand gas units (no capital lock; uses public signatures).
- **Attacker gate:** attacker must control an address that appears as `userAddress` in at least one historical valid signature for the target proxy (any of the dozens of investors whose signatures are public in calldata, e.g. `0x83A7...`), plus any second public signature timestamp not yet consumed under the attacker's `msg.sender`; this is an unprivileged user role (not admin/owner). A brand-new EOA with no valid signer signature cannot complete step 1; if the DevvE whitelist-signing backend ever signed any attacker address, the same path is open to fresh addresses.
- **Token liquidity:** FIAS (`0x1d64231E...`, LitCraft FIAS) has **no active DEX liquidity** at the pin: Uniswap V3 pools `0x1F98c873a7A55e8E2423ae3a989C1D60927aFfe6` (0.3%) and `0xB5ec97FBD3528d64d9B0A6713F20B0817207909e` (1%) both have `liquidity() == 0`; DexScreener returns no pairs; Ethplorer price false. Nominal balance theft is proven on fork, but USD realization is 0 at pin (illiquid token; not counted as positive FE value). This is a live protocol/vesting custody theft vulnerability; its severity in USD depends on FIAS's private/OTC value.
- No capital lockup, no flash loan, no oracle/timing trigger; trigger is immediate (TGE and vesting end dates are in 2024, well before the pin).

## 7. Secondary review of the rest of the DevvE family (not the primary finding)

- **DEVVEStakingProxy `0xa0dab...` (8,636,087.9999568 DEVVE, 411 stakers, `totalStaking == balance`):** no unprivileged drain found. `stakeTokens`/`upgradeStakeTokens`/`unStake` require `msg.sender == _signer.userAddress` and a valid EIP-712 signature from signer `0xeee499...`; domain separator binds chainId + proxy; forged-signature fuzz 1,000 runs each reverts and leaves state unchanged. `upgradeStakeTokens` allows a locktype downgrade (`_locktype == 1` unconditionally) and does not bind amount/locktype in the signature, but there are no staking rewards and no path to another user's principal; documented as non-extractable.
- **DevvE / DevvE_V2 tokens:** `initialize()` already called (`ERC-7201 _initialized=1`); minters hardcoded to EOAs `0xcC8125...` (minted 150M at cap) and `0xe84C...` (minted 2.5M of 150M), `GLOBAL_LIMIT=300M`; no unprivileged mint. `multiTransfer` self-calls `transferFrom` with `spender=token` (requires caller allowance to the token itself); no victim allowance theft. DevvE token contract holds 11.8 USDT + 83,443.6 DEVVE with no sweep function (stuck, not extractable).
- **DevveTreasuryProxy `0x1ad7...` (owner `0x9915...`, designatedSigner `0xeee4...`):** zero funds at pin; value-moving functions are onlyOwner/isOwner + signature; no live extraction.
- **MigrationActions `0x5380...`** (same deployer, unrelated DAI/sUSDS helper): holds 0.048619230762847264 USDS + 0.001067438783583109 sUSDS. Public `UnstakeErc20(receiver, amount)` calls `Staking.redeem(amount, this, this)` and then `usds.transfer(receiver, amount)`; only sUSDS shares can be redeemed (0.001067 shares), so max unprivileged token gain is ~0.001 USDS, well below mainnet gas — gas-negative, not a positive-net extraction.
- **Unverified early 0x37d0 contracts (10)** and **unused proxy 0xf7e067... (impl 0)** hold no value and expose no live value path.

## 8. Suggested fix

- Include `amount` and `msg.sender`/action in the EIP-712 typed data; check `msg.sender == _signer.userAddress` in every signed path; key `usedNonce` by the recovered signer or signature digest and bind the signature to the exact function/action.
- In `withdrawTokenfunction`/`withdrawAirdropfunction`, require `msg.sender == _signer.userAddress` and bind `amount`/nonce to the user; fix `isStart = true` assignment; verify `vestingBalance` accounting at full vest instead of `nextAmount + balance`.

## 9. Falsifier

If `addInvestorDetails`/`addAirdrop` or `withdrawTokenfunction`/`withdrawAirdropfunction` in the deployed implementations at block 26,729,567 bound the allocation amount and `msg.sender` to the signed `userAddress`, or `usedNonce` were global/recovered-signer-keyed such that the historical signatures in tx `0x33eeab38...`/`0x3293ecfe...` no longer authorize a fresh `msg.sender` or a second timestamp, the exploit would revert. Conversely the fork tests above show them succeeding and transferring the entire 1,256.079446 FIAS balance to the attacker-controlled address.
