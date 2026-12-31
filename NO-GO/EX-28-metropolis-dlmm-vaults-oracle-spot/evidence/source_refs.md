# EX-28 — Read-only source / PoC references

- Dossier: `extractables/conditional/EX-28-metropolis-dlmm-vaults-oracle-spot.md`
- Original PoC: `research/campaigns/remaining-defi-categories/waves/wave_8/work/metropolis-dlmm-vaults/fuzz/test/MetropolisExploit.t.sol`
- Original PoC output: `research/campaigns/remaining-defi-categories/waves/wave_8/work/metropolis-dlmm-vaults/evidence/poc_exploit_output.log`
- Vault/Strategy/Factory/DexLens source JSON: `research/campaigns/remaining-defi-categories/waves/wave_8/work/metropolis-dlmm-vaults/evidence/oraclevault_source.json`, `strategy_source.json`, `factory_impl_source.json`, `dexlens_weights.json`
- Extracted sources under `research/campaigns/remaining-defi-categories/waves/wave_8/work/metropolis-dlmm-vaults/evidence/{oraclevault_src,strategy_src,factory_src,impl_sources}/`
- Vault inventory: `research/campaigns/remaining-defi-categories/waves/wave_8/work/metropolis-dlmm-vaults/evidence/vaults_full.json` (126 Oracle vaults)
- `pocs/INDEX.csv` row EX-28.

Our independent fork harnesses (minimal Vm interface, no forge-std):
- `evidence/fork_tests/Ex28Live.t.sol` (attack sizes, negative control, probe)
- `evidence/fork_tests/Ex28HelperTest.t.sol` (atomic helper + immediate queue bypass)
- `evidence/fork_tests/Ex28Exit.t.sol` (USSD/USDC LB pair exit/liquidity)
Logs in `evidence/fork_tests/`.
