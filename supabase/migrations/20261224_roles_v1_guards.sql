-- 20261224_roles_v1_guards.sql
-- الحراس الأربعة لدوال SECURITY DEFINER اللي بتكتب في جداول محمية.
-- الدوال دي بتتخطى RLS، فبتحقق من الدور بنفسها قبل أي كتابة.
-- مأخوذة من تعريف الدالة الحالي (pg_get_functiondef) مع سطر الفحص في أول الجسم.

CREATE OR REPLACE FUNCTION public.edit_sale_invoice(p_invoice_id uuid, p_items jsonb, p_reason text, p_notes text DEFAULT NULL::text)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public', 'private'
AS $function$
declare
  v_inv record; v_sale record; v_fid uuid;
  v_before jsonb; v_after jsonb;
  v_item jsonb; v_model uuid; v_qty integer; v_price numeric(14,2);
  v_remaining integer; v_take integer; v_ready record; v_line_id uuid;
  v_paid numeric := 0; v_returns integer := 0; v_discounts numeric := 0;
  v_total_before numeric(16,2); v_total_after numeric(16,2);
begin
  perform private.assert_factory_role(array['owner'::app_role,'manager'::app_role]);
  if p_items is null or jsonb_array_length(p_items) = 0 then
    raise exception 'الفاتورة لازم يكون فيها سطر واحد على الأقل';
  end if;
  if p_reason is null or length(btrim(p_reason)) < 3 then
    raise exception 'سبب التعديل مطلوب (٣ حروف على الأقل)';
  end if;

  select * into v_inv from public.invoices where id = p_invoice_id for update;
  if not found then raise exception 'الفاتورة غير موجودة'; end if;
  v_fid := v_inv.factory_id;
  if not exists (select 1 from public.factory_memberships where user_id = auth.uid() and factory_id = v_fid and active) then
    raise exception 'المستخدم مش عضو نشط في المصنع';
  end if;

  select * into v_sale from public.sales where id = v_inv.sale_id for update;
  if v_sale.id is null then raise exception 'البيع المرتبط بالفاتورة غير موجود'; end if;
  if v_sale.sale_kind <> 'normal_sale' then
    raise exception 'تعديل الفاتورة متاح للبيع العادي بس — فواتير التصفية والمرتجعات ليها مسار مختلف';
  end if;

  -- صافي التحصيل على الفاتورة: التحصيل الملغي بيدخل كصف سالب فبيتصفّر هنا.
  select coalesce(sum(amount),0) into v_paid from public.collection_allocations where invoice_id = p_invoice_id;
  if v_paid > 0 then
    raise exception 'الفاتورة عليها تحصيلات بقيمة % — الغي التحصيل الأول وبعدين عدّل', v_paid;
  end if;

  select count(*) into v_returns from public.return_lines rl join public.returns r on r.id = rl.return_id where r.sale_id = v_sale.id;
  if v_returns > 0 then
    raise exception 'الفاتورة عليها مرتجعات — مش هينفع تتعدل في مكانها';
  end if;

  select coalesce((select sum(amount) from public.sale_discounts where sale_id = v_sale.id),0)
       - coalesce((select sum(dr.amount) from public.sale_discount_reversals dr join public.sale_discounts sd on sd.id = dr.discount_id where sd.sale_id = v_sale.id),0)
    into v_discounts;
  if v_discounts > 0 then
    raise exception 'الفاتورة عليها خصومات بقيمة % — الغي الخصم الأول وبعدين عدّل', v_discounts;
  end if;

  select coalesce(sum(line_total),0) into v_total_before from public.invoice_lines where invoice_id = p_invoice_id;
  select coalesce(jsonb_agg(jsonb_build_object('model_id', il.model_id, 'quantity', il.quantity, 'unit_price', il.unit_price) order by il.created_at, il.id), '[]'::jsonb)
    into v_before from public.invoice_lines il where il.invoice_id = p_invoice_id;

  -- 1) رجّع القطع للمخزون الجاهز
  for v_ready in
    select a.ready_lot_id, a.quantity
    from public.sale_ready_allocations a
    join public.sale_lines sl on sl.id = a.sale_line_id
    where sl.sale_id = v_sale.id
  loop
    update public.ready_lots set remaining_pieces = remaining_pieces + v_ready.quantity where id = v_ready.ready_lot_id;
  end loop;

  perform set_config('masna3i.doc_write', 'on', true);
  delete from public.sale_ready_allocations
   where sale_line_id in (select id from public.sale_lines where sale_id = v_sale.id);
  delete from public.sale_lines where sale_id = v_sale.id;
  delete from public.invoice_lines where invoice_id = p_invoice_id;

  -- 2) اكتب السطور الجديدة
  for v_item in select value from jsonb_array_elements(p_items) loop
    v_model := (v_item->>'model_id')::uuid;
    v_qty := (v_item->>'quantity')::integer;
    v_price := coalesce((v_item->>'unit_price')::numeric, (select selling_price from public.models where id = v_model));
    if v_model is null or not exists (select 1 from public.models where id = v_model and factory_id = v_fid) then
      raise exception 'الموديل في أحد السطور غير موجود في المصنع';
    end if;
    if v_qty is null or v_qty <= 0 then raise exception 'كمية كل سطر لازم تكون أكبر من صفر'; end if;
    if v_price is null or v_price < 0 then raise exception 'سعر كل سطر لازم يكون صفر أو أكبر'; end if;
    select coalesce(sum(remaining_pieces),0)::integer into v_remaining from public.ready_lots where model_id = v_model and remaining_pieces > 0;
    if v_remaining < v_qty then
      raise exception 'الرصيد الجاهز للموديل مش كافي: مطلوب % ومتاح %', v_qty, v_remaining;
    end if;
    insert into public.sale_lines(sale_id, model_id, quantity, unit_price) values (v_sale.id, v_model, v_qty, v_price) returning id into v_line_id;
    insert into public.invoice_lines(invoice_id, model_id, quantity, unit_price) values (p_invoice_id, v_model, v_qty, v_price);
    v_remaining := v_qty;
    for v_ready in
      select id, remaining_pieces, unit_cost_snapshot from public.ready_lots
       where model_id = v_model and remaining_pieces > 0
       order by created_at, id
       for update
    loop
      exit when v_remaining <= 0;
      v_take := least(v_remaining, v_ready.remaining_pieces);
      update public.ready_lots set remaining_pieces = remaining_pieces - v_take where id = v_ready.id;
      insert into public.sale_ready_allocations(sale_line_id, ready_lot_id, quantity, unit_cost_snapshot)
      values (v_line_id, v_ready.id, v_take, v_ready.unit_cost_snapshot);
      v_remaining := v_remaining - v_take;
    end loop;
    if v_remaining > 0 then raise exception 'تخصيص READY فشل للموديل %', v_model; end if;
  end loop;

  if p_notes is not null then
    update public.sales set notes = p_notes where id = v_sale.id;
  end if;
  perform set_config('masna3i.doc_write', 'off', true);

  select coalesce(sum(line_total),0) into v_total_after from public.invoice_lines where invoice_id = p_invoice_id;
  select coalesce(jsonb_agg(jsonb_build_object('model_id', il.model_id, 'quantity', il.quantity, 'unit_price', il.unit_price) order by il.created_at, il.id), '[]'::jsonb)
    into v_after from public.invoice_lines il where il.invoice_id = p_invoice_id;

  insert into public.invoice_edits(factory_id, invoice_id, sale_id, before_lines, after_lines, total_before, total_after, reason, edited_by)
  values (v_fid, p_invoice_id, v_sale.id, v_before, v_after, v_total_before, v_total_after, btrim(p_reason), auth.uid());

  return jsonb_build_object(
    'invoice_id', p_invoice_id,
    'sale_id', v_sale.id,
    'total_before', v_total_before,
    'total_after', v_total_after,
    'lines_before', v_before,
    'lines_after', v_after
  );
