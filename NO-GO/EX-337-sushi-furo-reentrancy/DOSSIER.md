# Sushi Furo — FuroStream updateStream reentrancy drains pooled wrapped-native (WETH) shares

**Campaign:** remaining-defi-categories · **Wave:** 45 · **Agent:** 21 · **Slug:** `sushi-furo`
**Verdict:** EXTRACTABLE · **Confidence:** HIGH
**Target:** Sushi Furo (`FuroStream`, `FuroVesting`), category Payments, track `payments-fintech`.
**Status:** Root cause confirmed and **already exploited on Ethereum mainnet** on 2026-10-24 (blocks 26259538–26259540); identical deployed FuroStream bytecode remains live on 14 readable chains and the same path drains every chain's FuroStream wrapped-native (BentoBox `USE_ETHEREUM`) share balance.

---

## 1. Protocol and contracts

Furo is Sushi's token-streaming and token-vesting protocol built on BentoBox V1.

- `FuroStream` (streams, ERC-721): `0x4ab2fc6e258a0ca7175d05ff10c5cf798a672cae` (same address on the 11 DefiLlama chains; Ethereum runtime `keccak256 = 0x2f6120fde0c7a108d2df81de6a8ab2bfabb9341e6b26dc975da9e35909f9f3fe`, 14,337 bytes, verified source).
- `FuroVesting`: `0x0689640d190b10765f09310fcfe9c670ede4e25b` (Ethereum runtime `0x7788561bbd14be1a1a586e29421c49502c2f156c03892741096d2b053663d2e0`, 14,019 bytes).
- Shared Ethereum `BentoBox V1`: `0xF5BCE5077908a1b7370B9ae04AdC565EBd643966`; wrapped native/WETH: `0xC02aaA39b223FE8D0A0e5C4F27eAD9083C756Cc2`.

Chain coverage (all verified live via `eth_getCode`; full set in `addresses/sushi-furo.json`):
Ethereum, Polygon, Fantom, BSC, Avalanche, Arbitrum, Optimism, Gnosis/xDai, Harmony, Moonbeam, Moonriver, plus Sushi-frontend deployments on BTTC (`0x3DB9…`, `0x5629…`), HAQQ (`0x57bf…`, `0x1400…`), Core (`0x33d9…`, `0xBda8…`). ThunderCore has frontend-mapped addresses (`0x1400feFD…` / `0xBda8a84…`) but no reachable RPC/DNS from the audit box and is not DefiLlama-claimed.

FuroStream's `bentoBox` and `wETH` immutables are baked into runtime; logic is identical from the verified Etherscan source across chains (hash differences are only immutables/metadata). All contracts are immutable (no proxy/upgrade).

An earlier Sigma Prime review (`auction-maker-furo/review.pdf`, 2023) found a reentrancy in `FuroVesting.stopVesting` (SSAF-05, fixed by deleting before transfer) and accounting bugs in `updateStream`/`cancelStream`/`stopVesting` (SSAF-01–06). The deployed `FuroStream.updateStream` still calls `_depositToken` (external token transfer) **before** updating stream state, and the review did not cover reentrancy through `_depositToken` into `cancelStream` followed by the `address(0) == USE_ETHEREUM` BentoBox mapping on withdraw.

## 2. Bug: reentrancy in `updateStream` leaves a zero-token stream that withdraws WETH

Relevant deployed code (`FuroStream`):

```solidity
function updateStream(uint256 streamId, uint128 topUpAmount, uint64 extendTime, bool fromBentoBox)
    external payable returns (uint256 depositedShares)
{
    Stream storage stream = streams[streamId];
    if (msg.sender != stream.sender) revert NotSender();

    depositedShares = _depositToken(stream.token, stream.sender, address(this), topUpAmount, fromBentoBox); // external call

    address recipient = ownerOf[streamId];
    (uint256 senderBalance, uint256 recipientBalance) = _streamBalanceOf(stream); // reads stream AFTER callback

    stream.startTime = uint64(block.timestamp);
    stream.withdrawnShares = 0;
    uint256 newDepositedShares = senderBalance + depositedShares;
    if (newDepositedShares > type(uint128).max) revert Overflow();
    stream.depositedShares = uint128(newDepositedShares);
    stream.endTime += extendTime;

    _transferToken(stream.token, address(this), recipient, recipientBalance, true);
    emit UpdateStream(streamId, topUpAmount, extendTime, fromBentoBox);
}
```

