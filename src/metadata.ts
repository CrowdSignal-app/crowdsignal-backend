import { createHash } from "node:crypto";
import { MAX_REWARD_STROOPS, isHex64 } from "./validation.js";

const DOMAIN = "crowdsignal.metadata.v1";

export interface CanonicalMetadata {
  schema_version: 1;
  chain_request_id: string;
  title: string;
  question: string;
  category: string;
  place_name: string;
  visibility: string;
  location_description?: string | null;
  latitude?: number | null;
  longitude?: number | null;
  radius_meters?: number | null;
  evidence_guidance?: string | null;
  reward_stroops: bigint | number;
  expires_at: number;
}

function u8(value: number): Buffer {
  if (!Number.isInteger(value) || value < 0 || value > 255)
    throw new Error("u8 out of range");
  return Buffer.from([value]);
}

function u32le(value: number): Buffer {
  if (!Number.isInteger(value) || value < 0 || value > 0xffffffff)
    throw new Error("u32 out of range");
  const buf = Buffer.alloc(4);
  buf.writeUInt32LE(value);
  return buf;
}

function i64le(value: bigint): Buffer {
  if (value < -(1n << 63n) || value > (1n << 63n) - 1n)
    throw new Error("i64 out of range");
  const buf = Buffer.alloc(8);
  buf.writeBigInt64LE(value);
  return buf;
}

function u64le(value: bigint): Buffer {
  if (value < 0n || value > (1n << 64n) - 1n)
    throw new Error("u64 out of range");
  const buf = Buffer.alloc(8);
  buf.writeBigUInt64LE(value);
  return buf;
}

function i128le(value: bigint): Buffer {
  if (value < -(1n << 127n) || value > (1n << 127n) - 1n)
    throw new Error("i128 out of range");
  const twos = value < 0n ? value + (1n << 128n) : value;
  let remaining = twos;
  const buf = Buffer.alloc(16);
  for (let i = 0; i < 16; i++) {
    buf[i] = Number(remaining & 0xffn);
    remaining >>= 8n;
  }
  return buf;
}

function lengthPrefixedString(value: string): Buffer {
  const normalized = value.normalize("NFC");
  const bytes = Buffer.from(normalized, "utf8");
  return Buffer.concat([u32le(bytes.length), bytes]);
}

function microdegrees(value: number, min: number, max: number): bigint {
  if (!Number.isFinite(value) || value < min || value > max)
    throw new Error("invalid coordinate microdegrees value");
  return BigInt(Math.round(value * 1_000_000));
}

export function canonicalizeMetadata(metadata: CanonicalMetadata): Buffer {
  if (metadata.schema_version !== 1)
    throw new Error("unsupported schema_version");
  if (!isHex64(metadata.chain_request_id))
    throw new Error("invalid chain_request_id");
  const reward = BigInt(metadata.reward_stroops);
  if (reward <= 0n || reward > MAX_REWARD_STROOPS)
    throw new Error("reward_stroops out of range");
  if (!Number.isSafeInteger(metadata.expires_at) || metadata.expires_at < 0)
    throw new Error("invalid expires_at");

  const parts: Buffer[] = [
    Buffer.concat([Buffer.from(DOMAIN, "ascii"), Buffer.from([0])]),
    u8(1),
    lengthPrefixedString(metadata.title),
    lengthPrefixedString(metadata.question),
    lengthPrefixedString(metadata.category),
    lengthPrefixedString(metadata.place_name),
    lengthPrefixedString(metadata.visibility),
  ];

  if (metadata.location_description != null) {
    parts.push(u8(1), lengthPrefixedString(metadata.location_description));
  } else {
    parts.push(u8(0));
  }

  if ((metadata.latitude == null) !== (metadata.longitude == null)) {
    throw new Error("latitude and longitude must be provided together");
  }

  if (metadata.latitude != null && metadata.longitude != null) {
    parts.push(
      u8(1),
      i64le(microdegrees(metadata.latitude, -90, 90)),
      i64le(microdegrees(metadata.longitude, -180, 180)),
    );
  } else {
    parts.push(u8(0));
  }

  if (metadata.radius_meters != null) {
    parts.push(u8(1), u32le(metadata.radius_meters));
  } else {
    parts.push(u8(0));
  }

  if (metadata.evidence_guidance != null) {
    parts.push(u8(1), lengthPrefixedString(metadata.evidence_guidance));
  } else {
    parts.push(u8(0));
  }

  parts.push(
    Buffer.from(metadata.chain_request_id.toLowerCase(), "hex"),
    i128le(reward),
    u64le(BigInt(metadata.expires_at)),
  );

  return Buffer.concat(parts);
}

export function computeMetadataHash(metadata: CanonicalMetadata): string {
  return createHash("sha256")
    .update(canonicalizeMetadata(metadata))
    .digest("hex");
}
