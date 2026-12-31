# Rainbow Token Launchpad — creator-fee hijack via unbound `creator` parameter and launch front-run

**Verdict:** EXTRACTABLE, confidence HIGH (deterministic deployed-code bug; live mainnet-fork PoC)
**Protocol:** Rainbow Token Launchpad (RainbowSuperTokenFactory)
**Category / track:** Launchpad / `prediction-launchpad`
**Primary chain (PoC):** Base (chain id 8453), fork block `76495655`
**Campaign:** remaining-defi-categories wave 50, agent 13, queue rank 2473
**Dossier slug:** `rainbow-token-launchpad-creatorfrontrun` (no EX number assigned)

## 1. Deployment and address summary

The historical Rainbow launchpad factory is deployed at the same address on 12 chains (Sourcify exact_match, 19,991-byte runtime):

| Chain | Chain ID | Factory | Creation evidence |
|---|---:|---|---|
| Ethereum | 1 | `0x48033c4a1c834AA1aEf91ef6FBfa8fD68fb54229` | Etherscan V2 block 22075808, tx `0x360a950299f81d8285fb5cab3399c05085e25d957be655336c8d5a932b8224b0`, creator `0xba1c8d3fe98893ee8001e92f95f81fbd75476fff` |
| Optimism | 10 | same | Sourcify exact_match |
| Arbitrum | 42161 | same | Etherscan V2 block 317078028, tx `0xdf36485c6ee74af5e4a3b49bf85ec119ae50550f3d10b4a29fcfcbd01dcd30e4` |
| Polygon | 137 | same | Etherscan V2 block 69211325, tx `0xc16f2506103c9155c4622cd63e6de3eb82760121811e4755a0b6784fd124fec1` |
| Base | 8453 | same | Blockscout block 27768575, tx `0x490b7e32e2df13f4f2f9b3e742902de1a7607b3f5fc21d9bec92bb5a4564ae1c` |
| BSC | 56 | same | Sourcify exact_match |
| Avalanche | 43114 | same | Sourcify exact_match |
| Blast | 81457 | same | Sourcify exact_match |
| Ink | 57073 | same | Sourcify exact_match |
| Berachain | 80094 | same | Etherscan V2 block 2518531, tx `0x542f7836657823a104ee2ba2f0857316e3788d86d72d1ccb039e32c2a81d133c` |
| Unichain | 130 | same | Etherscan V2 block 11578806, tx `0x1b884b034d14d02145a4e245f48ba71da240c81d0ffe74ee20ed76f636b1e643` |
| Zora | 7777777 | same | Sourcify exact_match |

- Deployer EOA: `0xba1c8d3fe98893ee8001e92f95f81fbd75476fff` (code `0x`; Base nonce 0 created factory, txlist 3 txs, no remaining role).
- Owner: Safe proxy `0xe4aeb08ccef4b9740289d752f3677c59d7536e65`, singleton `0xfb1bffc9d739b8d520daf37df666da4c687191ea`, threshold 1, 3 owner EOAs, no modules.
- Deployed source: Sourcify exact_match **V3** `RainbowSuperTokenFactory` (compiler 0.8.25), not the current GitHub main V4. Important: `launchFromOtherChain` has the `msg.sender == creator` guard; `launchRainbowSuperToken` does **not**.
- Factory defaults at Base fork block: `POOL_FEE=10000`, `TICK_SPACING=200`, `creatorLPFeeBps=5000` (50% of LP fees), `protocolBaseBps=500`, `creatorBaseBps=50`, `airdropBps=50`, `hasAirdrop=false` for no-merkle launches. Factory Base WETH balance `377261526983912417` wei (0.377 WETH). Other chains also hold nonzero pair-token balances (approx: Ethereum ~0.1277 WETH, Polygon ~7.6 WETH, BSC ~0.6679 WBNB).
- Third-party note: current DefiLlama fee adapter traces Liquid Protocol factory `0x04F1a284168743759BE6554f607a10CEBdB77760` on Base. That is a separate team's factory (owner `0x872c56...`, fee recipient `0x9389da...`) used by rainbow.me later; it is **not** the historical RainbowSuperTokenFactory and is excluded from this finding.

### Lineage
- Factory creates `RainbowSuperToken` tokens using `CREATE2` salt `keccak256(abi.encode(creator, salt))`, then creates a Uniswap V3 pool `newToken/WETH` fee 10000 and mints a locked LP NFT to itself via the position manager.
- Blockscout launch-log first page (capped at 1000 rows) shows 1000 unique RainbowSuperToken tokens and 597 unique creators in blocks 27771557–27917656 on Base. Example token `0x0d12e1cbfebc1c3ab23196c55f6c687e7405d59f` (Base), runtime 4881 bytes, code hash `0x5716b62cde6c69c961c68f9f9c0fb34e66aee7216a36bb3dde04441f451cbfef`, totalSupply `1e27`.
- Base factory runtime code hash `0x27d7da3e3bb7aa7bc2e6b86adfcaa8c6517b1cbbf40e6f3bb7ecd7f69f6e0a8b`, size 19,991 bytes.

