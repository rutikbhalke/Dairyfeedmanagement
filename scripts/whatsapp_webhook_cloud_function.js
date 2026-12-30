/**
 * DairyBook — Direct WhatsApp Business Cloud API Webhook Script
 *
 * Deploy as a Firebase Cloud Function (HTTP) or Node.js Express endpoint,
 * then paste the HTTPS URL into:
 *   DairyBook -> Settings -> WhatsApp Feed Receipt -> Direct Send -> Webhook URL
 *
 * Required environment variables:
 *   WHATSAPP_PHONE_NUMBER_ID  (Meta WhatsApp Business Phone Number ID)
 *   WHATSAPP_ACCESS_TOKEN     (Permanent System User Access Token from Meta)
 *   WEBHOOK_SECRET            (Optional shared secret header X-Webhook-Secret)
 *   WHATSAPP_FESTIVAL_TEMPLATE_NAME (Optional approved Meta template for ban-safe bulk greetings)
 *   WHATSAPP_FESTIVAL_TEMPLATE_LANG (Defaults to 'mr')
 *
 * Ban-Safety Note:
 *   Sending via the official Meta WhatsApp Business Cloud API with approved templates
 *   for festival broadcasts (outside the 24-hour customer service window) prevents
 *   personal account bans and enforces Meta's quality & throughput limits automatically.
 *
 * Expected POST JSON body from DairyBook:
 *   {
 *     "type": "receipt" | "festival",
 *     "to": "919823011223",
 *     "message": "*Dairy Name*...",
 *     "memberName": "Ramesh Kale",
 *     "memberId": "M-12",
 *     "dairyName": "Dairy Name",
 *     "totalAmount": 1500,        // receipt only
 *     "pendingBalance": 4500,     // receipt only
 *     "issuedDate": "2026-12-25T10:00:00.000"
 *   }
 */

export async function sendWhatsAppReceipt(req, res) {
  // CORS support for Flutter Web
  res.set('Access-Control-Allow-Origin', '*');
  res.set('Access-Control-Allow-Methods', 'POST, OPTIONS');
  res.set('Access-Control-Allow-Headers', 'Content-Type, X-Webhook-Secret');
  if (req.method === 'OPTIONS') {
    return res.status(204).send('');
  }
  if (req.method !== 'POST') {
    return res.status(405).json({ error: 'Method not allowed' });
  }

  const secret = process.env.WEBHOOK_SECRET;
  if (secret && req.get('X-Webhook-Secret') !== secret) {
    return res.status(401).json({ error: 'Unauthorized' });
  }

  const phoneNumberId = process.env.WHATSAPP_PHONE_NUMBER_ID;
  const accessToken = process.env.WHATSAPP_ACCESS_TOKEN;
  if (!phoneNumberId || !accessToken) {
    return res.status(500).json({
      error: 'Missing WHATSAPP_PHONE_NUMBER_ID or WHATSAPP_ACCESS_TOKEN',
    });
  }

  const { type = 'receipt', to, message, memberName = '', dairyName = '' } = req.body || {};
  const digits = String(to || '').replace(/\D/g, '');
  if (!digits || !message) {
    return res.status(400).json({ error: 'Both "to" and "message" are required' });
  }

  const festivalTemplate = process.env.WHATSAPP_FESTIVAL_TEMPLATE_NAME;
  const festivalLang = process.env.WHATSAPP_FESTIVAL_TEMPLATE_LANG || 'mr';

  const body =
    type === 'festival' && festivalTemplate
      ? {
          messaging_product: 'whatsapp',
          to: digits,
          type: 'template',
          template: {
            name: festivalTemplate,
            language: { code: festivalLang },
            components: [
              {
                type: 'body',
                parameters: [
                  { type: 'text', text: String(memberName || 'सभासद') },
                  { type: 'text', text: String(message).replace(/\s+/g, ' ').slice(0, 900) },
                  { type: 'text', text: String(dairyName || 'DairyBook') },
                ],
              },
            ],
          },
        }
      : {
          messaging_product: 'whatsapp',
          to: digits,
          type: 'text',
          text: { preview_url: false, body: String(message) },
        };

  const url = `https://graph.facebook.com/v21.0/${phoneNumberId}/messages`;
  try {
    const apiRes = await fetch(url, {
      method: 'POST',
      headers: {
        Authorization: `Bearer ${accessToken}`,
        'Content-Type': 'application/json',
      },
      body: JSON.stringify(body),
    });

    const data = await apiRes.json();
    if (!apiRes.ok) {
      return res.status(apiRes.status).json({ ok: false, error: data });
    }
    return res.status(200).json({ ok: true, id: data?.messages?.[0]?.id ?? null });
  } catch (err) {
    return res.status(500).json({ ok: false, error: String(err) });
  }
}
