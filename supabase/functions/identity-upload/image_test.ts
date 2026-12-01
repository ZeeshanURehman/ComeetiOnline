import { assert, assertEquals, assertThrows } from "jsr:@std/assert@1";
import { detectImageType, hasMetadata, ImageFormatError, imageSize, stripMetadata } from "./image.ts";
import { cnicHash, normalizeCnic } from "./cnic.ts";
import { contains, jpeg, png, scanData, SECRET_GPS } from "./fixtures_test_util.ts";

Deno.test("detects JPEG and PNG by signature, not by name", () => {
  assertEquals(detectImageType(jpeg({ width: 1600, height: 1000 })), "jpeg");
  assertEquals(detectImageType(png({ width: 1600, height: 1000 })), "png");
  assertEquals(detectImageType(new TextEncoder().encode("%PDF-1.7 ...")), null);
  assertEquals(detectImageType(new Uint8Array([])), null);
});

Deno.test("reads image dimensions", () => {
  assertEquals(imageSize(jpeg({ width: 1600, height: 1010 }), "jpeg"), { width: 1600, height: 1010 });
  assertEquals(
    imageSize(jpeg({ width: 900, height: 1400, progressive: true }), "jpeg"),
    { width: 900, height: 1400 },
  );
  assertEquals(imageSize(png({ width: 1200, height: 760 }), "png"), { width: 1200, height: 760 });
});

Deno.test("removes EXIF, XMP and comments from a JPEG and keeps the image data", () => {
  const original = jpeg({ width: 1600, height: 1000 });
  assert(contains(original, SECRET_GPS));
  assert(hasMetadata(original, "jpeg"));

  const clean = stripMetadata(original, "jpeg");
  assert(!contains(clean, SECRET_GPS));
  assert(!contains(clean, "Ayesha"));
  assert(!hasMetadata(clean, "jpeg"));
  assert(contains(clean, "JFIF"), "JFIF header is kept");
  assertEquals(imageSize(clean, "jpeg"), { width: 1600, height: 1000 });

  // Scan data (with byte stuffing and restart markers) is copied exactly.
  const scan = new Uint8Array(scanData(12_000));
  const at = clean.length - 2 - scan.length;
  assertEquals(clean.subarray(at, clean.length - 2), scan);
  assertEquals([clean[0], clean[1]], [0xff, 0xd8]);
  assertEquals([clean[clean.length - 2], clean[clean.length - 1]], [0xff, 0xd9]);
});

Deno.test("removes metadata placed between progressive scans", () => {
  const clean = stripMetadata(jpeg({ width: 1600, height: 1000, progressive: true }), "jpeg");
  assert(!contains(clean, SECRET_GPS));
  assert(!hasMetadata(clean, "jpeg"));
});

Deno.test("drops data hidden after the end of the image", () => {
  const clean = stripMetadata(jpeg({ width: 1600, height: 1000, trailing: true }), "jpeg");
  assert(!contains(clean, "TRAILING-PAYLOAD"));
});

Deno.test("removes text and EXIF chunks from a PNG", () => {
  const clean = stripMetadata(png({ width: 1200, height: 760 }), "png");
  assert(!contains(clean, SECRET_GPS));
  assert(!hasMetadata(clean, "png"));
  assert(contains(clean, "IDAT") && contains(clean, "IEND"));
});

Deno.test("rejects corrupt images", () => {
  const truncated = jpeg({ width: 1600, height: 1000 }).subarray(0, 300);
  assertThrows(() => stripMetadata(truncated, "jpeg"), ImageFormatError);
  const badPng = png({ width: 10, height: 10 }).subarray(0, 40);
  assertThrows(() => stripMetadata(badPng, "png"), ImageFormatError);
});

Deno.test("normalises CNIC numbers", () => {
  assertEquals(normalizeCnic("35202-1234567-1"), "3520212345671");
  assertEquals(normalizeCnic(" 3520212345671 "), "3520212345671");
  assertEquals(normalizeCnic("35202-1234567"), null);
  assertEquals(normalizeCnic("35202-12345a7-1"), null);
  assertEquals(normalizeCnic("00000-0000000-0"), null);
  assertEquals(normalizeCnic(""), null);
});

Deno.test("hashes CNIC numbers with a key, never storing the number", async () => {
  const a = await cnicHash("key-one-0123456789-0123456789-01", "3520212345671");
  const b = await cnicHash("key-one-0123456789-0123456789-01", "3520212345671");
  const c = await cnicHash("key-two-0123456789-0123456789-01", "3520212345671");
  assertEquals(a, b);
  assert(a !== c, "a different key gives a different hash");
  assert(/^[0-9a-f]{64}$/.test(a));
  assert(!a.includes("3520212345671"));
});
