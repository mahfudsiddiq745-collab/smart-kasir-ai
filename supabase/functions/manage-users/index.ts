// Kelola akun. Hanya pemilik aktif yang boleh memanggilnya.
// SUPABASE_SERVICE_ROLE_KEY tersedia otomatis di server, tidak pernah di aplikasi.
import { createClient } from "npm:@supabase/supabase-js@2";

const cors = {
  "Access-Control-Allow-Origin": "*",
  "Access-Control-Allow-Headers": "authorization, x-client-info, apikey, content-type",
  "Access-Control-Allow-Methods": "POST, OPTIONS",
};

const reply = (body: unknown, status = 200) =>
  new Response(JSON.stringify(body), {
    status,
    headers: { ...cors, "Content-Type": "application/json" },
  });

const roles = ["pemilik", "kasir"];

Deno.serve(async (req) => {
  if (req.method === "OPTIONS") return new Response("ok", { headers: cors });
  if (req.method !== "POST") return reply({ error: "Metode tidak didukung" }, 405);

  const url = Deno.env.get("SUPABASE_URL")!;
  const caller = createClient(url, Deno.env.get("SUPABASE_ANON_KEY")!, {
    global: { headers: { Authorization: req.headers.get("Authorization") ?? "" } },
  });
  const { data: role } = await caller.rpc("my_role");
  if (role !== "pemilik") return reply({ error: "Khusus pemilik toko" }, 403);
  const { data: me } = await caller.auth.getUser();

  const admin = createClient(url, Deno.env.get("SUPABASE_SERVICE_ROLE_KEY")!, {
    auth: { persistSession: false },
  });
  const body = await req.json().catch(() => null);

  if (body?.action === "list") {
    const [profiles, accounts] = await Promise.all([
      admin.from("profiles").select("id, name, role, active").order("name"),
      admin.auth.admin.listUsers({ page: 1, perPage: 200 }),
    ]);
    if (profiles.error || accounts.error) return reply({ error: "Gagal membaca akun" }, 500);
    const emails = new Map(accounts.data.users.map((u) => [u.id, u.email]));
    return reply({
      users: profiles.data.map((p) => ({ ...p, email: emails.get(p.id) ?? "" })),
    });
  }

  if (body?.action === "create") {
    const email = String(body.email ?? "").trim().toLowerCase();
    const password = String(body.password ?? "");
    const name = String(body.name ?? "").trim();
    if (!email.includes("@") || password.length < 8 || !name || !roles.includes(body.role)) {
      return reply({ error: "Isian tidak lengkap (kata sandi minimal 8 karakter)" }, 400);
    }
    const created = await admin.auth.admin.createUser({ email, password, email_confirm: true });
    if (created.error) return reply({ error: created.error.message }, 400);
    const id = created.data.user.id;
    const saved = await admin.from("profiles").insert({ id, name, role: body.role });
    if (saved.error) {
      await admin.auth.admin.deleteUser(id);
      return reply({ error: "Gagal menyimpan hak akses" }, 500);
    }
    return reply({ ok: true });
  }

  if (body?.action === "update") {
    if (body.id === me.user?.id) {
      return reply({ error: "Akun sendiri tidak dapat diubah di sini" }, 400);
    }
    if (!roles.includes(body.role) || typeof body.active !== "boolean") {
      return reply({ error: "Isian tidak valid" }, 400);
    }
    const result = await admin.from("profiles")
      .update({ role: body.role, active: body.active }).eq("id", body.id).select("id");
    if (result.error || result.data.length === 0) return reply({ error: "Akun tidak ditemukan" }, 400);
    return reply({ ok: true });
  }

  return reply({ error: "Perintah tidak dikenal" }, 400);
});
