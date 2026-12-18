import { authenticateStaff, type AuthEnv } from "../_shared/access-auth";

export async function onRequestGet({
  request,
  env
}: {
  request: Request;
  env: AuthEnv;
}): Promise<Response> {
  const result = await authenticateStaff(request, env);
  if (!result.staff) {
    return result.response ?? Response.json({ ok: false, error: "authentication_required" }, { status: 401 });
  }

  return Response.json({
    ok: true,
    staff: {
      id: result.staff.id,
      fullName: result.staff.full_name,
      email: result.staff.email,
      role: result.staff.role
    }
  }, {
    headers: {
      "Cache-Control": "no-store",
      "Content-Type": "application/json; charset=utf-8"
    }
  });
}
