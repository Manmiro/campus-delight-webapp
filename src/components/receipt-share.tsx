import { useEffect, useState } from 'react';
import { Download, Mail, MessageCircle, Receipt, Share2 } from 'lucide-react';
import { toast } from 'sonner';
import logo from '@/assets/logo';
import type { PlacedOrder } from '@/components/order-thank-you-dialog';
import { downloadBlob } from '@/lib/download';
import { buildReceiptImage, receiptFilename, receiptText } from '@/lib/order-receipt';

export function ReceiptShare({ order }: { order: PlacedOrder }) {
  const [open, setOpen] = useState(false);
  const [blob, setBlob] = useState<Blob | null>(null);
  // Build the image up front so download/share keep the tap's user activation.
  useEffect(() => {
    let live = true;
    buildReceiptImage(order, logo.url).then(b => { if (live) setBlob(b); }).catch(() => {});
    return () => { live = false; };
  }, [order]);

  const text = receiptText(order);
  const name = receiptFilename(order);
  const file = blob ? new File([blob], name, { type: 'image/png' }) : null;
  const canShareFile = !!file && typeof navigator !== 'undefined' && !!navigator.canShare?.({ files: [file] });

  const share = async () => {
    try {
      if (canShareFile && file) await navigator.share({ files: [file], title: 'Campus Delight receipt', text });
      else if (navigator.share) await navigator.share({ title: 'Campus Delight receipt', text });
      else { await navigator.clipboard.writeText(text); toast.success('Receipt copied — paste it anywhere 🍲'); }
    } catch (e) { if ((e as DOMException).name !== 'AbortError') toast.error('Sharing didn’t work here — try download instead.'); }
  };
  const download = () => {
    if (!blob) { toast('Your receipt is still cooking… try again in a second.'); return; }
    downloadBlob(blob, name); toast.success('Receipt saved to your device 🧾');
  };
  const shareWhatsApp = async () => {
    if (!file) { toast('Your receipt is still cooking… try again in a second.'); return; }
    if (!canShareFile || !navigator.share) {
      downloadBlob(file, name);
      toast('Image sharing isn’t available here. Attach the downloaded receipt in WhatsApp 🧾');
      return;
    }
    try {
      await navigator.share({ files: [file], title: 'Campus Delight receipt' });
    } catch (e) {
      if ((e as DOMException).name !== 'AbortError') toast.error('Sharing didn’t work here — try download instead.');
    }
  };

  const options = [
    { label: 'Download', Icon: Download, onClick: download, cls: 'bg-primary text-primary-foreground' },
    { label: 'WhatsApp', Icon: MessageCircle, onClick: shareWhatsApp, cls: 'bg-primary text-primary-foreground' },
    { label: 'Email', Icon: Mail, href: `mailto:?subject=${encodeURIComponent('My Campus Delight receipt')}&body=${encodeURIComponent(text)}`, cls: 'bg-golden text-golden-foreground' },
    { label: 'More', Icon: Share2, onClick: share, cls: 'bg-foreground text-background' },
  ];

  return <div className="rounded-lg border border-dashed border-primary/40 p-3">
    <button type="button" onClick={() => setOpen(o => !o)} aria-expanded={open}
      className="group flex w-full items-center justify-center gap-2 rounded-full bg-gradient-brand px-4 py-3 font-bold text-primary-foreground shadow-glow transition-transform hover:scale-[1.02] active:scale-95">
      <Receipt className="h-5 w-5 animate-wiggle motion-reduce:animate-none" />
      {open ? 'Hide receipt options' : 'Download & share receipt'}
    </button>
    {open && <div className="mt-3 grid grid-cols-4 gap-2">
      {options.map((o, i) => {
        const inner = <><span className={`grid h-12 w-12 place-items-center rounded-full ${o.cls} shadow-soft`}><o.Icon className="h-5 w-5" /></span><span className="text-xs font-semibold">{o.label}</span></>;
        const cls = 'flex flex-col items-center gap-1 animate-pop-in motion-reduce:animate-none';
        const style = { animationDelay: `${i * 80}ms`, animationFillMode: 'both' as const };
        return o.href
          ? <a key={o.label} href={o.href} target="_blank" rel="noreferrer" className={cls} style={style}>{inner}</a>
          : <button key={o.label} type="button" onClick={o.onClick} className={cls} style={style}>{inner}</button>;
      })}
    </div>}
  </div>;
}
