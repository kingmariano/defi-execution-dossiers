# Rising Undead — Kava MasterChef pays interest from pool principal (EXTRACTABLE, confidence MEDIUM)

## Protocol / scope
- **Target:** Rising Undead (DefiLlama `rising-undead`, Gaming / `nft-gaming`, queue rank 2119, wave 43 agent 11).
- **Chain:** Kava EVM (chain id 2222), read-only fork at pinned block **24152911** (2026-12-28; block hash `0x...` from archive RPC).
- **Protocol address:** `0xc732471083342a842a728221878327c8DeE8aEDB` (single contract; MasterChef-style 4-pool staking clone).
- **Owner / creator:** EOA `0x63bc7ecd56e364c5ac3c1b2506652b5f72fbb1c7` (nonce 5; created this contract at nonce 0, block 3970013, tx `0x30a29d7b6729c2937bb84b7eb437f00d476eb4c24ad2f910ccd4a6664d4fd62b`). No factory, proxy or other contract family.
- **Verified equivalence:** deployed runtime = 14,431 bytes, keccak `0x0db547d3d8ebd5ad1a3cacfc149460437a8491ca5fcc9342a0e9055b1eba18f3`. Compiled reference `evidence/MasterChef_reference.sol` (solc 0.6.12, optimizer off) gives the same 14,431 bytes; bytes 0..14,388 are byte-identical, only the trailing 42-byte CBOR metadata tail differs (`evidence/equivalence.txt`). Sourcify has no entry (404); identity is proven by bytecode equivalence.

## Bug: interest is paid from contract principal and stale `lastInterestPaidTimestamp` lets a late large deposit capture 31 days of interest
`MasterChef.sol` (reference) `deposit()` lines 1087-1119 calls `payOrLockupPendingToken(_pid)` **before** adding the deposited amount, and `payOrLockupPendingToken()` lines 1158-1192 only refreshes `user.lastInterestPaidTimestamp = block.timestamp` when `pending != 0` (or when harvestable rewards are paid). `getAccInterest()` lines 1194-1206 uses `passedDays * (interestRate*1000/365) * user.amount / 1000 / 100`, where `passedDays` counts whole days since `lastInterestPaidTimestamp`, and `safeTokenTransfer()` line 1208 pays that interest out of `pool.lpToken.balanceOf(address(this))` — i.e. the principal of other stakers / the contract balance. `tokenPerBlock = 0`, so rewards come only from this interest mechanism.

Trigger sequence (reproduced in `work/rising-undead/fuzz/test/RisingUndead.t.sol`):
1. Deposit a **1-unit dust seed** into each relevant pool (pid 0 USDC, pid 1 USDT). This sets `nextHarvestUntil = t0 + 2,678,400` (31 days, `harvestInterval = 2678400`) and `lastInterestPaidTimestamp = t0`.
2. Wait until `t0 + 2,678,400 - 2` seconds (30 days 23:59:58). Whole `passedDays = 30`; pending interest on the 1-unit seed is `floor(30 * 16 * 1 / 100000) = 0`.
3. Deposit the large amount `A` exactly 2 seconds before the harvest interval expires. `payOrLockupPendingToken()` sees `pending == 0` and `canHarvest == false`, so it leaves `lastInterestPaidTimestamp = t0`, while `user.amount` becomes `A + 1`.
4. At `t0 + 2,678,400 + 2` (31 days + 2s), call `deposit(pid, 0)`: `canHarvest == true`; pending is recomputed on the full `A + 1` over 31 whole days and paid from the contract balance (`safeTokenTransfer` pays `min(pending, balance)`).
5. Withdraw `A + 1` principal. The large capital was at risk/locked for only ~4 seconds; only the 1-unit seed waited 31 days.