end;
$function$;

CREATE OR REPLACE FUNCTION public.post_ready_transfer(p_from_model_id uuid, p_to_model_id uuid, p_pieces integer, p_document_number text, p_reason text, p_transfer_date date DEFAULT NULL::date)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public', 'private'
AS $function$
declare
  v_fid uuid; v_from_fid uuid; v_to_fid uuid;
  v_needed integer; v_take integer; v_lot record;
  v_total_cost numeric := 0; v_total_pieces integer := 0; v_unit_cost numeric(14,4);
  v_new_lot uuid; v_doc text; v_reason text; v_id uuid; v_date date;
begin
  perform private.assert_factory_role(array['owner'::app_role,'manager'::app_role,'worker'::app_role]);
  v_doc := nullif(btrim(coalesce(p_document_number, '')), '');
  if v_doc is null then v_doc := 'TRF-' || upper(substr(replace(gen_random_uuid()::text, '-', ''), 1, 8)); end if;
  v_reason := nullif(btrim(coalesce(p_reason, '')), '');
  if v_reason is null or length(v_reason) < 3 then raise exception 'سبب التحويل مطلوب (٣ حروف على الأقل)'; end if;
  if p_pieces is null or p_pieces <= 0 then raise exception 'عدد القطع لازم يكون أكبر من صفر'; end if;
  if p_from_model_id is null or p_to_model_id is null or p_from_model_id = p_to_model_id then
    raise exception 'اختار موديلين مختلفين';
  end if;
  select factory_id into v_from_fid from public.models where id = p_from_model_id;
  if v_from_fid is null then raise exception 'الموديل المصدر غير موجود'; end if;
  select factory_id into v_to_fid from public.models where id = p_to_model_id;
  if v_to_fid is null then raise exception 'الموديل الهدف غير موجود'; end if;
  if v_from_fid <> v_to_fid then raise exception 'الموديلين مش في نفس المصنع'; end if;
  v_fid := v_from_fid;
  if not exists (select 1 from public.factory_memberships where user_id = auth.uid() and factory_id = v_fid and active) then
    raise exception 'user is not an active member of this factory';
  end if;
  if exists (select 1 from public.ready_transfers where factory_id = v_fid and document_number = v_doc) then
    raise exception 'رقم مستند التحويل مسجل بالفعل: %', v_doc using errcode = '23505';
  end if;
  v_date := coalesce(p_transfer_date, current_date);
  v_needed := p_pieces;
  for v_lot in select id, remaining_pieces, unit_cost_snapshot
              from public.ready_lots
              where model_id = p_from_model_id and remaining_pieces > 0
              order by created_at, id
              for update
  loop
    exit when v_needed <= 0;
    v_take := least(v_needed, v_lot.remaining_pieces);
    update public.ready_lots set remaining_pieces = remaining_pieces - v_take where id = v_lot.id;
    v_total_cost := v_total_cost + v_take * v_lot.unit_cost_snapshot;
    v_total_pieces := v_total_pieces + v_take;
    v_needed := v_needed - v_take;
  end loop;
  if v_needed > 0 then
    raise exception 'القطع الجاهزة في الموديل المصدر مش كافية — ناقص % قطعة', v_needed;
  end if;
  v_unit_cost := round(v_total_cost / v_total_pieces, 4);
  insert into public.ready_transfers(factory_id, document_number, transfer_date, from_model_id, to_model_id, pieces, unit_cost, reason)
  values (v_fid, v_doc, v_date, p_from_model_id, p_to_model_id, v_total_pieces, v_unit_cost, v_reason)
  returning id into v_id;
  insert into public.ready_lots(model_id, original_pieces, remaining_pieces, factory_id, unit_cost_snapshot, document_number, source_ready_transfer_id)
  values (p_to_model_id, v_total_pieces, v_total_pieces, v_fid, v_unit_cost, v_doc, v_id)
  returning id into v_new_lot;
  update public.ready_transfers set new_ready_lot_id = v_new_lot where id = v_id;
  return jsonb_build_object('transfer_id', v_id, 'pieces', v_total_pieces, 'unit_cost', v_unit_cost, 'new_ready_lot_id', v_new_lot, 'document_number', v_doc);
