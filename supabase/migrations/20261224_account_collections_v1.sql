-- ============================================================================
-- التحصيل على حساب العميل (مش على فاتورة معينة)
-- 1) التحصيل بينزل على رصيد العميل ككل، ومفيش توزيع على فواتير.
-- 2) العميل يقدر يدفع أكتر من إجمالي فواتيره، والباقي يبقى رصيد لصالحه.
-- 3) إلغاء الفاتورة مستند مرقّم برقم وسبب، بيرجّع البضاعة وبيشيل مديونية
--    الفاتورة، والتحصيلات تفضل محسوبة للعميل.
-- 4) الكلام في الشاشات: عليه / دفع / الباقي.
-- ============================================================================
begin;

-- ---------------------------------------------------------------------------
-- 0) عمود يميّز مستند إلغاء الفاتورة عن المرتجع العادي
-- ---------------------------------------------------------------------------
alter table public.returns add column if not exists is_cancellation boolean not null default false;

-- ---------------------------------------------------------------------------
-- 1) v_invoice_balances: بدون أي تخصيص تحصيلات على مستوى الفاتورة
--    (invoice_total / مرتجع / خصم / الصافي net_total / هل الفاتورة ملغاة)
-- ---------------------------------------------------------------------------
drop view if exists public.v_invoice_balances;
create view public.v_invoice_balances as
with base as (
  select i.id as invoice_id, i.invoice_number, i.invoice_date, i.sale_id,
         s.customer_id, s.sale_kind,
         coalesce(sum(coalesce(il.agreed_line_total, il.line_total)), 0)::numeric(16,2) as invoice_total
  from public.invoices i
  join public.sales s on s.id = i.sale_id
  left join public.invoice_lines il on il.invoice_id = i.id
  group by i.id, i.invoice_number, i.invoice_date, i.sale_id, s.customer_id, s.sale_kind
), credits as (
  select r.sale_id, coalesce(sum(rl.financial_credit_amount), 0)::numeric(16,2) as returned_credit_total
  from public.returns r join public.return_lines rl on rl.return_id = r.id
  group by r.sale_id
), credit_reversals as (
  select r.sale_id, coalesce(sum(rr.amount), 0)::numeric(16,2) as reversed_credit_total
  from public.returns r join public.sale_return_reversals rr on rr.return_id = r.id
  group by r.sale_id
), discounts as (
  select sd.sale_id, coalesce(sum(sd.amount), 0)::numeric(16,2) as discount_total
  from public.sale_discounts sd group by sd.sale_id
), discount_reversals as (
  select sd.sale_id, coalesce(sum(dr.amount), 0)::numeric(16,2) as reversed_discount_total
  from public.sale_discount_reversals dr join public.sale_discounts sd on sd.id = dr.discount_id
  group by sd.sale_id
), cancellations as (
  select r.sale_id, bool_or(r.is_cancellation) as is_cancelled
  from public.returns r group by r.sale_id
)
select b.invoice_id, b.invoice_number, b.invoice_date, b.sale_id, b.customer_id, b.sale_kind,
  b.invoice_total,
  coalesce(c.returned_credit_total, 0)::numeric(16,2) as returned_credit_total,
  coalesce(d.discount_total, 0)::numeric(16,2) as discount_total,
  greatest(
    b.invoice_total
    - (coalesce(c.returned_credit_total, 0) - coalesce(cr.reversed_credit_total, 0))
    - (coalesce(d.discount_total, 0) - coalesce(dr.reversed_discount_total, 0)),
    0
  )::numeric(16,2) as net_total,
  coalesce(cc.is_cancelled, false) as is_cancelled
from base b
left join credits c on c.sale_id = b.sale_id
left join credit_reversals cr on cr.sale_id = b.sale_id
left join discounts d on d.sale_id = b.sale_id
left join discount_reversals dr on dr.sale_id = b.sale_id
left join cancellations cc on cc.sale_id = b.sale_id;

grant select on public.v_invoice_balances to authenticated, service_role;

