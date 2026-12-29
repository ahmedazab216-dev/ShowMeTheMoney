import "jsr:@supabase/functions-js/edge-runtime.d.ts";
import { createClient } from "npm:@supabase/supabase-js@2";

const cors = {
  "Access-Control-Allow-Origin": "*",
  "Access-Control-Allow-Headers": "authorization, x-client-info, apikey, content-type, x-discovery-secret",
  "Access-Control-Allow-Methods": "POST, OPTIONS",
};
type FeedRole = "supply" | "demand" | "mixed";
function xmlText(value: string) {
  return value.replace(/<!\[CDATA\[([\s\S]*?)\]\]>/g, "$1").replace(/<[^>]+>/g, " ")
    .replace(/&amp;/g, "&").replace(/&lt;/g, "<").replace(/&gt;/g, ">")
    .replace(/&quot;/g, '"').replace(/&#39;|&apos;/g, "'")
    .replace(/&#(\d+);/g, (_, n) => String.fromCodePoint(Number(n))).replace(/\s+/g, " ").trim();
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
function classifyEntry(role: FeedRole, title: string, description: string): "supply" | "demand" {
  if (role === "supply") return "supply";
  if (role === "demand") return "demand";
  const text = (title + " " + description).toLowerCase();
  const demand = /\b(rfq|request for quotation|tender|procurement|buyer|seeking|looking for|wanted|purchase requirement|bid invitation)\b/.test(text);
  const supply = /\b(surplus|liquidation|clearance|overstock|stock lot|available stock|for sale|auction|inventory)\b/.test(text);
  if (demand && !supply) return "demand";
  if (supply && !demand) return "supply";
  throw new Error("Ambiguous feed item: could not safely distinguish supply from demand.");
}
function opportunityType(sourceType: string, sourceName: string, title: string) {
  const t = (sourceType + " " + sourceName + " " + title).toLowerCase();
  if (t.includes("auction")) return "auction";
  if (t.includes("liquidation")) return "liquidation";
  if (t.includes("clearance")) return "clearance";
  if (t.includes("distressed")) return "distressed_stock";
  if (t.includes("surplus") || t.includes("overstock")) return "surplus";
  return "new_offer";
}
Deno.serve(async (req: Request) => {
  if (req.method === "OPTIONS") return new Response("ok", { headers: cors });
  const json = (body: unknown, status = 200) => new Response(JSON.stringify(body), {
    status, headers: { ...cors, "Content-Type": "application/json" },
  });
  if (req.method !== "POST") return json({ error: "POST required" }, 405);

  const url = Deno.env.get("SUPABASE_URL")!;
  const anonKey = Deno.env.get("SUPABASE_ANON_KEY")!;
  const auth = req.headers.get("Authorization") || "";
  const userClient = createClient(url, anonKey, {
    global: { headers: auth ? { Authorization: auth } : {} },
    auth: { persistSession: false, autoRefreshToken: false },
  });
  let userId: string | null = null;
  if (auth.startsWith("Bearer ")) {
    const { data } = await userClient.auth.getUser();
    userId = data.user?.id ?? null;
  }
  const expected = Deno.env.get("DISCOVERY_CRON_SECRET") || "";
  const supplied = req.headers.get("x-discovery-secret") || "";
  let isCron = false;
  if (!userId && expected && supplied) {
    const enc = new TextEncoder();
    const [a, b] = await Promise.all([
      crypto.subtle.digest("SHA-256", enc.encode(expected)),
      crypto.subtle.digest("SHA-256", enc.encode(supplied)),
    ]);
    const aa = new Uint8Array(a), bb = new Uint8Array(b);
    let diff = 0;
    for (let i = 0; i < aa.length; i++) diff |= aa[i] ^ bb[i];
    isCron = diff === 0;
  }
  if (!userId && !isCron) return json({ error: "A valid team session or discovery scheduler secret is required" }, 401);

  let supabase = userClient;
  if (isCron) {
    const serviceKey = Deno.env.get("SUPABASE_SERVICE_ROLE_KEY");
    if (!serviceKey) return json({ error: "Service role is not configured for scheduled discovery" }, 500);
    supabase = createClient(url, serviceKey, { auth: { persistSession: false, autoRefreshToken: false } });
  }

  const { data: sources, error: sourceError } = await supabase.from("discovery_sources")
    .select("id,source_name,source_url,source_type,discovery_method,feed_role,enabled")
    .eq("enabled", true).eq("discovery_method", "rss").limit(50);
  if (sourceError) return json({ error: sourceError.message }, 403);

  let supplyInserted = 0, demandInserted = 0, duplicates = 0, ambiguous = 0, failed = 0;
  const results: Record<string, unknown>[] = [];
  for (const source of sources || []) {
    try {
      const role = (source.feed_role || "supply") as FeedRole;
      if (!["supply", "demand", "mixed"].includes(role)) throw new Error("Invalid feed_role configuration.");
      let currentUrl = safeFeedUrl(source.source_url);
      let response: Response | null = null;
      for (let hop = 0; hop < 4; hop++) {
        response = await fetch(currentUrl, {
          headers: { Accept: "application/rss+xml, application/atom+xml, application/xml, text/xml" },
          redirect: "manual", signal: AbortSignal.timeout(12000),
        });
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
      if (!/<(rss|feed|rdf:RDF)\b/i.test(xml)) throw new Error("Response is not a recognized RSS/Atom document.");
      const entries = extractEntries(xml);
      let sourceSupply = 0, sourceDemand = 0, sourceDuplicates = 0, sourceAmbiguous = 0;
      for (const item of entries) {
        const reference = item.ref.slice(0, 500);
        let kind: "supply" | "demand";
        try { kind = classifyEntry(role, item.title, item.description); }
        catch { sourceAmbiguous++; ambiguous++; continue; }

        if (kind === "demand") {
          const { error } = await supabase.from("discovery_demand_signals").insert({
            discovery_source_id: source.id, title: item.title.slice(0, 500),
            description: item.description || null, source_url: item.link.slice(0, 2000),
            source_reference: reference,
            published_at: item.published && !Number.isNaN(Date.parse(item.published)) ? new Date(item.published).toISOString() : null,
          });
          if (error?.code === "23505") { sourceDuplicates++; duplicates++; continue; }
          if (error) throw error;
          sourceDemand++; demandInserted++;
        } else {
          const { error } = await supabase.from("sourcing_opportunities").insert({
            title: item.title.slice(0, 500), description: item.description || null,
            opportunity_type: opportunityType(source.source_type, source.source_name, item.title),
            source_name: source.source_name, source_url: item.link.slice(0, 2000),
            source_reference: reference, discovery_source_id: source.id,
            verification_status: "unverified", opportunity_status: "discovered",
            created_by: userId,
          });
          if (error?.code === "23505") { sourceDuplicates++; duplicates++; continue; }
          if (error) throw error;
          sourceSupply++; supplyInserted++;
        }
      }
      const summary = `OK · ${entries.length} items · ${sourceSupply} supply · ${sourceDemand} demand · ${sourceDuplicates} duplicates · ${sourceAmbiguous} ambiguous`;
      const { error: updateError } = await supabase.from("discovery_sources")
        .update({ last_checked_at: new Date().toISOString(), last_result: summary }).eq("id", source.id);
      if (updateError) throw updateError;
      results.push({ source: source.source_name, items: entries.length, supply: sourceSupply, demand: sourceDemand,
        duplicates: sourceDuplicates, ambiguous: sourceAmbiguous, status: "ok" });
    } catch (error) {
      failed++;
      const message = error instanceof Error ? error.message : "Unknown feed error";
      await supabase.from("discovery_sources")
        .update({ last_checked_at: new Date().toISOString(), last_result: "ERROR · " + message.slice(0, 400) }).eq("id", source.id);
      results.push({ source: source.source_name, status: "error", error: message });
    }
  }
  return json({ sources_checked: sources?.length || 0, supply_inserted: supplyInserted,
    demand_inserted: demandInserted, duplicates, ambiguous, failed, results });
});
