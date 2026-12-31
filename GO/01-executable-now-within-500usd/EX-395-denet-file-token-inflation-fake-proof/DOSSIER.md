# DeNet File Token — permissionless fake storage proof captures accrued TBY inflation and drains DE backing

**Campaign:** remaining-defi-categories / services-tools (SVC-01 scope, SVC-08/09 on-chain execution; U-03 unprivileged entry, U-06 reward/oracle, U-07 fee/reward, U-08 bounds, U-10 signature/domain, U-12 initialization)
**Protocol:** DeNet File Token (`denet-file-token`, queue/audit rank 2730, Services, wave 55, agent 16)
**Chain:** Polygon PoS mainnet (primary, chain id 137). Separate Arbitrum One deployment labelled `[TESTNET]` in verified source at block 213866131, not used by the exploit.
**Verdict:** **EXTRACTABLE** — confidence **HIGH**
**Pinned state:** Polygon block **99895952** (timestamp **1798549461**); proof block 99895951 (`blockhash 0x7ce2366c1b4ae547a02f9f859ec983663e030e822368981d86516a192cee3843`).
**PoC:** `research/campaigns/remaining-defi-categories/waves/wave_55/work/denet-file-token/fuzz/test/Exploit.t.sol` — `forge test --match-path test/Exploit.t.sol -vv` **PASS** (local Foundry fork of deployed Polygon code at block 99895952; log `work/denet-file-token/evidence/poc_run.log`).

## Addresses (Polygon PoS, all live code verified at block 99895952)

Production v3 suite (deployed by EOA `0x6c0e888e4872d4388a726cd245b3f4516a529cdb` in blocks 42138736–48828877; full 126-address Polygon lineage plus 14 Arbitrum One testnet deployments in `addresses/denet-file-token.json`):

| Role | Address |
|---|---|
| DE token (`DeNetFileToken`, ERC20, 18 decimals, totalSupply 1,000,000,000 DE) | `0x081Ec4c0e30159C8259BAD8F4887f83010a681DC` |
| `Payments` / TBY storage token (also `pairTokenAddress` DE vault accounting) | `0x1a9b54A3075119f1546C52cA0940551A6ce5d2D0` |
| `TBY_Mined` (`Storage Gastoken V3 Mined`, ERC20, mint/burn only by Payments; child of Payments created in same tx at block 42812490) | `0xF98590aaeAcaC2Abfe29126b5BE8793714dc7553` |
| `ProofOfStorage` v3 | `0x4d37D386462D16e25079E5c6d24f5176E64C4118` |
| `UserStorage` v3 (per-user root/proof timestamps) | `0xC719dA7cec15A8dEF5488528498315F5A0b8d48d` |
| `ContractStorage` v3 (address registry) | `0xB6b309Ae66A12d69259566220A2D0e35fE4bC556` |
| `DeNetDAO` Voting v3 (veDE, not needed for exploit) | `0x6261E1AAc369CD694093455f9e2B65b31AcEdDa1` |
| `DeNetNodeNFT` v3 (`createNode`, node rank/gate) | `0x9e8e137DCFd05aEC8208D379c5f5792b7aCf65c1` |
| `StakerV2` active (rents TBY as `Rented Storage Gastoken`) | `0x0F872713510626ECAfA51B8fb4c6c5D969840856` |
| Renter token (`rtTBY`) owned by active StakerV2 (child created same tx block 48828877) | `0x442Ca15aB54B22b33F4C600B530a22aeA9D8EE4E` |

Other live protocol family contracts catalogued in `addresses/denet-file-token.json` (legacy Payments `0xe84DfA…`, legacy ProofOfStorage `0x369fb0…` / `0x9f09Ed…`, StakerV1 4 contracts, StakerV2 siblings `0xa9925f…`/`0xf2b243…`/`0x52f0e1…`/`0xddaba7…` + their 4 Renter children, SubVesting cluster (7), ERC20Vesting, LiquidStaking, PoolModerator, ThePoolManager x2, TokenSplitter, TBYOFT, DappStore/DappMonitor, 50 early legacy deployments from `0x3d71e8a1…`, 13 secondary deployer contracts from `0x15968404…`). Total 126 unique Polygon addresses discovered across three deployers and 11 factory-created children (plus 14 Arbitrum One testnet addresses = 140 total); code-hash clusters and creation transactions are in `work/denet-file-token/evidence/{factory_child_creations.json,lineage_extra_deployers.json,legacy_and_child_state.json,denet_state_balances.json}`.