-- ---------------------------------------------------------------------------
-- 2) v_customer_account_balances: رصيد العميل ككل (بدون تحصيلات قديمة موزعة)
-- ---------------------------------------------------------------------------
drop view if exists public.v_customer_account_balances;
create view public.v_customer_account_balances as
with opening as (
  select ob.customer_id, coalesce(sum(ob.amount), 0)::numeric(16,2) as opening_receivable
  from public.opening_balances ob
  where ob.kind = 'customer_receivable' and ob.customer_id is not null
  group by ob.customer_id
), billed as (
  select ib.customer_id, coalesce(sum(ib.net_total), 0)::numeric(16,2) as billed_sales
  from public.v_invoice_balances ib
  where ib.customer_id is not null
  group by ib.customer_id
), paid as (
  select c.customer_id, coalesce(sum(c.amount), 0)::numeric(16,2) as collected
  from public.collections c
  where c.customer_id is not null
  group by c.customer_id
)
select cu.id as customer_id, cu.code, cu.name,
  coalesce(o.opening_receivable, 0)::numeric(16,2) as opening_receivable,
  coalesce(b.billed_sales, 0)::numeric(16,2) as billed_sales,
  coalesce(p.collected, 0)::numeric(16,2) as collected,
  (coalesce(o.opening_receivable, 0) + coalesce(b.billed_sales, 0) - coalesce(p.collected, 0))::numeric(16,2) as net_balance,
  greatest(coalesce(o.opening_receivable, 0) + coalesce(b.billed_sales, 0) - coalesce(p.collected, 0), 0)::numeric(16,2) as amount_due,
  greatest(-(coalesce(o.opening_receivable, 0) + coalesce(b.billed_sales, 0) - coalesce(p.collected, 0)), 0)::numeric(16,2) as customer_credit
from public.customers cu
left join opening o on o.customer_id = cu.id
left join billed b on b.customer_id = cu.id
left join paid p on p.customer_id = cu.id;

grant select on public.v_customer_account_balances to authenticated, service_role;

-- ---------------------------------------------------------------------------
-- 3) v_customer_account_statement: عليه / دفع، وسطر واحد لكل مستند
-- ---------------------------------------------------------------------------
drop view if exists public.v_customer_account_statement;
create view public.v_customer_account_statement as
with events as (
  select ob.customer_id, ob.effective_date as event_date, 10 as event_rank, ob.created_at as source_created_at,
         ob.id as source_id, 'opening_balance'::text as event_type, 'رصيد افتتاحي'::text as event_label,
         'OPENING'::text as reference, ob.notes, ob.amount as debit_amount, 0::numeric(16,2) as credit_amount
  from public.opening_balances ob
  where ob.kind = 'customer_receivable' and ob.customer_id is not null

  union all
  select ib.customer_id, ib.invoice_date, 20, i.created_at, i.id,
         case when ib.sale_kind = 'return_redelivery' then 'return_redelivery'
              when ib.sale_kind = 'clearance_sale' then 'clearance_sale'
              else 'sale' end,
         case when ib.sale_kind = 'return_redelivery' then 'إعادة تسليم مرتجع'
              when ib.sale_kind = 'clearance_sale' then 'بيع تصفية'
              else 'فاتورة بيع' end,
         ib.invoice_number, s.notes, ib.invoice_total, 0::numeric(16,2)
  from public.v_invoice_balances ib
  join public.invoices i on i.id = ib.invoice_id
  join public.sales s on s.id = i.sale_id
  where ib.customer_id is not null

  union all
  select c.customer_id, c.collection_date, 30, c.created_at, c.id,
         'collection'::text, 'دفع'::text,
         coalesce(nullif(trim(c.reference), ''), c.id::text), c.notes,
         0::numeric(16,2), c.amount
  from public.collections c
  where c.customer_id is not null

  union all
  select s.customer_id, r.return_date, 40, r.created_at, r.id,
         case when r.is_cancellation then 'invoice_cancellation' else 'return' end,
         case when r.is_cancellation then 'إلغاء فاتورة'
              else 'مرتجع عميل (' || sum(rl.quantity) || ' قطعة)' end,
         r.return_number, r.notes,
         0::numeric(16,2), coalesce(sum(rl.financial_credit_amount), 0)::numeric(16,2)
  from public.returns r
  join public.return_lines rl on rl.return_id = r.id
  join public.sales s on s.id = r.sale_id
  where s.customer_id is not null
  group by s.customer_id, r.return_date, r.created_at, r.id, r.is_cancellation, r.return_number, r.notes

  union all
  select s.customer_id, d.discount_date, 41, d.created_at, d.id,
         'discount'::text, 'خصم على الفاتورة'::text, d.document_number, d.reason,
         0::numeric(16,2), d.amount
  from public.sale_discounts d
  join public.sales s on s.id = d.sale_id
  where s.customer_id is not null

  union all
  select s.customer_id, dr.reversal_date, 42, dr.created_at, dr.id,
         'discount_reversal'::text, 'عكس خصم'::text, dr.document_number, dr.reason,
         dr.amount, 0::numeric(16,2)
  from public.sale_discount_reversals dr
  join public.sale_discounts d on d.id = dr.discount_id
  join public.sales s on s.id = d.sale_id
  where s.customer_id is not null

  union all
  select s.customer_id, rr.reversal_date, 43, rr.created_at, rr.id,
         'return_reversal'::text, 'عكس مرتجع'::text, rr.document_number, rr.reason,
         rr.amount, 0::numeric(16,2)
  from public.sale_return_reversals rr
  join public.returns r on r.id = rr.return_id
  join public.sales s on s.id = r.sale_id
  where s.customer_id is not null
)
select customer_id, event_date, event_rank, source_created_at, source_id, event_type, event_label,
  reference, notes, debit_amount, credit_amount,
  sum(debit_amount - credit_amount) over (
    partition by customer_id order by event_date, event_rank, source_created_at, source_id
    rows between unbounded preceding and current row
  )::numeric(16,2) as running_balance