With `fromBentoBox == false`, `_depositToken` calls `bentoBox.deposit(token, from, to=address(this), amount, 0)`. BentoBox credits shares, then calls `token.safeTransferFrom(from, BentoBox, amount)`. If `token` is an attacker-deployed ERC20, its `transferFrom` reenters the exploit contract, which is the stream's `sender`, and calls:

```solidity
FuroStream.cancelStream(streamId, false);
```

`cancelStream` passes the sender check (`msg.sender == stream.sender`), computes `senderBalance = depositedShares`, `recipientBalance = 0`, executes `delete streams[streamId]` (zeroing sender, token, depositedShares, withdrawnShares, startTime, endTime), transfers 0/initial shares of the malicious token, and returns to the malicious `transferFrom` → BentoBox deposit → `updateStream`.

`updateStream` then resumes **after** the delete:

- `recipient = ownerOf[streamId]` is still the attacker (NFT not burned);
- `_streamBalanceOf(stream)` on the zeroed struct returns `(0, 0)` (because `endTime == 0 <= block.timestamp`);
- it sets `stream.startTime = now`, `stream.withdrawnShares = 0`, `stream.depositedShares = depositedShares` (attacker-chosen, e.g. `568_386_890_963_831_784`), `stream.endTime = 0`;
- `stream.sender` and `stream.token` remain `address(0)` because `updateStream` does not write them;
- the subsequent `_transferToken(stream.token == address(0), from, recipient, 0, true)` is a no-op share transfer of `token=0`.

`stream` now has: `sender=0`, `token=address(0)`, `depositedShares=W`, `withdrawnShares=0`, `startTime=now`, `endTime=0`.
In a later block (`block.timestamp > startTime`), the attacker calls:

```solidity
FuroStream.withdrawFromStream(streamId, W, attacker, false, "");
```

- `ownerOf[streamId] == attacker`, so `msg.sender == recipient` passes;
- `_streamBalanceOf` takes the `endTime <= block.timestamp` branch: `recipientBalance = depositedShares - withdrawnShares = W`;
- `withdrawnShares += W`;
- `_transferToken(stream.token == address(0), from=FuroStream, to=attacker, share=W, toBentoBox=false)` calls `BentoBox.withdraw(address(0), FuroStream, attacker, 0, W)`.

BentoBoxV1 maps `token_ == address(0)` to its `wethToken` (`USE_ETHEREUM`) on `withdraw`, so it debits **FuroStream's pooled WETH shares** (which back all WETH/ETH streams in FuroStream), unwraps WETH, and sends native ETH to the attacker.

No privileged role is required; an attacker only needs their own token, one stream and gas. The flaw is the interaction of (a) external `transferFrom` before state update in `updateStream`, (b) `cancelStream` deleting the struct during that callback, (c) `updateStream` writing deposited/start/withdrawn but not sender/token, and (d) `address(0)` as BentoBox's `USE_ETHEREUM` sentinel in `withdraw`.

## 3. Observed on-chain exploit (Ethereum mainnet)

- Exploit contract: `0x97928d2a23c4c96186e68f0f96b9f2790730ada9` (3087 bytes, unverified); attacker EOA `0xd091d9e5a7a5702ef9986cebd5b021f14fd14d93`.
- Malicious token used in prep: `0xde354a3c48691f14ce7e4f1ba945fb019550372e`.
- **Tx 1** — `0xc8720a5ea4c1cfecb217cd63278e1a616d0298d4a8e25386b942b85534055f7b`, block **26259538**, timestamp 1792809215, gasUsed 432,224, gasPrice 1 gwei:
  - `FuroStream` CreateStream streamId **1366** (topic `0x…0556`), sender=recipient=`0x97928…`, token=`0xde354a…`, amount `1,000,000`, start/end short.
  - BentoBox LogTransfer of stream's initial shares.
  - `UpdateStream(1366, topUpAmount=0x7e350ddaae34be8 = 568,386,890,963,831,784, extendTime=0)`; during its BentoBox deposit the malicious token callback called `cancelStream(1366,false)` — logs show `CancelStream(1366, senderBalance=0x0f4240, recipientBalance=0, token=0xde354a…, toBentoBox=false)` **before** `UpdateStream` resumes and emits `UpdateStream(1366, 568,386,890,963,831,784, 0)`.
  - BentoBox LogDeposit of malicious token shares credited before callback.
  - `Withdraw` event for stream 1366 is **not** in this tx.
