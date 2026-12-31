# EX-333 — Fantasy.top arbitrary NFT burn — Base

**Verdict:** NO-GO · **Category:** no_go
**Confidence:** HIGH · **State checked at:** 2026-12-30T03:23:21Z (Base pin 77053130, hash `0x33f400eb...ca693c3`)
**Dossier:** `extractables/executable_now/EX-333-fantasy.top-arbitrary-nft-burn.md` · **Broadcast package:** `broadcast/`

## 0. TL;DR

The Base V3 Fantasy.top `Exchange` bug is **real and live** at fresh pin 77053130: any EOA can burn any existing `FantasyCards` NFT for zero payment by signing a self-signed zero-price ETH sell order with `burnAfterPurchase=true`. `ExecutionDelegate.burnFantasyCard(collection, tokenId, trader)` only checks `contracts[msg.sender]` and `revokedApproval[trader]` (trader = attacker) and never checks `ownerOf(tokenId) == trader`; `FantasyCards.burn` is role-gated only.

However the bug gives the attacker **zero ETH, zero ERC-20 and zero NFT**. It only destroys a victim's card (griefing). Measured fresh-fork gas is 185,420 L2 gas + 411,846,627 wei L1 data fee = 1,112,931,846,627 wei = 0.00000111293 ETH = **$0.00172** at live Base ETH ~$1547.05. Expected net now is **-$0.00172**; max realizable profit is **$0.00**; there is no asset to exit or repatriate. **NO-GO — `no_go`** (economic/zero-proceeds; also legal/griefing risk).

## 1. Dossier re-derivation against live state

- Chain/addresses verified by live `eth_getCode` at pinned Base block **77053130** (2026-12-30T03:23:21Z, baseFee 5,000,000 wei, gasLimit 40,000,000): `Exchange` `0x944477131278F358285e1750c278342BE42DEc35` = 12,432 bytes, runtime keccak `0xacfd71fad5ba762fa895ba4a07d3c5b63f1ea0d38204854ef751c84aaac82ad6`; `ExecutionDelegate` `0xEDf7FEd543af7925Aa6417b2e0C91Ba35d64f103` = 6,557 bytes, `0x7593335474af56be37233fc14dc174e8d64e955acd397889452c5adffa4c98a0`; `FantasyCards` `0x806aB8Efb6b0Db382A76972AD97Fa830EEd1274E` = 8,024 bytes, `0x2559960c23eb27af7a368f602a722c3b8d8c75c1db3516fd37845e5af178d8e0`; `Minter` `0x0edA1E0e63c665755FD9FebE1b556563164e5E19` = 18,712 bytes, `0xa01f85753a663fb3656a1c54db223f7f089b65e96c5b389c79a29826df5a597f`. All match dossier/Sourcify exact_match.
- Live gauge values at pin (`evidence/live_state_pin_77053130.json` raw calls): Exchange owner `0x87300D35353D21479e0c96B87D9a7997726f4c16` (2/4 Safe), `executionDelegate` = live ED, `protocolFeeBps` = 399, `protocolFeeRecipient` `0x8Ab15fE8...`, `whitelistedCollections(FantasyCards)` = **true**, `minimumPricePerPaymentToken(ETH)` = **0**, `minimumPricePerPaymentToken(WETH)` = 1e14; ExecutionDelegate `paused` = **false**, `contracts(Exchange)` = **true**, `contracts(Minter)` = **true**, `contracts(oldED 0x869b...526)` = **false**; FantasyCards `tokenCounter` = 759,343, `hasRole(EXECUTION_DELEGATE_ROLE, ED)` = true; victim token `759342` exists, owner `0xb5e00621963ce9a051C938D246bC6aA3012D8dD8`, balance 319. Exchange domainSeparator `0x60ac891c58c71372e3638bece2ccb202857971e6e463d2b4613ea8750ba435e1`.
- Deployed source path verified (V3): `Exchange._buy` requires self-signed order (signer == `sellOrder.trader`), sets `cancelledOrFilled`, calls `_executeFundsTransfer(msg.sender, trader, paymentToken, price)`. With `paymentToken == address(0)`, `price == 0`, `msg.value == 0` passes `require(msg.value >= price)`, and `_transferTo` returns immediately when `amount == 0`, so no ETH/token moves. Then `if (burnAfterPurchase) { require(whitelistedCollections[collection]); executionDelegate.burnFantasyCard(collection, tokenId, trader); }`. `ExecutionDelegate.burnFantasyCard` checks `whenNotPaused approvedContract` and `revokedApproval[from] == false`, then `IFantasyCards(collection).burn(tokenId)`; no `ownerOf`/approval check. `FantasyCards.burn` is `onlyRole(EXECUTION_DELEGATE_ROLE)` and calls `_burn(tokenId)`, which unauthenticatedly destroys any existing token. Bug path remains callable by any EOA (onlyEOA `msg.sender == tx.origin`).
- Fresh fork proof at pin 77053130 (`evidence/fork_test_pin77053130.log`): `testFreshPin_BurnStillLive` PASS (gas 185,420) burns victim token 759342; `testNegativeControl_NonBurnTransferReverts` PASS (transfer branch reverts for attacker); `testNegativeControl_BurnNonexistentReverts` PASS (burn nonexistent 999,999,999 reverts). No paused/upgraded/fixed state observed.

