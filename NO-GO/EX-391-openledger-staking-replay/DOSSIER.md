# OpenLedger — Staking permit replay via ECDSA signature malleability (non-canonical replay guard)

**Campaign:** remaining-defi-categories / privacy-ai (U-10 signature/replay, U-03 authorization, U-07 reward/interest accounting; PRI-14 off-chain manager permit boundary)
**Protocol:** OpenLedger (queue rank 2578, Decentralized AI, wave 52, agent 15)
**Chains:** Ethereum mainnet (primary). Same source is deployed on BNB Chain at Staking `0x701491C15F4f405Cfb725192EF332A391D2Aa54d` (separate EIP-712 chainId domain); OpenLedger L2 has separate Vault/Credit contracts.
**Verdict:** **EXTRACTABLE** — confidence **HIGH**
**Pinned state:** Ethereum block **26732081** (timestamp 1798500263); BNB Chain block 142071431; OpenLedger L2 block 23235012.
**PoC:** `research/campaigns/remaining-defi-categories/waves/wave_52/work/openledger/foundry/test/ReplayPoC.t.sol` (Foundry fork on deployed code; **CI PASS** — run `52480052607`, all 5 pool tests passed).

## Addresses

Ethereum mainnet (all verified Etherscan V2 source; runtime size 11,085 bytes for Staking, 2,068 bytes for Bank):
- Staking p1 (exploitable in PoC): `0x339c888C71605937661F58F6115B693f6a62057D`
  - Bank p1: `0xd12A277f2F0f66d187F6cEaf32654bBBeFFdb143` — holds **179,826.474760263559673645 OPEN** at pin
  - manager key for config 1: `0x4EF9bCfC4f5916ee3e610d04D563701e7e13F9Ba` (config 1: interest 1.5% APY, stakeDuration 1 day, cooldown 0, max 1,000,000 OPEN, min 1 OPEN, active, public=false, topup=false)
  - owner: `0xd9596b476c26156da0505024a9fe94c29bed2db1`
- Staking p2 `0xA65E8F7ee8726c26947E3A380674cd74cbA17887` / Bank p2 `0x57174A11293Cffc0177E9F8c8Aa9622BAc8be718` — bank **185,552.360510681458822747 OPEN**
- Staking p3 `0xc125cA3CAaBb6517559d30dEda205B37F7e5656C` / Bank p3 `0xB0182c6014c12764eBF42aB670fbCE09A77f15c4` — bank **253,205.155482611785493101 OPEN**
- Staking p4 `0x1698e75B97B58d2C10A9DDA1377438D1Db4f6559` / Bank p4 `0xa6D41660b0FCAc100Df2128A22AD730D958561b7` — bank **7,224.904653915783850929 OPEN** (insufficient for max permit `11,974.49`; smaller permits could still drain remaining balance)
- Staking p5 `0x9424dCce8ACe05062097a4777Aca868b7D8aa058` / Bank p5 `0x6ECa348Dce347D8DAc2Ce7E044dF3D6d4f3b0Db1` — bank **176,476.235227891035047587 OPEN**
- Staking p6 `0x6091B30FB30B520a9152f6963d931427d613F915` / Bank p6 `0x184Eb0c0E7EE0787cAEb427648626afF9342f6B9` — bank **260,498.538559729843852035 OPEN**
- Staking main `0x701491C15F4f405Cfb725192EF332A391D2Aa54d` / Bank main `0xaDB85bDF08E492E9B62B0d0F705113d1E379ED85` — bank **24,761.531163295149004553 OPEN** (nextStakeId 43)
- OPEN ERC-20 token: `0xA227Cc36938f0c9E09CE0e64dfab226cad739447` (total supply 1,000,000,000 OPEN; 18 decimals)
- OPENOFTAdapter (LayerZero V2): `0xb548A9D3E8A3fbd821BD52fB915d752BDc8Cf679`
- OCTO ERC-721: `0xC4B6A514449375eD2208E050540dBDf0dCAdA619`
- Owner/deployer of Staking/Bank family: `0x7793a778c7413f4f8262b6409ac8e6f7dad0e1ae` (also deployer of main+p1..p6 on ETH; same deployer created main Staking/Bank on BSC). Each Staking pool has independent manager key: p1 `0x4EF9…`, p2 `0xE962C809…`, p3 `0x634Ac15b…`, p4 `0x57163488…`, p5 `0x9e36b708…`, p6 `0x1F956c42…`.

