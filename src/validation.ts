import { createHash, randomBytes } from "node:crypto";
import type { Hex64, RequestCategory, StellarAddress } from "./types.js";

export const MAX_REWARD_STROOPS = 10_000_000_000_000n;
export const MAX_EXPIRY_DURATION_SECONDS = 2_592_000;
export const MAX_EVIDENCE_BYTES = 5_242_880;
export const ALLOWED_EVIDENCE_MIME_TYPES = [
  "image/jpeg",
  "image/png",
  "image/webp",
] as const;
export const REQUEST_CATEGORIES: readonly RequestCategory[] = [
  "shop_open",
  "road_access",
  "service_counter",
  "item_availability",
  "other",
];

export function isStellarAddress(value: unknown): value is StellarAddress {
  return typeof value === "string" && /^G[A-Z2-7]{55}$/.test(value);
}

export function isContractId(value: unknown): value is StellarAddress {
  return typeof value === "string" && /^C[A-Z2-7]{55}$/.test(value);
}

export function isHex64(value: unknown): value is Hex64 {
  return typeof value === "string" && /^[0-9a-fA-F]{64}$/.test(value);
}

export function isValidRewardStroops(value: unknown): value is number {
  return (
    typeof value === "number" &&
    Number.isSafeInteger(value) &&
    value > 0 &&
    BigInt(value) <= MAX_REWARD_STROOPS
  );
}

export function generateChainRequestId(): Hex64 {
  return createHash("sha256").update(randomBytes(32)).digest("hex");
}

export function isValidExpiry(
  expiresAtUnixSeconds: unknown,
  nowUnixSeconds: number = Math.floor(Date.now() / 1000),
): expiresAtUnixSeconds is number {
  return (
    typeof expiresAtUnixSeconds === "number" &&
    Number.isSafeInteger(expiresAtUnixSeconds) &&
    expiresAtUnixSeconds > nowUnixSeconds &&
    expiresAtUnixSeconds - nowUnixSeconds <= MAX_EXPIRY_DURATION_SECONDS
  );
}

export function isValidLatitude(value: unknown): value is number {
  return (
    typeof value === "number" &&
    Number.isFinite(value) &&
    value >= -90 &&
    value <= 90
  );
}

export function isValidLongitude(value: unknown): value is number {
  return (
    typeof value === "number" &&
    Number.isFinite(value) &&
    value >= -180 &&
    value <= 180
  );
}

export interface CreateRequestInput {
  chain_request_id: Hex64;
  requester_wallet: StellarAddress;
  title: string;
  question: string;
  category: RequestCategory;
  place_name: string;
  location_description?: string | null;
  latitude?: number | null;
  longitude?: number | null;
  radius_meters?: number | null;
  reward_stroops: number;
  expires_at: string;
  metadata_hash: Hex64;
}

export function validateCreateRequestInput(
  input: unknown,
): { ok: true; value: CreateRequestInput } | { ok: false; errors: string[] } {
  const errors: string[] = [];
  if (typeof input !== "object" || input === null || Array.isArray(input)) {
    return { ok: false, errors: ["input must be an object"] };
  }
  const value = input as Record<string, unknown>;

  if (!isHex64(value.chain_request_id)) errors.push("invalid chain_request_id");
  if (!isStellarAddress(value.requester_wallet))
    errors.push("invalid requester_wallet");
  if (
    typeof value.title !== "string" ||
    value.title.trim().length < 3 ||
    value.title.trim().length > 120
  )
    errors.push("title must be 3-120 characters");
  if (
    typeof value.question !== "string" ||
    value.question.trim().length < 5 ||
    value.question.trim().length > 500
  )
    errors.push("question must be 5-500 characters");
  if (
    typeof value.category !== "string" ||
    !REQUEST_CATEGORIES.includes(value.category as RequestCategory)
  )
    errors.push("invalid category");
  if (
    typeof value.place_name !== "string" ||
    value.place_name.trim().length < 2 ||
    value.place_name.trim().length > 160
  )
    errors.push("place_name must be 2-160 characters");
  if (
    value.location_description != null &&
    (typeof value.location_description !== "string" ||
      value.location_description.length > 500)
  )
    errors.push("location_description must be at most 500 characters");
  if (value.latitude != null && !isValidLatitude(value.latitude))
    errors.push("invalid latitude");
  if (value.longitude != null && !isValidLongitude(value.longitude))
    errors.push("invalid longitude");
  if (
    value.radius_meters != null &&
    (!Number.isInteger(value.radius_meters) ||
      (value.radius_meters as number) < 1 ||
      (value.radius_meters as number) > 50000)
  )
    errors.push("radius_meters must be 1-50000");
  if (!isValidRewardStroops(value.reward_stroops))
    errors.push("reward_stroops must be an integer in (0, 10000000000000]");
  const expiresMs =
    typeof value.expires_at === "string"
      ? Date.parse(value.expires_at)
      : Number.NaN;
  if (
    !Number.isFinite(expiresMs) ||
    !isValidExpiry(Math.floor(expiresMs / 1000))
  )
    errors.push("expires_at must be a future timestamp within 30 days");
  if (!isHex64(value.metadata_hash)) errors.push("invalid metadata_hash");

  if (errors.length > 0) return { ok: false, errors };
  return { ok: true, value: value as unknown as CreateRequestInput };
}

