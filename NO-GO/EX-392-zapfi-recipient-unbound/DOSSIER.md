# Zapfi — shielded-pool withdrawals omit recipient from public inputs, allowing front-run theft

**Verdict:** EXTRACTABLE, confidence HIGH (deterministic deployed-code bug; historical Arbitrum mainnet-fork replay PoC)
**Protocol:** Zapfi (Tornado-style shielded pools; DefiLlama slug `zapfi`)
**Category / track:** Privacy / `privacy-ai`
**Primary chain (PoC):** Arbitrum One (chain id 42161), fork block `370824330`
**Campaign:** remaining-defi-categories wave 52, agent 23, queue rank 2594
**Dossier slug:** `zapfi-recipient-unbound` (no EX number assigned)

## 1. Deployment and address summary

DefiLlama lists Zapfi as an Arbitrum Privacy protocol (`deadUrl=true`, `module=dummy.js`) with no address set. Full discovery from the DefiLlama `dimension-adapters` fee adapter (`fees/zapfi/index.ts` at commit `4e3550e6a8b8f9644e064b5c5f5abba8e5ac3237`), the deployer's 33 Arbitrum transactions, CREATE-address nonce matching on Base/Optimism, and verified Etherscan V2 sources found **three chains**:

- **Deployer EOA (all chains):** `0x7299bf904382d81aab6655db4b26648e2ee851fb` (governance and `feeAddress` of every pool; Arbitrum nonce 33, Base nonce 7, Optimism nonce 7).
- **Implementation lineage:** no proxy/factory; every contract is a direct CREATE from the deployer. The same deployer nonces 0..6 produce the same addresses on Arbitrum (v1, **4-public-signal verifier**), Optimism and Base (patched, **5-public-signal verifier**). A second-generation patched pair was deployed on Arbitrum only at nonces 16..21.

### Arbitrum (42161) — primary chain

| Role | Address | Runtime / verified source | Status |
|---|---|---|---|
| Poseidon | `0x41083532faf9a114fbb9ab5788945c460f6c7cdb` | 8835 B, `Poseidon` | live, shared all 3 chains |
| **v1 ETH pool (VULNERABLE)** | `0x12A9C918008686b5dA394D127d57eC188729BA82` | 12666 B, `TornadoStyleShieldedPool` (nonce 3) | **live, deposits+withdrawals enabled, nextIndex=0, balance=0** |
| v1 ETH verifier (4 public) | `0x23b197bca11798d0ab51caa87d567c85e4229a37` | 1622 B, `Groth16Verifier(uint[4])` | live |
| v1 ETH compliance verifier (6 public) | `0xba9522cd4e2ed177e0d3e6f90879787c903532de` | 1908 B | live |
| **v1 USDT pool (VULNERABLE)** | `0xB3bE18D9264C0F51c1aed3f8823387f3F2Eb15d1` | 13794 B, `TornadoStyleShieldedPoolERC20` (nonce 6); `token()` = Arbitrum USDT `0xfd086bc7cd5c481dcc9c85ebe478a1c0b69fcbb9` | **emergencyMode=true, withdrawals disabled, nextIndex=4, balance=0** (had 4 deposits, 3 withdrawals; swept by governance `emergencyWithdraw` tx `0x714ed15708f8972a75c2425a1a739a8f464e620c775b8303b329a863a37635e6` at block 379070522) |
| v1 USDT verifier (4 public) | `0xb4a0e6341125331c65ebd634c59c2b9479ade16a` | 1623 B, `Groth16Verifier(uint[4])` | live |
| v1 USDT compliance verifier (6 public) | `0x911d0a91f929b08e23dac2e49a8aba366c0816d0` | 1907 B | live |
| v2 ETH pool (patched) | `0xcc0997014260204ad989196f58bf73532822c80f` | 12962 B, `TornadoStyleShieldedPool` (nonce 18) | live, nextIndex=0, balance=0 |
| v2 ETH verifier (5 public) / compliance | `0xbc591818000481ead038810f02119fd68c41c3ff` / `0x05931e976ce2e362ad104638098132151469d52d` | 1750 B / 1908 B | live |
| v2 USDT pool (patched) | `0x0bde957623ef4945a907930e3ef11cb5d816bfbf` | 13976 B, `TornadoStyleShieldedPoolERC20` (nonce 21) | live, nextIndex=0, balance=0 |
| v2 USDT verifier (5 public) / compliance | `0x483ce3c7c135a8885667f903f9c4492290402ac9` / `0x88c79a79ad9bdc4a19cf6dc5271de2d32c4f3dd5` | 1750 B / 1909 B | live |
| Failed CREATE nonce 25 | `0xf5cf840446a89e5648994799e8d121e8885fea82` | 0 B (tx `0x67bd…e1001` reverted) | no code |