BNB Chain:
- Open OFT (OmnichainOpen): `0xA227Cc36938f0c9E09CE0e64dfab226cad739447` (totalSupply 65,145,246.911846 OPEN at pin; LayerZero OFT)
- Staking main `0x701491C15F4f405Cfb725192EF332A391D2Aa54d` / Bank main `0xaDB85bDF08E492E9B62B0d0F705113d1E379ED85` — bank **11,278.713511551690807806 OPEN**; nextStakeId 23; config 1 manager `0x7793…`, interest 1.5%, stakeDuration 0, cooldown 7 days, active/public.

OpenLedger L2 (chain id 1612): Vault `0xF8Cc9204543Bc0CBf289c7af5AD7E28441529150` holds **8,003.460622622757097094 native OPEN**; Credit/ModelManager proxy `0x6a2dbd72ad8441A57f6a98521d1fEe199Be22D15` (impl `0x0dEbF8368d686b8FaDD180d5A7f01F7402F99Cf3`); 7 other contracts from creator `0x73c502…` mapped in `addresses/openledger.json`.

## Bug

`Staking` uses an off-chain manager-signed EIP-712 permit (`Stake(address recipient,uint256 configId,uint256 amount,uint256 startTime,uint256 nonce)`) to authorize `requestUnstakeWithCommitment`. The single-use guard is keyed on the raw signature **bytes**, not on the signed digest / ECDSA canonical form:

```solidity
// contracts/Staking.sol
function commitStake(bytes calldata _permit) external {
    bytes32 digest = keccak256(_permit);
    if (replayGuard[digest]) revert SignatureReplayed();
    replayGuard[digest] = true;
    uint256 currentStakeId_ = nextStakeId++;
    stakeCommitments[currentStakeId_] = _permit;
    emit CommitStake(currentStakeId_, _permit);
}

function requestUnstakeWithCommitment(uint256 _stakingId, uint256 _configId, uint256 _startTime, uint256 _nonce, uint256 _amount) external {
    bytes memory commitment_ = stakeCommitments[_stakingId];
    ...
    address signer = ECDSA.recover(digest, commitment_); // Solady ECDSA
    if (signer != config_.manager) revert Unauthorized();
    delete stakeCommitments[_stakingId];
    Stake memory stake_ = Stake({recipient: msg.sender, configId: _configId, updatedAt: _startTime, amount: _amount, startTime: _startTime, principal: _amount});
    stakes[_stakingId] = stake_;
    stakedAmounts[_configId][msg.sender] += _amount;
    requestUnstake(_stakingId); // calculates accrued interest & transfers from config_.bank
}
```

`ECDSA.recover` (Solady, imported in deployed source) accepts **both** 65-byte `(r,s,v)` signatures and 64-byte EIP-2098 compact `(r,vs)` signatures, and does not reject high-s (`s > n/2`). One valid manager signature therefore has at least **three distinct byte encodings** that all recover the same manager:
1. original 65-byte low-s `(r,s,v)` (already committed historically, so `keccak256(original)` is in `replayGuard`);
2. EIP-2098 compact low-s `(r, s | ((v-27)<<255))` — 64 bytes, new hash;
3. 65-byte high-s malleable `(r, n-s, v^1)` — 65 bytes, new hash.

