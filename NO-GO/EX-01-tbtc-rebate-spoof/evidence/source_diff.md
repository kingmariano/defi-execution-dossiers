# EX-01 source/code verification notes

## Repository vs deployed

- Repo examined (read-only fetch): `threshold-network/tbtc-v2` commit
  `4a06aa25df` (repo HEAD at dossier time). Repo HEAD contains PR #965/commit
  `9c77e32d3c` "fix(bridge,vault): close callback redemption rebate spoof
  primitive", adding:
  - `RebateStaking.rebateAuthorizations` mapping,
    `setRebateAuthorization(address,bool)`,
    `isRebateAuthorized(address,address)` (and reducing `__gap` from 49 to 48).
  - `Redemption.isRebateAuthorizedForRedemption` gate before
    `applyForRebate` (`balanceOwner == redeemer` or authorized).
  - `TBTCVault._unmintAndRedeem` check `decodedRedeemer == redeemer`.
- Deployed contracts at pinned block 26682323:
  - `RebateStaking` proxy `0x0184739C32edc3471D3e4860c8E39a5f3Ff85A45` points
    (EIP-1967 impl slot) to `0x25aAF04229f77A9AE80430b3C89E3455Ab2ec22F`,
    runtime 9400 bytes, sha256 `ceea89703d058135927fa6d79cfff32a29f5ddbce4d32240a0c24dbec012000f`.
    Runtime code selector scan at pin: `applyForRebate` `0xcd2387f6` present;
    `setRebateAuthorization(address,bool)` `0xee0282a0` **absent**;
    `isRebateAuthorized(address,address)` `0x96253dad` **absent**;
    `rebateAuthorizations(address)` `0xdc490043` **absent**. The fix is not
    deployed.
  - `Bridge` proxy `0x5e4861a80B55f035D899f66772117F00FA0E8e7B` points to
    `0xff889b9c66c41ec7943acd362177c381995a95a7`, runtime 23939 bytes,
    sha256 `970107446c1f52fe13878df1c4f99fc2ac794e255256da9760d6fbb20e0a4f8d`;
    links Redemption library `0x1b0534bc3f43b11ebde71f0fc68cf61df4d7e29d`
    runtime 18286 bytes, sha256
    `88f81095726c6487adb42f8de5f8255d016f3cc1b081f1293e9befa5ff2a81f7`.
    Redemption library runtime has `applyForRebate` `0xcd2387f6` present and
    `isRebateAuthorized` `0x96253dad` **absent**.
  - `TBTCVault` `0x9C070027cdC9dc8F82416B2e5314E11DFb4FE3CD` runtime 15123 bytes,
    sha256 `424c2405f60f20933fb13c0477dd71ced9fcc536dac618c9aa954e771b369541`;
    no PR #965 decoded-redeemer check (fork test `test_liveSpoof` succeeds).
  - `TBTC` `0x18084fbA666a33d37592fA2633fD49a74DD93a88` runtime 12877 bytes,
    sha256 `586b8f5bb9ce01b4ec70bc0adb1ffd3480468f8ffcebcc716bd05942fb8724c0`;
    owner = TBTCVault.
  - All runtime code and EIP-1967 slots identical at dossier block 26675098 and
    current pin 26682323.

## Key deployed logic confirmed by fork behavior

`TBTCVault.unmintAndRedeem` → `_unmintAndRedeem(msg.sender, amount, data)` →
`Bank.approveBalanceAndCall(bridge, amount/1e10, data)` →
`Bridge.receiveBalanceApproval(balanceOwner=vault, amount, data)` →
`Redemption.requestRedemption(self, balanceOwner, amount, data)` decodes field 0
as `redeemer`, validates wallet/mainUtxo/output script/dust/pending key, then
computes `treasuryFee = amount / 500` and calls
`RebateStaking.applyForRebate(redeemer, treasuryFee, TreasuryFeeType.Redemption)`.
No `redeemer == balanceOwner` or authorization check exists in deployed
Redemption/TBTCVault; RebateStaking has no auth mapping. The fork test at block
26682323 shows `treasuryFee=0` for the attacker request and victim rebate
decrease by exactly 2,480,000 sat; canonical request pays full fee.

## Caveat

The dossier's quoted line numbers ("deployed Redemption.sol lines 533-545") refer
to the verified source; we verified behavior on deployed bytecode via fork and
selector scan rather than relying on line numbers. Repo HEAD source is not the
deployed source; do not use repo HEAD to judge on-chain fix state.
