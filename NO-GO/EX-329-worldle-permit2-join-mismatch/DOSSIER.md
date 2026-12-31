# Worldle — Permit2 `joinWithPermit` amount/token mismatch drains Royale escrow

**Slug:** `worldle` · **Queue rank:** 2154 · **Wave:** 44 · **Agent:** 3
**Track:** `nft-gaming` (Gaming) · **Chain:** World Chain (chain id 480)
**Verdict:** `EXTRACTABLE` · **Confidence:** `HIGH`
**Pinned block:** `39560320` (`0x25ba480`, hash `0x196a5a138649d3bff1507b809168de304ce60e328680b4f72adb6734115c5ded`, ts `1798456279`, baseFee `500000` wei)

## Protocol and live addresses

Worldle is the on-chain word-game mini app formerly shown as WLDLE Today (`maketh-labs`). Its World Chain contracts were recovered from Etherscan V2 (chain 480), the DefiLlama `fees/worldle` adapter, the `maketh-labs/wldle-subgraph` and `wldle-api` repositories, and the archived frontend bundle (`worldletoday.com/assets/index-CrM9MEj9.js`, Wayback 2025-06-23):

- **Royale** (current N-player duel escrow / battleroyale, `src/Royale.sol`, Solidity 0.8.28): `0x03D6ec933E452283a0CaC468F487F327d1baE9ba` — code 9,668 B, keccak256 `0xd867251b554680ee0940e0ca5420989e7814ffcd11854890f9728e4d4c0071d1`; constructor arg Permit2 = `0x000000000022D473030F116dDEE9F6B43aC78BA3`; source verified on Etherscan V2.
- **Duel** (legacy 2-player escrow with the same flawed Permit2 integration): `0xDD7F09089ECA6759232c0C088326Dc2cBC04971F` — code 10,122 B, keccak256 `0xafa2de75ff78c819c44db9a292ce922fde7b405c6c2aebdc70c3b92130a1384c`; constructor Permit2 = same; source verified.
- **Daily** (WorldID daily DLY claim): `0xae4456BDED0a265dc6EF5832132F2117f18C47BD` — code 3,467 B; holds 985,342,565 DLY.
- **DLY** ERC20 token (Worldle/DLY): `0x10A115DBC188B5217Cf914FDfa1B39104f203868` — code 6,997 B, supply 1,000,000,000 DLY.
- Third-party only: WLD `0x2cFc85d8E48F8EAB294be644d9E25C3030863003` (OptimismMintableERC20), Permit2 `0x000000000022D473030F116dDEE9F6B43aC78BA3`, WorldID router `0x17b354dd2595411ff79041f930e491a4df39a278`, Uniswap v4 PoolManager `0xb1860D529182ac3BC1F51Fa2ABd56662b7D13f33`.
- Deployer EOA: `0xbdf4dab6e1eb99cfc1472d953a6394495ce22a2d` (created Duel at block 12862541 tx `0xbeeb4b...`, Daily + DLY at block 12862613 tx `0xae31ac...` / `0xbe9629...`, Royale at block 13435322 tx `0xa7ffb3...`). Off-chain resolvers (EOAs, code 0 at pinned block): EN `0x38Ce1e9845795cdA4e6C3373d3d458FaE11A17F3`, ES `0xF26Eb487F1E108272346CBCEED0e30e18E4d88ce`, ID `0xD8a59935ef87E0482ADf1104C076811a4C90c0c0`, default `0x9d17c08eA82Fe8e88D1727623CFec77b29aDD1Cf`.

Pinned balances at block 39560320: Royale holds **7.0 WLD** (`7e18` wei) and **156.0 DLY** (`156e18`); Duel holds 0 WLD / 0 DLY; Daily holds 985,342,565 DLY; DLY totalSupply = 1e27. WLD/USD at report time $0.238903; DLY/USD ~$0.00000118 (Uniswap World Chain pair `0xC526100DCBDd719bD9ef93FD5af753335F5D4F3A`, liquidity effectively zero).