from events;

grant select on public.v_customer_account_statement to authenticated, service_role;

-- ---------------------------------------------------------------------------
-- 4) v_reversal_documents: إضافة إلغاء فواتير البيع للمستندات المعكوسة
-- ---------------------------------------------------------------------------
create or replace view public.v_reversal_documents as
select 'expense'::text as document_type, e.id as reversal_id, e.expense_number as document_number,
  e.expense_date as document_date, e.amount as signed_amount, e.reversal_of_id as original_id,
  o.expense_number as original_number, e.notes as reason, e.factory_id
from public.expenses e join public.expenses o on o.id = e.reversal_of_id
where e.reversal_of_id is not null
union all
select 'collection'::text, c.id, c.reference, c.collection_date, c.amount, c.reversal_of_id,
  oc.reference, c.notes, c.factory_id
from public.collections c join public.collections oc on oc.id = c.reversal_of_id
where c.reversal_of_id is not null
union all
select 'supplier_payment'::text, s.id, s.reference, s.payment_date, s.amount, s.reversal_of_id,
  os.reference, s.notes, s.factory_id
from public.supplier_payments s join public.supplier_payments os on os.id = s.reversal_of_id
where s.reversal_of_id is not null
union all
select 'sale_invoice'::text, r.id, r.return_number, r.return_date,
  (-coalesce(sum(rl.financial_credit_amount), 0))::numeric(16,2), i.id, i.invoice_number,
  coalesce(r.notes, r.customer_note), r.factory_id
from public.returns r
join public.return_lines rl on rl.return_id = r.id
join public.invoices i on i.sale_id = r.sale_id
where r.is_cancellation
group by r.id, r.return_number, r.return_date, i.id, i.invoice_number, r.notes, r.customer_note, r.factory_id;

grant select on public.v_reversal_documents to authenticated, service_role;

-- ---------------------------------------------------------------------------
-- 5) التحصيل على حساب العميل: بدون توزيع، ويسمح بدفع أكتر من المستحق
-- ---------------------------------------------------------------------------
create or replace function public.post_customer_collection_account(
  p_customer_id uuid, p_amount numeric, p_collection_date date, p_account_id uuid,
  p_reference text default null, p_notes text default null)
returns uuid
language plpgsql
set search_path to 'public', 'private'
as $function$
declare
  v_factory_id uuid;
  v_collection_id uuid;
