# Loreum — live 1.3.0 Chamber one-block board takeover + weak ProxyAdmin `CHAMBER_ID` upgrade check drains vault and victim allowance

**Campaign:** remaining-defi-categories · Wave 59 · Agent 16 · Target A (Loreum, queue/audit rank 2929)
**Verdict:** EXTRACTABLE (HIGH) — no EX number assigned (parent assigns from EX-01)
**Chain:** Ethereum mainnet (chain id 1), pinned block **26737028**
**Category / track:** Services / `services-tools`
**PoC:** `research/campaigns/remaining-defi-categories/waves/wave_59/work/loreum/poc/test/LoreumExploit.t.sol`
(`test_poc_one_block_takeover_and_upgrade_drain`, `test_control_non_director_cannot_execute`)
**Evidence:** `research/campaigns/remaining-defi-categories/waves/wave_59/work/loreum/evidence/` (`poc_result.txt`, `poc_local.log`, `src_130/`, RPC/log/source JSONs)

## Summary

Loreum's only live mainnet governance/treasury Chamber is the Factory-created TransparentUpgradeableProxy
`0xe716690d6Ee06e83944B6eECE5ED7888c9dC692E` ("Treasury A", symbol `aLORE`, seats = **1**, quorum = **1**).
Its implementation `0x49479286057636c820b6bEBcc048c17A79C59DB4` returns `VERSION() == "1.3.0"`. This is the
pre-fix implementation behind the 2026-11-10 mainnet deployment: `BoardTypes.SEATING_DELAY = 1` **block**
(block-number clock), with no execution delay. The repository's own post-deployment security review
(`docs/security/review-2026-11-10.md`, **R-1110-C1** "One-block board takeover drains every depositor")
describes exactly this bug; the fix (1.4.0: time-based 2-day seating delay + dropped-seat clock retention)
was committed **after** the mainnet deployment and is **not deployed** (on-chain `VERSION()` is `1.3.0`).

The live Chamber holds **1 LORE** (`totalAssets = 1e18`, `totalSupply = 1e21` shares all held by
`0xE6fB99a9977E92d0608a7DD74795a7EFfb455611`, delegated to seated tokenId 2, seated at block 26383975).
The sole shareholder/director `0xE6fB…` also gave the Chamber an **unlimited LORE allowance**
(`Approval` block 26383811, `allowance(0xE6fB…, Chamber) = 2^256-1`; it has `369,998.999999999999999995 LORE`).

An unprivileged attacker can:

1. Mint one Loreum Explorer NFT (open `publicMint(1)`, 0.05 ETH) — tokenId 71.
2. Acquire > 1 LORE working capital (deposit is returned in the same attack; only held for one block) and
   deposit it into the Chamber (`deposit`) so their share balance exceeds the incumbent's `1e21` delegation.
3. `delegate(tokenId=71, shares)` — tokenId 71 becomes the top (and only) seat; under 1.3.0
   `getSeatedAt(71) = block.number + 1`.
4. Next block, call `submitTransaction` and `executeTransaction` as tokenId 71 (owner = attacker, quorum = 1)
   targeting the Chamber's own `ProxyAdmin` `0x0a1595AD586a8E9A5031f12a3232D0A1F927d349` with
   `upgradeAndCall(Chamber, maliciousImpl, data)`.