### Difference table

| Claim | Dossier at block 76,381,500 | Live at fresh pin 77,053,130 | Difference |
|---|---|---|---|
| Core code hashes | Exchange `0xacfd...`, ED `0x7593...`, Cards `0x2559...` | identical | unchanged |
| Pin / timestamp | 76,381,500 / ts 1,798,466,675 | 77,053,130 / ts 1,798,601,001 | +671,630 blocks (~15.6 days), same state |
| Token 759,342 owner | `0xb5e006...8dD8`, balance 319 | same, balance 319 | unchanged |
| Dossier gas | 212,840 gas (test with logs) | 185,420 gas measured fresh fork (minimal test) | same order; cost dust |
| Attacker gain | 0 ETH/tokens, negative gas | 0 ETH/tokens, gas $0.00172 | confirmed; dossier itself says destructive only |
| Bug status | live | live, fork-proven | confirmed true positive, but NO-GO economically |

## 2. Cross-chain funding and repatriation (ETH treasury)

- **ETH → Base gas token:** Across V3 SpokePool Ethereum `0x5c7BCd6E7De5423a257D81B442095A1a6ced35C5` → Base SpokePool `0x09aea4b2242abC8bb4BB78D537A67a245A7bEC64`, asset ETH, instant relay (~2 s), minimum deposit ~0.0003 ETH, relayer fee ~0.1–0.25% plus L1 tx gas. Fallbacks: Base `L1StandardBridge` `0x3154Cf16ccdb4C6D922629664174b904d80F2C35` `depositETH` (L1 gas, minutes), Coinbase ETH withdraw, Relay/LI.FI. Live bridge quote for this run was **UNVERIFIED** (LI.FI/Across quote endpoints returned 404/rate-limit); not decision-relevant because gross profit is $0.
- **Base → ETH profit:** None exists. Attacker receives zero assets from the burn; there is no token/NFT to sell. Realizable value = **$0**. Hypothetical residual ETH route would be Base SpokePool `0x09aea4...` → Ethereum SpokePool `0x5c7BCd6E...`, or Base USDC via CCTP/Across.
- **Gas-token acquisition:** only need ~0.0000011 ETH if already on Base; if bridging from Ethereum, fixed L1 gas/bridge cost (~$0.1–0.2+) exceeds any possible revenue ($0). Net repatriated value = **$0** (minus gas if attempted).

## 3. Private mempool / front-running

- Base is an OP-stack L2 with a centralized Coinbase sequencer and **no public p2p mempool**. Submit raw transactions only to the sequencer RPC (`https://mainnet.base.org`) or own/private RPC (`PRIVATE_RPC_URL`); no permissionless Flashbots Protect / MEV Blocker / Titan relay verified on Base at pin; bloXroute private tx if subscribed or own sequencer-forwarding node. Command in README: `RPC_URL=... PRIVATE_RPC_URL=... CONFIRM_BROADCAST=YES_BROADCAST_EX333 PRIVATE_KEY="$PRIVATE_KEY" ./submit.sh --broadcast`.
- Copycat: there is no profit to copy or steal. A front-runner who burns the same/another token pays gas and destroys value too. MEV/sandwich risk irrelevant.

## 4. Flashloan feasibility

