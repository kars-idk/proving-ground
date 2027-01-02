#!/usr/bin/env python3
"""Export the project with the official Godot exporter, put the data into the
Android shell taken from a known-good APK, set the version and sign it.
usage: build_apk.py GODOT_BIN SHELL_APK KEY_PEM OUT_APK VERSION_NAME VERSION_CODE"""
import sys, os, io, struct, zipfile, hashlib, zlib, subprocess, tempfile
from cryptography import x509
from cryptography.hazmat.primitives import hashes, serialization
from cryptography.hazmat.primitives.asymmetric import padding

godot, shell, keyp, outp, vname, vcode = sys.argv[1:]
project = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))

with tempfile.TemporaryDirectory() as tmp:
    pack = os.path.join(tmp, 'game.zip')
    r = subprocess.run([godot, '--headless', '--path', project, '--export-pack', 'Android', pack],
                       capture_output=True, text=True, timeout=600)
    log = r.stdout + r.stderr
    errors = [l for l in log.splitlines() if 'ERROR' in l]
    if r.returncode or errors or not os.path.exists(pack):
        sys.exit('export failed:\n' + log[-4000:])
    g = zipfile.ZipFile(pack)
    game = {n: g.read(n) for n in g.namelist()}
for need in ('project.binary', 'main.tscn.remap', 'scripts/main.gdc'):
    assert need in game, need
assert not any(n.startswith(('tests/', 'tools/')) for n in game)

src = zipfile.ZipFile(shell); raw = open(shell, 'rb').read()

def stored(i):
    n, e = struct.unpack_from('<HH', raw, i.header_offset + 26)
    s = i.header_offset + 30 + n + e
    return raw[s:s + i.compress_size]

def deflate(d):
    c = zlib.compressobj(9, zlib.DEFLATED, -15)
    return c.compress(d) + c.flush()

def pack_index(old):
    base = struct.unpack_from('<Q', old, 32)[0]
    out = bytearray(old[:base]) + struct.pack('<I', len(game))
    for path, data in game.items():
        q = path.encode(); q += b'\0' * (-len(q) % 4)
        out += struct.pack('<I', len(q)) + q + struct.pack('<QQ', 0, len(data))
        out += hashlib.md5(data).digest() + struct.pack('<I', 0)
    return bytes(out)

