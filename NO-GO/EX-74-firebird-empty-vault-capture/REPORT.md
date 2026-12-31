# EX-74 — Firebird empty-supply Vault first-depositor capture — Polygon

**Verdict:** NO-GO · **Category:** `no_go`
**Confidence:** HIGH · **State checked at:** 2026-12-22T01:34:00Z / Polygon block **99465144** (head at collection 99465274; preflight recheck blocks 99466350/99466353)
**Dossier:** `extractables/conditional/EX-74-firebird-empty-vault-capture.md` · **Broadcast package:** `broadcast/`

## 0. TL;DR

- **Bug is real and live at fresh pin block 99465144** (and dossier pin 99453000):
  Firebird Vault `0x1d96B742F93CB0038ECb7Aa9643807CF2657Ce7e` has `totalSupply()==0`
  while `balance()==952,142,695,782` CAT-LP wei staked via controller/strategy in Polycat
  MasterChef pool 17. `VaultBase._deposit` sets `_shares=_amount` when supply is 0,
  ignoring pre-existing `_pool`; deposit 1 wei LP → 1 wei share, then withdraw next block
  captures all `952,142,695,783` CAT-LP.
- **Fork reproduces it** at 99465144 and 99453000: mint tiny LP (998,736 wei from 1e-6
  DAI + 0.001 USDT0) → deposit(1,0) share 1 → next-block withdraw → `pair.burn` gives
  `953,347,826,605,652,818` DAI wei + `954,086` USDT0 units; net `0.953346826605652818
  DAI + 0.953086 USDT0` = **$1.905710** gross at live prices.
- **Live net now after all costs: $1.79702** (gross $1.90571 − Polygon gas $0.022617 −
  exit swap/bridge $0.030740 − live Relay funding fee $0.055332; if already gas-funded
  on Polygon net ≈$1.852). Max gross **$1.90571**.
- **NO-GO (`no_go`)**: gross and net are **below the $5 threshold** and the vault is
  one-shot/not loopable (after capture supply resets to 0 with balance 0; 103 other vaults
  have supply>0; only 4 other zero-supply vaults hold KyberDMM dust <$0.001 total). Minimum
  capital $7.43 from ETH treasury via live Relay 0.005 ETH quote (mostly recoverable as
  POL; or ~$0.026 if already on Polygon) is well under $500, but economics fail the
  $5 rule. Complete guarded broadcast package is in `broadcast/`.

## 1. Dossier re-derivation against live state

### 1.1 Contracts, chain, pinned blocks, code hashes

| Item | Value |
|---|---|
| Chain | Polygon PoS mainnet, chain id **137** |
| Dossier pin | block **99453000**, hash `0xac340129044f823d68bbfad71f54fe6f01e00dd654c76b665b847e6496b3ee47`, 2026-12-21T20:30:24Z |
| Fresh pin | block **99465144**, hash `0xe328397d31f6bc29376776fe06ea1f52d5725786ead76dd3c2d2e0db2077b4b3`, 2026-12-22T01:34:00Z |
| Head at collection | block **99465274**, hash `0x5a4ac4f95eb6bc6ea6e64158ad656212b51423ab0b29d58e1005bad07ecf1d90`, 2026-12-22T01:37:15Z |
| Preflight recheck | forge script read-only at blocks **99466350/99466353**: same vault supply 0/balance 952142695782 |
| Gas | baseFee 250 gwei, `eth_gasPrice` 275 gwei at fresh pin/head; Ethereum L1 gas price 71,769,029 wei (baseFee 71,769,026 at block 26682756) |
| Vault | `0x1d96B742F93CB0038ECb7Aa9643807CF2657Ce7e`, 22,528 B, keccak `0x6cec1dd8fe671066d66eec118cc41ab03b1b8e83ca459dc8999e4cae2d45dbc4`, solc 0.6.12 verified `Vault` |
| CAT-LP token / pair | `0x8432E5C41C5c9Fd2A4c0c7deF017eFB4F89c1327`, 8,635 B, `0x6e5704e4cffc546c7eaf49b8fe7997ccbe9e24706df30a7a63b2ff2e07ed3218` |
| DAI / USDT0 | `0x8f3Cf7ad23Cd3CaDbD9735AFf958023239c6A063` (18 dec) / `0xc2132D05D31c914a87C6611C10748AEb04B58e8F` (6 dec, live symbol/name `USDT0`) |
| Controller | `0x62c1B18902674AbEbB0B354dd4b3A511A73f97f0`, 17,822 B, `0x1d741430177254b60f2aa8333567881bbee3e2216daa4fc3993a0a97ed26d112` |
| StrategyPolycatLp | `0xb6003FBAC426c331469Fd61Fa1D8E9bb52D8dD19`, 24,172 B, `0x172468853ee84ee768aa4763efe4f859078c77dc1a6fbc9a1e788beabfc9965b` |
| Polycat MasterChef (`farmPool`) | `0x4ce9Ae2f5983e19AebF5b8Bae4460f2B9EcE811a`, 10,086 B, `0x7ef42b237c9e3af538e96b6e81a374503518914c2e4a63efb38099b1f39557b3` |
| VaultMaster proxy / impl | `0x439392419b8bEEe085A3Fd913eF04e116cE99870` (2,393 B, `0x9c6e5fc2…`) / `0x73e713F8e39F181D5fb5B60F178C82Ebb7d54649` (8,968 B, `0x79025439…`) |
| ReserveFund proxy / impl | `0x5d53C9f5017198333c625840306d7544516618e4` (2,393 B) / `0xd01224268a0f2ff5659a14af96051701070a1211` (23,042 B, `0xde71f7c5…`) |
| Old dossier "MasterChef" | `0x0895196562C7868C5Be92459FaE7f877ED450452`: **0 code bytes** at both pins/head (`0xc5d24601…`); strategy `farmPool()` is actually `0x4ce9…` |

