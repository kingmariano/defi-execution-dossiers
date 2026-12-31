# EX-435 duplicate / sibling / overlap check

## Dossier index and prior reports

- `pocs/INDEX.csv`: only one row matches xApp/CrossFi/EX-435 — line 436:
  `EX-435,xApp,CrossFi,10748935,...`. No other dossier in the published index references
  `0xBA9826C8`, `StakingRewardsNative`, `0xae5BcC...`, `xapp`, or CrossFi.
- Execution reports `execution-campaign/reports/*`: prior folders;
  no REPORT.md mentions `xApp`, `xapp`, `CrossFi`, or `StakingRewardsNative` (fresh grep).
  No prior EX report targets any of the three xApp staking contracts or the two LP pairs.
- Same-family check (distinct targets, do not double-count):
  - **EX-347 Ether Share stale snapshot** — related "stale state" class, unrelated target/chain.
  - No other published report targets this xApp/CrossFi reward-transfer path.

## Same-protocol / same-deployer sibling scan

Independent fresh scan (`sibling_scan.py` → `sibling_deployer_scan_fresh.json`) re-derived all
268 CREATE addresses of deployer/owner `0x840ac87f01256245bcd56be53a49445bc4b64eaa` from nonces
0..267 (RLP+keccak; sanity-checked nonces 15/16/45/46/245 against known addresses), read Cosmos
auth for all 268, and read xApp LP pair `balanceOf` for every contract with code at height
10,748,935:

| Sibling | Chain | Address | Code / state | LP balance at pin | Extractable status |
|---|---|---|---|---|---|
| Staking lpXFI v1 | CrossFi | `0x96500a433E0b67B3438cf01677E38c9EFDeF4a56` | 13,853 B, code hash `0x1e5b2d8a...`; native XFI 404.990618372674090989; periodFinish 1,753,784,617 (2025-07-29) | lpXFI 209,156,172,827,230,342,846 | **Not affected by receipt-transfer bug**: source uses `userVariables[account].balanceLP`, not ERC20 `balanceOf`; fresh address has zero balanceLP/rewards. Latent `compoundBP` phantom-share issue only; reward period ended. |
| StakingRewardsNative lpUSD (EX-435) | CrossFi | `0xBA9826C84304118bd444EFC6980753aA8083b4A4` | 7,927 B, code hash `0xec77897a...`; native XFI 145.502950933785081638 | lpUSD 85,076,665,833,395 (= receipt supply) | **Vulnerable** receipt-transfer path; this EX-435 target. |
| Staking lpXFI v2 | CrossFi | `0x85ad90c682c732648335367fd49bfaaf4dfd77d4` | 15,329 B, code hash `0xe1e747e4...`; native XFI 1.0; periodFinish 1,763,803,401 (2025-11-22) | lpXFI 651,817,029,228,866,340,487 | Same `Staking` accounting family as v1 (uses `userVariables`), receipt transfer does not confer claim; only 1 XFI and expired period. |
| Other deployer-created contracts | CrossFi | 34 contracts (37 total with code; 26 code-hash clusters) | No xApp LP balance (`lpUSD=0, lpXFI=0` for all 34) | 0 | No other value-holding xApp staking family found. |

## Cross-chain / protocol siblings

- DefiLlama `/protocol/xapp` (id 6131) lists only chain **CrossFi**; historical adapter
  `tokensAndOwners` only targets `0x90b71b...`/`0x96500a...` and `0xae5BcC...`/`0xBA9826...`.
- xApp staking contracts are single-chain, non-proxy, no bridge/OFT/message logic.
- xSwap factory `0x3ca837...` has exactly 14 pairs at pin (`allPairs` slot 3 = 14; all pairs
  runtime code hash `0x94422c...`). Sibling pairs with WXFI were checked for exit liquidity:
  only USDC/WXFI (`0x8d1a...`), XUSD/WXFI (`0x90b7...`), and WETH/WXFI (`0xbbf79...`) have
  priced/observable external value; remaining tokens are FOMO (`0x608a...`), BZR (`0xf11c...`),
  a 14.24-supply XUSD clone (`0x979b...`), and four 806-byte-proxy bridged tokens with no
  DefiLlama price/verified exit (details in `exit_liquidity_fresh.json`).

## Conclusion

No duplicate GO/NO-GO exists for this target. Same-class overlaps on other protocols/chains
are distinct and not double-counted. No cross-chain xApp sibling found.