def set_version(x):
    """Change versionName and versionCode in the binary AndroidManifest."""
    b = bytearray(x)
    assert struct.unpack_from('<H', b, 8)[0] == 0x0001          # string pool
    psize, count = struct.unpack_from('<II', b, 12)
    flags, start = struct.unpack_from('<II', b, 24)
    utf8 = flags & 0x100
    offs = struct.unpack_from('<%dI' % count, b, 8 + 28)
    def where(k):
        p = 8 + start + offs[k]
        if utf8:
            return p + 2, b[p + 1], 'utf-8'
        return p + 2, struct.unpack_from('<H', b, p)[0] * 2, 'utf-16le'
    text = []
    for k in range(count):
        p, n, enc = where(k); text.append(bytes(b[p:p + n]).decode(enc))
    pos = 8 + psize; resmap = []; done = set()
    while pos < len(b):
        kind, hsize, size = struct.unpack_from('<HHI', b, pos)
        if kind == 0x0180:
            resmap = struct.unpack_from('<%dI' % ((size - hsize) // 4), b, pos + hsize)
        if kind == 0x0102 and text[struct.unpack_from('<I', b, pos + 20)[0]] == 'manifest':
            astart, asize, acount = struct.unpack_from('<HHH', b, pos + 24)
            for a in range(acount):
                q = pos + 16 + astart + a * asize
                name = struct.unpack_from('<I', b, q + 4)[0]
                rid = resmap[name] if name < len(resmap) else 0
                if rid == 0x0101021b:                            # versionCode
                    struct.pack_into('<I', b, q + 16, int(vcode)); done.add('code')
                if rid == 0x0101021c:                            # versionName
                    k = struct.unpack_from('<I', b, q + 16)[0]
                    p, n, enc = where(k); new = vname.encode(enc)
                    assert len(new) == n, 'version name must keep its length'
                    b[p:p + n] = new; done.add('name')
        pos += size
    assert done == {'code', 'name'}, done
    return bytes(b)

NAME = "Kiki's Trail"

def set_label(x):
    """Rename the app in resources.arsc: a UTF-16 string, new name no longer than the old one."""
    old = 'Proving Ground'
    find = struct.pack('<H', len(old)) + old.encode('utf-16le') + b'\0\0'
    assert x.count(find) >= 1, 'app name not found'
    new = struct.pack('<H', len(NAME)) + NAME.encode('utf-16le') + b'\0\0'
    assert len(new) <= len(find)
    return x.replace(find, new + b'\0' * (len(find) - len(new)))

def set_icon(name, x):
    """Put the game's picture in place of each launcher icon, at the same size."""
    from PIL import Image, ImageDraw
    size = Image.open(io.BytesIO(x)).size
    base = os.path.basename(name)
    if base == 'icon_monochrome.webp':
        im = Image.new('RGBA', size, (0, 0, 0, 0))
        d = ImageDraw.Draw(im)
        w = size[0]
        d.ellipse([w * .36, w * .34, w * .64, w * .68], fill=(255, 255, 255, 255))
        d.chord([w * .30, w * .24, w * .70, w * .54], 180, 360, fill=(255, 255, 255, 255))
    else:
        art = {'icon.webp': 'icon.png', 'icon_background.webp': 'icon_bg.png',
               'splash_icon.webp': 'icon_bg.png', 'icon_foreground.webp': 'icon_fg.png'}[base]
        source = Image.open(os.path.join(project, 'art', art)).convert('RGBA')
        if art == 'icon.png':
            source = Image.open(os.path.join(project, 'art', 'kiki', 'cover.jpg')).crop((145, 0, 765, 620)).convert('RGBA')
        im = source.resize(size, Image.LANCZOS)
    out = io.BytesIO()
    im.save(out, 'WEBP', lossless=False, quality=92)
    return out.getvalue()

entries = []
def add(name, method, data):
    entries.append((name, method, zlib.crc32(data), data if method == 0 else deflate(data), len(data)))

for i in src.infolist():
    n = i.filename
    if n.startswith('META-INF/') and n.rsplit('.', 1)[-1] in ('SF', 'RSA', 'MF'):
        continue
    if n.startswith('assets/') and not n.startswith('assets/dexopt/') and n not in ('assets/_cl_', 'assets/assets.sparsepck'):
        continue                                                 # old game data
    if n == 'assets/assets.sparsepck':
        add(n, i.compress_type, pack_index(src.read(n)))
    elif n == 'AndroidManifest.xml':
        add(n, i.compress_type, set_version(src.read(n)))
    elif n == 'resources.arsc':
        add(n, i.compress_type, set_label(src.read(n)))
    elif n.startswith('res/') and os.path.basename(n) in ('icon.webp', 'icon_background.webp',
            'icon_foreground.webp', 'icon_monochrome.webp', 'splash_icon.webp'):
        add(n, i.compress_type, set_icon(n, src.read(n)))
    else:
        entries.append((n, i.compress_type, i.CRC, stored(i), i.file_size))
for path, data in game.items():
    add('assets/' + path, 8, data)

body = bytearray(); cd = bytearray()
for n, m, crc, data, size in entries:
    nb = n.encode(); off = len(body); extra = b''
    if m == 0:
        al = 16384 if n.endswith('.so') else 4
        extra = b'\0' * ((-(off + 30 + len(nb))) % al)
    body += struct.pack('<IHHHHHIIIHH', 0x04034b50, 20, 0x800, m, 0, 0x5b9b, crc, len(data), size, len(nb), len(extra)) + nb + extra + data
    cd += struct.pack('<IHHHHHHIIIHHHHHII', 0x02014b50, 20, 20, 0x800, m, 0, 0x5b9b, crc, len(data), size, len(nb), 0, 0, 0, 0, 0, off) + nb
eocd = struct.pack('<IHHHHIIH', 0x06054b50, 0, 0, len(entries), len(entries), len(cd), len(body), 0)

# APK Signature Scheme v2
pem = open(keyp, 'rb').read()
key = serialization.load_pem_private_key(pem, None)
cert = x509.load_pem_x509_certificate(pem[pem.index(b'-----BEGIN CERTIFICATE'):])
lp = lambda b: struct.pack('<I', len(b)) + b
def top(sections):
    ds = []
    for s in sections:
        for k in range(0, len(s), 1 << 20):
            c = bytes(s[k:k + (1 << 20)])
            ds.append(hashlib.sha256(b'\xa5' + struct.pack('<I', len(c)) + c).digest())
    return hashlib.sha256(b'\x5a' + struct.pack('<I', len(ds)) + b''.join(ds)).digest()
digest = top([body, cd, eocd])
der = cert.public_bytes(serialization.Encoding.DER)
signed = lp(lp(struct.pack('<I', 0x0103) + lp(digest))) + lp(lp(der)) + lp(b'')
sig = key.sign(signed, padding.PKCS1v15(), hashes.SHA256())
pub = key.public_key().public_bytes(serialization.Encoding.DER, serialization.PublicFormat.SubjectPublicKeyInfo)
signer = lp(signed) + lp(lp(struct.pack('<I', 0x0103) + lp(sig))) + lp(pub)
v2 = lp(lp(signer))
pair = struct.pack('<QI', len(v2) + 4, 0x7109871a) + v2
size = len(pair) + 8 + 16
block = struct.pack('<Q', size) + pair + struct.pack('<Q', size) + b'APK Sig Block 42'
eocd2 = eocd[:16] + struct.pack('<I', len(body) + len(block)) + eocd[20:]
os.makedirs(os.path.dirname(os.path.abspath(outp)), exist_ok=True)
open(outp, 'wb').write(body + block + cd + eocd2)
assert zipfile.ZipFile(outp).testzip() is None
print('built', outp, vname, vcode, 'entries', len(entries), 'game files', len(game), 'bytes', os.path.getsize(outp))