begin
  v_factory_id := private.current_factory_id();
  if v_factory_id is null then raise exception 'active factory is required'; end if;
  if p_customer_id is null then raise exception 'العميل مطلوب'; end if;
  if p_amount is null or p_amount <= 0 then raise exception 'مبلغ التحصيل لازم يكون أكبر من صفر'; end if;
  if p_collection_date is null then raise exception 'تاريخ التحصيل مطلوب'; end if;
  if p_account_id is null then raise exception 'حساب الخزينة / البنك مطلوب'; end if;

  perform 1 from public.customers
  where id = p_customer_id and factory_id = v_factory_id
  for update;
  if not found then raise exception 'العميل مش موجود في المصنع الحالي'; end if;

  if not exists (
    select 1 from public.money_accounts
    where id = p_account_id and factory_id = v_factory_id and active = true
  ) then
    raise exception 'لازم حساب خزينة / بنك نشط';
  end if;

  -- التحصيل على حساب العميل ككل: مفيش توزيع على فواتير،
  -- والدفع الزيادة يبقى رصيد لصالح العميل.
  insert into public.collections(
    customer_id, collection_date, account_id, amount, reference, notes, factory_id
  ) values (
    p_customer_id, p_collection_date, p_account_id, round(p_amount, 2),
    nullif(trim(p_reference), ''), nullif(trim(p_notes), ''), v_factory_id
  ) returning id into v_collection_id;

  insert into public.money_movements(
    account_id, direction, amount, source_type, source_id, movement_date, reference, notes, factory_id
  ) values (
    p_account_id, 'in', round(p_amount, 2), 'collection', v_collection_id, p_collection_date,
    nullif(trim(p_reference), ''), nullif(trim(p_notes), ''), v_factory_id
  );

  return v_collection_id;
end;
$function$;

-- ---------------------------------------------------------------------------
-- 6) إلغاء فاتورة البيع: مستند مرقّم برقم وسبب، بدون قفل حالة الدفع
-- ---------------------------------------------------------------------------
drop function if exists public.cancel_sale_invoice(uuid, text, text, date);

create or replace function public.cancel_sale_invoice(
  p_invoice_id uuid, p_document_number text, p_reason text, p_cancel_date date default null,
  p_outcome public.return_line_outcome default 'good_ready')
returns jsonb
language plpgsql
set search_path to 'public', 'private'
as $function$
declare
  v_inv record;
  v_sale_id uuid;
  v_sale_kind text;
  v_customer_id uuid;
  v_reason text;
  v_date date;
  v_lines jsonb := '[]'::jsonb;
  v_line record;
  v_remaining integer;
  v_total integer := 0;
  v_res jsonb;
  v_return_id uuid;
  v_invoice_net numeric(16,2);
  v_before numeric(16,2);
  v_after numeric(16,2);
  v_outcome public.return_line_outcome;
