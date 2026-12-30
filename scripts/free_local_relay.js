/**
 * DairyBook — Free Local Messaging Script (Zero npm packages, Node.js 18+)
 *
 * Binds strictly to http://127.0.0.1:3456 (local PC only, never exposed online).
 * DairyBook automatically connects to this script with NO URL setup needed in Settings!
 *
 * Two modes (100% honest & ban-safe — no unofficial WhatsApp Web scraping bots):
 *   1) Auto Silent Mode (official free-tier APIs):
 *      - WhatsApp: set WHATSAPP_PHONE_NUMBER_ID & WHATSAPP_ACCESS_TOKEN
 *        (optional: WHATSAPP_FESTIVAL_TEMPLATE_NAME & WHATSAPP_FESTIVAL_TEMPLATE_LANG)
 *        Uses Meta WhatsApp Business Cloud API v21.0 (free 1,000 service chats/month).
 *      - SMS: set FAST2SMS_API_KEY (or MSG91_AUTH_KEY + MSG91_FLOW_ID).
 *   2) ₹0 Free Local Queue Mode (no API keys needed):
 *      - Queues receipts & festival greetings into relay_queue.json.
 *      - Open http://127.0.0.1:3456/ in your browser to send cleanly one by one
 *        via wa.me / sms: with zero WhatsApp ban risk!
 *
 * Start on Windows: double-click scripts/start_free_relay.bat
 * Or run:           node scripts/free_local_relay.js
 */

import http from 'node:http';
import fs from 'node:fs';
import path from 'node:path';
import { fileURLToPath } from 'node:url';

const HOST = '127.0.0.1';
const PORT = Number(process.env.RELAY_PORT || 3456);
const __dirname = path.dirname(fileURLToPath(import.meta.url));
const QUEUE_FILE = path.join(__dirname, 'relay_queue.json');

const waPhoneNumberId = (process.env.WHATSAPP_PHONE_NUMBER_ID || '').trim();
const waAccessToken = (process.env.WHATSAPP_ACCESS_TOKEN || '').trim();
const waFestivalTemplate = (process.env.WHATSAPP_FESTIVAL_TEMPLATE_NAME || '').trim();
const waFestivalLang = (process.env.WHATSAPP_FESTIVAL_TEMPLATE_LANG || 'mr').trim();

const smsProvider = (process.env.SMS_PROVIDER || 'fast2sms').toLowerCase();
const fast2smsKey = (process.env.FAST2SMS_API_KEY || '').trim();
const msg91Key = (process.env.MSG91_AUTH_KEY || '').trim();
const msg91FlowId = (process.env.MSG91_FLOW_ID || '').trim();

const whatsappCanAutoSend = Boolean(waPhoneNumberId && waAccessToken);
const smsCanAutoSend =
  smsProvider === 'msg91'
    ? Boolean(msg91Key && msg91FlowId)
    : Boolean(fast2smsKey);

function readQueue() {
  try {
    if (!fs.existsSync(QUEUE_FILE)) return [];
    const raw = fs.readFileSync(QUEUE_FILE, 'utf8');
    const parsed = JSON.parse(raw);
    return Array.isArray(parsed) ? parsed : [];
  } catch {
    return [];
  }
}

function writeQueue(items) {
  fs.writeFileSync(QUEUE_FILE, JSON.stringify(items, null, 2), 'utf8');
}

function setCors(res) {
  res.setHeader('Access-Control-Allow-Origin', '*');
  res.setHeader('Access-Control-Allow-Methods', 'GET, POST, OPTIONS');
  res.setHeader('Access-Control-Allow-Headers', 'Content-Type');
}

function sendJson(res, status, data) {
  setCors(res);
  res.writeHead(status, { 'Content-Type': 'application/json; charset=utf-8' });
  res.end(JSON.stringify(data));
}

function readBody(req) {
  return new Promise((resolve, reject) => {
    let buf = '';
    req.on('data', (chunk) => {
      buf += chunk;
      if (buf.length > 256 * 1024) {
        reject(new Error('Payload too large'));
        req.destroy();
      }
    });
    req.on('end', () => {
      try {
        resolve(buf ? JSON.parse(buf) : {});
      } catch (err) {
        reject(err);
      }
    });
    req.on('error', reject);
  });
}

function escapeHtml(value) {
  return String(value ?? '')
    .replaceAll('&', '&amp;')
    .replaceAll('<', '&lt;')
    .replaceAll('>', '&gt;')
    .replaceAll('"', '&quot;');
}