export interface CreateSubmissionInput {
  request_id: string;
  contributor_wallet: StellarAddress;
  answer: string;
  explanation: string;
  additional_note?: string | null;
  location_shared?: boolean;
  latitude?: number | null;
  longitude?: number | null;
  client_captured_at?: string | null;
}

export function validateCreateSubmissionInput(
  input: unknown,
):
  { ok: true; value: CreateSubmissionInput } | { ok: false; errors: string[] } {
  const errors: string[] = [];
  if (typeof input !== "object" || input === null || Array.isArray(input)) {
    return { ok: false, errors: ["input must be an object"] };
  }
  const value = input as Record<string, unknown>;

  if (
    typeof value.request_id !== "string" ||
    !/^[0-9a-fA-F-]{36}$/.test(value.request_id)
  )
    errors.push("invalid request_id");
  if (!isStellarAddress(value.contributor_wallet))
    errors.push("invalid contributor_wallet");
  if (
    typeof value.answer !== "string" ||
    value.answer.trim().length < 1 ||
    value.answer.trim().length > 300
  )
    errors.push("answer must be 1-300 characters");
  if (
    typeof value.explanation !== "string" ||
    value.explanation.trim().length < 5 ||
    value.explanation.trim().length > 1500
  )
    errors.push("explanation must be 5-1500 characters");
  if (
    value.additional_note != null &&
    (typeof value.additional_note !== "string" ||
      value.additional_note.length > 500)
  )
    errors.push("additional_note must be at most 500 characters");
  if (
    value.location_shared != null &&
    typeof value.location_shared !== "boolean"
  )
    errors.push("location_shared must be a boolean");

  const sharesLocation = value.location_shared === true;
  const hasCoords = value.latitude != null || value.longitude != null;
  if (sharesLocation !== hasCoords) {
    errors.push(
      "coordinates must be provided if and only if location_shared is true",
    );
  }
  if (value.latitude != null && !isValidLatitude(value.latitude))
    errors.push("invalid latitude");
  if (value.longitude != null && !isValidLongitude(value.longitude))
    errors.push("invalid longitude");
  if (
    value.client_captured_at != null &&
    (typeof value.client_captured_at !== "string" ||
      !Number.isFinite(Date.parse(value.client_captured_at)))
  )
    errors.push("invalid client_captured_at");

  if (errors.length > 0) return { ok: false, errors };
  return { ok: true, value: value as unknown as CreateSubmissionInput };
}

export function validateEvidenceUpload(
  submissionId: string,
  fileId: string,
  mimeType: string,
  sizeBytes: number,
  declaredMimeType?: string,
): { ok: true; path: string } | { ok: false; error: string } {
  if (!/^[0-9a-fA-F-]{36}$/.test(submissionId))
    return { ok: false, error: "invalid submission_id" };
  if (!/^[0-9a-fA-F-]{36}$/.test(fileId))
    return { ok: false, error: "invalid file_id" };
  if (
    !(ALLOWED_EVIDENCE_MIME_TYPES as readonly string[]).includes(mimeType) ||
    (declaredMimeType !== undefined && declaredMimeType !== mimeType)
  )
    return { ok: false, error: "unsupported or mismatched evidence MIME type" };
  if (
    !Number.isInteger(sizeBytes) ||
    sizeBytes <= 0 ||
    sizeBytes > MAX_EVIDENCE_BYTES
  )
    return { ok: false, error: "evidence must be 1-5242880 bytes" };
  const extension =
    mimeType === "image/jpeg"
      ? "jpg"
      : mimeType === "image/png"
        ? "png"
        : "webp";
  return {
    ok: true,
    path: `evidence/${submissionId}/${fileId}.${extension}`,
  };
}
