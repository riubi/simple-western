"""Reading and writing small RGBA PNGs with the standard library only."""

import struct
import zlib


def read_png(path):
    """Returns (width, height, rows of (r, g, b, a) tuples)."""
    data = open(path, 'rb').read()
    assert data[:8] == b'\x89PNG\r\n\x1a\n', path
    pos, idat, palette, alphas = 8, b'', None, None
    while pos < len(data):
        length = struct.unpack('>I', data[pos:pos + 4])[0]
        kind, body = data[pos + 4:pos + 8], data[pos + 8:pos + 8 + length]
        pos += 12 + length
        if kind == b'IHDR':
            width, height, depth, color, _, _, interlace = struct.unpack('>IIBBBBB', body)
        elif kind == b'PLTE':
            palette = body
        elif kind == b'tRNS':
            alphas = body
        elif kind == b'IDAT':
            idat += body
        elif kind == b'IEND':
            break
    assert interlace == 0, 'interlaced PNGs are not supported'
    channels = {0: 1, 2: 3, 3: 1, 4: 2, 6: 4}[color]
    stride = (width * channels * depth + 7) // 8
    step = max(1, channels * depth // 8)
    raw, rows, previous, i = zlib.decompress(idat), [], bytearray(stride), 0
    for _ in range(height):
        kind, line = raw[i], bytearray(raw[i + 1:i + 1 + stride])
        i += 1 + stride
        for x in range(stride):
            a = line[x - step] if x >= step else 0
            b = previous[x]
            c = previous[x - step] if x >= step else 0
            if kind == 1:
                line[x] = (line[x] + a) & 255
            elif kind == 2:
                line[x] = (line[x] + b) & 255
            elif kind == 3:
                line[x] = (line[x] + (a + b) // 2) & 255
            elif kind == 4:
                p = a + b - c
                pa, pb, pc = abs(p - a), abs(p - b), abs(p - c)
                line[x] = (line[x] + (a if pa <= pb and pa <= pc else b if pb <= pc else c)) & 255
        rows.append(bytes(line))
        previous = line
    pixels = []
    for row in rows:
        out = []
        for x in range(width):
            if color == 3:
                per = 8 // depth
                index = (row[x // per] >> (8 - depth * (x % per + 1))) & ((1 << depth) - 1) if depth < 8 else row[x]
                r, g, b = palette[index * 3:index * 3 + 3]
                a = alphas[index] if alphas and index < len(alphas) else 255
            elif color == 6:
                r, g, b, a = row[x * 4:x * 4 + 4]
            elif color == 2:
                (r, g, b), a = row[x * 3:x * 3 + 3], 255
            elif color == 4:
                r = g = b = row[x * 2]
                a = row[x * 2 + 1]
            else:
                r = g = b = row[x]
                a = 255
            out.append((r, g, b, a) if a else (0, 0, 0, 0))
        pixels.append(out)
    return width, height, pixels


def write_png(path, pixels):
    """Writes rows of (r, g, b, a) tuples as an 8-bit RGBA PNG."""
    height, width = len(pixels), len(pixels[0])
    raw = b''.join(b'\x00' + bytes(v for p in row for v in p) for row in pixels)

    def chunk(kind, body):
        return (struct.pack('>I', len(body)) + kind + body
                + struct.pack('>I', zlib.crc32(kind + body) & 0xFFFFFFFF))

    with open(path, 'wb') as file:
        file.write(b'\x89PNG\r\n\x1a\n')
        file.write(chunk(b'IHDR', struct.pack('>IIBBBBB', width, height, 8, 6, 0, 0, 0)))
        file.write(chunk(b'IDAT', zlib.compress(raw, 9)))
        file.write(chunk(b'IEND', b''))
