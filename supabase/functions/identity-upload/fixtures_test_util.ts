// Builds small synthetic JPEG and PNG files with known structure for tests.

const ascii = (s: string) => Array.from(new TextEncoder().encode(s));

function seg(marker: number, payload: number[]): number[] {
  const len = payload.length + 2;
  return [0xff, marker, len >> 8, len & 0xff, ...payload];
}

export const SECRET_GPS = "GPS:31.5204N,74.3587E";

/** Scan data with byte stuffing (FF 00) and a restart marker inside. */
export function scanData(size: number): number[] {
  const data = new Array(size).fill(0x12);
  data[10] = 0xff;
  data[11] = 0x00;
  data[20] = 0xff;
  data[21] = 0xd0;
  return data;
}

export function jpeg(opts: {
  width: number;
  height: number;
  metadata?: boolean;
  scanBytes?: number;
  progressive?: boolean;
  trailing?: boolean;
}): Uint8Array {
  const { width: w, height: h } = opts;
  const meta = opts.metadata ?? true;
  const scan = scanData(opts.scanBytes ?? 12_000);
  const sos = seg(0xda, [3, 1, 0, 2, 0x11, 3, 0x11, 0, 63, 0]);
  const bytes = [
    0xff,
    0xd8,
    ...seg(0xe0, [...ascii("JFIF\0"), 1, 1, 0, 0, 1, 0, 1, 0, 0]),
    ...(meta ? seg(0xe1, [...ascii("Exif\0\0"), ...ascii(SECRET_GPS)]) : []),
    ...(meta ? seg(0xfe, ascii("Taken by Ayesha's phone")) : []),
    ...seg(0xdb, new Array(65).fill(1)),
    ...seg(opts.progressive ? 0xc2 : 0xc0, [
      8,
      h >> 8,
      h & 255,
      w >> 8,
      w & 255,
      3,
      1,
      0x22,
      0,
      2,
      0x11,
      1,
      3,
      0x11,
      1,
    ]),
    ...seg(0xc4, new Array(20).fill(2)),
    ...sos,
    ...scan,
    ...(opts.progressive
      ? [
        ...(meta ? seg(0xe1, [...ascii("http://ns.adobe.com/xap/1.0/\0"), ...ascii(SECRET_GPS)]) : []),
        ...seg(0xc4, new Array(20).fill(3)),
        ...sos,
        ...scan,
      ]
      : []),
    0xff,
    0xd9,
    ...(opts.trailing ? ascii("TRAILING-PAYLOAD") : []),
  ];
  return new Uint8Array(bytes);
}

function chunk(type: string, data: number[]): number[] {
  const len = data.length;
  return [len >>> 24, (len >> 16) & 255, (len >> 8) & 255, len & 255, ...ascii(type), ...data, 0, 0, 0, 0];
}

export function png(
  opts: { width: number; height: number; metadata?: boolean; idatBytes?: number },
): Uint8Array {
  const { width: w, height: h } = opts;
  const be32 = (n: number) => [n >>> 24, (n >> 16) & 255, (n >> 8) & 255, n & 255];
  const meta = opts.metadata ?? true;
  return new Uint8Array([
    0x89,
    0x50,
    0x4e,
    0x47,
    0x0d,
    0x0a,
    0x1a,
    0x0a,
    ...chunk("IHDR", [...be32(w), ...be32(h), 8, 2, 0, 0, 0]),
    ...(meta ? chunk("tEXt", ascii("Comment\0" + SECRET_GPS)) : []),
    ...(meta ? chunk("eXIf", ascii(SECRET_GPS)) : []),
    ...chunk("IDAT", new Array(opts.idatBytes ?? 12_000).fill(7)),
    ...chunk("IEND", []),
  ]);
}

export function contains(haystack: Uint8Array, needle: string): boolean {
  return new TextDecoder("latin1").decode(haystack).includes(needle);
}