begin
  v_reason := nullif(btrim(coalesce(p_reason, '')), '');
  if v_reason is null or length(v_reason) < 3 then
    raise exception 'سبب الإلغاء مطلوب (٣ حروف على الأقل)';
  end if;
  if nullif(btrim(coalesce(p_document_number, '')), '') is null then
    raise exception 'رقم مستند الإلغاء مطلوب';
  end if;
  v_date := coalesce(p_cancel_date, current_date);
  -- حالة البضاعة وقت الإلغاء: سليمة (ترجع للجاهز) / تالفة (لوط تالف) / ما خرجتش (مفيش قطع ترجع)
  v_outcome := coalesce(p_outcome, 'good_ready');
  if v_outcome not in ('good_ready', 'never_left', 'scrap', 'repair', 'discounted_sale', 'lost') then
    raise exception 'حالة بضاعة غير معروفة: %', v_outcome;
  end if;

  select * into v_inv from public.invoices where id = p_invoice_id for update;
  if not found then raise exception 'الفاتورة غير موجودة'; end if;
  v_sale_id := v_inv.sale_id;

  select s.sale_kind, s.customer_id into v_sale_kind, v_customer_id
  from public.sales s where s.id = v_sale_id;
  if v_sale_kind = 'clearance_sale' then
    raise exception 'فاتورة التصفية مالهاش إلغاء كامل: استخدم «خصم ومرتجع» بالبنود عشان الإجمالي المتفق عليه يتحسب صح';
  end if;

  -- الفاتورة ملغاة قبل كده؟
  if exists (select 1 from public.returns r where r.sale_id = v_sale_id and r.is_cancellation) then
    raise exception 'الفاتورة دي ملغاة قبل كده';
  end if;

  select coalesce(ib.net_total, 0) into v_invoice_net
  from public.v_invoice_balances ib where ib.invoice_id = p_invoice_id;
  v_invoice_net := coalesce(v_invoice_net, 0);
  if v_invoice_net <= 0 then
    raise exception 'الفاتورة دي مفيهاش مبلغ مستحق بعد المرتجعات والخصومات';
  end if;

  for v_line in
    select sl.id, sl.quantity,
           coalesce((
             select sum(rl.quantity)
             from public.return_lines rl
             join public.returns r on r.id = rl.return_id
             where rl.sale_line_id = sl.id
           ), 0) as returned
    from public.sale_lines sl
    where sl.sale_id = v_sale_id
  loop
    v_remaining := v_line.quantity - v_line.returned;
    if v_remaining > 0 then
      v_lines := v_lines || jsonb_build_object(
        'sale_line_id', v_line.id,
        'quantity', v_remaining,
        'condition', v_outcome
      );
      v_total := v_total + v_remaining;
    end if;
  end loop;

  if v_total = 0 then
    raise exception 'الفاتورة دي ملغاة بالكامل قبل كده';
  end if;

  select coalesce(net_balance, 0) into v_before
  from public.v_customer_account_balances where customer_id = v_customer_id;
  v_before := coalesce(v_before, 0);

  -- مستند الإلغاء نفسه: مرتجع كامل برقم وسبب (بيرجّع البضاعة ويشيل مديونية الفاتورة)
  v_res := public.post_sale_discount_return(p_document_number, v_sale_id, v_date, v_lines, v_reason);
  v_return_id := (v_res->>'return_id')::uuid;
  -- وسم المستند كإلغاء فاتورة: الكتابة على مستند مسجّل مسموحة هنا بس،
  -- لأن المستند نفسه لسه مولود في نفس المعاملة وده امتداد طبيعي لإنشائه.
  perform set_config('masna3i.doc_write', 'on', true);
  update public.returns set is_cancellation = true where id = v_return_id;
  perform set_config('masna3i.doc_write', 'off', true);

  select coalesce(net_balance, 0) into v_after
  from public.v_customer_account_balances where customer_id = v_customer_id;
  v_after := coalesce(v_after, 0);

  -- فحص اتساق: الرصيد لازم ينقص بقيمة مديونية الفاتورة بالظبط،
  -- والفاتورة لازم تبقى صفر بعد الإلغاء. لو مش كده، العملية كلها تتراجع.
  if round(v_before - v_after, 2) <> round(v_invoice_net, 2) then
    raise exception 'الإلغاء مش متسق: رصيد العميل اتغير بـ % والمفروض % — العملية اترجعت',
      round(v_before - v_after, 2), v_invoice_net;
  end if;
  if exists (
    select 1 from public.v_invoice_balances ib
    where ib.invoice_id = p_invoice_id and ib.net_total > 0.004
  ) then
    raise exception 'الفاتورة لسه عليها % بعد الإلغاء — العملية اترجعت',
      (select net_total from public.v_invoice_balances where invoice_id = p_invoice_id);
  end if;

  return jsonb_build_object(
    'invoice_id', p_invoice_id,
    'sale_id', v_sale_id,
    'document_number', btrim(p_document_number),
    'pieces', v_total,
    'outcome', v_outcome,
    'invoice_net_cancelled', v_invoice_net,
    'customer_balance_before', v_before,
    'customer_balance_after', v_after,
    'result', v_res
  );
end;
$function$;

-- ---------------------------------------------------------------------------
-- 6ب) حالة البضاعة عند الإلغاء: قابلة للبيع / تالفة / مفقودة
--     قابلة للبيع (سليمة أو ما خرجتش) = ترجع READY،
--     تالفة = لوط تالف (مش للبيع)،
--     مفقودة/تالفة نهائيًا = مفيش قطع ترجع لأي مخزون.
-- ---------------------------------------------------------------------------
-- ملاحظة: إضافة قيمة للـ enum لازم تكون خارج أي معاملة، فبتتنفذ في ملف منفصل
-- (20261224_cancel_outcome_enum.sql) قبل الملف ده.

create or replace function public.post_sale_discount_return(
  p_document_number text, p_sale_id uuid, p_return_date date, p_lines jsonb, p_reason text)