## Bug

`Payments.localTransferFrom` is called by `ProofOfStorage` on every proof to move TBY from the user to the `TBY_Mined` contract, mint `TBY_Mined` to the proving node, and then mint the **global accrued TBY inflation** to the same node:

```solidity
// Payments.sol (verified source recovered from Arbitrum deployment; identical Polygon runtime)
function localTransferFrom(address from, address to, uint256 amount) public onlyPoS {
    _balances[from] -= amount;
    _balances[minedTokenAddress] += amount;
    IStorageMinedToken(minedTokenAddress).mintFor(to, amount);
    _issueReward(to); // mints getSystemReward() TBY to `to` when block.timestamp - lastProofTime > minTimeToInflation
}
function _issueReward(address to) internal {
    if (block.timestamp - lastProofTime > minTimeToInflation) {
        _mint(to, getSystemReward()); // totalSupply * 198 / 1e6 * (now - lastProofTime) / 1y
        lastProofTime = block.timestamp;
    }
}
```

The proof gate in `ProofOfStorage.sendProof` / `sendProofFrom` is entirely self-referential:

- `_user_account == ECDSA.recover(sha256(rootHash, storageSize, nonce), signature)` — the attacker signs their own arbitrary root/size/nonce.
- `sha256(_file) == merkleProof[0] or merkleProof[1]` and `isValidMerkleTreeProof(root, proof)` — a two-leaf self-built Merkle tree passes; no relation to real stored data.
- `verifyFileProof` requires only `sha256(_file, node, blockhash(proofBlock)) % difficulty < timePassed`; difficulty at pin is `567185059430` and `timePassed` for a fresh user is capped at 30 days (`2592000`), so an off-chain grind of ~2.2e5 SHA-256 evaluations finds a valid `_file` (PoC files use suffixes `0x32697` and `0xbec5`).
- `NodeNFT.createNode` is permissionless and requires only `gasToken + rentGasToken + native >= nextNodeID * 1e17`; at pin `nextNodeID = 75` (threshold 7.5 TBY). A flash-style borrow of `Rented Storage Gastoken` from `StakerV2` (fee 0.019055650684931506 TBY for 75 TBY/1h in PoC) satisfies the gate with no node identity, storage, or admin approval.
- `getUserRewardInfo` uses `timePassed = UserStorage.getPeriodFromLastProof(user)` (capped at 30 days) and has **no upper bound on `_user_storage_size`** (uint64). A fresh user with no deposit history gets up to 30 days of credit on the first proof, so a fresh address can convert an arbitrary TBY amount into `TBY_Mined` in one proof (the PoC chooses `size2` to consume essentially all of B's TBY).
- `_issueReward` uses the global `lastProofTime`; at pin it is stale (`1776167175` vs timestamp `1798549461`, ~259 days), so the first proof captures the whole accrued inflation (`getSystemReward() = 148.753883197132203997 TBY` at pin) directly to the attacker's node address.

The combination lets any unprivileged attacker mint TBY inflation + `TBY_Mined`, convert the inflation to `TBY_Mined`, then call `closeDeposit` to burn that `TBY_Mined` and withdraw DE from `pairTokenBalance` (the DE backing held by `Payments` for all TBY holders).

## Exploit path (pinned Polygon block 99895952, PoC-passing)

This path has **no privileged role**: node admin, DAO, owner, signer, whitelist or validator approval is never required. The only starting capital is 25 DE held by the attacker (supplied in the PoC with `vm.prank(DE)` as an initial-capital model change — see Economics/gate).

1. **Deposit DE for TBY.** Attacker `A = vm.addr(0xa11c)` approves DE to `Payments`, calls `ProofOfStorage.makeDeposit(25e18)`. At pin `totalSupply(TBY) = 10,585.351589741979698701` and `pairTokenBalance = 5,211,854.528577209959207222 DE`; 25 DE yields `0.036273917154860023 TBY` (plus fee mint). This deposit is needed only so A has TBY to pay the Staker borrow fee and seed the first proof.
2. **Borrow rented TBY to pass the NodeNFT gate.** A calls `StakerV2(0x0F8727…).Borrow(75e18, 3600, max)`, paying fee `0.019055650684931506 TBY`; StakerV2 mints `75e18` Renter tokens (`0x442Ca…`) to A. At `nextNodeID=75`, threshold `75 * 1e17 = 7.5 TBY`, so A passes. (Borrowing 7.5 TBY with a proportionally smaller fee would also pass, lowering minimum starting DE to ~1.4 DE; the PoC conservatively uses 25 DE/75 TBY.)
3. **Create node.** `NodeNFT.createNode([127,0,0,1], 4000)` from A succeeds (`nextNodeID=75`), sets `nodeByAddress[A]=75`, mints NFT 75. No proof of hardware/storage or permission is checked.
4. **Self-signed fake proof 1 (capture accrued inflation).** A builds `FILE_A` (24+8 bytes), `rootA = sha256(leafA, sibA)`, signs `sha256(rootA, size1, 0)` with its own key (`size1 = min_storage_require = 116517`), and calls `ProofOfStorage.sendProof(A, 99895951, rootA, size1, 0, sigA, FILE_A, proofA)`. `localTransferFrom` moves `0.009133090711399538 TBY` from A to `TBY_Mined` and mints `0.009133090711399538 TBY_Mined` to A, then `_issueReward(A)` mints **`148.745266849365281709 TBY`** to A and zeroes the global reward. `systemReward` after proof1 = `0`.
5. **Fresh-user second proof (convert inflated TBY to TBY_Mined).** A transfers all but `0.001 TBY` of its TBY to a fresh address `B = vm.addr(0xb0b)`: `B` receives `148,761.485115835210226 TBY`. A computes `size2` to match that amount for B's 30-day first-proof window (`unit = 1e18/31536000; size2 = bAmt * 1048576 / (unit * 2592000) = 1,897,850,630 MB ≤ uint64`), builds a self-signed `FILE_B`/`rootB` proof with B's key, and calls `sendProofFrom(node=A, user=B, 99895951, rootB, size2, 0, sigB, FILE_B, proofB)`. This transfers `148,761.485109269575271 TBY` from B to `TBY_Mined` and mints the same **`148,761.485109269575271 TBY_Mined`** to A (node). No additional TBY inflation is minted because `lastProofTime` is fresh (`systemReward=0`).
6. **Close deposit and drain DE.** A calls `ProofOfStorage.closeDeposit()`. Payments sees `feelessBalance(A) = TBY_Mined.balanceOf(A) = 148,761.485109269575271`, computes `pairToken_return = pairTokenBalance * amount * (1 - payout_fee) / totalSupply`, transfers **`72,219.969660238263961226 DE`** to A, burns A's TBY_Mined and burns `148,761.485109269575271 TBY` from the TBY_Mined contract (net supply delta `146.732460730641235455 TBY` after the payout fee rebate).

### Before / after state (exact wei from PoC run)

At block 99895952 before any test action:
- DE totalSupply = `1,000,000,000,000,000,000,000,000,000` wei (1B DE); DE token contract holds `855,000,346,211,850,782,156,344,898` wei; `Payments` holds `5,211,854,528,577,209,959,207,222` wei DE (`pairTokenBalance` equals this).
- TBY totalSupply = `10,585,351,589,741,979,698,701` wei; `pairTokenBalance` = `5,211,854,528,577,209,959,207,222` wei.
- `lastProofTime = 1,776,167,175`; `getSystemReward = 148,753,883,197,132,203,997` wei; `minTimeToInflation = 5727`; `min_storage_require = 116,517`; `nextNodeID = 75`; `getDifficulty = 567,185,059,430`.
- `TBY_Mined` totalSupply = `110,394,293,392,450,340,500` wei; owner = `Payments`.
- Attacker A initial DE (after model-change funding) = `25,000,000,000,000,000,000` wei; attacker TBY = 0.

PoC trace after each step (all wei):
- After deposit: A TBY = `36,273,917,154,860,023`; A DE = 0.
- After Borrow: fee = `19,055,650,684,931,506`; A TBY = `17,218,266,469,928,517`; A Renter (`rtTBY`) = `75,000,000,000,000,000,000`; nodeId = 75.
- After proof 1: A TBY delta = **`+148,745,266,849,365,281,709`**; A TBY_Mined delta = `+9,133,090,711,399,538`; A TBY = `148,762,485,115,835,210,226`; TBY totalSupply = `10,734,142,761,197,738,840,234`; systemReward = 0.
- Transfer to B: A TBY left = `1,000,000,000,000,000` (0.001 TBY); B TBY = `148,761,485,115,835,210,226`.
- After proof 2 (`sendProofFrom` A→B): A TBY_Mined delta = **`+148,761,485,109,269,575,271`**; B TBY spent = `148,761,485,109,269,575,271`; B TBY left ≈ `6.565e3` wei (dust); systemReward still 0.
- After `closeDeposit()`: A DE received = **`72,219,969,660,238,263,961,226`** wei (72,219.969660238263961226 DE); A TBY_Mined left = 0; `pairTokenBalance` after = `5,139,659,558,916,971,695,245,996` wei; TBY totalSupply after = `10,587,410,300,467,097,604,779` wei.
- **Net DE profit vs initial 25 DE = `72,194,969,660,238,263,961,226` wei = 72,194.969660238263961226 DE** (final A DE balance 72,219.969660238263961226 DE; start 25 DE). Δ`pairTokenBalance` after test = `-72,219.969660238263961226 DE` relative to the deposit-inclusive balance (`pre 5,211,854.528577 + 25 deposit = 5,211,879.528577 − 5,139,659.558917 = 72,219.969660`), i.e. **the 72,194.969660 DE profit is satisfied from other TBY holders' DE backing** (the 25 DE deposit returned to A).

## Economics and gate

- **Book profit:** +72,194.969660238263961226 DE, requiring ~25 DE working capital (deposit), of which 25 DE is returned on close; net gain 72,194.97 DE on 25 DE risked. With the PoC's 75 TBY borrow, gross return ~2,888×. If borrowing only the threshold 7.5 TBY, the deposit requirement falls to ~1.4 DE (fee ~0.0019 TBY), making the return higher; 25 DE is not a minimum, only a convenient funded amount.
- **Costs:** Polygon gas for deposit, approve, Borrow, createNode, two proofs, transfer, closeDeposit (~<1M gas total; at typical 30-100 gwei POL, << $1). Off-chain proof grinding ~2.2e5 SHA-256 hashes for proof 1 and ~≤2.2e5 for proof 2 (seconds on a laptop CPU). Renter fee 0.019055650684931506 TBY is sunk/dust. No flash loan needed; no oracle or bridge cost.
- **DE valuation gate:** No observable market/DEX pair for DE at the pin: DefiLlama `coins.llama.fi` returned no price and DexScreener returned `pairs: null`; Payments has DE as the only backing token but no pool was found. The exploit therefore pays in **DE units**, not USD; the drained asset is DE redeemable/backing held by Payments (`5,211,879.53 DE` pre-close, enough for this and further drain with bigger seed). At pinned state DE token supply is 1B, with 855,000,346.21 DE sitting in the DeNetFileToken contract, 5,211,854.53 DE in Payments, 67,173.61 DE in DeNetDAO; any holder or liquidity source can supply the 25 DE seed. **Gate:** attacker must hold/source ~1.4–25 DE (transferable ERC20) to start; if no DE market/OTC liquidity exists at all, the attack cannot be initiated, but any existing DE holder can execute or sell the seed.
- **Potential drain ceiling:** `pairTokenBalance` at pin is 5,211,854.528577 DE. The attack can be repeated with increasingly larger TBY inflation capture/seed; each `closeDeposit` burns TBY_Mined and pays proportional DE, and the accrued inflation is capped only by stale time × totalSupply × 198/1e6/1y (grows with totalSupply and elapsed time). The PoC's 72,195 DE is ~1.39% of current backing in one pass.

## Related observations (non-headline, validated or source-confirmed)

- **Fresh-user 30-day credit + unbounded storage size:** `getUserRewardInfo` gives a first-time user up to `TIME_30D` regardless of deposit age and accepts `_user_storage_size` up to `uint64`; the PoC uses this to convert 148.76 TBY to TBY_Mined in one proof. By itself this lets an attacker with any TBY convert arbitrary balances at the 30-day rate; combined with fake proofs it is the mint-to-cash leg.
- **Self-signed proof / grindable PoW:** `verifyFileProof` uses `msg.sender`/node address as domain and last-256-block hash; no storage commitment or validator attestation binds `_file` to actual stored bytes. Difficulty is only ~5.67e11 with up to 30-day `timePassed` for a fresh account, i.e. ~2.2e5 SHA-256 attempts.
- **DeNetDAO Voting (`0x6261…`):** `deposit` mints 1:1 veDE, transfers disabled; vote functions auto-apply weighted average time/parameter changes; `StakerV2.unstake` at `0xa992`/`0xddab` has a missing reserve decrement (inflates `reserve`) but no direct value extraction found in this audit.
- **Legacy deployments:** `StakerV2` older siblings and `Payments` legacy (`0xe84D…`) hold ~376.1 DAI and small TBY/DAI dust; old `ProofOfStorage` versions share the same proof/self-signing pattern but their `Payments` has different inflation/mint paths. `StakerV1`/legacy contracts and `DeNetDAO` are not needed for the exploit.

## Reproduction

```bash
cd [local-workspace]/research/campaigns/remaining-defi-categories/waves/wave_55/work/denet-file-token/fuzz
forge test --match-path test/Exploit.t.sol -vv
# expected: [PASS] test_fullInflateExploit() (gas: 1771159), logs as above
```

The fork RPC is `https://polygon.drpc.org` at block `99895952` (set in `test/Exploit.t.sol`, constant `BLK`); `vm.createSelectFork(..., BLK)` pins deployed Polygon runtime. `FILE_A`/`FILE_B` and `PROOF_BLOCKHASH` are constants in the PoC for proof block 99895951. Merkle proof is two elements `[sha256(file), arbitrarySibling]`, root `sha256(leaf,sibling)`; signatures are `vm.sign(PK_A/PK_B, sha256(abi.encodePacked(root, uint256(size), uint256(nonce))))`.

Supporting probe tests in the same directory: `Test.t.sol` (state probes), `VoteExploit.t.sol`, `RoundTrip.t.sol`. Evidence/source files: `evidence/poc_run.log`, `evidence/denet_state_balances.json`, `evidence/factory_child_creations.json`, `evidence/legacy_and_child_state.json`, `evidence/src_stakerv2_0f87/flattened.sol`, and recovered Arb source under `/tmp/denet_arb_readable/` (contracts verified on Arbiscan).

## Suggested fixes

1. Bind proofs to registered node identity/storage commitment and verify `_file` against an independently attested root or storage proof; do not let a user sign an arbitrary root and immediately act as both user and node.
2. Cap `_user_storage_size` against actual deposit/paid storage and initialize new-user `lastProofTime` to `block.timestamp` (or require an initial paid deposit period before any reward).
3. Split accrued inflation emission from `localTransferFrom` and rate-limit it (per-epoch or per-node), do not pay the full global stale `getSystemReward()` on the first proof after inactivity.
4. Reconcile `pairTokenBalance`/redemption math with minted inflation (inflation should not be redeemable in DE at depositors' expense); add solvency/accounting invariants around `pairTokenBalance` vs redeemable TBY_Mined.

## Confidence and limits

High confidence: exploit passes end-to-end on deployed Polygon bytecode at pinned block, uses only public functions and self-generated signatures, and directly logs the attacker's DE balance increase of 72,194.97 DE. The only model change is seeding the attacker with 25 DE via `vm.prank(DE)` (`transfer`) to represent initial capital; no owner/DAO/signer/node-admin role is pranked or bypassed. External DE market liquidity/price is unverified (no DEX pair found), so USD economics are not claimed. This is not a claim that DE or the protocol is insolvent for other paths; it is a demonstrated unprivileged path that mints unbacked TBY_Mined and extracts DE backing.
