-- 20261224_roles_v1.sql — صلاحيات حسب الدور (متعدد الأدوار لكل مستخدم)
-- الصلاحية الفعلية = اتحاد أدوار العضو. owner دايمًا كل حاجة.

-- 1) عمود الأدوار المتعددة + مزامنة مع العمود القديم role
alter table public.factory_memberships add column if not exists roles app_role[] not null default '{}'::app_role[];
update public.factory_memberships set roles = array[role] where roles is null or cardinality(roles) = 0;

create or replace function private.sync_membership_roles() returns trigger language plpgsql as $$
begin
  if new.roles is null or cardinality(new.roles) = 0 then
    new.roles := array[new.role];
  else
    new.role := case
      when 'owner' = any(new.roles) then 'owner'::app_role
      when 'manager' = any(new.roles) then 'manager'::app_role
      when 'accountant' = any(new.roles) then 'accountant'::app_role
      else 'worker'::app_role end;
  end if;
  return new;
end; $$;
drop trigger if exists trg_sync_membership_roles on public.factory_memberships;
create trigger trg_sync_membership_roles before insert or update on public.factory_memberships
  for each row execute function private.sync_membership_roles();

-- 2) فحص الدور = تقاطع أدوار العضو مع الأدوار المسموحة (owner يعدّي دايمًا)
create or replace function private.is_factory_role(p_factory_id uuid, p_roles app_role[])
returns boolean language sql security definer set search_path to 'public','private' as $$
  select exists (
    select 1 from public.factory_memberships fm
    where fm.factory_id = p_factory_id
      and fm.user_id = (select auth.uid())
      and fm.active = true
      and (fm.roles && p_roles or 'owner' = any(fm.roles))
  );
$$;

create or replace function private.my_roles(p_factory_id uuid)
returns app_role[] language sql security definer set search_path to 'public','private' as $$
  select coalesce((select fm.roles from public.factory_memberships fm
    where fm.factory_id = p_factory_id and fm.user_id = (select auth.uid()) and fm.active
    order by fm.created_at limit 1), '{}'::app_role[]);
$$;

create or replace function private.assert_factory_role(p_roles app_role[]) returns void
language plpgsql security definer set search_path to 'public','private' as $$
begin
  if not exists (
    select 1 from public.factory_memberships fm
    where fm.user_id = (select auth.uid()) and fm.active = true
      and (fm.roles && p_roles or 'owner' = any(fm.roles))
  ) then
    raise exception 'role not allowed for this action' using errcode = '42501';
  end if;
end; $$;

-- 3) سياسات restrictive على الكتابة
do $$
declare
  r record;
  groups jsonb := '{
    "ops3":  {"cutting_operations":1,"cutting_inputs":1,"cutting_input_allocations":1,"wip_lots":1,"ready_lots":1,"ready_transfers":1},
    "ops2":  {"models":1,"model_materials":1,"model_variable_costs":1,"model_fixed_cost_allocations":1,
              "materials":1,"inventory_layers":1,"inventory_movements":1,
              "sales":1,"sale_lines":1,"sale_ready_allocations":1,"sale_discounts":1,"sale_discount_reversals":1,"sale_return_reversals":1,
              "returns":1,"return_lines":1,"return_damage_lots":1,"return_line_sale_ready_allocations":1,
              "invoices":1,"invoice_lines":1,"invoice_edits":1,"customers":1,"suppliers":1,
              "purchase_invoices":1,"purchase_lines":1,"supplier_returns":1,"supplier_return_lines":1,"opening_balances":1},
    "money3":{"collections":1,"collection_allocations":1,"collection_allocation_changes":1,
              "money_accounts":1,"money_movements":1,"expenses":1,"expense_categories":1,
              "supplier_payments":1,"supplier_payment_allocations":1}
  }'::jsonb;
  grp text; v_tbl text; v_cmd text; arr text;
begin
  for grp in select jsonb_object_keys(groups) loop
    arr := case grp
      when 'ops3'  then 'array[''owner'',''manager'',''worker'']::app_role[]'
      when 'ops2'  then 'array[''owner'',''manager'']::app_role[]'
      else              'array[''owner'',''manager'',''accountant'']::app_role[]' end;
    for v_tbl in select jsonb_object_keys(groups->grp) loop
      for v_cmd in select unnest(array['INSERT','UPDATE','DELETE']) loop
        if not exists (select 1 from pg_policies p where p.schemaname='public' and p.tablename=v_tbl and p.permissive='PERMISSIVE' and (p.cmd='ALL' or p.cmd=v_cmd)) then
          continue;
        end if;
        execute format('drop policy if exists %I on public.%I', 'role_gate_'||v_tbl||'_'||lower(v_cmd), v_tbl);
        execute format('create policy %I on public.%I as restrictive for %s to authenticated %s',
          'role_gate_'||v_tbl||'_'||lower(v_cmd), v_tbl, v_cmd,
          case v_cmd
            when 'INSERT' then format('with check (private.is_factory_role(factory_id, %s))', arr)
            when 'UPDATE' then format('using (private.is_factory_role(factory_id, %s)) with check (private.is_factory_role(factory_id, %s))', arr, arr)
            else format('using (private.is_factory_role(factory_id, %s))', arr)
          end);
      end loop;
    end loop;
  end loop;
end $$;

-- 4) إعدادات المصنع وإدارة المستخدمين: owner فقط
drop policy if exists role_gate_factories_update on public.factories;
create policy role_gate_factories_update on public.factories as restrictive for UPDATE to authenticated
  using (private.is_factory_role(id, array['owner']::app_role[]))
  with check (private.is_factory_role(id, array['owner']::app_role[]));

drop policy if exists members_owner_insert on public.factory_memberships;
create policy members_owner_insert on public.factory_memberships for INSERT to authenticated
  with check (private.is_factory_role(factory_id, array['owner']::app_role[]));
drop policy if exists members_owner_update on public.factory_memberships;
create policy members_owner_update on public.factory_memberships for UPDATE to authenticated
  using (private.is_factory_role(factory_id, array['owner']::app_role[]))
  with check (private.is_factory_role(factory_id, array['owner']::app_role[]));
drop policy if exists members_owner_delete on public.factory_memberships;
create policy members_owner_delete on public.factory_memberships for DELETE to authenticated
  using (private.is_factory_role(factory_id, array['owner']::app_role[]));

-- 5) دوال SECURITY DEFINER بتتخطى RLS: لازم فحص دور جواها

-- 6) صلاحية تحديث جدول المصنع (كانت ممنوعة تمامًا) + بوابة owner
grant update on public.factories to authenticated;
drop policy if exists factories_member_update on public.factories;
create policy factories_member_update on public.factories for UPDATE to authenticated
  using (private.is_factory_member(id)) with check (private.is_factory_member(id));

-- 7) صلاحيات إدارة المستخدمين (كانت ممنوعة على مستوى الجدول) — البوابة owner فقط من السياسات
grant insert, update, delete on public.factory_memberships to authenticated;
