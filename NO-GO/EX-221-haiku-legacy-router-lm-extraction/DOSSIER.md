# Haiku — legacy Router `executeWithApproval` approvalSigner bypass & legacy UniswapV3LiquidityManager zero-slippage (live legacy deployments)

**Protocol:** Haiku (`haiku`, queue rank 1490, wave 30 agent 21, DEX Aggregator / `aggregators`)
**Verdict:** **EXTRACTABLE — MEDIUM** (conditional: needs a user transaction on legacy LM; Router bypass is live now but current approvalSigner-agent balances are dust)
**Primary chains / pinned blocks:** Base **74540188** (`0x41ee7704…e1fd`), Arbitrum **536220752** (`0x37eef25a…bae`); also Ethereum 26698835, Polygon 99595256, BSC 141179143, Sonic 84547873, Berachain 30541848, etc. (see `addresses/haiku.json` / `work/haiku/evidence/discovery.json`)
**PoC:** `waves/wave_30/work/haiku/fuzz/test/HaikuApprovalSigner.t.sol` (passed, `work/haiku/evidence/test_run.log`)
**Evidence:** `addresses/haiku.json`, `work/haiku/evidence/{discovery.json,haiku_salts.json}`, `work/haiku/evidence/src__Router.sol`, `src__AgentImplementation.sol`, `src__LayerZeroReceiver.sol`, `src__libraries__*`

## 1. Deployments affected (full lineage)

Haiku's contracts all descend from deployer EOA **`0x3688055b0c9ade5ae1b4145f6c746e6193067a6e`** (also the only whitelisted signer on every Router; `owner` on Ethereum/Base/Arbitrum/BSC/etc. is the Gnosis Safe `0x6b5a557ae9231b3a54a2fd31abb5e782747e7d62`; on newer chains owner/pauser = deployer EOA or per-chain Safe). The deployer created:
- `CREATE3Factory` **`0x7654516263a3318609ad2ac3f46d11694b50d569`** (all chains) and a second instance **`0x0f97e0746e381f1ac20c82e5771a0496ee3ad182`** (Arbitrum), plus legacy `Deployer` **`0x17460eac92e6c916f156db1ce7c1b8852ee9f05f`** (Arbitrum, `Deployer.sol` solmate Auth/CREATE3, owner EOA, authority `0x1fe07ce4c03eec31c7f2c89d1612e5e465492a13` "Seven Seas RolesAuthority").
- **Router family** (CREATE3 salts):
  - Main `0x24aC999FF132B32c5b3956973b6213B0d07eB2C7` / Polygon `0x2d1f05273292378A8CE938628dA7D8bDbCA4D9FF` (18,828 B; 19 chains; **approvalSigners `executeWithApproval(Fund[],Logic[],address[])`**). On Bob the same address is the newer 19,180 B Router.
  - Newer **`0x9bd4ae1e1ad29c9d03db34a794e4de7aef131df5`** and **`0x190554f459cb20ae013854d90840a66285b8fa80`** (19,180 B; Ownable2Step + `rescueNative` + zero-signer check + signer-signed `LogicBatch` `executeWithApproval`, Hashlock v2 audit L-01/02/03 fixes).
  - Legacy `0x68bbb6a89104f1f2dcb5f940cad51bfd23a00f4a` (old Protocolink Router with unrestricted `execute(bytes[] permit2Datas, Logic[], address[])` on Arbitrum 17,603 B; Base 18,292 B variant), `0x615f567430ced9bc2b56c96205a156faa1af35db`, `0xead193f86100b6451eb32bc481455d079c0d6861` (adds `MAX_DELEGATION_DURATION`), `0x7784e7f4e3283c20c3eec8cb9594839722ae085b` (signer-signed `LogicBatch` executeWithApproval), plus SDK-only zkSync `0xF0eD…`, Metis/zkEVM `0xDec80…`, Monad `0x31d77…` (code verified).
- **AgentImplementation** created by each Router constructor (`0x6da1e29a5fce3fe796027dbdc9e46780471313f2` on main Router chains; Polygon `0x91c7af7f…`, Metis/zkEVM `0x4d4c961d…`, zkSync `0xb643d9a2…`, Monad `0xd0c6a23b…`), and 573+ per-user **Agent** proxies created via CREATE2 by Base Router (`AgentCreated` events; same Agent addresses across chains where Router address is the same).
- **LayerZeroReceiver** `0x8dC3a6A63842747fc5224a67964962C5875c081e` (10,053 B; Ethereum, Base, Arbitrum, BSC, Gnosis, Unichain, Apechain; owner EOA, router `0x24aC…`, endpoint `0x1a44…728c`; `reserveGas=100000`; no current native/token balance).
- **UniswapV3LiquidityManager** versions: legacy zero-slippage `0x580a64420415ecfd3449a097f4c0c862f11ff224` (9,841 B; Eth/Base/BSC/Avax/Unichain/World), `0xfb00db277b422624f911ab199765e2c2953a70c2` (10,249 B; Eth/Base/BSC/Avax/Hyper/Unichain/World), Arbitrum `0x9076160c…` (9,080 B), `0x836b7387…` (9,059 B), `0xdc04e430…` (9,840 B); fixed version `0x210bb5c0db63df285f0828b1cff611d6755dcad8` (10,362 B; adds `amount0Min/amount1Min/deadline`, scoped keys, `nftToKey`, nonReentrant).
- **Theseus/vault architecture** (same deployer lineage, separate client vault `Mozaic Theseus LP` vault `0x6d8e0ac94fb79cd3520f546ce1c23a6f27f16eac`, GmxPlugin `0xd4497259a3535ae311ab0f6ad68da43a676919db`): `GmxCallback` `0x3c517ac7d360fc414873cb8da1e2539c0ad53bfd` / `0x3de57389027709e6780cc42cdff38582bb056b3c`, `TokenPriceConsumer` `0xc7ecdade8293a9ec248c6dfc06bb72a7b2ec1f8c` (onlyOwner config; audited in Hashlock first report). Not used by the DEX aggregator Router flows; no unprivileged value movement found.

