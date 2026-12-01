// Image checks for CNIC uploads: file type by signature, dimensions, and
// removal of all metadata (EXIF, XMP, GPS, comments, text chunks).
// Works on raw bytes; no image decoding.

export type ImageType = "jpeg" | "png";

export function detectImageType(b: Uint8Array): ImageType | null {
  if (b.length > 3 && b[0] === 0xff && b[1] === 0xd8 && b[2] === 0xff) return "jpeg";
  const png = [0x89, 0x50, 0x4e, 0x47, 0x0d, 0x0a, 0x1a, 0x0a];
  if (b.length > 8 && png.every((v, i) => b[i] === v)) return "png";
  return null;
}

export class ImageFormatError extends Error {}

function concat(parts: Uint8Array[]): Uint8Array {
  const out = new Uint8Array(parts.reduce((n, p) => n + p.length, 0));
  let o = 0;
  for (const p of parts) {
    out.set(p, o);
    o += p.length;
  }
  return out;
}

// JPEG -----------------------------------------------------------------------

const isRst = (m: number) => m >= 0xd0 && m <= 0xd7;
const isSof = (m: number) => m >= 0xc0 && m <= 0xcf && m !== 0xc4 && m !== 0xc8 && m !== 0xcc;
// APP1 (EXIF/XMP), APP3-APP13, APP15 and COM carry metadata. APP0 (JFIF),
// APP2 (ICC colour profile) and APP14 (Adobe colour transform) are kept.
const isMetadata = (m: number) => m === 0xe1 || (m >= 0xe3 && m <= 0xed) || m === 0xef || m === 0xfe;

interface JpegSegment {
  marker: number;
  bytes: Uint8Array;
}

function* jpegSegments(b: Uint8Array): Generator<JpegSegment> {
  if (detectImageType(b) !== "jpeg") throw new ImageFormatError("Not a JPEG");
  yield { marker: 0xd8, bytes: b.subarray(0, 2) };
  let i = 2;
  while (i < b.length) {
    if (b[i] !== 0xff) throw new ImageFormatError("Corrupt JPEG");
    const marker = b[i + 1];
    if (marker === 0xff) {
      i++; // fill byte
      continue;
    }
    if (marker === 0xd9) {
      yield { marker, bytes: b.subarray(i, i + 2) };
      return; // anything after EOI is dropped
    }
    if (isRst(marker) || marker === 0x01) {
      yield { marker, bytes: b.subarray(i, i + 2) };
      i += 2;
      continue;
    }
    if (i + 4 > b.length) throw new ImageFormatError("Corrupt JPEG");
    const len = (b[i + 2] << 8) | b[i + 3];
    if (len < 2 || i + 2 + len > b.length) throw new ImageFormatError("Corrupt JPEG");
    yield { marker, bytes: b.subarray(i, i + 2 + len) };
    i += 2 + len;
    if (marker === 0xda) {
      // Entropy-coded scan data runs until the next real marker.
      let j = i;
      while (j < b.length - 1) {
        if (b[j] === 0xff && b[j + 1] !== 0x00 && b[j + 1] !== 0xff && !isRst(b[j + 1])) break;
        j++;
      }
      if (j >= b.length - 1) throw new ImageFormatError("Corrupt JPEG");
      yield { marker: -1, bytes: b.subarray(i, j) };
      i = j;
    }
  }
  throw new ImageFormatError("JPEG has no end marker");
}

// PNG ------------------------------------------------------------------------

// Text, EXIF and timestamp chunks. Everything else is kept.
const PNG_METADATA = new Set(["tEXt", "zTXt", "iTXt", "eXIf", "tIME"]);

interface PngChunk {
  type: string;
  bytes: Uint8Array;
}

function* pngChunks(b: Uint8Array): Generator<PngChunk> {
  if (detectImageType(b) !== "png") throw new ImageFormatError("Not a PNG");
  const view = new DataView(b.buffer, b.byteOffset, b.byteLength);
  let i = 8;
  while (i + 12 <= b.length) {
    const len = view.getUint32(i);
    const type = String.fromCharCode(...b.subarray(i + 4, i + 8));
    const end = i + 12 + len;
    if (end > b.length) throw new ImageFormatError("Corrupt PNG");
    yield { type, bytes: b.subarray(i, end) };
    i = end;
    if (type === "IEND") return; // anything after IEND is dropped
  }
  throw new ImageFormatError("PNG has no end chunk");
}

// Public API -----------------------------------------------------------------

export function imageSize(b: Uint8Array, type: ImageType): { width: number; height: number } {
  if (type === "png") {
    for (const c of pngChunks(b)) {
      if (c.type === "IHDR") {
        const v = new DataView(c.bytes.buffer, c.bytes.byteOffset, c.bytes.byteLength);
        return { width: v.getUint32(8), height: v.getUint32(12) };
      }
    }
    throw new ImageFormatError("PNG has no header");
  }
  for (const s of jpegSegments(b)) {
    if (isSof(s.marker)) {
      const h = (s.bytes[5] << 8) | s.bytes[6];
      const w = (s.bytes[7] << 8) | s.bytes[8];
      return { width: w, height: h };
    }
  }
  throw new ImageFormatError("JPEG has no frame header");
}

/** Returns the image without metadata. Pixel data is untouched. */
export function stripMetadata(b: Uint8Array, type: ImageType): Uint8Array {
  if (type === "png") {
    const parts = [b.subarray(0, 8)];
    for (const c of pngChunks(b)) if (!PNG_METADATA.has(c.type)) parts.push(c.bytes);
    return concat(parts);
  }
  const parts: Uint8Array[] = [];
  for (const s of jpegSegments(b)) if (!isMetadata(s.marker)) parts.push(s.bytes);
  return concat(parts);
}

export function hasMetadata(b: Uint8Array, type: ImageType): boolean {
  if (type === "png") {
    for (const c of pngChunks(b)) if (PNG_METADATA.has(c.type)) return true;
    return false;
  }
  for (const s of jpegSegments(b)) if (isMetadata(s.marker)) return true;
  return false;
}