| Hypothesis | Test / live facts | Verdict |
|---|---|---|
| 1. Atomic flashloan of required asset | Required token principal = **0**. Order price = 0 ETH, `msg.value=0`; no ERC-20/NFT needed because attacker signs own order and calls burn. Only gas 185,420 + L1 411,846,627 wei = 0.0000011129 ETH ($0.00172). Live Base lenders exist (Aave V3 Pool `0xA238Dd80C259a72e81d7e4664a9801593F98d1c5`, 5 bps; Balancer Vault `0xBA12222222228d8Ba445958a75a0704d566BF2C8`, 0 fee; Uniswap V3) but flashloan cannot create revenue and adds fee/gas. | **Unnecessary** (capital is dust gas; no token principal) |
| 2. Acquisition-only flashloan | No token acquisition; attacker needs no FantasyCards, ETH payment, or payment token. | **Not applicable** |
| 3. LP/receipt/PT token flashloan | No LP/receipt/PT token involved; burn is direct role call. | **Not applicable** |
| 4. Flashloan + collateralized loop | No collateralized position or loop; borrowing costs only increase loss. | **Impossible to improve** |
| 5. Cross-chain/non-atomic variant | Burn is atomic Base-only; no gate/time/victim action. Non-atomic alternative not needed; still $0 revenue. | **Not applicable** |

**Final determination:** unnecessary/impossible to profit — no borrowed asset can change attacker revenue from $0; `flashloan_feasible=false`, fee $0.

## 5. Minimum capital and loopability

- Minimum capital: 185,420 gas × 6,000,000 wei gasPrice = 1,112,520,000,000 wei plus L1 data fee 411,846,627 wei (520-byte sample; actual calldata ~484 bytes) = 1,112,931,846,627 wei = 0.00000111293 ETH × $1547.053 = **$0.00172** (if already on Base). From ETH treasury add bridge/L1 funding ≥$0.10, still <$500 but revenue $0.
- Fits $500: yes trivially; but not economically viable (negative). Loopability: no — each burn destroys one token and costs gas; repeating 759,343 tokens costs ~$1.3k and yields $0. No profit per loop, no decay curve, no stop condition other than running out of gas/money. `loopable=false, loops=0`.

## 6. Maximum profit and siblings

- Maximum extractable attacker value is **0** at current state: attacker has no claim to any asset; burn sends nothing to attacker; no attacker-paid bounty/insurance; no on-chain short/borrow market for FantasyCards. Max profit net = **$0.00** (before gas) and expected net now = **-$0.00172**.
- Victim loss could be large if cards have external value (dossier shows 759,343 minted/remaining counter; some burned), but that is third-party loss, not attacker revenue; campaign values attacker-extractable net.
- Sibling table (evidence `overlap_check.json`):

| Target | Chain | Address | TVL/liquidity | Estimated attacker extractable | Status / evidence |
|---|---|---|---|---|---|
| Fantasy.top V3 Exchange + ED + Cards | Base | `0x9444...5c35` / `0xEDf7...d103` / `0x806a...274E` | Core hold 0 ETH; cards external | $0 (burn only) | live, bug fork-proven pin 77053130 |
| Old ExecutionDelegate | Base | `0x869b8A7fD9821a88906Eb0aE7A4255C044806526` | n/a | $0 | `contracts(Exchange)=false` and no cards role at pin; not exploitable |
| Blast V1 family | Blast | old cards/ED/Minter | dead chain, TVL 0 | $0 | RPC/explorer fail per dossier; not live |
| Other Base creations from deployer | Base | deployer nonce sweep 0..832 | none | $0 | only core family + libs + dead FWETH/MultiSend |

- Cap on total: total economic value to attacker is capped at $0; victim destruction cannot be cashed. Duplicate/overlap: `pocs/INDEX.csv` only EX-333 for these terms/addresses; prior EX-01..EX-223 reports have no match.

## 7. Timing, locks and maturity

- No gate: permissionless EOA call immediately at pin 77053130; only `msg.sender == tx.origin`, live token ID, `expirationTime > now`, salt >100000 and `ExecutionDelegate.paused == false`.
- No locks/maturity. Dated calendar: T0 = 2026-12-30 03:23 UTC pin → execute anytime while state unchanged → no exit/repatriation (zero asset). Maturity 0 days.

## 8. Risk assessment