5. The ProxyAdmin upgrade guard (`WalletLib.requireChamberUpgrade`) only checks that the new implementation
   has code and that a staticcall to `CHAMBER_ID()` returns `keccak256("loreum.chamber.implementation")`.
   Any attacker-deployed contract can return that constant (source comment explicitly admits "a contract
   that copies the getter can still pass … does not prove bytecode equality"). The malicious implementation
   is installed and, via the upgrade callback, calls `LORE.transferFrom(0xE6fB…, attacker, balance)` using
   the existing max allowance, plus `LORE.transfer(attacker, vaultBalance)`.

**Deterministic PoC result (mainnet fork, block 26737028):**

```
PASS deployed-code fork exploit at block 26737028
deployed VERSION=1.3.0 (vulnerable R-1110-C1 one-block seating delay)
chamber=0xe716690d6ee06e83944b6eece5ed7888c9dc692e
attacker tokenId=71
seatedAt(block)=26737029
vault LORE before=1000000000000000000
victim LORE before=369998999999999999999995
victim max allowance to chamber=yes
attacker final LORE=370001999999999999999995
vault LORE after=0
victim LORE after=0
net exploit gain LORE (after returning 2 LORE modeled capital)=369999999999999999999995
nft mint cost=0.05 ETH; LORE has no DEX pool at pinned block (illiquid)
```

`forge test -vv`: 2 passed, 0 failed in 2.17s (`test_poc_one_block_takeover_and_upgrade_drain` gas
2,148,882; `test_control_non_director_cannot_execute` gas 52,464). The test calls the **deployed contracts**
at their real addresses at pinned block 26737028; it does not compile or deploy a model of Chamber.

## Protocol / chain / addresses

| Role | Address | Evidence |
|---|---|---|
| LORE token (vault asset) | `0x7756D245527F5f8925A537be509BF54feb2FdC99` | Verified `LoreumToken` v0.8.19; block 18579189; owner Team Safe; totalSupply 9.97M, maxSupply 100M; no DEX pool (UniV2/V3/Sushi getPair/getPool = 0) |
| LoreumNFT (membership) | `0xB99DEdbDe082B8Be86f06449f2fC7b9FED044E15` | Verified `LoreumNFT` v0.8.17; name Loreum Explorers; totalSupply 70; `mintCost = 0.05 ETH`; open `publicMint(uint8)` |
| Team Safe (LORE owner, Factory owner) | `0x5d45A213B2B6259F0b3c116a8907B56AB5E22095` | Safe proxy singleton `0xd9Db270c1B5E3Bd161E8c8503c55cEABe709552`; threshold 2/7; modules `[]`; holds 7,000,000 LORE + 0.055 ETH |
| Factory | `0x35977d540799db1e8910C00F476a879E2c0e1a24` | Verified `Factory` v0.8.30; creation block 26379502 tx `0xc860c4e7…`; implementation `0x4947…`; owner Team Safe; one `ChamberCreated` log block 26379881 tx `0x74075235…` |
| Chamber implementation | `0x49479286057636c820b6bEBcc048c17A79C59DB4` | Verified `Chamber` v0.8.30; creation block 26379502 tx `0xd85c5c43…`; **`VERSION() == "1.3.0"`**; constructor `_disableInitializers()` |
| BoardLib | `0x5ed9315ab0274B0C546b71ed5a7ABE9982FF1E8D` | Verified library code size 8,742; linked into impl |
| WalletLib | `0x5F1469E20Ed5b6B96891CdFA0902d8E412951ED2` | Verified library code size 4,031; linked into impl |
| Old Factory (pre-redeploy) | `0x4fd7836c7c3cb0ee140f50eeaecef1cbe19d8b55` | Block 26379469; same runtime hash as current Factory; 0 `ChamberCreated` logs; implementation `0xAABc…` 1.3.0; no funds |
| Old impl/libs | `0xAABc9b2DF2Ed11A3f94b011315Beba0ea7fB7D09`, `0x1a2db387…`, `0xd3a8f3e4…` | Block 26379469; old 1.3.0 set; zero balance |
| **Chamber proxy "Treasury A"** | **`0xe716690d6Ee06e83944B6eECE5ED7888c9dC692E`** | ERC-1967 impl `0x4947…`, admin `0x0a1595AD…`; asset LORE; nft LoreumNFT; `seats=1`, `getQuorum()=1`; `totalAssets=1e18`, `totalSupply=1e21`; top seat tokenId 2 amount `1e21`; owner tokenId 2 `0xE6fB…`; `getSeatedAt(2)=26383975`; shares balance `0xE6fB… = 1e21`; VERSION `1.3.0` |
| ProxyAdmin | `0x0a1595AD586a8E9A5031f12a3232D0A1F927d349` | Created internally by Chamber at block 26379881; `owner() == 0xe716…` |
| Victim allowance holder | `0xE6fB99a9977E92d0608a7DD74795a7EFfb455611` | Holds 370k LORE originally; `balanceOf = 369,998.999999999999999995 LORE`; `approve(Chamber, 2^256-1)` tx `0xfbfebab7…` block 26383811 |
| Deployer | `0x0C6F86b338417B3b7FCB9B344DECC51d072919c9` | 10 mainnet txs; 8 creations (old+new Factory/impl/libs); called `Factory.createChamber` block 26379881 |

Full lineage (including legacy 2023 LORE creator cluster `0x4f3c…` 13 zero-value contracts, NFT creator
`0x7cd2…` 4 contracts, testnet Selopia/Base Sepolia factories/registry/mock chambers) is in
`addresses/loreum.json` and the result `address_discovery.lineage`.

## Root cause (deployed 1.3.0 code)

1. **`BoardTypes.SEATING_DELAY = 1` (block-based) and `BoardLib.refreshSeating`**
   (`src/types/BoardTypes.sol`, `src/libraries/BoardLib.sol` at commit `4598366`/Etherscan verified source):
   a new top-seat tokenId gets `seatedAt = block.number + 1`; `isSeatingMature` is
   `block.number >= seatedAt`. With `seats = 1`, a single top-delegated tokenId is the entire quorum
   (`getQuorum() = 1 + 1*51/100 = 1`). There is no delay on `executeTransaction`.
2. **`Chamber._validateTransaction` / `WalletLib.requireChamberUpgrade`**:
   a transaction to the Chamber's ProxyAdmin is accepted when it calls `upgradeAndCall(proxy, impl, data)`
   with `proxy == address(this)`, `impl.code.length > 0`, and `impl.CHAMBER_ID()` returning the public
   `ChamberId.ID` constant. There is **no code-hash / bytecode-equality check** — the repository comment in
   `ChamberId.sol` says "a contract that copies the getter can still pass: the check rejects non-Chamber
   targets, it does not prove bytecode equality."
3. **Lethal combination with an existing allowance**:
   `0xE6fB…` approved the Chamber for `2^256-1` LORE (standard UX approval). The 1.3.0 code's
   `requireNoThirdPartyPull` blocks direct `LORE.transferFrom` calls by the board, but once the board
   installs its own implementation the new code is no longer bound by that filter and pulls the entire
   approved balance with `transferFrom`.
4. **Why 1.4.0 not live**: `VERSION()` on the live implementation is `1.3.0`. Commit `2eaf1ee` (2026-11-10
   10:40 UTC, "Close the one-block board takeover (R-1110-C1): 2-day seating delay") and `1.4.0` changes
   came after the 2026-11-10 19:43 UTC mainnet factory deployment? (deployment receipt block 26379502
   timestamp 1794253403 = 2026-11-09 19:43:23 UTC; the fix commit is 2026-11-10 10:40:51 UTC). The mainnet
   Factory `implementation()` still points to `0x4947…` (1.3.0).

## Attack path (exact)

1. Attacker EOA/contract mints `LoreumNFT.publicMint(1)` with `msg.value = 0.05 ETH` → tokenId 71
   (block B; open mint, only 70/10,000 minted).
2. Attacker supplies working capital > 1 LORE (in PoC modeled as 2 LORE transferred from Team Safe via
   `vm.prank`; in production obtainable from any holder/OTC — deposit is returned in step 6; no DEX pool
   exists for LORE at pinned block). Attacker `LORE.approve(Chamber, max)` and
   `Chamber.deposit(2e18, attacker)` → receives `> 1e21` shares (ERC-4626 with OZ decimals offset 3).
3. Attacker `Chamber.delegate(71, balanceOf(attacker))`; `0xE6fB…`'s tokenId 2 is displaced from the single
   top seat; `getTop(1)` returns `[71]`; `getSeatedAt(71) == block.number + 1` (B+1).
4. Block B+1: `Chamber.submitTransaction(71, ProxyAdmin, 0, upgradeAndCall(Chamber, MaliciousImpl, drainCalldata), "", 0)`.
   `submitTransaction` auto-confirms with tokenId 71; quorum snapshot = 1.
5. `Chamber.executeTransaction(71, nonce, upgradeAndCall(...))`:
   `_countLiveConfirmFlags == 1 >= required 1`; `_requireChamberUpgrade` passes because `MaliciousImpl`
   returns `keccak256("loreum.chamber.implementation")` from `CHAMBER_ID()`; ProxyAdmin (owner = Chamber)
   calls `TransparentUpgradeableProxy.upgradeToAndCall(MaliciousImpl, drainCalldata)`;
   `MaliciousImpl.drain` runs in the Chamber's context, calls `LORE.transferFrom(0xE6fB…, attacker,
   balanceOf(0xE6fB…))` (max allowance) and `LORE.transfer(attacker, balanceOf(chamber))`.
6. Result: Chamber vault LORE → 0, victim LORE → 0, attacker receives vault 3 LORE (1 original + 2
   deposited) + victim 369,998.999999999999999995 LORE = `370,001.999999999999999995` LORE; net exploit gain
   after returning modeled 2 LORE capital = **`369,999.999999999999999995 LORE`** (1 vault LORE + 369,998.999999999999999995 victim LORE).

Alternative without the upgrade: with tokenId 71 seated, the attacker can simply execute
`LORE.transfer(attacker, vaultBalance)` for the vault's 1 LORE (plus any future deposits), since
`transfer` on the asset is allowed by 1.3.0's filter. The upgrade path is what unlocks the 369,998.999…
LORE allowance.

## Before / after state at pinned block 26737028

| Item | Before | After exploit |
|---|---:|---:|
| Chamber LORE balance / `totalAssets()` | `1,000,000,000,000,000,000` wei (1 LORE) | 0 |
| Chamber share `totalSupply()` | `1,000,000,000,000,000,000,000` (1e21, decimals 21) | unchanged until proxy upgrade |
| Top seat | tokenId 2, amount `1e21`, owner `0xE6fB…`, seatedAt block 26383975 | tokenId 71, owner attacker, seats at block B+1 in 1.3.0 |
| `0xE6fB…` LORE balance | `369,998,999,999,999,999,999,995` wei | 0 |
| `0xE6fB…` allowance to Chamber | `2^256 - 1` | unchanged (spent to 0 via `transferFrom` in drain) |
| Attacker LORE balance | 0 (before modeled 2 LORE capital) | `370,001,999,999,999,999,999,995` wei |
| Net attacker LORE gain (vs 2 LORE modeled capital) | — | `369,999,999,999,999,999,999,995` wei LORE |
| Chamber implementation | `0x4947…` VERSION 1.3.0 | attacker `MaliciousImpl` (ProxyAdmin upgrade) |

## Economics

- **Required capital:** ~1 LORE + 1 wei minimum deposit to exceed incumbent `1e21` shares (deposit is
  returned inside the drain; actually attacker needs > 1 LORE because 1 LORE deposited mints about
  `1e21 + 1000` shares with decimals offset; 2 LORE used in PoC for margin). It must be held for **one
  block** between deposit/delegate and submit/execute (1.3.0 block delay). Plus **0.05 ETH** membership
  NFT mint (`LoreumNFT.mintCost`) paid to NFT owner EOA, and gas.
- **Gas:** fork test used `2,148,882` gas for the entire exploit (mint + deposit + delegate + submit +
  execute/upgrade/drain). At block 26737028 `baseFeePerGas = 302,488,920` wei (~0.3025 gwei); with 1 gwei
  priority, ~`0.002799 ETH`. NFT mint 0.05 ETH. Total ETH outlay ≈ **0.0528 ETH ≈ $81.25** at pinned ETH
  price `$1,538.78` (`coins.llama.fi` 2026-12-29). The 2 LORE capital is recovered; the NFT is retained.
- **Gross extraction:** `369,999.999999999999999995 LORE` (vault 1 LORE + `0xE6fB…` allowance balance
  369,998.999999999999999995 LORE). This is a direct unprivileged ERC-20 transfer from the victim holder
  and the Chamber vault.
- **Liquidity gate / net USD:** LORE has **no DEX market at pinned block**: UniswapV2
  `getPair(LORE,WETH) = 0`, Sushi `getPair = 0`, UniswapV3 `getPool` fees 3000/10000 = 0,
  Dexscreener/GeckoTerminal/Coins-llama return no pair/price; Transfer history shows only team/investor
  distributions (no router swaps). Therefore immediate USD realization of the stolen LORE is **not
  available on-chain** at snapshot (net_usd = 0 at observable prices; value is 369,999.999… LORE, 3.7% of
  total supply 9.97M / 0.37% of max 100M). The attacker could hold, sell OTC, or wait for future liquidity;
  the exploit itself is complete and directly enriches the attacker in LORE at an ETH outlay of ~$81. This
  liquidity limitation is disclosed rather than hidden; the finding is still an unprivileged value
  extraction (the victim's 370k LORE is transferred to the attacker without any role).
- **Net USD:** 0 at observable snapshot prices (unpriced illiquid token); gross token gain
  369,999.999999999999999995 LORE; ETH cost ~0.0528 ETH (~$81.25). If LORE is valued at even $0.001/LORE
  the gain is ~$370, comfortably covering the ~$81 outlay; any higher OTC valuation is strongly positive.

## Why unprivileged

- No admin/owner/role is used. `Factory.createChamber`/`LoreumNFT.publicMint` are permissionless; the
  membership NFT is open-mint until 10,000. `Chamber.delegate` only requires the caller's own share balance
  and that the NFT exists (`ownerOf(tokenId) != 0/Chamber`); `directorCall` then requires the attacker to
  own the tokenId (it does, freshly minted). Quorum with `seats=1` is 1. Every step is an ordinary
  external call from an unprivileged EOA/contract; the only model input is supplying 2 LORE working
  capital (which is returned) from an existing holder via `vm.prank`.
- Team Safe (2/7, no modules) and LORE owner are not involved.

## PoC / reproduction

```bash
cd [local-workspace]/research/campaigns/remaining-defi-categories/waves/wave_59/work/loreum
ETH_RPC=https://ethereum-rpc.publicnode.com forge test -vv
# or fork-specific:
# forge test --fork-url https://ethereum-rpc.publicnode.com --fork-block-number 26737028 -vv
```

Files:
- `poc/test/LoreumExploit.t.sol` — imports no target source; defines minimal Vm/ERC20/Chamber interfaces and
  calls deployed addresses at block 26737028. `MaliciousImpl` returns `keccak256("loreum.chamber.implementation")`
  from `CHAMBER_ID()` and implements `drain(token,victim,to)` using `transferFrom` + `transfer`.
- `evidence/poc_result.txt` — output of passing test (written by `vm.writeFile`).
- `evidence/poc_local.log` — `forge test -vv` output (2 passed).
- `evidence/src_130/` — exact 1.3.0 source files from repo commit `4598366` (diff vs current `1.4.0`
  shows `SEATING_DELAY=1` block clock vs 2-day time delay + `droppedAt` and removal of
  `requireNoThirdPartyPull`; deployed impl verified source is in `evidence/src_0x494792...json`).
- CI note: verified-source and harness were ready for `ci/ci_heavy.sh --wave 59 --slug loreum --job poc`
  and `poc-retry1`; both GitHub Actions runs concluded `startup_failure` (run ids `52560336146`,
  `52560573981`, no jobs created; same failure observed across other wave 59/58 agents). Per the hybrid
  policy the lightweight fork test was run locally under `flock /tmp/phase6-heavy-1.lock` (`machine:
  prized`), with no CI fuzz claimed. An attempted 64-run fork fuzz test was aborted/removed because the
  shared phase6-heavy-1 lock was held by other agents; deterministic deployed-bytecode PoC is the
  evidence; `fuzzing.used=false` in result JSON.

## Fix / recommendations

1. Upgrade the live mainnet Factory/Chamber to the 1.4.0 implementation (or patch 1.3.0) with the 2-day
   time-based `SEATING_DELAY` and dropped-seat clock; verify `VERSION()` on live proxy after upgrade.
2. Do not rely on `CHAMBER_ID()` alone for ProxyAdmin upgrade authorization: bind the implementation to an
   allowlisted codehash/version registry or make upgrades timelocked + governance-controlled with
   bytecode-hash validation (`_requireChamberUpgrade` currently accepts any contract returning the constant).
3. Have `0xE6fB…` (and any other Chamber users) revoke/limit LORE allowances to the Chamber; unlimited
   approval turns a board compromise into an allowance drain (R-1110-M1). The live Chamber's existing
   max allowance remains a standing risk even after upgrading to 1.4.0 (R-1110-M1 accepted risk in
   1.4.0 means the board can spend approvals; reduce approvals to exact deposit amounts).
4. Consider adding an execution delay / timelock for board spends (especially upgrades) as defense-in-depth.

## Risks / limitations

- The 2 LORE working capital is modeled via `vm.prank` transfer from Team Safe (2 LORE) because LORE has no
  DEX pool at the pinned block; the transfer is returned by the drain, and only 1-block lockup is needed.
  A production attacker would need to source >1 LORE from a holder/OTC or future DEX; the exploit logic is
  deployed-code verified, the capital acquisition is a disclosed gate.
- LORE is illiquid/unpriced at snapshot, so net USD realization is 0/uncertain; gross unprivileged
  extraction is 369,999.999999999999999995 LORE (direct ERC-20 transferFrom of victim allowance + vault
  drain).
- Off-chain frontend/UI, Team Safe signer independence, owner EOA key custody, and future 1.4.0 upgrade are
  out of scope of this finding; see result `classes_tested` for full class coverage.
