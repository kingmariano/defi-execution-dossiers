# EX-221 Haiku approvalSigner / legacy LM — guarded broadcast package (NO-GO)

**Verdict: NO-GO** (unconditional drawer is dust: 42 raw USDC on Base CoW Agent = $0.000042, net negative after gas; legacy LM $19.26 conditional on victim tx; fee bypass self-trade saving <$5 in budget). Provided for audit/reproducibility only.

## Deployments / addresses (fresh pins)
- Main Router v1 `0x24aC999FF132B32c5b3956973b6213B0d07eB2C7` (Base block 74778088, 18,828 B hash `0x9d91d7…d90f`; also Arbitrum 536394467, Ethereum 26702723, BSC 141284800, Sonic 84580922, Berachain 30565592, Optimism 161273563, Avalanche 104006308, Gnosis 49959385). Polygon router `0x2d1f05273292378A8CE938628dA7D8bDbCA4D9FF`.
- Approval signers live: CoW ERC20Router `0xeeeeee9eC4769A09a76A83C7bC42b185872860eE` (public `delegatecallMulticall`), Across MulticallHandler `0x924a9f036260DdD5808007E1AA95f08eD08aA569` (public `handleV3AcrossMessage`). Base `approvalSigners`: CoW=true, Across=true, dossier-listed EOA `0x0aD6…2D2F`=false.
- Agents: CoW Agent `0x07DE36CdE226beC3A26DBCDBe60CfEBF7d0FA9ac` holds 42 raw USDC on Base; Across Agent `0x1b36092e57A41D867D748b1291bD2DE98Ef7631C` holds 1 raw USDC on Base. USDC Base `0x833589fCD6eDb6E08f4c7C32D4f71b54bdA02913`.
- Explorer: https://basescan.org/address/0x24aC999FF132B32c5b3956973b6213B0d07eB2C7 ; agent https://basescan.org/address/0x07DE36CdE226beC3A26DBCDBe60CfEBF7d0FA9ac
- Fixed/newer routers `0x9bd4ae1e1ad29c9d03db34a794e4de7aef131df5` and `0x190554f459cb20ae013854d90840a66285b8fa80` are 19,180 B and reject the old `executeWithApproval` gate. Legacy LM `0x580a…f224` (Arbitrum 24 NFTs $18.22), `0xfb00…70c2` (Arb 2 = $0.31, Base 1 = $0.736), fixed `0x210b…cad8` (Arb 3, Base 8 = $711.55) — legacy total $19.26, holder-gated.

## Environment variables (names only)
- `RPC_URL` — Base (chain ID 8453) HTTP RPC; use private RPC for actual submission.
- `PRIVATE_KEY` — required only when `CONFIRM_BROADCAST=YES`; read via `vm.envUint("PRIVATE_KEY")`; never commit.
- `CONFIRM_BROADCAST=YES` — explicit confirmation gate; without it the script uses dummy key `1` and never broadcasts real funds.
- Optional private route env names: `PRIVATE_RPC_URL`, `BLXROUTE_BASE_RPC_URL`, `BLXROUTE_AUTH`.

## Commands
Dry-run / simulation (default; no tx, no key):
```bash
cd execution-campaign/reports/EX-221-haiku-legacy-router-lm-extraction/broadcast
export RPC_URL="<your Base RPC>"
./run.sh
# or ./submit.sh
```
Broadcast (NOT recommended; explicit confirmation required):
```bash
export RPC_URL="<your private Base RPC>"
export PRIVATE_KEY="<your key from env/secret manager>"
CONFIRM_BROADCAST=YES ./submit.sh --broadcast
```
Expected dry-run output: `chainid 8453`, `attacker <addr>`, `agent USDC balance (raw) 42`, forge script simulation success without `--broadcast`. Main fork test at block 74778088 used 112,334 gas for this path; Across path used 124,306 gas.

## Abort / preflight conditions
- Script reverts unless chain ID = 8453; Router code exists; `approvalSigners(COW)==true`; `agents(COW)==0x07DE…`; `USDC.balanceOf(agent)>0`.
- `submit.sh` aborts unless chain ID 8453, router code present, `CONFIRM_BROADCAST=YES`.
- Abort if agent balance changed from 42 raw USDC, `feeRate`/owner/pauser/currentUser changed (currentUser must be `0x1` unpaused), or new approval signers added; re-run state checks.
- Alternative Across path calldata (not included in unsigned tx JSON; construct from fork test `evidence/haiku_fork_test.sol`): call `0x924a…a569.handleV3AcrossMessage(USDC,0,attacker,abi.encode(Instructions({calls:[Call(router, innerExecuteWithApproval, 0)], fallbackRecipient: attacker})))`. It drains 1 raw USDC from Agent `0x1b36…`.

## Private mempool / ordering route
- Base has **no public mempool**; transactions are ordered by the Base sequencer. Public submission: `https://mainnet.base.org`. Flashbots Protect supports only Ethereum mainnet/Sepolia/Holesky, not Base. For paid private submission, bloXroute BackRunMe/Protect supports Base (`BLXROUTE_BASE_RPC_URL` + `BLXROUTE_AUTH`); example direct `cast`:
  ```bash
  cast send --private-key "$PRIVATE_KEY" --rpc-url "$PRIVATE_RPC_URL" \
    0xeeeeee9eC4769A09a76A83C7bC42b185872860eE \
    "delegatecallMulticall(address[],bytes[],uint256[],address)" \
    "[0x24aC999FF132B32c5b3956973b6213B0d07eB2C7]" "<inner executeWithApproval calldata>" "[0]" "<attacker>"
  ```
  (Use `unsigned_txs.json` calldata with your attacker address substituted; never public mempool for value.)
- Copycat risk: any observer can replay the same public `delegatecallMulticall` with their own attacker address and take the 42 raw USDC before you; value is $0.000042, below gas (~$0.001), so copycat impact is negligible. Larger future Agent balances would require private RPC/bundle.

## Rollback / exit plan
- Transaction is a one-way transfer of 42 raw USDC from Agent to attacker; no approval/state can be reverted. Since net is ≈−$0.001 after gas, do not broadcast except for audit/test.
- If one path reverts, Agent balance remains; re-read before retrying. Across fallback `_drainRemainingTokens` sends only token param balance to fallbackRecipient (0 for USDC/WETH at pin).
- Exit/repatriation: USDC dust cannot be bridged economically; Across Base→ETH 1 USDC quote fee 20,560 micro-USDC ($0.02056) and $0.033 quote returns `AMOUNT_TOO_LOW`; Base→ETH official bridge L1 claim gas > value. ETH→Base 0.001 ETH Across quote fee 1,967,432,567,555 wei = 0.000001967 ETH ≈ $0.00303, while 0.0002 ETH returns `AMOUNT_TOO_LOW`; no funding route for dust.
- Legacy LM positions are locked in manager by `keyToOwner[uniqueKey]`; no unprivileged sweep/rollback; do not send holder-gated calldata.
- No secrets in files; no broadcast/sign/transfer was performed.