returns jsonb
language plpgsql
set search_path to 'public', 'private'
as $function$
declare
  v_factory_id uuid;
  v_return_id uuid;
  v_line_id uuid;
  v_item jsonb;
  v_sale_line_id uuid;
  v_qty integer;
  v_condition public.return_line_outcome;
  v_sold integer;
  v_model_id uuid;
  v_unit_price numeric(14,4);
  v_already integer;
  v_alloc record;
  v_used integer;
  v_alloc_left integer;
  v_take integer;
  v_remaining integer;
  v_cost_total numeric(18,4) := 0;
  v_cost_qty integer := 0;
  v_unit_cost numeric(14,4);
  v_credit numeric(16,2);
  v_total_credit numeric(16,2) := 0;
  v_total_cost numeric(18,4) := 0;
  v_reason text;
  v_lines_out jsonb := '[]'::jsonb;
begin
  v_reason := nullif(btrim(coalesce(p_reason, '')), '');
  if nullif(btrim(coalesce(p_document_number, '')), '') is null then
    raise exception 'رقم مستند الخصم مطلوب';
  end if;
  if v_reason is null or length(v_reason) < 3 then
    raise exception 'سبب الخصم مطلوب (٣ حروف على الأقل)';
  end if;
  if p_sale_id is null then raise exception 'الفاتورة مطلوبة'; end if;
  if p_return_date is null then raise exception 'تاريخ الخصم مطلوب'; end if;
  if p_lines is null or jsonb_array_length(p_lines) = 0 then
    raise exception 'الخصم لازم يكون فيه بند واحد على الأقل';
  end if;

  select s.factory_id into v_factory_id from public.sales s where s.id = p_sale_id for update;
  if not found then raise exception 'الفاتورة غير موجودة'; end if;

  insert into public.returns(return_number, sale_id, return_date, customer_note, notes)
  values (btrim(p_document_number), p_sale_id, p_return_date, v_reason, v_reason)
  returning id into v_return_id;

  for v_item in select value from jsonb_array_elements(p_lines)
  loop
    v_sale_line_id := nullif(btrim(coalesce(v_item->>'sale_line_id', '')), '')::uuid;
    v_qty := nullif(v_item->>'quantity', '')::integer;
    v_condition := coalesce(nullif(btrim(coalesce(v_item->>'condition', '')), '')::public.return_line_outcome, 'good_ready');

    if v_sale_line_id is null then raise exception 'اختر البند اللي هيرجع'; end if;
    if v_qty is null or v_qty <= 0 then raise exception 'الكمية الراجعة لازم تكون أكبر من صفر'; end if;

    select sl.quantity, sl.model_id, sl.unit_price
      into v_sold, v_model_id, v_unit_price
    from public.sale_lines sl
    where sl.id = v_sale_line_id and sl.sale_id = p_sale_id
    for update;
    if not found then raise exception 'البند مش تابع للفاتورة دي'; end if;

    select coalesce(sum(rl.quantity), 0) into v_already
    from public.return_lines rl
    join public.returns r on r.id = rl.return_id
    where rl.sale_line_id = v_sale_line_id;

    if v_qty + v_already > v_sold then
      raise exception 'الكمية الراجعة % أكبر من الباقي: متباع % ورجع % قبل كده', v_qty, v_sold, v_already;
    end if;

    v_credit := round(v_qty::numeric * v_unit_price, 2);

    insert into public.return_lines(return_id, sale_line_id, quantity, outcome, notes, financial_credit_amount, factory_id)
    values (v_return_id, v_sale_line_id, v_qty, v_condition, v_reason, v_credit, v_factory_id)
    returning id into v_line_id;

    v_remaining := v_qty;
    v_cost_total := 0;
    v_cost_qty := 0;

    for v_alloc in
      select a.id, a.quantity, a.unit_cost_snapshot
      from public.sale_ready_allocations a
      where a.sale_line_id = v_sale_line_id
      order by a.created_at, a.id
      for update
    loop
      exit when v_remaining <= 0;
      select coalesce(sum(x.quantity), 0) into v_used
      from public.return_line_sale_ready_allocations x
      where x.sale_ready_allocation_id = v_alloc.id;
      v_alloc_left := v_alloc.quantity - v_used;
      if v_alloc_left <= 0 then continue; end if;
      v_take := least(v_remaining, v_alloc_left);

      insert into public.return_line_sale_ready_allocations(
        return_line_id, sale_ready_allocation_id, quantity, unit_cost_snapshot, factory_id
      ) values (
        v_line_id, v_alloc.id, v_take, v_alloc.unit_cost_snapshot, v_factory_id
      );

      v_cost_total := v_cost_total + (v_take * coalesce(v_alloc.unit_cost_snapshot, 0));
      v_cost_qty := v_cost_qty + v_take;
      v_remaining := v_remaining - v_take;
    end loop;

    if v_remaining > 0 then
      raise exception 'مش قادر أحدد التكلفة الأصلية لـ % قطعة من البند ده (الدفعات الأصلية اتستهلكت)', v_remaining;
    end if;

    v_unit_cost := round(v_cost_total / nullif(v_cost_qty, 0), 4);

    -- سليمة أو «ما خرجتش» (القطع موجودة في المصنع وقابلة للبيع): ترجع للجاهز.
    -- تالفة/إصلاح/تصفية: لوط تالف، مش للبيع.
    -- مفقودة/تالفة نهائيًا (lost): مفيش قطع ترجع لأي مخزون.
    if v_condition in ('good_ready', 'never_left') then
      insert into public.ready_lots(
        source_return_line_id, model_id, original_pieces, remaining_pieces, unit_cost_snapshot, factory_id, document_number
      ) values (
        v_line_id, v_model_id, v_qty, v_qty, v_unit_cost, v_factory_id, btrim(p_document_number)
      );
    elsif v_condition = 'lost' then
      null;
    else
      insert into public.return_damage_lots(
        return_line_id, model_id, original_pieces, remaining_pieces, status, unit_cost_snapshot, factory_id
      ) values (
        v_line_id, v_model_id, v_qty, v_qty, 'damaged', v_unit_cost, v_factory_id
      );
    end if;

    v_total_credit := v_total_credit + v_credit;
    v_total_cost := v_total_cost + v_cost_total;

    v_lines_out := v_lines_out || jsonb_build_object(
      'return_line_id', v_line_id,
      'sale_line_id', v_sale_line_id,
      'quantity', v_qty,
      'condition', v_condition,
      'credit', v_credit,
      'unit_cost', v_unit_cost
    );
  end loop;

  return jsonb_build_object(
    'return_id', v_return_id,
    'document_number', btrim(p_document_number),
    'total_credit', v_total_credit,
    'total_cost', round(v_total_cost, 2),
    'lines', v_lines_out
  );
