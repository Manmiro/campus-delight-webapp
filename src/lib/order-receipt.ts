import type { PlacedOrder } from '@/components/order-thank-you-dialog';
import { naira } from '@/lib/format';

const METHOD_LABEL: Record<string, string> = {
  cash_wallet: 'Cash wallet', tokens: 'Tokens', subscription_entitlement: 'Meal plan', food_credit: 'Eat Now & Pay Later',
};

export function receiptFilename(order: PlacedOrder) {
  return `campus-delight-receipt-${(order.reference ?? 'order').replace(/[^A-Za-z0-9-]/g, '')}.png`;
}

/** Plain-text receipt used for WhatsApp, email and share captions. */
export function receiptText(order: PlacedOrder) {
  const paidNow = order.method === 'food_credit' ? 0 : order.totalKobo;
  return [
    '🧾 Campus Delight receipt',
    order.reference ? `Order ${order.reference}` : null,
    `Outlet: ${order.outletName}`,
    ...order.items.map(i => `${i.quantity}× ${i.name} — ${naira(i.lineKobo)}`),
    order.fulfillment === 'delivery' ? `Delivery fee: ${naira(order.deliveryFeeKobo)}` : 'Pickup: Free',
    `${order.method === 'food_credit' ? 'Paid now' : 'Total paid'}: ${naira(paidNow)}`,
    `Paid with: ${METHOD_LABEL[order.method] ?? order.method}`,
    'campusdelight.net',
  ].filter(Boolean).join('\n');
}

/** Draws a branded receipt image in the browser. */
export async function buildReceiptImage(order: PlacedOrder, logoUrl: string): Promise<Blob> {
  const W = 1080, pad = 72, rowH = 64;
  const H = 980 + order.items.length * rowH;
  const c = document.createElement('canvas');
  c.width = W; c.height = H;
  const ctx = c.getContext('2d')!;
  const green = '#78A61B', gold = '#B8860B', ink = '#1f2a10', muted = '#6b7280';
  ctx.fillStyle = '#ffffff'; ctx.fillRect(0, 0, W, H);
  const g = ctx.createLinearGradient(0, 0, W, 300); g.addColorStop(0, green); g.addColorStop(1, '#3f5e0c');
  ctx.fillStyle = g; ctx.fillRect(0, 0, W, 300);
  try {
    const img = new Image(); img.crossOrigin = 'anonymous'; img.src = logoUrl; await img.decode();
    ctx.save(); ctx.beginPath(); ctx.arc(pad + 48, 110, 48, 0, Math.PI * 2); ctx.clip();
    ctx.drawImage(img, pad, 62, 96, 96); ctx.restore();
  } catch { /* logo optional */ }
  ctx.fillStyle = '#fff'; ctx.font = 'bold 44px sans-serif'; ctx.fillText('Campus Delight', pad + 120, 126);
  ctx.font = '600 30px sans-serif'; ctx.fillText('Order receipt', pad, 220);
  ctx.fillStyle = gold; ctx.font = 'bold 30px sans-serif';
  if (order.reference) { ctx.textAlign = 'right'; ctx.fillText(order.reference, W - pad, 220); ctx.textAlign = 'left'; }
  let y = 380;
  ctx.fillStyle = ink; ctx.font = 'bold 34px sans-serif'; ctx.fillText(`Thank you, ${order.firstName}!`, pad, y);
  y += 50; ctx.fillStyle = muted; ctx.font = '26px sans-serif';
  ctx.fillText(`${order.fulfillment === 'delivery' ? 'Delivery from' : 'Pickup at'} ${order.outletName}`, pad, y);
  y += 40; ctx.fillText(new Date().toLocaleString('en-NG', { dateStyle: 'medium', timeStyle: 'short' }), pad, y);
  y += 40; ctx.strokeStyle = '#e5e7eb'; ctx.setLineDash([10, 8]); ctx.beginPath(); ctx.moveTo(pad, y); ctx.lineTo(W - pad, y); ctx.stroke(); ctx.setLineDash([]);
  y += 60;
  const row = (l: string, r: string, font = '28px sans-serif', color = ink) => {
    ctx.font = font; ctx.fillStyle = color; ctx.textAlign = 'left';
    const max = W - pad * 2 - 260; let t = l; while (ctx.measureText(t).width > max && t.length > 4) t = t.slice(0, -2);
    ctx.fillText(t === l ? l : `${t}…`, pad, y); ctx.textAlign = 'right'; ctx.fillText(r, W - pad, y); ctx.textAlign = 'left'; y += rowH;
  };
  order.items.forEach(i => row(`${i.quantity}× ${i.name}`, naira(i.lineKobo)));
  y += 10; ctx.strokeStyle = '#e5e7eb'; ctx.beginPath(); ctx.moveTo(pad, y - 40); ctx.lineTo(W - pad, y - 40); ctx.stroke();
  row('Food', naira(order.foodKobo), '26px sans-serif', muted);
  row(order.fulfillment === 'delivery' ? 'Delivery fee' : 'Pickup', order.fulfillment === 'delivery' ? naira(order.deliveryFeeKobo) : 'Free', '26px sans-serif', muted);
  row('Paid with', METHOD_LABEL[order.method] ?? order.method, '26px sans-serif', muted);
  row(order.method === 'food_credit' ? 'Paid now' : 'Total paid', naira(order.method === 'food_credit' ? 0 : order.totalKobo), 'bold 40px sans-serif', green);
  if (order.method === 'food_credit' && order.creditTotalKobo !== undefined) row(`To repay within ${order.termDays} days`, naira(order.creditTotalKobo), '26px sans-serif', gold);
  ctx.fillStyle = '#f6f8ee'; ctx.fillRect(0, H - 110, W, 110);
  ctx.fillStyle = green; ctx.font = '600 26px sans-serif'; ctx.textAlign = 'center';
  ctx.fillText('Good food. Zero wahala. · campusdelight.net', W / 2, H - 48);
  return new Promise((res, rej) => c.toBlob(b => (b ? res(b) : rej(new Error('Receipt image failed'))), 'image/png'));
}