### Base (8453) and Optimism (10) — patched deployments, zero activity

| Chain | Poseidon | ETH pool | ETH verifier (5 public) | ETH compliance | ERC20 pool | ERC20 token | ERC20 verifier (5 public) | ERC20 compliance |
|---|---|---|---|---|---|---|---|---|
| Base 8453 | `0x41083532…7cdb` | `0x911d0a91f929b08e23dac2e49a8aba366c0816d0` | `0x23b197bc…9a37` | `0x12a9c918…ba82` | `0xb3be18d9264c0f51c1aed3f8823387f3f2eb15d1` | Base USDT `0xfde4c96c8593536e31f229ea8f37b2ada2699bb2` | `0xb4a0e634…9e16a` | `0xba9522cd…32de` |
| Optimism 10 | `0x41083532…7cdb` | `0x12a9c918008686b5da394d127d57ec188729ba82` | `0x23b197bc…9a37` | `0xba9522cd…32de` | `0xb3be18d9264c0f51c1aed3f8823387f3f2eb15d1` | USD0 `0x01bff41798a0bcf287b996046ca68b395dbc1071` | `0xb4a0e634…9e16a` | `0x911d0a91…16d0` |

- Base/Optimism pools: `nextIndex()=0`, ETH/USDT/USD0 balances `0`, `isEmergencyMode()=false`, `isDepositsEnabled()=1`, `isWithdrawalsEnabled()=1`.
- Base/Optimism sources include `recipientPublic = uint160(_recipient)` in a 5-element public-input array and their verifiers expose `verifyProof(..., uint[5])`; **the recipient-binding bug is patched there**. The Arbitrum v2 pools (0xcc09/0x0bde) have the same 5-signal patch. Only Arbitrum v1 pools (0x12A9 / 0xB3bE) use the 4-signal verifier and are vulnerable.
- Two independent RPCs per chain agree on all runtime code hashes (`work/zapfi/recon/two_rpc_check.json`).

### Lineage
- 14 Arbitrum creations (nonces 0..6, 16..21, failed 25): Poseidon + 8 Groth16 verifiers + 4 pools; no factories/proxies; no omitted value-holding cluster.
- 7 Base creations and 7 Optimism creations (nonces 0..6), all live and verified; deployer nonce 7 on both chains (no later constructions). Base/Optimism `eth_getCode` confirmed; Blockscout is Cloudflare-blocked, Etherscan V2 `getSourceCode` confirmed the pool/verifier identities.
- Deployer code is `0x`; other chains checked (BSC nonce 0; no code for the known addresses on BSC/Ethereum). `zapfi.finance/.io/.app/.xyz` have no recovered protocol frontend; `weequan93/zapfi-finance-*` GitHub repos are DefiLlama adapter/icon forks with no circuit/harness source.

## 2. Bug

In the v1 Arbitrum sources (`TornadoStyleShieldedPool.sol` and `TornadoStyleShieldedPoolERC20.sol`, verified):

```solidity
// withdraw / withdrawWithChange
require(_fee <= _amount, "Fee exceeds deposit amount");
require(!nullifierHashes[_nullifierHash], "Note already spent");
require(_isValidRoot(_root), "Cannot find your merkle root");
uint256 _outCommit1 = poseidon.poseidon([_amount, _outBlinding1]);
uint256[4] memory publicInputs = [
    uint256(_nullifierHash),
    _outCommit1,
    uint256(_outCommit2),
    uint256(_root)
];
require(verifier.verifyProof(..., publicInputs), "Invalid withdraw proof");
nullifierHashes[_nullifierHash] = true;
...
(bool recipientSuccess, ) = _recipient.call{value: withdrawAmount}(""); // ETH pool
// or token.transfer(_recipient, withdrawAmount);                         // ERC20 pool
```

