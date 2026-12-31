# PandaLand — Public-seed forged `withdraw` proof mints unlimited PDA (cap-bounded)

- **Campaign / wave:** remaining-defi-categories, Wave 43, Agent 02
- **Target:** PandaLand (slug `pandaland`, queue rank 2102)
- **Category / track:** Gaming / `nft-gaming`
- **Chain:** SmartBCH (chain id 10000)
- **Verdict / confidence:** EXTRACTABLE / HIGH
- **Reported:** 2026-12-28
- **No EX number assigned** (parent assigns campaign EX IDs from EX-01)

## 1. Summary

PandaLand's reward withdrawal portal
`0x549031e9bf4d7815da3b308bb0b6c47d57772ba4` is an authorized minter
(`authAddress`) on the PandaToken PDA contract
`0x288B6Ca2eFCF39C9B68052B0088A0cB3f3D3B5f2`. Its public
`withdraw(address _to, uint256 _tokenId, uint256 _supportEther, bytes32
_eventHash)` accepts a caller-supplied `_eventHash` that is only checked
against `keccak256(abi.encode(_tokenId, _to, seed, _supportEther))`, where
`seed` is stored in **public storage slot 5** (`180303` at the pinned block).
The `getSeed()` getter is `onlyOwner`, but `eth_getStorageAt(game, 5)` is
readable by anyone. There is no signature, signer address, nonce, or private
secret. Any unprivileged caller can choose a fresh `_tokenId > seed`, pick an
arbitrary `_supportEther` amount, compute the matching hash, and call
`withdraw`; the function marks `[caller][tokenId - seed]` and calls
`PandaToken.authMint(caller, amount)` plus
`PandaToken.authMint(fund, amount / 9)`.

At SmartBCH block `24,652,136` (block hash
`0xe878bc8d7747766afe256480f9881e80d0b3e982a2700c186c68eaab78303951`), PDA
totalSupply is `16,546,847.505879205539125960` with `maxSupply =
50,550,000`, leaving capacity `34,003,152.494120794460874040` PDA. Calling
`withdraw(attacker, 180304, 30602837.244708715014786636, forgedHash)` mints
`30,602,837.244708715014786636` PDA to the attacker and
`3,400,315.249412079446087404` PDA to the fund address, hitting maxSupply
exactly. The attacker can swap the minted PDA on the MISTswap PDA/WBCH pair
`0xa993067343719c4e43de972f3f86513478cbb3cd` for `1.970169961334560179
WBCH` (~$356.84 at BCH $181.12), with negligible SmartBCH gas.

## 2. Addresses / deployment

| Role | Address | Notes |
|---|---|---|
| PandaToken (PDA) | `0x288B6Ca2eFCF39C9B68052B0088A0C3f3D3B5f2` | ERC-20-like authority-minting token; 18 dec; maxSupply 50.55M; owner 0x9da0...; auth list includes game, hunt, MasterChef |
| Reward withdraw portal (vulnerable) | `0x549031e9bf4d7815da3b308bb0b6c47d57772ba4` | owner 0x9da0...; slot5 seed=180303; slot6 fund=`0x852c...`; slot7 PDA; slot8 last hash; deployer 0x9da0 nonce 28 |
| Fund address | `0x852cedffd2c66c07e454c2baa184340e3b19c9b5` | receives `amount / 9` PDA minted per withdraw |
| Panda Force Point (PFP) | `0x9e4cfad04ab4e59046aba857204cba33e46a2325` | second token (reward token, owner 0xdace...); 15.35M supply |
| PandaNFT (PDT) | `0x4c9dc38d032758cf5c81211cba53a90d27d08442` | ERC-721, totalSupply 3033; owner `0x9b42...` |
| HUNT game | `0x61d7ef19a814df495b264fd2a27892f1d2c2119f` | owner 0x52ef...; auth minter on PDA; secondary weak-randomness issue |
| MasterChef | `0x1682051ad5bb1933d5446fa6d4d9ad878df95f21` | owner 0xdace...; 1 pool (PDA/WBCH MLP); reward token PFP; PDA auth minter |
| TokenLocker | `0x7f2cfb37dfc425c153479b0c5e4c4471a4aadf49` | owner 0xdace...; holds 2,132,706 PDA + 8,978,401.255 PFP; withdrawals gated |
| External MISTswap pair | `0xa993067343719c4e43de972f3f86513478cbb3cd` | reserves PDA 12,369,724.119698593 / WBCH 2.7689125767969993; exit venue |
| WBCH | `0x3743ec0673453e5009310c727ba4eaf7b3a1cc04` | wrapped BCH, 18 dec |