Each alternative encoding passes `commitStake` (fresh `keccak256`), yields a fresh stakingId, then `requestUnstakeWithCommitment` verifies the same manager, creates a new stake, and pays `calculateAmount(stake)` from the pool's `Bank`. `CalculateAmount` accrues interest from `startTime` capped at `stakeDuration`; for config 1 this is a 1-day cap at 1.5% APY (`~1.000041x`). The signed `recipient` is `msg.sender`, so only the permit recipient can trigger each replay (unprivileged user, no admin role; attacker in PoC is the historical recipient `0x10e9…`). Any recipient of a historical permit can replay theirs; a fresh legitimate recipient can likewise commit original + both alternate encodings for 3 payouts instead of 1.

Why the guard fails: `replayGuard` is keyed on `keccak256(bytes)` in `commitStake`; it should key on the EIP-712 digest/nullifier `(stakingContract, chainId, recipient, configId, startTime, nonce, amount)` or require canonical low-s + reject 64-byte signatures. The permit's `nonce` is never marked spent by digest.

## Exploit path (pinned block 26732081, CI-proven)

1. Read any historical `CommitStake(uint256 indexed stakingId, bytes commitment)` log from the target Staking contract (public; e.g., p1 stakingId 533, tx `0xe8fd99817c6e78bf6dfe64313b819b0b6856370ac0921740936ed65fc051f39a`, block 23349438, signature `0x4581a8ef…39e1c`). Its signed fields: `recipient=0x10e987c11835BCd36975449BD45C8222e5a9aC70`, `configId=1`, `amount=11963e18`, `startTime=1757709686`, `nonce=8771863984739847580`.
2. Confirm original bytes are blocked by calling `commitStake(originalSig)` → reverts `SignatureReplayed()` (control).
3. Derive variant A = 64-byte EIP-2098 compact `(r, s | ((v-27)<<255))`; call `commitStake(variantA)` from any address (permissionless) → new stakingId 894 (replayGuard for variant hash set).
4. `vm.prank(recipient); requestUnstakeWithCommitment(894,1,1757709686,8771863984739847580,11963e18)` → `ECDSA.recover` returns manager `0x4EF9…`, stake is created and immediately unstaked, Bank p1 transfers **11,963.491640239113790690 OPEN** (principal 11,963 + accrued 0.49164) to recipient.
5. Derive variant B = 65-byte high-s `(r, n-s, v^1)`; `commitStake(variantB)` → stakingId 895; same `requestUnstakeWithCommitment` from recipient → second payout **11,963.491640239113790690 OPEN**.
6. Net: recipient gains `2 × 11,963.491640239113790690 = 23,926.983280478227581380 OPEN` from Bank p1 with **zero principal deposited** (the original permit was already unstaked once historically). Repeating across all historical permits in p1-p6 (or a fresh permit's original+2 variants) is permissionless per recipient. The exact same vulnerability exists in p2, p3, p5, p6 (same verified source + same Solady ECDSA; CI tests pass for each), and the same source is on BSC main (separate EIP-712 domain with 7-day cooldown config 1); p4 is insolvent for its max permit (bank 7,224.9 < 11,974.49 needed) but smaller permits can drain its remaining balance.

### Before / after state (exact wei from CI trace run)

- p1 fork pre-state at block 26732081:
  - `nextStakeId = 894`; `replayGuard[keccak256(SIG_P1)] = true`
  - recipient OPEN = `0`; Bank p1 OPEN = `179,826,474,760,263,559,673,645`
  - `calculateAmount` for signed stake = `11,963,491,640,239,113,790,690`
- After variant A (id 894):
  - recipient = `11,963,491,640,239,113,790,690`; Bank p1 = `167,862,983,120,024,445,882,955` (delta = `-11,963,491,640,239,113,790,690`)
- After variant B (id 895):
  - recipient = `23,926,983,280,478,227,581,380`; Bank p1 = `155,899,491,479,785,332,092,265` (delta = `-11,963,491,640,239,113,790,690`)
- **Net extra value to recipient: `23,926,983,280,478,227,581,380` wei = 23,926.983280478227581380 OPEN (2 extra payouts).**
- Original — bytes control: `commitStake(SIG_P1)` reverts `SignatureReplayed()`; wrong caller `0xBEEF` on committed variant reverts `Unauthorized()` without changing Bank (recipient binding).

## Economics

- OPEN price at pin/latest from DefiLlama protocol chainTvls: `$14,915.11394 / 196,993.88616 OPEN = $0.075713588` per OPEN.
- Single max permit p1 extra profit: **23,926.98 OPEN ≈ $1,811.60** at $0.0757136. No capital required (historical permit recipient already holds/controls recipient key); marginal cost is Ethereum gas for `commitStake` + `requestUnstakeWithCommitment`, roughly ~150k-250k gas per pair (~$0.05-0.15 at typical mainnet gas; even at 100 gwei ~$1, still net positive). If a fresh permit is used, profit is 2 extra payouts on 1 entitlement, same net formula.
- Per-pool bank ceilings: p1 179,826.47 OPEN (~$13,615); p2 185,552.36 (~$14,049); p3 253,205.16 (~$19,171); p5 176,476.24 (~$13,362); p6 260,498.54 (~$19,731); main 24,761.53 (~$1,875); p4 7,224.90 (~$547, max permit fails but smaller permits possible); BSC main 11,278.71 (~$854). Total OPEN in all staking banks: **1,098,823.91 OPEN ≈ $83,196** (all at risk if permit recipients cooperate/drain; p4 insolvent for max permit).
- Historical exposure computed from on-chain `Unstaked` logs (p1-p6): 4,616 unstaked permits, total historical principal **36,168,601.92 OPEN**; 2 extra replay notional **72,337,203.84 OPEN** (plus ~0.004% accrued interest; ~$5.48M notional), bounded in practice by the ~1.10M OPEN actually remaining in the banks (~$83k). Settlement/incentive: no flash loan needed; no capital lockup; every historical permit signature is public in `CommitStake` logs.
- Cross-chain: same Staking source on BSC main; permit signatures are EIP-712 domain-separated by chainId + verifyingContract, so ETH signatures cannot be replayed on BSC, but BSC historical permits/manager `0x7793…` are independently replayable (BSC bank 11,278.71 OPEN; config 1 has 7-day cooldown, so request + wait 7 days then `unstake(id)`). OpenLedger L2 Vault/Credit are separate unverified contracts, unaffected by this exact bug.

## Related secondary observation (non-headline)

- `requestUnstakeWithCommitment` does not enforce `maxStake`/`minStake` after setting `stakedAmounts += amount`; each replay can exceed per-user cap without revert. This amplifies the same bug rather than being separate extraction.
- p4 Bank balance 7,224.90 OPEN is less than its max permit payout; p4 config 1 still active, so any permit amount ≤ bank balance could be replayed to drain remainder. p4 is underfunded/insolvent on its `Unstaked` liabilities; record as secondary solvency risk (not separate EX).
- `Staking.commitStake` is permissionless and stores arbitrary bytes; it can be spammed to inflate `nextStakeId`/storage (gas griefing only, no value).

## Risks / caveats

- Recipient binding: `requestUnstakeWithCommitment` hashes `msg.sender` into the EIP-712 `recipient` field, so a third party cannot replay another user's permit directly. The exploit actor is the permit recipient (a normal unprivileged user), or any new legitimate permit holder; this is still external unprivileged extraction (no admin/governance key).
- Each pool has its own manager key; a permit is only valid for its signed `(recipient, configId, amount, startTime, nonce)` and verifying contract/chainId. Do not reuse p1 signature on p2 (domain mismatch).
- `sHigh` compact EIP-2098 encoding is not always valid (if `n-s >= 2^255` the top bit overflows the v bit), so maximum extra encodings are 2 (compact low-s + 65-byte high-s), matching the proof: 2 extra payouts. Original encoding is blocked only because it was already committed historically; a fresh permit yields 3 total payouts (original + 2 variants).
- p1-p6 config 1 has cooldown 0 and 1-day duration, so old permits are immediately unstakeable; BSC config 1 has 7-day cooldown and duration 0; fresh permit on BSC requires 7-day wait. Main ETH config 1 has 7-day cooldown, duration 0.
- No mainnet broadcasts were made; all tests are read-only fork simulations.

## Reproduction

```bash
cd [local-workspace]
# local/CI fork test (uses deployed code at block 26732081):
bash ci/ci_heavy.sh --wave 52 --slug openledger --job poc-replay-multi3 --timeout 30 \
  --command 'mkdir -p ci-output; PROXY_MIN_INTERVAL=0.03 python3 rpc_proxy.py 18545 https://eth-mainnet.public.blastapi.io https://eth.drpc.org >/tmp/proxy.log 2>&1 & PID=$!; sleep 1; cd foundry && FORK_URL=http://127.0.0.1:18545 forge test --match-contract ReplayPoC -vv 2>&1 | tee ../ci-output/openledger-replay-multi.log; RC=${PIPESTATUS[0]}; kill $PID 2>/dev/null || true; exit $RC'
```
PoC tests: `test_replay_p1`, `test_replay_p2`, `test_replay_p3`, `test_replay_p5`, `test_replay_p6` (p4 excluded because its max permit exceeds bank balance; see above). Source: `work/openledger/foundry/test/ReplayPoC.t.sol`. Evidence: `work/openledger/evidence/pinned_state_inventory.json`, `contract_creations_eth.json`, `staking_replay_exposure.json`, `unstaked_p{1..6}.json`, `sources/0x339c…sol` (verified Staking source), `sources/repo_lz_README.md` (bridge topology).

## CI verification (run 52480052607, GitHub Actions, forge 1.11.0)

Command: `forge test --match-contract ReplayPoC -vv` on Ethereum mainnet fork block 26732081. Result: **5 passed; 0 failed** (`test_replay_p1`, `_p2`, `_p3`, `_p5`, `_p6`). Exact logged payouts (wei, per replay = 1.000041096734858630x signed amount):

| Pool | per_replay_wei | two_replays_wei | recipient net (OPEN) |
|---|---:|---:|---:|
| p1 | 11,963,491,640,239,113,790,690 | 23,926,983,280,478,227,581,380 | 23,926.983280478227581380 |
| p2 | 11,972,492,010,109,727,518,360 | 23,944,984,020,219,455,036,720 | 23,944.984020219455036720 |
| p3 | 11,959,491,475,852,174,356,170 | 23,918,982,951,704,348,712,340 | 23,918.982951704348712340 |
| p5 | 11,974,492,092,303,197,235,620 | 23,948,984,184,606,394,471,240 | 23,948.984184606394471240 |
| p6 | 11,956,491,352,561,969,780,280 | 23,912,982,705,123,939,560,560 | 23,912.982705123939560560 |

Artifacts: `work/openledger/ci-artifacts/run-52480052607/audit-ci-w52-openledger-poc-replay-multi3/ci-output/openledger-replay-multi.log` and `ci-run-poc-replay-multi3.log`. Note: p4 max permit is not replayable due to Bank underfunding (7,224.904653915783850929 OPEN vs 11,974.492092303197235620 needed: `ERC20InsufficientBalance` observed in CI run 52478850157); smaller p4 permits below the remaining bank balance remain at risk. Earlier CI run 52418973006 also independently passed p1 `test_replay_compact_and_high_s_variants`.

**Suggested fix:** in `commitStake`, compute the EIP-712 digest (which binds recipient/configId/amount/startTime/nonce and chain/verifyingContract) and set `replayGuard[digest] = true`; reject if already set; in `requestUnstakeWithCommitment` require `!replayGuard[digest]` then set it before external effects; also enforce canonical signatures (reject length 64 and `s > secp256k1n/2`) using `ECDSA.tryRecover` with explicit low-s validation, or key the guard on `keccak256(abi.encode(digest))` so any encoding maps to one spent digest.
