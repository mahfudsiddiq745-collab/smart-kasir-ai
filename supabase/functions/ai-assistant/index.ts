// Backend AI. ANTHROPIC_API_KEY hanya disimpan di Secrets Supabase.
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

Deno.serve(async (req) => {
  if (req.method === "OPTIONS") return new Response("ok", { headers: cors });
  if (req.method !== "POST") return reply({ error: "Metode tidak didukung" }, 405);

  // Semua query berjalan atas nama pengguna, sehingga RLS tetap berlaku.
  const db = createClient(
    Deno.env.get("SUPABASE_URL")!,
    Deno.env.get("SUPABASE_ANON_KEY")!,
    { global: { headers: { Authorization: req.headers.get("Authorization") ?? "" } } },
  );
  const { data: role } = await db.rpc("my_role");
  if (role !== "pemilik") return reply({ error: "Khusus pemilik toko" }, 403);

  const body = await req.json().catch(() => null);
  const question = typeof body?.question === "string" ? body.question.trim() : "";
  if (!question || question.length > 500) return reply({ error: "Pertanyaan tidak valid" }, 400);

  const since = new Date(Date.now() - 30 * 86400_000).toISOString();
  const [sales, products] = await Promise.all([
    db.from("sales").select("sold_at, payload").gte("sold_at", since)
      .order("sold_at", { ascending: false }).limit(1000),
    db.from("products").select("name, stock, min_stock, tracks_stock").limit(1000),
  ]);
  if (sales.error || products.error) return reply({ error: "Gagal membaca data" }, 500);

  // Ringkas dulu agar angka dihitung oleh kode, bukan oleh AI.
  let revenue = 0;
  let profit = 0;
  const items: Record<string, { qty: number; revenue: number }> = {};
  for (const sale of sales.data) {
    for (const item of sale.payload.items) {
      const value = item.qty * item.price;
      revenue += value;
      profit += item.qty * (item.price - item.cost);
      const entry = items[item.name] ??= { qty: 0, revenue: 0 };
      entry.qty += item.qty;
      entry.revenue += value;
    }
  }
  const summary = {
    periode: "30 hari terakhir",
    data_terpotong: sales.data.length === 1000,
    jumlah_transaksi: sales.data.length,
    omzet_rupiah: revenue,
    laba_kotor_rupiah: profit,
    penjualan_per_barang: items,
    stok: products.data.filter((p) => p.tracks_stock),
  };

  const response = await fetch("https://api.anthropic.com/v1/messages", {
    method: "POST",
    headers: {
      "x-api-key": Deno.env.get("ANTHROPIC_API_KEY") ?? "",
      "anthropic-version": "2023-06-01",
      "content-type": "application/json",
    },
    body: JSON.stringify({
      model: Deno.env.get("ANTHROPIC_MODEL") ?? "claude-sonnet-5-6",
      max_tokens: 4000,
      system: "Anda asisten pemilik toko. Jawab singkat dalam Bahasa Indonesia " +
        "hanya berdasarkan data yang diberikan. Jika data tidak cukup, katakan.",
      messages: [{
        role: "user",
        content: `Data toko:\n${JSON.stringify(summary)}\n\nPertanyaan: ${question}`,
      }],
    }),
  });
  if (!response.ok) {
    console.error(await response.text());
    return reply({ error: "Layanan AI gagal" }, 502);
  }
  const result = await response.json();
  const answer = result.content
    .filter((block: { type: string }) => block.type === "text")
    .map((block: { text: string }) => block.text)
    .join("\n");
  return reply({ answer: answer || "AI tidak memberikan jawaban." });
});