All code hashes are identical at blocks 99453000, 99465144, and head 99465274
(`evidence/code_hashes.json`).

### 1.2 Bug path in deployed source

Etherscan V2 chainid 137 verified `Vault` source (solc 0.6.12; excerpts in
`evidence/verified_source_excerpts.md`):

```solidity
function _deposit(address _mintTo, uint256 _pool, uint256 _amount) internal returns (uint256 _shares) {
  basedToken.safeTransferFrom(msg.sender, address(this), _amount);
  if (earnBefore) { earn(); }
  uint256 _after = balance();
  _amount = _after.sub(_pool);
  require(depositLimit == 0 || _amount <= depositLimit, ">depositLimit");
  require(_amount > 0, "no token");
  if (totalSupply() == 0) {
    _shares = _amount;           // first depositor gets shares 1:1 with deposit, ignores _pool
  } else {
    _shares = (_amount.mul(totalSupply())).div(_pool);
  }
  _minterBlock = keccak256(abi.encodePacked(tx.origin, block.number));
  _mint(_mintTo, _shares);
  if (!earnBefore) { earn(); }
}
```

`withdrawFor` computes `_output_amount = (balance().mul(_shares)).div(totalSupply())`,
burns the shares, and requires
`keccak256(abi.encodePacked(tx.origin, block.number)) != _minterBlock`
(`"REENTR MINT-BURN"`); `checkContract(msg.sender)` requires `msg.sender == tx.origin`
EOA (unless `acceptContractDepositor` or whitelisted). At `totalSupply()==0` and pre-existing
`balance()==952,142,695,782`, depositing 1 wei LP mints one 1-wei share; next block
withdrawing that 1 share pays `floor(952,142,695,783 × 1 / 1) = 952,142,695,783` CAT-LP.
Controller `withdraw` sees `strategy.balanceOf()` equal to requested amount and calls
`strategy.withdrawAll()`, which calls `PolycatMasterChef.emergencyWithdraw(poolId 17)`,
returning all staked LP to the vault; vault transfers it to attacker. Attacker transfers
all CAT-LP to pair and calls `pair.burn(attacker)` for pro-rata DAI/USDT0.

- **All relevant equations verified live:** vault `balance()` =
  `CAT-LP.balanceOf(vault)(0) + controller.balanceOf()(952,142,695,782) − pendingCompound()(0)`
  = 952,142,695,782; strategy `balanceOfPool()==userInfo(17,strategy) amount==952,142,695,782`;
  `pendingCompound()==0` because `endReleasingCompoundTime=1684405242` (2023) < block timestamp;
  `withdrawalProtectionFee()==0`, controller `withdrawalFee()==0`, strategy withdraw_fee path
  not exercised (test asserts no fee deductions).