The proof binds only `(nullifierHash, outCommit1 = H(amount, blinding), outCommit2, root)`. **`_recipient`, `_relayer` and `_fee` are calldata arguments and are not part of `publicInputs`**, so any observer of a valid withdrawal calldata can change `_recipient` to an arbitrary attacker address while keeping the proof, root, nullifier, blinding, outCommit2 and amount unchanged. The proof still verifies, the nullifier is marked spent, and the contract pays the attacker. The attacker cannot spend the change commitment (it needs the user's note secret), but the victim's original transaction then reverts `"Note already spent"` and the withdrawn portion is stolen. Patched v2/Base/Optimism code adds `recipientPublic = uint160(_recipient)` as the 5th public signal and deploys a matching 5-input verifier.

**Attack sequence (timing gate):**
1. Victim deposits into an enabled v1 pool (e.g., Arbitrum v1 ETH pool `0x12A9…`; v1 USDT `0xB3bE…` is currently emergency-paused).
2. Victim prepares `withdraw(...)`/`withdrawWithChange(...)` with `recipient=victim`, and broadcasts it (public RPC / sequencer feed / relayer).
3. Attacker copies the proof/root/nullifier/blinding/outCommit2/amount, substitutes `recipient=attacker` (and `relayer=attacker`; fee recipient is `feeAddress` anyway), and submits it before the victim's transaction with sufficient priority.
4. Proof verifies because recipient is not bound; attacker receives `amount - FEE_RATE*amount/10000`; fee is sent to `feeAddress`. Nullifier is spent; victim's original tx fails.
5. Net: attacker earns the entire withdrawal minus the 0.1% (FEE_RATE=10) protocol fee for near-zero gas, with no capital.

## 3. Before/after state (Arbitrum fork, block 370824330)

Historical victim tx `0xee80c63725286d963fd22574cf0eda23f2b21e3a82f79f37449a9de0e954504e` (block 370824331) is a `withdrawWithChange` on Zapfi v1 USDT pool, amount `5_000_000` (5 USDT), fee argument `0`, recipient=victim `0xEbA48b78…Db4A`, proof root `0x2f7627…16de`, nullifier `0x04f0f5…9b04`, outCommit2 `0x17bd4b…215e`.

| State (USDT 6-decimal minimal units) | Before (fork block 370824330) | After attacker front-run (`recipient=0x…dEaD`) |
|---|---:|---:|
| Pool USDT balance | 10,000,000 | 5,000,000 |
| Attacker (`0x…dEaD`) USDT delta | 0 | **+4,995,000** (4.995 USDT) |
| Victim (`0xEbA4…`) USDT delta | 0 | 0 (victim pays gas for reverted tx) |
| `feeAddress` (`0x7299…51fb`) delta | 0 | +5,000 |
| `nullifierHashes[0x04f0…]` | false | true |
| `commitmentOwners[outCommit2]` | `0x0` | `ATTACKER` (set to `msg.sender`) |
| Tree nextIndex | 2 | 3 (change commitment inserted by attacker tx) |
| Victim's exact original tx | would succeed and pay victim +4,995,000 | reverts `"Note already spent"` |

Separate PoC test `test_original_victim_withdraw_pays_victim` confirms the unmodified calldata from the victim succeeds at the same block and pays victim `+4,995,000`; with attacker recipient it pays attacker the identical amount. Changing the nullifier word makes the proof revert (`Invalid withdraw proof`), confirming the verifier does bind nullifier/root/output commitments and the missing binding is specifically the recipient.

## 4. Economics

- Attacker capital: zero (does not need deposit or flash loan); only Arbitrum gas of the withdraw call (~4.3M gas in PoC; at typical Arbitrum L2 gas prices well under $0.05).
- Gross profit per front-run withdrawal = `amount - floor(FEE_RATE*amount/10000)` = 99.9% of victim's withdrawal (`amount` up to the victim's note). No price/oracle/slippage dependency.
- Gate: **timing/visibility** — the victim's valid withdrawal calldata must be observable before inclusion, and the pool must have an unspent note being withdrawn. In practice Arbitrum's sequencer feed/RPC/mempool or an operator/relayer path exposes calldata; any front-running searcher can copy the proof and replace the recipient.
- Current-state caveat (honest): at the pin/current state all six pools have **zero balances**; Arbitrum v1 USDT is in `isEmergencyMode=true` (deposits/withdrawals disabled; governance swept remaining USDT on 2025-09-14), while Arbitrum v1 ETH `0x12A9…` is still enabled (`isEmergencyMode=false`, `isDepositsEnabled=true`, `isWithdrawalsEnabled=true`) with `nextIndex=0`. Therefore current extraction is **conditional on a future deposit + withdrawal** into the live v1 ETH pool (or re-enabling/deposit of v1 USDT by governance), while the code-level exploitability is proven on historical on-chain state where the pool held 10 USDT and accepted the exact victim proof. Future-deposit/withdraw exposure is the trigger; do not treat 0 TVL as safety.
- Patched pools (Arbitrum v2, Base, Optimism) are not vulnerable to recipient substitution because recipient is hashed into the 5th public signal; no funds exist there anyway.

