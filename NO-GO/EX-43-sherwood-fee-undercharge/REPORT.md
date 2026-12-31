# EX-43 — Sherwood — Robinhood Chain (4663)

**Verdict:** NO-GO · **Category:** no_go
**Confidence:** HIGH · **State checked at:** 2026-12-22T00:34:57Z / Robinhood block **143723357**
**Dossier:** `extractables/executable_now/EX-43-sherwood-fee-undercharge.md` · **Broadcast package:** `broadcast/`

## 0. TL;DR
- The fee-undercharge bug is real and still live in the immutable `SherwoodVault` at
  `0xf54013b8BE8fdFcF0CD1fD727c803F16c2450736`: protocol fee is charged only on `amt = -extAmount`
  (or `amountIn` in swaps), while the prover-chosen `extData.fee` is paid separately to an arbitrary
  `feeRecipient` and excluded from the fee base.
- Re-derivation at live block 143723357 (fork test PASS, own 1,000 USDG capital): deposit 1,000 USDG,
  split-withdraw with `amt=500,000,001`, `fee=499,999,999` -> protocol fee paid **2.5 USDG** vs
  normal **5.0 USDG**, but the attacker ends with **998.0 USDG from 1,000.5 USDG start = -2.5 USDG
  absolute before gas**. The "saving" is a lower fee on your own note, not profit.
- **Expected net now: $0.00** (optimal action: do not execute; executing at the dossier's 1,000 USDG
  scale nets **-$2.50 USDG** before gas, ≈ -$2.59 after gas). **Max extractable: $0.00.**
- **NO-GO blocker:** no third-party value transfer and absolute net is negative at every note size
  (`net = -pFee < 0`); the dossier counted the withdrawn principal as profit in a `vm.prank`-funded
  PoC. The dossier's Ethereum "zero-value" sibling also changed materially (now **1.2677 ETH**), but
  the same own-note-only fee formula yields no positive extraction.

## 1. Dossier re-derivation against live state

- **Chain / block:** Robinhood Chain chainId **4663** (`eth_chainId` = `0x1237`), pinned block
  **143723357** (hash `0x4565a517c270d570b88f75e0b0c163a44737434bd441cf6f902ff6b90958a402`,
  timestamp `1797899697` = 2026-12-22T00:34:57Z). Dossier pin was 143413467 (309,890 blocks earlier).
- **Vault code unchanged:** `eth_getCode(0xf540...)` = 23,418 bytes, keccak256
  `0xbd64758cd1d15ea24f314a56ef6367cd72aa3b6dbd023cac36ea90efe6efce5d` (matches dossier).
  `Verifier2` `0x3d7bEA6294BC033fAA7e0e06F2D94088106CDb79` 1,931 bytes `0xf930107c...`;
  `Hasher4` `0x03b2637fe5d20d24457236974bCECe6ecf22587e` 16,276 bytes `0xaa8081e9...`;
  `SwapLogic` proxy `0x52445Ae1B988CfDc668EB15628629ED7d0890C6A` EIP-1967 impl
  `0x10562a98b0eB2BFF853275da5F34BF498192d45B` (5,829 bytes `0x3e48e293...`).
- **Live parameters:** `withdrawFeeBps() = 50`, `swapFeeBps() = 50`, `permissionlessSwaps() = true`,
  `admin() = 0x93080bdF...`, `protocolFeeRecipient() = 0x6cEE2DC8A42A5AA3f28799ea8Ebd23Ea5e07cc08`,
  `isQuote(USDG) = true`, `assetToken(546752078524806549824452760637979359403954000232) = USDG`.
- **Bug path in deployed code** (`deployed_SherwoodVault.sol` lines 524-571): in the negative
  `extAmount` branch, `uint256 amt = uint256(-_extData.extAmount); uint256 pFee = _feeOn(amt,
  withdrawFeeBps); uint256 net = amt - pFee;` then pays `net` to recipient, `pFee` to protocol, and
  `if (_extData.fee > 0)` pays `fee` to `_extData.feeRecipient` with no inclusion of `fee` in the
  fee base and no relayer/recipient restriction. `calculatePublicAmount` (lines 861-878) requires
  only `amt > fee` for withdrawals and sets `publicAmount = extAmount - fee`. The ZK circuit binds
  `sumIns + publicAmount = sumOuts`, so all value paid out comes from the input note.
