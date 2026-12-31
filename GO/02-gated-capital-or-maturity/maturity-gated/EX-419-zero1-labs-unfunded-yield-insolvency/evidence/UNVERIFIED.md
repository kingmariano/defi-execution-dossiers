# UNVERIFIED / forward-looking items — EX-419

- **Future gas/base fee at 2027-09-30 maturity**: current pin gas price 0.366 gwei and 1.2M gas conservative budget; exact 2027 gas is UNVERIFIED. A 10x gas spike raises gas cost from ~$0.70 to ~$7.00, still leaving ~$64 net; a 100x spike (~$70) would consume nearly all profit — monitor before claim.
- **Future Uniswap V3 DEAI/WETH liquidity and DEAI price at maturity (273.93 days)**: current pool has 21,298,462.52 DEAI / 1.49585 WETH, fee 3000; fork-proven roundtrip today returns +$71.30 net. Future price/liquidity is UNVERIFIED and is the main market risk. If DEAI drops >~14% in USD or liquidity is removed, net can go negative.
- **Vault solvency at maturity / other stakers' claims**: Vault3 currently holds 5,422,482.72 DEAI, enough for our ~222,302 DEAI interest several times over, and claims continue (365 DEAI, 55,723 DEAI, 115,458 DEAI on 27/23/14 Dec). Other stakers or the owner could drain the vault before maturity; real-time monitoring is required. Future state UNVERIFIED.
- **Owner action**: owner EOA 0xFA330... last tx Aug 7 2026 and deployer last tx Sep 23 2026 (dormant ~4-5 months), but ProxyAdmin/owner can call rescueERC20Token, setVestingStop, setLockPeriod, setApy without timelock. Future owner action UNVERIFIED.
- **Vault4 implementation source** is unverified on Etherscan (only bytecode/ABI/behavior from fork test); Vault4 is not used in the recommended path (DailyVesting v3 is verified source).
- **Exact raw slot 0x6b56ee02 meaning on Vault4** differs from balance-implied withdrawn by constant 935,896.09134 DEAI; not material to the verified DailyVesting v3 path.
- **DEX/CEX repat**: Ethereum mainnet only; no bridge/CEX dependency for DEAI->ETH (Uniswap V3 swap + WETH unwrap). No CEX listing verified.
