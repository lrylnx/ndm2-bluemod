#!/usr/bin/env python3
"""Reject unsupported native instruction layouts before injecting the routing shim."""
import hashlib,struct,sys
from pathlib import Path
expected={0x1000007:'9b22e94aa1d238585c26558599919935c100954fd82ba00d3abe43918147c12b',0x100000c:'1e1f399783e09ba1afebbcf9321d1b0739e3919f77ce948fabf1ff6740132683'}
data=Path(sys.argv[1]).read_bytes()
if data[:4]!=b'\xca\xfe\xba\xbe':raise SystemExit('Unsupported executable container; no changes made.')
seen=set()
for i in range(struct.unpack_from('>I',data,4)[0]):
    cpu,_,off,size,_=struct.unpack_from('>IIIII',data,8+20*i)
    d=data[off:off+size];lc=32;digest=None
    for _ in range(struct.unpack_from('<I',d,16)[0]):
        cmd,n=struct.unpack_from('<II',d,lc)
        if cmd==0x19:
            for k in range(struct.unpack_from('<I',d,lc+64)[0]):
                section=lc+72+k*80
                if d[section:section+16].rstrip(b'\0')==b'__text':
                    _,length,fo=struct.unpack_from('<QQI',d,section+32)
                    digest=hashlib.sha256(d[fo:fo+length]).hexdigest()
        lc+=n
    if cpu not in expected or digest!=expected[cpu]:raise SystemExit(f'Unsupported code layout for architecture {cpu:#x}; stop and re-analyze this version.')
    seen.add(cpu)
if seen!=set(expected):raise SystemExit('Expected both supported architectures; stopping.')
print('Native routing layout verified for arm64 and x86_64.')