- **Live state at pin:** vault ETH **14.259310155345351946**; USDG **21,695.544474**; SHERWOOD
  **62,417,884.673620733620693226**; WZEC **2.334939026669446473**; cbBTC/CEC185 **0.03424632**;
  protocol fee recipient USDG **77.1**. USDG tree (`treeIdOf(asset,0)` =
  `14693775075529201598590728741936983176528431875369740768001182182410900406598`) is still at
  `currentEpoch(asset) = 0`, `nextIndex = 690`, `getLastRoot = 0x02e5ec79...` (dossier deposit root),
  `isKnownRoot(deposit root) = true`, `isTreeFull = false`. The exact dossier proof pair therefore
  still executes at live block 143723357.
- **Live fork proof (own capital):** `evidence/fork_test_FeeUnderchargeLive.t.sol` PASS at block
  143723357 (gas 2,904,845): start 1,000,500,000 base (0.5 pre-existing + own 1,000 USDG), fee paid
  2,500,000, normal fee 5,000,000, end 998,000,000 -> **absolute loss 2,500,000 base (2.5 USDG)**;
  vault USDG returns to pre-deposit level. A freshly generated proof for another recipient
  (0x70997970...) also PASS and nets -2.5 USDG (`fork_test_generated_proof.log`), confirming the
  generator works and the result is recipient-independent.

### Difference table (dossier vs live)
| Item | Dossier (block 143413467) | Live (block 143723357 / ETH 26682440) | Difference |
|---|---|---|---|
| Vault codehash | `0xbd64758c...` | `0xbd64758c...` | unchanged |
| Fee bps | 50/50 | 50/50 | unchanged |
| USDG tree | nextIndex 690, root `0x02e5ec79...` | nextIndex 690, same root | unchanged (proof valid) |
| Vault ETH | 15.568701 | 14.259310155 | **-1.309390845 ETH** (swap/withdraw activity) |
| Vault USDG | 21,695.544474 | 21,695.544474 | unchanged |
| Vault SHERWOOD | 62,820,239.11 | 62,417,884.6736 | -402,354.44 SHERWOOD |
| Vault WZEC / cbBTC | 2.334939 / 0.034246 | 2.3349390267 / 0.03424632 | unchanged |
| Dossier "profit" | +2.5 USDG net_usd | **-2.5 USDG absolute** on own 1,000 USDG | dossier counted gift funding as gain |
| Ethereum vault `0xF5Ba...` | 0.00023 ETH / zero tokens | **1.267727834513 ETH**, 12 leaves, same 50/50 fees | **+1.2675 ETH / new live sibling** |
| Solana zkcash | source unavailable, 15.27 SOL claim | not re-audited | UNVERIFIED |

## 2. Cross-chain funding and repatriation (ETH treasury)
- **ETH → Robinhood Chain:** canonical Arbitrum bridge for Robinhood Chain (Arbitrum Nitro):
  Ethereum Delayed Inbox `0x1A07cc4BD17E0118BdB54D70990D2158AbAD7a2D`, `depositEth()` selector
  `0x439370b1`, ~10 min, fee = L1 gas only (~$0.01 at 0.0583 gwei; deposit tx ~150k gas); funded by
  L1 Bridge `0xDf8755334ce7A73cCF6b581C02eA649AE3E864b3`. Fallback: Across/Relay/LayerZero (~seconds,
  fees from quote); canonical deposits can be manually redeemed within 7 days if L2 leg fails.
- **Capital asset acquisition (USDG):** Across sends Ethereum/Base USDC and delivers USDG on
  Robinhood Chain (live quote 1,000 USDC -> 999.294222 USDG, fee 0.705778 USDC = 0.071%, fill ~1s,
  min 0.500152 USDC, max 113,680.90368 USDC). Fallback: canonical bridge + Uniswap V3 USDG/WETH 0.01%
  pool (~$8M liquidity per explorer).
- **Robinhood Chain → ETH:** Across USDG -> Ethereum USDC live quote for 1,000 USDG: output
  999.282999 USDC, fee 0.717001 USDG (0.0717%), fill ~8s, min 0.500152 USDG, max 525,088.60646
  USDG; then USDC -> WETH/ETH on mainnet Uniswap V3 0.05% pool
  `0x88e6A0c2dDD26FEEb64F039a2c41296FcB3f5640` (0.05% fee + ~$0.01 L1 gas). Fallback: canonical
  withdrawal via Robinhood Outbox `0xf0ce991ea4A0d2400A4AB49b20ae333f6Dce3DE9` (7-day challenge +
  L1 claim gas), Relay/LiFi/0x. **Gas token:** ETH; bridged above.
