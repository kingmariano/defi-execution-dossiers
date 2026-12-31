# EX-361 — Common Wealth (WLTH) — Base — guarded broadcast package (NO-GO)

**Verdict: NO-GO (`no_go`).** The carry-fee double-payout bug is real and fork-proven at fresh Base block **77062031**: an investor with an ended tSPAX stake who calls `StakingForDiscount.unstake(tSPAX)` gets a fully-accrued `PreviousStake`, raising their historical discount from 633 to 1995 bps; `InvestmentFund.getAvailableFundsDetails` then recomputes the carry fee for already-collected payouts (carryCollected[4..7]=true) and pays **+199.160941 USDC** extra to that investor. **But the path is account-bound (holder-only)**: `unstake()` and `withdraw()` use `msg.sender`; a fresh unprivileged address has `getAvailableFundsDetails=0`, `getPastInvestmentValue(...,70000000)=0`, and both calls revert. Buying/transferring the InvestmentNFT does not transfer historical checkpoints or the staking position. The referenced qualifying holder is `0xA6e5Fde4e6D81FbDa6184cC56E9E031825231d85` (EIP-7702 smart account); a third-party attacker without its key cannot extract anything. Expected net now for an unprivileged attacker = **$0**. See `../REPORT.md`, `../evidence/calculations.json`, `../evidence/fresh_fork.log`.

## Addresses / live pin (Base chain id 8453, block 77062031, timestamp 1798602781 = 2026-12-30T03:53:01Z)

| Role | Address | Live state at pin |
|---|---|---|
| Vulnerable fund (tSPAX) | `0xdddf2D5BD302eBdf72CA29800Cd55B4d27787069` | TransparentUpgradeableProxy runtime 2,227 B codehash `0x4d9be648c5bf39973670d9f8b481d5d0b971e6a2db2deccc6b98cde21c5dd83e`; EIP-1967 impl `0x6a03ef8156ca0d239518b975aa4619729876dd8e` (InvestmentFund v0.8.18, codehash `0x0a0f6f244eb82d6032b3bc61ab456426f7a0ac0fd0ccdecab7ac132e81811d1a`); USDC balance 140,030.123129 USDC; state `FundsDeployed` |
| StakingForDiscount | `0x5E71a0c7022D02639dFfAA386a0044c51b3B339b` | proxy same codehash; impl `0xed7b975a6e1a73122cf30267a597d655a7fc4a8f` (codehash `0xb136e589975ab1dd409c9875342160d043c29a67ceaa5e0fdd75a759e1bed651`); WLTH token `0x99b2...`; MIN_STAKING_DURATION 6 months; DISCOUNT_ACCRUAL_CUTOFF_TIMESTAMP 1770922800 |
| InvestmentNFT (tSPAX) | `0x70D1ba374e89Be5bB863e35E409f4F47af2c8040` | proxy same codehash; impl `0xc175dae30e8194080060ebf6221b1b6810c8afcc` (codehash `0x90b25c0b18b2f7d2d049b14cf6545610165db3c0f63565cf721344a199298824`); holder has 4 NFTs total value 1,012 USDC |
| USDC (fund currency) | `0x833589fCD6eDb6E08f4c7C32D4f71b54bdA02913` | canonical Base USDC, 6 decimals |
| WLTH token | `0x99b2B1A2aDB02B38222ADcD057783D7e5D1FCC7D` | staking token |
| Reference qualifying holder | `0xA6e5Fde4e6D81FbDa6184cC56E9E031825231d85` | code `0xef010069007702764179f14f51cdce752f4f775d74e139` (EIP-7702 delegation to Alchemy SemiModularAccount7702); ended stake 69,950.924 WLTH (value 456.849484 USDC, end 1,795,678,805); avail before 1,262.376219 USDC; userNextPayout=6; global next unlock=8; carryCollected[4..7]=true, 281 investors each |
| Qualifying holder payout | same | fork at pin: unstake → discount 633→1995 bps; avail 1,262.376219→1,461.537160 USDC; withdraw delta 1,461.537160; **extra 199.160941 USDC** |

Explorer links: `https://basescan.org/address/0xdddf2D5BD302eBdf72CA29800Cd55B4d27787069`, `https://basescan.org/address/0x5E71a0c7022D02639dFfAA386a0044c51b3B339b`, `https://basescan.org/address/0x70D1ba374e89Be5bB863e35E409f4F47af2c8040`, `https://basescan.org/address/0xA6e5Fde4e6D81FbDa6184cC56E9E031825231d85`.

## Files

- `script/CommonWealthCarry.s.sol` — Foundry script; read-only preflight by default; broadcast branch uses `vm.startBroadcast(vm.envUint("PRIVATE_KEY"))` and refuses unless the sender has an ended stake + unclaimed entitlement.
- `run.sh` — guarded wrapper; default dry-run (no key read, no tx sent).
- `submit.sh` — explicit broadcast entrypoint requiring double confirmation.
- `unsigned_txs.json` — unsigned tx templates (`unstake(address fund)`, `withdraw()`); no signatures/keys.
- `foundry.toml`, `remappings.txt`, vendored `lib/forge-std/` (unlisted).

## Env vars (names only — never put key values in files)

- `RPC_URL` — Base RPC endpoint (default `https://base-rpc.publicnode.com`).
- `PRIVATE_KEY` — only read in confirmed broadcast branch; must correspond to a qualifying existing investor account (not a fresh attacker). Never printed.
- `CONFIRM_BROADCAST=YES` AND `ALLOW_NOGO_EX361=YES` — both required for any broadcast (NO-GO package).
- `STAGE=unstake|withdraw|both` (optional; default `both` in broadcast).
- `CALLER` — optional dry-run probe address; default zero (no probe), script always logs reference holder state read-only.

