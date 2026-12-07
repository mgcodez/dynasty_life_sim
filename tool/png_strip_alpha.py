"""Rewrite an 8-bit RGBA PNG as 24-bit RGB PNG (lossless; alpha dropped)."""
import struct, sys, zlib

def chunks(data):
    i = 8
    while i < len(data):
        n = struct.unpack('>I', data[i:i+4])[0]
        yield data[i+4:i+8], data[i+8:i+8+n]
        i += 12 + n

def convert(path):
    data = open(path, 'rb').read()
    idat = b''; w = h = None
    for typ, body in chunks(data):
        if typ == b'IHDR':
            w, h, depth, ctype = struct.unpack('>IIBB', body[:10])
            if ctype == 2: print('already RGB', path); return
            assert depth == 8 and ctype == 6, (path, depth, ctype)
        elif typ == b'IDAT':
            idat += body
    raw = zlib.decompress(idat)
    bpp, stride = 4, w * 4
    prev = bytearray(stride); out = bytearray()
    pos = 0; alpha_min = 255
    for _ in range(h):
        f = raw[pos]; line = bytearray(raw[pos+1:pos+1+stride]); pos += 1 + stride
        if f == 1:
            for x in range(bpp, stride): line[x] = (line[x] + line[x-bpp]) & 255
        elif f == 2:
            for x in range(stride): line[x] = (line[x] + prev[x]) & 255
        elif f == 3:
            for x in range(stride):
                a = line[x-bpp] if x >= bpp else 0
                line[x] = (line[x] + ((a + prev[x]) >> 1)) & 255
        elif f == 4:
            for x in range(stride):
                a = line[x-bpp] if x >= bpp else 0; b = prev[x]; c = prev[x-bpp] if x >= bpp else 0
                p = a + b - c; pa, pb, pc = abs(p-a), abs(p-b), abs(p-c)
                pr = a if (pa <= pb and pa <= pc) else (b if pb <= pc else c)
                line[x] = (line[x] + pr) & 255
        alpha_min = min(alpha_min, min(line[3::4]))
        rgb = bytearray(w * 3); rgb[0::3] = line[0::4]; rgb[1::3] = line[1::4]; rgb[2::3] = line[2::4]
        out += b'\x00' + rgb; prev = line
    def chunk(t, b): return struct.pack('>I', len(b)) + t + b + struct.pack('>I', zlib.crc32(t + b) & 0xffffffff)
    png = b'\x89PNG\r\n\x1a\n' + chunk(b'IHDR', struct.pack('>IIBBBBB', w, h, 8, 2, 0, 0, 0)) \
        + chunk(b'IDAT', zlib.compress(bytes(out), 9)) + chunk(b'IEND', b'')
    open(path, 'wb').write(png)
    print(f'RGB  {path}  (min alpha was {alpha_min})')

for p in sys.argv[1:]: convert(p)