## Bug

`Royale.joinWithPermit` (and `Duel.joinWithPermit`) delegates the stake pull to Permit2's SignatureTransfer, but then calls its internal `_join` with values **supplied by the caller**, not with what Permit2 actually transferred:

```solidity
// Royale.sol
function joinWithPermit(address resolver, address token, uint128 capacity,
    PermitTransferFrom calldata permit,
    SignatureTransferDetails calldata transferDetails,
    bytes calldata signature) public nonReentrant returns (bytes32) {
    permit2.permitTransferFrom(permit, transferDetails, msg.sender, signature);
    return _join(resolver, token, permit.permitted.amount, capacity);
}
```

Permit2's `SignatureTransfer.permitTransferFrom` verifies the owner's signature over `(permitted token, permitted amount, spender, nonce, deadline)` and then transfers only `transferDetails.requestedAmount` of `permit.permitted.token` to `transferDetails.to`. It does **not** require `transferDetails.requestedAmount == permit.permitted.amount`, nor does it require `transferDetails.to == address(this)`. Royale ignores both `transferDetails.requestedAmount` and `permit.permitted.token`, uses its own caller-supplied `token` parameter and the maximum signed `permit.permitted.amount`, and has no balance-delta check.

Consequences:

1. Attacker signs a Permit2 `PermitTransferFrom` with `permitted = {token: DLY, amount: 7e18}` (or any token they hold/approve; even 0 units works with `requestedAmount=0`), but sets `transferDetails.requestedAmount = 0` and `to = attacker`. No value (or 0 wei) moves to Royale.
2. Attacker calls `Royale.joinWithPermit(attacker, WLD, 2, permit, {to: attacker, requestedAmount: 0}, sig)`. `_join` creates a Royale game with `token = WLD`, `amount = 7e18`, `capacity = 2`, `players = 1`, `resolver = attacker`.
3. Because `resolve` allows settling any non-full game that is the **oldest open game** for its lobby (`players < capacity`), a single attacker player is enough. The attacker is also the game resolver, so they sign `(gameId, [attacker], [7e18])` themselves and call `resolve`.
4. `resolve` checks `totalPayout <= game.amount * game.players = 7e18`, verifies `ecrecover(signature) == game.resolver` (attacker), marks settled, and transfers `7e18` WLD from Royale's pooled balance to the attacker. Nothing was paid in. The same path drains the 156 DLY balance.

The same bug exists in `Duel.joinWithPermit`: it calls `permit2.permitTransferFrom(...)` and then `_join(resolver, token, amount, fee)` with caller-supplied `token` and `amount`, so it records an unbacked game and can be resolved by an attacker-chosen resolver. Duel holds 0 at the pin, but any future deposit is immediately drainable.

## Before / after state (reproduced against deployed bytecode)

Fork: World Chain mainnet block 39560320 via `https://worldchain-mainnet.g.alchemy.com/public`.

| State | Before | After exploit tx |
|---|---|---|
| Attacker WLD | 0 | +7.0 WLD (`+7000000000000000000` wei) |
| Royale WLD | 7.0 WLD | 0 |
| Attacker DLY | 0 | +156.0 DLY (`+156000000000000000000` wei) |
| Royale DLY | 156.0 DLY | 0 |
| Duel (test) | 0 | accepts an unbacked 5 WLD game record (`duel_recorded_amount = 5000000000000000000`) |

PoC log (`work/worldle/evidence/poc_test_run.log` and CI run 52289888480):

```
[PASS] test_exploit_royale_drain_DLY() (gas: 429371)
  attacker_gain_wei: 156000000000000000000
  royale_remaining_wei: 0
[PASS] test_exploit_royale_drain_WLD() (gas: 434471)
  attacker_gain_wei: 7000000000000000000
  royale_remaining_wei: 0
[PASS] test_duel_joinWithPermit_records_unbacked_game() (gas: 243833)
  duel_recorded_amount: 5000000000000000000
[PASS] test_knownPositive_naive_vault_drained() (gas: 694773)
  known_positive_gain: 3000000000000000000
```

