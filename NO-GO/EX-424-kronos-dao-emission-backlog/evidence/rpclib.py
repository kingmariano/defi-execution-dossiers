import json, urllib.request, time

class RPC:
    def __init__(self, url):
        self.url = url
        self.id = 0
    def call(self, method, params):
        self.id += 1
        body = json.dumps({"jsonrpc": "2.0", "id": self.id, "method": method, "params": params}).encode()
        req = urllib.request.Request(self.url, data=body, headers={"Content-Type": "application/json", "User-Agent": "Mozilla/5.0"})
        for attempt in range(4):
            try:
                with urllib.request.urlopen(req, timeout=40) as r:
                    j = json.load(r)
                if "error" in j:
                    raise RuntimeError(f"{method}: {j['error']}")
                return j.get("result")
            except Exception as e:
                if attempt == 3:
                    raise
                time.sleep(1 + attempt)
    def batch(self, calls):
        """calls: list of (method, params). returns list of results (raises on any error)."""
        payload = []
        for i, (m, p) in enumerate(calls):
            payload.append({"jsonrpc": "2.0", "id": i, "method": m, "params": p})
        body = json.dumps(payload).encode()
        req = urllib.request.Request(self.url, data=body, headers={"Content-Type": "application/json", "User-Agent": "Mozilla/5.0"})
        for attempt in range(4):
            try:
                with urllib.request.urlopen(req, timeout=60) as r:
                    arr = json.load(r)
                out = [None]*len(calls)
                for item in arr:
                    if "error" in item:
                        raise RuntimeError(f"batch id {item.get('id')}: {item['error']}")
                    out[item["id"]] = item.get("result")
                return out
            except Exception:
                if attempt == 3:
                    raise
                time.sleep(1 + attempt)

def word(x):
    return hex(x)[2:].rjust(64, "0")

def addrword(a):
    return a.lower().replace("0x", "").rjust(64, "0")

def call(to, data, block="latest"):
    return {"to": to, "data": data}

def sel(sig):
    import hashlib
    # keccak via eth_hash? use pysha3? fallback: implement keccak
    return keccak(sig.encode())[:4].hex()

# minimal keccak-256 (pure python, from pycryptodome unavailable maybe)
def keccak(data):
    try:
        from Crypto.Hash import keccak as _k
        h = _k.new(digest_bits=256); h.update(data); return h.digest()
    except Exception:
        pass
    # pure python keccak
    RC = [0x0000000000000001,0x0000000000008082,0x800000000000808A,0x8000000080008000,
          0x000000000000808B,0x0000000080000001,0x8000000080008081,0x8000000000008009,
          0x000000000000008A,0x0000000000000088,0x0000000080008009,0x000000008000000A,
          0x000000008000808B,0x800000000000008B,0x8000000000008089,0x8000000000008003,
          0x8000000000008002,0x8000000000000080,0x000000000000800A,0x800000008000000A,
          0x8000000080008081,0x8000000000008080,0x0000000080000001,0x8000000080008008]
    ROT = [[0,36,3,41,18],[1,44,10,45,2],[62,6,43,15,61],[28,55,25,21,56],[27,20,39,8,14]]
    def rol(x,n): return ((x<<n)|(x>>(64-n)))&0xFFFFFFFFFFFFFFFF
    rate=136
    data=bytearray(data)
    data.append(0x01)
    while len(data)%rate!=0: data.append(0)
    data[-1]^=0x80
    s=[[0]*5 for _ in range(5)]
    for off in range(0,len(data),rate):
        blk=data[off:off+rate]
        for i in range(rate//8):
            lane=int.from_bytes(blk[i*8:i*8+8],'little')
            s[i%5][i//5]^=lane
        for rnd in range(24):
            C=[s[x][0]^s[x][1]^s[x][2]^s[x][3]^s[x][4] for x in range(5)]
            D=[C[(x-1)%5]^rol(C[(x+1)%5],1) for x in range(5)]
            for x in range(5):
                for y in range(5): s[x][y]^=D[x]
            B=[[0]*5 for _ in range(5)]
            for x in range(5):
                for y in range(5): B[y][(2*x+3*y)%5]=rol(s[x][y],ROT[x][y])
            for x in range(5):
                for y in range(5): s[x][y]=B[x][y]^((~B[(x+1)%5][y])&B[(x+2)%5][y])
            s[0][0]^=RC[rnd]
    out=bytearray()
    for i in range(4):
        out+= s[i%5][i//5].to_bytes(8,'little')
    return bytes(out)

def decode_uint(h):
    if h is None: return None
    return int(h, 16) if isinstance(h, str) else int(h)

def decode_addr(h):
    return "0x" + h[-40:]

if __name__ == "__main__":
    print(keccak(b"balanceOf(address)")[:4].hex())
