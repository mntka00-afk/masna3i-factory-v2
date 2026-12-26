-- 20261226_data_consistency_check.sql
-- فحص سلامة البيانات: صفوف يتيمة (بند من غير أبوّه).
-- قراءة فقط، ومحدود بمصنع المستخدم الحالي. آمن يتشغّل في أي وقت.
--
-- الاستخدام من التطبيق: إعدادات المصنع → «افحص دلوقتي»
-- أو من SQL: select * from public.data_consistency_check();

create or replace function public.data_consistency_check()
returns table (
  check_key   text,
  check_label text,
  table_name  text,
  row_id      uuid,
  detail      text
)
language sql
stable
security definer
set search_path to 'public'
as $fn$
  with me as (select private.current_factory_id() as fid)
  select 'sale_line_without_sale'::text as check_key,
         'بند بيعة من غير بيعة'::text   as check_label,
         'sale_lines'::text             as table_name,
         sl.id                          as row_id,
         'sale_id = ' || sl.sale_id::text as detail
    from public.sale_lines sl, me
   where sl.factory_id = me.fid
     and not exists (select 1 from public.sales s where s.id = sl.sale_id)

  union all

  select 'allocation_without_line',
         'تخصيص بضاعة جاهزة من غير بند بيعة',
         'sale_ready_allocations',
         a.id,
         'sale_line_id = ' || a.sale_line_id::text
    from public.sale_ready_allocations a, me
   where a.factory_id = me.fid
     and not exists (select 1 from public.sale_lines sl where sl.id = a.sale_line_id)

  union all

  select 'allocation_without_lot',
         'تخصيص بضاعة جاهزة من غير لوط',
         'sale_ready_allocations',
         a.id,
         'ready_lot_id = ' || a.ready_lot_id::text
    from public.sale_ready_allocations a, me
   where a.factory_id = me.fid
     and not exists (select 1 from public.ready_lots r where r.id = a.ready_lot_id)

  order by 1, 3;
$fn$;

revoke all on function public.data_consistency_check() from public;
revoke all on function public.data_consistency_check() from anon;
grant execute on function public.data_consistency_check() to authenticated;
