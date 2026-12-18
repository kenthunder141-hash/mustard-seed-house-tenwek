export type StaffRole =
  | "administrator"
  | "reception"
  | "gate_officer"
  | "bed_allocation"
  | "nurse_aid"
  | "donations_finance"
  | "supervisor";

type AccessClaims = {
  sub?: string;
  email?: string;
  aud?: string | string[];
  iss?: string;
  exp?: number;
};

type D1Statement = {
  bind(...values: unknown[]): D1Statement;
  first<T = unknown>(): Promise<T | null>;
};

type D1Database = {
  prepare(query: string): D1Statement;
};

export type AuthEnv = {
  DB: D1Database;
  CF_ACCESS_TEAM_DOMAIN?: string;
  CF_ACCESS_AUD?: string;
};

export type StaffProfile = {
  id: string;
  auth_subject: string;
  full_name: string;
  email: string;
  role: StaffRole;
  is_active: number;
};

function decodeBase64Url(value: string): Uint8Array {
  const normalized = value.replace(/-/g, "+").replace(/_/g, "/");
  const binary = atob(normalized.padEnd(Math.ceil(normalized.length / 4) * 4, "="));
  return Uint8Array.from(binary, (character) => character.charCodeAt(0));
}

function decodeJsonPart<T>(value: string): T {
  return JSON.parse(new TextDecoder().decode(decodeBase64Url(value))) as T;
}

export async function authenticateStaff(
  request: Request,
  env: AuthEnv
): Promise<{ staff: StaffProfile | null; response?: Response }> {
  const teamDomain = env.CF_ACCESS_TEAM_DOMAIN?.replace(/\/$/, "");
  const audience = env.CF_ACCESS_AUD;
  if (!teamDomain || !audience) {
    return {
      staff: null,
      response: Response.json({ ok: false, error: "access_not_configured" }, { status: 503 })
    };
  }

  const assertion = request.headers.get("Cf-Access-Jwt-Assertion");
  if (!assertion) {
    return {
      staff: null,
      response: Response.json({ ok: false, error: "authentication_required" }, { status: 401 })
    };
  }

  try {
    const parts = assertion.split(".");
    if (parts.length !== 3) throw new Error("Malformed token");
    const header = decodeJsonPart<{ kid?: string; alg?: string }>(parts[0]);
    const claims = decodeJsonPart<AccessClaims>(parts[1]);
    if (!header.kid || header.alg !== "RS256") throw new Error("Unsupported token");

    const issuer = teamDomain.startsWith("https://") ? teamDomain : `https://${teamDomain}`;
    const audiences = Array.isArray(claims.aud) ? claims.aud : [claims.aud];
    if (
      claims.iss !== issuer ||
      !audiences.includes(audience) ||
      typeof claims.exp !== "number" ||
      claims.exp <= Math.floor(Date.now() / 1000) ||
      !claims.sub ||
      !claims.email
    ) throw new Error("Invalid claims");

    const jwksResponse = await fetch(`${issuer}/cdn-cgi/access/certs`, {
      headers: { Accept: "application/json" },
      cf: { cacheTtl: 300, cacheEverything: true }
    } as RequestInit);
    if (!jwksResponse.ok) throw new Error("Unable to retrieve signing keys");
    const jwks = await jwksResponse.json() as {
      keys?: Array<JsonWebKey & { kid?: string; alg?: string; use?: string }>;
    };
    const jwk = jwks.keys?.find((key) => key.kid === header.kid && key.kty === "RSA");
    if (!jwk) throw new Error("Signing key not found");

    const publicKey = await crypto.subtle.importKey(
      "jwk",
      jwk,
      { name: "RSASSA-PKCS1-v1_5", hash: "SHA-256" },
      false,
      ["verify"]
    );
    const valid = await crypto.subtle.verify(
      "RSASSA-PKCS1-v1_5",
      publicKey,
      decodeBase64Url(parts[2]),
      new TextEncoder().encode(`${parts[0]}.${parts[1]}`)
    );
    if (!valid) throw new Error("Invalid signature");

    const staff = await env.DB.prepare(
      "SELECT id, auth_subject, full_name, email, role, is_active FROM staff_profiles WHERE auth_subject = ? AND is_active = 1 LIMIT 1"
    ).bind(claims.sub).first<StaffProfile>();

    if (!staff) {
      return {
        staff: null,
        response: Response.json({ ok: false, error: "staff_not_provisioned" }, { status: 403 })
      };
    }
    return { staff };
  } catch {
    return {
      staff: null,
      response: Response.json({ ok: false, error: "invalid_access_token" }, { status: 401 })
    };
  }
}