## Economics

- Extractable at pin: 7 WLD × $0.238903 = **$1.672321** + 156 DLY × $0.00000118 = **$0.000184** ≈ **$1.6725** (DLY is effectively illiquid: Uniswap pair liquidity ~$0).
- Gas: two calls (joinWithPermit + resolve), ~434,471 + 429,371 gas total for both tokens; World Chain gas price at pin `eth_gasPrice = 1,500,000 wei` (0.0015 gwei): 863,842 × 1.5e6 = 1.295e12 wei ≈ **0.0000013 ETH** plus L1 data fee; net positive even for the WLD drain alone. Attacker needs no WLD/DLY capital (requestedAmount = 0, no value transferred) and only a fresh Permit2 nonce (0).
- Repeatable after any future deposits into Royale/Duel. The attacker controls resolver and game creation, so there is no orderbook or victim interaction requirement.

## Secondary observation (non-realizable as USD extraction)

`Daily.claimDaily` calls `IWorldID(worldId).verifyProof(root, 1, hash(msg.sender), nullifierHash, externalNullifier, proof)` but never stores or checks `nullifierHash`. The `IWorldID` interface itself notes: *"Note that a double-signaling check is not included here, and should be carried by the caller."* Daily only gates on `lastClaimDay[msg.sender]`; the same WorldID identity can therefore generate proofs for different `msg.sender` signals (same `externalNullifier`, same nullifierHash) and claim 1–10 DLY per address per day from Daily's 985,342,565 DLY balance. This is a real missing double-signaling check, but DLY has effectively zero DEX liquidity/price ($0.00000118, ~$0 pool) so draining DLY is not economically realizable; it is recorded as a secondary observation, not the basis of the EXTRACTABLE verdict.

## PoC and reproduction

- Harness: `research/campaigns/remaining-defi-categories/waves/wave_44/work/worldle/fuzz/test/WorldleExploit.t.sol`
- Foundry config: `research/campaigns/remaining-defi-categories/waves/wave_44/work/worldle/fuzz/foundry.toml`
- Refresh run: `forge test --fork-url https://worldchain-mainnet.g.alchemy.com/public --fork-block-number 39560320 --match-path test/WorldleExploit.t.sol -vv`
- CI run: `52289888480` (job `poc`), artifacts in `work/worldle/ci-artifacts/run-52289888480/`; log `.../ci-run-poc.log`; local evidence `work/worldle/evidence/poc_test_run.log`.
- Equivalence: Foundry executes calls directly against World Chain forked state at block 39560320; deployed sources are verified on Etherscan V2 chain 480 (Royale `src/Royale.sol`, Duel `src/Duel.sol`), no model/reimplementation is used.

## Risks / assumptions

- The exploit requires `Permit2.permitTransferFrom` to accept `requestedAmount = 0`; confirmed on the pinned fork (Permit2 deployed at the canonical address on World Chain). If a future Permit2 upgrade rejects zero transfers, `requestedAmount = 1` wei of DLY (cost <$1e-10) or a tiny WLD amount achieves the same mismatch.
- Payout is capped by the deployed token balance in Royale/Duel; at pin that is 7 WLD + 156 DLY. The vulnerability also applies to any future escrow deposits.
- No admin privilege or signature from the off-chain resolver is needed: the attacker chooses `resolver = attacker` in the permissionless `join`/`joinWithPermit` parameters and signs the resolution itself.
- The off-chain backend (`wldle-api`) does validate `game.resolver == backend signer` for its own games, but on-chain `resolve` trusts `game.resolver` as recorded at join; an attacker-created game with attacker resolver bypasses the backend entirely.
