import { createFileRoute } from '@tanstack/react-router'
import { useState } from "react";
import { useServerFn } from '@tanstack/react-start';
import { setOutletDeliveryFee } from '@/lib/delivery.functions';
import { deliveryFeeSchema } from '@/lib/delivery-rules';
import { useSuspenseQuery, useMutation, useQueryClient } from "@tanstack/react-query";
import { supabase } from "@/integrations/supabase/client";
import { toast } from "sonner";
import { Plus, Bike, Save, Pencil, Trash2, ImagePlus } from "lucide-react";
import { Dialog, DialogContent, DialogFooter, DialogHeader, DialogTitle, DialogDescription } from "@/components/ui/dialog";
import { staffAssignmentQuery, myMenuQuery, myPlanPricesQuery, outletDeliveryQuery } from "@/lib/queries";
import { naira } from "@/lib/format";
import { Card, CardContent, CardHeader, CardTitle } from "@/components/ui/card";
import { Button } from "@/components/ui/button";
import { Input } from "@/components/ui/input";
import { Label } from "@/components/ui/label";
import { Switch } from "@/components/ui/switch";
import { Select, SelectContent, SelectItem, SelectTrigger, SelectValue } from "@/components/ui/select";
import { Table, TableBody, TableCell, TableHead, TableHeader, TableRow } from "@/components/ui/table";
import { showFoodieError } from "@/lib/foodie-errors";

export const Route = createFileRoute("/_authenticated/outlet/menu")({
  component: OutletMenu,
  head: () => ({ meta: [{"title": "Menu & Pricing — Campus Delight"}, {"name": "description", "content": "View and manage menu & pricing in your Campus Delight account."}, {"property": "og:title", "content": "Menu & Pricing — Campus Delight"}, {"property": "og:description", "content": "View and manage menu & pricing in your Campus Delight account."}, {"property": "og:type", "content": "website"}, {"name": "twitter:card", "content": "summary"}] }),
});

const CATEGORIES = ["rice", "pastries", "swallow", "drinks", "snacks", "sides"] as const;
const PLANS = ["weekend", "weekly", "monthly"] as const;
const TIERS = ["basic", "standard", "turbo"] as const;