- **Tx 2** — `0xb35660e7c60c7554ee13bfac28c17eb7b1df39c7eebc478803737e34849d1d8a`, block **26259540**, timestamp 1792809239, gasUsed 84,247, gasPrice 1 gwei:
  - `FuroStream` `Withdraw(streamId=1366, sharesToWithdraw=0x7e350ddaae34be8=568,386,890,963,831,784, withdrawTo=0x97928…, token=address(0), toBentoBox=false)`.
  - BentoBox `LogWithdraw(token=WETH 0xC02a…, from=FuroStream 0x4ab2…, to=0x97928…, amount=570,587,388,434,290,214 wei, share=568,386,890,963,831,784)`.
  - WETH contract `Withdrawal` event emits 570,587,388,434,290,214 wei unwrapped to native ETH sent to the exploit contract.

### Before / after state (Ethereum pinned block 26729246 / post-attack 26729246+)

| Quantity | Before exploit | After exploit |
|---|---:|---:|
| `BentoBox.balanceOf(WETH, FuroStream)` shares | `568,386,890,963,831,784` | **0** |
| `FuroStream` obligations from live streams (sum `depositedShares-withdrawnShares`, 18 WETH/native streams) | `568,386,890,963,831,784` shares (= `570,587,388,434,290,214` wei) | same obligations remain, **unbacked (0 shares)** |
| `FuroStream` WETH `toAmount` / WETH balance | `570,587,388,434,290,214` wei | **0** |
| Exploit contract ETH | `0` | `+570,587,388,434,290,214` wei (`0.570587388434290214 ETH`) |
| Stream 1366 storage (`streams(1366)`) | deleted/all zero | `sender=0`, `token=0`, `depositedShares=568,386,890,963,831,784`, `withdrawnShares=568,386,890,963,831,784`, `startTime=0x6adc18ff`, `endTime=0` |
| `ownerOf(1366)` | `0x97928…` | `0x97928…` (NFT persists) |

Recipient/sender stream obligations after drain cannot be withdrawn: calling `withdrawFromStream`/`cancelStream` on any of the 18 WETH streams attempts `BentoBox.withdraw/transfer(token=WETH, from=FuroStream, share>0)` with 0 FuroStream WETH shares, which reverts on BentoBox share underflow.

### Economics (actual realized attack)

- Gross extracted: `0.570587388434290214 ETH` (WETH unwrapped to native).
- Gas: `(432,224 + 84,247) = 516,471` gas at `1 gwei` = `0.000516471 ETH`.
- Net attacker value: `0.570070917434290214 ETH`; at current WETH price $1,536.06 (DefiLlama coins API 2026-12-28) ≈ **$875.68 net** (gross ~$876.48). No flash loan, capital lockup or oracle dependency — only a self-deployed ERC20, one stream and two transactions.

## 4. Current live exposure (still exploitable on other chains)

The same buggy `FuroStream` runtime (14,337 bytes) is deployed on all readable chains. Current FuroStream BentoBox wrapped-native share balances (`wrapped_native_balances.json`, pinned blocks 2026-12-28):

