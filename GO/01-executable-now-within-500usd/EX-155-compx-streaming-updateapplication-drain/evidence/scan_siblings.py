#!/usr/bin/env python3
"""EX-155 sibling scan: all apps created by the 10 Compx stream creators, filter no-OnCompletion
(no 0x3119) non-deleted apps, and check account value. Read-only indexer/algod."""
import json, urllib.request, base64, hashlib, concurrent.futures
IDX = 'https://mainnet-idx.algonode.cloud'; ALG = 'https://mainnet-api.algonode.cloud'
def get(u):
    req = urllib.request.Request(u, headers={'User-Agent': 'Mozilla/5.0'})
    return json.loads(urllib.request.urlopen(req, timeout=30).read())
def app_addr(appid):
    d = hashlib.new('sha512_256', b'appID' + appid.to_bytes(8, 'big')).digest()
    chk = hashlib.new('sha512_256', d).digest()[-4:]
    return base64.b32encode(d + chk).decode().rstrip('=')
def main():
    vs = json.load(open('research/campaigns/remaining-defi-categories/waves/wave_23/work/compx-streaming/data/compx_vuln_summary.json'))
    known = {x['appid'] for x in vs['vulnerable']}
    creators = list(vs['creators'].keys()) if isinstance(vs['creators'], dict) else vs['creators']
    apps = {}
    for cr in creators:
        url = f'{IDX}/v2/applications?creator={cr}&limit=1000'
        while url:
            d = get(url)
            for a in d.get('applications', []):
                apps[a['id']] = {'appid': a['id'], 'creator': cr, 'deleted': a.get('deleted'), 'created': a.get('created-at-round'), 'approval_b64': a.get('params', {}).get('approval-program', '')}
            url = d.get('next')
    cands = []
    for aid, a in apps.items():
        ap = base64.b64decode(a['approval_b64'])
        if a['deleted'] or '3119' in ap.hex(): continue
        a = dict(a); a.update({'ap_len': len(ap), 'sha16': hashlib.sha256(ap).hexdigest()[:16], 'app_account': app_addr(aid)})
        cands.append(a)
    def enrich(a):
        try:
            ac = get(f'{ALG}/v2/accounts/{a["app_account"]}')
            a['algo'] = ac.get('amount', 0); a['min'] = ac.get('min-balance', 0)
            a['assets'] = [(x['asset-id'], x['amount']) for x in ac.get('assets', []) if x['amount'] > 0]
            a['n_assets_total'] = len(ac.get('assets', []))
        except Exception as e: a['account_error'] = str(e)[:100]
        return a
    with concurrent.futures.ThreadPoolExecutor(max_workers=16) as ex: cands = list(ex.map(enrich, cands))
    targets = [a for a in cands if a['appid'] not in known and a.get('n_assets_total', 0) > 0 and a.get('ap_len') in list(range(250, 281)) + [40, 95, 186, 190]]
    print('apps', len(apps), 'no3119 candidates', len(cands), 'new stream-like targets', len(targets))
if __name__ == '__main__': main()