end;
$function$;

CREATE OR REPLACE FUNCTION public.post_sale_discount_reversal(p_discount_id uuid, p_document_number text, p_reason text, p_reversal_date date DEFAULT NULL::date)
 RETURNS uuid
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public', 'private'
AS $function$
declare
  v_number text;
  v_reason text;
  v_discount record;
  v_id uuid;
  v_date date;
begin
  perform private.assert_factory_role(array['owner'::app_role,'manager'::app_role]);
  v_number := nullif(btrim(coalesce(p_document_number, '')), '');
  if v_number is null then raise exception 'رقم مستند العكس مطلوب'; end if;
  v_reason := nullif(btrim(coalesce(p_reason, '')), '');
  if v_reason is null or length(v_reason) < 3 then raise exception 'سبب العكس مطلوب (٣ حروف على الأقل)'; end if;
  if p_discount_id is null then raise exception 'الخصم المطلوب عكسه غير محدد'; end if;

  select d.id, d.sale_id, d.amount, d.factory_id into v_discount
  from public.sale_discounts d where d.id = p_discount_id for update;
  if not found then raise exception 'مستند الخصم غير موجود'; end if;

  if exists (select 1 from public.sale_discount_reversals r where r.discount_id = p_discount_id) then
    raise exception 'الخصم ده اتعمله عكس قبل كده';
  end if;

  v_date := coalesce(p_reversal_date, current_date);

  insert into public.sale_discount_reversals(document_number, discount_id, reversal_date, amount, reason, factory_id)
  values (v_number, p_discount_id, v_date, v_discount.amount, v_reason, v_discount.factory_id)
  returning id into v_id;

  return v_id;
exception
  when unique_violation then
    raise exception 'رقم المستند % مستخدم قبل كده', p_document_number;
end;
$function$;

