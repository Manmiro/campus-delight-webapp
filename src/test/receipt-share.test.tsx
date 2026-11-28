import { cleanup, fireEvent, render, screen, waitFor } from '@testing-library/react';
import { afterEach, beforeEach, describe, expect, it, vi } from 'vitest';
import { ReceiptShare } from '@/components/receipt-share';
import type { PlacedOrder } from '@/components/order-thank-you-dialog';

const mocks = vi.hoisted(() => ({ build: vi.fn(), download: vi.fn(), toast: Object.assign(vi.fn(), { success: vi.fn(), error: vi.fn() }) }));
vi.mock('@/assets/logo', () => ({ default: { url: '/logo.png' } }));
vi.mock('@/lib/order-receipt', () => ({ buildReceiptImage: mocks.build, receiptFilename: () => 'receipt-CD1082.png', receiptText: () => 'Order CD1082' }));
vi.mock('@/lib/download', () => ({ downloadBlob: mocks.download }));
vi.mock('sonner', () => ({ toast: mocks.toast }));

const order: PlacedOrder = { reference: 'CD1082', firstName: 'Chioma', outletName: 'Campus kitchen', items: [], fulfillment: 'pickup', address: '', foodKobo: 100000, deliveryFeeKobo: 0, totalKobo: 100000, method: 'cash_wallet', burst: 1 };
const share = vi.fn();
const canShare = vi.fn();
beforeEach(() => {
  vi.clearAllMocks();
  mocks.build.mockResolvedValue(new Blob(['receipt-image'], { type: 'image/png' }));
  share.mockResolvedValue(undefined);
  canShare.mockReturnValue(true);
  Object.defineProperty(navigator, 'share', { configurable: true, value: share });
  Object.defineProperty(navigator, 'canShare', { configurable: true, value: canShare });
});
afterEach(cleanup);

async function openOptions() {
  render(<ReceiptShare order={order} />);
  fireEvent.click(screen.getByRole('button', { name: 'Download & share receipt' }));
  await waitFor(() => expect(canShare).toHaveBeenCalled());
}

describe('WhatsApp receipt image sharing', () => {
  it('shares the PNG file through the device menu without substituting typed receipt text', async () => {
    await openOptions();
    fireEvent.click(screen.getByRole('button', { name: 'WhatsApp' }));
    expect(share).toHaveBeenCalledWith({ files: [expect.any(File)], title: 'Campus Delight receipt' });
    const file = share.mock.calls[0]?.[0]?.files[0] as File | undefined;
    expect(file?.name).toBe('receipt-CD1082.png');
    expect(file?.type).toBe('image/png');
    expect(mocks.download).not.toHaveBeenCalled();
  });
  it('downloads the image when file sharing is unsupported rather than sharing text', async () => {
    canShare.mockReturnValue(false);
    await openOptions();
    fireEvent.click(screen.getByRole('button', { name: 'WhatsApp' }));
    expect(mocks.download).toHaveBeenCalledWith(expect.any(File), 'receipt-CD1082.png');
    expect(share).not.toHaveBeenCalled();
  });
  it('does not download or show an error when the user cancels the menu', async () => {
    share.mockRejectedValue(new DOMException('Cancelled', 'AbortError'));
    await openOptions();
    fireEvent.click(screen.getByRole('button', { name: 'WhatsApp' }));
    await waitFor(() => expect(share).toHaveBeenCalled());
    expect(mocks.download).not.toHaveBeenCalled();
    expect(mocks.toast.error).not.toHaveBeenCalled();
  });
});