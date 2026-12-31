# EX-313 MegaChad — calculations (pinned MegaETH block 35,797,100, 2026-12-30T01:28:31Z)

- `MEGACHADNFT` `0x1f1e...6296`, 5,059 bytes, keccak `0x12b3b161...`, owner `0x85bf...370C`; 29 NFTs minted
  (ids 0..28; 39 Transfer logs = 29 mints + 10 secondary transfers, 9 of them deployer distributions, 1 user
  transfer; no marketplace/sale observed).
- Live API read-only: `GET /api/ipfs-mint` = HTTP 405; `POST {}` = HTTP 400 "Missing required fields";
  `POST` with 1 or 2 required fields = HTTP 400. Valid 3-field POST withheld (would trigger mainnet mint).
  Repo `megachadxyz/mega-chad@044aaf5` route `app/api/ipfs-mint/route.ts` confirms no auth, no burn check,
  caller-chosen `burnTxHash` Redis lookup, server `MINTER_PRIVATE_KEY` calls `MEGACHADNFT.mint(burnerAddress, metadataUrl)`.
- Live prices at pin (DefiLlama ETH $1,539.18):
  - Kumbaya V3 1% MC/WETH pool `0x1C08...a78D`: token0 MC, token1 WETH, sqrtPriceX96 `0x0209f793522d329bf512ab`
    → 9.6793557989e-10 WETH/MC = **$1.489827e-6/MC**. Pool balances 86,617,012.888 MC + 0.0836416567 WETH ≈ **$257.78 TVL**.
  - MEGACHAD totalSupply 1,000,000,000; MEGAGOONER totalSupply 3,162,245.000.
  - MegaChadLP `0x437a...1fef`: reserves **840 MC / 42 MG**; TVL ≈ **$0.00250**; MG implied price 20 MC = **$2.9797e-5**.
  - No MEGAGOONER/WETH Kumbaya pool at any fee tier (100/500/3000/10000 all 0x0). DexScreener has 0 pairs.
- Notional avoided burn per API mint: 225,000 MC × $1.489827e-6 = **$0.335211** (not cash; no NFT bids/market).
- Fork at block 35,797,100 (`MegaChadFreshFork.t.sol`):
  - direct attacker `NFT.mint` reverts (onlyOwner); owner-key mint 25 NFTs to attacker succeeds;
    25 NFTs → MOGGER multiplier 11,500 (1.15x).
  - attacker stakes 1,000 MC (with 25 NFTs): totalStaked 1,001 MC, effective 1,151 MC.
  - permissionless `distributeWeeklyRewards()` mints **18,233,354.484938271604938258 MG** backlog
    (lastProcessedWeek 1→33 in simulation; live currentWeek 32, lastProcessedWeek 1).
  - over 7 days attacker earns **8,197,880.926112559127266250 MG**; selling ALL MG into sole MC/MG LP returns
    **839.995683521515285396 MC** (constant-product max 840 MC) = **$0.0012514**; swapping that MC in the 1%
    Kumbaya pool yields **8.03e-7 WETH = $0.001236**.
  - Attacker-side gas ~1.2M gas at 1,000,000 wei/gas (0.001 gwei) = 0.0000012 ETH ≈ **$0.00185–0.009**; fork
    all-ops gas 5,766,504 (mints paid by server). Gas + bridge fixed fees (~$0.03 in + $0.03 out) exceed all exit value.
- Bridge: Relay 0.01 ETH→MegaETH = 0.009881931 ETH (impact −$0.1818, −1.18%); 0.001 ETH = 0.000976427 ETH
  (impact −$0.03635, −2.35%); MegaETH→ETH 0.005 ETH = 0.004979373 ETH (−$0.03176, −0.41%). Canonical
  OP Stack `L1StandardBridge` 0x0CA3...eE75 in / `L2StandardBridge` 0x4200...0010 out (7-day challenge).
- Governance: all protocol contract balances total ≤ 1 MC + 187.83 LP (pair TVL $0.0025) + dust; deployer EOA
  0x85bf holds 77,814,375.28 MC (~$115.93) / 99,336.75 MG, not contract-controlled. Jestermogger proposal path
  is permissionless after becoming weekly top-3 Framemogger burner (needs 1 NFT + burn 4 MC + 1 MG; current
  week 32 top3 are all zero), but has no valuable target; timelock/vote total 1d+3d+1d. Max governance-realizable < $0.003.
- Realizable max now: **$0**. Cumulative reward curve rises in MG but USD exit is capped at 840 MC ≈ $0.001251
  forever; break-even to $5 is impossible; 24h/7d/any horizon never reaches $5. Not economically loopable.
