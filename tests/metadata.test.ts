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
    expect(buf.subarray(0, 23).toString("ascii")).toBe(
      "crowdsignal.metadata.v1",
    );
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

  it("matches shared known-answer SHA-256 vectors (frontend parity)", () => {
    const v1: CanonicalMetadata = {
      ...base,
      chain_request_id: "aa".repeat(32),
    };
    expect(computeMetadataHash(v1)).toBe(
      "1b0b1acfca2537013fcbf24b6a06c5775d0c2d0c8b52f27a06948d36f809dd05",
    );

    const v2: CanonicalMetadata = {
      schema_version: 1,
      title: "Cafe\u0301 open?",
      question: "Is chai available? ₹10",
      category: "item_availability",
      place_name: "Hazratganj, Lucknow",
      visibility: "public",
      location_description: "Near gate 2",
      latitude: -33.8688,
      longitude: 151.2093,
      radius_meters: 250,
      evidence_guidance: "Show shelf photo",
      chain_request_id: "0123456789abcdef".repeat(4),
      reward_stroops: 123_456_789n,
      expires_at: 1_800_086_400,
    };
    expect(computeMetadataHash(v2)).toBe(
      "3a2ef118e722ef8ef8d61058d3f9821cec28051f729c7f0a665573c7d7654a26",
    );
  });

  it("supports longitude in [-180, 180] and rejects partial coordinate pairs", () => {
    expect(() =>
      canonicalizeMetadata({ ...base, latitude: 10, longitude: 180 }),
    ).not.toThrow();
    expect(() =>
      canonicalizeMetadata({ ...base, latitude: 10, longitude: -180 }),
    ).not.toThrow();
    expect(() => canonicalizeMetadata({ ...base, latitude: 10 })).toThrow();
    expect(() =>
      canonicalizeMetadata({ ...base, latitude: 10, longitude: 180.5 }),
    ).toThrow();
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
