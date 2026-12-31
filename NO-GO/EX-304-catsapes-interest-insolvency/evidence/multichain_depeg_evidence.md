# EX-304 exit-asset identity: Kava MultiUSDC is Multichain-bridged and depegged

Checked 2026-12-30 (pin Kava block 24178219 / 24178003). Sources:

1. On-chain metadata/owner (fresh):
   - `0xfA9343C3897324496A05fC75abeD6bAC29f8A40f`: name "USD Coin", symbol "USDC", decimals 6,
     totalSupply 5,270,064.396607, code 7,558 bytes, **owner = `0x639A647fbe20b6c8ac19E48E2de44ea792c62c5C`**.
   - `0x765277EebeCA2e31912C9946eAe1021199B39C61` (DAI) and `0xB44a9B6905aF7c801311e8F4E76932ee959c663C`
     (USDT) have the **same owner** and same 7,558-byte runtime code (all Multichain anyToken contract).
   - Owner `0x639A...2c5C` is a Multichain router-type contract (35,477-byte code; selectors include
     routing/mint-burn functions) and holds 0 MultiUSDC, 0 native KAVA and 0 genuine USDt.
   - Pool 2 of MasterChef (lpToken `0xfA93...`) holds 95,183,183 units; pool 1 holds 1,008,632,007,521,851,693
     DAI units; pool 3 holds 1,552,397 USDT units.
2. Multichain identity / bridge status:
   - Multichain (Anyswap) integration with Kava (Medium, 2022-06-13) lists exactly these three addresses as
     bridged USDC/USDT/DAI on Kava.
   - Multichain service halted 2023-07-07 after ~$126M bridge drain; ceased operations 2023-07-14
     (Web3 Graveyard / Multichain timeline; Multichain official: "bridge transactions will be stuck on
     source chains"). No redemption mechanism operates; Circle has no obligation for bridged MultiUSDC.
   - Blockspot.io token page: "Multichain Bridged USDC (Kava) ... $0.0217 last pool price ... pool is too
     small for a reliable price" and describes the Multichain collapse.
3. Live exit market at pin (fresh on-chain reserves, see kava_pools_state_pin_24178003.json):
   - Dexscreener /tokens/0xfA93... shows 30 Kava pairs, total Kava liquidity ~$1,267 (USDC side), all pools
     price MultiUSDC around **$0.0185–$0.0205**.
   - Independently valued pools (WKAVA = $0.02685 from CoinGecko / genuine USDt/WKAVA pool; LION = $0.008334
     from LION/USDt pool; LINE = $4.503 from LINE/USDt pool; TIGER = $4.711 via TIGER/LION pool) imply
     **$0.0183–$0.0186 per MultiUSDC**; best pool $0.018594 (LINE pool). The axlUSDC pool implies only $0.00682.
   - MultiDAI implied ~$0.0013–$0.00145; MultiUSDT ~$0.00150 (tiny Kava pools only).
   - Pool2 LP token is also not accepted at $1 by Kava DeFi: Kava Lend `hard` params (api.kava.io/kava/hard/v1beta1/params)
     show `erc20/multichain/usdc` borrow_limit.maximum_limit = 0 and loan_to_value = 0 (same for multichain/usdt);
     Pinjam app shows multiusdc "Cannot be used as collateral; Borrowing this asset is not enabled"; Kava Help Center
     supported-assets list omits Multichain USDC. No lending/oracle $1 exit.
4. Conclusion: the dossier valued 95.183183 MultiUSDC at $1 and claimed ~$95.18 profit. Correct realizable value
   is ~$1.77 gross for the full drain if principal is free (or ~$1.41 upper bound after the flash fee and the
   DAI/USDC pool arb), before any bridge cost. This is decisively < $5.