| Chain | wrapped native token (BentoBox key) | FuroStream shares | `toAmount` / wrapped-native amount | status |
|---|---|---:|---:|---|
| Ethereum | WETH `0xc02a…6cc2` | 0 | 0 | already drained by attacker (`0.570587 WETH`); 0.570587 WETH live stream obligations unbacked |
| Moonbeam | WGLMR `0xacc1…077f` | 1,000,000,000,000,000,000 | 1.0 WGLMR (≈ $0.02?) | **drainable** |
| Moonriver | WMOVR `0xf502…0c4d` | 40,195,751,351,006,857 | 0.040195751351006857 WMOVR (≈ $0.004) | **drainable** |
| Core | WCORE `0x4037…404f` | 2,000,000,000,000,000,000 | 2.0 WCORE (≈ $0.015) | **drainable** |
| Fantom | WFTM `0x21be…4c83` | 100,000,041,232,375,074 | 0.000001638840525510 WFTM (≈ $0.00000004) | **drainable** |
| BTTC | WBTT `0x2318…7f3c` | 69,000,000,000,000,000,000 | 69.000014052976452243 WBTT (≈ $0.000025) | **drainable** |
| Optimism | WETH `0x4200…0006` | 2 | 2 wei | **drainable (dust)** |
| Polygon, BSC, Avalanche, Arbitrum, Gnosis, Harmony | respective WETH | 0 | 0 | no current live exposure |
| HAQQ, Core, Moonbeam... (see JSON) | vesting WETH shares exist but FuroVesting is not reachable by this path | — | — | FuroVesting not affected |

FuroVesting wrapped-native balances are **not** drained by this FuroStream path (no `updateStream`-equivalent); they remain separate. Current residual FuroStream wrapped-native value across all chains is below ~$0.05, so Ethereum historical drain is the realized positive-value exploit; however the bug remains live for any future wrapped-native top-ups/streams on any chain (e.g. new WETH/MATIC/etc. stream deposits on any chain are immediately stealable by this two-transaction sequence). On Ethereum, existing WETH-stream recipients/senders have already lost 0.570587 WETH.

## 5. Reproduction

### 5.1 Executed local PoC against exact deployed runtime (no broadcast)

- Source: `research/campaigns/remaining-defi-categories/waves/wave_45/work/sushi-furo/fuzz/test/FuroExploitPoC.t.sol`
- Runtime: `.../work/sushi-furo/fuzz/hex/FuroStream_eth.hex` (14,337-byte Ethereum runtime; test asserts `keccak256(code) == 0x2f6120fde0c7a108d2df81de6a8ab2bfabb9341e6b26dc975da9e35909f9f3fe` before `vm.etch`).
- Mocks: `MockBentoBox` at the real mainnet BentoBox address (`0xF5BCE…`) with BentoBoxV1 deposit/withdraw/transfer semantics (credits shares before external `transferFrom`; `withdraw(address(0))` maps to WETH; approvals); `MaliciousToken` reenters `FuroExploit.onDeposit()` → `FuroStream.cancelStream`; `FuroExploit` sets BentoBox approval, creates stream, calls `updateStream(streamId, 568_386_890_963_831_784, 0, false)`, test warps 2 seconds, then `withdrawFromStream(streamId, W)`.
- Run: `cd .../work/sushi-furo/fuzz && forge test -vv`
- Result: `[PASS] test_exploit_drains_all_FuroStream_WETH_shares()` — pre FuroStream WETH shares 568,386,890,963,831,784 → post 0; exploit receives 568,386,890,963,831,784 wei; `streams(id)` shows sender=0, token=0, deposited=withdrawn=568,386,890,963,831,784, startTime>0, endTime=0.

### 5.2 Historical mainnet reproduction

- `cast tx 0xc8720a5ea4c1cfecb217cd63278e1a616d0298d4a8e25386b942b85534055f7b`
- `cast receipt 0xc8720a5ea4c1cfecb217cd63278e1a616d0298d4a8e25386b942b85534055f7b` (CreateStream/UpdateStream/CancelStream for stream 1366)
- `cast tx 0xb35660e7c60c7554ee13bfac28c17eb7b1df39c7eebc478803737e34849d1d8a`
- `cast receipt 0xb35660e7c60c7554ee13bfac28c17eb7b1df39c7eebc478803737e34849d1d8a` (Withdraw stream 1366; BentoBox LogWithdraw WETH from FuroStream to 0x97928…)
- `cast call 0x4ab2fc6e258a0ca7175d05ff10c5cf798a672cae "streams(uint256)(address,address,uint128,uint128,uint64,uint64)" 1366 --rpc-url https://ethereum-rpc.publicnode.com`
- `cast call 0xF5BCE5077908a1b7370B9ae04AdC565EBd643966 "balanceOf(address,address)(uint256)" 0xC02aaA39b223FE8D0A0E5C4F27eAD9083C756Cc2 0x4ab2fc6e258a0ca7175d05ff10c5cf798a672cae --rpc-url https://ethereum-rpc.publicnode.com` → `0`.

