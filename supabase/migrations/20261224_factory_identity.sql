-- 20261224_factory_identity.sql — هوية المصنع على الفواتير (بدل أي اسم/لوجو متحفّر في الكود)
alter table public.factories add column if not exists logo_data_url text;
alter table public.factories add column if not exists phones text[] not null default '{}'::text[];
alter table public.factories add column if not exists whatsapp text;
alter table public.factories add column if not exists address text;

-- الحد الأقصى للوجو 400 كيلوبايت (نص base64)
do $$
begin
  if not exists (
    select 1 from pg_constraint where conname = 'factories_logo_size_chk'
  ) then
    alter table public.factories add constraint factories_logo_size_chk
      check (logo_data_url is null or length(logo_data_url) <= 560000);
  end if;
end $$;

-- صورة كود واتساب المرفوعة من واتساب بزنس (الأساس) — التوليد من الرقم بديل فقط
alter table public.factories add column if not exists whatsapp_qr_data_url text;
do $$
begin
  if not exists (select 1 from pg_constraint where conname = 'factories_wa_qr_size_chk') then
    alter table public.factories add constraint factories_wa_qr_size_chk
      check (whatsapp_qr_data_url is null or length(whatsapp_qr_data_url) <= 560000);
  end if;
end $$;