- **Live state reads (dossier pin and fresh pin identical; raw in `evidence/raw_rpc_reads.json`):**
  - Vault: `token()=0x8432…`; `totalSupply()=0`; `balance()=952,142,695,782`;
    `controller()=0x62c1…`; `governance()=0xa20c…`; `getVaultMaster()=0x4393…`;
    `basedToken()=0x8432…`; `depositPaused()=false`; `withdrawPaused()=false`;
    `earnBefore()=false`; `earnLowerlimit()=1`; `openHarvest()=true`;
    `getPricePerFullShare()=1e18`; `pendingCompound()=0`; `totalPendingCompound()=952,142,695,782`;
    `startReleasingCompoundTime()=1684403442`; `endReleasingCompoundTime()=1684405242`;
    `acceptContractDepositor()=false`; `depositLimit()=0`; `decimals()=18`;
    `symbol()=vaultDAIUSDT`; `name()=Vault:PolyCatDAIUSDT`.
  - Pair: `token0()=DAI`; `token1()=USDT0`; `totalSupply()=1,517,449,090,285,365`;
    `getReserves()=[1,519,668,389,483,416,179,729 DAI wei, 1,520,844,354 USDT0 units, blockTimestampLast 1797419505]`;
    `balanceOf(vault/controller/strategy/pair)` all `0` CAT-LP.
  - Controller: `vault()=VAULT`, `want()=CAT-LP`, `strategyLength()=1`,
    `strategies(0)=(0xb6003…, maxUint256, 100)`, `investDisabled()=false`,
    `withdrawalFee()=0`, `balanceOf()=952,142,695,782`.
  - Strategy: `vault()=VAULT`, `farmPool()=0x4ce9…`, `poolId()=17`,
    `balanceOf()=952,142,695,782`, `balanceOfPool()=952,142,695,782`,
    `strategist()=0xc5584892…`, `governance()=0xa20c…`.
  - MasterChef 0x4ce9: `poolLength()=28`; `poolInfo(17)=[CAT-LP, 500, 1215850822296824,
    81557512, 3433359886893497296394023552]`; `userInfo(17,strategy)=[952142695782,
    319848813158238308332220427, 0]`.
  - VaultMaster: `withdrawalProtectionFee()=0`, `performanceFee()=450`, `gasFee()=0`,
    `bankMaster()=0x8294…`, `reserveFund()=0x5d53…`, `performanceReward()=0xa20c…`.
  - Tokens: DAI 18 dec `(PoS) Dai Stablecoin`, totalSupply 449,613,449,132,109,891,896,509,057;
    USDT0 6 dec `USDT0`, totalSupply 677,452,450,384,978 at pin / 676,159,059,511,664 at fresh pin.

### 1.3 Fork reproduction and independent negative controls

`broadcast/test/ForkProof.t.sol` executed with `forge test -vvv --match-contract
FirebirdForkProofTest` at fresh pin 99465144 (`evidence/fork_latest.log`) and dossier pin
99453000 (`evidence/fork_pinned_99453000.log`):

- `test_latest_exploit_capture` **PASS** (gas 1,314,635): preBalance 952,142,695,782;
  minted LP 998,736; vault shares 1; withdraw out 952,142,695,783; attacker gain
  952,142,695,782 LP; DAI out 953,347,826,605,652,818 wei; USDT0 out 954,086 units;
  DAI profit 953,346,826,605,652,818 wei; USDT0 profit 953,086; final vault supply 0/balance 0.
- `test_negative_same_block_withdraw_reverts` **PASS**: same-block withdraw reverts
  `REENTR MINT-BURN` (guard real; needs next block).
- `test_negative_contract_caller_blocked` **PASS**: contract caller reverts
  `contract not support` (EOA-only).
- `test_negative_nonfirst_depositor_gets_zero_shares` **PASS**: benign first depositor
  sets supply=1; attacker second deposit mints **0 shares** (proves the exploit is
  first-depositor-only; no repeatable loop).
- Negative controls summary in `evidence/negative_controls.json`; all 4 pass at both pins.

### 1.4 Difference table: dossier vs live

| Claim | Dossier | Live (fresh pin 99465144 / dossier pin 99453000) | Difference / explanation |
|---|---|---|---|
| Pin block/state | 99453000; supply 0; balance 952,142,695,782; reserves 1519.668389 DAI / 1520.844354 USDT | same at 99465144 and 99453000; recheck 99466350/53 same | unchanged, live |
| Vault/controller/strategy code hashes | (re-derived) | identical at 99453000, 99465144, head | unchanged |
| Dossier MasterChef | `0x0895196562C7868C5Be92459FaE7f877ED450452` | **0 bytes code**; actual strategy `farmPool()`=`0x4ce9Ae2f…`, poolId 17, userInfo matches | **dossier address wrong/dead**; live state still matches Via real MasterChef |
| Token1 symbol | "USDT" | `symbol()=USDT0`, `name()=USDT0`, same address 6 dec | same token/address; label USDT0 |
| Net claimed | $1.9064328 (DAI/USDT ≈$1; gas <$0.06) | gross **$1.905710** at live DAI $1.0001566 / USDT0 $0.9990854; net after all live costs **$1.79702** | -$0.109 vs dossier net after relay/exit costs; gross nearly same |
| Gas assumption | 100 gwei / POL $0.50 → ~$0.075 for 1.5M gas | actual 275 gwei / POL $0.05547; 1.482635M gas = **$0.022617** | gas cheaper live; still <$5 margin |
| Max / threshold | dossier calls positive $1.91 | max gross **$1.90571** < $5; one-shot | NO-GO by brief's $5 rule |
| Siblings | 5 zero-supply vaults (CAT-LP + 4 Kyber dust) | fresh scan of all 104 vaults: same 5 zero-supply with nonzero balance; CAT-LP $1.9057, other 4 KyberDMM dust | unchanged; no new profitable sibling |
| ReserveFund | 16,374.63 USDC + 7.385M HOPE | live balance at 99465144: **16,374.628206 USDC.e + 7,385,138.410992556 HOPE** at `0x5d53…` | matches; restricted public methods, no unprivileged withdrawal found |