| Risk | Likelihood | Impact | Mitigation | Residual |
|---|---|---|---|---|
| Smart contract: admin pauses ED, denies Exchange, revokes cards role, unwhitelists collection, or upgrades state | L | M | Preflight verifies ED.paused=false, contracts(Exchange)=true, cards role, whitelist, codehashes; abort on mismatch | Low |
| Market/economics: zero attacker revenue; no exit for destroyed NFT | H | H | Decisive NO-GO; do not execute | High (reason for NO-GO) |
| Execution: gas/RPC/nonce error or order hash reused | L | L | Dry-run fork, fresh salt>100000, preflight; loss ≤$0.002 | Low |
| MEV/front-running/copycat | L | L | No profit to steal; Base sequencer has no public mempool; private RPC optional | Low |
| Bridge/funding: ETH→Base bridge delay/fee/minimum | L | L | Only for gas; Across ~2s fallback L1StandardBridge; cost > revenue so NO-GO | Low |
| Regulatory/legal: unauthorized destruction of third-party NFT (griefing/tort) | M | H | Do not execute; no lawful economic purpose; additional NO-GO reason | High |
| Counterparty/admin: 2/4 Safe owners and deployer EOA control | L | M | Live role checks; immutable verified bytecode; no admin bypass | Low |

- Worst-case loss: gas only **$0.00172** (local Base) or **~$0.10–0.2+** if funding gas from Ethereum treasury; no locked principal/collateral. Upside $0.00.

## 9. Execution package

- Files: `broadcast/README.md`, `run.sh`, `submit.sh`, `foundry.toml`, `script/Execute.s.sol`, `test/FantasyBurnFresh.t.sol`, `unsigned_tx.json`, `build_unsigned_tx.py`; evidence in `../evidence/`.
- Commands: dry-run `RPC_URL=<Base> ./run.sh`; fork proof `BASE_RPC=<Base> forge test --match-contract FantasyBurnFreshTest -vv`; local unsigned calldata `PRIVATE_KEY=... RPC_URL=... TOKEN_ID=759342 ./build_unsigned_tx.py`; broadcast guarded by `CONFIRM_BROADCAST=YES_BROADCAST_EX333` + `PRIVATE_KEY` via `./submit.sh --broadcast`.
- Preflight checks: chain 8453, three codehashes, ED.paused false, contracts(Exchange) true, whitelistedCollections(FantasyCards) true, token exists, order hash fresh; script aborts on mismatch. Expected dry-run output: simulation tx to Exchange `buy(...)`, no broadcast.
- Simulation evidence: `evidence/fork_test_pin77053130.log` (3/3 PASS at pin 77053130), `evidence/live_state_pin_77053130.json`, `evidence/gas_and_price_pin77053130.json`.
- Private mempool: Base sequencer RPC/private RPC as above.
- Rollback/exit plan: tx is irreversible for victim NFT; no attacker funds to recover. If tx reverts, only gas lost. Exit plan: none (zero asset received). Do not execute.

## 10. Verdict and reasoning

**NO-GO — `no_go`.** The bug is a true live positive (fresh fork proof at Base block 77053130), but attacker net profit is **negative $0.00172** and maximum extractable value is **$0.00**. The burn destroys a victim's ERC-721 and sends the attacker nothing; there is no sale, bounty, short, or exit. Campaign rules: profit < $5 / no realizable exit / griefing-only → NO-GO. What would flip the verdict: a verified attacker-paid bounty or liquid borrow/short venue yielding >$5 net after gas/bridges, or an admin-authorized burn reward; none exists at pin. Residual caveats: victim loss could be significant and executing may create legal/tort exposure; package is audit-only.

## 11. Evidence index

- `evidence/live_state_pin_77053130.json` — raw block header, eth_calls, code hashes at pin 77053130.
- `evidence/gas_and_price_pin77053130.json` — baseFee/gasPrice, L1 fee sample, 185,420 gas cost, ETH/USD from Uniswap V3 Base WETH/USDC 500 pool.
- `evidence/fork_test_pin77053130.log` — fresh fork test at pin (burn PASS + two negative controls PASS).
- `evidence/dryrun_execute_script.log` — guarded Execute.s.sol dry-run at pin.
- `evidence/overlap_check.json` — sibling/duplicate check (INDEX + prior reports + family).
- `evidence` UNVERIFIED: live bridge quote for 0.001 ETH ETH→Base (LI.FI/Across endpoints 404/rate-limit); irrelevant to $0 verdict. All other claims verified live from pinned RPC.
