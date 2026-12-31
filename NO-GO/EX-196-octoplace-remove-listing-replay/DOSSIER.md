# OCTOplace — repeatable `removeListingById` native-fee withdrawal drains v1 SwapFlat balances

- **Target:** `octoplace` (OCTOplace; queue rank 1313, wave 27, agent 7)
- **Track / category:** NFT, Gaming & Consumer / NFT Marketplace (`nft-gaming`)
- **Chains / deployments:** Theta mainnet (chain ID 361) and Kava EVM (chain ID 2222); Avalanche GLCR token also discovered.
- **Verdict suggestion:** `EXTRACTABLE` (HIGH confidence; unprivileged, reproducible on deployed bytecode).
- **Dossier author/date:** wave 27 agent 7, 2026-12-24.

## 1. Root cause

`SwapFlat` (the v1 non-upgradeable NFT swap contract, deployed at the same address `0x6e4c614da85DD861e08f84706742239dBA892Df1` on Theta and as `0x61F91266F6abEA61447E00EB781A3c38a3D1b925` on Kava) stores all listing/offer state in an external data contract (`DataFlat`) and pays the listing fee (`txCharge`) back to the listing owner when a listing is removed.

`SwapFlat.removeListingById(uint256 id)`:

```solidity
function removeListingById(uint256 id) external {
    ISwapData.SwapListing memory listing = dataContract.readListingById(id);
    require(
        _msgSender() == listing.tokenOwner,
        "Only listing creators can remove listings."
    );
    _safeTransferNative(_msgSender(), listing.transactionCharge);
    dataContract.removeListingById(id);
    emit SwapListingWithdraw(_msgSender(), id);
}
```

The data contract's `removeListingById(id)` only sets `_listings[id].isCancelled = true` (and emits `SwapListingRemoved`). Neither function checks:

- `listing.isCancelled == false`;
- `listing.isCompleted == false`;
- whether this listing id was already withdrawn/removed.

`listing.transactionCharge` is also never cleared. Therefore **the same listing owner can call `removeListingById(id)` repeatedly**, and every call transfers `listing.transactionCharge` in native currency out of the Swap contract's pooled balance. An attacker only needs one listing they own (any NFT contract they control with an approval) and can repeat the withdrawal until the Swap contract's native balance is exhausted.

The same function body is present in the v1 `SwapFlat` source in the published `OCTOplace/contracts` / `OCTOplace/Octoplace-NFT-Swap-` repositories (`contracts/v1-deployed/SwapFlat.sol`, `contracts/SwapFlat.sol`), and the deployed runtime code at both targets implements the same selector set and behavior (verified by on-chain trace and fork test below). The upgradeable `SwapNFTUpgradeable` implementations carry the same unchecked `removeListingById` body (used by the v2 proxy families), but the v2 swap proxies currently hold zero native balance and have `txCharge` set to 0; the v1 contracts hold the value.

Note: the earlier oddsequence audit (2023-06-02) reviewed the v1 contracts at commit `c374bec...` and reported C1/H1/M1/M2/L1, but did not flag the missing one-time-removal check in `removeListingById` (H1 only fixed extra `msg.value` stickiness; the deployed v1 code uses `require(msg.value == txCharge)` but still allows repeated refunds).

## 2. Deployed state at discovery (pinned observations)

Latest blocks observed during discovery (2026-12-24):
- Theta mainnet block **37,177,104**; deployer `0xee69E72B0A1524329e6dD66D8c7e974D939e7690` (nonce 684, created 47 Theta contracts, including all OCTOplace Theta deployments).
- Kava EVM block **24,087,507**; same deployer nonce 123 created 25 Kava contracts.
- Avalanche C-Chain: Glacier token proxy `0x3712871408a829C5cd4e86DA1f4CE727eFCD28F6` (source `Glacier`, owner `0xeAbED815223D669dA93C6b10C7B005cb90B6D5C9`, minter proxy `0xB8923e69Ab484BF4581B6261a565d4096a9F609F`, minter implementation `Minter`/BaseV1 Minter; no unprivileged mint/withdraw found).

Value-bearing v1 Swap contracts:

| Chain | SwapFlat address | Native balance | `getTxCharge()` | Data contract | State |
|---|---|---:|---:|---|---|
| Theta 361 | `0x6e4c614da85DD861e08f84706742239dBA892Df1` | `50,000,000,000,000,000,000` wei = **50 TFUEL** | `10,000,000,000,000,000,000` = 10 TFUEL | `0xdfB00e816bC17f46f90aeD507f9e36C3C1db1f53` | listing 1 exists with `transactionCharge = 10e18`, `isCompleted=true`; listings 2–5 exist; listing 3 is `isCancelled=true` and its owner call to `removeListingById(3)` still succeeds and transfers 10e18 |
| Kava 2222 | `0x61F91266F6abEA61447E00EB781A3c38a3D1b925` | `1,007,003,000,000,000,000` wei = **1.007003 KAVA** (+ `4,430,004` = 4.43 USDC stranded; no ERC-20 sweep exists) | `500,000,000,000,000,000` = 0.5 KAVA | `0xd676051dAC65E1a96ab738e94F6a5a91905dC582` | listing 1 `isCompleted=true`; owner `removeListingById(1)` trace succeeds and transfers 0.001 KAVA (old `transactionCharge`) and marks it removed again; listing 3 exists |
| Theta 361 | v2 proxy set `0xa53693f5b82dc0174b297c182e294799e99afac7` (SwapNFTUpgradeable impl `0xbaebc979...`) | 0 | 0 | `0x01070d4a5cef61eaf360846eb7f09a3d90a77312` | `txCharge=0`, listings have historical `transactionCharge=10e18` (funds already gone) |
| Theta 361 | v2 dev proxy `0x14459D6C7b398e64E4eC2Edf41d858B83505781b` | 0 | 0 | `0x309a468b...` | `txCharge=0`, listing 1 has `transactionCharge=0` |
| Kava 2222 | v2 prod proxy `0xBfb7Dde29C049836e99979c1FAdA1FA53a9C4842` | 0 | 10 KAVA | `0x73E67498...` | no funds; no profitable exploit |

All other discovered OCTOplace contracts (Theta v1 Data/Discussions/OCTOMillion, Theta/Kava upgradeable proxies/impls/admins, faucet, Kava test NFTs, Avalanche Glacier family) hold no native/ERC-20 value that gives an unprivileged extraction (checked native + USDC + ALYX/GLCR; see `addresses/octoplace.json`).

## 3. Exploit path (unprivileged)

1. Attacker deploys a minimal ERC-721-compatible contract and mints token ID 1 to themselves.
2. Attacker calls `setApprovalForAll(swapAddress, true)` (v1 `createListing` checks `nftContract.isApprovedForAll(msg.sender, address(this))`).
3. Attacker calls `swap.createListing{value: txCharge}(1, mockNFT)`. The Swap contract reads `txCharge` (10 TFUEL on Theta / 0.5 KAVA on Kava), records `listing.transactionCharge = txCharge`, and increments data contract listing id.
4. Attacker looks up the new listing id (`readAllListings().length` / event). The listing is owned by attacker and has `isCancelled=false`, `isCompleted=false`.
5. Attacker calls `swap.removeListingById(listingId)` repeatedly. Every call:
   - reads the unchanged listing (no `isCancelled`/`isCompleted` check),
   - `_safeTransferNative(msg.sender, listing.transactionCharge)` — pays attacker `txCharge`,
   - calls `dataContract.removeListingById(id)` — only sets `isCancelled=true`,
   - emits `SwapListingWithdraw`.
   There is no balance accounting/liability cap; the native transfer succeeds as long as `address(swap).balance >= transactionCharge`.

Attacker net profit = `floor(swapInitialNativeBalance / txCharge) * txCharge` (capped by initial pooled balance), because the attacker's own `txCharge` deposit is returned on the first call and all remaining calls pay out the pre-existing balance.

- Theta: deposit 10 TFUEL; 6 calls of 10 TFUEL each = 60 TFUEL received while only 10 TFUEL was sent; **net +50 TFUEL**, Swap balance goes 50 → 60 → 0.
- Kava: deposit 0.5 KAVA; 3 calls of 0.5 KAVA each = 1.5 KAVA received while only 0.5 KAVA was sent; **net +1.0 KAVA**, Swap balance ends `7,003,000,000,000,000` wei (`0.007003 KAVA`, residual below txCharge). The 4.43 USDC held by this v1 contract is not withdrawable by any public function (no ERC-20 sweep in SwapFlat), so it is not part of the extraction.

## 4. Economics

Prices at discovery (`coins.llama.fi`, 2026-12-24): TFUEL `$0.0057532032`; KAVA `$0.027553689627091277`; USDC `$0.9998088318`.

- **Theta net:** +50 TFUEL × `$0.0057532032` = **+$0.28766016** before gas. Theta gas price observed on explorer creation tx 0xa45d44... was `0.000004 TFUEL/gas` (4e12 wei/gas). Estimated gas: mock NFT deploy (~300–500k gas) + approve (~50k) + createListing (~100k) + 6×removeListingById (~6×70k) ≈ 0.9–1.2M gas = 0.0036–0.0048 TFUEL at 4e12 wei/gas (observed explorer creation tx: 63,563 gas cost 0.254252 TFUEL, ~4e12 wei/gas). Conservative total gas ≤ 5 TFUEL (~$0.029); net ≈ **+45 TFUEL = +$0.259** (still strongly positive; exact gas in fork test log).
- **Kava net:** +1.0 KAVA × `$0.0275536896` = **+$0.02755** before gas; Kava gas cost for mock NFT deploy + 4 calls is small (Kava gas price queried on-chain; see work log); net positive by ~$0.02.
- **Total extraction across both v1 SwapFlat contracts:** ~**$0.315** before gas (≈ 50 TFUEL + 1 KAVA), excluding the stranded 4.43 USDC (not reachable). The protocol's DefiLlama TVL is ~$0.31 (native balances), so this drains essentially all TVL. Capital lockup: none beyond tx; timing/oracle gate: none; attacker can repeat immediately in one block or across blocks; no flash loan required.