CREATE OR REPLACE FUNCTION public.post_sale_return_reversal(p_return_id uuid, p_document_number text, p_reason text, p_reversal_date date DEFAULT NULL::date)
 RETURNS uuid
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public', 'private'
AS $function$
declare
  v_number text;
  v_reason text;
  v_return record;
  v_id uuid;
  v_date date;
  v_total numeric(16,2) := 0;
  v_line record;
  v_lot record;
  v_available integer;
  v_left integer;
  v_take integer;
begin
  perform private.assert_factory_role(array['owner'::app_role,'manager'::app_role]);
  v_number := nullif(btrim(coalesce(p_document_number, '')), '');
  if v_number is null then raise exception 'رقم مستند العكس مطلوب'; end if;
  v_reason := nullif(btrim(coalesce(p_reason, '')), '');
  if v_reason is null or length(v_reason) < 3 then raise exception 'سبب العكس مطلوب (٣ حروف على الأقل)'; end if;
  if p_return_id is null then raise exception 'المرتجع المطلوب عكسه غير محدد'; end if;

  select r.id, r.sale_id, r.factory_id, r.return_number into v_return
  from public.returns r where r.id = p_return_id for update;
  if not found then raise exception 'مستند المرتجع غير موجود'; end if;

  if exists (select 1 from public.sale_return_reversals rr where rr.return_id = p_return_id) then
    raise exception 'المرتجع ده اتعمله عكس قبل كده';
  end if;

  select coalesce(sum(rl.financial_credit_amount), 0) into v_total
  from public.return_lines rl where rl.return_id = p_return_id;

  if v_total <= 0 then
    raise exception 'المرتجع ده مفيش عليه قيمة مالية تتعكس';
  end if;

  -- fail-closed: القطع لازم تكون لسه موجودة في المخزون، وإلا نرفض
  for v_line in
    select rl.id, rl.quantity, rl.outcome
    from public.return_lines rl
    where rl.return_id = p_return_id
    order by rl.created_at, rl.id
  loop
    if v_line.outcome = 'good_ready' then
      select coalesce(sum(l.remaining_pieces), 0) into v_available
      from public.ready_lots l where l.source_return_line_id = v_line.id;
      if v_available < v_line.quantity then
        raise exception 'مش ممكن عكس المرتجع: % قطعة من اللي رجعت اتصرفوا أو اتحركوا بعد كده (المتاح في المخزون % فقط)', v_line.quantity, v_available;
      end if;
    else
      select coalesce(sum(dl.remaining_pieces), 0) into v_available
      from public.return_damage_lots dl where dl.return_line_id = v_line.id;
      if v_available < v_line.quantity then
        raise exception 'مش ممكن عكس المرتجع: % قطعة من التالف اتحركت بعد كده (المتاح % فقط)', v_line.quantity, v_available;
      end if;
    end if;
  end loop;

  -- خروج القطع من المخزون تاني
  for v_line in
    select rl.id, rl.quantity, rl.outcome
    from public.return_lines rl
    where rl.return_id = p_return_id
    order by rl.created_at, rl.id
  loop
    v_left := v_line.quantity;
    if v_line.outcome = 'good_ready' then
      for v_lot in
        select l.id, l.remaining_pieces from public.ready_lots l
        where l.source_return_line_id = v_line.id and l.remaining_pieces > 0
        order by l.created_at, l.id for update
      loop
        exit when v_left <= 0;
        v_take := least(v_left, v_lot.remaining_pieces);
        update public.ready_lots set remaining_pieces = remaining_pieces - v_take where id = v_lot.id;
        v_left := v_left - v_take;
      end loop;
    else
      for v_lot in
        select dl.id, dl.remaining_pieces from public.return_damage_lots dl
        where dl.return_line_id = v_line.id and dl.remaining_pieces > 0
        order by dl.id for update
      loop
        exit when v_left <= 0;
        v_take := least(v_left, v_lot.remaining_pieces);
        update public.return_damage_lots set remaining_pieces = remaining_pieces - v_take where id = v_lot.id;
        v_left := v_left - v_take;
      end loop;
    end if;
    if v_left > 0 then
      raise exception 'مش ممكن عكس المرتجع: % قطعة مش موجودة في المخزون', v_left;
    end if;
  end loop;

  v_date := coalesce(p_reversal_date, current_date);

  insert into public.sale_return_reversals(document_number, return_id, reversal_date, amount, reason, factory_id)
  values (v_number, p_return_id, v_date, v_total, v_reason, v_return.factory_id)
  returning id into v_id;

  return v_id;
exception
  when unique_violation then
    raise exception 'رقم المستند % مستخدم قبل كده', p_document_number;
end;
$function$;
