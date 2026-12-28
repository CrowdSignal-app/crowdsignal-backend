import { randomBytes } from "node:crypto";
import { Keypair } from "@stellar/stellar-sdk";
import jwt, { type JwtPayload } from "jsonwebtoken";
import { isStellarAddress } from "./validation.js";

export const SESSION_TTL_SECONDS = 900;
export const CHALLENGE_TTL_SECONDS = 300;

export interface WalletChallenge {
  wallet_address: string;
  nonce: string;
  message: string;
  expires_at: string;
}

export interface WalletSessionClaims {
  sub: string;
  role: "authenticated";
  wallet_address: string;
  iss?: string;
  aud?: string;
  iat?: number;
  exp?: number;
}

export function createWalletChallenge(
  walletAddress: string,
  domain: string,
  nowUnixSeconds: number = Math.floor(Date.now() / 1000),
): WalletChallenge {
  if (!isStellarAddress(walletAddress))
    throw new Error("invalid wallet address");
  if (!/^[a-z0-9.-]+(:\d+)?$/i.test(domain) || domain.length > 253)
    throw new Error("invalid domain");
  const nonce = randomBytes(24).toString("hex");
  const expiresUnixSeconds = nowUnixSeconds + CHALLENGE_TTL_SECONDS;
  const expiresAt = new Date(expiresUnixSeconds * 1000).toISOString();
  const message = [
    "CrowdSignal wallet ownership challenge",
    `Domain: ${domain}`,
    `Wallet: ${walletAddress}`,
    `Nonce: ${nonce}`,
    `Expires at: ${expiresAt}`,
  ].join("\n");
  return {
    wallet_address: walletAddress,
    nonce,
    message,
    expires_at: expiresAt,
  };
}

export function verifyWalletSignature(
  expected: WalletChallenge,
  signedMessage: string,
  signatureInput: string,
  nowUnixSeconds: number = Math.floor(Date.now() / 1000),
): boolean {
  if (!isStellarAddress(expected.wallet_address)) return false;
  if (signedMessage !== expected.message) return false;
  const expiresUnixSeconds = Math.floor(Date.parse(expected.expires_at) / 1000);
  if (!Number.isFinite(expiresUnixSeconds)) return false;
  if (expiresUnixSeconds <= nowUnixSeconds) return false;
  if (expiresUnixSeconds - nowUnixSeconds > CHALLENGE_TTL_SECONDS) return false;
  if (!expected.message.includes(expected.nonce)) return false;

  let signature: Buffer;
  try {
    signature = /^[0-9a-fA-F]{128}$/.test(signatureInput)
      ? Buffer.from(signatureInput, "hex")
      : Buffer.from(signatureInput, "base64");
  } catch {
    return false;
  }
  if (signature.length !== 64) return false;

  try {
    return Keypair.fromPublicKey(expected.wallet_address).verifyMessage(
      signedMessage,
      signature,
    );
  } catch {
    return false;
  }
}

export interface SignSessionOptions {
  jwtSecret: string;
  issuer: string;
  audience: string;
  expiresInSeconds?: number;
}

export function signWalletSession(
  walletAddress: string,
  options: SignSessionOptions,
): string {
  if (!isStellarAddress(walletAddress))
    throw new Error("invalid wallet address");
  if (!options.jwtSecret || options.jwtSecret.length < 32)
    throw new Error("JWT secret must be at least 32 bytes");
  const ttl = options.expiresInSeconds ?? SESSION_TTL_SECONDS;
  if (!Number.isInteger(ttl) || ttl <= 0 || ttl > SESSION_TTL_SECONDS)
    throw new Error("invalid session TTL");
  return jwt.sign(
    { role: "authenticated", wallet_address: walletAddress },
    options.jwtSecret,
    {
      algorithm: "HS256",
      subject: walletAddress,
      issuer: options.issuer,
      audience: options.audience,
      expiresIn: ttl,
    },
  );
}

export function verifyWalletSession(
  token: string,
  jwtSecret: string,
  options: { issuer: string; audience: string },
): WalletSessionClaims | null {
  if (!jwtSecret) return null;
  try {
    const payload = jwt.verify(token, jwtSecret, {
      algorithms: ["HS256"],
      issuer: options.issuer,
      audience: options.audience,
    });
    if (typeof payload === "string") return null;
    const claims = payload as JwtPayload;
    if (claims.sub !== claims.wallet_address) return null;
    if (claims.role !== "authenticated") return null;
    if (!isStellarAddress(claims.wallet_address)) return null;
    return claims as WalletSessionClaims;
  } catch {
    return null;
  }
}