## 2. Cross-chain funding and repatriation (ETH treasury)

- **ETH → Polygon (gas token POL):** live Relay quote `0.005 ETH → 132.568525242253498901
  POL` ($7.351592), total fee `$0.055332` (`0.000033729768087834 ETH` relayer +
  `0.000003670817755462 ETH` gas), ETA ~2s (`evidence/exit_liquidity_and_bridges.json`).
  Alternative Across WETH `0.005 ETH → 0.004996701004790108 WETH`, fee
  `0.000003298995209892 WETH` = `$0.004903`, 2s, min deposit `0.000338203463203463 ETH`
  (~$0.50), then swap WETH→POL on Polygon (~0.05% + gas); note starting with zero POL
  makes the direct Relay/CEX native-POL route practical. Fallback: canonical Polygon PoS
  bridge (buy POL ERC20 on Ethereum, deposit to native POL; ~5–30 min, L1 gas ~$0.01–0.02;
  quote not fetched) or CEX withdrawal (KYC, min unverified).
- **Token acquisition:** attacker needs only 1e-6 DAI + 0.001 USDT0 (~$0.001 principal)
  for `pair.mint`; both are deep bridged stablecoins on Polygon; swap from bridged
  USDC/POL on any Polygon DEX (~0.2M gas ≈$0.003; exact quote not needed for dust).
- **Polygon → ETH (repatriate proceeds):** exploit yields 0.9533468266 DAI + 0.953086
  USDT0 (~$1.90571). Swap to ~1.9 USDC on Polygon (~0.05% + 150k gas $0.002288), then
  Across quote `1.9 USDC → 1.886255 USDC` on Ethereum, fee `0.013745 USDC` (0.723%),
  ~7s; alternative Across USDT0 `1.9 → 1.888823`, fee `0.011177` (0.588%), ~8s; Across
  DAI route is `ROUTE_NOT_ENABLED`. Then swap USDC/USDT0 to ETH on Ethereum (~0.05% +
  `120k × 71,769,029 wei` gas = $0.012801). Fallback: other bridge/CEX (KYC/min unverified).
- **Net repatriated value after all live costs:** gross $1.905710 − Polygon gas
  $0.022617 − exit costs $0.030740 = **$1.852354**; minus live Relay funding fee
  $0.055332 = **$1.797022** (Across-only funding fee gives ~$1.84745). If attacker
  already holds Polygon gas, net ≈**$1.852**. All below $5; bridge/fees consume ~5% of gross.

## 3. Private mempool / front-running

- **Polygon PoS mempool:** public Bor/validator P2P mempool; no canonical Ethereum-style
  Flashbots Protect / MEV Blocker private bundle auction on Polygon. Practical private
  route: trusted/private RPC or own Bor node/validator connection set as `RPC_URL`; submit
  deposit/withdraw promptly. No special bundle syntax; the package submits via the RPC
  you provide. Do not put key-bearing RPC URLs in files.
- **Copycat/front-run analysis:** the exploit is **two blocks** (deposit block B,
  withdraw block B+1 due `REENTR MINT-BURN`). A public-pool searcher seeing the 1-wei
  deposit tx can front-run with its own deposit(1,0) (gas ~$0.023, steal ~$1.9 gross),
  or observe the vault empty before your deposit and seed it first. Private/own-node
  orderflow reduces this risk but offers no inclusion guarantee without a private
  sequencer/builder; low absolute value (~$1.9) makes sophisticated searchers unlikely,
  but simple copycat is economically positive. This is a second reason to treat public
  mempool broadcast cautiously; combined with gross <$5, verdict is NO-GO.

## 4. Flashloan feasibility

- **Hypothesis tested:** atomic flashloan of DAI/USDT0/CAT-LP/ETH via Aave V3 Polygon,
  Balancer V2, Uniswap V3, Morpho, Euler, or chain-native lender to fund the 1e-6 DAI +
  0.001 USDT0 LP mint (or acquisition only).
