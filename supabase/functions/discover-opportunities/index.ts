import "jsr:@supabase/functions-js/edge-runtime.d.ts";
import { createClient } from "npm:@supabase/supabase-js@2";

const cors = {
  "Access-Control-Allow-Origin": "*",
  "Access-Control-Allow-Headers": "authorization, x-client-info, apikey, content-type, x-discovery-secret",
  "Access-Control-Allow-Methods": "POST, OPTIONS",
};

function xmlText(value: string) {
  return value.replace(/<!\[CDATA\[([\s\S]*?)\]\]>/g, "$1")
    .replace(/<[^>]+>/g, " ")
    .replace(/&amp;/g, "&").replace(/&lt;/g, "<").replace(/&gt;/g, ">")
    .replace(/&quot;/g, '"').replace(/&#39;|&apos;/g, "'")
    .replace(/&#(\d+);/g, (_, n) => String.fromCodePoint(Number(n)))
    .replace(/\s+/g, " ").trim();
}
function tag(block: string, name: string) {
  const re = new RegExp("<(?:[\\w.-]+:)?" + name + "\\b[^>]*>([\\s\\S]*?)</(?:[\\w.-]+:)?" + name + "\\s*>", "i");
  return xmlText(block.match(re)?.[1] || "");
}
function safeFeedUrl(raw: string) {
  const u = new URL(raw);
  if (u.protocol !== "https:") throw new Error("Only HTTPS RSS feeds are allowed.");
  const h = u.hostname.toLowerCase();
  if (h === "localhost" || h.endsWith(".local") || h.endsWith(".internal") ||
      /^(127\.|10\.|192\.168\.|169\.254\.|0\.)/.test(h) ||
      /^172\.(1[6-9]|2\d|3[01])\./.test(h) || h === "metadata.google.internal") {
    throw new Error("Private or local feed hosts are not allowed.");
  }
  return u;
}
function extractEntries(xml: string) {
  const blocks = [...xml.matchAll(/<(item|entry)\b[^>]*>([\s\S]*?)<\/\1>/gi)].slice(0, 30);
  return blocks.map((m) => {
    const b = m[2];
    const title = tag(b, "title");
    const description = tag(b, "description") || tag(b, "summary") || tag(b, "content");
    const linkTag = b.match(/<link\b[^>]*href=["']([^"']+)["'][^>]*\/?\s*>/i);
    const link = linkTag?.[1] || tag(b, "link");
    const ref = tag(b, "guid") || tag(b, "id") || link || title;
    const published = tag(b, "pubDate") || tag(b, "published") || tag(b, "updated");
    return { title, description: description.slice(0, 5000), link, ref, published };
  }).filter((x) => x.title && x.link);
}
Deno.serve(async (req: Request) => {
  if (req.method === "OPTIONS") return new Response("ok", { headers: cors });
  if (req.method !== "POST") return new Response(JSON.stringify({ error: "POST required" }), { status: 405, headers: { ...cors, "Content-Type": "application/json" } });
  const auth = req.headers.get("Authorization") || "";
  const url = Deno.env.get("SUPABASE_URL")!;
  const anonKey = Deno.env.get("SUPABASE_ANON_KEY")!;
  let supabase: ReturnType<typeof createClient>;
  let userId: string | null = null;
  if (auth.startsWith("Bearer ")) {
    const userClient = createClient(url, anonKey, { global: { headers: { Authorization: auth } }, auth: { persistSession: false, autoRefreshToken: false } });
    const { data: userData } = await userClient.auth.getUser();
    if (userData.user) {
      supabase = userClient;
      userId = userData.user.id;
    } else {
      supabase = userClient;
    }
  } else {
    supabase = createClient(url, anonKey, { auth: { persistSession: false, autoRefreshToken: false } });
  }

  const expectedCronSecret = Deno.env.get("DISCOVERY_CRON_SECRET") || "";
  const suppliedCronSecret = req.headers.get("x-discovery-secret") || "";
  let isCron = false;
  if (!userId && expectedCronSecret && suppliedCronSecret) {
    const enc = new TextEncoder();
    const [a,b] = await Promise.all([
      crypto.subtle.digest("SHA-256", enc.encode(expectedCronSecret)),
      crypto.subtle.digest("SHA-256", enc.encode(suppliedCronSecret))
    ]);
    const aa = new Uint8Array(a), bb = new Uint8Array(b);
    let diff = 0;
    for (let i=0;i<aa.length;i++) diff |= aa[i] ^ bb[i];
    isCron = diff === 0;
  }
  if (!userId && !isCron) {
    return new Response(JSON.stringify({ error: "A valid team session or discovery scheduler secret is required" }), { status: 401, headers: { ...cors, "Content-Type": "application/json" } });
  }
  if (isCron) {
    const serviceKey = Deno.env.get("SUPABASE_SERVICE_ROLE_KEY");
    if (!serviceKey) return new Response(JSON.stringify({ error: "Service role is not configured for scheduled discovery" }), { status: 500, headers: { ...cors, "Content-Type": "application/json" } });
    supabase = createClient(url, serviceKey, { auth: { persistSession: false, autoRefreshToken: false } });
  }

  const { data: sources, error: sourceError } = await supabase.from("discovery_sources")
    .select("id,source_name,source_url,source_type,discovery_method,enabled")
    .eq("enabled", true).eq("discovery_method", "rss").limit(50);
  if (sourceError) return new Response(JSON.stringify({ error: sourceError.message }), { status: 403, headers: { ...cors, "Content-Type": "application/json" } });

  let inserted = 0;
  const results = [];
  for (const source of sources || []) {
    try {
      if (source.source_type !== "rss") throw new Error("Discovery method RSS requires source type RSS.");
      let currentUrl = safeFeedUrl(source.source_url);
      let response: Response | null = null;
      for (let hop = 0; hop < 4; hop++) {
        response = await fetch(currentUrl, { headers: { "Accept": "application/rss+xml, application/atom+xml, application/xml, text/xml" }, redirect: "manual", signal: AbortSignal.timeout(12000) });
        if (response.status >= 300 && response.status < 400) {
          const location = response.headers.get("location");
          if (!location) throw new Error("Feed redirect did not provide a Location header.");
          currentUrl = safeFeedUrl(new URL(location, currentUrl).toString());
          continue;
        }
        break;
      }
      if (!response || !response.ok) throw new Error("Feed returned HTTP " + (response?.status ?? "no response"));
      const declaredLength = Number(response.headers.get("content-length") || 0);
      if (declaredLength > 2_000_000) throw new Error("Feed exceeds 2 MB safety limit.");
      const xml = await response.text();
      if (xml.length > 2_000_000) throw new Error("Feed exceeds 2 MB safety limit.");
      const entries = extractEntries(xml);
      let sourceInserted = 0;
      for (const item of entries) {
        const reference = item.ref.slice(0, 500);
        const { data: exists, error: lookupError } = await supabase.from("sourcing_opportunities")
          .select("id").eq("discovery_source_id", source.id).eq("source_reference", reference).limit(1);
        if (lookupError) throw lookupError;
        if (exists?.length) continue;
        const { error: insertError } = await supabase.from("sourcing_opportunities").insert({
          title: item.title.slice(0, 500),
          description: item.description || null,
          opportunity_type: source.source_type === "auction" ? "auction" : source.source_type === "liquidation" ? "liquidation" : "other",
          source_name: source.source_name,
          source_url: item.link.slice(0, 2000),
          source_reference: reference,
          discovery_source_id: source.id,
          verification_status: "unverified",
          opportunity_status: "discovered",
          created_by: userId
        });
        if (insertError) throw insertError;
        inserted++;
        sourceInserted++;
      }
      await supabase.from("discovery_sources").update({ last_checked_at: new Date().toISOString(), last_result: "OK · " + entries.length + " feed items · " + sourceInserted + " new opportunities" }).eq("id", source.id);
      results.push({ source: source.source_name, items: entries.length, inserted: sourceInserted, status: "ok" });
    } catch (error) {
      const message = error instanceof Error ? error.message : "Unknown feed error";
      await supabase.from("discovery_sources").update({ last_checked_at: new Date().toISOString(), last_result: "ERROR · " + message.slice(0, 400) }).eq("id", source.id);
      results.push({ source: source.source_name, inserted: 0, status: "error", error: message });
    }
  }
  return new Response(JSON.stringify({ sources_checked: sources?.length || 0, inserted, results }), { headers: { ...cors, "Content-Type": "application/json" } });
});