async function sendViaMetaWhatsApp(payload) {
  const digits = String(payload.to || '').replace(/\D/g, '');
  const message = String(payload.message || '');
  const type = payload.type || 'receipt';
  const body =
    type === 'festival' && waFestivalTemplate
      ? {
          messaging_product: 'whatsapp',
          to: digits,
          type: 'template',
          template: {
            name: waFestivalTemplate,
            language: { code: waFestivalLang },
            components: [
              {
                type: 'body',
                parameters: [
                  { type: 'text', text: String(payload.memberName || 'सभासद') },
                  { type: 'text', text: message.replace(/\s+/g, ' ').slice(0, 900) },
                  { type: 'text', text: String(payload.dairyName || 'DairyBook') },
                ],
              },
            ],
          },
        }
      : {
          messaging_product: 'whatsapp',
          to: digits,
          type: 'text',
          text: { preview_url: false, body: message },
        };

  const apiRes = await fetch(
    `https://graph.facebook.com/v21.0/${waPhoneNumberId}/messages`,
    {
      method: 'POST',
      headers: {
        Authorization: `Bearer ${waAccessToken}`,
        'Content-Type': 'application/json',
      },
      body: JSON.stringify(body),
    },
  );
  const data = await apiRes.json();
  if (!apiRes.ok) {
    return { ok: false, error: data };
  }
  return { ok: true, id: data?.messages?.[0]?.id ?? null };
}

async function sendViaSmsGateway(payload) {
  const digits = String(payload.to || '').replace(/\D/g, '');
  const indian10 = digits.length >= 10 ? digits.slice(-10) : '';
  const message = String(payload.message || '');

  if (smsProvider === 'msg91') {
    const apiRes = await fetch('https://control.msg91.com/api/v5/flow/', {
      method: 'POST',
      headers: { authkey: msg91Key, 'Content-Type': 'application/json' },
      body: JSON.stringify({
        template_id: msg91FlowId,
        short_url: '0',
        recipients: [
          {
            mobiles: `91${indian10}`,
            name: String(payload.memberName || ''),
            message,
            dairy: String(payload.dairyName || ''),
          },
        ],
      }),
    });
    const data = await apiRes.json();
    return apiRes.ok ? { ok: true, data } : { ok: false, error: data };
  }

  const apiRes = await fetch('https://www.fast2sms.com/dev/bulkV2', {
    method: 'POST',
    headers: { authorization: fast2smsKey, 'Content-Type': 'application/json' },
    body: JSON.stringify({
      route: 'q',
      message,
      language: 'unicode',
      numbers: indian10,
    }),
  });
  const data = await apiRes.json();
  return apiRes.ok && data?.return !== false
    ? { ok: true, data }
    : { ok: false, error: data };
}

function renderDashboardHtml(items) {
  const pending = items.filter((i) => !i.done);
  const rows = pending
    .map((item) => {
      const link =
        item.channel === 'sms'
          ? `sms:+${encodeURIComponent(item.to)}?body=${encodeURIComponent(item.message)}`
          : `https://wa.me/${encodeURIComponent(item.to)}?text=${encodeURIComponent(item.message)}`;
      return `
        <div class="card">
          <div class="row">
            <strong>${escapeHtml(item.memberName || item.to)}</strong>
            <span class="pill">${escapeHtml(item.channel.toUpperCase())} • ${escapeHtml(item.type)}</span>
          </div>
          <div class="muted">${escapeHtml(item.to)} • ${escapeHtml(item.createdAt)}</div>
          <pre>${escapeHtml(item.message)}</pre>
          <div class="actions">
            <a class="btn" target="_blank" rel="noopener" href="${link}">Open & Send</a>
            <form method="POST" action="/queue/done?id=${encodeURIComponent(item.id)}">
              <button type="submit" class="btn secondary">Mark Sent</button>
            </form>
          </div>
        </div>`;
    })
    .join('');

  return `<!doctype html>
<html lang="en"><head><meta charset="utf-8"><meta name="viewport" content="width=device-width,initial-scale=1">
<title>DairyBook Free Relay Queue</title>
<style>
  body{font-family:system-ui,sans-serif;max-width:720px;margin:24px auto;padding:0 16px;background:#f4f8fc;color:#0f172a}
  h1{margin:0 0 6px} .sub{color:#475569;margin:0 0 16px;font-size:14px}
  .status{display:flex;gap:8px;flex-wrap:wrap;margin-bottom:18px}
  .badge{padding:6px 10px;border-radius:999px;font-size:12px;font-weight:700;background:#e2e8f0}
  .ok{background:#dcfce7;color:#166534}
  .card{background:#fff;border:1px solid #cbd5e1;border-radius:12px;padding:12px;margin-bottom:10px}
  .row{display:flex;justify-content:space-between;align-items:center;gap:8px}
  .pill{font-size:11px;font-weight:700;background:#e0f2fe;color:#0369a1;padding:3px 8px;border-radius:999px}
  .muted{font-size:12px;color:#64748b;margin:4px 0}
  pre{white-space:pre-wrap;background:#f8fafc;border-radius:8px;padding:8px;font-size:13px;margin:8px 0}
  .actions{display:flex;gap:8px} .btn{padding:7px 12px;border-radius:8px;background:#0284c7;color:#fff;text-decoration:none;border:0;font-weight:600;cursor:pointer;font-size:13px}
  .secondary{background:#e2e8f0;color:#0f172a}
</style></head><body>
  <h1>DairyBook Free Local Relay</h1>
  <p class="sub">Listening on http://${HOST}:${PORT} (local PC only).</p>
  <div class="status">
    <span class="badge ${whatsappCanAutoSend ? 'ok' : ''}">WhatsApp Auto: ${whatsappCanAutoSend ? 'ON (Meta Cloud API)' : 'Queue Mode (₹0)'}</span>
    <span class="badge ${smsCanAutoSend ? 'ok' : ''}">SMS Auto: ${smsCanAutoSend ? `ON (${smsProvider})` : 'Queue Mode (₹0)'}</span>
    <span class="badge">Pending: ${pending.length}</span>
  </div>
  ${rows || '<p class="muted">No pending messages in queue.</p>'}
</body></html>`;
}