## 3. Bug and path

From the verified decompilation/storage of `0x549031...`:

- `slot 5` (`seed`) = `180303` (public state; `getSeed()` onlyOwner does not
  hide storage).
- `withdraw(_to, _tokenId, _supportEther, _eventHash)`:
  - requires `_to == msg.sender`;
  - requires `_tokenId > seed`;
  - requires `claimed[msg.sender][_tokenId - seed] == false`;
  - computes `random = sha3(_tokenId, _to, seed, _supportEther)` (Solidity
    `keccak256(abi.encode(...))`, verified against historical successful
    Withdraw tx `0xdf24feb0...` which had `eventHash
    0x3fa62fe8...` = keccak256(abi.encode(1672223354, 0x6649..., 180303,
    378e18)));
  - requires `random == _eventHash`;
  - sets `claimed[caller][_tokenId - seed] = true`;
  - calls `PandaToken.authMint(caller, _supportEther)` then
    `PandaToken.authMint(fund, _supportEther / 9)`;
  - increments internal balances and emits `Withdraw`.

`PandaToken.authMint` checks that `msg.sender` is in the token auth list
(`[0x61d7..., 0x0, 0x0, 0x1682..., 0x549031...]`) and
`totalSupply + amount <= maxSupply`; `0x549031...` is in that list. Thus the
only thing protecting the mint is the eventHash, whose secret input (`seed`)
is world-readable.

Path:

1. Read `seed = eth_getStorageAt(0x549031..., slot 5) = 180303`.
2. Choose fresh `tokenId = 180304` and `amount = (maxSupply - totalSupply) *
   9 / 10 = 30602837.244708715014786636e18` so that `amount +
   floor(amount/9) <= capacity`.
3. Compute `eventHash = keccak256(abi.encode(tokenId, attacker, seed,
   amount))`.
4. Call `withdraw(attacker, tokenId, amount, eventHash)` from attacker EOA
   (no value/fee required).
5. `PandaToken.authMint` mints `amount` PDA to attacker and `amount / 9` PDA
   to fund address; totalSupply reaches maxSupply `50,550,000e18`.
6. Swap minted PDA on MISTswap pair `0xa993...` (token0=PDA, token1=WBCH) to
   realize WBCH value.

A fresh `tokenId` gives a fresh `claimed` slot, so the attack can be repeated
for multiple amounts/tokenIds until maxSupply is exhausted; the single call
above consumes the entire remaining capacity at once.

## 4. Before / after state (pinned SmartBCH block 24,652,136)

| Item | Before | After forged withdraw + swap |
|---|---:|---:|
| PDA totalSupply | 16,546,847.505879205539125960 (`16546847505879205539125960`) | 50,550,000.000000000000000000 (`50550000000000000000000000`, maxSupply) |
| PDA maxSupply | 50,550,000 (`50550000000000000000000000`) | same |
| Attacker PDA balance | 0 | 30,602,837.244708715014786636 (`30602837244708715014786636`) |
| Fund PDA balance | baseline | +3,400,315.249412079446087404 (`3400315249412079446087404`) |
| PDA/WBCH pair PDA reserve | 12,369,724.119698593901564247 | 42,972,561.364407308916350883 (after transfer) |
| PDA/WBCH pair WBCH reserve | 2.768912576796999368 | 0.798742615462439189 |
| Attacker WBCH | 0 | 1.970169961334560179 (`1970169961334560179`) |
| Game seed slot5 | 180303 | unchanged |
| claimed[attacker][0] | false | true |

## 5. Economics

- Attacker mints `30,602,837.244708715014786636 PDA` at zero capital cost
  (only SmartBCH gas; smartbch.greyh.at gas cost negligible, <$0.01).
- Swap on MISTswap pair `0xa993...` with 0.3% fee: `ω = 30,602,837.2447 *
  997`, `out = 2.768912576797 * ω / (12,369,724.1197 * 1000 + ω) =
  1.970169961334560179 WBCH`.
- BCH price at audit (DefiLlama `coingecko:bitcoin-cash` 2026-12-28):
  `$181.12161625` → gross output **~$356.84**.
- Net: **~$356.8 positive**, no capital requirement, no slippage beyond AMM
  price impact (reserve-aware exact output computed); pair has liquidity and
  is live. A second small pair `0x37902...` (PDA/HOLY reserves 27,764.816 PDA
  / 2,284.358 HOLY) provides additional illiquid exit optionality.