- **Net repatriated value at dossier scale:** 1,000 USDG start -> withdraw 997.5 USDG -> Across/
  mainnet swap ≈ **996.77 USD** -> **-3.23 USD vs start** (plus ~$0.09 execution gas), negative.
  At any V the absolute result is `-pFee - gas - bridge` < 0.

## 3. Private mempool / front-running
- Robinhood Chain is an Arbitrum Nitro L2 with a centralized sequencer and **no public pending-tx
  mempool / no known Flashbots or MEV-Blocker private relay**. Submit through the official sequencer
  RPC `https://rpc.mainnet.chain.robinhood.com/` or a trusted private RPC; FIFO sequencing.
- Copycat/front-run analysis: the Groth16 proof binds `extDataHash` (recipient, feeRecipient, fee,
  encrypted outputs, swapParamsHash). A searcher replaying the same raw tx pays gas while proceeds
  still go to the note owner's `recipient/feeRecipient`; changing them invalidates the proof. The
  only "value" is the owner's own fee discount, so no profitable front-run exists. Both transactions
  are atomic with the proof check; a revert leaves the note spent/unspent per normal EVM semantics.

## 4. Flashloan feasibility
- Hypothesis tested: atomic flashloan of 1,000 USDG to deposit a note, split-withdraw, repay.
  **Impossible to profit / unnecessary:** deposit pulls V, split withdrawal returns at most
  `V - pFee` (997.5 USDG at V=1,000), so repayment is short by 2.5 USDG plus flashloan fee and gas.
  No provider/asset/fee can change `V_out = V_in - pFee`.
- Acquisition-only flashloan: buying USDG to create the note is irrelevant because holding the note
  does not produce yield or external claim; the round trip always loses the fee.
- LP/receipt/PT token flashloan: not applicable (no share/receipt token; vault holds quote notes).
- Collateralized loop: not possible (no lending/borrow market around the note).
- Non-atomic substitute: own capital note; still negative. Verdict: **unnecessary/impossible to turn
  positive**, capital loss = pFee + gas. (No Robinhood lender verified, not needed.)

## 5. Minimum capital and loopability
- **All-in minimum at the dossier's PoC scale:** 1,000 USDG note principal + ~$0.087 gas for
  ~2.9M gas at 0.0201 gwei = **~$1,000** — exceeds the $500 wallet budget at full size, but a
  $500-scale note (e.g. 500 USDG) still loses ~1.25 USDG + gas. No size yields positive absolute net.
- **Loopability:** false / 0 profitable loops. Each additional deposit+withdraw round trip loses
  `pFee = floor(amt*50/10000)` (≥ ~0.25% of V) plus gas; no cumulative positive path.
- **Binding constraint:** value conservation and fee floor; execution is capital-inefficient and
  strictly loss-making. Break-even would require pFee = 0 and zero gas, still ≤ 0.
- **Capital at risk:** executing at 1,000 USDG loses 2.5 USDG before gas; bridge/repatriation adds
  ~0.7 USDG + swap/gas; worst-case if withdrawal proof fails after deposit, 1,000 USDG sits in a
  note only spendable with a valid proof (recoverable after regenerating proof at live tree, but
  operational lock risk).

## 6. Maximum profit and siblings
- **Max extractable now: $0.00** (dossier's 0.25% fee saving is a discount on own capital; absolute
  net = -pFee). Arithmetic: `payout = (amt - pFee) + fee = V_out`, `V_out <= V_in`, net = `V_out -
  V_in = -pFee <= 0`; at V=1,000 -> -2.5 USDG; at V=100,000 -> -250 USDG before gas.
- **Live-liquidity cap:** vault holds 21,695.54 USDG ($21.7k), 14.26 ETH ($21.2k), 62.4M SHERWOOD
  (~$5.0k), 2.33 WZEC (~$1.2k at $500), 0.0342 cbBTC ($1.54k), total ≈ $49.4k + WZEC; but none is
  extractable by this bug because withdrawals are limited to the caller's own note.

