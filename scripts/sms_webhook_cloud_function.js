/**
 * DairyBook — Direct SMS Gateway Webhook Script (Fast2SMS / MSG91 Relay)
 *
 * Deploy as a Firebase Cloud Function (HTTP) or Node.js Express endpoint,
 * then paste the HTTPS URL into:
 *   DairyBook -> Settings -> SMS Feed Receipt -> Direct Send -> Webhook URL
 *
 * Important Indian SMS & Free-Tier Reality:
 *   - Web browsers cannot access a phone SIM card to send SMS silently.
 *   - There is no unlimited free cloud SMS API; Fast2SMS / MSG91 / Twilio give
 *     small trial/test credits and then charge per SMS.
 *   - Automated Indian business SMS requires TRAI DLT registration for
 *     sender ID and message templates.
 *
 * Environment variables:
 *   SMS_PROVIDER       ('fast2sms' or 'msg91'; defaults to 'fast2sms')
 *   FAST2SMS_API_KEY   (API key from fast2sms.com -> Dev API)
 *   MSG91_AUTH_KEY     (Optional Auth Key if SMS_PROVIDER='msg91')
 *   MSG91_FLOW_ID      (Optional approved DLT Flow ID for MSG91)
 *   WEBHOOK_SECRET     (Optional shared secret header X-Webhook-Secret)
 *
 * Expected POST JSON body from DairyBook:
 *   {
 *     "type": "receipt" | "festival",
 *     "to": "919823011223",
 *     "message": "Dairy Name...",
 *     "memberName": "Ramesh Kale",
 *     "memberId": "M-12",
 *     "dairyName": "Dairy Name"
 *   }
 */

export async function sendSmsReceipt(req, res) {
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

  const { to, message, memberName = '', dairyName = '' } = req.body || {};
  const digits = String(to || '').replace(/\D/g, '');
  const indian10 = digits.length >= 10 ? digits.slice(-10) : '';
  if (!indian10 || !message) {
    return res.status(400).json({ error: 'Both valid "to" and "message" are required' });
  }

  const provider = (process.env.SMS_PROVIDER || 'fast2sms').toLowerCase();

  try {
    if (provider === 'msg91') {
      const authKey = process.env.MSG91_AUTH_KEY;
      const flowId = process.env.MSG91_FLOW_ID;
      if (!authKey || !flowId) {
        return res.status(500).json({ error: 'Missing MSG91_AUTH_KEY or MSG91_FLOW_ID' });
      }
      const apiRes = await fetch('https://control.msg91.com/api/v5/flow/', {
        method: 'POST',
        headers: {
          authkey: authKey,
          'Content-Type': 'application/json',
        },
        body: JSON.stringify({
          template_id: flowId,
          short_url: '0',
          recipients: [
            {
              mobiles: `91${indian10}`,
              name: String(memberName),
              message: String(message),
              dairy: String(dairyName),
            },
          ],
        }),
      });
      const data = await apiRes.json();
      if (!apiRes.ok) {
        return res.status(apiRes.status).json({ ok: false, error: data });
      }
      return res.status(200).json({ ok: true, provider: 'msg91', data });
    }

    // Default: Fast2SMS Quick Route (supports Unicode Marathi; switch to 'dlt' route in prod)
    const apiKey = process.env.FAST2SMS_API_KEY;
    if (!apiKey) {
      return res.status(500).json({ error: 'Missing FAST2SMS_API_KEY' });
    }
    const apiRes = await fetch('https://www.fast2sms.com/dev/bulkV2', {
      method: 'POST',
      headers: {
        authorization: apiKey,
        'Content-Type': 'application/json',
      },
      body: JSON.stringify({
        route: 'q',
        message: String(message),
        language: 'unicode',
        numbers: indian10,
      }),
    });
    const data = await apiRes.json();
    if (!apiRes.ok || data?.return === false) {
      return res.status(apiRes.status || 400).json({ ok: false, error: data });
    }
    return res.status(200).json({ ok: true, provider: 'fast2sms', data });
  } catch (err) {
    return res.status(500).json({ ok: false, error: String(err) });
  }
}