Concrete values at pinned block 24152911:
- Pool 1 (USDT `0xB44a9B6905aF7c801311e8F4E76932ee959c663C`, 6 decimals, `interestRate = 6`, `perDayInterest = (6*1000)/365 = 16`, `harvestInterval = 2678400`, `depositFeeBP = 0`): contract balance before = **29,000,000 units** (29 anyUSDT). Seed = 1 unit. Large deposit `A = 5,846,774,193` -> `A+1 = 5,846,774,194`; pending = `floor(496 * 5,846,774,194 / 100000) = 29,000,000` units. Interest paid = 29,000,000; contract left = 0 after principal withdrawal. Attacker net = **+29,000,000 units USDT**.
- Pool 0 (USDC `0xfA9343C3897324496A05fC75abeD6bAC29f8A40f`, 6 decimals, `interestRate = 6`, same harvest interval): contract balance before = **900,800 units** (0.9008 anyUSDC). Seed = 1. Large deposit `A = 181,612,903` -> `A+1 = 181,612,904`; pending = `floor(496 * 181,612,904 / 100000) = 900,800` units. Contract left = 0; attacker net = **+900,800 units USDC**.
- Pool 2 (WKAVA) balance 500,000,000,000,000 wei and pool 3 (ETH) balance 0; not profitable/empty.
- Other current state: `tokenPerBlock = 0`, `totalAllocPoint = 400`, pools all `allocPoint=100`, `depositFeeBP=0`; `totalLockedUpRewards = 40,116,000` (already exceeds the 29,000,000 USDT balance, so the contract is already insolvent against existing locked rewards). Owner EOA, no proxy.

## PoC / reproduction
Harness: `research/campaigns/remaining-defi-categories/waves/wave_43/work/rising-undead/fuzz/test/RisingUndead.t.sol`
Run in GitHub Actions CI (job `poc4`, run `52287116044`):
```
cd fuzz && forge test --fork-url https://evm.kava-rpc.com --fork-block-number 24152911 \
  --match-test "test_PoC|testFuzz" -vv
```
Result (artifact `work/rising-undead/ci-artifacts/run-52287116044/audit-ci-w43-rising-undead-poc4/ci-output/rising_poc_fuzz.log`):
- `test_PoC_principalFundedInterestDrain()` PASS — logs `contract_usdt_before=29000000`, `contract_usdc_before=900800`, `usdt_profit_units=29000000`, `usdc_profit_units=900800`, final attacker USDT `10029000000` (initial set 10,000,000,000) and USDC `1000900800` (initial 1,000,000,000); both pool token balances left 0.
- `testFuzz_principalFundedInterest(uint256)` PASS — 1,000/1,000 fuzz runs; asserts `profit == floor(31*16*(large+1)/100000) > 0` for fuzzed large deposit amounts.

## Economics / gate
- **Nominal (DefiLlama face-value) gain:** 29.000000 USDT + 0.900800 USDC = **$29.9008** if the bridged tokens are valued 1:1.
- **Actual market value at audit:** these are Kava Multichain `anyUSDT`/`anyUSDC` (depegged since the 2023 Multichain collapse): DexScreener Kava pools show anyUSDC ≈ $0.0209 (equilibre/surfswap, ~$456/$143 liquidity) and anyUSDT ≈ $0.00154 (elk/surfswap, ~$10 liquidity). Gross market value of the stolen units is therefore about **$0.0635** (29 × $0.00154 + 0.9008 × $0.0209). The 31-day seed locks only 1 unit each (~$0.00002); the large deposits (~5,846.77 anyUSDT ≈ $9.0 market and 181.61 anyUSDC ≈ $3.8 market) are held for only ~4 seconds, so capital opportunity cost is effectively zero; Kava gas at `eth_gasPrice=1 gwei` for ~2×1M gas is ~0.002 KAVA ($0.00005). Realizing the profit in ETH requires selling into thin, depegged DEX liquidity, so USD realization is small and slippage-sensitive; the token-unit extraction itself is deterministic and positive.
- **Gate:** 31-day timing wait for the 1-unit dust seed (can be planted in advance); ~5,846.77 anyUSDT + 181.61 anyUSDC temporary capital for ~4 seconds at the trigger; no flash fee or bridging required for an actor already holding the tokens on Kava. Trigger is exact: seed at `t0`; large deposit at `t0 + 2,678,398`; harvest at `t0 + 2,678,402`; withdraw immediately.

## Why it matters / risks
- All 29 USDT-equivalent and 0.9008 USDC-equivalent remaining in the contract are other users' principal/locked balances; existing `totalLockedUpRewards` already exceeds the balance so those users cannot all be repaid. This is the same deployed MasterChef code family as wave 41 CatsApes and wave 40 Verified Credits; the Kava Multichain tokens are illiquid/depegged, reducing USD severity, but the unprivileged accounting exploit is proven on deployed bytecode.
- No privileged keys or owner action are needed. Fix would require tracking a reward budget/interest from emissions rather than `lpToken.balanceOf(address(this))` and updating `lastInterestPaidTimestamp` on every deposit before amount changes.