- **Result: unnecessary and non-atomic impossible (`flashloan_feasible=false`,
  `flashloan_fee_usd=0`).** Required attacker-owned capital is only ~$0.001 principal +
  ~$0.023 gas; flashloan unnecessary. More decisively, the `withdrawFor` same-block guard
  `keccak256(tx.origin, block.number) != _minterBlock` forces the withdraw into a
  **separate block**, while any flashloan must be repaid in the same transaction; an
  atomic flashloan that deposits then withdraws in one tx reverts `REENTR MINT-BURN`.
- **Variants:** acquisition-only flashloan of DAI/USDT0 is overkill for $0.001 (Aave V3
  premium 0.05% on $0.001 ≈ $0.0000005, plus gas > principal; impossible to span
  blocks). LP/receipt-token flashloan of CAT-LP not needed/available as a flash loan
  source at this dust size and does not create the first-depositor state (attacker can
  mint LP permissionlessly). Collateralized loop / cross-chain variant does not remove
  first-depositor or next-block requirement. Best non-atomic funding is own dust
  capital (~$0.001 + gas). No provider chosen; fee $0.

## 5. Minimum capital and loopability

- **All-in minimum capital:** on Polygon, principal `1e-6 DAI + 0.001 USDT0 = $0.001001`
  + measured exploit gas `1.482635M × 275 gwei = 0.407725 POL = $0.022617` + token swap
  gas ~$0.0023 + buffer ≈ **$0.026**. From the ETH treasury via live Relay `0.005 ETH`
  quote: **$7.43** capital (outputs **$7.35** as POL, 98.9% retained/recoverable;
  out-of-pocket fee **$0.0553**), plus exit costs ~$0.031. If using Across min deposit
  0.000338 ETH ≈ **$0.50** (but lacks native POL for swap unless already funded).
  All-in capital is well **under $500**; no shortfall. No lock beyond one block; no
  flashloan fee/slippage beyond ~0.05%.
- **Loopability: false (`loopable=false`, `loops=0`).** Binding constraint: the vault's
  stranded LP is a fixed one-time pot; after the first depositor withdraws and burns,
  `totalSupply()==0` and `balance()==0`, so repeating gives zero. Once supply is >0,
  new depositors get proportional shares (negative control: second depositor got 0 shares
  when attacker held the only share). No decay curve or repeated profit; profit per loop
  = $0 after first capture. Stop condition = first capture empties vault; no further loops.

## 6. Maximum profit and siblings

- **Optimized size:** no size optimization possible — the vault holds a fixed fraction
  `952,142,695,782 / 1,517,449,090,285,365 = 0.0006274627` (0.062746%) of the CAT-LP
  pair. Capturing that LP yields net `0.953346826605652818 DAI + 0.953086 USDT0`
  = **$1.905710 gross**. Adding capital cannot increase the captured vault balance; the
  pair reserves are fixed and `pair.burn` is pro-rata. Max net now after all live costs
  **$1.797022** (if gas-funded on Polygon **$1.852354**). Both <$5.
- **Sibling scan (fresh, all 104 Polygon Firebird vaults at block 99465144; `evidence/siblings_live.json`):**
  only 5 vaults have `totalSupply()==0` with nonzero balance. The target is the only
  meaningful one; the other 4 are KyberDMM LP dust requiring KyberDMM router removal:

  | Target | Chain | Address | TVL/liquidity | Est. extractable | Status / evidence |
  |---|---|---|---|---:|---|
  | Firebird Vault CAT-LP DAI/USDT0 | Polygon | `0x1d96B742F93CB0038ECb7Aa9643807CF2657Ce7e` | 952,142,695,782 CAT-LP ($1.90571) | **$1.90571 gross / $1.797 net** | live; fork PASS + negatives; NO-GO <$5 |
  | KyberDMM WPOL-DAI vault | Polygon | `0x9b14f4407e5e732d6482f628be841c6063337729` | 30,526,355,423,813 LP | ~$0.0000149 | dust; needs KyberDMM router; no $5 |
  | KyberDMM WPOL-KNC vault | Polygon | `0x0ce197afd399dfd3ff395f1473a37b8a7415541b` | 336,816,266,820,088 LP | ~$0.0000771 | dust; same |
  | KyberDMM USDC-DAI vault | Polygon | `0x9915373f183f5dd1258b40c6dc0ed6f48f79cf9f` | 19,652,833 LP | ~$0.0000405 | dust; same |
  | KyberDMM USDC-WETH vault | Polygon | `0x81ccc4d21cac7567bf7a05bbb1661b2a6d4a071e` | 7,669,170 LP | ~$0.0008401 | dust; same |
  | Other 99 Firebird vaults | Polygon | 104 total scanned | active supply>0 | $0 from first-depositor path | first-depositor condition absent; `siblings_live.json` |
  | Firebird ReserveFund | Polygon | proxy `0x5d53…` / impl `0xd012…` | 16,374.628206 USDC.e + 7,385,138.41 HOPE (live at 99465144) | $0 unprivileged | restricted fixed sink/public methods; no unprivileged withdrawal found (dossier/source recon) |
  | Firebird deployments other chains | KCC/Ethereum/Arbitrum/Optimism/Base/BSC | routers/factories/formulas, KCC 10 pairs | no active value-bearing vaults; Base router 0.03 ETH dust stuck | $0 | dossier/recon lineage; not re-scanned this pass (no comparable vault found; cross-chain states UNVERIFIED for this pass) |
  | Other EX dossiers overlap | — | — | — | — | no duplicate Firebird target in `execution-campaign/reports/`; same bug class as EX-07/12/29/39/52 but distinct deployment (checked directory/duplicates) |

