# 0x0.ai — Arcane `transferFromMultiple` array-length mismatch drains Treasury

**Verdict:** `EXTRACTABLE` · **Confidence:** HIGH · **Track:** privacy-ai (Privacy) · **Queue rank:** 2547
**Chain:** Ethereum mainnet (primary), BSC deployment present (same proxy addresses, different implementation)
**Campaign:** remaining-defi-categories, Wave 51, Agent 25
**Dossier ID:** none assigned by parent (parent assigns EX-01+)

## 1. Protocol and scope

0x0.ai is a privacy/stealth-address payment and mixing-style system. Its Ethereum deployment consists of:

| Role | Address | Runtime code hash (Ethereum) | Notes |
|---|---|---|---|
| 0x0 token (`OxO`, 9 decimals) | `0x5a3e6A77ba2f983eC0d371ea3B475F8Bc0811AD5` | `0x340cfa595cb47ebe99ec71637971e83a2b1abccd2f93a40d0df2a1ce8cd85774` | Verified ERC-20, owner renounced, 5% transfer tax; deployer `0x0000ba9ff5c97f33bd62c216a56b3d02ae6ac4bb` at block 16480746 |
| Arcane proxy | `0x657CcB845c12eb0Fcb68B34da98C55cd83736170` | `0x6ef6aca2222534eaa152266ba49d611edd09ba9da5356b248b60419433221ae8` | EIP-1967 proxy, impl `0x92728968236cf856503ac4a15c21ebf1d7539fe7` (`0x06c8c368...`); impl unverified, ABI recovered from frontend and decompiled |
| RelayerManager proxy | `0xCE1B18491546bcc694E7956A70A018E76FdeeeA8` | `0x90c931c7c95ef9e1e68d2d16d7e6410c7e35e0181de91163ff04ae4b62fd7227` | EIP-1967 proxy, impl `0x8f987fb5c6b40dd3d38ee0499235463fb7f4f295` (`0x4d7a0206...`) |
| Treasury | `0xCf3eFCF158Da8017549C963541ba43C08cbe3163` | `0xaed905698853bc487b847464e6ef99f6914e9c6cfc10d6a8feaa89bc850f90c1` | Holds user funds; `owner()` is Arcane; created in same tx as Arcane proxy at block 22141815 (factory `0x657C...`) |
| OxODex pool proxy (peripheral) | `0x3d18AD735f949fEbD59BBfcB5864ee0157607616` | `0x4d9be648c5bf39973670d9f8b481d5d0b971e6a2db2deccc6b98cde21c5dd83e` | Impl `0x987efaf33812745da619372c4af7a4fbaf787fc6`; created by `0x27a94d928bca4c846e5a1633aa496b931afd99c8` at block 17366599 |
| Deployer of Arcane/RelayerManager/Treasury | `0x9629e0fc8a35e1b99de76699ba83bb3734de79cc` | — | Created Arcane proxy tx `0x1b13b974...` block 22141815, RelayerManager tx `0x9df6e407...` block 22141817; also ProxyAdmins `0x2b75...` (Arcane) and `0x483b...` (RM) |
| Fee recipient | `0xdf5888F30a4A99BD23913ae002D5aF4DBf0502B4` | — | `Arcane.treasury()` storage slot 2; receives 0.9% fee on ETH transfers |
| Exploiter | `0x0eac5eA40EAC494d2446FaFb6375433FFcF189Ba` | — | Self-registered relayer at block 26373088; drained Treasury at blocks 26373090+ |

Full address/lineage map: `research/campaigns/remaining-defi-categories/addresses/0x0.ai.json`.

## 2. Root cause

`Arcane.transferFromMultiple` (selector `0x89f524e6`) accepts four independently sized dynamic arrays/parameters:

```solidity
function transferFromMultiple(
    address _token,
    address[] _senders,
    uint256[] _amounts,
    uint256 _totalAmount,
    address payable _receiver,
    Signature[] _signatures,
    TransferData _transferData,
    AnnouncementData _announcementData
)
```

The implementation sums all entries of `_amounts` and requires the sum to reconcile with `_totalAmount`, and it verifies the sender/signature authorization and internal-ledger debit only for indices derived from `_senders` (and `_signatures`). It never enforces:

```solidity
require(_senders.length == _amounts.length, ...);
require(_signatures.length == _senders.length, ...); // or equivalent per-sender binding
```

Consequently an attacker can:

1. Be an active relayer (a permissionless role obtainable with only `>= minimumRelayer0x0TokenBalance` 0x0 tokens; at block 26373089 this was `1e14` raw units = 100,000 0x0 with 9 decimals; the attacker already held ≈102.77M 0x0).
2. Submit `_senders = [attacker]`, `_amounts = [0, _totalAmount]`, `_totalAmount = _totalAmount`, and a valid signature over the zero-amount sender entry.
3. Satisfy the `sum(_amounts) == _totalAmount` check using the trailing unsigned extra element; the per-sender debit uses `_amounts[0] = 0`, leaving the attacker's internal ledger balance unchanged.
4. Set `TransferData.Ttype = 1` (external transfer from custody) and `_receiver = attacker`; the contract pays `_totalAmount` from the Treasury (minus the 0.9% `transferFeePercentage` fee to `0xdf5888...`) while debiting zero from the attacker.

The emitted `Transfer` event confirms the mismatch: its `amount` field is `0`, while the Treasury emits an actual ETH/ERC-20 transfer of `_totalAmount`.

## 3. On-chain exploit path and exact state deltas

### 3.1 Relayer registration (permissionless role gate)

- Transaction: `0x22fad3d1315294aafd6fc76ea09d4d6411d8f2f5c839299153ae0b7562cca453`
- Block: `26373088` (`status 1`), to RelayerManager `0xCE1B...`
- Call: `registerRelayer(0x0eac5eA40EAC494d2446FaFb6375433FFcF189Ba)` selector `0x56f1612f`
- Precondition: attacker 0x0 balance `102,771,468,345,193` raw (>= `minimumRelayer0x0TokenBalance` `1e14`); storage slot 5 of Arcane at block pin = `1e14`.
- Result: `activeRelayers(attacker)=true`, `relayerToOwner(attacker)=attacker`, `disabledRelayers(attacker)=false`.

### 3.2 Native ETH drain (replayed in CI PoC)

- Transaction: `0x994811aff1aa471de10f7f2b90772214f6e2989771219199b5882efc7b93f9f5`
- Block: `26373090` (`status 1`), to Arcane proxy `0x657C...`, caller `0x0eac...`
- Decoded arguments:
  - `_token = 0xEeeeeEeeeEeEeeEeEeEeeEEEeeeeEeeeeeeeEEeE` (native sentinel)
  - `_senders = [0x0eac5eA40EAC494d2446FaFb6375433FFcF189Ba]` (length 1)
  - `_amounts = [0, 10033970280266745490]` (length 2)
  - `_totalAmount = 10033970280266745490`
  - `_receiver = 0x0eac5eA40EAC494d2446FaFb6375433FFcF189Ba`
  - `_signatures = [(v=27, r=0xcba0006704c062ed8a17c5333978c7238e0310c63e666beb18e618f064e40d0b, s=0x376e725384cc22d9470e4f1b5c4dbb90f38ec32f72a4f7ed8f69c9a7776bf137)]`
  - `_transferData.Ttype = 1`, `relayerFee = 0`
  - `_announcementData.metadata = 0x0eac...`
- Pre-state at block 26373089: attacker's internal `balanceOf(attacker, ETH)` = `0`; Treasury ETH balance covers `10,033,970,280,266,745,490` wei.
- Exact post-state deltas (verified by CI test):
  - Treasury debit: `10,033,970,280,266,745,490` wei
  - Fee paid to `0xdf5888...`: `90,305,732,522,400,709` wei (0.9%, floor)
  - Attacker net gain: `9,943,664,547,744,344,781` wei
  - Arcane ETH balance transient (receives and forwards same tx)
  - Attacker internal ledger balance remains `0`

### 3.3 ERC-20 repeats

- **USDT** `0xdAC17F958D2ee523a2206206994597C13D831ec7`
  - Tx: `0xcdf82825ef5a9675215512f2ddeca04e61781ad7cfa83168144c4d00893a7ad3`, block `26373093`
  - `_amounts = [0, 1558364929]`, `_totalAmount = 1558364929` (6 decimals: 1,558.364929 USDT)
  - Treasury pays `1,558,364,929` USDT; fee `14,025,284` raw (14.025284 USDT); attacker net `1,544,339,645` raw (1,544.339645 USDT)
- **ZRX** `0xE41d2489571d322189246DaFA5ebDe1F4699F498`
  - Tx: `0xbc6c8976c216e0674d27844c027936311c814a3ab36ef5afd9044653ac6b95d9`, block `26375792`
  - `_amounts = [0, 755387865146604312]`, `_totalAmount = 755387865146604312` (0.755387865146604312 ZRX)
  - Fee `6,798,490,786,319,438` raw; attacker net `748,589,374,360,284,874` raw
  - Relayer nonce registry increments 75 (block 26375792) -> 76 (block 26375793)
- Direct-call scan of the attacker in the last 1,000 Arcane transactions found 80 direct `transferFromMultiple` calls: 76 succeeded, 4 failed, across 76 unique token addresses (1 native ETH + 75 tokens).

### 3.4 Signature-binding mutation checks

