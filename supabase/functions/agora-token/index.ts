import { serve } from "https://deno.land/std@0.168.0/http/server.ts";

// ── Agora RTC Token 006 — matches official AgoraIO/Tools AccessToken.js ───────

const APP_ID = Deno.env.get("AGORA_APP_ID") ?? "bd8afc9e1caf4b638fe6e723fb6893be";
const APP_CERTIFICATE = Deno.env.get("AGORA_APP_CERTIFICATE") ?? "fe4a5c3ddfca4fb38f0de6f50e4ff6d3";
const VERSION = "006";

// ── CRC32 table ───────────────────────────────────────────────────────────────
function crc32(str: string): number {
  const table = new Uint32Array(256);
  for (let i = 0; i < 256; i++) {
    let c = i;
    for (let j = 0; j < 8; j++) c = c & 1 ? 0xedb88320 ^ (c >>> 1) : c >>> 1;
    table[i] = c;
  }
  let crc = 0xffffffff;
  const bytes = new TextEncoder().encode(str);
  for (const b of bytes) crc = table[(crc ^ b) & 0xff] ^ (crc >>> 8);
  return (crc ^ 0xffffffff) >>> 0; // unsigned 32-bit
}

// ── ByteBuf (little-endian) ───────────────────────────────────────────────────
class ByteBuf {
  private buf = new Uint8Array(1024);
  private pos = 0;

  putUint16(v: number) {
    this.buf[this.pos++] = v & 0xff;
    this.buf[this.pos++] = (v >> 8) & 0xff;
    return this;
  }

  putUint32(v: number) {
    this.buf[this.pos++] = v & 0xff;
    this.buf[this.pos++] = (v >> 8) & 0xff;
    this.buf[this.pos++] = (v >> 16) & 0xff;
    this.buf[this.pos++] = (v >> 24) & 0xff;
    return this;
  }

  putBytes(bytes: Uint8Array) {
    this.putUint16(bytes.length);
    this.buf.set(bytes, this.pos);
    this.pos += bytes.length;
    return this;
  }

  putString(s: string) {
    return this.putBytes(new TextEncoder().encode(s));
  }

  putMapUint32(map: Record<number, number>) {
    const keys = Object.keys(map).map(Number).sort((a, b) => a - b);
    this.putUint16(keys.length);
    for (const k of keys) {
      this.putUint16(k);
      this.putUint32(map[k]);
    }
    return this;
  }

  pack(): Uint8Array {
    return this.buf.slice(0, this.pos);
  }
}

// ── HMAC-SHA256 ───────────────────────────────────────────────────────────────
async function hmacSha256(key: string, data: Uint8Array): Promise<Uint8Array> {
  const cryptoKey = await crypto.subtle.importKey(
    "raw",
    new TextEncoder().encode(key),
    { name: "HMAC", hash: "SHA-256" },
    false,
    ["sign"],
  );
  return new Uint8Array(await crypto.subtle.sign("HMAC", cryptoKey, data));
}

// ── Token builder ─────────────────────────────────────────────────────────────
async function buildRtcToken(
  channelName: string,
  uid: number,
  role: number, // 1 = publisher, 2 = subscriber
  expireSeconds: number,
): Promise<string> {
  const now = Math.floor(Date.now() / 1000);
  const ts = now + 24 * 3600; // token expiry = 24h from now (matches official impl)
  const salt = Math.floor(Math.random() * 0xffffffff) + 1;
  const uidStr = uid === 0 ? "" : `${uid}`;

  // Privileges
  const expireTs = now + expireSeconds;
  const messages: Record<number, number> = { 1: expireTs }; // kJoinChannel
  if (role === 1) {
    messages[2] = expireTs; // kPublishAudioStream
    messages[3] = expireTs; // kPublishVideoStream
    messages[4] = expireTs; // kPublishDataStream
  }

  // Pack message: salt + ts + privileges
  const m = new ByteBuf()
    .putUint32(salt)
    .putUint32(ts)
    .putMapUint32(messages)
    .pack();

  // Sign: appID + channelName + uidStr + m  (raw concat, no length prefixes)
  const toSign = concat(
    new TextEncoder().encode(APP_ID),
    new TextEncoder().encode(channelName),
    new TextEncoder().encode(uidStr),
    m,
  );

  const signature = await hmacSha256(APP_CERTIFICATE, toSign);

  // CRC32
  const crcChannel = crc32(channelName);
  const crcUid = crc32(uidStr);

  // Pack content: signature(bytes) + crc_channel + crc_uid + m(bytes)
  const content = new ByteBuf()
    .putBytes(signature)
    .putUint32(crcChannel)
    .putUint32(crcUid)
    .putBytes(m)
    .pack();

  const base64 = btoa(String.fromCharCode(...content));
  return `${VERSION}${APP_ID}${base64}`;
}

function concat(...arrays: Uint8Array[]): Uint8Array {
  const total = arrays.reduce((s, a) => s + a.length, 0);
  const out = new Uint8Array(total);
  let offset = 0;
  for (const a of arrays) { out.set(a, offset); offset += a.length; }
  return out;
}

// ── HTTP handler ──────────────────────────────────────────────────────────────
serve(async (req) => {
  if (req.method === "OPTIONS") {
    return new Response(null, {
      headers: {
        "Access-Control-Allow-Origin": "*",
        "Access-Control-Allow-Headers": "authorization, content-type",
      },
    });
  }

  try {
    const { channelName, uid = 0, role = "publisher", expireSeconds = 3600 } =
      await req.json();

    if (!channelName) {
      return new Response(JSON.stringify({ error: "channelName required" }), {
        status: 400,
        headers: { "Content-Type": "application/json" },
      });
    }

    const roleInt = role === "publisher" ? 1 : 2;
    const token = await buildRtcToken(channelName, uid, roleInt, expireSeconds);

    return new Response(JSON.stringify({ token, channelName, uid }), {
      headers: {
        "Content-Type": "application/json",
        "Access-Control-Allow-Origin": "*",
      },
    });
  } catch (e) {
    return new Response(JSON.stringify({ error: (e as Error).message }), {
      status: 500,
      headers: { "Content-Type": "application/json" },
    });
  }
});