## 2. Bug

In `RainbowSuperTokenFactory.launchRainbowSuperToken` (exact deployed source, `work/rainbow-token-launchpad/src/RainbowSuperTokenFactory.sol`):

- Lines 356–361: token URI and `CREATE2` salt use the **caller-supplied `creator`** parameter:
  ```solidity
  string memory tokenURI = string(toHexString(keccak256(abi.encode(creator, salt, name, symbol, merkleroot, supply)), 32));
  newToken = new RainbowSuperToken{ salt: keccak256(abi.encode(creator, salt)) }(...);
  ```
- Line 369: creator allocation is minted to **`creator`**, not `msg.sender`:
  ```solidity
  newToken.mint(creator, creatorAmount);
  ```
- Lines 375–384: fee configuration stores **`msg.sender`** as the fee owner:
  ```solidity
  FeeConfig memory config = FeeConfig({
      creatorLPFeeBps: defaultFeeConfig.creatorLPFeeBps,
      ...
      creator: msg.sender
  });
  tokenFeeConfig[address(newToken)] = config;
  ```
- No `require(creator == msg.sender)` (nor equivalent) exists. By contrast, `launchFromOtherChain` explicitly checks `if (msg.sender != creator) revert Unauthorized();` at line 457.
- `claimCreatorFees` at line 539 checks `if (msg.sender != tokenFeeConfig[token].creator) revert Unauthorized();` and pays the caller-selected recipient the accumulated creator share.

Because the CREATE2 salt is derived only from `(creator, salt)`, the token address is identical whether the caller is the victim or an attacker passing the same `creator` and `salt`.

### Attack sequence (front-run)
1. Victim prepares `launchRainbowSuperToken(name, symbol, merkleroot, supply, initialTick, salt, creator=victim)` where `salt` yields `predictedToken < WETH` (the factory requires `address(newToken) < address(defaultPairToken)`; normal frontend chooses salt off-chain via `predictTokenAddress`).
2. Attacker observes the pending calldata (Base sequencer feed / mempool / public launch intent) and submits the **same parameters** first, with `msg.sender = attacker` and `creator = victim`.
3. Factory deploys the token at the expected CREATE2 address, mints the creator allocation to `victim`, but sets `tokenFeeConfig[token].creator = attacker`.
4. Victim's original transaction reverts on CREATE2 address collision (`IncorrectSalt` / deployment failure), wasting gas and losing the intended token launch.
5. After trading volume in the pool, anyone calls `collectFees(token)` (permissionless) which collects Uniswap V3 fees and credits 50% to `creatorUnclaimedFees[tokenId]`, 50% to `protocolUnclaimedFees`. Attacker (now the fee creator) calls `claimCreatorFees(token, attacker)` and receives the 50% creator share in WETH/token, permanently.

## 3. Before/after state (Base fork, block 76495655)

PoC parameters: victim `0xB0B`, attacker `0xA11CE`, trader `0xCAFE`, name "Hijack Test", symbol "HIJ", supply `1_000_000_000e18` (1e27 wei), `initialTick = -160000` (multiple of 200), `merkleroot = 0`, salt found at `bytes32(0)`.. search such that token address `< WETH`.

| State | Before | After attacker front-run |
|---|---|---|
| Token deployed at predicted CREATE2 address | none | `token` deployed at `predictTokenAddress(victim, ..., salt)` |
| `tokenFeeConfig[token].creator` | unset | `attacker` (`0xA11CE`) |
| Victim token allocation | 0 | `1e25` (1% of supply; creatorBase 50 + airdrop 50 applied to creator) |
| Attacker token allocation | 0 | `0` |
| LP supply / position | none | `9.4e26` minted as LP to factory-owned NPM position |
| Protocol token allocation | 0 | `5e25` minted to `overTheRainbowPot` |
| Victim original launch tx | pending | reverts (CREATE2 collision) |
| Trader swap | 0 | 2 ETH WETH -> token via SwapRouter (fee 10000) |
| Total LP fee on 2 ETH swap | 0 | ~0.02 ETH |
| Creator share (50%) | 0 | `9,999,999,999,999,999` wei WETH paid to attacker after `collectFees` + `claimCreatorFees` |
| Protocol share (50%) | 0 | ~0.01 WETH claimable only by owner Safe |
| Attacker WETH delta | 0 | **+9999999999999999 wei WETH** |

