#!/usr/bin/env python3
"""Read-only preflight for EX-413 Santa Browser Aptos reward-ledger inflation (NO-GO)."""
import json, os, sys, urllib.request

BASE = os.environ.get("APTOS_REST_URL", "https://fullnode.mainnet.aptoslabs.com/v1").rstrip("/")
PKG = "0xa9bb3bd182a7b4d632c24299cbd0435450aca66a2180c1617ee823a66ec37266"
EXPECTED_DIGEST = "1F919A7E8D1FEFF8A4B6D3B2EE2F9BA5BA61208AE92EB71D58519A448001E628"

def get(path):
    with urllib.request.urlopen(BASE + path, timeout=30) as r:
        return json.load(r)

def main():
    print("[EX-413] read-only preflight (no signing, no broadcast)")
    ledger = get("")
    print(f"ledger_version={ledger.get('ledger_version')} block_height={ledger.get('block_height')}")
    acct = get(f"/accounts/{PKG}")
    print(f"package_account_sequence={acct.get('sequence_number')} auth_key={acct.get('authentication_key')}")
    resources = get(f"/accounts/{PKG}/resources?limit=1000")
    by = {x["type"]: x["data"] for x in resources}
    rm = by.get(f"{PKG}::reward_management::RewardManagement", {})
    cc = by.get(f"{PKG}::reward_tracking::ConversionConfig", {})
    ar = by.get(f"{PKG}::admin_delegation::AdminRegistry", {})
    pkgs = [p for r in resources if r["type"] == "0x1::code::PackageRegistry" for p in r["data"]["packages"]]
    pkg = next((p for p in pkgs if p.get("name") == "rewards_system"), {})
    print(f"package_upgrade_number={pkg.get('upgrade_number')} modules={len(pkg.get('modules', []))} source_digest={pkg.get('source_digest')}")
    print(f"reward_management.paused={rm.get('paused')} total_coins_distributed={rm.get('total_coins_distributed')} transfer_processed_events={rm.get('events', {}).get('transfer_processed_events', {}).get('counter')}")
    print(f"conversion_config.supported_coins={cc.get('supported_coins')} global_pause={cc.get('global_pause')}")
    print(f"admin_registry.total_admins={ar.get('total_admins')}")
    print("EXPECTED: supported_coins=[] and total_coins_distributed=0 => no permissionless coin payout path; DO NOT BROADCAST (NO-GO).")
    assert pkg.get("name") == "rewards_system", "package missing/upgraded/renamed"
    assert pkg.get("source_digest") == EXPECTED_DIGEST, "source_digest changed from audited version"
    assert cc.get("supported_coins") == [], "supported_coins changed; re-audit before any action"
    assert rm.get("total_coins_distributed") == "0", "state changed; re-audit"
    return 0

if __name__ == "__main__":
    sys.exit(main())