- The attack also dilutes all PDA holders and unbacked supply reaches maxSupply;
  locked PDA in TokenLocker (2,132,706) and LP reserves are directly affected.

## 6. Proof of concept

- Harness source:
  `research/campaigns/remaining-defi-categories/waves/wave_43/work/pandaland/fuzz/test/PandaLandForgedWithdraw.t.sol`
- Run log: `.../work/pandaland/evidence/forge_test.log`
- Pinned fork: SmartBCH block `24,652,136` via `https://smartbch.greyh.at`
- Command:
  `cd .../work/pandaland/fuzz && forge test --match-test "test_" -vv`
- Result: 4/4 pass:
  - `test_seed_is_public_storage` — slot5 seed = 180303 readable by `vm.load`.
  - `test_forged_withdraw_mints_PDA` — unprivileged attacker call succeeds;
    PDA balance increase equals 30,602,837.2447 PDA; totalSupply hits maxSupply.
  - `test_forged_mint_swaps_to_WBCH` — minted PDA swapped for
    `1.970169961334560179 WBCH` (>1.9 WBCH assertion passes).
  - `test_wrong_hash_reverts` — zero eventHash reverts.
- Direct RPC verification (no state change): `eth_call` from
  `0x1111111111111111111111111111111111111111` to `0x549031...` with
  `tokenId=180304`, `amount=1e18`, matching `keccak256(abi.encode(...))`
  returns success (`0x`), `eth_estimateGas` `0x286f8` (~165,624 gas); wrong
  hash reverts.
- State evidence: `.../work/pandaland/evidence/state_pinned.json`.

## 7. Additional observation (same protocol, secondary)

The HUNT game contract `0x61d7ef19a814df495b264fd2a27892f1d2c2119f` (owner
`0x52ef...`, auth minter on PDA) exposes `hunt` selector `0xad8c21e0` with
caller-supplied `param4`/`param5`; its win check is
`sha3(block.timestamp + block.difficulty + counter) % param4 + param5 <
param4`. Calling with `param5 = 0` makes the condition
`hash % param4 < param4` always true for any `param4 > 0`, subject to owning
the three PandaNFT token IDs passed to `ownerOf` and the per-token cooldown.
This is a secondary user-controlled-randomness/prize bug (requires 3 PandaNFTs); it is not needed for the main exploit above.

## 8. Risks and remediation

- **Risk:** Any external EOA can mint up to maxSupply-remaining PDA at zero
  cost, draining the PDA/WBCH liquidity (~$357), diluting holders, and
  leaving the token supply unbacked; the game contract remains an auth minter
  with public proof seed indefinitely.
- **Fix:** Do not rely on a stored/on-chain "secret" seed. Verify a
  server-side EIP-712/ECDSA signature over `(chainId, verifyingContract,
  tokenId, recipient, amount, nonce, deadline)` from a dedicated signer;
  bind nonce/replay per signer; or publish a commit hash of a salted proof
  that cannot be reconstructed from storage. Remove/rotate the game auth
  address on PandaToken (owner `0x9da0...`), pause/unpause controls, and
  migrate locked rewards. For HUNT, use a commit-reveal/VRF or
  server-signed outcome and remove caller-supplied probability parameters.

## 9. Falsifier

Overturned if at pinned block 24,652,136 (or current) slot 5 of `0x549031...`
is not readable / does not equal 180303, or `0x549031...` is absent from
PandaToken's authAddress list, or `withdraw` reverts for an arbitrary fresh
attacker/tokenId/forged hash, or maxSupply has no remaining capacity. All are
disproved by `eth_call`/fork tests above.

## 10. Skills record

- **nemesis-auditor:** Iterative Feynman/State loop identified that the game
  treats `seed` as a secret (owner-only getter) while EVM storage is public;
  cross-feed between reward contract storage (slot5) and token auth list
  (PDA auth includes `0x549031...`) produced the end-to-end exploit.
- **state-inconsistency-auditor:** Coupled pair `seed` ↔ `eventHash`
  (`keccak256(tokenId,to,seed,supportEther)`) and `authAddress` role held by
  the game contract; missing signature/nonce binding means any fresh
  `tokenId` passes; checked `claimed` mapping and auth list to confirm no
  hidden guard.
- **feynman-auditor:** Asked why `getSeed()` is onlyOwner if storage is public;
  traced `withdraw` argument ordering/replay, confirmed no role check outside
  requested recipient; verified via fork PoC including full swap to WBCH.