Archive `eth_call` simulations at blocks 26373089 and 26375792 confirmed the signature binds token/sender/receiver and total amount: tampering `_receiver`, `_token`, or `_senders` reverts with `0x28df32c9`; tampering `_totalAmount` or the summed amounts reverts with `0x7283e368`; replay after incrementing the nonce reverts with `0x28df32c9`. The exploit does not forge a signature — it supplies a valid signature for a zero-amount sender and appends an unsigned amount element.

## 4. Economics

| Item | Value |
|---|---:|
| Treasury ETH drained in single tx | 10.033970280266745490 ETH |
| Fee to 0x0 fee recipient | 0.090305732522400709 ETH |
| Attacker net ETH | 9.943664547744344781 ETH |
| Additional direct drain calls | 76 successful token/native withdrawals across 76 unique tokens, including USDT and ZRX |
| Precondition cost | Relayer status only; no bond beyond holding ≥`1e14` raw 0x0; attacker already held 102.77M 0x0 |
| Attacker current ETH balance (observed) | 23,442,277,061,186 wei (post-drain; remaining funds likely moved) |

At the time of exploitation, Treasury's post-exploit ETH and major-token balances were zero; BSC Treasury still holds a small residual (~$30 plus misc tokens). Gross extraction across all 76 successful calls is not fully priced in this dossier; the ETH leg alone is ~9.94 ETH net plus USDT/ZRX and 73 other tokens.

## 5. PoC and reproduction

**Harness:** `research/campaigns/remaining-defi-categories/waves/wave_51/work/0x0.ai/poc/test/Exploit0x0.t.sol`

Tests (all pass on GitHub Actions CI run `52414984206`):
1. `test_deployed_exploit_drains_treasury_eth` — forks Ethereum at block `26373089`, pranks attacker, replays exact calldata against deployed Arcane proxy, asserts exact Treasury/attacker/fee deltas and zero internal ledger debit.
2. `test_permissionless_relayer_registration` — forks at block `26373087`, verifies attacker has no relayer role, holds only ≥`1e14` raw 0x0 (actually far more), calls `registerRelayer(attacker)`, asserts active/owner/not-disabled.
3. `test_known_positive_control_detects_drain` — deliberately leaky sink is detected by the same balance-delta probe.

**CI evidence:** run `52414984206`, artifact/log:
`research/campaigns/remaining-defi-categories/waves/wave_51/work/0x0.ai/ci-artifacts/run-52414984206/audit-ci-w51-0x0.ai-poc/ci-output/poc.log`
Result: 3/3 tests PASS.

**Local reproduction:**
```bash
cd research/campaigns/remaining-defi-categories/waves/wave_51/work/0x0.ai/poc
# start rpc_proxy.py on an archive RPC upstream, then:
FORK_RPC=http://127.0.0.1:<port> forge test -vv
```

## 6. Risks / caveats

- The Arcane implementation `0x927289...` is not verified on Etherscan; ABI recovered from the 0x0.ai frontend and bytecode was decompiled with Heimdall/Panoramix. The exploit replay against the deployed proxy at pinned block is direct on-chain proof of behavior; no verified source is required for the PoC.
- Ethereum flag: `transferFeePercentage` = 90 (0.9%, basis 10,000). BSC implementation `0x889a...` lacks the fee getter/setter (fee 0); BSC shares the same proxy addresses and similar Treasury/RelayerManager structure, but only the Ethereum deployment was proven in this dossier. Treat BSC as separate deployment requiring its own live-state check before any execution.
- The attacker already exploited this system on Ethereum; this is an active-loss/historical exploit proof, not a hypothetical path. Any further attacker action depends on residual Treasury balances.
- The role gate (`relayer`) is permissionless but requires 0x0 token balance; it is not an admin/insider path. The attacker paid no fee to register and registered one block before the first drain.
- Arcane uses nonce registry per sender; the replay test confirms nonce consumption. The vulnerability is array-length validation, not nonce reuse.

## 7. Addresses and evidence files

- Full address/lineage map: `research/campaigns/remaining-defi-categories/addresses/0x0.ai.json`
- Result: `research/campaigns/remaining-defi-categories/waves/wave_51/results/0x0.ai.json`
- Evidence directory: `research/campaigns/remaining-defi-categories/waves/wave_51/work/0x0.ai/evidence/`
  - `exploit_summary.json`, `exploit_range.json`, `eth_drain_receipt.json`, `usdt_drain_receipt.json`, `zrx_drain_receipt.json`
- PoC: `research/campaigns/remaining-defi-categories/waves/wave_51/work/0x0.ai/poc/test/Exploit0x0.t.sol`
- CI log: `research/campaigns/remaining-defi-categories/waves/wave_51/work/0x0.ai/ci-artifacts/run-52414984206/audit-ci-w51-0x0.ai-poc/ci-output/poc.log`
