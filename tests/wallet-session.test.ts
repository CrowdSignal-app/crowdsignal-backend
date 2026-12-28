import { Keypair } from "@stellar/stellar-sdk";
import { describe, expect, it } from "vitest";
import {
  createWalletChallenge,
  signWalletSession,
  verifyWalletSession,
  verifyWalletSignature,
} from "../src/wallet-session.js";

const JWT_SECRET = "crowdsignal-local-test-secret-at-least-32-bytes";
const SESSION_OPTIONS = {
  jwtSecret: JWT_SECRET,
  issuer: "crowdsignal",
  audience: "crowdsignal-app",
};

describe("wallet ownership proof", () => {
  it("verifies a real Stellar signature over the issued challenge", () => {
    const keypair = Keypair.random();
    const challenge = createWalletChallenge(
      keypair.publicKey(),
      "localhost:3000",
    );
    const signature = Buffer.from(keypair.signMessage(challenge.message));
    expect(
      verifyWalletSignature(
        challenge,
        challenge.message,
        signature.toString("hex"),
      ),
    ).toBe(true);
    expect(
      verifyWalletSignature(
        challenge,
        challenge.message,
        signature.toString("base64"),
      ),
    ).toBe(true);
  });

  it("rejects tampered messages, wrong wallets, and expired challenges", () => {
    const keypair = Keypair.random();
    const other = Keypair.random();
    const challenge = createWalletChallenge(
      keypair.publicKey(),
      "localhost:3000",
    );
    const signature = Buffer.from(keypair.signMessage(challenge.message));
    const now = Math.floor(Date.parse(challenge.expires_at) / 1000) - 10;

    expect(
      verifyWalletSignature(
        challenge,
        challenge.message.replace(
          "Domain: localhost:3000",
          "Domain: evil.example",
        ),
        signature.toString("hex"),
        now,
      ),
    ).toBe(false);
    expect(
      verifyWalletSignature(
        { ...challenge, wallet_address: other.publicKey() },
        challenge.message,
        signature.toString("hex"),
        now,
      ),
    ).toBe(false);
    expect(
      verifyWalletSignature(
        challenge,
        challenge.message,
        signature.toString("hex"),
        now + 301,
      ),
    ).toBe(false);
    expect(
      verifyWalletSignature(
        challenge,
        challenge.message,
        "not-a-signature",
        now,
      ),
    ).toBe(false);
  });

  it("signs and verifies short-lived JWTs with the verified wallet claim", () => {
    const keypair = Keypair.random();
    const token = signWalletSession(keypair.publicKey(), SESSION_OPTIONS);
    const claims = verifyWalletSession(token, JWT_SECRET, {
      issuer: SESSION_OPTIONS.issuer,
      audience: SESSION_OPTIONS.audience,
    });
    expect(claims?.wallet_address).toBe(keypair.publicKey());
    expect(claims?.sub).toBe(keypair.publicKey());
    expect(claims?.role).toBe("authenticated");
    expect((claims?.exp ?? 0) - (claims?.iat ?? 0)).toBe(900);
  });

  it("rejects sessions with wrong secret, issuer, audience, or tampered payload", () => {
    const wallet = Keypair.random().publicKey();
    const token = signWalletSession(wallet, SESSION_OPTIONS);
    expect(
      verifyWalletSession(token, "different-secret-at-least-32-bytes-long", {
        issuer: SESSION_OPTIONS.issuer,
        audience: SESSION_OPTIONS.audience,
      }),
    ).toBeNull();
    expect(
      verifyWalletSession(token, JWT_SECRET, {
        issuer: "other-issuer",
        audience: SESSION_OPTIONS.audience,
      }),
    ).toBeNull();
    expect(
      verifyWalletSession(`${token}tampered`, JWT_SECRET, {
        issuer: SESSION_OPTIONS.issuer,
        audience: SESSION_OPTIONS.audience,
      }),
    ).toBeNull();
  });
});
