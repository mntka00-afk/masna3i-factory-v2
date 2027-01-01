-- أساس الفاتورة الإلكترونية (مصلحة الضرائب المصرية).
-- إضافي فقط و**مش مطبّق**. مفيش حاجة هنا بتشتغل لوحدها، والفواتير والأرقام الحالية زي ما هي
-- (كل عمود إما nullable أو له قيمة افتراضية آمنة).
-- يتنفّذ بس بعد موافقة محمد على التفعيل.

-- Factory registration data used as the issuer on an e-invoice.
alter table public.factories
  add column if not exists tax_registration_number text,
  add column if not exists eta_environment text not null default 'none',
  add column if not exists eta_enabled boolean not null default false,
  add column if not exists eta_qr_data_url text;

-- Per-invoice submission state. Existing rows read as 'not_sent'.
alter table public.invoices
  add column if not exists eta_uuid uuid,
  add column if not exists eta_status text not null default 'not_sent',
  add column if not exists eta_submitted_at timestamptz,
  add column if not exists eta_rejection_reason text;

do $$
begin
  if not exists (select 1 from pg_constraint where conname = 'invoices_eta_status_check') then
    alter table public.invoices
      add constraint invoices_eta_status_check
      check (eta_status in ('not_sent','queued','sent','accepted','rejected'));
  end if;
  if not exists (select 1 from pg_constraint where conname = 'factories_eta_environment_check') then
    alter table public.factories
      add constraint factories_eta_environment_check
      check (eta_environment in ('none','preprod','production'));
  end if;
end $$;

-- Tax item code (GS1/EGS) per style and per material; null until the codes are issued.
alter table public.models add column if not exists tax_item_code text;
alter table public.materials add column if not exists tax_item_code text;

-- Read-only helper the UI can use later; it does not change any behaviour today.
create or replace view public.v_eta_invoice_status as
select i.id as invoice_id,
       i.invoice_number,
       i.invoice_date,
       coalesce(i.eta_status, 'not_sent') as eta_status,
       i.eta_uuid,
       i.eta_submitted_at,
       i.eta_rejection_reason,
       i.net_total
from public.invoices i;