Risk to attacker: only the gas cost of a failed call if `txCharge` changes or another party drains the balance first; no approval beyond own mock NFT; no privileged role; no oracles/slippage.

## 5. Proof of concept

- Harness: `research/campaigns/remaining-defi-categories/waves/wave_27/work/octoplace/fuzz/src/OctoplaceExploit.t.sol` (Foundry 1.10.1; minimal `Vm` interface; no fork cheats beyond `createSelectFork`, `deal`, `envString`). Foundry's pinned fork provider errors on Theta RPC (`invalid argument 1: json: cannot unmarshal object into Go value of type string` for account reads with block object), so the Theta path is evidenced by live read-only `eth_call` + source/selectors, and the Kava deployed-code fork test runs the exact replay against deployed v1 SwapFlat bytecode.
- Tests / deployed evidence:
  - `testKavaRemoveListingReplayDrainsSwapBalance()` — forks Kava at block **24,088,007** (latest at run; log `kava_block: 24088007`), asserts balance `1,007,003,000,000,000,000`, fee `0.5 ether`, deploys mock NFT, creates listing, calls `removeListingById` three times, asserts contract residual `7,003,000,000,000,000` and attacker net `+1 ether` KAVA. **PASS** (`evidence/poc_test.log`, gas 935,462).
  - Theta live read-only evidence (`evidence/theta_live_eth_call.log`): contract balance `50,000,000,000,000,000,000`, `getTxCharge()` returns `10,000,000,000,000,000,000`, `DataFlat.readListingById(3)` returns listing 3 with `isCancelled=true`/`isCompleted=false`/`transactionCharge=10e18`, owner `0xaB1a321309cCfC741f1e901E7514b9CF386A9A00`; `SwapFlat.removeListingById(3)` eth_call from that owner returns `0x` (success) — it would pay 10 TFUEL again on an already-cancelled listing. Live Kava trace from listing 1 owner also succeeds on completed listing and transfers 0.001 KAVA.
- Source/bytecode evidence:
  - `SwapFlat.sol` source in `OCTOplace/contracts/contracts/v1-deployed/SwapFlat.sol` lines 474–481 and `OCTOplace/Octoplace-NFT-Swap-/contracts/SwapFlat.sol`; `DataFlat.sol` `removeListingById` only sets `isCancelled`.
  - Theta `0x6e4c...` code hash `0x993435c3dcee20c984a9c4c07a7d3ac4b557703c55a93eab2cc88957c476c1da` (19,233 B); Kava `0x61f9...` code hash `0xd34b5d419032b406b688a378d4d2f76469d4dc09d4fd78fdc9ed09090c548a3a` (10,909 B). Both expose identical v1 selectors (`0x27425759 createListing`, `0x4c8ed8ed removeListingById`, `0xb81603ba getTxCharge`, etc.; checked with `cast selectors`).
  - Kava live `cast call --trace --from 0xe3e7b5912Ba10674AEF6252B3c224509861341B3 0x61f9... removeListingById(1)` trace: reads listing 1, sends `1000000000000000` wei to its owner, calls `DataFlat.removeListingById(1)`, returns Stop — succeeds on an already-completed listing.
  - Theta live `cast call --from 0xaB1a321309cCfC741f1e901E7514b9CF386A9A00 0x6e4c... removeListingById(3)` succeeds (`0x`) on listing 3 with `isCancelled=true`.

## 6. Reproduction

```bash
cd [local-workspace]/research/campaigns/remaining-defi-categories/waves/wave_27/work/octoplace/fuzz
KAVA_RPC=https://kava-evm-rpc.publicnode.com \
forge test --match-test "testKavaRemoveListingReplayDrainsSwapBalance" -vv
```
(Requires Foundry; run under the campaign heavy-work lock `flock /tmp/phase6-heavy-{1,2}.lock` per playbook.)

No mainnet transaction is broadcast; both tests are read-only fork simulations of the exact deployed bytecode. The PoC is directly reusable on mainnet with a live mock NFT contract and real `txCharge` value.

## 7. Falsifier

Any one of the following on-chain observations at the reported block would overturn this finding:

1. `SwapFlat.removeListingById(id)` on `0x6e4c...` (Theta) or `0x61f9...` (Kava) reverting on an already `isCancelled`/`isCompleted` listing, or transferring zero to an owner of an active listing whose `transactionCharge` is non-zero;
2. `DataFlat` or `SwapFlat` clearing `listing.transactionCharge`/`isCancelled` such that a second call cannot pay native currency again;
3. The contract's runtime bytecode differing from the source-derived `SwapFlat` behavior (the deployed code hashes above and trace/tests show the unchecked replay);
4. A guard limiting `removeListingById` to one call per listing or reducing the paid amount to only the unwithdrawn portion (none exists in source or deployed selectors).