const server = http.createServer(async (req, res) => {
  setCors(res);
  if (req.method === 'OPTIONS') {
    res.writeHead(204);
    res.end();
    return;
  }

  const reqUrl = new URL(req.url || '/', `http://${HOST}:${PORT}`);

  if (req.method === 'GET' && reqUrl.pathname === '/health') {
    const queuedCount = readQueue().filter((i) => !i.done).length;
    return sendJson(res, 200, {
      ok: true,
      whatsappCanAutoSend,
      smsCanAutoSend,
      queuedCount,
    });
  }

  if (req.method === 'GET' && reqUrl.pathname === '/') {
    const html = renderDashboardHtml(readQueue());
    res.writeHead(200, { 'Content-Type': 'text/html; charset=utf-8' });
    res.end(html);
    return;
  }

  if (req.method === 'POST' && reqUrl.pathname === '/queue/done') {
    const id = reqUrl.searchParams.get('id');
    const items = readQueue().map((item) =>
      item.id === id ? { ...item, done: true } : item,
    );
    writeQueue(items);
    res.writeHead(303, { Location: '/' });
    res.end();
    return;
  }

  if (
    req.method === 'POST' &&
    (reqUrl.pathname === '/send-whatsapp' || reqUrl.pathname === '/send-sms')
  ) {
    try {
      const payload = await readBody(req);
      const isSms = reqUrl.pathname === '/send-sms';
      const to = String(payload.to || '').replace(/\D/g, '');
      const message = String(payload.message || '').trim();
      if (!to || !message) {
        return sendJson(res, 400, {
          ok: false,
          sent: false,
          error: 'Both "to" and "message" are required.',
        });
      }

      if (!isSms && whatsappCanAutoSend) {
        const result = await sendViaMetaWhatsApp(payload);
        if (!result.ok) {
          return sendJson(res, 502, { ok: false, sent: false, error: result.error });
        }
        return sendJson(res, 200, { ok: true, sent: true, mode: 'cloud_api', id: result.id });
      }

      if (isSms && smsCanAutoSend) {
        const result = await sendViaSmsGateway(payload);
        if (!result.ok) {
          return sendJson(res, 502, { ok: false, sent: false, error: result.error });
        }
        return sendJson(res, 200, { ok: true, sent: true, mode: smsProvider });
      }

      // Free local queue fallback: honestly report sent=false, queued=true (HTTP 202)
      const queue = readQueue();
      queue.unshift({
        id: `${Date.now()}_${Math.random().toString(36).slice(2, 7)}`,
        channel: isSms ? 'sms' : 'whatsapp',
        type: String(payload.type || 'receipt'),
        to,
        memberName: String(payload.memberName || ''),
        message,
        createdAt: new Date().toLocaleString('en-IN'),
        done: false,
      });
      writeQueue(queue.slice(0, 500));
      return sendJson(res, 202, {
        ok: true,
        sent: false,
        queued: true,
        dashboard: `http://${HOST}:${PORT}/`,
      });
    } catch (err) {
      return sendJson(res, 400, { ok: false, sent: false, error: String(err) });
    }
  }

  sendJson(res, 404, { ok: false, error: 'Not found' });
});

server.listen(PORT, HOST, () => {
  console.log(`DairyBook Free Local Relay running at http://${HOST}:${PORT}`);
  console.log(
    `WhatsApp Auto: ${whatsappCanAutoSend ? 'Meta Cloud API' : 'Free Queue Mode'}`,
  );
  console.log(
    `SMS Auto: ${smsCanAutoSend ? smsProvider : 'Free Queue Mode'}`,
  );
});