| Sibling | Chain | Address | Live TVL/liquidity | Est. extractable | Status | Evidence |
|---|---|---|---|---|---|---|
| SherwoodVault (primary) | Robinhood | `0xf540...0736` | ~$49.4k+ | $0 (own-note fee discount only) | live immutable, same bug | raw_rpc_live.json |
| SherwoodVault (ETH) | Ethereum | `0xF5Ba889964FFC6a90797F1fdDA0c8df713281D23` | **1.267727834513 ETH (~$1,881)**, 12 leaves | $0 (same own-note fee formula) | live, fee 50/50, changed vs dossier | ethereum_vault_reads.json |
| Legacy vault | Robinhood | `0xf5Ba889964FFC6a90797F1fdDA0c8df713281D23` | 0.0001 ETH + 0.018668 USDG | dust / $0 | legacy | raw_rpc_live.json |
| Legacy vault | Robinhood | `0xe8843fa56945ebe802d1bad972b02374f5b34a82` | 0.000375333 ETH | dust / $0 | legacy | raw_rpc_live.json |
| qVault | Robinhood | `0x3f1Cc50ee664e82608E9Bb1fAA4c77daF72c0743` | 0.001 ETH | dust / $0 | owner EOAs; no unprivileged path | raw_rpc_live.json |
| RewardClaimer | Robinhood | `0xF7f7aDf0e20E4940Ad5135992cF50e99e06CBfaC` | 0 ETH / 0 USDG (dossier: 0.2458 WZEC) | dust | unverified source | raw_rpc_live.json |
| zkcash program | Solana | `GiZYK8HpC75FGAAamAiJryMrykGQAJ91gEGGtxzgtCmJ` | 15.27069596 SOL in sol_pool PDA (claim) | UNVERIFIED | Rust source unavailable | dossier only |

- Duplicate/overlap check: other EX dossiers on Robinhood Chain are EX-42 Arrowfarm, EX-47 Flock
  Manager, EX-60 GlazeCorp, EX-75 Peeps, EX-76 Vimen; none overlaps Sherwood addresses/protocol.

## 7. Timing, locks and maturity
- No gate, oracle, epoch, role, keeper, or maturity; the bug executes immediately for any owned note
  on a quote asset while the tree root is valid. USDG tree unchanged at nextIndex 690.
- Locks >24h: none. Notes never expire; sealed trees remain spendable via root history. Maturity
  days = 0; maturity date = n/a.
- Dated calendar: T0 now -> bridge/fund USDG (Across ~1s or canonical ~10 min) -> deposit +
  split-withdraw in one script (2 txs, seconds) -> Across USDG→ETH USDC (~8s) -> mainnet USDC→ETH
  (~1 block). No waiting window; and no profit at any date.

## 8. Risk assessment
| Risk | Likelihood | Impact | Mitigation | Residual |
|---|---|---|---|---|
| Smart contract (proof invalid / code guard) | L | M | Fork PASS at live pin; tree/root preflight; immutable verified bytecode | Proof state-specific; regenerate if tree changes |
| Market (USDG depeg / exit spread) | L | M | USDG $1.00003; Across quote 0.0717%; USDG/WETH pool ~$8M | Stablecoin/relay risk |
| Execution (gas/revert/note stuck) | M | M | Dry-run default, preflight checks, atomic transact; proof regen possible | If deposit lands and withdraw proof fails, 1,000 USDG locked until proof fixed |
| MEV/front-running | L | L | No public mempool; proof bound to recipient; replay not stealable | Sequencer ordering; RPC privacy |
| Bridge (Across/canonical) | L | M | Across fill ~8s, min/max limits; canonical 7-day fallback | Bridge/relayer contract or API risk |
| Regulatory/legal (privacy mixer, AML/sanctions) | M | H | Do not operate; no positive economics anyway | Mixer usage may carry legal/sanctions/compliance risk |
| Counterparty/admin | L | L | Vault immutable; admin can change fees/quote list but not code | Admin EOA can disable quotes/fees (not theft) |
| Token/accounting false positive | H | H | Live own-capital fork proves -2.5 USDG absolute; no third-party principal | Dossier's "profit" was an accounting error |

- **Worst-case loss:** executing at 1,000 USDG loses 2.5 USDG fee + ~$0.09 gas + ~0.72 USDG bridge/
  swap ≈ **-$3.3**, or up to 1,000 USDG temporarily locked if a proof fails after deposit. Do not execute.

## 9. Execution package
- `broadcast/README.md` — commands, env names, addresses, expected output, abort conditions,
  explorer/bridge/private-mempool notes.
- `broadcast/foundry.toml` — solc 0.8.24 via_ir.
- `broadcast/gen_fee_proofs.js` — generates random fresh deposit+split-withdrawal proof pair for the
  sender at live USDG tree state and writes `script/FeeProofData.sol` (tested; `process.exit(0)`).
- `broadcast/script/FeeProofData.sol` — default dossier proof constants (overwritten by generator).
- `broadcast/script/FeeUndercharge.s.sol` — preflight checks, approves vault, two `transact` calls.
- `broadcast/submit.sh` — chain-id 4663 check, fee/tree/root preflight, proof regen, dry-run default,
  broadcast only with `CONFIRM_BROADCAST=YES_I_UNDERSTAND_EX43`, public-RPC guard.

