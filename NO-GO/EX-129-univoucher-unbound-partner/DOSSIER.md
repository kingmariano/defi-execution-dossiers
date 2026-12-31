# UniVoucher — unbound `partner` allows mempool front-runner to take 1% of any redemption

**Slug:** `univoucher` (queue rank 1022, wave 21 agent 11)
**Track:** payments-fintech (Payments)
**Verdict:** EXTRACTABLE — confidence HIGH
**Chains:** Ethereum (1), BSC (56), Base (8453), Polygon (137), Arbitrum (42161), Optimism (10), Avalanche (43114)

## Addresses and code

- Single verified contract on every supported chain: **`0x51553818203e38ce0E78e4dA05C07ac779ec5b58`**
- Runtime bytecode: 14,448 bytes; SHA-256 `0x720d5a2f0e9b9a38684dbd8a7977ae32a3694e11ef9ebe58b36f30fd8a7e3ec8` on all 7 chains (constructor `chainPrefix` differs 01–07, storage only).
- Deployed by EOA `0x0898B609C1AEFF4dd53F0548d42780Fb297534A1` at nonce 0 on each chain; Sourcify v2 `exact_match` (creation + runtime) for all 7 chain/address pairs; no proxy, factory or child contracts. Full discovery: `research/campaigns/remaining-defi-categories/addresses/univoucher.json`.
- Verified source: `src_eth/contracts/UniVoucher.sol` / `https://sourcify.dev/server/v2/contract/8453/0x51553818203e38ce0E78e4dA05C07ac779ec5b58` (`redeemCard`, lines 227–292 in source).

## Bug (unbound signing parameter / front-running)

`redeemCard(string cardId, address payable to, bytes signature, address payable partner)` verifies only:

```solidity
bytes32 messageHash = keccak256(abi.encodePacked("Redeem card:", cardId, "to:", to));
address signer = ethSignedMessageHash.recover(signature);
require(signer == slotId, "Invalid signature");   // slotId = cardToSlot[cardId]
```

The `partner` argument is **not included in the signed message** and is completely attacker-chosen at call time. On any public redemption transaction, the `signature` is visible in calldata/mempool. A third party copies `cardId`, `to`, and `signature`, sets `partner = attacker`, and submits `redeemCard` first:

```solidity
uint256 partnerAmount = (partner != address(0)) ?
    (slotCopy.tokenAmount / 100 > 0 ? slotCopy.tokenAmount / 100 : 1) : 0;
// pays partnerAmount to partner; pays tokenAmount - partnerAmount to signed `to`
```

Effects:

- Attacker receives `floor(tokenAmount / 100)` (1% of the card) for ETH cards, or `1 wei` when `tokenAmount < 100`; exact ERC-20 equivalent for token cards (`USDC`/`USDT`/any ERC-20).
- The legitimate `to` receives only `99%` instead of `100%`.
- The victim's original redemption transaction then reverts with `"Card already redeemed or cancelled"` because the slot was set `active=false` by the front-running call.
- The attacker needs no key, secret, role, capital or flash loan: only visibility of a pending redemption and the ability to pay gas.

The redeem event even records the front-runner as `partner` (`CardRedeemed(..., partner, ...)`), so the loss is visible on-chain.

## Proof of concept (deployed bytecode on Base fork)

Harness: `research/campaigns/remaining-defi-categories/waves/wave_21/work/univoucher/fuzz/test/UniVoucherPartnerFrontrun.t.sol`
Run log: `.../work/univoucher/evidence/fuzz_partner_frontrun.log`

- Fork: Base mainnet block **74293660**; calls the deployed contract directly (no reimplementation).
- Deterministic test `test_partnerFrontrunStealsOnePercent()`:
  - victim deposits **10 ETH** card (+1% fee 0.1 ETH), `cardId = 1022828`;
  - victim signs only `("Redeem card:", cardId, "to:", 0xBEEF)`;
  - attacker front-runs with `partner = 0xA11CE`:
    - `attackerPartnerGainWei = 100000000000000000` (**0.1 ETH = 1%**)
    - `victimToGainWei = 9900000000000000000` (**9.9 ETH = 99%**)
  - victim's intended `redeemCard(..., partner=0)` call reverts afterwards.
- Fuzz test `testFuzz_partnerSkimAmount(uint256)` 256 runs: `attackerGain == amount/100 > 0` for every fuzzed amount (100 wei..1000 ETH), pass.
- Result: `2 passed; 0 failed` (see log). `EXIT=0`.

## Economics and trigger

- **Net attacker profit** = `floor(A/100) − gas` where `A` is the pending card amount (for `A < 100` units, `1 − gas`).
- No capital lock, no flash loan, no slippage/bridge; only timing (`mempool -> front-run`) and gas.
- Base/BSC/Polygon/Arbitrum/Optimism gas is negligible relative to 1% of any meaningful card. On Base at the observed state the contract holds **158.55 USDC** (plus 0.286 USDT); Polygon holds 25.31 USDT0 + 0.85 USDC; Ethereum 1.095 USDC + 0.19 USDT + 0.00282 ETH. A single large card redemption can yield 1% of that card, e.g. a $100 USDC card yields ~$1.00, a 10 ETH card at the fork yields 0.1 ETH.
- Trigger: any user calling `redeemCard` with a valid signature through a public mempool/relayer; attacker copies the signature and changes only `partner`. Not exploitable if the victim submits privately/builder-protected and the transaction is included without exposure; no special role is needed.

## Why the other paths were not counted

- `to` is signed, so recipient substitution itself is prevented; only `partner` (unbound) is skimmable, capped at 1% (or 1 wei min).
- Fee-on-transfer token accounting (`depositERC20` does not measure received amount) can make the contract insolvent for a fee-on-transfer token but gives the depositor a net loss equal to the 1% contract fee (paid `amount+fee`, recovers only `amount` on cancel); not attacker-profitable without separately holding/monetizing the bad debt. USDC/USDT held are standard.
- Owner-only `withdrawFees`, `setFeePercentage`, `Ownable` transfers, and the 5-year abandoned-card owner cancel are privileged/admin paths and are excluded by the verdict rules.

## Suggested fix

Bind `partner` in the signed digest, e.g.:

```solidity
bytes32 messageHash = keccak256(abi.encodePacked("Redeem card:", cardId, "to:", to, "partner:", partner));
```

(or force `partner == address(0)` / a contract-allowlisted partner set). Re-deploy on all seven chains since the address is a plain immutable singleton.

## Reproduction

```bash
cd research/campaigns/remaining-defi-categories/waves/wave_21/work/univoucher/fuzz
BASE_RPC=https://base.gateway.tenderly.co forge test --match-contract UniVoucherPartnerFrontrunTest -vvv
```

Artifacts: `work/univoucher/evidence/fuzz_partner_frontrun.log`, `work/univoucher/fuzz/test/UniVoucherPartnerFrontrun.t.sol`, `work/univoucher/raw/` (Sourcify source/docs/ABIs).
