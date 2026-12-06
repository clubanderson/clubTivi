const ALLOW = new Set([
  "devstreaming-cdn.apple.com",
  "provider-a.example",
  "provider-b.example",
  "cdn.example",
  "vidsrc.to",
  "vidsrc.me",
  "2embed.cc",
  "embed.su",
]);

function hostOf(u) { try { return new URL(u).hostname.replace(/^www\./, ""); } catch { return ""; } }
function allowed(h) { for (const a of ALLOW) if (h === a || h.endsWith("." + a)) return true; return false; }

function rewrite(body, base, self) {
  const abs = (l) => { try { return new URL(l, base).href; } catch { return l; } };
  const prox = (l) => self + "/?u=" + encodeURIComponent(abs(l));
  return body
    .replace(/^(?!#)(\S+)$/gm, (l) => prox(l))
    .replace(/URI="([^"]+)"/g, (_, l) => 'URI="' + prox(l) + '"');
}

export default {
  async fetch(req) {
    const target = new URL(req.url).searchParams.get("u");
    if (!target) return new Response("missing ?u", { status: 400 });

    const h = hostOf(target);
    if (!allowed(h)) return new Response("host not allowed: " + h, { status: 403 });

    const ref = "https://" + h + "/";
    let r;
    try {
      r = await fetch(target, {
        headers: {
          Referer: ref,
          Origin: ref.slice(0, -1),
          "User-Agent": req.headers.get("User-Agent") || "",
          Accept: "*/*",
        },
      });
    } catch (e) {
      return new Response("upstream failed: " + e.message, { status: 502 });
    }
    if (!r.ok) return new Response("upstream " + r.status, { status: 502 });

    const type = r.headers.get("content-type") || "";
    const self = new URL(req.url).origin;

    if (type.includes("mpegurl") || target.includes(".m3u8")) {
      return new Response(rewrite(await r.text(), target, self), {
        headers: {
          "Content-Type": "application/vnd.apple.mpegurl",
          "Access-Control-Allow-Origin": "*",
          "Cache-Control": "no-store",
        },
      });
    }

    return new Response(r.body, {
      headers: {
        "Content-Type": type || "application/octet-stream",
        "Access-Control-Allow-Origin": "*",
        "Cache-Control": "public, max-age=5",
      },
    });
  },
};
