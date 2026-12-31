# EX-281 Golden Otter Hub daily claim bypass — guarded broadcast package (NO-GO)

**Verdict: NO-GO · Category: `no_go`** — code path is live and fork-proven, but each claim mints 1 BOTR worth ~$1.85e-6 while the claim costs ~$0.00030 in L2 gas + L1 data fee (≈160–170× negative). Provided for audit/reproducibility only.

## Deployments / addresses (pin: World Chain block 39629520, hash `0x647e24ba…ef8c`, ts 2026-12-30T01:37:59Z)
- Daily claim contract `0xE970563e587fD975E38260df145EedA0fFa3341B` (5,590 B, codehash `0x28aea5ba422a783819e3f59c1a7dfd5137f33c46b549117bd861c2c21ed4fd35`; selector `0x752d7b7c`)
- BOTR reward token `0x00471C596755C5EB197a3e43683534b4858C2c0f` (paused=false; DAILY has MINTER_ROLE=true; totalSupply 144,380,102,936,331,319,145,255,304)
- WorldIDRouter proxy `0x17b354dd2595411ff79041f930e491a4df39a278` (verifyProof staticcall failure is ignored)
- BOTR/WLD pair `0x22181A38Dd008Db4CFF15bf4A8C7b95333Db3E05`: reserves 14,517,761.7356 BOTR / 112.0184 WLD; BOTR ≈ $1.84e-6 at WLD $0.2386.
- Claim: 1e18 BOTR per caller per 86,400 s (`lastClaim[msg.sender]`), global cap 20,000e18 BOTR per day (day 20817; stale dailyMinted 15e18 from day 20808 resets on first claim).
- Explorer: https://worldscan.org/address/0xE970563e587fD975E38260df145EedA0fFa3341B ; https://worldscan.org/address/0x00471C596755C5EB197a3e43683534b4858C2c0f

## Environment variables (names only)
- `RPC_URL` — World Chain (chainId 480) HTTP RPC (e.g. `https://worldchain-mainnet.g.alchemy.com/public` or your own/Alchemy private RPC).
- `PRIVATE_KEY` — only read when `CONFIRM_BROADCAST=YES` via `vm.envUint`; dummy key 1 otherwise.
- `CONFIRM_BROADCAST=YES` — explicit gate for broadcast (NOT recommended; negative EV).

## Commands
Dry-run (default; no tx sent, no key needed):
```bash
cd execution-campaign/reports/EX-281-golden-otter-hub-worldid-claim-bypass/broadcast
export RPC_URL="<World Chain RPC>"
./run.sh
```
Broadcast (audit/repro only; NO-GO):
```bash
export RPC_URL="<World Chain RPC>"
export PRIVATE_KEY="<your key from env/secret manager>"
CONFIRM_BROADCAST=YES ./submit.sh --broadcast
```
Preflight/aborts: chainId must be 480; DAILY runtime codehash must equal `0x28aea5ba…fd35`; `submit.sh` checks `cast code` and reads `dailyMinted` (`0x0d5c4430`). Script enforces `require(ok, string(ret))`. Abort if contract codehash changed, `lastClaim[msg.sender]` is within 86400 s, or daily cap reached. Expected dry-run output (simulated at pin): sender BOTR balance +1e18, supply +1e18, `dailyMinted` 1e18, `lastMintDay` 20817; measured gas ~136,449 first call / ~130,079 subsequent fresh callers; 388-byte calldata L1 fee 905,227,438 wei. At current state net = −$0.000315 per claim. Unsigned calldata template in `unsigned_txs.json`; dry-run log in `../evidence/broadcast_dryrun.log`.

## Private mempool / ordering route
World Chain is an OP Stack L2 (chainId 480) with one Alchemy-hosted sequencer, 2 s blocks, OP-standard ordering plus the World Chain Builder / PBH lane (verified World ID tx prioritization). There is no Flashbots Protect or public MEV bundle relay; submit directly to the sequencer RPC (Alchemy endpoint or your own node) and use a single atomic tx. No pending-tx public mempool reordering guarantee; value at risk per claim is only 1 BOTR (~$1.85e-6), below gas, so front-running/copycat impact is economically nil. PBH ordering requires a valid World ID proof (not available to this bypass) and is irrelevant.

## Cross-chain funding / repatriation
- ETH treasury -> World Chain: canonical OP Stack L1StandardBridgeProxy Ethereum `0x470458C91978D2d929704489Ad730DC3E3001113` (`depositETH`/bridge) with OptimismPortalProxy `0xd5ec14a83B7d95BE1E2Ac12523e2dEE12Cbeea6C`; L2StandardBridge `0x4200000000000000000000000000000000000010`. Fill ~2 s + L1 inclusion; L1 gas at 0.0854 gwei (~$0.02 per 150k gas) + L2 gas ~$0.0003. ETH is World Chain gas token. Fallback: Across / Superbridge / Alchemy bridge interface.
- World Chain -> ETH: canonical withdrawal requires prove + 7-day challenge (not economic); use Across fast route = swap BOTR->WLD (only $53.7 pool) -> WLD/USDC ($178k) -> bridge USDC/ETH via Across; fixed bridge/CEX fees (>$0.01) exceed the ~$1.85e-6 reward by orders of magnitude. Net realizable value of one claim = $0.
- Gas token acquisition: World Chain uses ETH itself; bridging ETH via L1StandardBridge or Across.

## Risks / rollback
- No broadcast/sign/transfer was performed. If broadcast accidentally, the tx is a one-way 1 BOTR mint to sender; there is no approval/state to roll back; simply stop using it. Worst-case loss = gas + L1 fee ≈ $0.00032 per claim plus bridge/funding overhead (≫ reward). Owner/deployer `0x8afa0c6a5e5397bcf648487a648a47f25fda28ff` can revoke MINTER_ROLE/pause BOTR/upgrade system at any time; BOTR token paused=false, DAILY minter role true at pin.
- No secrets in files.