function OutletMenu() {
  const qc = useQueryClient();
  const { data: assignment } = useSuspenseQuery(staffAssignmentQuery);
  const outletId = assignment?.outlet_id ?? "";
  const isManager = assignment?.staff_role === "outlet_manager";
  const priceEditLocked = assignment?.outlet?.price_edit_locked ?? false;
  const canEditPrices = isManager && !priceEditLocked;
  const { data: menu } = useSuspenseQuery(myMenuQuery(outletId));
  const { data: prices } = useSuspenseQuery(myPlanPricesQuery(outletId));
  const { data: delivery } = useSuspenseQuery(outletDeliveryQuery(outletId));
  const submitDeliveryFee = useServerFn(setOutletDeliveryFee);
  const [deliveryDraft, setDeliveryDraft] = useState<string | null>(null);
  const saveDelivery = useMutation({
    mutationFn: async () => {
      const draft = deliveryDraft ?? String((delivery?.delivery_fee_kobo ?? 0) / 100);
      if (!/^\d+(\.\d{1,2})?$/.test(draft.trim())) throw new Error('Enter a valid delivery fee in naira.');
      const data = deliveryFeeSchema.parse({ outletId, feeKobo: Math.round(Number(draft) * 100) });
      await submitDeliveryFee({ data });
    },
    onSuccess: () => {
      toast.success('Delivery fee saved');
      setDeliveryDraft(null);
      void qc.invalidateQueries({ queryKey: ['delivery-fee', outletId] });
      void qc.invalidateQueries({ queryKey: ['me', 'profile'] });
    },
    onError: (error) => showFoodieError(error, 'Could not save delivery fee'),
  });

  const [name, setName] = useState("");
  const [category, setCategory] = useState("rice");
  const [price, setPrice] = useState("");
  const [creditEligible, setCreditEligible] = useState(true);
  const [priceDrafts, setPriceDrafts] = useState<Record<string, string>>({});

  const addItem = useMutation({
    mutationFn: async () => {
      if (!name || !price) throw new Error("Item name and price are required");
      const { error } = await supabase.from("menu_items").insert({
        outlet_id: outletId,
        name: name.trim(),
        category,
        price_kobo: Math.round(Number(price) * 100),
        is_credit_eligible: creditEligible,
      });
      if (error) throw new Error(error.message);
    },
    onSuccess: () => {
      toast.success("Menu item added");
      setName(""); setPrice("");
      void qc.invalidateQueries({ queryKey: ["menu", outletId] });
    },
    onError: (e) => showFoodieError(e, "Could not add item"),
  });

  const patchItem = useMutation({
    mutationFn: async ({ id, patch }: { id: string; patch: Record<string, unknown> }) => {
      const { error } = await supabase.from("menu_items").update(patch as { [key: string]: never }).eq("id", id);
      if (error) throw new Error(error.message);
    },
    onSuccess: () => void qc.invalidateQueries({ queryKey: ["menu", outletId] }),
    onError: (e) => showFoodieError(e, "Update failed"),
  });

  const [editing, setEditing] = useState<{ id: string; name: string; category: string; price: string; photoUrl: string | null; file: File | null } | null>(null);
  const [deleting, setDeleting] = useState<{ id: string; name: string } | null>(null);

  const saveEdit = useMutation({
    mutationFn: async () => {
      if (!editing) return;
      const n = editing.name.trim();
      if (!n) throw new Error("Item name is required");
      if (!/^\d+(\.\d{1,2})?$/.test(editing.price.trim()) || Number(editing.price) <= 0) throw new Error("Enter a valid price in naira");
      let imagePath: string | undefined;
      if (editing.file) {
        if (!["image/jpeg", "image/png", "image/webp"].includes(editing.file.type)) throw new Error("Use a JPG, PNG or WebP photo");
        if (editing.file.size > 5 * 1024 * 1024) throw new Error("Photo must be 5 MB or smaller");
        imagePath = `${outletId}/${editing.id}-${Date.now()}.${editing.file.type.split("/")[1]}`;
        const up = await supabase.storage.from("menu-images").upload(imagePath, editing.file, { contentType: editing.file.type });
        if (up.error) throw new Error(up.error.message);
      }
      const { error } = await supabase.from("menu_items")
        .update({ name: n, category: editing.category, price_kobo: Math.round(Number(editing.price) * 100), ...(imagePath ? { image_url: imagePath } : {}) })
        .eq("id", editing.id).eq("outlet_id", outletId);
      if (error) throw new Error(error.message);
    },
    onSuccess: () => { toast.success("Menu item updated"); setEditing(null); void qc.invalidateQueries({ queryKey: ["menu", outletId] }); },
    onError: (e) => showFoodieError(e, "Could not update item"),
  });

  const deleteItem = useMutation({
    mutationFn: async (id: string) => {
      const { error } = await supabase.from("menu_items").delete().eq("id", id).eq("outlet_id", outletId);
      if (error) throw new Error(error.message);
    },
    onSuccess: () => { toast.success("Menu item deleted"); setDeleting(null); void qc.invalidateQueries({ queryKey: ["menu", outletId] }); },
    onError: (e) => showFoodieError(e, "Could not delete item"),
  });

  const savePrice = useMutation({
    mutationFn: async ({ plan, tier, priceKobo }: { plan: string; tier: string; priceKobo: number }) => {
      const { error } = await supabase
        .from("outlet_plan_prices")
        .upsert({ outlet_id: outletId, plan, tier, price_kobo: priceKobo, is_active: true }, { onConflict: "outlet_id,plan,tier" });
      if (error) throw new Error(error.message);
    },
    onSuccess: () => {
      toast.success("Price saved");
      void qc.invalidateQueries({ queryKey: ["plan-prices", outletId] });
    },
    onError: (e) => showFoodieError(e, "Could not save price"),
  });

  return (
    <div className="space-y-8">
      <section className="border-b border-border pb-6">
        <h1 className="flex items-center gap-2 font-display text-xl font-bold"><Bike className="h-6 w-6 text-primary" /> Delivery & pickup</h1>
        <p className="mt-1 text-sm text-muted-foreground">Pickup is free. Delivery currently costs {naira(delivery?.delivery_fee_kobo)} at your outlet.</p>
        {isManager && <div className="mt-4 flex flex-wrap items-end gap-3">
          <div><Label htmlFor="delivery-fee">Delivery fee (₦)</Label><Input id="delivery-fee" className="mt-1 w-40" inputMode="decimal" value={deliveryDraft ?? String((delivery?.delivery_fee_kobo ?? 0) / 100)} onChange={(event) => setDeliveryDraft(event.target.value)} /></div>
          <Button onClick={() => saveDelivery.mutate()} disabled={saveDelivery.isPending || deliveryDraft === null}><Save className="mr-2 h-4 w-4" />{saveDelivery.isPending ? 'Saving…' : 'Save delivery fee'}</Button>
        </div>}
      </section>
      {canEditPrices && (
        <Card>
          <CardHeader className="pb-2"><CardTitle className="font-display text-lg">Add a menu item</CardTitle></CardHeader>
          <CardContent>
            <div className="flex flex-wrap items-end gap-3">
              <div className="min-w-48 flex-1">
                <Label htmlFor="mi-name">Item name</Label>
                <Input id="mi-name" value={name} onChange={(e) => setName(e.target.value)} placeholder="Jollof rice and beef" />
              </div>
              <div className="w-40">
                <Label>Category</Label>
                <Select value={category} onValueChange={setCategory}>
                  <SelectTrigger className="mt-1 w-full"><SelectValue /></SelectTrigger>
                  <SelectContent>{CATEGORIES.map((c) => <SelectItem key={c} value={c} className="capitalize">{c}</SelectItem>)}</SelectContent>
                </Select>
              </div>
              <div className="w-36">
                <Label htmlFor="mi-price">Price (₦)</Label>
                <Input id="mi-price" inputMode="decimal" value={price} onChange={(e) => setPrice(e.target.value)} placeholder="1500" />
              </div>
              <div className="flex items-center gap-2 pb-2">
                <Switch id="mi-credit" checked={creditEligible} onCheckedChange={setCreditEligible} />
                <Label htmlFor="mi-credit" className="text-xs">Pay-later eligible</Label>
              </div>
              <Button onClick={() => addItem.mutate()} disabled={addItem.isPending}>
                <Plus className="mr-1 h-4 w-4" /> Add
              </Button>
            </div>
          </CardContent>
        </Card>
      )}

      <Card>
        <CardHeader className="pb-2"><CardTitle className="font-display text-lg">Menu items</CardTitle></CardHeader>
        <CardContent className="p-0">
          <Table>
            <TableHeader>
              <TableRow>
                <TableHead>Item</TableHead>
                <TableHead>Category</TableHead>
                <TableHead className="text-right">Price</TableHead>
                <TableHead>Available</TableHead>
                <TableHead>Pay-later</TableHead>
                {isManager && <TableHead className="text-right">Actions</TableHead>}
              </TableRow>
            </TableHeader>
            <TableBody>
              {menu.map((m) => (
                <TableRow key={m.id}>
                  <TableCell className="text-sm font-medium"><div className="flex items-center gap-2">{m.photo_url ? <img src={m.photo_url} alt="" className="h-9 w-9 shrink-0 rounded-lg object-cover" /> : <span className="grid h-9 w-9 shrink-0 place-items-center rounded-lg bg-muted text-muted-foreground"><ImagePlus className="h-4 w-4" /></span>}<span className="min-w-0">{m.name}</span></div></TableCell>
                  <TableCell className="text-xs capitalize">{m.category}</TableCell>
                  <TableCell className="text-right text-sm">{naira(m.price_kobo)}</TableCell>
                  <TableCell>
                    <Switch checked={m.is_available} disabled={!isManager}
                      onCheckedChange={(v) => patchItem.mutate({ id: m.id, patch: { is_available: v } })} />
                  </TableCell>
                  <TableCell>
                    <Switch checked={m.is_credit_eligible} disabled={!isManager}
                      onCheckedChange={(v) => patchItem.mutate({ id: m.id, patch: { is_credit_eligible: v } })} />
                  </TableCell>
                  {isManager && (
                    <TableCell className="text-right">
                      <div className="inline-flex gap-1">
                        <Button size="sm" variant="outline" aria-label={`Edit ${m.name}`}
                          onClick={() => setEditing({ id: m.id, name: m.name, category: m.category, price: String(m.price_kobo / 100), photoUrl: m.photo_url, file: null })}>
                          <Pencil className="h-4 w-4" />
                        </Button>
                        <Button size="sm" variant="outline" className="text-destructive" aria-label={`Delete ${m.name}`}
                          disabled={priceEditLocked}
                          onClick={() => setDeleting({ id: m.id, name: m.name })}>
                          <Trash2 className="h-4 w-4" />
                        </Button>
                      </div>
                    </TableCell>
                  )}
                </TableRow>
              ))}
            </TableBody>
          </Table>
        </CardContent>
      </Card>

      <Dialog open={!!editing} onOpenChange={(o) => !o && setEditing(null)}>
        <DialogContent>
          <DialogHeader><DialogTitle>Edit menu item</DialogTitle><DialogDescription>Changes show to customers immediately.</DialogDescription></DialogHeader>
          {editing && (
            <div className="space-y-3">
              <div><Label htmlFor="edit-name">Item name</Label><Input id="edit-name" className="mt-1" value={editing.name} onChange={(e) => setEditing({ ...editing, name: e.target.value })} /></div>
              <div><Label>Category</Label>
                <Select value={editing.category} onValueChange={(v) => setEditing({ ...editing, category: v })}>
                  <SelectTrigger className="mt-1 w-full"><SelectValue /></SelectTrigger>
                  <SelectContent>{CATEGORIES.map((c) => <SelectItem key={c} value={c} className="capitalize">{c}</SelectItem>)}</SelectContent>
                </Select>
              </div>
              <div><Label htmlFor="edit-photo">Dish photo</Label>
                <div className="mt-1 flex items-center gap-3">
                  {editing.file || editing.photoUrl
                    ? <img src={editing.file ? URL.createObjectURL(editing.file) : editing.photoUrl!} alt="Dish preview" className="h-20 w-20 shrink-0 rounded-xl object-cover" />
                    : <span className="grid h-20 w-20 shrink-0 place-items-center rounded-xl bg-muted text-muted-foreground"><ImagePlus className="h-6 w-6" /></span>}
                  <Input id="edit-photo" type="file" accept="image/jpeg,image/png,image/webp" className="min-w-0" onChange={(e) => setEditing({ ...editing, file: e.target.files?.[0] ?? null })} />
                </div>
                <p className="mt-1 text-xs text-muted-foreground">Use a real photo of this dish. JPG, PNG or WebP, up to 5 MB.</p>
              </div>
              <div><Label htmlFor="edit-price">Price (₦)</Label><Input id="edit-price" className="mt-1" inputMode="decimal" disabled={priceEditLocked} value={editing.price} onChange={(e) => setEditing({ ...editing, price: e.target.value })} /></div>
            </div>
          )}
          <DialogFooter>
            <Button variant="outline" onClick={() => setEditing(null)}>Cancel</Button>
            <Button onClick={() => saveEdit.mutate()} disabled={saveEdit.isPending}>{saveEdit.isPending ? "Saving…" : "Save changes"}</Button>
          </DialogFooter>
        </DialogContent>
      </Dialog>

      <Dialog open={!!deleting} onOpenChange={(o) => !o && setDeleting(null)}>
        <DialogContent>
          <DialogHeader><DialogTitle>Delete {deleting?.name}?</DialogTitle><DialogDescription>It will be removed from your outlet's menu. Past orders keep their records.</DialogDescription></DialogHeader>
          <DialogFooter>
            <Button variant="outline" onClick={() => setDeleting(null)}>Cancel</Button>
            <Button variant="destructive" onClick={() => deleting && deleteItem.mutate(deleting.id)} disabled={deleteItem.isPending}>{deleteItem.isPending ? "Deleting…" : "Delete"}</Button>
          </DialogFooter>
        </DialogContent>
      </Dialog>

      <Card>
        <CardHeader className="pb-2">
          <CardTitle className="font-display text-lg">Subscription pricing</CardTitle>
          <p className="text-xs text-muted-foreground">Your outlet's own prices — customers only ever see these rates.</p>
        </CardHeader>
        <CardContent>
          <div className="overflow-x-auto">
            <Table>
              <TableHeader>
                <TableRow>
                  <TableHead>Plan</TableHead>
                  {TIERS.map((t) => <TableHead key={t} className="text-right">{t.toUpperCase()}</TableHead>)}
                </TableRow>
              </TableHeader>
              <TableBody>
                {PLANS.map((p) => (
                  <TableRow key={p}>
                    <TableCell className="text-sm font-medium capitalize">{p}</TableCell>
                    {TIERS.map((t) => {
                      const current = prices.find((pr) => pr.plan === p && pr.tier === t);
                      const key = `${p}-${t}`;
                      return (
                        <TableCell key={t} className="text-right">
                  {canEditPrices ? (
                            <div className="inline-flex items-center gap-1">
                              <Input
                                className="h-8 w-24 text-right"
                                inputMode="decimal"
                                placeholder={current ? String(current.price_kobo / 100) : "—"}
                                value={priceDrafts[key] ?? ""}
                                onChange={(e) => setPriceDrafts((d) => ({ ...d, [key]: e.target.value }))}
                              />
                              <Button
                                size="sm"
                                variant="outline"
                                disabled={!priceDrafts[key] || savePrice.isPending}
                                onClick={() => savePrice.mutate({ plan: p, tier: t, priceKobo: Math.round(Number(priceDrafts[key]) * 100) })}
                              >
                                Save
                              </Button>
                            </div>
                          ) : (
                            <span className="text-sm">{current ? naira(current.price_kobo) : "—"}</span>
                          )}
                        </TableCell>
                      );
                    })}
                  </TableRow>
                ))}
              </TableBody>
            </Table>
          </div>
        </CardContent>
      </Card>
      {priceEditLocked && isManager && <p className="rounded-xl border border-destructive/30 bg-destructive/5 px-4 py-3 text-sm text-destructive">Headquarters has locked price edits for this outlet. You can still manage availability, but menu and food-plan prices require Headquarters.</p>}
    </div>
  );
}