### 5.3 Repeating on other chains

Deploy a contract that: (1) creates an ERC20 whose `transferFrom` calls back `cancelStream`, (2) `FuroStream.setBentoBoxApproval(exploit,true,...)`, (3) `createStream(exploit, maliciousToken, now, now+100, 1_000_000, false)`, (4) arms token, calls `updateStream(id, uint128(FuroStream's wrapped-native BentoBox share balance), 0, false)`, (5) in next block calls `withdrawFromStream(id, W, exploit, false, "")`. On each chain the `withdraw` debits BentoBox's wrapped-native token via `address(0) == USE_ETHEREUM` and pays the attacker. Current shares are listed in §4; on Ethereum there are no remaining WETH shares (already drained), but the same attack works on any chain with wrapped-native shares and will again on Ethereum if any stream is funded with native/WETH.

## 6. Blast radius / impact

- Direct loss: all wrapped-native BentoBox shares owned by **FuroStream** on a chain (backing all native ETH/WETH streams, both active and future). On Ethereum, 0.570587388434290214 WETH was stolen and 0.570587388434290214 WETH of live stream obligations (18 streams, including stream 1122 with 0.498 WETH) are now permanently unbacked.
- Stuck/lost: every WETH/native stream in FuroStream on that chain becomes insolvent; recipients cannot withdraw the remaining portion and senders cannot cancel to recover the unstreamed portion.
- FuroVesting untouched by this path; other ERC20 tokens are not drained by this specific path because `delete` leaves `stream.token=0` which only maps to wrapped native in BentoBox.withdraw (BentoBox.transfer does not map 0).
- No admin/upgrade can patch existing FuroStream (immutable); only new deployments/migration would stop future losses.

## 7. Known-positive / severity evidence

- Code review root cause is confirmed by (a) Sigma Prime audit SSAF-05 showing the same delete-before/after reentrancy class in the sibling `FuroVesting.stopVesting`, which was fixed there, and (b) the actual Ethereum transaction pair above where `CancelStream` emitted inside `UpdateStream`'s deposit followed by `Withdraw` of the entire FuroStream WETH balance.
- Falsifier/turn-off condition: a chain where `FuroStream.updateStream` is replaced by a version that moves state update/CEI before `_depositToken` or blocks reentrancy, or where `cancelStream` burns/deletes the NFT/token safely. Deployed bytecode on all 14 readable chains matches the vulnerable source (no proxy), so the bug is live.

## 8. Evidence paths

- Address set + lineage: `research/campaigns/remaining-defi-categories/addresses/sushi-furo.json`
- Workdir: `research/campaigns/remaining-defi-categories/waves/wave_45/work/sushi-furo/`
  - `recon/etherscan_FuroStream.json`, `recon/etherscan_FuroVesting.json`, `recon/etherscan_src/` (verified source)
  - `recon/subgraph_snapshot.json`, `recon/chain_state/ethereum.json` (on-chain stream/vest enumeration at Ethereum pin 26729246)
  - `recon/wrapped_native_balances.json` (14-chain pinned wrapped-native share balances)
  - `recon/furo_code_hashes.json` (14-chain deployed code hashes)
  - `recon/bento_weth_stream_logs.json`, `recon/bento_weth_logs2.py` (BentoBox WETH deposit/withdraw/transfer logs; pre/post balance reconciliation)
  - `fuzz/test/FuroExploitPoC.t.sol`, `fuzz/hex/FuroStream_eth.hex`, `fuzz/hex/FuroVesting_eth.hex`
  - `recon/sigma_prime_audit.txt` (Sigma Prime audit review)
- Result JSON: `research/campaigns/remaining-defi-categories/waves/wave_45/results/sushi-furo.json`