## Commands

Default **DRY RUN** (no key read, no tx sent; read-only preflight):

```bash
cd execution-campaign/reports/EX-361-common-wealth-carry-double-payout/broadcast
RPC_URL="https://base-rpc.publicnode.com" ./run.sh
```

Expected output (recorded in `../evidence/broadcast_dryrun.log`):

```
chainid 8453
fund_usdc_balance 140030123129
NO-GO: holder-only path; fresh unprivileged addresses have 0 entitlement
REFERENCE_HOLDER_0xA6e5 0xA6e5...
  stake_amount_wlth 69950924000000000000000
  stake_value_usdc6 456849484
  stake_start 1759390805
  stake_duration 36288000
  stake_ended 1
  nft_value_usdc6 1012000000
  available_usdc6 1262376219
  global_next_unlock 8
  userNextPayout 6
DRY-RUN COMPLETE
```

Optional probe of a fresh address (demonstrates zero entitlement/abort): `CALLER=0x000000000000000000000000000000000000bEEF ./run.sh` (dry-run only logs zero avail/past value).

Broadcast **not recommended** (NO-GO; only an existing qualifying holder key can make it succeed):

```bash
export RPC_URL="https://base-rpc.publicnode.com"
export CONFIRM_BROADCAST="YES"
export ALLOW_NOGO_EX361="YES"
export PRIVATE_KEY="<qualifying investor key in env only>"   # never write to a file/history
export STAGE="both"
./submit.sh --broadcast
```

For the reference holder this would send two sequential txs: `unstake(tSPAX)` then `withdraw()`, paying 1,461.537160 USDC (extra 199.160941 vs pre-unstake entitlement). A fresh wallet aborts preflight (`sender has no staking position in tSPAX`, `sender stake not ended`, or `sender has no unclaimed entitlement`) and never broadcasts.

## Preflight / abort conditions

- Chain id 8453; fund/staking/NFT proxy codehashes equal `H_PROXY`; EIP-1967 impl slots equal the verified impls and impl codehashes match; fund `currentState()==bytes32("FundsDeployed")`; `getPayoutsCount()==8`; `carryCollected(4..7)==true`.
- Sender must have a stake in tSPAX (`stakeDetails(sender,FUND).startTimestamp>0`), stake ended (`start+duration <= block.timestamp`), and `getAvailableFundsDetails(sender).amount > 0`; fund USDC balance ≥ that amount.
- Abort if any codehash/storage/state check fails; no tx in dry-run.

## Private mempool / ordering route

Base mainnet is an OP Stack L2 with a centralized Coinbase sequencer; no public Ethereum-style pending-tx mempool and no verified Flashbots Protect / MEV Blocker / bloXroute / Merkle / Titan private relay for Base at pin. Submit directly to official Base RPC or a private infrastructure RPC/own node with modest priority fee; holder can batch unstake+withdraw via the EIP-7702 smart account or send two sequential txs (package uses forge broadcast batch). Copycat/front-run risk is negligible because `unstake` and `withdraw` are authorized to `msg.sender` (the qualifying holder) only and no swap/AMM is involved; a third party cannot call them for the holder. Worst-case loss is gas (~$0.005–0.01) if a transaction reverts.

## Cross-chain ETH treasury routes / gas token

- **ETH → Base:** canonical OP Stack Base bridge L1StandardBridge `0x3154Cf16ccdb4C6d922629664174b904d80F2C35.depositETH(...)` on Ethereum (L2StandardBridge `0x4200000000000000000000000000000000000010`); ~1–5 min, L1 gas only (~$0.08 at pin) + L2 execution, min any; fallback Relay/Across/LiFi (quotes UNVERIFIED: Relay 429/LiFi 403) or CEX. Base gas token is ETH (same bridge).
- **Base → ETH:** profit asset is USDC; direct USDC transfer from fund on Base, then either canonical Base bridge USDC withdrawal (L2StandardBridge → OptimismPortal `0x49048044D57e1C92A77f79988d21Fa8fAF74E97e`, 7-day challenge + L1 gas), swap USDC→ETH on Base deep Uniswap pools and bridge ETH, or send USDC to a CEX and withdraw (availability/KYC UNVERIFIED). Fast-bridge quotes UNVERIFIED (Relay/LiFi endpoint errors).
- **Net repatriated value:** unprivileged attacker = **$0** (no entitlement, tx reverts). For a qualifying holder, 199.160941 USDC extra is direct USDC from the fund; exit via Base DEX/bridge has negligible slippage at this size (~$199) except fixed bridge/CEX costs.

## Rollback / exit plan

- Unstake is irreversible for the ended position but returns 99% of WLTH principal (fee 1% already sunk) and records `PreviousStake`; if `withdraw` fails after unstake, the increased discount persists and the holder can call `withdraw` later (no loss of principal/entitlement).
- If broadcast from an unqualified wallet (should be blocked by preflight), transactions revert with no token movement; only gas lost (~$0.005).
- If a holder runs `STAGE=both` and the second tx fails due gas/nonce, retry `STAGE=withdraw` after the first confirms; no approvals are needed, no funds are locked beyond the pre-existing stake.
- Do not bridge capital for this NO-GO; no value for a non-holder.
