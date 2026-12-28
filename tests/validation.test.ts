import { describe, expect, it } from "vitest";
import {
  isContractId,
  isHex64,
  isStellarAddress,
  isValidExpiry,
  isValidRewardStroops,
  validateCreateRequestInput,
  validateCreateSubmissionInput,
  validateEvidenceUpload,
} from "../src/validation.js";

const WALLET = "GAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAB";
const CONTRACT = "CAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA";

function validRequestInput() {
  return {
    chain_request_id: "a".repeat(64),
    requester_wallet: WALLET,
    title: "Shop open now?",
    question: "Is Sharma General Store open right now?",
    category: "shop_open",
    place_name: "Hazratganj, Lucknow",
    reward_stroops: 100_000_000,
    expires_at: new Date(Date.now() + 3600_000).toISOString(),
    metadata_hash: "b".repeat(64),
  };
}

describe("validators", () => {
  it("accepts valid Stellar account and contract IDs", () => {
    expect(isStellarAddress(WALLET)).toBe(true);
    expect(isStellarAddress(CONTRACT)).toBe(false);
    expect(isContractId(CONTRACT)).toBe(true);
    expect(isContractId(WALLET)).toBe(false);
    expect(isStellarAddress("G" + "A".repeat(54))).toBe(false);
  });

  it("validates hex64 and integer stroops without floats", () => {
    expect(isHex64("A".repeat(64))).toBe(true);
    expect(isHex64("a".repeat(63))).toBe(false);
    expect(isValidRewardStroops(1)).toBe(true);
    expect(isValidRewardStroops(10_000_000_000_000)).toBe(true);
    expect(isValidRewardStroops(10_000_000_000_001)).toBe(false);
    expect(isValidRewardStroops(0)).toBe(false);
    expect(isValidRewardStroops(1.5)).toBe(false);
    expect(isValidRewardStroops("100")).toBe(false);
  });

  it("enforces expiry window", () => {
    const now = 1_800_000_000;
    expect(isValidExpiry(now + 1, now)).toBe(true);
    expect(isValidExpiry(now + 2_592_000, now)).toBe(true);
    expect(isValidExpiry(now, now)).toBe(false);
    expect(isValidExpiry(now + 2_592_001, now)).toBe(false);
  });

  it("accepts valid create request input and rejects bad fields", () => {
    expect(validateCreateRequestInput(validRequestInput()).ok).toBe(true);
    const bad = validateCreateRequestInput({
      ...validRequestInput(),
      reward_stroops: 1.25,
      title: "x",
      category: "unknown",
      requester_wallet: CONTRACT,
    });
    expect(bad.ok).toBe(false);
    if (!bad.ok) expect(bad.errors).toHaveLength(4);
  });

  it("accepts submissions with optional shared location and rejects mismatched coords", () => {
    const base = {
      request_id: "11111111-1111-4111-8111-111111111111",
      contributor_wallet: WALLET,
      answer: "Yes, open",
      explanation: "Saw customers inside.",
    };
    expect(validateCreateSubmissionInput(base).ok).toBe(true);
    expect(
      validateCreateSubmissionInput({
        ...base,
        location_shared: true,
        latitude: 26.85,
        longitude: 80.95,
      }).ok,
    ).toBe(true);
    expect(
      validateCreateSubmissionInput({
        ...base,
        location_shared: false,
        latitude: 26.85,
      }).ok,
    ).toBe(false);
  });

  it("validates evidence path, mime type, and size", () => {
    const submissionId = "11111111-1111-4111-8111-111111111111";
    const fileId = "22222222-2222-4222-8222-222222222222";
    const valid = validateEvidenceUpload(
      submissionId,
      fileId,
      "image/jpeg",
      1024,
      "image/jpeg",
    );
    expect(valid).toEqual({
      ok: true,
      path: `evidence/${submissionId}/${fileId}.jpg`,
    });
    expect(
      validateEvidenceUpload(submissionId, fileId, "image/svg+xml", 1024).ok,
    ).toBe(false);
    expect(
      validateEvidenceUpload(submissionId, fileId, "image/png", 5_242_881).ok,
    ).toBe(false);
    expect(
      validateEvidenceUpload(
        submissionId,
        fileId,
        "image/png",
        1024,
        "image/webp",
      ).ok,
    ).toBe(false);
  });
});