Exact commands:
```bash
cd execution-campaign/reports/EX-43-sherwood-fee-undercharge/broadcast
export RPC_URL="https://robinhood-rpc.publicnode.com"   # use trusted RPC for broadcast
export PRIVATE_KEY="<your key>"                         # no keys in files; script derives recipient
bash submit.sh                                          # DRY RUN (default)
CONFIRM_BROADCAST=YES_I_UNDERSTAND_EX43 bash submit.sh  # ACTUAL BROADCAST (loses 2.5 USDG + gas)
```
- Env names only: `RPC_URL`, `PRIVATE_KEY`, optional `RECIPIENT`, `SHERWOOD_NODE_MODULES`,
  `CIRCUIT_BASE`, `OUT_SOL`, `SKIP_PROOF_GEN`, `CONFIRM_BROADCAST`, `ALLOW_PUBLIC_RPC`.
- Dry-run tested against a local anvil fork at pinned block (`evidence/broadcast_dryrun_test.log`):
  simulation produced both `transact` txs; no broadcast; expected 2.5 USDG fee and 997.5 USDG return.
- Abort conditions: chain id != 4663; fee bps != 50; nextIndex != 690; root/known-root mismatch;
  deposit nullifier spent; sender USDG < 1,000; proof generation abort on epoch/nextIndex change;
  public RPC broadcast without explicit override.
- Private-mempool submission: Robinhood has no public mempool/private relay; `RPC_URL` should be
  the sequencer or a trusted private RPC; submit once after dry-run.
- Rollback/exit plan: if deposit tx succeeds and withdrawal tx reverts, the valid note remains in the
  vault; regenerate the proof (or fix fee/root state) and call `transact` again; revoke the max USDG
  allowance to the vault after use. No admin rescue exists for a lost proof.

## 10. Verdict and reasoning
- **NO-GO** (`no_go`), confidence HIGH.
- Decisive numbers: deposit 1,000 USDG -> receive 997.5 USDG; protocol fee 2.5 vs normal 5.0;
  **absolute net -2.5 USDG before gas (-$2.59 after ~$0.087 gas)**; max positive extraction = $0.
  The dossier's `net_usd: 2.5` treated the whale-funded principal as gain; with own capital the sign
  flips. Even at 100,000 USDG, net = -250 USDG + gas/bridge.
- What would change the verdict: a path that debits a third-party note/principal, makes the protocol
  or another user pay the attacker's fee leg, or otherwise yields absolute net > $5 after gas/bridge
  and costs. None exists in the deployed code: value conservation `sumIns + publicAmount = sumOuts`
  plus `publicAmount = extAmount - fee` caps outflow at the input note.
- Residual caveats for parent: Ethereum sibling now holds 1.2677 ETH (dossier stale); Solana zkcash
  not re-audited (source unavailable); both do not flip the verdict.

## 11. Evidence index
- `evidence/raw_rpc_live.json` — pinned block reads, code/codehashes, all `eth_call` raw JSON at
  Robinhood block 143723357.
- `evidence/pinned_block_143723357.json` — raw block header (hash, timestamps, gas limit/base fee).
- `evidence/fork_test_FeeUnderchargeLive.t.sol` / `evidence/fork_test.log` — live-state own-capital
  fork proof at block 143723357 (PASS, -2.5 USDG).
- `evidence/fork_test_GeneratedProof.t.sol` / `evidence/fork_test_generated_proof.log` — fresh
  recipient proof generation PASS at same block.
- `evidence/broadcast_dryrun_test.log` — guarded submit.sh dry-run simulation on anvil fork.
- `evidence/deployed_SherwoodVault.sol` — verified deployed source (fee logic lines 524-571, 861-878).
- `evidence/ethereum_vault_reads.json` — Ethereum sibling at block 26682440: balance 1.267727834513
  ETH, code hash, fees 50/50, tree nextIndex 12/root; logs request failed archive (UNVERIFIED logs).
- `evidence/bridge_quotes.json` — live Across quotes, DefiLlama prices.
- `evidence/calculations.md` — full arithmetic.
- **UNVERIFIED:** (1) Solana zkcash 15.27 SOL claim and unused source path (Rust source unavailable);
  (2) Ethereum vault deposit log/beneficiary history (RPC archive token required; balance directly
  verified); (3) whether the Ethereum 1.2677 ETH is note-backed vs accidental ETH received via
  `receive()` (both do not create a positive path); (4) live bridge execution not broadcast (read-only
  quotes only).