Discovery was checked across 22 reachable chains at pinned blocks; SDK-only Lisk/MegaETH/IOTA RPCs were unreachable from the box (recorded in evidence). All CREATE3 salts/txlists on Ethereum and Arbitrum were enumerated, and every derived address was checked with `eth_getCode` on the other RPC chains.

## 2. Finding A (live, unconditional call): legacy Router `executeWithApproval` trusts `approvalSigners`, including permissionless public routers

`Router 0x24aC…` (`work/haiku/evidence/src__Router.sol`) implements:

```solidity
function executeWithApproval(
    DataType.Fund[] calldata funds,
    DataType.Logic[] calldata logics,
    address[] calldata tokensReturn
) external payable whenReady(msg.sender) {
    if (!approvalSigners[msg.sender]) revert InvalidApprovalSigner(msg.sender);
    _executeWithApproval(msg.sender, funds, logics, tokensReturn);
}
```

`approvalSigners` was set by the owner to:
- **CoW ERC20Router** `0xeeeeee9eC4769A09a76A83C7bC42b185872860eE` on Base, Arbitrum, BSC, Sonic, Berachain (`ApprovalSignerAdded` events; Base/Arb also Across).
- **Across MulticallHandler** `0x924a9f036260DdD5808007E1AA95f08eD08aA569` on Base and Arbitrum.
- EOA `0x0aD6Cea45f98444a922a2b4fE96b8C90F0862D2F` on Base/Arbitrum (no Agent created; not callable by attacker).

Both whitelisted contracts are **public arbitrary-call executors**:
- `CoW ERC20Router.delegatecallMulticall(address[] targets, bytes[] datas, uint256[] values, address refundTo)` and `permitMulticall(...)` are `external` with no access control (and no signature needed when `permitSignature` is empty).
- `Across MulticallHandler.handleV3AcrossMessage(address token,uint256,address,bytes message)` is `external nonReentrant` with no caller check and executes arbitrary `Instructions.calls` as itself.

Therefore **anyone** can call `Router.executeWithApproval` with `msg.sender` = an approvalSigner, which sets `currentUser = msg.sender` and runs arbitrary `logics` from **that approvalSigner's Haiku Agent** (`agents[0xeeee…] = 0x07DE36CdE226beC3A26DBCDBe60CfEBF7d0FA9ac`; `agents[0x924a…] = 0x1b36092e57a41d867d748b1291bd2de98ef7631c`), and can pull tokens from the approvalSigner itself via `funds`. It also bypasses the 0.20% protocol `feeRate` (the function comment says "No fee charges for this execution"), so any user can route their own swaps through CoW ERC20Router/MulticallHandler and avoid the aggregator fee. The later Router (`0x9bd4`/`0x1905`/Bob) fixes this by requiring a signer-signed `LogicBatch`, and deletes the approvalSigner-only path.

**Live PoC (Base fork block 74540188):** `test_fork_anyone_runs_approvalSigner_agent_logic` calls `CoW ERC20Router.delegatecallMulticall([HaikuRouter], [abi.encode(executeWithApproval(funds=[], logics=[USDC.transfer(attacker,42)], tokensReturn=[]))], [0], attacker)`; the Router accepts the call (`approvalSigners[ERC20Router] == true`), uses `agents[ERC20Router] = 0x07DE…`, and the Agent executed the arbitrary USDC transfer. `agent USDC before = 42 wei`, `attacker USDC after = 42 wei` (`test_run.log` PASS).

**Economics at snapshot:** the only current at-risk balances in those Agents are dust: Base ERC20Router Agent 42 wei USDC (≈ $0) + a few 1-wei airdrops; Base Across Agent 1 wei USDC; Arbitrum Agent 100 micro-ACHIVX; BSC/Sonic/Berachain Zero. The concrete live value is the **fee bypass** (0.20% of any swap value routed through the public approvalSigner, e.g. $2,000 on a $1M trade) and the ability to sweep any future token/allowance held by those Agents. This finding is unconditional to invoke but currently extracts only protocol fee savings/dust.

## 3. Finding B (conditional on a user transaction): legacy UniswapV3LiquidityManager has hardcoded zero slippage, live user positions

