import { describe, expect, it } from "vitest";
import {
  canonicalizeMetadata,
  computeMetadataHash,
  type CanonicalMetadata,
} from "../src/metadata.js";

const base: CanonicalMetadata = {
  schema_version: 1,
  chain_request_id: "a".repeat(64),
  title: "Shop open?",
  question: "Is the store open now?",
  category: "shop_open",
  place_name: "Hazratganj",
  visibility: "public",
  reward_stroops: 100_000_000n,
  expires_at: 1_800_000_000,
};

describe("canonical metadata hash", () => {
  it("starts with domain separator and schema version", () => {
    const buf = canonicalizeMetadata(base);
    expect(buf.subarray(0, 23).toString("ascii")).toBe("crowdsignal.metadata.v1");
    expect(buf[23]).toBe(0);
    expect(buf[24]).toBe(1);
  });

  it("is deterministic and normalizes strings to NFC", () => {
    const composed = computeMetadataHash({ ...base, title: "Café" });
    const decomposed = computeMetadataHash({ ...base, title: "Cafe\u0301" });
    expect(composed).toMatch(/^[0-9a-f]{64}$/);
    expect(composed).toBe(decomposed);
  });

  it("changes hash when optional fields differ or are added", () => {
    const noOptionals = canonicalizeMetadata(base);
    const withOptional = canonicalizeMetadata({
      ...base,
      radius_meters: 500,
    });
    expect(withOptional.length).toBe(noOptionals.length + 4);
    expect(computeMetadataHash({ ...base, radius_meters: 500 })).not.toBe(
      computeMetadataHash(base),
    );
    expect(
      computeMetadataHash({ ...base, latitude: 26.85, longitude: 80.95 }),
    ).not.toBe(computeMetadataHash(base));
  });

  it("encodes reward as 16-byte i128 LE and expires as 8-byte u64 LE", () => {
    const buf = canonicalizeMetadata(base);
    const tail = buf.subarray(buf.length - 24);
    expect(tail.subarray(0, 16).readBigInt64LE(0)).toBe(100_000_000n);
    expect(tail.subarray(16, 24).readBigUInt64LE(0)).toBe(1_800_000_000n);
  });

  it("rejects out-of-range reward and bad schema version", () => {
    expect(() =>
      canonicalizeMetadata({ ...base, reward_stroops: 0n }),
    ).toThrow();
    expect(() =>
      canonicalizeMetadata({ ...base, schema_version: 2 as 1 }),
    ).toThrow();
  });
});