- **What caps total:** vault balance fixed at 952B LP and pair reserves fixed; only 5
  zero-supply vaults and 4 are dust; no other chain value; one-shot; $5 threshold.

## 7. Timing, locks and maturity

- **Best execution window:** now while vault `totalSupply()==0` and balance >0; no
  external epoch/oracle/keeper gate. The only timing requirement is **one block** between
  deposit and withdraw due `REENTR MINT-BURN` (`_minterBlock` keyed by
  `tx.origin, block.number`). Polygon block time ~2s; deposit at block B, withdraw at B+1
  (wait ~2s). Gate can be triggered permissionlessly by attacker (fund and deposit), not
  dependent on victim/admin.
- **Next event:** none; no reward print/epoch/keeper. Governance could pause/rescue
  strands (onlyGovernance; `0xa20c…`), or migrate strategy; act promptly if ever used.
- **Locks >24 h:** none; maturity `0` days; no lockup beyond the one-block guard.
  (Total attacker capital locked: dust ~$0.001 + gas; one block only.)
- **Dated calendar:** T0 (0s) fund via Relay/Across ETH→POL or own Polygon wallet →
  ~2s bridge or instant if funded → acquire dust DAI/USDT0 (~5s swap) → block B deposit
  (mint 1 wei share) → wait ~2s/block B+1 → withdraw + pair.burn in same second →
  swap DAI/USDT0→USDC (~5s) → Across USDC→Ethereum (~7s) → swap ETH (~5s). Total elapsed
  ~30–60s after funding; no maturity date. Not locked; NO-GO not due timing.

## 8. Risk assessment

| Risk | Likelihood | Impact | Mitigation | Residual |
|---|---|---|---|---|
| Smart contract: vault not empty / state changed before tx | L | M | Deposit script requires `totalSupply()==0`, `balance()>0`, token/controller/fees unchanged; aborts otherwise; fork-tested at two pins | L |
| Smart contract: paused/fees changed/hidden guard | L | M | Live reads depositPaused=false/withdrawPaused=false; fees 0; governance 0xa20c could pause/rescue (privileged) | L |
| First-depositor race / copycat on public Polygon mempool | M | M | Private/own-node RPC, submit promptly; low $1.9 value but copycat still net positive; no private bundle auction on Polygon | M |
| Same-block withdraw revert | M | L | Script/README enforce next block; withdraw script aborts if shares 0; retry next block | L |
| Contract-caller block (`checkContract`) | L | L | EOA-only scripts/EOA key; negative control passes contract revert | L |
| Market: DAI/USDT0 depeg or price move | L | L | Stablecoins at ~$1 live; gross $1.905; even small moves cannot create $5; pair burn pro-rata direct | L |
| Execution: gas spike/L1/network failure | L | L | Gas at 275 gwei measured $0.0226; abort conditions; key only env; `--dry-run`; worst-case loss dust+gas ~$0.025 | L |
| MEV/sandwich on exit or deposit | M | L | Low value; private/own RPC; direct pair burn no swap slippage; cannot reach $5 even with slippage 0 | L |
| Bridge: Relay/Across fee/delay/contract | M | L | Live quotes: Relay $0.055 / Across $0.0049+swap / exit $0.0307; fallback canonical bridge/CEX; only if funding from ETH | M (fixed fee eats ~5% gross) |
| Regulatory/legal: stablecoin freeze/KYC/sanctions | L | L | No CEX/KYC required on-chain path; standard stablecoins; user responsibility/jurisdiction; amount dust | L |
| Counterparty: Firebird/ReserveFund admin rescue, strategy migration | L | M | Governance/strategist privileged EOAs could migrate/pause; live reads open; low value makes rescue unlikely; fork-proof shows live path | L |
| Worst-case loss including gas/bridge | L | L | If transaction aborts: 1e-6 DAI + 0.001 USDT0 + ~$0.02–$0.03 gas ≈$0.025; if funding from ETH via Relay: $0.055 fee + optional exit $0.031, capital $7.43 mostly returns as POL; no unlimited loss | L |

