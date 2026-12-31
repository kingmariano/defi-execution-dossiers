# EX-27 — Read-only source / PoC references

These files were read (not modified) from the existing campaign workspace:

- Dossier: `extractables/executable_now/EX-27-sparkswap-sdai-burn-sandwich.md`
- Original PoC: `research/campaigns/remaining-defi-categories/waves/wave_8/work/sparkswap/fuzz/test/ExploitPoC.t.sol`
- Original PoC log: `research/campaigns/remaining-defi-categories/waves/wave_8/work/sparkswap/evidence/forge_exploit_poc.log`
- Original fuzz log: `research/campaigns/remaining-defi-categories/waves/wave_8/work/sparkswap/evidence/forge_exploit_fuzz.log`
- Decompiled target 0x99af: `research/campaigns/remaining-defi-categories/waves/wave_8/work/sparkswap/evidence/decompile/sdai_minters/0x99af6805ae3faca9aec1987b4ba75868291d0dcf/c-decompiled.yul`
- Address/state inventory: `research/campaigns/remaining-defi-categories/waves/wave_8/work/sparkswap/evidence/state/core_pinned_state.json`
- SDAI source: `research/campaigns/remaining-defi-categories/waves/wave_8/work/sparkswap/evidence/contracts/0x30fcb23a906493371b1721c8feb8815804808d74.sol`
- Pair/factory sources under same `evidence/contracts/` directory.
- `pocs/INDEX.csv` row EX-27.

Our own independent fork harness is `evidence/fork_tests/Ex27Live.t.sol` (minimal Vm interface, no forge-std); logs in `evidence/fork_tests/`.