`attacker_token_fee` in PoC is 0 because the trader bought tokens with WETH (WETH-side LP fee); if trading direction paid token-side fees, attacker would also capture 50% of token-denominated fees.

## 4. Economics

- Fee split: `creatorLPFeeBps = 5000`, so attacker owns 50% of all future LP fees on the token. For every 2 ETH of trading volume, creator share ≈ 0.01 WETH (at pool fee 1%: 0.02 WETH LP fee × 50%). At ETH = $2,500–$3,000, that is ~$25–$30 per 2 ETH volume; scales linearly with all future volume and is perpetual.
- Attacker cost: Base gas to submit launch (~4.56M gas observed for factory creation-style tx, front-run launch similar or less), plus `collectFees` and `claimCreatorFees` calls. On Base L2 these are typically well under $1; no capital is needed for LP because initial LP uses minted token supply only, and initial pair token amount is 0 (`amount1Desired: 0`).
- Attacker's initial buy is not required; they can simply wait for any later trader volume. Alternatively `launchRainbowSuperTokenAndBuy` front-run could also route the attacker's buy recipient to `creator` (victim) while fee owner is attacker; the no-buy path is simplest and used in PoC.
- Net: positive for any token that attracts more than a few dollars of trading volume after launch. Primary gate is liveness/ordering (victim must launch); no flash loan, no oracle, no slippage dependency.

## 5. PoC and reproduction

- Test file: `research/campaigns/remaining-defi-categories/waves/wave_50/work/rainbow-token-launchpad/fuzz/test/RainbowFork.t.sol`
- Test name: `test_poc_creatorHijackFrontrun`
- Evidence log: `research/campaigns/remaining-defi-categories/waves/wave_50/work/rainbow-token-launchpad/fuzz/evidence/poc_frontrun.log`
- Pinned fork block: Base `76495655`
- Reproduce:
  ```bash
  cd research/campaigns/remaining-defi-categories/waves/wave_50/work/rainbow-token-launchpad/fuzz
  BASE_RPC_URL=https://base-rpc.publicnode.com \
    forge test --match-test test_poc_creatorHijackFrontrun -vvv
  ```
- Expected output:
  ```
  [PASS] test_poc_creatorHijackFrontrun() (gas: 46889380)
  Logs:
    attacker_weth_fee: 9999999999999999
    attacker_token_fee: 0
  ```
- Equivalence: fork executes the deployed Base factory at block 76495655; factory source is Sourcify v2 `exact_match` (compiled source matches deployed runtime; 19,991 bytes; Base runtime code hash recorded in addresses JSON). The test imports the exact deployed V3 source (`src/RainbowSuperTokenFactory.sol`, `src/RainbowSuperToken.sol`) fetched from Sourcify, not current GitHub V4.

## 6. Risks, constraints and notes

- **Front-running gate:** requires copying/observing a victim's pending launch parameters (`creator` and `salt` are calldata). On Base, pending transaction visibility depends on sequencer orderflow; attachments can also watch public launch intents/social announcements or front-run any launch after params are broadcast. If a launch uses fully private orderflow that hides calldata until inclusion, direct front-run is not possible, but the contract still lacks creator binding and fee ownership is trivially claimable by whoever calls launch with a chosen creator.
- **Victim impact:** victim loses the intended token address and launch transaction (reverts), plus all future creator fee share (50% of LP fees). Victim still receives the creator token allocation if the attacker's front-run succeeds, so the attacker does not steal the victim's initial token allocation; the stolen asset is the fee-owner entitlement and token address control.
- **No admin path needed:** attacker is ordinary unprivileged EOA; owner Safe is 1-of-3 but irrelevant.
- **Multi-chain:** same deployed V3 bytecode/address on all 12 chains means the same omission exists wherever `launchRainbowSuperToken` is live. PoC was run on Base because it has active usage and non-trivial factory WETH fees; other chains have the same code path.
- **Other proceeds:** factory holds `377261526983912417` wei WETH on Base at pin; attacker cannot directly sweep protocol unclaimed fees (`claimProtocolFees` onlyOwner), only creator-designated share of tokens they hijack. The PoC demonstrates fee generation with a third-party trader swap, not theft of existing factory balance.
- **Read-only compliance:** no mainnet transactions, private keys, or broadcasts were used; fork simulation only.

## 7. Fix guidance (not applied to live code)

Add caller binding in `launchRainbowSuperToken` (as already done in `launchFromOtherChain`):
```solidity
if (msg.sender != creator) revert Unauthorized();
```
or remove the `creator` parameter and use `msg.sender` consistently for salt/allocation/fee config. Note that simply requiring `creator == msg.sender` prevents third-party front-run; if the protocol intends a relayer/meta-tx, the relayer must carry a victim signature binding creator, salt and launch params.
