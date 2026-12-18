type D1Result<T> = { results: T[] };
type D1Database = {
  prepare(query: string): { all<T = unknown>(): Promise<D1Result<T>> };
};
type Env = { DB: D1Database };

export async function onRequestGet({ env }: { env: Env }): Promise<Response> {
  try {
    const result = await env.DB.prepare(
      "SELECT name FROM sqlite_master WHERE type = 'table' AND name NOT LIKE 'sqlite_%' ORDER BY name"
    ).all<{ name: string }>();

    const required = [
      "staff_profiles", "people", "guest_cases", "gate_movements",
      "rooms", "beds", "bed_allocations", "welfare_checks",
      "donations", "departures", "notifications", "audit_events"
    ];
    const available = new Set(result.results.map((row) => row.name));
    const missing = required.filter((name) => !available.has(name));

    return Response.json({
      ok: missing.length === 0,
      service: "mustard-seed-house-tenwek",
      database: missing.length === 0 ? "connected" : "connected_schema_incomplete",
      requiredTables: required.length,
      presentTables: required.length - missing.length,
      missingTables: missing
    }, { status: missing.length === 0 ? 200 : 503 });
  } catch {
    return Response.json({
      ok: false,
      service: "mustard-seed-house-tenwek",
      database: "unavailable"
    }, { status: 503 });
  }
}
