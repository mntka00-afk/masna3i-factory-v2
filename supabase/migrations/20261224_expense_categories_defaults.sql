-- ============================================================================
-- تصنيفات المصروفات: مصنع جديد يبدأ بتصنيفات جاهزة، والاسم يتكرر بين المصانع
-- 1) الاسم كان فريد على مستوى البرنامج كله، فمصنع تاني ما يقدرش يعمل «كهرباء».
--    بقى فريد داخل المصنع بس.
-- 2) المصنع الجديد بياخد تصنيفات افتراضية، فشاشة المصروف تشتغل من أول يوم.
-- ============================================================================
begin;

-- 1) القيد القديم (اسم فريد عالمي) → فريد داخل المصنع
alter table public.expense_categories drop constraint if exists expense_categories_name_key;
create unique index if not exists expense_categories_factory_name_key
  on public.expense_categories (factory_id, name);

-- 2) تصنيفات افتراضية للمصنع الجديد
create or replace function public.create_first_factory(p_name text)
returns uuid
language plpgsql
security definer
set search_path to 'pg_catalog', 'public'
as $function$
declare
  v_user uuid := auth.uid();
  v_factory uuid;
begin
  if v_user is null then
    raise exception 'authentication required';
  end if;
  if nullif(btrim(p_name), '') is null then
    raise exception 'factory name is required';
  end if;

  perform pg_advisory_xact_lock(hashtextextended(v_user::text, 0));

  if exists (
    select 1 from public.factory_memberships
    where user_id = v_user and active
  ) then
    raise exception 'user already has an active factory membership';
  end if;

  insert into public.factories(name, active)
  values (btrim(p_name), true)
  returning id into v_factory;

  insert into public.factory_memberships(factory_id, user_id, role, active)
  values (v_factory, v_user, 'owner', true);

  -- تصنيفات مصروفات افتراضية عشان شاشة المصروفات تشتغل من أول يوم
  insert into public.expense_categories (name, default_cost_type, active, factory_id)
  values
    ('كهرباء', 'fixed', true, v_factory),
    ('إيجار', 'fixed', true, v_factory),
    ('مرتبات', 'fixed', true, v_factory),
    ('صيانة', 'variable', true, v_factory),
    ('نقل وشحن', 'variable', true, v_factory),
    ('مصروفات متنوعة', 'variable', true, v_factory);

  return v_factory;
end;
$function$;

commit;
