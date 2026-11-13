-- =============================================================================
-- Applied to the live project as migration version 20261111205306 (verified:
-- the INSERT policy on storage.objects now accepts the order status 'confirmed'
-- in the provider branch).
--
-- Allow the assigned provider to upload price-revision photos while the order is
-- confirmed.
--
-- Why: the INSERT policy on storage.objects ("Scoped user attachment upload",
-- migration 20261013010000) only let a provider write into the owner's folder
-- while the order was still 'pending' (that flow was the price offer). The
-- price-revision flow uploads inspection photos after the owner confirmed, and
-- every upload was rejected with 400 (new row violates row-level security
-- policy for table "objects").
--
-- Scope is unchanged apart from the status list:
--   * target folder is still orders/<ownerId>/ only (2 path segments),
--   * the provider branch still requires an order assigned to auth.uid()
--     whose car_owner_id is that folder,
--   * the owner branch (uploading into their own folder) is untouched.
-- Files stay validated by public.is_valid_order_attachment and are removed when
-- the order reaches a terminal status (delete-order-attachments).
-- =============================================================================

drop policy if exists "Scoped user attachment upload" on storage.objects;

create policy "Scoped user attachment upload"
on storage.objects
for insert
to authenticated
with check (
  bucket_id = 'order-attachments'
  and (storage.foldername(name))[1] = 'orders'
  and array_length(storage.foldername(name), 1) = 2
  and (
    (storage.foldername(name))[2] = auth.uid()::text
    or exists (
      select 1
      from public.orders o
      where o.provider_id = auth.uid()
        and o.car_owner_id::text = (storage.foldername(name))[2]
        and o.status = any (array['pending'::public.order_status,
                                  'confirmed'::public.order_status])
    )
  )
);
