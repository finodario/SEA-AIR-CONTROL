import json, math, os, time, pathlib, msvcrt
from websockets.sync.client import connect
root=pathlib.Path(__file__).parent
out=root/'ships.tsv'
heartbeat=root/'ais-heartbeat.txt'
lock=open(root/'ais-receiver.lock','a+b')
try:
    lock.seek(0)
    if not lock.read(1): lock.write(b'0');lock.flush()
    lock.seek(0);msvcrt.locking(lock.fileno(),msvcrt.LK_NBLCK,1)
except OSError: raise SystemExit(0)
ships={}
def active():
    try: return time.time()-heartbeat.stat().st_mtime<180
    except OSError: return False
def save(status, loc=None):
    loc = loc if loc is not None else center()
    now=time.time()
    for m in list(ships):
        if now-ships[m][4]>1800: del ships[m]
    rows=[status, f'ZONE|{loc[0]:.2f}|{loc[1]:.2f}|{loc[2]}']
    for m,(name,la,lo,h,seen) in ships.items():
        heading='' if h is None else format(h, '.1f')
        rows.append(f'{m}|{name}|{la:.6f}|{lo:.6f}|{heading}|{seen:.0f}')
    tmp=root/'ships-persistent.tmp'
    try:
        tmp.write_text('\n'.join(rows)+'\n',encoding='utf-8')
        tmp.replace(out)
    except OSError: pass
def center():
    try:
        for line in (root/'center.tsv').read_text(encoding='utf-8-sig').splitlines():
            if line.startswith('CENTER|'):
                _,la,lo,_,_,rad=line.split('|'); radius=int(rad)
                if radius in (50,100,200,250,400): return float(la),float(lo),radius
    except (OSError,ValueError): pass
    return 37.50,15.08,200
def subscription(key,lat,lon,radius):
    dy=radius/111.2;dx=radius/(111.2*math.cos(math.radians(lat)))
    west, east = lon-dx, lon+dx
    if west < -180:
        intervals = [(west+360, 180), (-180, east)]
    elif east > 180:
        intervals = [(west, 180), (-180, east-360)]
    else:
        intervals = [(west, east)]
    boxes = [[[lat-dy, left], [lat+dy, right]] for left, right in intervals]
    return {'APIKey':key,'BoundingBoxes':boxes,
        'FilterMessageTypes':['PositionReport','StandardClassBPositionReport','ExtendedClassBPositionReport','ShipStaticData','StaticDataReport']}
def ingest(d):
    typ=d.get('MessageType')
    meta=d.get('MetaData') or {}
    msg=(d.get('Message') or {}).get(typ,{})
    m=str(meta.get('MMSI',msg.get('UserID','')))
    if not m.isdigit(): return False
    old=ships.get(m)
    name=str(meta.get('ShipName') or msg.get('Name') or (msg.get('ReportA') or {}).get('Name') or '').strip(' @')
    name=''.join(c for c in name if 32<=ord(c)<=126 and c not in '|[]#')
    name=name or (old[0] if old else m)
    if typ not in ('PositionReport','StandardClassBPositionReport','ExtendedClassBPositionReport'):
        if old: ships[m]=(name,*old[1:])
        return False
    la=meta.get('Latitude',msg.get('Latitude'));lo=meta.get('Longitude',msg.get('Longitude'))
    if not isinstance(la,(int,float)) or not isinstance(lo,(int,float)) or not (-90<=la<=90 and -180<=lo<=180): return False
    h=msg.get('TrueHeading',511)
    if not isinstance(h,(int,float)) or not 0<=h<360: h=msg.get('Cog')
    if not isinstance(h,(int,float)) or not 0<=h<360:h=None
    ships[m]=(name,la,lo,h,time.time())
    return True
key=os.environ.get('AISSTREAM_API_KEY')
if not key: save('AIS KEY REQUIRED');raise SystemExit(1)
delay=5
previous=None
while active():
    loc=center()
    if loc!=previous:
        ships.clear(); previous=loc; delay=5
    save('AIS CONNECTING',loc)
    try:
        with connect('wss://stream.aisstream.io/v0/stream',open_timeout=25,close_timeout=2,compression=None,ping_interval=20,ping_timeout=20) as ws:
            ws.send(json.dumps(subscription(key,*loc)))
            save('AIS CONNECTED / WAITING',loc)
            last_msg=time.monotonic();last_write=0
            status='AIS CONNECTED / WAITING'
            while active():
                if center()!=loc: break
                try: raw=ws.recv(timeout=5)
                except TimeoutError:
                    if time.monotonic()-last_msg>120: raise TimeoutError('no AIS messages')
                else:
                    try: d=json.loads(raw)
                    except (ValueError, TypeError): continue
                    if not isinstance(d, dict): continue
                    if 'error' in d or 'Error' in d: raise RuntimeError('subscription rejected')
                    last_msg=time.monotonic()
                    if ingest(d): status='AIS LIVE';delay=5
                if time.monotonic()-last_write>=2:
                    save(status,loc);last_write=time.monotonic()
        delay=5
    except Exception as e:
        save('AIS RETRY ('+type(e).__name__+')',loc)
        until=time.monotonic()+delay
        while active() and center()==loc and time.monotonic()<until:time.sleep(1)
        delay=min(delay*2,60)
ships.clear()
save('AIS STOPPED')