Every legacy UniswapV3LiquidityManager (`0x580a`, `0xfb00`, Arbitrum `0x9076`/`0x836b`/`0xdc04`) calls Uniswap's NonfungiblePositionManager with:

```solidity
amount0Min: 0,
amount1Min: 0,
deadline: block.timestamp
```

in both `addLiquidity` and `removeLiquidity` (Hashlock Feb-2026 report M-01/M-02/L-03; fixed only in `0x210b` by adding caller-supplied slippage/deadline args and key scoping). This is live on the legacy deployments and is permissionless for `addLiquidity` (old `0x9076` restricts both to whitelist; others are public). Any user calling `addLiquidity` can be front-run/back-run by a pool-price mover to skew the minted position and steal the difference (standard Uniswap V3 liquidity sandwich), and any existing holder calling `removeLiquidity` can be sandwiched because `decreaseLiquidity` returns a price-dependent token mix with zero minimum amounts.

Live state at pins confirms legacy positions still exist: Arbitrum `0x580a` holds **24 LP NFTs** (approx $18.25 total principal at current prices; mostly narrow WETH/USDC + WETH/ZRO/WBTC positions), Arbitrum `0xfb00` holds **2** (~$0.31), Base `0xfb00` holds **1** (~$0.74); fixed `0x210b` holds 3 on Arbitrum (~$1) and 8 on Base (~$721). Legacy positions are owned by `keyToOwner[uniqueKey]` (smart accounts via ERC-4337; `keyToOwner` check prevents direct theft), so attacker profit requires a holder/whoever calls `addLiquidity`/`removeLiquidity` — a holder-only trigger. Legacy key-squatting (M-02) also causes permanent `DuplicateKey` griefing of a chosen `uniqueKey` by a cheap front-run.

**Economics:** the conditional extraction is the victim's slippage: for a deposit/withdrawal of value `V` in a pool of depth `D`, an attacker flash-swap of size `S` moves price by `Δ`; attacker profit ≈ `V × Δ − swap fees − gas`, locked capital = `S` (flash-loanable). At current state the legacy managers hold only ~$19, so there is no immediate profit without a victim transaction; the trigger is any `addLiquidity` (legacy manager is public) or any existing holder `removeLiquidity`. The fixed manager `0x210b` is not vulnerable unless caller passes zero bounds itself.

## 4. Other audit checks (clean)

- `executeBySig`/`executeBySigWithSignerFee`: EIP-712 domain binds chainId + Router address, includes `permit2Datas`, `logics`, `tokensReturn`, nonce, deadline; nonce increments; signature validation via OZ `SignatureChecker` (EOA + ERC-1271; 7702 signer `0x3688` delegates to `EIP7702StatelessDeleGator` whose `_isValidSignature` requires `ECDSA.recover(hash,sig)==address(this)`). No bypass found.
- `executeWithSignerFee` signer signature does not bind `user`/`permit2Datas`/`tokensReturn`, but `user = msg.sender` and Permit2 `permit` spender must equal the caller's Agent; replay on another Agent cannot spend victim approvals. `executeFor`/`executeForWithSignerFee` require a delegation; observed delegatees are EOAs (`0x2fd517db…`, `0xf9e94fcb…`) not public contracts.
- `AgentImplementation.executeByCallback` requires `msg.sender == address(bytes20(_callbackWithCharge))`; initial flag is address(1), and every logic with `callback != 0` must either reset via callback or revert; no idle callback state across txs.
- `LayerZeroReceiver.lzCompose` only endpoint + validOFT, `execute` only self, `router.executeBySigWithSignerFee` binds user & signer signatures and nonce; receiver/user mismatch (`calcAgent(receiver)` vs `agents[user]`) can only send bridged tokens to the chosen receiver's Agent and requires user signature; no unprivileged drain. Current LZR has zero native/token balances across 7 chains; old owner `sweep` event collected 77.16 USDT (Ethereum block 25025936).
- `GmxCallback`: `onlyHandler` (GMX RoleStore CONTROLLER), `onlyGmxPlugin`, `onlyOwner` on all state-changing fund/key paths; `refundExecutionFee`/`receive` only forward caller ETH to gmxPlugin; `TokenPriceConsumer`: view-only + onlyOwner updaters.
- Deployer/authority/owner keys and delegated 7702 account: no unprivileged call path found; signer/owner controls are centralised but not unprivileged extraction.

## 5. Reproduction / paths

- Router approvalSigner bypass PoC: `forge test -vv` in `waves/wave_30/work/haiku/fuzz` (`test/HaikuApprovalSigner.t.sol`) → `PASS` (`agent USDC before 42 wei; attacker 42`).
- Legacy LM state: `getNFTPositions()` and `positions(tokenId)` on Arbitrum `0x580a`/`0xfb00`/`0x210b` and Base `0xfb00`/`0x210b` at pins listed above; full source/version diffs in `work/haiku/evidence/discovery.json` and `work/haiku/evidence/src__*` (unpatched `amount0Min: 0/amount1Min: 0/deadline: block.timestamp` vs fixed `0x210b` args).
- Read-only audit; no mainnet broadcasts/private keys; fork tests only.
