# EX-402 Fegex P_bc26 TRY reserve arb — broadcast package (NO-GO; demo only)

**Verdict: NO-GO (`no_go`)**. The stale-record bug is real at BSC block 142304660
(hash `0x439cab21a8e2741d54ae61dc43297bc782bed2201d6c3eede7a89c8fad613fc6`), but the
dossier's direction (buy TRY on PancakeSwap -> SELL into Fegex P_bc26) is now unprofitable
and its FIRST SELL **reverts `ERR_MATH_APPROX`** because TRY repriced from 0.0006121 to
0.0019652 BNB/TRY (3.21x) while the stored records stayed `recordToken=707951832946855948`,
`recordWrap=995814709563578`, and fBNB free balance drifted +1.151e11 wei above the record.
The reverse direction (Fegex BUY -> sell TRY on PancakeSwap) yields at most
**+19,202,048,166,693 wei (0.00001920 BNB, $0.00873)** at 0.00015 BNB input (fresh fork),
which is **below gas** (~533,425 exec gas + ~27k intrinsic = ~$0.0127 at live 50,000,000
wei gas price) and far below $5. Absolute free-reserve upper bound in P_bc26 is $1.1617.
Do not broadcast for income; this package is for audit/reproduction only.

## Addresses (BSC, chain id 56)
- FEGexV2 pool P_bc26: `0xbc26Fac021Ee15dEE618c5B67c17a2Fc6eFA430D` (24,558 B, codehash
  `0x96982ea9fe7b660077cc57ef16a0e069d1240231fa3b17024a524bada6ee8c34`)
- Token (TRY, TRYfinance, 18 dec): `0xc12eCeE46ed65D970EE5C899FCC7AE133AfF9b03`
- Wrap (fBNB): `0x87b1AccE6a1958E522233A737313C086551a5c76`
- PancakeSwap Router02: `0x10ED43C718714eb63d5aA57B78B54704E256024E`; WBNB `0xbb4CdB9CBd36B01bD1cBaEBF2De08d9173bc095c`;
  TRY/WBNB pair `0xf4F8758Baa31525760f23E572914d7800e82B52D`
- Explorer: https://bscscan.com/address/0xbc26Fac021Ee15dEE618c5B67c17a2Fc6eFA430D

## Files
- `script/FegexPbc26Demo.s.sol` — preflight checks + `Pbc26ReverseArb` helper deployed inside
  one CREATE tx (constructor makes `extcodehash(msg.sender)==0` pass `noContract`, calls
  `BUY(address,uint256)`, approves Router02 and swaps all TRY to ETH to beneficiary).
  Dry-run by default; broadcasts only when both `CONFIRM_BROADCAST=YES_I_UNDERSTAND_EX402_NO_GO`
  and `PRIVATE_KEY` are set in env.
- `foundry.toml` — solc 0.8.23, no external libs.
- `run.sh` — chain/code/codehash/Token/Wrap/record preflight, dry-run default, explicit broadcast path.
- `submit.sh` — refuses unless confirm phrase, `PRIVATE_KEY`, and `RPC_URL` are in env.
- `tx_unsigned.json` — unsigned CREATE tx template (compiled helper initcode + constructor args)
  and EOA 3-step unsigned calldata templates; not signed, never broadcast by this package.

## Exact commands
```bash
cd execution-campaign/reports/EX-402-fegex-pbc26-try-reserve-arb/broadcast
export RPC_URL="https://bsc-rpc.publicnode.com"   # public preflight; use private RPC for any broadcast
bash run.sh                                        # DRY-RUN preflight + forge simulation; sends nothing
# Optional loss-making demo ONLY after reading REPORT.md:
export PRIVATE_KEY="<from your own env>"           # never commit/echo
CONFIRM_BROADCAST=YES_I_UNDERSTAND_EX402_NO_GO bash submit.sh
```
Optional env vars (names only): `INPUT_WEI` (default 150000000000000 = 0.00015 BNB; capped at
500000000000000 by MAX_IN_RATIO), `BENEFICIARY` (default sender), `RPC_URL`, `PRIVATE_KEY`,
`CONFIRM_BROADCAST`.

## Expected output (dry-run)
`Preflight OK: chain=56 pool=0xbc26Fac...430D size=24558 codehash=0x96982e...8c34 recTRY=707951832946855948 recfBNB=995814709563578 ... gasPriceWei=50000000`
then `DRY_RUN: preflight OK. ... VERDICT NO-GO: dust < $5.` No tx is sent. On armed broadcast a
single CREATE tx deploys the helper and spends `INPUT_WEI`; expected gross loss versus gas+bridge
(order of -$0.01 to -$0.09 depending route/state).

## Abort conditions
- chain id != 56; pool size != 24,558 B or codehash changed; `Token()!=TRY` or `Wrap()!=fBNB`;
  `getBalance(TRY)!=707951832946855948` or `getBalance(fBNB)!=995814709563578` (pool already
  arbed/state changed); `INPUT_WEI` > 500e12 or zero; confirm phrase wrong; `PRIVATE_KEY` missing
  for broadcast; any RPC/decode failure. Additional check: if external TRY/WBNB pair price moves
  back below Fegex record price, re-evaluate before any broadcast.

## Private mempool / ordering
BSC has a public mempool. Use **bloXroute Protect RPC `https://bsc.rpc.blxrbdn.com`** (live
`eth_chainId`=56 verified) as `RPC_URL`; alternative is bloXroute Cloud API `bsc_private_tx` at
`https://api.blxrbdn.com` (Authorization from env, paid/dedicated). Never submit publicly if a
positive edge existed: a copycat can see the constructor `BUY` and race the same stale pool.
Here the max gross is $0.0087 and net-negative, so stolen value is bounded by gas loss.

## Rollback / exit plan
The demo is a single atomic CREATE tx. If it reverts, no state changes and only gas is spent.
If it lands, the helper already sold all TRY for ETH to the beneficiary; there is no residual
position. Worst-case loss = `INPUT_WEI` + gas (at default 0.00015 BNB + ~0.000028 BNB gas =
~$0.081 on BSC) plus any bridge fee if funded from ETH (~$0.030 Relay quote, min 0.001 ETH input).