exception
  when unique_violation then
    raise exception 'رقم المستند % مستخدم قبل كده', p_document_number;
end;
$function$;

-- ---------------------------------------------------------------------------
-- 7) قفل المسارات القديمة اللي كانت بتوزّع التحصيل على فواتير
-- ---------------------------------------------------------------------------
create or replace function public.post_customer_collection(
  p_customer_id uuid, p_amount numeric, p_collection_date date, p_account_id uuid,
  p_allocations jsonb, p_reference text default null, p_notes text default null)
returns uuid
language plpgsql
set search_path to 'public', 'private'
as $function$
begin
  raise exception 'التحصيل بقى على حساب العميل ككل ومفيش توزيع على فواتير. استخدم شاشة تحصيل العميل (بدون اختيار فاتورة)';
end;
$function$;

create or replace function public.reallocate_collection(
  p_collection_id uuid, p_allocations jsonb, p_reason text default null)
returns void
language plpgsql
set search_path to 'public', 'private'
as $function$
begin
  raise exception 'مفيش توزيع تحصيلات على فواتير بعد دلوقتي: التحصيل على حساب العميل ككل، والفاتورة مستند للمراجعة';
end;
$function$;

create or replace function public.post_collection(
  p_invoice_number text, p_amount numeric, p_collection_date date, p_account_id uuid,
  p_reference text default null, p_notes text default null)
returns uuid
language plpgsql
set search_path to 'public', 'private'
as $function$
begin
  raise exception 'التحصيل مش بيرتبط بفاتورة معينة. سجّل التحصيل على حساب العميل من شاشة التحصيلات';
end;
$function$;

commit;