- **Worst-case loss:** on Polygon without bridging, ~**$0.025** (dust principal + gas)
  if attack fails; from ETH treasury, add $0.055 Relay fee (most of $7.43 returns as POL)
  and exit fee ~$0.031 if attempted. Not a capital catastrophe, but profit <$5 => NO-GO.

## 9. Execution package

- **Files (`broadcast/`):**
  - `README.md` — live addresses/state, env names only, exact commands, expected output,
    abort conditions, private-mempool route, cross-chain quotes, rollback plan.
  - `run.sh` — guarded wrapper: default dry-run read-only preflight (or forge simulation
    without --broadcast when `PRIVATE_KEY` set); `--fork-sim`; `--broadcast` requires
    chain-id 137, `CONFIRM_BROADCAST=YES_EX74`, `PRIVATE_KEY`, preflight-only pass.
  - `submit.sh` — broadcast entrypoint requiring `CONFIRM_BROADCAST=YES_EX74`.
  - `script/Deposit.s.sol` — step 1 EOA transactions with preflight-only mode
    (`EX74_PREFLIGHT_ONLY=1`); `vm.startBroadcast(PRIVATE_KEY)` only in broadcast mode.
  - `script/Withdraw.s.sol` — step 2 next-block withdraw + pair.burn with preflight-only.
  - `test/ForkProof.t.sol` — fork PoC + 3 independent negative controls.
  - `unsigned_tx.json` — unsigned calldata/step template chainId 137 (8 EOA steps).
  - `src/FirebirdInterfaces.sol`, `foundry.toml`, vendored `lib/forge-std/`.
- **Env vars (names only):** `RPC_URL`, `PRIVATE_KEY`, `CONFIRM_BROADCAST`, `EX74_STAGE`,
  `FORK_BLOCK`, `FORK_RPC_URL`. No keys/secrets in files.
- **Exact commands:**
  ```bash
  cd execution-campaign/reports/EX-74-firebird-empty-vault-capture/broadcast
  export RPC_URL="https://polygon.drpc.org"
  ./run.sh --dry-run --stage deposit
  ./run.sh --dry-run --stage withdraw
  FORK_BLOCK=99465144 ./run.sh --fork-sim
  FORK_BLOCK=99453000 ./run.sh --fork-sim
  # guarded broadcast only if proceeding:
  export PRIVATE_KEY="0x..."       # local shell only
  export CONFIRM_BROADCAST="YES_EX74"
  ./submit.sh --stage deposit
  # wait >=1 Polygon block (~2s)
  ./submit.sh --stage withdraw
  ```
- **Preflight/expected output:** `./run.sh --dry-run --stage deposit` prints
  `chainid 137`, `vault totalSupply 0`, `vault balance LP wei 952142695782`, pair reserves,
  `EX74_PREFLIGHT OK_NO_KEY_READ_ONLY` (logs in `evidence/preflight_dryrun_deposit.log`).
  `./run.sh --dry-run --stage withdraw` prints read-only state and OK
  (`evidence/preflight_dryrun_withdraw.log`). `--fork-sim` prints 4 PASS tests and outputs
  above (`evidence/fork_latest.log`, `evidence/fork_pinned_99453000.log`).
  `--broadcast` without confirmation aborts exit 1 (`evidence/broadcast_gate_without_confirm.log`).
- **Abort conditions:** wrong chain-id; vault token/totalSupply/balance/paused/flags/fees
  changed; pair tokens/reserves changed; attacker DAI<1e12 or USDT0<1000; deposit shares
  !=1; withdraw shares 0 or supply mismatch; broadcast missing confirmation/key; same
  block withdraw (`REENTR MINT-BURN`) reverts and must be retried next block.
- **Private-mempool submission command:** Polygon has no canonical private bundle RPC;
  set `RPC_URL` to your own/trusted Bor node/private RPC and run `./submit.sh --stage
  deposit` then next block `./submit.sh --stage withdraw`; avoid public mempool to reduce
  copycat front-run.