## 5. PoC and reproduction

- Harness: `research/campaigns/remaining-defi-categories/waves/wave_52/work/zapfi/test/ZapfiFrontRun.t.sol`
- Tests:
  - `test_original_victim_withdraw_pays_victim` — exact historical calldata from the victim succeeds; victim +4,995,000 USDT, fee +5,000, pool −5,000,000.
  - `test_frontrun_same_proof_changed_recipient_steals_usdt` — patches only the recipient word to `0x…dEaD`; attacker receives +4,995,000, victim gets 0, pool −5,000,000, fee +5,000, nullifier marked spent, victim's original call reverts, and tampering with the nullifier fails verification.
- Fork RPC/block: `https://arb-pokt.nodies.app`, `--fork-block-number 370824330`.
- CI: GitHub Actions run `52419553223`, artifact `work/zapfi/ci-artifacts/run-52419553223/audit-ci-w52-zapfi-poc/{ci-run-poc.log,ci-output/command-poc.log}`; 2/2 tests passed (`setup_rc=0 command_rc=0`).
- Reproduce locally:
  ```bash
  cd research/campaigns/remaining-defi-categories/waves/wave_52/work/zapfi
  forge test --fork-url https://arb-pokt.nodies.app --fork-block-number 370824330 -vvv
  ```
- Expected:
  ```
  [PASS] test_frontrun_same_proof_changed_recipient_steals_usdt() (gas: 4284331)
  [PASS] test_original_victim_withdraw_pays_victim() (gas: 3795025)
  ```

## 6. Risks, scope boundaries, and falsifier

- Admin/governance paths (`emergencyWithdraw`, `setEmergencyMode`, `transferGovernance`, `setFeeRate`, `setFeeAddress`, `toggle*`, `updateOperator`) are deployer EOA only and excluded from this finding; they are not permissionlessly obtainable.
- The v1 USDT pool was emergency-swept and paused after the historical use; the v1 ETH pool is still open for deposit/withdraw and retains the vulnerable code. The finding is a deployed-code, unprivileged front-run theft; it requires no privileged role.
- `relayWithdraw` also forwards caller-supplied recipient and the same proof (onlyOperator gated; no operators were set in the pools at the pin block) — the same missing recipient binding would also let an operator/relayer substitute the recipient if an operator were ever added.
- **Falsifier / what would overturn this finding:** a v1 Arbitrum pool source or deployed bytecode that puts `recipient` into the verifier public inputs (as the v2/Base/Optimism sources do), or a fork execution at block 370824330 in which changing `_recipient` to an attacker address makes `withdraw`/`withdrawWithChange` revert (or fails to credit the attacker). Conversely, any future withdrawal from live Arbitrum v1 ETH pool `0x12A9…` with observable calldata is directly stealable by the same replay.