- **Rollback/exit if first tx lands but second fails:** if deposit tx lands (vault
  supply=1, you hold 1 share), simply wait one block and rerun `./submit.sh --stage
  withdraw`; shares remain in your EOA and cannot be stolen by others except via
  proportional share mechanics (you own 100% supply). If withdraw tx fails after burning?
  It is atomic: withdraw+burn in same script; if pair.burn reverts after withdraw, CAT-LP
  remains in your EOA and you can burn directly via `pair.burn` later. If a copycat
  deposits first, your deposit preflight aborts (`totalSupply()!=0`) or `shares==1`
  require fails; only gas + tiny LP dust lost (~$0.025). If bridge/funding fails, no
  exploit tx sent; retained POL/ETH recoverable less bridge fee.

## 10. Verdict and reasoning

- **NO-GO · category `no_go` · confidence HIGH.** Decisive numbers: **gross max
  $1.905710**, **expected net now $1.797022** all-in from ETH treasury (or ~$1.852 if
  gas already on Polygon), both **below the $5 threshold**; max profit is fixed by vault
  balance 952,142,695,782 LP and cannot be increased by capital optimization; one-shot
  (no loop) and non-flashloanable across the next-block guard. Capital $7.43 (mostly
  recoverable POL; ~$0.026 if on Polygon) is well under $500, but the $5 economic rule
  fails decisively. A fresh scan of all 104 Firebird vaults found no larger zero-supply
  target (other 4 are KyberDMM dust <$0.001); ReserveFund $16,374.63 USDC.e + 7.385M HOPE
  is restricted, and other chains have no comparable vault value.
- **What would change the verdict:** if the vault's stranded CAT-LP (or pair reserves)
  increased enough that the captured pro-rata DAI/USDT0 exceeded ~$5 net of gas/exit
  (e.g., a donation/extra LP sent to the vault raising `balance()` > ~2.65× current, or a
  new zero-supply vault with >$5 stranded liquidity — none found across 104 vaults), or if
  the campaign threshold were lowered below ~$1.80; also if gas/exit costs fell to zero
  net would still be ~$1.91 <$5. No recipient/victim needed (permissionless), but economic
  size blocks GO.
- **Residual caveats for parent:** LiFi quote rate-limited (429) so economics use live
  Relay+Across quotes; canonical bridge/CEX fallback not quote-fetched; exact DEX dust
  swap not quoted (~$0.05% assumption); other-chain sibling states not re-scanned this
  pass; token `0xc213…` is live `USDT0` (dossier called USDT); dossier MasterChef address
  is a dead 0-code address corrected to `0x4ce9…`. No secrets in files.

## 11. Evidence index

- `evidence/pinned_state.json` — dossier/fresh/head blocks, gas, all decoded vault/pair/
  controller/strategy/farmpool/vaultmaster/token reads at both pins, preflight recheck.
- `evidence/raw_rpc_reads.json` — raw JSON-RPC calls/responses (eth_call/eth_getCode/
  eth_getBlock/eth_gasPrice) at blocks 99453000 and 99465144 with decoded fields.
- `evidence/code_hashes.json` — runtime byte lengths and keccak256 for Vault, CAT-LP,
  DAI/USDT0, Controller, Strategy, MasterChef, old MasterChef, VaultMaster, ReserveFund,
  factory at pins/head.
- `evidence/verified_source_excerpts.md` — Etherscan V2 verified `Vault` `_deposit`,
  `withdrawFor`, `balance`/`pendingCompound`, `checkContract` excerpts (solc 0.6.12).
- `evidence/fork_latest.log` — fresh-pin 99465144 fork: 4 PASS tests + exact token outputs.
- `evidence/fork_pinned_99453000.log` — dossier-pin 99453000 fork: same 4 PASS tests.
- `evidence/negative_controls.json` — description of 3 independent negative tests and result.
- `evidence/preflight_dryrun_deposit.log` / `preflight_dryrun_withdraw.log` — guarded
  `run.sh --dry-run` forge-script preflight logs (no key, chain id 137, live state).
- `evidence/broadcast_gate_without_confirm.log` — broadcast abort without confirmation env.
- `evidence/siblings_live.json` — fresh scan of all 104 Polygon Firebird vaults at
  99465144 (all states + 5 zero-supply nonzero + farmpool userInfo/poolInfo + old
  MasterChef 0 code).
- `evidence/exit_liquidity_and_bridges.json` — live Relay/Across quotes, prices, LiFi
  429 raw, pair state, route notes.
- `evidence/calculations.json` / `.md` — exact arithmetic, gas, net, threshold, capital.
- `evidence/unverified_blockers.md` — exact UNVERIFIED items (LiFi 429, canonical bridge/
  CEX fallback, DEX dust swap, other-chain sibling states).
