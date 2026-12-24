-- 00000000000000_baseline_schema.sql
-- Baseline: كامل الـschema الأساسي للنظام (45 جدول · 31 view · 47 دالة · 162 policy · 136 index · 55 trigger).
-- اتولد من كتالوج قاعدة المشروع الأصلي (favitcmfzdlvgtwicxmb) — مش مكتوب بالإيد.
-- الاستخدام: على قاعدة فاضية، شغّل الملف ده الأول، وبعده أي migration بتاريخ أحدث.
-- ملاحظة: كل الكائنات في schema public، والدوال المساعدة في schema private (بيتعمل هنا).
create schema if not exists private;
create schema if not exists public;
grant usage on schema public to anon, authenticated, service_role;
grant usage on schema private to authenticated, service_role;

-- Masna3i V1 — logical schema dump (generated from catalogs)
-- project: favitcmfzdlvgtwicxmb

set check_function_bodies = off;
do $$ begin create type public.app_role as enum ('owner','manager','worker','accountant'); exception when duplicate_object then null; end $$;
do $$ begin create type public.cutting_status as enum ('posted','cancelled'); exception when duplicate_object then null; end $$;
do $$ begin create type public.expense_cost_type as enum ('fixed','variable'); exception when duplicate_object then null; end $$;
do $$ begin create type public.inventory_movement_kind as enum ('purchase_in','cutting_out','opening_in','adjustment_in','adjustment_out','supplier_return_out'); exception when duplicate_object then null; end $$;
do $$ begin create type public.material_kind as enum ('fabric','accessory'); exception when duplicate_object then null; end $$;
do $$ begin create type public.money_account_kind as enum ('cash','bank'); exception when duplicate_object then null; end $$;
do $$ begin create type public.money_movement_direction as enum ('in','out'); exception when duplicate_object then null; end $$;
do $$ begin create type public.money_movement_source as enum ('collection','expense','supplier_payment','opening_balance','adjustment'); exception when duplicate_object then null; end $$;
do $$ begin create type public.opening_balance_kind as enum ('cash','bank','inventory','customer_receivable','supplier_payable','ready','wip'); exception when duplicate_object then null; end $$;
do $$ begin create type public.return_line_outcome as enum ('good_ready','repair','discounted_sale','scrap'); exception when duplicate_object then null; end $$;
create table if not exists public.collection_allocation_changes (
  id uuid default gen_random_uuid() not null,
  factory_id uuid,
  collection_id uuid not null,
  changed_at timestamp with time zone default now() not null,
  changed_by uuid,
  before_allocations jsonb default '[]'::jsonb not null,
  after_allocations jsonb default '[]'::jsonb not null,
  reason text
);
create table if not exists public.collection_allocations (
  id uuid default gen_random_uuid() not null,
  collection_id uuid not null,
  invoice_id uuid not null,
  amount numeric(16,2) not null,
  created_at timestamp with time zone default now() not null,
  factory_id uuid
);
create table if not exists public.collections (
  id uuid default gen_random_uuid() not null,
  collection_date date not null,
  account_id uuid not null,
  amount numeric(16,2) not null,
  reference text,
  notes text,
  created_at timestamp with time zone default now() not null,
  factory_id uuid,
  customer_id uuid,
  reversal_of_id uuid
);
create table if not exists public.customers (
  id uuid default gen_random_uuid() not null,
  code text not null,
  name text not null,
  phone text,
  address text,
  notes text,
  created_at timestamp with time zone default now() not null,
  factory_id uuid,
  active boolean default true not null
);
create table if not exists public.cutting_input_allocations (
  id uuid default gen_random_uuid() not null,
  cutting_input_id uuid not null,
  inventory_layer_id uuid not null,
  quantity numeric(14,3) not null,
  unit_cost numeric(14,2) not null,
  created_at timestamp with time zone default now() not null,
  factory_id uuid
);
create table if not exists public.cutting_inputs (
  id uuid default gen_random_uuid() not null,
  cutting_operation_id uuid not null,
  material_id uuid not null,
  actual_quantity numeric(14,3) not null,
  created_at timestamp with time zone default now() not null,
  factory_id uuid
);
create table if not exists public.cutting_operations (
  id uuid default gen_random_uuid() not null,
  model_id uuid not null,
  cutting_date date not null,
  actual_pieces integer not null,
  status public.cutting_status default 'posted'::cutting_status not null,
  notes text,
  created_at timestamp with time zone default now() not null,
  factory_id uuid,
  variable_cost_per_piece_snapshot numeric(14,4) not null,
  document_number text not null
);
create table if not exists public.expense_categories (
  id uuid default gen_random_uuid() not null,
  name text not null,
  default_cost_type public.expense_cost_type not null,
  active boolean default true not null,
  created_at timestamp with time zone default now() not null,
  factory_id uuid
);
create table if not exists public.expenses (
  id uuid default gen_random_uuid() not null,
  expense_number text not null,
  category_id uuid not null,
  expense_date date not null,
  amount numeric(16,2) not null,
  cost_type public.expense_cost_type not null,
  account_id uuid,
  description text,
  notes text,
  created_at timestamp with time zone default now() not null,
  factory_id uuid,
  reversal_of_id uuid
);
create table if not exists public.factories (
  id uuid default gen_random_uuid() not null,
  name text not null,
  active boolean default true not null,
  created_at timestamp with time zone default now() not null
);
create table if not exists public.factory_memberships (
  id uuid default gen_random_uuid() not null,
  factory_id uuid not null,
  user_id uuid not null,
  role public.app_role not null,
  active boolean default true not null,
  created_at timestamp with time zone default now() not null
);
create table if not exists public.inventory_layers (
  id uuid default gen_random_uuid() not null,
  material_id uuid not null,
  source_purchase_line_id uuid,
  source_movement_id uuid not null,
  received_at timestamp with time zone default now() not null,
  original_quantity numeric(14,3) not null,
  remaining_quantity numeric(14,3) not null,
  unit_cost numeric(14,2) not null,
  factory_id uuid,
  source_opening_balance_id uuid
);
create table if not exists public.inventory_movements (
  id uuid default gen_random_uuid() not null,
  movement_kind public.inventory_movement_kind not null,
  material_id uuid not null,
  quantity numeric(14,3) not null,
  unit_cost numeric(14,2),
  purchase_line_id uuid,
  cutting_operation_id uuid,
  reference text,
  reason text,
  created_at timestamp with time zone default now() not null,
  cutting_input_id uuid,
  factory_id uuid,
  supplier_return_line_id uuid
);
create table if not exists public.invoice_edits (
  id uuid default gen_random_uuid() not null,
  factory_id uuid not null,
  invoice_id uuid not null,
  sale_id uuid not null,
  before_lines jsonb not null,
  after_lines jsonb not null,
  total_before numeric(16,2) default 0 not null,
  total_after numeric(16,2) default 0 not null,
  reason text not null,
  edited_by uuid default auth.uid(),
  edited_at timestamp with time zone default now() not null
);
create table if not exists public.invoice_lines (
  id uuid default gen_random_uuid() not null,
  invoice_id uuid not null,
  model_id uuid not null,
  quantity integer not null,
  unit_price numeric(14,2) not null,
  line_total numeric(16,2) generated always as (((quantity)::numeric * unit_price)) stored,
  created_at timestamp with time zone default now() not null,
  factory_id uuid,
  agreed_line_total numeric(16,2)
);
create table if not exists public.invoices (
  id uuid default gen_random_uuid() not null,
  sale_id uuid not null,
  invoice_number text not null,
  invoice_date date not null,
  created_at timestamp with time zone default now() not null,
  factory_id uuid,
  agreed_total numeric(16,2)
);
create table if not exists public.materials (
  id uuid default gen_random_uuid() not null,
  code text not null,
  name text not null,
  kind public.material_kind not null,
  unit text default 'meter'::text not null,
  minimum_stock numeric(14,3),
  notes text,
  created_at timestamp with time zone default now() not null,
  factory_id uuid,
  active boolean default true not null
);
create table if not exists public.model_fixed_cost_allocations (
  id uuid default gen_random_uuid() not null,
  model_id uuid not null,
  cost_date date not null,
  rent numeric(16,2) default 0 not null,
  electricity numeric(16,2) default 0 not null,
  labor numeric(16,2) default 0 not null,
  other_fixed numeric(16,2) default 0 not null,
  notes text,
  created_at timestamp with time zone default now() not null,
  factory_id uuid
);
create table if not exists public.model_materials (
  id uuid default gen_random_uuid() not null,
  model_id uuid not null,
  material_id uuid not null,
  created_at timestamp with time zone default now() not null,
  factory_id uuid,
  quantity_per_piece numeric(14,4),
  unit_cost_override numeric(14,4)
);
create table if not exists public.model_variable_costs (
  id uuid default gen_random_uuid() not null,
  model_id uuid not null,
  cost_type text not null,
  name text not null,
  amount_per_piece numeric(14,2) not null,
  notes text,
  created_at timestamp with time zone default now() not null,
  factory_id uuid
);
create table if not exists public.models (
  id uuid default gen_random_uuid() not null,
  code text not null,
  name text not null,
  selling_price numeric(14,2),
  sizes text[] default '{}'::text[] not null,
  colors text[] default '{}'::text[] not null,
  notes text,
  created_at timestamp with time zone default now() not null,
  factory_id uuid,
  active boolean default true not null
);
create table if not exists public.money_accounts (
  id uuid default gen_random_uuid() not null,
  name text not null,
  kind public.money_account_kind not null,
  active boolean default true not null,
  created_at timestamp with time zone default now() not null,
  factory_id uuid
);
create table if not exists public.money_movements (
  id uuid default gen_random_uuid() not null,
  account_id uuid not null,
  direction public.money_movement_direction not null,
  amount numeric(16,2) not null,
  source_type public.money_movement_source not null,
  source_id uuid,
  movement_date date not null,
  reference text,
  notes text,
  created_at timestamp with time zone default now() not null,
  factory_id uuid
);
create table if not exists public.opening_balances (
  id uuid default gen_random_uuid() not null,
  kind public.opening_balance_kind not null,
  effective_date date not null,
  account_id uuid,
  customer_id uuid,
  supplier_id uuid,
  material_id uuid,
  quantity numeric(14,3),
  unit_cost numeric(14,2),
  amount numeric(16,2),
  notes text,
  created_at timestamp with time zone default now() not null,
  factory_id uuid,
  model_id uuid
);
create table if not exists public.profiles (
  id uuid not null,
  full_name text,
  phone text,
  created_at timestamp with time zone default now() not null
);
create table if not exists public.purchase_invoices (
  id uuid default gen_random_uuid() not null,
  invoice_number text not null,
  supplier_id uuid not null,
  purchase_date date not null,
  notes text,
  created_at timestamp with time zone default now() not null,
  factory_id uuid
);
create table if not exists public.purchase_lines (
  id uuid default gen_random_uuid() not null,
  purchase_invoice_id uuid not null,
  material_id uuid not null,
  color text,
  quantity numeric(14,3) not null,
  unit_price numeric(14,2) not null,
  line_total numeric(16,2) generated always as ((quantity * unit_price)) stored,
  created_at timestamp with time zone default now() not null,
  factory_id uuid
);
create table if not exists public.ready_lots (
  id uuid default gen_random_uuid() not null,
  source_wip_lot_id uuid,
  model_id uuid not null,
  original_pieces integer not null,
  remaining_pieces integer not null,
  created_at timestamp with time zone default now() not null,
  source_return_line_id uuid,
  factory_id uuid,
  unit_cost_snapshot numeric(14,4) not null,
  source_opening_balance_id uuid,
  document_number text,
  source_ready_transfer_id uuid
);
create table if not exists public.ready_transfers (
  id uuid default gen_random_uuid() not null,
  factory_id uuid not null,
  document_number text not null,
  transfer_date date default CURRENT_DATE not null,
  from_model_id uuid not null,
  to_model_id uuid not null,
  pieces integer not null,
  unit_cost numeric(14,4) not null,
  reason text not null,
  new_ready_lot_id uuid,
  created_at timestamp with time zone default now() not null,
  created_by uuid default auth.uid()
);
create table if not exists public.return_damage_lots (
  id uuid default gen_random_uuid() not null,
  return_line_id uuid not null,
  model_id uuid not null,
  original_pieces integer not null,
  remaining_pieces integer not null,
  status text default 'damaged'::text not null,
  created_at timestamp with time zone default now() not null,
  factory_id uuid,
  unit_cost_snapshot numeric(14,4)
);
create table if not exists public.return_line_sale_ready_allocations (
  id uuid default gen_random_uuid() not null,
  return_line_id uuid not null,
  sale_ready_allocation_id uuid not null,
  quantity integer not null,
  unit_cost_snapshot numeric(14,4),
  created_at timestamp with time zone default now() not null,
  factory_id uuid
);
create table if not exists public.return_lines (
  id uuid default gen_random_uuid() not null,
  return_id uuid not null,
  sale_line_id uuid not null,
  quantity integer not null,
  outcome public.return_line_outcome not null,
  notes text,
  created_at timestamp with time zone default now() not null,
  factory_id uuid,
  financial_credit_amount numeric(16,2)
);
create table if not exists public.returns (
  id uuid default gen_random_uuid() not null,
  return_number text not null,
  sale_id uuid,
  return_date date not null,
  customer_note text,
  notes text,
  created_at timestamp with time zone default now() not null,
  factory_id uuid
);
create table if not exists public.sale_discount_reversals (
  id uuid default gen_random_uuid() not null,
  factory_id uuid not null,
  document_number text not null,
  discount_id uuid not null,
  reversal_date date not null,
  amount numeric(16,2) not null,
  reason text not null,
  created_at timestamp with time zone default now() not null
);
create table if not exists public.sale_discounts (
  id uuid default gen_random_uuid() not null,
  factory_id uuid,
  document_number text not null,
  sale_id uuid not null,
  discount_date date not null,
  amount numeric(16,2) not null,
  reason text not null,
  created_at timestamp with time zone default now() not null
);
create table if not exists public.sale_lines (
  id uuid default gen_random_uuid() not null,
  sale_id uuid not null,
  model_id uuid not null,
  quantity integer not null,
  unit_price numeric(14,2) not null,
  line_total numeric(16,2) generated always as (((quantity)::numeric * unit_price)) stored,
  created_at timestamp with time zone default now() not null,
  factory_id uuid,
  source_return_line_id uuid
);
create table if not exists public.sale_ready_allocations (
  id uuid default gen_random_uuid() not null,
  sale_line_id uuid not null,
  ready_lot_id uuid not null,
  quantity integer not null,
  created_at timestamp with time zone default now() not null,
  factory_id uuid,
  unit_cost_snapshot numeric(14,4) not null
);
create table if not exists public.sale_return_reversals (
  id uuid default gen_random_uuid() not null,
  factory_id uuid not null,
  document_number text not null,
  return_id uuid not null,
  reversal_date date not null,
  amount numeric(16,2) not null,
  reason text not null,
  created_at timestamp with time zone default now() not null
);
create table if not exists public.sales (
  id uuid default gen_random_uuid() not null,
  customer_id uuid,
  sale_date date not null,
  notes text,
  created_at timestamp with time zone default now() not null,
  factory_id uuid,
  sale_kind text default 'normal_sale'::text not null,
  external_customer_name text
);
create table if not exists public.supplier_payment_allocations (
  id uuid default gen_random_uuid() not null,
  supplier_payment_id uuid not null,
  purchase_invoice_id uuid not null,
  amount numeric(16,2) not null,
  created_at timestamp with time zone default now() not null,
  factory_id uuid
);
create table if not exists public.supplier_payments (
  id uuid default gen_random_uuid() not null,
  supplier_id uuid not null,
  payment_date date not null,
  account_id uuid not null,
  amount numeric(16,2) not null,
  reference text,
  notes text,
  created_at timestamp with time zone default now() not null,
  factory_id uuid,
  reversal_of_id uuid
);
create table if not exists public.supplier_return_lines (
  id uuid default gen_random_uuid() not null,
  supplier_return_id uuid not null,
  purchase_line_id uuid not null,
  quantity numeric(14,3) not null,
  original_unit_price numeric(14,4) not null,
  approved_unit_price numeric(14,4) not null,
  line_total numeric(16,2) generated always as ((quantity * approved_unit_price)) stored,
  created_at timestamp with time zone default now() not null,
  factory_id uuid not null
);
create table if not exists public.supplier_returns (
  id uuid default gen_random_uuid() not null,
  return_number text not null,
  supplier_id uuid not null,
  return_date date not null,
  approved_total numeric(16,2) default 0 not null,
  notes text,
  created_at timestamp with time zone default now() not null,
  factory_id uuid not null
);
create table if not exists public.suppliers (
  id uuid default gen_random_uuid() not null,
  name text not null,
  phone text,
  notes text,
  created_at timestamp with time zone default now() not null,
  factory_id uuid,
  active boolean default true not null
);
create table if not exists public.wip_lots (
  id uuid default gen_random_uuid() not null,
  cutting_operation_id uuid,
  model_id uuid not null,
  original_pieces integer not null,
  remaining_pieces integer not null,
  created_at timestamp with time zone default now() not null,
  factory_id uuid,
  source_opening_balance_id uuid,
  unit_cost_snapshot numeric
);
alter table public.collection_allocation_changes add constraint collection_allocation_changes_pkey PRIMARY KEY (id);
alter table public.collection_allocations add constraint collection_allocations_pkey PRIMARY KEY (id);
alter table public.collections add constraint collections_pkey PRIMARY KEY (id);
alter table public.customers add constraint customers_pkey PRIMARY KEY (id);
alter table public.cutting_input_allocations add constraint cutting_input_allocations_pkey PRIMARY KEY (id);
alter table public.cutting_inputs add constraint cutting_inputs_pkey PRIMARY KEY (id);
alter table public.cutting_operations add constraint cutting_operations_pkey PRIMARY KEY (id);
alter table public.expense_categories add constraint expense_categories_pkey PRIMARY KEY (id);
alter table public.expenses add constraint expenses_pkey PRIMARY KEY (id);
alter table public.factories add constraint factories_pkey PRIMARY KEY (id);
alter table public.factory_memberships add constraint factory_memberships_pkey PRIMARY KEY (id);
alter table public.inventory_layers add constraint inventory_layers_pkey PRIMARY KEY (id);
alter table public.inventory_movements add constraint inventory_movements_pkey PRIMARY KEY (id);
alter table public.invoice_edits add constraint invoice_edits_pkey PRIMARY KEY (id);
alter table public.invoice_lines add constraint invoice_lines_pkey PRIMARY KEY (id);
alter table public.invoices add constraint invoices_pkey PRIMARY KEY (id);
alter table public.materials add constraint materials_pkey PRIMARY KEY (id);
alter table public.model_fixed_cost_allocations add constraint model_fixed_cost_allocations_pkey PRIMARY KEY (id);
alter table public.model_materials add constraint model_materials_pkey PRIMARY KEY (id);
alter table public.model_variable_costs add constraint model_variable_costs_pkey PRIMARY KEY (id);
alter table public.models add constraint models_pkey PRIMARY KEY (id);
alter table public.money_accounts add constraint money_accounts_pkey PRIMARY KEY (id);
alter table public.money_movements add constraint money_movements_pkey PRIMARY KEY (id);
alter table public.opening_balances add constraint opening_balances_pkey PRIMARY KEY (id);
alter table public.profiles add constraint profiles_pkey PRIMARY KEY (id);
alter table public.purchase_invoices add constraint purchase_invoices_pkey PRIMARY KEY (id);
alter table public.purchase_lines add constraint purchase_lines_pkey PRIMARY KEY (id);
alter table public.ready_lots add constraint ready_lots_pkey PRIMARY KEY (id);
alter table public.ready_transfers add constraint ready_transfers_pkey PRIMARY KEY (id);
alter table public.return_damage_lots add constraint return_damage_lots_pkey PRIMARY KEY (id);
alter table public.return_line_sale_ready_allocations add constraint return_line_sale_ready_allocations_pkey PRIMARY KEY (id);
alter table public.return_lines add constraint return_lines_pkey PRIMARY KEY (id);
alter table public.returns add constraint returns_pkey PRIMARY KEY (id);
alter table public.sale_discount_reversals add constraint sale_discount_reversals_pkey PRIMARY KEY (id);
alter table public.sale_discounts add constraint sale_discounts_pkey PRIMARY KEY (id);
alter table public.sale_lines add constraint sale_lines_pkey PRIMARY KEY (id);
alter table public.sale_ready_allocations add constraint sale_ready_allocations_pkey PRIMARY KEY (id);
alter table public.sale_return_reversals add constraint sale_return_reversals_pkey PRIMARY KEY (id);
alter table public.sales add constraint sales_pkey PRIMARY KEY (id);
alter table public.supplier_payment_allocations add constraint supplier_payment_allocations_pkey PRIMARY KEY (id);
alter table public.supplier_payments add constraint supplier_payments_pkey PRIMARY KEY (id);
alter table public.supplier_return_lines add constraint supplier_return_lines_pkey PRIMARY KEY (id);
alter table public.supplier_returns add constraint supplier_returns_pkey PRIMARY KEY (id);
alter table public.suppliers add constraint suppliers_pkey PRIMARY KEY (id);
alter table public.wip_lots add constraint wip_lots_pkey PRIMARY KEY (id);
alter table public.collection_allocation_changes add constraint collection_allocation_changes_collection_id_fkey FOREIGN KEY (collection_id) REFERENCES collections(id);
alter table public.collection_allocation_changes add constraint collection_allocation_changes_factory_id_fkey FOREIGN KEY (factory_id) REFERENCES factories(id) ON DELETE CASCADE;
alter table public.collection_allocations add constraint collection_allocations_amount_positive CHECK ((amount <> (0)::numeric));
alter table public.collection_allocations add constraint collection_allocations_collection_id_fkey FOREIGN KEY (collection_id) REFERENCES collections(id) ON DELETE RESTRICT;
alter table public.collection_allocations add constraint collection_allocations_collection_id_invoice_id_key UNIQUE (collection_id, invoice_id);
alter table public.collection_allocations add constraint collection_allocations_factory_id_fkey FOREIGN KEY (factory_id) REFERENCES factories(id) ON DELETE CASCADE;
alter table public.collection_allocations add constraint collection_allocations_invoice_id_fkey FOREIGN KEY (invoice_id) REFERENCES invoices(id) ON DELETE RESTRICT;
alter table public.collections add constraint collections_account_id_fkey FOREIGN KEY (account_id) REFERENCES money_accounts(id);
alter table public.collections add constraint collections_amount_positive CHECK (((amount > (0)::numeric) OR (reversal_of_id IS NOT NULL)));
alter table public.collections add constraint collections_customer_id_fkey FOREIGN KEY (customer_id) REFERENCES customers(id) ON DELETE RESTRICT;
alter table public.collections add constraint collections_factory_id_fkey FOREIGN KEY (factory_id) REFERENCES factories(id) ON DELETE CASCADE;
alter table public.collections add constraint collections_reversal_of_id_fkey FOREIGN KEY (reversal_of_id) REFERENCES collections(id);
alter table public.customers add constraint customers_code_key UNIQUE (code);
alter table public.customers add constraint customers_factory_id_fkey FOREIGN KEY (factory_id) REFERENCES factories(id) ON DELETE CASCADE;
alter table public.cutting_input_allocations add constraint cutting_input_allocations_cutting_input_id_fkey FOREIGN KEY (cutting_input_id) REFERENCES cutting_inputs(id) ON DELETE RESTRICT;
alter table public.cutting_input_allocations add constraint cutting_input_allocations_factory_id_fkey FOREIGN KEY (factory_id) REFERENCES factories(id) ON DELETE CASCADE;
alter table public.cutting_input_allocations add constraint cutting_input_allocations_inventory_layer_id_fkey FOREIGN KEY (inventory_layer_id) REFERENCES inventory_layers(id);
alter table public.cutting_input_allocations add constraint cutting_input_allocations_quantity_positive CHECK ((quantity > (0)::numeric));
alter table public.cutting_input_allocations add constraint cutting_input_allocations_unit_cost_nonnegative CHECK ((unit_cost >= (0)::numeric));
alter table public.cutting_inputs add constraint cutting_inputs_cutting_operation_id_fkey FOREIGN KEY (cutting_operation_id) REFERENCES cutting_operations(id) ON DELETE RESTRICT;
alter table public.cutting_inputs add constraint cutting_inputs_factory_id_fkey FOREIGN KEY (factory_id) REFERENCES factories(id) ON DELETE CASCADE;
alter table public.cutting_inputs add constraint cutting_inputs_material_id_fkey FOREIGN KEY (material_id) REFERENCES materials(id);
alter table public.cutting_inputs add constraint cutting_inputs_quantity_positive CHECK ((actual_quantity > (0)::numeric));
alter table public.cutting_operations add constraint cutting_operations_actual_pieces_positive CHECK ((actual_pieces > 0));
alter table public.cutting_operations add constraint cutting_operations_factory_id_fkey FOREIGN KEY (factory_id) REFERENCES factories(id) ON DELETE CASCADE;
alter table public.cutting_operations add constraint cutting_operations_model_id_fkey FOREIGN KEY (model_id) REFERENCES models(id);
alter table public.cutting_operations add constraint cutting_operations_variable_cost_snapshot_nonnegative CHECK (((variable_cost_per_piece_snapshot IS NULL) OR (variable_cost_per_piece_snapshot >= (0)::numeric)));
alter table public.expense_categories add constraint expense_categories_factory_id_fkey FOREIGN KEY (factory_id) REFERENCES factories(id) ON DELETE CASCADE;
alter table public.expense_categories add constraint expense_categories_name_key UNIQUE (name);
alter table public.expenses add constraint expenses_account_id_fkey FOREIGN KEY (account_id) REFERENCES money_accounts(id);
alter table public.expenses add constraint expenses_amount_positive CHECK (((amount > (0)::numeric) OR (reversal_of_id IS NOT NULL)));
alter table public.expenses add constraint expenses_category_id_fkey FOREIGN KEY (category_id) REFERENCES expense_categories(id);
alter table public.expenses add constraint expenses_expense_number_key UNIQUE (expense_number);
alter table public.expenses add constraint expenses_factory_id_fkey FOREIGN KEY (factory_id) REFERENCES factories(id) ON DELETE CASCADE;
alter table public.expenses add constraint expenses_reversal_of_id_fkey FOREIGN KEY (reversal_of_id) REFERENCES expenses(id);
alter table public.factory_memberships add constraint factory_memberships_factory_id_fkey FOREIGN KEY (factory_id) REFERENCES factories(id) ON DELETE CASCADE;
alter table public.factory_memberships add constraint factory_memberships_factory_id_user_id_key UNIQUE (factory_id, user_id);
alter table public.factory_memberships add constraint factory_memberships_user_id_fkey FOREIGN KEY (user_id) REFERENCES auth.users(id) ON DELETE CASCADE;
alter table public.inventory_layers add constraint inventory_layers_factory_id_fkey FOREIGN KEY (factory_id) REFERENCES factories(id) ON DELETE CASCADE;
alter table public.inventory_layers add constraint inventory_layers_material_id_fkey FOREIGN KEY (material_id) REFERENCES materials(id);
alter table public.inventory_layers add constraint inventory_layers_original_positive CHECK ((original_quantity > (0)::numeric));
alter table public.inventory_layers add constraint inventory_layers_remaining_valid CHECK (((remaining_quantity >= (0)::numeric) AND (remaining_quantity <= original_quantity)));
alter table public.inventory_layers add constraint inventory_layers_source_movement_id_fkey FOREIGN KEY (source_movement_id) REFERENCES inventory_movements(id);
alter table public.inventory_layers add constraint inventory_layers_source_movement_id_key UNIQUE (source_movement_id);
alter table public.inventory_layers add constraint inventory_layers_source_opening_balance_id_fkey FOREIGN KEY (source_opening_balance_id) REFERENCES opening_balances(id);
alter table public.inventory_layers add constraint inventory_layers_source_purchase_line_id_fkey FOREIGN KEY (source_purchase_line_id) REFERENCES purchase_lines(id);
alter table public.inventory_layers add constraint inventory_layers_unit_cost_nonnegative CHECK ((unit_cost >= (0)::numeric));
alter table public.inventory_movements add constraint inventory_movements_cutting_fk FOREIGN KEY (cutting_operation_id) REFERENCES cutting_operations(id);
alter table public.inventory_movements add constraint inventory_movements_cutting_input_id_fkey FOREIGN KEY (cutting_input_id) REFERENCES cutting_inputs(id);
alter table public.inventory_movements add constraint inventory_movements_factory_id_fkey FOREIGN KEY (factory_id) REFERENCES factories(id) ON DELETE CASCADE;
alter table public.inventory_movements add constraint inventory_movements_material_id_fkey FOREIGN KEY (material_id) REFERENCES materials(id);
alter table public.inventory_movements add constraint inventory_movements_purchase_line_id_fkey FOREIGN KEY (purchase_line_id) REFERENCES purchase_lines(id);
alter table public.inventory_movements add constraint inventory_movements_quantity_positive CHECK ((quantity > (0)::numeric));
alter table public.inventory_movements add constraint inventory_movements_supplier_return_line_id_fkey FOREIGN KEY (supplier_return_line_id) REFERENCES supplier_return_lines(id);
alter table public.inventory_movements add constraint inventory_movements_unit_cost_nonnegative CHECK (((unit_cost IS NULL) OR (unit_cost >= (0)::numeric)));
alter table public.invoice_edits add constraint invoice_edits_factory_id_fkey FOREIGN KEY (factory_id) REFERENCES factories(id);
alter table public.invoice_edits add constraint invoice_edits_invoice_id_fkey FOREIGN KEY (invoice_id) REFERENCES invoices(id);
alter table public.invoice_edits add constraint invoice_edits_sale_id_fkey FOREIGN KEY (sale_id) REFERENCES sales(id);
alter table public.invoice_lines add constraint invoice_lines_agreed_line_total_nonnegative CHECK (((agreed_line_total IS NULL) OR (agreed_line_total >= (0)::numeric)));
alter table public.invoice_lines add constraint invoice_lines_factory_id_fkey FOREIGN KEY (factory_id) REFERENCES factories(id) ON DELETE CASCADE;
alter table public.invoice_lines add constraint invoice_lines_invoice_id_fkey FOREIGN KEY (invoice_id) REFERENCES invoices(id) ON DELETE RESTRICT;
alter table public.invoice_lines add constraint invoice_lines_model_id_fkey FOREIGN KEY (model_id) REFERENCES models(id);
alter table public.invoice_lines add constraint invoice_lines_quantity_positive CHECK ((quantity > 0));
alter table public.invoice_lines add constraint invoice_lines_unit_price_nonnegative CHECK ((unit_price >= (0)::numeric));
alter table public.invoices add constraint invoices_factory_id_fkey FOREIGN KEY (factory_id) REFERENCES factories(id) ON DELETE CASCADE;
alter table public.invoices add constraint invoices_invoice_number_key UNIQUE (invoice_number);
alter table public.invoices add constraint invoices_sale_id_fkey FOREIGN KEY (sale_id) REFERENCES sales(id) ON DELETE RESTRICT;
alter table public.invoices add constraint invoices_sale_id_key UNIQUE (sale_id);
alter table public.materials add constraint materials_code_key UNIQUE (code);
alter table public.materials add constraint materials_factory_id_fkey FOREIGN KEY (factory_id) REFERENCES factories(id) ON DELETE CASCADE;
alter table public.materials add constraint materials_minimum_stock_nonnegative CHECK (((minimum_stock IS NULL) OR (minimum_stock >= (0)::numeric)));
alter table public.model_fixed_cost_allocations add constraint model_fixed_cost_allocations_factory_id_fkey FOREIGN KEY (factory_id) REFERENCES factories(id) ON DELETE CASCADE;
alter table public.model_fixed_cost_allocations add constraint model_fixed_cost_allocations_model_id_fkey FOREIGN KEY (model_id) REFERENCES models(id);
alter table public.model_fixed_cost_allocations add constraint model_fixed_cost_allocations_nonnegative CHECK (((rent >= (0)::numeric) AND (electricity >= (0)::numeric) AND (labor >= (0)::numeric) AND (other_fixed >= (0)::numeric)));
alter table public.model_materials add constraint model_materials_factory_id_fkey FOREIGN KEY (factory_id) REFERENCES factories(id) ON DELETE CASCADE;
alter table public.model_materials add constraint model_materials_material_id_fkey FOREIGN KEY (material_id) REFERENCES materials(id);
alter table public.model_materials add constraint model_materials_model_id_fkey FOREIGN KEY (model_id) REFERENCES models(id);
alter table public.model_materials add constraint model_materials_model_id_material_id_key UNIQUE (model_id, material_id);
alter table public.model_materials add constraint model_materials_quantity_per_piece_nonnegative CHECK (((quantity_per_piece IS NULL) OR (quantity_per_piece > (0)::numeric)));
alter table public.model_materials add constraint model_materials_unit_cost_override_nonnegative CHECK (((unit_cost_override IS NULL) OR (unit_cost_override >= (0)::numeric)));
alter table public.model_variable_costs add constraint model_variable_costs_amount_per_piece_check CHECK ((amount_per_piece >= (0)::numeric));
alter table public.model_variable_costs add constraint model_variable_costs_cost_type_check CHECK ((cost_type = ANY (ARRAY['sewing'::text, 'ironing'::text, 'other'::text])));
alter table public.model_variable_costs add constraint model_variable_costs_factory_id_fkey FOREIGN KEY (factory_id) REFERENCES factories(id);
alter table public.model_variable_costs add constraint model_variable_costs_model_id_fkey FOREIGN KEY (model_id) REFERENCES models(id) ON DELETE CASCADE;
alter table public.model_variable_costs add constraint model_variable_costs_model_type_name_key UNIQUE (model_id, cost_type, name);
alter table public.models add constraint models_code_key UNIQUE (code);
alter table public.models add constraint models_factory_id_fkey FOREIGN KEY (factory_id) REFERENCES factories(id) ON DELETE CASCADE;
alter table public.models add constraint models_selling_price_nonnegative CHECK (((selling_price IS NULL) OR (selling_price >= (0)::numeric)));
alter table public.money_accounts add constraint money_accounts_factory_id_fkey FOREIGN KEY (factory_id) REFERENCES factories(id) ON DELETE CASCADE;
alter table public.money_movements add constraint money_movements_account_id_fkey FOREIGN KEY (account_id) REFERENCES money_accounts(id);
alter table public.money_movements add constraint money_movements_amount_positive CHECK ((amount > (0)::numeric));
alter table public.money_movements add constraint money_movements_factory_id_fkey FOREIGN KEY (factory_id) REFERENCES factories(id) ON DELETE CASCADE;
alter table public.opening_balances add constraint opening_balances_account_id_fkey FOREIGN KEY (account_id) REFERENCES money_accounts(id);
alter table public.opening_balances add constraint opening_balances_customer_id_fkey FOREIGN KEY (customer_id) REFERENCES customers(id);
alter table public.opening_balances add constraint opening_balances_exact_target CHECK ((((kind = ANY (ARRAY['cash'::opening_balance_kind, 'bank'::opening_balance_kind])) AND (account_id IS NOT NULL) AND (customer_id IS NULL) AND (supplier_id IS NULL) AND (material_id IS NULL) AND (model_id IS NULL) AND (amount IS NOT NULL) AND (amount > (0)::numeric) AND (quantity IS NULL) AND (unit_cost IS NULL)) OR ((kind = 'inventory'::opening_balance_kind) AND (material_id IS NOT NULL) AND (account_id IS NULL) AND (customer_id IS NULL) AND (supplier_id IS NULL) AND (model_id IS NULL) AND (quantity IS NOT NULL) AND (quantity > (0)::numeric) AND (unit_cost IS NOT NULL) AND (unit_cost >= (0)::numeric) AND (amount IS NULL)) OR ((kind = 'customer_receivable'::opening_balance_kind) AND (customer_id IS NOT NULL) AND (account_id IS NULL) AND (supplier_id IS NULL) AND (material_id IS NULL) AND (model_id IS NULL) AND (amount IS NOT NULL) AND (amount > (0)::numeric) AND (quantity IS NULL) AND (unit_cost IS NULL)) OR ((kind = 'supplier_payable'::opening_balance_kind) AND (supplier_id IS NOT NULL) AND (account_id IS NULL) AND (customer_id IS NULL) AND (material_id IS NULL) AND (model_id IS NULL) AND (amount IS NOT NULL) AND (amount > (0)::numeric) AND (quantity IS NULL) AND (unit_cost IS NULL)) OR ((kind = 'ready'::opening_balance_kind) AND (model_id IS NOT NULL) AND (account_id IS NULL) AND (customer_id IS NULL) AND (supplier_id IS NULL) AND (material_id IS NULL) AND (quantity IS NOT NULL) AND (quantity > (0)::numeric) AND (quantity = trunc(quantity)) AND (unit_cost IS NOT NULL) AND (unit_cost >= (0)::numeric) AND (amount IS NULL)) OR ((kind = 'wip'::opening_balance_kind) AND (model_id IS NOT NULL) AND (account_id IS NULL) AND (customer_id IS NULL) AND (supplier_id IS NULL) AND (material_id IS NULL) AND (quantity IS NOT NULL) AND (quantity > (0)::numeric) AND (quantity = trunc(quantity)) AND (unit_cost IS NOT NULL) AND (unit_cost >= (0)::numeric) AND (amount IS NULL))));
alter table public.opening_balances add constraint opening_balances_factory_id_fkey FOREIGN KEY (factory_id) REFERENCES factories(id) ON DELETE CASCADE;
alter table public.opening_balances add constraint opening_balances_material_id_fkey FOREIGN KEY (material_id) REFERENCES materials(id);
alter table public.opening_balances add constraint opening_balances_model_id_fkey FOREIGN KEY (model_id) REFERENCES models(id);
alter table public.opening_balances add constraint opening_balances_supplier_id_fkey FOREIGN KEY (supplier_id) REFERENCES suppliers(id);
alter table public.profiles add constraint profiles_id_fkey FOREIGN KEY (id) REFERENCES auth.users(id) ON DELETE CASCADE;
alter table public.purchase_invoices add constraint purchase_invoices_factory_id_fkey FOREIGN KEY (factory_id) REFERENCES factories(id) ON DELETE CASCADE;
alter table public.purchase_invoices add constraint purchase_invoices_invoice_number_key UNIQUE (invoice_number);
alter table public.purchase_invoices add constraint purchase_invoices_supplier_id_fkey FOREIGN KEY (supplier_id) REFERENCES suppliers(id);
alter table public.purchase_lines add constraint purchase_lines_factory_id_fkey FOREIGN KEY (factory_id) REFERENCES factories(id) ON DELETE CASCADE;
alter table public.purchase_lines add constraint purchase_lines_material_id_fkey FOREIGN KEY (material_id) REFERENCES materials(id);
alter table public.purchase_lines add constraint purchase_lines_purchase_invoice_id_fkey FOREIGN KEY (purchase_invoice_id) REFERENCES purchase_invoices(id) ON DELETE RESTRICT;
alter table public.purchase_lines add constraint purchase_lines_quantity_positive CHECK ((quantity > (0)::numeric));
alter table public.purchase_lines add constraint purchase_lines_unit_price_nonnegative CHECK ((unit_price >= (0)::numeric));
alter table public.ready_lots add constraint ready_lots_exactly_one_source CHECK (((((((source_wip_lot_id IS NOT NULL))::integer + ((source_return_line_id IS NOT NULL))::integer) + ((source_opening_balance_id IS NOT NULL))::integer) + ((source_ready_transfer_id IS NOT NULL))::integer) = 1));
alter table public.ready_lots add constraint ready_lots_factory_id_fkey FOREIGN KEY (factory_id) REFERENCES factories(id) ON DELETE CASCADE;
alter table public.ready_lots add constraint ready_lots_model_id_fkey FOREIGN KEY (model_id) REFERENCES models(id);
alter table public.ready_lots add constraint ready_lots_original_positive CHECK ((original_pieces > 0));
alter table public.ready_lots add constraint ready_lots_remaining_valid CHECK (((remaining_pieces >= 0) AND (remaining_pieces <= original_pieces)));
alter table public.ready_lots add constraint ready_lots_source_opening_balance_id_fkey FOREIGN KEY (source_opening_balance_id) REFERENCES opening_balances(id);
alter table public.ready_lots add constraint ready_lots_source_ready_transfer_id_fkey FOREIGN KEY (source_ready_transfer_id) REFERENCES ready_transfers(id);
alter table public.ready_lots add constraint ready_lots_source_return_line_id_fkey FOREIGN KEY (source_return_line_id) REFERENCES return_lines(id);
alter table public.ready_lots add constraint ready_lots_source_wip_lot_id_fkey FOREIGN KEY (source_wip_lot_id) REFERENCES wip_lots(id);
alter table public.ready_lots add constraint ready_lots_unit_cost_snapshot_nonnegative CHECK (((unit_cost_snapshot IS NULL) OR (unit_cost_snapshot >= (0)::numeric)));
alter table public.ready_transfers add constraint ready_transfers_factory_id_document_number_key UNIQUE (factory_id, document_number);
alter table public.ready_transfers add constraint ready_transfers_factory_id_fkey FOREIGN KEY (factory_id) REFERENCES factories(id);
alter table public.ready_transfers add constraint ready_transfers_from_model_id_fkey FOREIGN KEY (from_model_id) REFERENCES models(id);
alter table public.ready_transfers add constraint ready_transfers_new_ready_lot_id_fkey FOREIGN KEY (new_ready_lot_id) REFERENCES ready_lots(id);
alter table public.ready_transfers add constraint ready_transfers_pieces_check CHECK ((pieces > 0));
alter table public.ready_transfers add constraint ready_transfers_to_model_id_fkey FOREIGN KEY (to_model_id) REFERENCES models(id);
alter table public.return_damage_lots add constraint return_damage_lots_factory_id_fkey FOREIGN KEY (factory_id) REFERENCES factories(id) ON DELETE CASCADE;
alter table public.return_damage_lots add constraint return_damage_lots_model_id_fkey FOREIGN KEY (model_id) REFERENCES models(id) ON DELETE RESTRICT;
alter table public.return_damage_lots add constraint return_damage_lots_original_pieces_check CHECK ((original_pieces > 0));
alter table public.return_damage_lots add constraint return_damage_lots_remaining_pieces_check CHECK ((remaining_pieces >= 0));
alter table public.return_damage_lots add constraint return_damage_lots_return_line_id_fkey FOREIGN KEY (return_line_id) REFERENCES return_lines(id) ON DELETE RESTRICT;
alter table public.return_damage_lots add constraint return_damage_lots_status_check CHECK ((status = ANY (ARRAY['damaged'::text, 'closed'::text])));
alter table public.return_damage_lots add constraint return_damage_lots_unit_cost_snapshot_nonnegative CHECK (((unit_cost_snapshot IS NULL) OR (unit_cost_snapshot >= (0)::numeric)));
alter table public.return_line_sale_ready_allocations add constraint return_line_sale_ready_allocation_sale_ready_allocation_id_fkey FOREIGN KEY (sale_ready_allocation_id) REFERENCES sale_ready_allocations(id) ON DELETE RESTRICT;
alter table public.return_line_sale_ready_allocations add constraint return_line_sale_ready_allocations_cost_nonnegative CHECK (((unit_cost_snapshot IS NULL) OR (unit_cost_snapshot >= (0)::numeric)));
alter table public.return_line_sale_ready_allocations add constraint return_line_sale_ready_allocations_factory_id_fkey FOREIGN KEY (factory_id) REFERENCES factories(id) ON DELETE CASCADE;
alter table public.return_line_sale_ready_allocations add constraint return_line_sale_ready_allocations_quantity_check CHECK ((quantity > 0));
alter table public.return_line_sale_ready_allocations add constraint return_line_sale_ready_allocations_return_line_id_fkey FOREIGN KEY (return_line_id) REFERENCES return_lines(id) ON DELETE RESTRICT;
alter table public.return_line_sale_ready_allocations add constraint return_line_sale_ready_allocations_unique UNIQUE (return_line_id, sale_ready_allocation_id);
alter table public.return_lines add constraint return_lines_factory_id_fkey FOREIGN KEY (factory_id) REFERENCES factories(id) ON DELETE CASCADE;
alter table public.return_lines add constraint return_lines_financial_credit_amount_nonnegative CHECK (((financial_credit_amount IS NULL) OR (financial_credit_amount >= (0)::numeric)));
alter table public.return_lines add constraint return_lines_quantity_positive CHECK ((quantity > 0));
alter table public.return_lines add constraint return_lines_return_id_fkey FOREIGN KEY (return_id) REFERENCES returns(id) ON DELETE RESTRICT;
alter table public.return_lines add constraint return_lines_sale_line_id_fkey FOREIGN KEY (sale_line_id) REFERENCES sale_lines(id) ON DELETE RESTRICT;
alter table public.return_lines add constraint return_lines_v1_outcome_check CHECK (((outcome)::text = ANY (ARRAY['good_ready'::text, 'repair'::text])));
alter table public.returns add constraint returns_factory_id_fkey FOREIGN KEY (factory_id) REFERENCES factories(id) ON DELETE CASCADE;
alter table public.returns add constraint returns_return_number_key UNIQUE (return_number);
alter table public.returns add constraint returns_sale_id_fkey FOREIGN KEY (sale_id) REFERENCES sales(id) ON DELETE RESTRICT;
alter table public.sale_discount_reversals add constraint sale_discount_reversals_amount_check CHECK ((amount > (0)::numeric));
alter table public.sale_discount_reversals add constraint sale_discount_reversals_discount_id_fkey FOREIGN KEY (discount_id) REFERENCES sale_discounts(id);
alter table public.sale_discount_reversals add constraint sale_discount_reversals_discount_unique UNIQUE (discount_id);
alter table public.sale_discount_reversals add constraint sale_discount_reversals_factory_id_fkey FOREIGN KEY (factory_id) REFERENCES factories(id) ON DELETE CASCADE;
alter table public.sale_discount_reversals add constraint sale_discount_reversals_number_unique UNIQUE (document_number);
alter table public.sale_discount_reversals add constraint sale_discount_reversals_reason_check CHECK ((length(btrim(reason)) >= 3));
alter table public.sale_discounts add constraint sale_discounts_amount_positive CHECK ((amount > (0)::numeric));
alter table public.sale_discounts add constraint sale_discounts_factory_id_fkey FOREIGN KEY (factory_id) REFERENCES factories(id) ON DELETE CASCADE;
alter table public.sale_discounts add constraint sale_discounts_reason_len CHECK ((length(btrim(reason)) >= 3));
alter table public.sale_discounts add constraint sale_discounts_sale_id_fkey FOREIGN KEY (sale_id) REFERENCES sales(id);
alter table public.sale_lines add constraint sale_lines_factory_id_fkey FOREIGN KEY (factory_id) REFERENCES factories(id) ON DELETE CASCADE;
alter table public.sale_lines add constraint sale_lines_model_id_fkey FOREIGN KEY (model_id) REFERENCES models(id);
alter table public.sale_lines add constraint sale_lines_quantity_positive CHECK ((quantity > 0));
alter table public.sale_lines add constraint sale_lines_sale_id_fkey FOREIGN KEY (sale_id) REFERENCES sales(id) ON DELETE RESTRICT;
alter table public.sale_lines add constraint sale_lines_source_return_line_id_fkey FOREIGN KEY (source_return_line_id) REFERENCES return_lines(id);
alter table public.sale_lines add constraint sale_lines_unit_price_nonnegative CHECK ((unit_price >= (0)::numeric));
alter table public.sale_ready_allocations add constraint sale_ready_allocations_factory_id_fkey FOREIGN KEY (factory_id) REFERENCES factories(id) ON DELETE CASCADE;
alter table public.sale_ready_allocations add constraint sale_ready_allocations_quantity_positive CHECK ((quantity > 0));
alter table public.sale_ready_allocations add constraint sale_ready_allocations_ready_lot_id_fkey FOREIGN KEY (ready_lot_id) REFERENCES ready_lots(id) ON DELETE RESTRICT;
alter table public.sale_ready_allocations add constraint sale_ready_allocations_sale_line_id_fkey FOREIGN KEY (sale_line_id) REFERENCES sale_lines(id) ON DELETE RESTRICT;
alter table public.sale_ready_allocations add constraint sale_ready_allocations_unit_cost_snapshot_nonnegative CHECK (((unit_cost_snapshot IS NULL) OR (unit_cost_snapshot >= (0)::numeric)));
alter table public.sale_return_reversals add constraint sale_return_reversals_amount_check CHECK ((amount > (0)::numeric));
alter table public.sale_return_reversals add constraint sale_return_reversals_factory_id_fkey FOREIGN KEY (factory_id) REFERENCES factories(id) ON DELETE CASCADE;
alter table public.sale_return_reversals add constraint sale_return_reversals_number_unique UNIQUE (document_number);
alter table public.sale_return_reversals add constraint sale_return_reversals_reason_check CHECK ((length(btrim(reason)) >= 3));
alter table public.sale_return_reversals add constraint sale_return_reversals_return_id_fkey FOREIGN KEY (return_id) REFERENCES returns(id);
alter table public.sale_return_reversals add constraint sale_return_reversals_return_unique UNIQUE (return_id);
alter table public.sales add constraint sales_customer_id_fkey FOREIGN KEY (customer_id) REFERENCES customers(id);
alter table public.sales add constraint sales_factory_id_fkey FOREIGN KEY (factory_id) REFERENCES factories(id) ON DELETE CASCADE;
alter table public.sales add constraint sales_sale_kind_check CHECK ((sale_kind = ANY (ARRAY['normal_sale'::text, 'clearance_sale'::text, 'return_redelivery'::text])));
alter table public.supplier_payment_allocations add constraint supplier_payment_allocations_amount_positive CHECK ((amount <> (0)::numeric));
alter table public.supplier_payment_allocations add constraint supplier_payment_allocations_factory_id_fkey FOREIGN KEY (factory_id) REFERENCES factories(id) ON DELETE CASCADE;
alter table public.supplier_payment_allocations add constraint supplier_payment_allocations_purchase_invoice_id_fkey FOREIGN KEY (purchase_invoice_id) REFERENCES purchase_invoices(id) ON DELETE RESTRICT;
alter table public.supplier_payment_allocations add constraint supplier_payment_allocations_supplier_payment_id_fkey FOREIGN KEY (supplier_payment_id) REFERENCES supplier_payments(id) ON DELETE RESTRICT;
alter table public.supplier_payment_allocations add constraint supplier_payment_allocations_supplier_payment_id_purchase_i_key UNIQUE (supplier_payment_id, purchase_invoice_id);
alter table public.supplier_payments add constraint supplier_payments_account_id_fkey FOREIGN KEY (account_id) REFERENCES money_accounts(id);
alter table public.supplier_payments add constraint supplier_payments_amount_positive CHECK (((amount > (0)::numeric) OR (reversal_of_id IS NOT NULL)));
alter table public.supplier_payments add constraint supplier_payments_factory_id_fkey FOREIGN KEY (factory_id) REFERENCES factories(id) ON DELETE CASCADE;
alter table public.supplier_payments add constraint supplier_payments_reversal_of_id_fkey FOREIGN KEY (reversal_of_id) REFERENCES supplier_payments(id);
alter table public.supplier_payments add constraint supplier_payments_supplier_id_fkey FOREIGN KEY (supplier_id) REFERENCES suppliers(id);
alter table public.supplier_return_lines add constraint supplier_return_lines_approved_unit_price_check CHECK ((approved_unit_price >= (0)::numeric));
alter table public.supplier_return_lines add constraint supplier_return_lines_factory_id_fkey FOREIGN KEY (factory_id) REFERENCES factories(id);
alter table public.supplier_return_lines add constraint supplier_return_lines_original_unit_price_check CHECK ((original_unit_price >= (0)::numeric));
alter table public.supplier_return_lines add constraint supplier_return_lines_purchase_line_id_fkey FOREIGN KEY (purchase_line_id) REFERENCES purchase_lines(id);
alter table public.supplier_return_lines add constraint supplier_return_lines_quantity_check CHECK ((quantity > (0)::numeric));
alter table public.supplier_return_lines add constraint supplier_return_lines_supplier_return_id_fkey FOREIGN KEY (supplier_return_id) REFERENCES supplier_returns(id) ON DELETE RESTRICT;
alter table public.supplier_return_lines add constraint supplier_return_lines_supplier_return_id_purchase_line_id_key UNIQUE (supplier_return_id, purchase_line_id);
alter table public.supplier_returns add constraint supplier_returns_approved_total_check CHECK ((approved_total >= (0)::numeric));
alter table public.supplier_returns add constraint supplier_returns_factory_id_fkey FOREIGN KEY (factory_id) REFERENCES factories(id);
alter table public.supplier_returns add constraint supplier_returns_return_number_key UNIQUE (return_number);
alter table public.supplier_returns add constraint supplier_returns_supplier_id_fkey FOREIGN KEY (supplier_id) REFERENCES suppliers(id);
alter table public.suppliers add constraint suppliers_factory_id_fkey FOREIGN KEY (factory_id) REFERENCES factories(id) ON DELETE CASCADE;
alter table public.wip_lots add constraint wip_lots_cutting_operation_id_fkey FOREIGN KEY (cutting_operation_id) REFERENCES cutting_operations(id) ON DELETE RESTRICT;
alter table public.wip_lots add constraint wip_lots_cutting_operation_id_key UNIQUE (cutting_operation_id);
alter table public.wip_lots add constraint wip_lots_exactly_one_source CHECK (((((cutting_operation_id IS NOT NULL))::integer + ((source_opening_balance_id IS NOT NULL))::integer) = 1));
alter table public.wip_lots add constraint wip_lots_factory_id_fkey FOREIGN KEY (factory_id) REFERENCES factories(id) ON DELETE CASCADE;
alter table public.wip_lots add constraint wip_lots_model_id_fkey FOREIGN KEY (model_id) REFERENCES models(id);
alter table public.wip_lots add constraint wip_lots_original_positive CHECK ((original_pieces > 0));
alter table public.wip_lots add constraint wip_lots_remaining_valid CHECK (((remaining_pieces >= 0) AND (remaining_pieces <= original_pieces)));
alter table public.wip_lots add constraint wip_lots_source_opening_balance_id_fkey FOREIGN KEY (source_opening_balance_id) REFERENCES opening_balances(id);
CREATE UNIQUE INDEX collections_reversal_unique ON public.collections USING btree (reversal_of_id) WHERE (reversal_of_id IS NOT NULL);
CREATE UNIQUE INDEX cutting_operations_document_number_key ON public.cutting_operations USING btree (document_number);
CREATE UNIQUE INDEX expenses_reversal_unique ON public.expenses USING btree (reversal_of_id) WHERE (reversal_of_id IS NOT NULL);
CREATE INDEX idx_collection_alloc_changes_collection ON public.collection_allocation_changes USING btree (collection_id);
CREATE INDEX idx_collection_allocations_invoice ON public.collection_allocations USING btree (invoice_id);
CREATE INDEX idx_collections_account_date ON public.collections USING btree (account_id, collection_date);
CREATE INDEX idx_collections_factory_customer_date ON public.collections USING btree (factory_id, customer_id, collection_date);
CREATE INDEX idx_cutting_input_allocations_input ON public.cutting_input_allocations USING btree (cutting_input_id);
CREATE INDEX idx_cutting_inputs_operation ON public.cutting_inputs USING btree (cutting_operation_id);
CREATE INDEX idx_cutting_operations_model_date ON public.cutting_operations USING btree (model_id, cutting_date);
CREATE INDEX idx_expenses_account ON public.expenses USING btree (account_id);
CREATE INDEX idx_expenses_category ON public.expenses USING btree (category_id);
CREATE INDEX idx_expenses_date ON public.expenses USING btree (expense_date);
CREATE INDEX idx_expenses_factory ON public.expenses USING btree (factory_id);
CREATE INDEX idx_factory_memberships_user ON public.factory_memberships USING btree (user_id, active);
CREATE INDEX idx_inventory_layers_material_received ON public.inventory_layers USING btree (material_id, received_at);
CREATE INDEX idx_inventory_layers_source_opening ON public.inventory_layers USING btree (source_opening_balance_id) WHERE (source_opening_balance_id IS NOT NULL);
CREATE INDEX idx_inventory_movements_cutting_op ON public.inventory_movements USING btree (cutting_operation_id);
CREATE INDEX idx_inventory_movements_material_created ON public.inventory_movements USING btree (material_id, created_at);
CREATE INDEX idx_inventory_movements_purchase_line ON public.inventory_movements USING btree (purchase_line_id);
CREATE INDEX idx_invoice_lines_invoice ON public.invoice_lines USING btree (invoice_id);
CREATE INDEX idx_invoice_lines_model ON public.invoice_lines USING btree (model_id);
CREATE INDEX idx_invoices_factory ON public.invoices USING btree (factory_id);
CREATE INDEX idx_invoices_factory_date ON public.invoices USING btree (factory_id, invoice_date);
CREATE INDEX idx_materials_factory ON public.materials USING btree (factory_id);
CREATE INDEX idx_model_fixed_cost_date_model ON public.model_fixed_cost_allocations USING btree (cost_date, model_id);
CREATE INDEX idx_models_factory ON public.models USING btree (factory_id);
CREATE INDEX idx_money_movements_account_date ON public.money_movements USING btree (account_id, movement_date);
CREATE INDEX idx_money_movements_factory ON public.money_movements USING btree (factory_id);
CREATE INDEX idx_opening_balances_factory ON public.opening_balances USING btree (factory_id);
CREATE INDEX idx_purchase_lines_invoice ON public.purchase_lines USING btree (purchase_invoice_id);
CREATE INDEX idx_purchase_lines_material ON public.purchase_lines USING btree (material_id);
CREATE INDEX idx_ready_allocations_ready_lot ON public.sale_ready_allocations USING btree (ready_lot_id);
CREATE INDEX idx_ready_lots_model ON public.ready_lots USING btree (model_id);
CREATE INDEX idx_ready_lots_source_wip ON public.ready_lots USING btree (source_wip_lot_id);
CREATE INDEX idx_return_damage_lots_factory_model ON public.return_damage_lots USING btree (factory_id, model_id);
CREATE INDEX idx_return_damage_lots_line ON public.return_damage_lots USING btree (return_line_id);
CREATE INDEX idx_return_line_sale_ready_allocations_return_line ON public.return_line_sale_ready_allocations USING btree (return_line_id);
CREATE INDEX idx_return_line_sale_ready_allocations_sale_ready ON public.return_line_sale_ready_allocations USING btree (sale_ready_allocation_id);
CREATE INDEX idx_return_lines_sale_line ON public.return_lines USING btree (sale_line_id);
CREATE INDEX idx_returns_factory ON public.returns USING btree (factory_id);
CREATE INDEX idx_returns_sale ON public.returns USING btree (sale_id);
CREATE INDEX idx_sale_discounts_sale ON public.sale_discounts USING btree (sale_id);
CREATE INDEX idx_sale_lines_model ON public.sale_lines USING btree (model_id);
CREATE INDEX idx_sale_lines_sale ON public.sale_lines USING btree (sale_id);
CREATE INDEX idx_sale_ready_allocations_sale_line ON public.sale_ready_allocations USING btree (sale_line_id);
CREATE INDEX idx_sales_customer_date ON public.sales USING btree (customer_id, sale_date);
CREATE INDEX idx_sales_factory ON public.sales USING btree (factory_id);
CREATE INDEX idx_supplier_payment_allocations_factory ON public.supplier_payment_allocations USING btree (factory_id);
CREATE INDEX idx_supplier_payment_allocations_invoice ON public.supplier_payment_allocations USING btree (purchase_invoice_id);
CREATE INDEX idx_supplier_payments_supplier_date ON public.supplier_payments USING btree (supplier_id, payment_date);
CREATE INDEX idx_supplier_return_lines_purchase_line ON public.supplier_return_lines USING btree (purchase_line_id);
CREATE INDEX idx_supplier_returns_supplier_date ON public.supplier_returns USING btree (supplier_id, return_date);
CREATE INDEX idx_suppliers_factory ON public.suppliers USING btree (factory_id);
CREATE INDEX idx_wip_lots_model ON public.wip_lots USING btree (model_id);
CREATE INDEX invoice_edits_invoice_idx ON public.invoice_edits USING btree (invoice_id);
CREATE INDEX model_variable_costs_model_id_idx ON public.model_variable_costs USING btree (model_id);
CREATE UNIQUE INDEX opening_balances_ready_model_uq ON public.opening_balances USING btree (model_id) WHERE ((kind = 'ready'::opening_balance_kind) AND (model_id IS NOT NULL));
CREATE UNIQUE INDEX ready_lots_document_number_key ON public.ready_lots USING btree (document_number) WHERE (document_number IS NOT NULL);
CREATE UNIQUE INDEX ready_lots_source_opening_balance_uq ON public.ready_lots USING btree (source_opening_balance_id) WHERE (source_opening_balance_id IS NOT NULL);
CREATE UNIQUE INDEX sale_discounts_document_number_key ON public.sale_discounts USING btree (document_number);
CREATE UNIQUE INDEX supplier_payments_reversal_unique ON public.supplier_payments USING btree (reversal_of_id) WHERE (reversal_of_id IS NOT NULL);
CREATE UNIQUE INDEX uq_opening_cash_bank_account ON public.opening_balances USING btree (kind, account_id) WHERE (kind = ANY (ARRAY['cash'::opening_balance_kind, 'bank'::opening_balance_kind]));
CREATE UNIQUE INDEX uq_opening_customer ON public.opening_balances USING btree (kind, customer_id) WHERE (kind = 'customer_receivable'::opening_balance_kind);
CREATE UNIQUE INDEX uq_opening_inventory_material ON public.opening_balances USING btree (kind, material_id) WHERE (kind = 'inventory'::opening_balance_kind);
CREATE UNIQUE INDEX uq_opening_supplier ON public.opening_balances USING btree (kind, supplier_id) WHERE (kind = 'supplier_payable'::opening_balance_kind);
CREATE UNIQUE INDEX wip_lots_source_opening_balance_uq ON public.wip_lots USING btree (source_opening_balance_id) WHERE (source_opening_balance_id IS NOT NULL);
CREATE OR REPLACE FUNCTION private.block_committed_document_change()
 RETURNS trigger
 LANGUAGE plpgsql
 SET search_path TO 'public'
AS $function$
begin
  if coalesce(current_setting('masna3i.doc_write', true), 'off') = 'on' then
    if tg_op = 'DELETE' then return old; end if;
    return new;
  end if;
  if old.xmin = pg_current_xact_id()::xid then
    if tg_op = 'DELETE' then return old; end if;
    return new;
  end if;
  raise exception 'المستند ده متسجل: التعديل أو الحذف المباشر ممنوع. استخدم مستند إلغاء أو مستند عكس';
end;
$function$
;
CREATE OR REPLACE FUNCTION private.block_committed_document_delete()
 RETURNS trigger
 LANGUAGE plpgsql
 SET search_path TO 'public'
AS $function$
begin
  if old.xmin = pg_current_xact_id()::xid then
    return old;
  end if;
  raise exception 'المستند ده متسجل: الحذف المباشر ممنوع. استخدم مستند إلغاء أو مستند عكس';
end;
$function$
;
CREATE OR REPLACE FUNCTION public.cancel_sale_invoice(p_invoice_id uuid, p_document_number text, p_reason text, p_cancel_date date DEFAULT NULL::date)
 RETURNS jsonb
 LANGUAGE plpgsql
 SET search_path TO 'public'
AS $function$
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
  v_paid numeric;
  v_res jsonb;
begin
  v_reason := nullif(btrim(coalesce(p_reason, '')), '');
  if v_reason is null or length(v_reason) < 3 then
    raise exception 'سبب الإلغاء مطلوب (٣ حروف على الأقل)';
  end if;
  if nullif(btrim(coalesce(p_document_number, '')), '') is null then
    raise exception 'رقم مستند الإلغاء مطلوب';
  end if;
  v_date := coalesce(p_cancel_date, current_date);

  select * into v_inv from public.invoices where id = p_invoice_id for update;
  if not found then raise exception 'الفاتورة غير موجودة'; end if;
  v_sale_id := v_inv.sale_id;

  select s.sale_kind, s.customer_id into v_sale_kind, v_customer_id
  from public.sales s where s.id = v_sale_id;
  if v_sale_kind = 'clearance_sale' then
    raise exception 'فاتورة التصفية مالهاش إلغاء كامل: استخدم «خصم ومرتجع» بالبنود عشان الإجمالي المتفق عليه يتحسب صح';
  end if;

  -- حماية مؤقتة fail-closed: التحصيلات في البرنامج مش بتتخصّص على الفواتير،
  -- فبنعتبر حالة الدفع غير مؤكدة لو العميل عنده أي تحصيل مسجل في نفس فترة
  -- الفاتورة أو بعدها. الحالة الغامضة ما بتعديش كأنها «غير مدفوعة».
  select coalesce(sum(c.amount), 0) into v_paid
  from public.collections c
  where c.customer_id = v_customer_id
    and c.collection_date >= v_inv.invoice_date;

  if v_paid > 0 then
    raise exception 'حالة الدفع مش مؤكدة: العميل عنده تحصيلات مسجلة بعد تاريخ الفاتورة بإجمالي %. راجع التحصيلات وألغي اللي يخصها الأول، وبعدها الغي الفاتورة', v_paid;
  end if;

  select coalesce(sum(a.amount), 0) into v_paid
  from public.collection_allocations a
  where a.invoice_id = p_invoice_id and a.amount > 0;
  if v_paid > 0 then
    raise exception 'الفاتورة عليها تحصيلات بقيمة %. الغي التحصيل الأول من شاشة التحصيلات وبعدين الغي الفاتورة', v_paid;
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
        'condition', 'good_ready'
      );
      v_total := v_total + v_remaining;
    end if;
  end loop;

  if v_total = 0 then
    raise exception 'الفاتورة دي ملغاة بالكامل قبل كده';
  end if;

  v_res := public.post_sale_discount_return(p_document_number, v_sale_id, v_date, v_lines, v_reason);

  return jsonb_build_object(
    'invoice_id', p_invoice_id,
    'sale_id', v_sale_id,
    'pieces', v_total,
    'result', v_res
  );
end;
$function$
;
CREATE OR REPLACE FUNCTION private.clearance_sale_and_invoice_core(p_invoice_number text, p_sale_date date, p_items jsonb, p_customer_id uuid DEFAULT NULL::uuid, p_notes text DEFAULT NULL::text)
 RETURNS jsonb
 LANGUAGE plpgsql
 SET search_path TO 'public'
AS $function$
declare
  v_sale_id uuid;
  v_invoice_id uuid;
  v_line_id uuid;
  v_item jsonb;
  v_model_id uuid;
  v_qty integer;
  v_unit_price numeric(14,2);
  v_remaining integer;
  v_take integer;
  v_ready record;
begin
  if nullif(trim(p_invoice_number),'') is null then
    raise exception 'invoice number is required';
  end if;
  if p_sale_date is null then
    raise exception 'sale date is required';
  end if;
  if p_items is null or jsonb_array_length(p_items) = 0 then
    raise exception 'clearance sale must contain at least one line';
  end if;
  if exists (select 1 from public.invoices where invoice_number=trim(p_invoice_number)) then
    raise exception 'invoice number already exists: %', p_invoice_number;
  end if;
  if p_customer_id is not null
     and not exists (select 1 from public.customers where id=p_customer_id) then
    raise exception 'customer not found';
  end if;

  insert into public.sales(customer_id, sale_date, sale_kind, notes)
  values(p_customer_id, p_sale_date, 'clearance_sale', p_notes)
  returning id into v_sale_id;

  for v_item in select value from jsonb_array_elements(p_items)
  loop
    v_model_id := (v_item->>'model_id')::uuid;
    v_qty := (v_item->>'quantity')::integer;
    v_unit_price := (v_item->>'unit_price')::numeric;

    if v_model_id is null
       or not exists (select 1 from public.models where id=v_model_id) then
      raise exception 'clearance sale line model not found';
    end if;
    if v_qty is null or v_qty <= 0 then
      raise exception 'clearance sale line quantity must be greater than zero';
    end if;
    if v_unit_price is null or v_unit_price < 0 then
      raise exception 'clearance sale line unit price is required and must be zero or greater';
    end if;

    select coalesce(sum(remaining_pieces),0)::integer
      into v_remaining
    from public.ready_lots
    where model_id=v_model_id and remaining_pieces > 0;

    if v_remaining < v_qty then
      raise exception 'insufficient READY stock for clearance model %, requested %, available %',
        v_model_id, v_qty, v_remaining;
    end if;

    insert into public.sale_lines(
      sale_id, model_id, quantity, unit_price, source_return_line_id
    )
    values(
      v_sale_id, v_model_id, v_qty, v_unit_price, null
    )
    returning id into v_line_id;

    v_remaining := v_qty;

    for v_ready in
      select id, remaining_pieces, unit_cost_snapshot
      from public.ready_lots
      where model_id=v_model_id and remaining_pieces > 0
      order by created_at, id
      for update
    loop
      exit when v_remaining <= 0;
      v_take := least(v_remaining, v_ready.remaining_pieces);

      update public.ready_lots
      set remaining_pieces = remaining_pieces - v_take
      where id=v_ready.id;

      insert into public.sale_ready_allocations(
        sale_line_id, ready_lot_id, quantity, unit_cost_snapshot
      )
      values(
        v_line_id, v_ready.id, v_take, v_ready.unit_cost_snapshot
      );

      v_remaining := v_remaining - v_take;
    end loop;

    if v_remaining > 0 then
      raise exception 'READY allocation failed for clearance model %', v_model_id;
    end if;
  end loop;

  insert into public.invoices(sale_id, invoice_number, invoice_date)
  values(v_sale_id, trim(p_invoice_number), p_sale_date)
  returning id into v_invoice_id;

  insert into public.invoice_lines(invoice_id, model_id, quantity, unit_price)
  select v_invoice_id, model_id, quantity, unit_price
  from public.sale_lines
  where sale_id=v_sale_id;

  return jsonb_build_object(
    'sale_id', v_sale_id,
    'invoice_id', v_invoice_id,
    'sale_kind', 'clearance_sale'
  );
exception
  when unique_violation then
    raise exception 'invoice number already exists: %', p_invoice_number;
end;
$function$
;
CREATE OR REPLACE FUNCTION public.create_first_factory(p_name text)
 RETURNS uuid
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'pg_catalog', 'public'
AS $function$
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

  return v_factory;
end;
$function$
;
CREATE OR REPLACE FUNCTION private.current_factory_id()
 RETURNS uuid
 LANGUAGE sql
 STABLE SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
  select fm.factory_id
  from public.factory_memberships fm
  where fm.user_id = (select auth.uid())
    and fm.active = true
  order by fm.created_at
  limit 1;
$function$
;
CREATE OR REPLACE FUNCTION public.delete_master(p_kind text, p_id uuid)
 RETURNS jsonb
 LANGUAGE plpgsql
 SET search_path TO 'public'
AS $function$
declare
  v_fid uuid := private.current_factory_id();
  v_parts text[] := '{}';
  v_n int := 0;
  v_name text;
begin
  if v_fid is null then raise exception 'المستخدم مش عضو في أي مصنع'; end if;

  if p_kind = 'material' then
    select name into v_name from public.materials where id = p_id and factory_id = v_fid;
    if v_name is null then raise exception 'الخامة غير موجودة'; end if;
    select count(*) into v_n from public.cutting_inputs where material_id = p_id;
    if v_n > 0 then v_parts := v_parts || format('%s سطر قص', v_n); end if;
    select count(*) into v_n from public.model_materials where material_id = p_id;
    if v_n > 0 then v_parts := v_parts || format('%s موديل في قائمة المكونات', v_n); end if;
    select count(*) into v_n from public.purchase_lines where material_id = p_id;
    if v_n > 0 then v_parts := v_parts || format('%s سطر شراء', v_n); end if;
    select count(*) into v_n from public.inventory_movements where material_id = p_id;
    if v_n > 0 then v_parts := v_parts || format('%s حركة مخزون', v_n); end if;
    select count(*) into v_n from public.inventory_layers where material_id = p_id;
    if v_n > 0 then v_parts := v_parts || format('%s طبقة مخزون', v_n); end if;
    select count(*) into v_n from public.opening_balances where material_id = p_id;
    if v_n > 0 then v_parts := v_parts || format('%s رصيد افتتاحي', v_n); end if;
    if array_length(v_parts, 1) > 0 then
      raise exception 'مش ممكن نحذف الخامة «%»: مستخدمة في %', v_name, array_to_string(v_parts, '، ');
    end if;
    delete from public.materials where id = p_id and factory_id = v_fid;

  elsif p_kind = 'customer' then
    select name into v_name from public.customers where id = p_id and factory_id = v_fid;
    if v_name is null then raise exception 'العميل غير موجود'; end if;
    select count(*) into v_n from public.sales where customer_id = p_id;
    if v_n > 0 then v_parts := v_parts || format('%s بيعة', v_n); end if;
    select count(*) into v_n from public.collections where customer_id = p_id;
    if v_n > 0 then v_parts := v_parts || format('%s تحصيل', v_n); end if;
    select count(*) into v_n from public.opening_balances where customer_id = p_id;
    if v_n > 0 then v_parts := v_parts || format('%s رصيد افتتاحي', v_n); end if;
    if array_length(v_parts, 1) > 0 then
      raise exception 'مش ممكن نحذف العميل «%»: مستخدم في %', v_name, array_to_string(v_parts, '، ');
    end if;
    delete from public.customers where id = p_id and factory_id = v_fid;

  elsif p_kind = 'supplier' then
    select name into v_name from public.suppliers where id = p_id and factory_id = v_fid;
    if v_name is null then raise exception 'المورد غير موجود'; end if;
    select count(*) into v_n from public.purchase_invoices where supplier_id = p_id;
    if v_n > 0 then v_parts := v_parts || format('%s فاتورة شراء', v_n); end if;
    select count(*) into v_n from public.supplier_payments where supplier_id = p_id;
    if v_n > 0 then v_parts := v_parts || format('%s دفعة مورد', v_n); end if;
    select count(*) into v_n from public.supplier_returns where supplier_id = p_id;
    if v_n > 0 then v_parts := v_parts || format('%s مرتجع مورد', v_n); end if;
    select count(*) into v_n from public.opening_balances where supplier_id = p_id;
    if v_n > 0 then v_parts := v_parts || format('%s رصيد افتتاحي', v_n); end if;
    if array_length(v_parts, 1) > 0 then
      raise exception 'مش ممكن نحذف المورد «%»: مستخدم في %', v_name, array_to_string(v_parts, '، ');
    end if;
    delete from public.suppliers where id = p_id and factory_id = v_fid;

  elsif p_kind = 'model' then
    select name into v_name from public.models where id = p_id and factory_id = v_fid;
    if v_name is null then raise exception 'الموديل غير موجود'; end if;
    select count(*) into v_n from public.cutting_operations where model_id = p_id;
    if v_n > 0 then v_parts := v_parts || format('%s عملية قص', v_n); end if;
    select count(*) into v_n from public.invoice_lines where model_id = p_id;
    if v_n > 0 then v_parts := v_parts || format('%s سطر فاتورة', v_n); end if;
    select count(*) into v_n from public.sale_lines where model_id = p_id;
    if v_n > 0 then v_parts := v_parts || format('%s سطر بيع', v_n); end if;
    select count(*) into v_n from public.model_materials where model_id = p_id;
    if v_n > 0 then v_parts := v_parts || format('%s مكوّن في القائمة', v_n); end if;
    select count(*) into v_n from public.model_variable_costs where model_id = p_id;
    if v_n > 0 then v_parts := v_parts || format('%s تكلفة متغيرة', v_n); end if;
    select count(*) into v_n from public.model_fixed_cost_allocations where model_id = p_id;
    if v_n > 0 then v_parts := v_parts || format('%s توزيع تكلفة ثابتة', v_n); end if;
    select count(*) into v_n from public.ready_lots where model_id = p_id;
    if v_n > 0 then v_parts := v_parts || format('%s لوط جاهز', v_n); end if;
    select count(*) into v_n from public.wip_lots where model_id = p_id;
    if v_n > 0 then v_parts := v_parts || format('%s لوط تحت التشغيل', v_n); end if;
    select count(*) into v_n from public.ready_transfers where from_model_id = p_id or to_model_id = p_id;
    if v_n > 0 then v_parts := v_parts || format('%s تحويل جاهز', v_n); end if;
    select count(*) into v_n from public.return_damage_lots where model_id = p_id;
    if v_n > 0 then v_parts := v_parts || format('%s لوط تالف', v_n); end if;
    select count(*) into v_n from public.opening_balances where model_id = p_id;
    if v_n > 0 then v_parts := v_parts || format('%s رصيد افتتاحي', v_n); end if;
    if array_length(v_parts, 1) > 0 then
      raise exception 'مش ممكن نحذف الموديل «%»: مستخدم في %', v_name, array_to_string(v_parts, '، ');
    end if;
    delete from public.models where id = p_id and factory_id = v_fid;

  else
    raise exception 'نوع غير معروف: %', p_kind;
  end if;

  return jsonb_build_object('ok', true, 'deleted', p_kind, 'id', p_id, 'name', v_name);
end;
$function$
;
CREATE OR REPLACE FUNCTION public.delete_opening_balance(p_opening_balance_id uuid)
 RETURNS void
 LANGUAGE plpgsql
 SET search_path TO 'public'
AS $function$
declare
  v record;
  v_movement_id uuid;
  v_layer record;
  v_lot record;
begin
  select * into v from public.opening_balances where id = p_opening_balance_id for update;
  if not found then
    raise exception 'opening balance not found';
  end if;

  if v.kind in ('cash','bank') then
    select id into v_movement_id
    from public.money_movements
    where source_type = 'opening_balance' and source_id = v.id
    limit 1;
    if v_movement_id is null then
      raise exception 'opening money movement not found';
    end if;
    if exists (
      select 1 from public.money_movements
      where account_id = v.account_id and id <> v_movement_id
    ) then
      raise exception 'this opening balance cannot be deleted: the account already has movements on it';
    end if;
    delete from public.money_movements where id = v_movement_id;

  elsif v.kind = 'inventory' then
    select l.id, l.original_quantity, l.remaining_quantity, l.source_movement_id
    into v_layer
    from public.inventory_layers l
    where l.source_opening_balance_id = v.id
    limit 1;
    if v_layer.id is null then
      raise exception 'opening inventory layer not found';
    end if;
    if v_layer.remaining_quantity <> v_layer.original_quantity then
      raise exception 'this opening inventory cannot be deleted: part of it has already been used';
    end if;
    delete from public.inventory_layers where id = v_layer.id;
    if v_layer.source_movement_id is not null then
      delete from public.inventory_movements where id = v_layer.source_movement_id;
    end if;

  elsif v.kind = 'ready' then
    select id, original_pieces, remaining_pieces into v_lot
    from public.ready_lots where source_opening_balance_id = v.id;
    if v_lot.id is null then
      raise exception 'opening READY lot not found';
    end if;
    if v_lot.remaining_pieces <> v_lot.original_pieces then
      raise exception 'this opening READY balance cannot be deleted: some pieces have already been sold or moved';
    end if;
    if exists (select 1 from public.sale_ready_allocations where ready_lot_id = v_lot.id) then
      raise exception 'this opening READY balance cannot be deleted: some pieces have already been sold';
    end if;
    delete from public.ready_lots where id = v_lot.id;

  elsif v.kind = 'wip' then
    select id, original_pieces, remaining_pieces into v_lot
    from public.wip_lots where source_opening_balance_id = v.id;
    if v_lot.id is null then
      raise exception 'opening WIP lot not found';
    end if;
    if v_lot.remaining_pieces <> v_lot.original_pieces then
      raise exception 'this opening WIP cannot be deleted: some pieces have already moved to READY';
    end if;
    if exists (select 1 from public.ready_lots where source_wip_lot_id = v_lot.id) then
      raise exception 'this opening WIP cannot be deleted: some pieces have already moved to READY';
    end if;
    delete from public.wip_lots where id = v_lot.id;

  elsif v.kind = 'customer_receivable' then
    if exists (
      select 1 from public.sales
      where customer_id = v.customer_id and sale_date >= v.effective_date
    ) or exists (
      select 1 from public.collections
      where customer_id = v.customer_id and collection_date >= v.effective_date
    ) then
      raise exception 'this opening customer balance cannot be deleted: the customer already has movements after it';
    end if;

  elsif v.kind = 'supplier_payable' then
    if exists (
      select 1 from public.purchase_invoices
      where supplier_id = v.supplier_id and purchase_date >= v.effective_date
    ) or exists (
      select 1 from public.supplier_payments
      where supplier_id = v.supplier_id and payment_date >= v.effective_date
    ) then
      raise exception 'this opening supplier balance cannot be deleted: the supplier already has movements after it';
    end if;
  end if;

  delete from public.opening_balances where id = v.id;
end;
$function$
;
CREATE OR REPLACE FUNCTION public.edit_master_code(p_kind text, p_id uuid, p_code text)
 RETURNS jsonb
 LANGUAGE plpgsql
 SET search_path TO 'public'
AS $function$
declare
  v_fid uuid := private.current_factory_id();
  v_code text := nullif(btrim(p_code), '');
  v_rows int := 0;
begin
  if v_fid is null then raise exception 'المستخدم مش عضو في أي مصنع'; end if;
  if v_code is null then raise exception 'الكود مطلوب'; end if;

  if p_kind = 'material' then
    if exists (select 1 from public.materials where factory_id = v_fid and lower(code) = lower(v_code) and id <> p_id) then
      raise exception 'الكود «%» مستخدم بالفعل في خامة تانية', v_code;
    end if;
    update public.materials set code = v_code where id = p_id and factory_id = v_fid;
    get diagnostics v_rows = row_count;
  elsif p_kind = 'customer' then
    if exists (select 1 from public.customers where factory_id = v_fid and lower(code) = lower(v_code) and id <> p_id) then
      raise exception 'الكود «%» مستخدم بالفعل في عميل تاني', v_code;
    end if;
    update public.customers set code = v_code where id = p_id and factory_id = v_fid;
    get diagnostics v_rows = row_count;
  elsif p_kind = 'model' then
    if exists (select 1 from public.models where factory_id = v_fid and lower(code) = lower(v_code) and id <> p_id) then
      raise exception 'الكود «%» مستخدم بالفعل في موديل تاني', v_code;
    end if;
    update public.models set code = v_code where id = p_id and factory_id = v_fid;
    get diagnostics v_rows = row_count;
  else
    raise exception 'نوع غير معروف: %', p_kind;
  end if;

  if v_rows = 0 then raise exception 'العنصر غير موجود'; end if;
  return jsonb_build_object('ok', true, 'code', v_code);
end;
$function$
;
CREATE OR REPLACE FUNCTION public.edit_material_spec(p_material_id uuid, p_kind material_kind, p_unit text)
 RETURNS jsonb
 LANGUAGE plpgsql
 SET search_path TO 'public'
AS $function$
declare
  v_fid uuid := private.current_factory_id();
  v_mat public.materials;
  v_unit text := nullif(btrim(p_unit), '');
  v_cut int := 0;
  v_bom int := 0;
  v_moves int := 0;
  v_layers int := 0;
  v_pur int := 0;
begin
  if v_fid is null then raise exception 'المستخدم مش عضو في أي مصنع'; end if;
  select * into v_mat from public.materials where id = p_material_id and factory_id = v_fid;
  if not found then raise exception 'الخامة غير موجودة'; end if;

  if p_kind is not null and p_kind <> v_mat.kind then
    select count(*) into v_cut from public.cutting_inputs where material_id = p_material_id;
    select count(*) into v_bom from public.model_materials where material_id = p_material_id;
    if v_cut > 0 or v_bom > 0 then
      raise exception 'مش ممكن تغيّر النوع: الخامة مستخدمة في % عملية قص و % موديل في قائمة المكونات', v_cut, v_bom;
    end if;
  end if;

  if v_unit is not null and v_unit <> v_mat.unit then
    select count(*) into v_moves from public.inventory_movements where material_id = p_material_id;
    select count(*) into v_layers from public.inventory_layers where material_id = p_material_id;
    select count(*) into v_pur from public.purchase_lines where material_id = p_material_id;
    if v_moves > 0 or v_layers > 0 or v_pur > 0 then
      raise exception 'مش ممكن تغيّر الوحدة: عليها حركات مخزون (% حركة، % طبقة مخزون، % سطر شراء)', v_moves, v_layers, v_pur;
    end if;
  end if;

  update public.materials
     set kind = coalesce(p_kind, kind),
         unit = coalesce(v_unit, unit)
   where id = p_material_id and factory_id = v_fid;

  return jsonb_build_object('ok', true, 'kind', coalesce(p_kind, v_mat.kind), 'unit', coalesce(v_unit, v_mat.unit));
end;
$function$
;
CREATE OR REPLACE FUNCTION public.edit_sale_invoice(p_invoice_id uuid, p_items jsonb, p_reason text, p_notes text DEFAULT NULL::text)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
declare
  v_inv record; v_sale record; v_fid uuid;
  v_before jsonb; v_after jsonb;
  v_item jsonb; v_model uuid; v_qty integer; v_price numeric(14,2);
  v_remaining integer; v_take integer; v_ready record; v_line_id uuid;
  v_paid numeric := 0; v_returns integer := 0; v_discounts numeric := 0;
  v_total_before numeric(16,2); v_total_after numeric(16,2);
begin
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
$function$
;
CREATE OR REPLACE FUNCTION public.export_schema_ddl()
 RETURNS text
 LANGUAGE plpgsql
 STABLE SECURITY DEFINER
 SET search_path TO 'pg_catalog', 'public'
AS $function$
declare
  v text := '';
  s text;
  sep text := E'\n' || '--' || '@@' || '--' || E'\n';
begin
  if not exists (
    select 1 from public.factory_memberships fm
     where fm.user_id = auth.uid() and fm.active and fm.role = 'owner'
  ) then
    raise exception 'not allowed';
  end if;

  v := v || sep || '-- masna3i full schema export ' || now() || sep;

  -- enum types (must come before tables)
  select string_agg(format('create type public.%I as enum (%s);', typname, labels), sep order by typname) into s from (
    select t.typname, string_agg(quote_literal(e.enumlabel), ', ' order by e.enumsortorder) labels
    from pg_type t join pg_enum e on e.enumtypid = t.oid
    join pg_namespace n on n.oid = t.typnamespace
    where n.nspname = 'public'
    group by t.typname
  ) ty;
  v := v || sep || '-- TYPES' || E'\n' || coalesce(s, '') || sep;

  -- tables
  select string_agg(format('create table public.%I (%s);', relname, cols), sep order by relname) into s from (
    select cl.relname,
           string_agg(format('%I %s%s%s', a.attname, format_type(a.atttypid, a.atttypmod),
             case when a.attnotnull then ' not null' else '' end,
             case when a.attgenerated = 's' then ' generated always as (' || pg_get_expr(d.adbin, d.adrelid) || ') stored'
                  when a.atthasdef then ' default ' || pg_get_expr(d.adbin, d.adrelid) else '' end), ', ' order by a.attnum) cols
    from pg_class cl join pg_namespace n on n.oid = cl.relnamespace
    join pg_attribute a on a.attrelid = cl.oid and a.attnum > 0 and not a.attisdropped
    left join pg_attrdef d on d.adrelid = cl.oid and d.adnum = a.attnum
    where n.nspname = 'public' and cl.relkind = 'r'
    group by cl.relname
  ) t;
  v := v || sep || '-- TABLES' || E'\n' || coalesce(s, '') || sep;

  -- constraints
  select string_agg(format('alter table public.%I add constraint %I %s;', conrelid::regclass::text, conname, pg_get_constraintdef(oid)), sep order by conrelid::regclass::text, conname)
    into s from pg_constraint where connamespace = 'public'::regnamespace;
  v := v || sep || '-- CONSTRAINTS' || E'\n' || coalesce(s, '') || sep;

  -- indexes (excluding those backing constraints)
  select string_agg(pg_get_indexdef(i.indexrelid) || ';', sep order by cl.relname, cl2.relname) into s
    from pg_index i
    join pg_class cl on cl.oid = i.indrelid
    join pg_class cl2 on cl2.oid = i.indexrelid
    join pg_namespace n on n.oid = cl.relnamespace
   where n.nspname = 'public'
     and not exists (select 1 from pg_constraint k where k.conindid = i.indexrelid);
  v := v || sep || '-- INDEXES' || E'\n' || coalesce(s, '') || sep;

  -- functions (public + private)
  select string_agg(pg_get_functiondef(p.oid), sep order by n.nspname, p.proname) into s
    from pg_proc p join pg_namespace n on n.oid = p.pronamespace
   where n.nspname in ('public', 'private');
  v := v || sep || '-- FUNCTIONS' || E'\n' || coalesce(s, '') || sep;

  -- views (definition + reloptions such as security_invoker)
  select string_agg(
           format('create or replace view public.%I as %s', cl.relname, pg_get_viewdef(cl.oid, true))
           || case when cl.reloptions is null then '' else E'\n' || format('alter view public.%I set (%s);', cl.relname, array_to_string(cl.reloptions, ', ')) end || ';',
           sep order by cl.relname) into s
    from pg_class cl join pg_namespace n on n.oid = cl.relnamespace
   where n.nspname = 'public' and cl.relkind = 'v';
  v := v || sep || '-- VIEWS' || E'\n' || coalesce(s, '') || sep;

  -- triggers
  select string_agg(pg_get_triggerdef(t.oid) || ';', sep order by cl.relname, t.tgname) into s
    from pg_trigger t join pg_class cl on cl.oid = t.tgrelid join pg_namespace n on n.oid = cl.relnamespace
   where n.nspname = 'public' and not t.tgisinternal;
  v := v || sep || '-- TRIGGERS' || E'\n' || coalesce(s, '') || sep;

  -- RLS enable
  select string_agg(format('alter table public.%I enable row level security;', cl.relname), sep order by cl.relname) into s
    from pg_class cl join pg_namespace n on n.oid = cl.relnamespace
   where n.nspname = 'public' and cl.relkind = 'r' and cl.relrowsecurity;
  v := v || sep || '-- RLS' || E'\n' || coalesce(s, '') || sep;

  -- policies
  select string_agg(format('create policy %I on public.%I as %s for %s to %s%s%s;', policyname, tablename, permissive, cmd,
             array_to_string(roles, ','),
             case when qual is null then '' else ' using (' || qual || ')' end,
             case when with_check is null then '' else ' with check (' || with_check || ')' end),
           sep order by tablename, policyname) into s
    from pg_policies where schemaname = 'public';
  v := v || sep || '-- POLICIES' || E'\n' || coalesce(s, '') || sep;

  -- grants on tables/views
  select string_agg(g, sep order by g) into s from (
    select format('grant %s on public.%I to %s;', privilege_type, table_name, grantee) g
      from information_schema.role_table_grants
     where table_schema = 'public' and grantee in ('authenticated', 'anon', 'service_role')
    union all
    select format('grant %s on function %s to %s;', pr.privilege_type, p.oid::regprocedure, pr.grantee::regrole) g
      from pg_proc p join pg_namespace n on n.oid = p.pronamespace, aclexplode(p.proacl) pr
     where n.nspname in ('public', 'private') and pr.grantee::regrole::text in ('authenticated', 'anon', 'service_role')
  ) x;
  v := v || sep || '-- GRANTS' || E'\n' || coalesce(s, '') || E'\n';

  return v;
end;
$function$
;
CREATE OR REPLACE FUNCTION public.handle_new_user()
 RETURNS trigger
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
begin
  insert into public.profiles(id, full_name, phone)
  values (new.id, new.raw_user_meta_data->>'full_name', new.raw_user_meta_data->>'phone')
  on conflict (id) do nothing;
  return new;
end;
$function$
;
CREATE OR REPLACE FUNCTION private.is_factory_member(p_factory_id uuid)
 RETURNS boolean
 LANGUAGE sql
 STABLE SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
  select exists (
    select 1 from public.factory_memberships fm
    where fm.factory_id = p_factory_id
      and fm.user_id = (select auth.uid())
      and fm.active = true
  );
$function$
;
CREATE OR REPLACE FUNCTION private.is_factory_role(p_factory_id uuid, p_roles app_role[])
 RETURNS boolean
 LANGUAGE sql
 STABLE SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
  select exists (
    select 1 from public.factory_memberships fm
    where fm.factory_id = p_factory_id
      and fm.user_id = (select auth.uid())
      and fm.active = true
      and fm.role = any(p_roles)
  );
$function$
;
CREATE OR REPLACE FUNCTION public.post_clearance_sale_and_invoice_v2(p_invoice_number text, p_sale_date date, p_items jsonb, p_customer_id uuid DEFAULT NULL::uuid, p_external_customer_name text DEFAULT NULL::text, p_notes text DEFAULT NULL::text)
 RETURNS jsonb
 LANGUAGE plpgsql
 SET search_path TO 'public'
AS $function$
declare
  v_result jsonb;
  v_sale_id uuid;
  v_external_name text;
begin
  v_external_name := nullif(trim(p_external_customer_name), '');

  if p_customer_id is not null and v_external_name is not null then
    raise exception 'choose a registered customer or an external customer, not both';
  end if;

  v_result := private.clearance_sale_and_invoice_core(
    p_invoice_number,
    p_sale_date,
    p_items,
    p_customer_id,
    p_notes
  );

  v_sale_id := (v_result->>'sale_id')::uuid;

  if v_external_name is not null then
    update public.sales
    set external_customer_name = v_external_name
    where id = v_sale_id;
  end if;

  return v_result;
end;
$function$
;
CREATE OR REPLACE FUNCTION public.post_clearance_sale_and_invoice_v3(p_invoice_number text, p_sale_date date, p_items jsonb, p_customer_id uuid DEFAULT NULL::uuid, p_external_customer_name text DEFAULT NULL::text, p_notes text DEFAULT NULL::text, p_agreed_total numeric DEFAULT NULL::numeric)
 RETURNS jsonb
 LANGUAGE plpgsql
 SET search_path TO 'public'
AS $function$
declare
  v_res jsonb;
  v_sale_id uuid;
  v_invoice_id uuid;
  v_items jsonb;
  v_item jsonb;
  v_i int;
  v_n int;
  v_model uuid;
  v_qty int;
  v_left int;
  v_take int;
  v_lot record;
  v_line_cost numeric;
  v_cost_total numeric := 0;
  v_qty_total int := 0;
  v_costs numeric[] := '{}';
  v_shares numeric[] := '{}';
  v_remaining numeric;
  v_share numeric;
  v_price numeric;
  v_ext text;
  v_dist jsonb := '[]'::jsonb;
begin
  v_ext := nullif(btrim(coalesce(p_external_customer_name,'')), '');
  if p_customer_id is not null and v_ext is not null then
    raise exception 'اختار عميل مسجل أو عميل خارجي، مش الاتنين';
  end if;

  if p_agreed_total is null then
    v_res := private.clearance_sale_and_invoice_core(p_invoice_number, p_sale_date, p_items, p_customer_id, p_notes);
    v_sale_id := (v_res->>'sale_id')::uuid;
    if v_ext is not null then
      perform set_config('masna3i.doc_write', 'on', true);
      update public.sales set external_customer_name = v_ext where id = v_sale_id;
      perform set_config('masna3i.doc_write', 'off', true);
    end if;
    return v_res || jsonb_build_object('agreed_total', null);
  end if;

  if p_agreed_total < 0 then
    raise exception 'الإجمالي المتفق عليه مينفعش يكون بالسالب';
  end if;
  if p_items is null or jsonb_array_length(p_items) = 0 then
    raise exception 'بيع التصفية لازم يكون فيه بند واحد على الأقل';
  end if;
  v_n := jsonb_array_length(p_items);

  -- تكلفة كل بند من الدفعات الأصلية بنفس ترتيب الدالة الأساسية
  for v_i in 0 .. v_n - 1 loop
    v_item := p_items->v_i;
    v_model := nullif(btrim(coalesce(v_item->>'model_id','')), '')::uuid;
    v_qty := nullif(v_item->>'quantity','')::int;
    if v_model is null then raise exception 'كل بند لازم يكون له موديل'; end if;
    if v_qty is null or v_qty <= 0 then raise exception 'كمية كل بند لازم تكون أكبر من صفر'; end if;
    v_left := v_qty;
    v_line_cost := 0;
    for v_lot in
      select id, remaining_pieces, unit_cost_snapshot
      from public.ready_lots
      where model_id = v_model and remaining_pieces > 0
      order by created_at, id
    loop
      exit when v_left <= 0;
      v_take := least(v_left, v_lot.remaining_pieces);
      v_line_cost := v_line_cost + v_take * coalesce(v_lot.unit_cost_snapshot, 0);
      v_left := v_left - v_take;
    end loop;
    if v_left > 0 then raise exception 'المخزون الجاهز مش كافي للموديل المطلوب'; end if;
    v_costs := v_costs || v_line_cost;
    v_cost_total := v_cost_total + v_line_cost;
    v_qty_total := v_qty_total + v_qty;
  end loop;

  -- التوزيع بنسبة التكلفة، والبند الأخير يظبط الكسر
  v_remaining := p_agreed_total;
  for v_i in 1 .. v_n loop
    if v_i = v_n then
      v_share := v_remaining;
    elsif v_cost_total > 0 then
      v_share := round(p_agreed_total * v_costs[v_i] / v_cost_total, 2);
    else
      v_share := round(p_agreed_total * ((p_items->(v_i-1)->>'quantity')::numeric) / v_qty_total, 2);
    end if;
    if v_share < 0 then raise exception 'الإجمالي المتفق عليه صغير جدًا على عدد البنود'; end if;
    v_shares := v_shares || v_share;
    v_remaining := v_remaining - v_share;
  end loop;

  -- سعر القطعة لكل بند بعد التوزيع
  v_items := '[]'::jsonb;
  for v_i in 1 .. v_n loop
    v_item := p_items->(v_i-1);
    v_qty := (v_item->>'quantity')::int;
    v_price := round(v_shares[v_i] / v_qty, 2);
    v_items := v_items || jsonb_build_object(
      'model_id', v_item->>'model_id',
      'quantity', v_qty,
      'unit_price', v_price
    );
    v_dist := v_dist || jsonb_build_object(
      'model_id', v_item->>'model_id',
      'quantity', v_qty,
      'cost', round(v_costs[v_i], 2),
      'share', v_shares[v_i],
      'unit_price', v_price
    );
  end loop;

  v_res := private.clearance_sale_and_invoice_core(p_invoice_number, p_sale_date, v_items, p_customer_id, p_notes);
  v_sale_id := (v_res->>'sale_id')::uuid;
  v_invoice_id := (v_res->>'invoice_id')::uuid;

  perform set_config('masna3i.doc_write', 'on', true);
  if v_ext is not null then
    update public.sales set external_customer_name = v_ext where id = v_sale_id;
  end if;
  update public.invoices set agreed_total = p_agreed_total where id = v_invoice_id;
  for v_i in 1 .. v_n loop
    update public.invoice_lines
    set agreed_line_total = v_shares[v_i]
    where invoice_id = v_invoice_id
      and model_id = (v_items->(v_i-1)->>'model_id')::uuid
      and quantity = (v_items->(v_i-1)->>'quantity')::int
      and unit_price = (v_items->(v_i-1)->>'unit_price')::numeric;
  end loop;
  perform set_config('masna3i.doc_write', 'off', true);

  return v_res || jsonb_build_object(
    'agreed_total', p_agreed_total,
    'total_cost', round(v_cost_total, 2),
    'distribution', v_dist
  );
end;
$function$
;
CREATE OR REPLACE FUNCTION public.post_collection(p_invoice_number text, p_amount numeric, p_collection_date date, p_account_id uuid, p_reference text DEFAULT NULL::text, p_notes text DEFAULT NULL::text)
 RETURNS uuid
 LANGUAGE plpgsql
 SET search_path TO 'public'
AS $function$
declare
  v_invoice_id uuid;
  v_outstanding numeric(16,2);
  v_collection_id uuid;
begin
  if nullif(trim(p_invoice_number),'') is null then
    raise exception 'invoice number is required';
  end if;
  if p_amount is null or p_amount <= 0 then
    raise exception 'collection amount must be greater than zero';
  end if;
  if p_collection_date is null then
    raise exception 'collection date is required';
  end if;
  if not exists(select 1 from public.money_accounts where id=p_account_id and active=true) then
    raise exception 'active cash/bank account is required';
  end if;

  select id into v_invoice_id
  from public.invoices
  where invoice_number=trim(p_invoice_number)
  for update;

  if not found then
    raise exception 'invoice not found';
  end if;

  select outstanding_total into v_outstanding
  from public.v_invoice_balances
  where invoice_id=v_invoice_id;

  if p_amount > v_outstanding then
    raise exception 'collection exceeds outstanding amount; outstanding is %', v_outstanding;
  end if;

  insert into public.collections(collection_date,account_id,amount,reference,notes)
  values(p_collection_date,p_account_id,p_amount,p_reference,p_notes)
  returning id into v_collection_id;

  insert into public.collection_allocations(collection_id,invoice_id,amount)
  values(v_collection_id,v_invoice_id,p_amount);

  insert into public.money_movements(account_id,direction,amount,source_type,source_id,movement_date,reference,notes)
  values(p_account_id,'in',p_amount,'collection',v_collection_id,p_collection_date,p_invoice_number,p_notes);

  return v_collection_id;
end;
$function$
;
CREATE OR REPLACE FUNCTION public.post_collection_reversal(p_collection_id uuid, p_document_number text, p_reason text, p_reversal_date date DEFAULT NULL::date)
 RETURNS uuid
 LANGUAGE plpgsql
 SET search_path TO 'public'
AS $function$
declare
  v_col record;
  v_mov record;
  v_id uuid;
  v_reason text;
  v_date date;
begin
  v_reason := nullif(btrim(coalesce(p_reason, '')), '');
  if v_reason is null or length(v_reason) < 3 then
    raise exception 'سبب الإلغاء مطلوب (٣ حروف على الأقل)';
  end if;
  if nullif(btrim(coalesce(p_document_number, '')), '') is null then
    raise exception 'رقم مستند الإلغاء مطلوب';
  end if;
  v_date := coalesce(p_reversal_date, current_date);

  select * into v_col from public.collections where id = p_collection_id for update;
  if not found then raise exception 'التحصيل غير موجود'; end if;
  if v_col.reversal_of_id is not null then
    raise exception 'ده مستند إلغاء، مينفعش يتلغي';
  end if;
  if exists (select 1 from public.collections where reversal_of_id = p_collection_id) then
    raise exception 'التحصيل ده اتلغى قبل كده';
  end if;

  insert into public.collections(
    account_id, customer_id, collection_date, amount, reference, notes, reversal_of_id
  ) values (
    v_col.account_id, v_col.customer_id, v_date, -v_col.amount, btrim(p_document_number), v_reason, p_collection_id
  ) returning id into v_id;

  insert into public.collection_allocations(collection_id, invoice_id, amount)
  select v_id, invoice_id, -amount
  from public.collection_allocations
  where collection_id = p_collection_id;

  select * into v_mov from public.money_movements
  where source_type = 'collection' and source_id = p_collection_id
  order by created_at limit 1;

  if v_mov.id is not null then
    if v_mov.direction::text = 'in' then
      insert into public.money_movements(account_id, direction, amount, source_type, source_id, movement_date, reference, notes)
      values (v_mov.account_id, 'out', v_mov.amount, 'collection', v_id, v_date, btrim(p_document_number), v_reason);
    else
      insert into public.money_movements(account_id, direction, amount, source_type, source_id, movement_date, reference, notes)
      values (v_mov.account_id, 'in', v_mov.amount, 'collection', v_id, v_date, btrim(p_document_number), v_reason);
    end if;
  end if;

  return v_id;
end;
$function$
;
CREATE OR REPLACE FUNCTION public.post_customer_collection(p_customer_id uuid, p_amount numeric, p_collection_date date, p_account_id uuid, p_allocations jsonb, p_reference text DEFAULT NULL::text, p_notes text DEFAULT NULL::text)
 RETURNS uuid
 LANGUAGE plpgsql
 SET search_path TO 'public'
AS $function$
declare
  v_factory_id uuid;
  v_collection_id uuid;
  v_item jsonb;
  v_invoice_id uuid;
  v_alloc_amount numeric(16,2);
  v_alloc_total numeric(16,2) := 0;
  v_outstanding numeric(16,2);
  v_invoice_customer uuid;
  v_seen_invoice uuid;
begin
  v_factory_id := private.current_factory_id();
  if v_factory_id is null then
    raise exception 'active factory is required';
  end if;

  if p_customer_id is null then
    raise exception 'customer is required';
  end if;
  if not exists (
    select 1
    from public.customers c
    where c.id = p_customer_id
      and c.factory_id = v_factory_id
  ) then
    raise exception 'customer not found in current factory';
  end if;

  if p_amount is null or p_amount <= 0 then
    raise exception 'collection amount must be greater than zero';
  end if;
  if p_collection_date is null then
    raise exception 'collection date is required';
  end if;
  if p_account_id is null then
    raise exception 'cash/bank account is required';
  end if;
  if not exists (
    select 1
    from public.money_accounts ma
    where ma.id = p_account_id
      and ma.factory_id = v_factory_id
      and ma.active = true
  ) then
    raise exception 'active cash/bank account is required';
  end if;

  if p_allocations is null or jsonb_typeof(p_allocations) <> 'array'
     or jsonb_array_length(p_allocations) = 0 then
    raise exception 'collection must contain at least one invoice allocation';
  end if;

  for v_item in select value from jsonb_array_elements(p_allocations)
  loop
    v_invoice_id := nullif(v_item->>'invoice_id', '')::uuid;
    v_alloc_amount := (v_item->>'amount')::numeric;

    if v_invoice_id is null or v_alloc_amount is null or v_alloc_amount <= 0 then
      raise exception 'each allocation needs invoice_id and positive amount';
    end if;

    if exists (
      select 1
      from jsonb_array_elements(p_allocations) x
      where nullif(x->>'invoice_id', '')::uuid = v_invoice_id
      group by nullif(x->>'invoice_id', '')::uuid
      having count(*) > 1
    ) then
      raise exception 'duplicate invoice allocation is not allowed';
    end if;

    select i.id, s.customer_id
      into v_invoice_id, v_invoice_customer
    from public.invoices i
    join public.sales s on s.id = i.sale_id
    where i.id = v_invoice_id
      and i.factory_id = v_factory_id
      and s.factory_id = v_factory_id
    for update;

    if not found then
      raise exception 'invoice not found in current factory';
    end if;

    if v_invoice_customer <> p_customer_id then
      raise exception 'invoice belongs to another customer';
    end if;

    select vb.outstanding_total
      into v_outstanding
    from public.v_invoice_balances vb
    where vb.invoice_id = v_invoice_id;

    v_outstanding := coalesce(v_outstanding, 0);

    if v_alloc_amount > v_outstanding then
      raise exception 'collection exceeds invoice outstanding amount';
    end if;

    v_alloc_total := v_alloc_total + v_alloc_amount;
  end loop;

  if round(v_alloc_total, 2) <> round(p_amount, 2) then
    raise exception 'allocation total must equal collection amount';
  end if;

  insert into public.collections(
    collection_date, account_id, amount, reference, notes, factory_id
  )
  values(
    p_collection_date, p_account_id, p_amount, p_reference, p_notes, v_factory_id
  )
  returning id into v_collection_id;

  for v_item in select value from jsonb_array_elements(p_allocations)
  loop
    insert into public.collection_allocations(
      collection_id, invoice_id, amount, factory_id
    )
    values(
      v_collection_id,
      nullif(v_item->>'invoice_id', '')::uuid,
      (v_item->>'amount')::numeric,
      v_factory_id
    );
  end loop;

  insert into public.money_movements(
    account_id, direction, amount, source_type, source_id,
    movement_date, reference, notes, factory_id
  )
  values(
    p_account_id, 'in', p_amount, 'collection', v_collection_id,
    p_collection_date, p_reference, p_notes, v_factory_id
  );

  return v_collection_id;
end;
$function$
;
CREATE OR REPLACE FUNCTION public.post_customer_collection_account(p_customer_id uuid, p_amount numeric, p_collection_date date, p_account_id uuid, p_reference text DEFAULT NULL::text, p_notes text DEFAULT NULL::text)
 RETURNS uuid
 LANGUAGE plpgsql
 SET search_path TO 'public'
AS $function$
declare
  v_factory_id uuid;
  v_collection_id uuid;
  v_balance numeric(16,2);
  v_remaining numeric(16,2);
  v_take numeric(16,2);
  v_inv record;
begin
  v_factory_id := private.current_factory_id();
  if v_factory_id is null then raise exception 'active factory is required'; end if;
  if p_customer_id is null then raise exception 'customer is required'; end if;
  if p_amount is null or p_amount <= 0 then raise exception 'collection amount must be greater than zero'; end if;
  if p_collection_date is null then raise exception 'collection date is required'; end if;
  if p_account_id is null then raise exception 'cash/bank account is required'; end if;

  perform 1 from public.customers where id = p_customer_id and factory_id = v_factory_id for update;
  if not found then raise exception 'customer not found in current factory'; end if;

  if not exists (
    select 1 from public.money_accounts
    where id = p_account_id and factory_id = v_factory_id and active = true
  ) then
    raise exception 'active cash/bank account is required';
  end if;

  select coalesce(amount_due,0) into v_balance from public.v_customer_account_balances where customer_id = p_customer_id;
  v_balance := coalesce(v_balance,0);
  if p_amount > v_balance then
    raise exception 'collection exceeds customer account balance; balance is %', v_balance;
  end if;

  insert into public.collections(
    customer_id, collection_date, account_id, amount, reference, notes, factory_id
  ) values(
    p_customer_id, p_collection_date, p_account_id, round(p_amount,2),
    nullif(trim(p_reference), ''), nullif(trim(p_notes), ''), v_factory_id
  ) returning id into v_collection_id;

  insert into public.money_movements(
    account_id, direction, amount, source_type, source_id, movement_date, reference, notes, factory_id
  ) values(
    p_account_id, 'in', round(p_amount,2), 'collection', v_collection_id, p_collection_date,
    nullif(trim(p_reference), ''), nullif(trim(p_notes), ''), v_factory_id
  );

  -- توزيع تلقائي: أقدم فاتورة غير مدفوعة الأول، ولو نفس اليوم بالرقم
  v_remaining := round(p_amount, 2);
  for v_inv in
    select invoice_id, outstanding_total
    from public.v_invoice_balances
    where customer_id = p_customer_id
      and outstanding_total > 0
    order by invoice_date, invoice_number, invoice_id
  loop
    exit when v_remaining <= 0;
    v_take := least(v_remaining, v_inv.outstanding_total);
    if v_take > 0 then
      insert into public.collection_allocations(collection_id, invoice_id, amount, factory_id)
      values (v_collection_id, v_inv.invoice_id, v_take, v_factory_id);
      v_remaining := v_remaining - v_take;
    end if;
  end loop;
  -- أي باقي (مش ممكن دلوقتي لأن التحصيل أكبر من الرصيد بيترفض) بيفضل رصيد للعميل

  return v_collection_id;
end;
$function$
;
CREATE OR REPLACE FUNCTION public.post_cutting(p_model_id uuid, p_cutting_date date, p_actual_pieces integer, p_inputs jsonb, p_document_number text DEFAULT (gen_random_uuid())::text, p_notes text DEFAULT NULL::text)
 RETURNS uuid
 LANGUAGE plpgsql
 SET search_path TO 'public'
AS $function$
declare
  v_cutting_id uuid;
  v_input_id uuid;
  v_movement_id uuid;
  v_material_id uuid;
  v_needed numeric(14,3);
  v_take numeric(14,3);
  v_item jsonb;
  v_layer record;
  v_accessory record;
  v_variable_snapshot numeric(14,4) := 0;
  v_document_number text;
  v_existing_id uuid;
begin
  v_document_number := nullif(trim(p_document_number), '');
  if v_document_number is null then
    raise exception 'cutting document number is required';
  end if;

  select id into v_existing_id
  from public.cutting_operations
  where document_number = v_document_number;
  if v_existing_id is not null then
    raise exception 'cutting document number already exists: %', v_document_number using errcode = '23505';
  end if;

  if p_model_id is null then raise exception 'model is required'; end if;
  if p_cutting_date is null then raise exception 'cutting date is required'; end if;
  if p_actual_pieces is null or p_actual_pieces <= 0 then raise exception 'actual pieces must be greater than zero'; end if;
  if p_inputs is null or jsonb_array_length(p_inputs) = 0 then raise exception 'cutting must contain at least one fabric input'; end if;
  if not exists(select 1 from public.models where id = p_model_id) then raise exception 'model not found'; end if;

  select coalesce(sum(amount_per_piece), 0)
  into v_variable_snapshot
  from public.model_variable_costs
  where model_id = p_model_id;

  insert into public.cutting_operations(
    document_number, model_id, cutting_date, actual_pieces, status, notes, variable_cost_per_piece_snapshot
  )
  values (
    v_document_number, p_model_id, p_cutting_date, p_actual_pieces, 'posted', p_notes, v_variable_snapshot
  )
  returning id into v_cutting_id;

  for v_item in
    select jsonb_build_object('material_id', material_id, 'quantity', sum(quantity))
    from (
      select
        (value->>'material_id')::uuid as material_id,
        (value->>'quantity')::numeric(14,3) as quantity
      from jsonb_array_elements(p_inputs)
    ) s
    group by material_id
  loop
    v_material_id := (v_item->>'material_id')::uuid;
    v_needed := (v_item->>'quantity')::numeric;

    if v_material_id is null or v_needed is null or v_needed <= 0 then
      raise exception 'each cutting input needs a positive material_id and quantity';
    end if;

    if not exists (
      select 1
      from public.materials
      where id = v_material_id
        and kind = 'fabric'
    ) then
      raise exception 'cutting input must reference an existing fabric material: %', v_material_id;
    end if;

    insert into public.cutting_inputs(cutting_operation_id, material_id, actual_quantity)
    values (v_cutting_id, v_material_id, v_needed)
    returning id into v_input_id;

    for v_layer in
      select id, remaining_quantity, unit_cost
      from public.inventory_layers
      where material_id = v_material_id
        and remaining_quantity > 0
      order by received_at, id
      for update
    loop
      exit when v_needed <= 0;
      v_take := least(v_needed, v_layer.remaining_quantity);

      update public.inventory_layers
      set remaining_quantity = remaining_quantity - v_take
      where id = v_layer.id;

      insert into public.cutting_input_allocations(
        cutting_input_id, inventory_layer_id, quantity, unit_cost
      )
      values (v_input_id, v_layer.id, v_take, v_layer.unit_cost);

      insert into public.inventory_movements(
        movement_kind, material_id, quantity, unit_cost,
        cutting_operation_id, cutting_input_id, reference
      )
      values (
        'cutting_out', v_material_id, v_take, v_layer.unit_cost,
        v_cutting_id, v_input_id, 'CUTTING'
      )
      returning id into v_movement_id;

      v_needed := v_needed - v_take;
    end loop;

    if v_needed > 0 then
      raise exception 'insufficient fabric stock for material %, missing %', v_material_id, v_needed;
    end if;
  end loop;

  for v_accessory in
    select
      mm.material_id,
      mm.quantity_per_piece
    from public.model_materials mm
    join public.materials m on m.id = mm.material_id
    where mm.model_id = p_model_id
      and m.kind = 'accessory'
      and coalesce(mm.quantity_per_piece, 0) > 0
  loop
    v_needed := round(v_accessory.quantity_per_piece * p_actual_pieces, 3);

    for v_layer in
      select id, remaining_quantity, unit_cost
      from public.inventory_layers
      where material_id = v_accessory.material_id
        and remaining_quantity > 0
      order by received_at, id
      for update
    loop
      exit when v_needed <= 0;
      v_take := least(v_needed, v_layer.remaining_quantity);

      update public.inventory_layers
      set remaining_quantity = remaining_quantity - v_take
      where id = v_layer.id;

      insert into public.inventory_movements(
        movement_kind, material_id, quantity, unit_cost,
        cutting_operation_id, reference, reason
      )
      values (
        'cutting_out',
        v_accessory.material_id,
        v_take,
        v_layer.unit_cost,
        v_cutting_id,
        'ACCESSORY',
        'model recipe consumption'
      );

      v_needed := v_needed - v_take;
    end loop;

    if v_needed > 0 then
      raise exception 'insufficient accessory stock for material %, missing %', v_accessory.material_id, v_needed;
    end if;
  end loop;

  insert into public.wip_lots(cutting_operation_id, model_id, original_pieces, remaining_pieces)
  values (v_cutting_id, p_model_id, p_actual_pieces, p_actual_pieces);

  return v_cutting_id;
exception
  when unique_violation then
    raise exception 'cutting document number already exists: %', v_document_number using errcode = '23505';
end;
$function$
;
CREATE OR REPLACE FUNCTION public.post_expense(p_expense_number text, p_category_id uuid, p_expense_date date, p_amount numeric, p_cost_type expense_cost_type, p_account_id uuid, p_description text DEFAULT NULL::text, p_notes text DEFAULT NULL::text)
 RETURNS uuid
 LANGUAGE plpgsql
 SET search_path TO 'public'
AS $function$
declare
  v_expense_id uuid;
begin
  if nullif(trim(p_expense_number),'') is null then raise exception 'expense number is required'; end if;
  if p_category_id is null then raise exception 'expense category is required'; end if;
  if p_expense_date is null then raise exception 'expense date is required'; end if;
  if p_amount is null or p_amount <= 0 then raise exception 'expense amount must be greater than zero'; end if;
  if p_cost_type is null then raise exception 'expense cost type is required'; end if;
  if p_account_id is null then raise exception 'cash/bank account is required for posted expense'; end if;

  if not exists (select 1 from public.expense_categories where id = p_category_id and active) then
    raise exception 'expense category not found or inactive';
  end if;

  if not exists (select 1 from public.money_accounts where id = p_account_id and active) then
    raise exception 'cash/bank account not found or inactive';
  end if;

  insert into public.expenses(expense_number, category_id, expense_date, amount, cost_type, account_id, description, notes)
  values (trim(p_expense_number), p_category_id, p_expense_date, p_amount, p_cost_type, p_account_id, p_description, p_notes)
  returning id into v_expense_id;

  insert into public.money_movements(account_id, direction, amount, source_type, source_id, movement_date, reference, notes)
  values (p_account_id, 'out', p_amount, 'expense', v_expense_id, p_expense_date, p_expense_number, p_description);

  return v_expense_id;
exception
  when unique_violation then
    raise exception 'expense number already exists: %', p_expense_number;
end;
$function$
;
CREATE OR REPLACE FUNCTION public.post_expense_reversal(p_expense_id uuid, p_document_number text, p_reason text, p_reversal_date date DEFAULT NULL::date)
 RETURNS uuid
 LANGUAGE plpgsql
 SET search_path TO 'public'
AS $function$
declare
  v_exp record;
  v_mov record;
  v_id uuid;
  v_reason text;
  v_date date;
begin
  v_reason := nullif(btrim(coalesce(p_reason, '')), '');
  if v_reason is null or length(v_reason) < 3 then
    raise exception 'سبب الإلغاء مطلوب (٣ حروف على الأقل)';
  end if;
  if nullif(btrim(coalesce(p_document_number, '')), '') is null then
    raise exception 'رقم مستند الإلغاء مطلوب';
  end if;
  v_date := coalesce(p_reversal_date, current_date);

  select * into v_exp from public.expenses where id = p_expense_id for update;
  if not found then raise exception 'المصروف غير موجود'; end if;
  if v_exp.reversal_of_id is not null then
    raise exception 'ده مستند إلغاء، مينفعش يتلغي';
  end if;
  if exists (select 1 from public.expenses where reversal_of_id = p_expense_id) then
    raise exception 'المصروف ده اتلغى قبل كده';
  end if;

  insert into public.expenses(
    expense_number, category_id, expense_date, amount, cost_type, account_id, description, notes, reversal_of_id
  ) values (
    btrim(p_document_number), v_exp.category_id, v_date, -v_exp.amount, v_exp.cost_type, v_exp.account_id,
    'إلغاء مصروف ' || v_exp.expense_number, v_reason, p_expense_id
  ) returning id into v_id;

  select * into v_mov from public.money_movements
  where source_type = 'expense' and source_id = p_expense_id
  order by created_at limit 1;

  if v_mov.id is not null then
    if v_mov.direction::text = 'in' then
      insert into public.money_movements(account_id, direction, amount, source_type, source_id, movement_date, reference, notes)
      values (v_mov.account_id, 'out', v_mov.amount, 'expense', v_id, v_date, btrim(p_document_number), v_reason);
    else
      insert into public.money_movements(account_id, direction, amount, source_type, source_id, movement_date, reference, notes)
      values (v_mov.account_id, 'in', v_mov.amount, 'expense', v_id, v_date, btrim(p_document_number), v_reason);
    end if;
  end if;

  return v_id;
end;
$function$
;
CREATE OR REPLACE FUNCTION public.post_opening_balance(p_kind opening_balance_kind, p_effective_date date, p_account_id uuid DEFAULT NULL::uuid, p_customer_id uuid DEFAULT NULL::uuid, p_supplier_id uuid DEFAULT NULL::uuid, p_material_id uuid DEFAULT NULL::uuid, p_quantity numeric DEFAULT NULL::numeric, p_unit_cost numeric DEFAULT NULL::numeric, p_amount numeric DEFAULT NULL::numeric, p_notes text DEFAULT NULL::text, p_model_id uuid DEFAULT NULL::uuid)
 RETURNS uuid
 LANGUAGE plpgsql
 SET search_path TO 'public'
AS $function$
declare
  v_id uuid;
  v_movement_id uuid;
begin
  if p_kind is null then raise exception 'opening balance kind is required'; end if;
  if p_effective_date is null then raise exception 'effective date is required'; end if;

  if p_kind in ('cash','bank') then
    if not exists (select 1 from public.money_accounts where id=p_account_id and active) then
      raise exception 'active money account is required';
    end if;
    if p_amount is null or p_amount <= 0 then
      raise exception 'opening cash/bank amount must be greater than zero';
    end if;
    if exists (select 1 from public.opening_balances where kind=p_kind and account_id=p_account_id) then
      raise exception 'opening balance already exists for this account';
    end if;

  elsif p_kind='inventory' then
    if not exists(select 1 from public.materials where id=p_material_id) then
      raise exception 'material not found';
    end if;
    if p_quantity is null or p_quantity <= 0 then
      raise exception 'opening inventory quantity must be greater than zero';
    end if;
    if p_unit_cost is null or p_unit_cost < 0 then
      raise exception 'opening inventory unit cost must be zero or greater';
    end if;
    if exists(select 1 from public.opening_balances where kind='inventory' and material_id=p_material_id) then
      raise exception 'opening balance already exists for this material';
    end if;

  elsif p_kind='customer_receivable' then
    if not exists(select 1 from public.customers where id=p_customer_id) then
      raise exception 'customer not found';
    end if;
    if p_amount is null or p_amount <= 0 then
      raise exception 'opening receivable must be greater than zero';
    end if;
    if exists(select 1 from public.opening_balances where kind=p_kind and customer_id=p_customer_id) then
      raise exception 'opening customer balance already exists';
    end if;

  elsif p_kind='supplier_payable' then
    if not exists(select 1 from public.suppliers where id=p_supplier_id) then
      raise exception 'supplier not found';
    end if;
    if p_amount is null or p_amount <= 0 then
      raise exception 'opening payable must be greater than zero';
    end if;
    if exists(select 1 from public.opening_balances where kind=p_kind and supplier_id=p_supplier_id) then
      raise exception 'opening supplier balance already exists';
    end if;

  elsif p_kind='ready' then
    if not exists(select 1 from public.models where id=p_model_id) then
      raise exception 'model not found';
    end if;
    if p_quantity is null or p_quantity <= 0 then
      raise exception 'opening READY quantity must be greater than zero';
    end if;
    if p_quantity <> trunc(p_quantity) then
      raise exception 'opening READY quantity must be a whole number';
    end if;
    if p_unit_cost is null or p_unit_cost < 0 then
      raise exception 'opening READY unit cost must be zero or greater';
    end if;
    if exists(select 1 from public.opening_balances where kind='ready' and model_id=p_model_id) then
      raise exception 'opening READY balance already exists for this model';
    end if;

  elsif p_kind='wip' then
    if not exists(select 1 from public.models where id=p_model_id) then
      raise exception 'model not found';
    end if;
    if p_quantity is null or p_quantity <= 0 then
      raise exception 'opening WIP quantity must be greater than zero';
    end if;
    if p_quantity <> trunc(p_quantity) then
      raise exception 'opening WIP quantity must be a whole number';
    end if;
    if p_unit_cost is null or p_unit_cost < 0 then
      raise exception 'opening WIP unit cost must be zero or greater';
    end if;
    if exists(select 1 from public.opening_balances where kind='wip' and model_id=p_model_id) then
      raise exception 'opening WIP balance already exists for this model';
    end if;
  end if;

  insert into public.opening_balances(
    kind,effective_date,account_id,customer_id,supplier_id,material_id,model_id,quantity,unit_cost,amount,notes
  ) values (
    p_kind,p_effective_date,p_account_id,p_customer_id,p_supplier_id,p_material_id,p_model_id,p_quantity,p_unit_cost,p_amount,p_notes
  ) returning id into v_id;

  if p_kind in ('cash','bank') then
    insert into public.money_movements(
      account_id,direction,amount,source_type,source_id,movement_date,reference,notes
    ) values (
      p_account_id,'in',p_amount,'opening_balance',v_id,p_effective_date,'OPENING',p_notes
    );

  elsif p_kind='inventory' then
    insert into public.inventory_movements(
      movement_kind,material_id,quantity,unit_cost,reference,reason
    ) values (
      'opening_in',p_material_id,p_quantity,p_unit_cost,'OPENING','opening balance'
    ) returning id into v_movement_id;
    insert into public.inventory_layers(
      material_id,source_movement_id,received_at,original_quantity,remaining_quantity,unit_cost,source_opening_balance_id
    ) values (
      p_material_id,v_movement_id,p_effective_date,p_quantity,p_quantity,p_unit_cost,v_id
    );

  elsif p_kind='ready' then
    insert into public.ready_lots(
      source_wip_lot_id,source_return_line_id,source_opening_balance_id,
      model_id,original_pieces,remaining_pieces,unit_cost_snapshot
    ) values (
      null,null,v_id,p_model_id,p_quantity::integer,p_quantity::integer,p_unit_cost
    );

  elsif p_kind='wip' then
    insert into public.wip_lots(
      cutting_operation_id,source_opening_balance_id,
      model_id,original_pieces,remaining_pieces,unit_cost_snapshot
    ) values (
      null,v_id,p_model_id,p_quantity::integer,p_quantity::integer,p_unit_cost
    );
  end if;

  return v_id;
end;
$function$
;
CREATE OR REPLACE FUNCTION public.post_purchase(p_invoice_number text, p_supplier_id uuid, p_purchase_date date, p_lines jsonb, p_notes text DEFAULT NULL::text)
 RETURNS uuid
 LANGUAGE plpgsql
 SET search_path TO 'public'
AS $function$
declare
  v_invoice_id uuid;
  v_line_id uuid;
  v_movement_id uuid;
  v_material_id uuid;
  v_color text;
  v_qty numeric(14,3);
  v_unit_price numeric(14,2);
  v_item jsonb;
begin
  if nullif(trim(p_invoice_number), '') is null then
    raise exception 'purchase invoice number is required';
  end if;
  if p_supplier_id is null then
    raise exception 'supplier is required';
  end if;
  if p_purchase_date is null then
    raise exception 'purchase date is required';
  end if;
  if p_lines is null or jsonb_array_length(p_lines) = 0 then
    raise exception 'purchase must contain at least one line';
  end if;

  insert into public.purchase_invoices(invoice_number, supplier_id, purchase_date, notes)
  values (trim(p_invoice_number), p_supplier_id, p_purchase_date, p_notes)
  returning id into v_invoice_id;

  for v_item in select value from jsonb_array_elements(p_lines)
  loop
    v_material_id := (v_item->>'material_id')::uuid;
    v_color := nullif(v_item->>'color','');
    v_qty := (v_item->>'quantity')::numeric;
    v_unit_price := (v_item->>'unit_price')::numeric;

    if v_material_id is null then
      raise exception 'purchase line material_id is required';
    end if;
    if v_qty is null or v_qty <= 0 then
      raise exception 'purchase line quantity must be greater than zero';
    end if;
    if v_unit_price is null or v_unit_price < 0 then
      raise exception 'purchase line unit_price must be zero or greater';
    end if;

    insert into public.purchase_lines(
      purchase_invoice_id, material_id, color, quantity, unit_price
    )
    values (
      v_invoice_id, v_material_id, v_color, v_qty, v_unit_price
    )
    returning id into v_line_id;

    insert into public.inventory_movements(
      movement_kind, material_id, quantity, unit_cost, purchase_line_id, reference
    )
    values (
      'purchase_in', v_material_id, v_qty, v_unit_price, v_line_id, p_invoice_number
    )
    returning id into v_movement_id;

    insert into public.inventory_layers(
      material_id, source_purchase_line_id, source_movement_id,
      original_quantity, remaining_quantity, unit_cost
    )
    values (
      v_material_id, v_line_id, v_movement_id,
      v_qty, v_qty, v_unit_price
    );
  end loop;

  return v_invoice_id;
exception
  when unique_violation then
    raise exception 'purchase invoice number already exists: %', p_invoice_number;
end;
$function$
;
CREATE OR REPLACE FUNCTION public.post_purchase_discount_return(p_document_number text, p_supplier_id uuid, p_return_date date, p_lines jsonb, p_reason text)
 RETURNS jsonb
 LANGUAGE plpgsql
 SET search_path TO 'public'
AS $function$
declare
  v_return_id uuid;
  v_line_id uuid;
  v_item jsonb;
  v_purchase_line_id uuid;
  v_qty numeric(14,3);
  v_supplier_id uuid;
  v_factory_id uuid;
  v_material_id uuid;
  v_purchase_qty numeric(14,3);
  v_original_price numeric(14,4);
  v_existing_returned numeric(14,3);
  v_available numeric(14,3);
  v_remaining numeric(14,3);
  v_take numeric(14,3);
  v_layer record;
  v_cost_total numeric(18,6) := 0;
  v_weighted numeric(14,4);
  v_total numeric(16,2) := 0;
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
  if p_supplier_id is null then raise exception 'المورد مطلوب'; end if;
  if p_return_date is null then raise exception 'تاريخ الخصم مطلوب'; end if;
  if p_lines is null or jsonb_array_length(p_lines) = 0 then
    raise exception 'الخصم لازم يكون فيه بند واحد على الأقل';
  end if;

  select s.factory_id into v_factory_id from public.suppliers s where s.id = p_supplier_id for update;
  if not found then raise exception 'المورد غير موجود'; end if;

  insert into public.supplier_returns(return_number, supplier_id, return_date, approved_total, notes, factory_id)
  values (btrim(p_document_number), p_supplier_id, p_return_date, 0, v_reason, v_factory_id)
  returning id into v_return_id;

  for v_item in select value from jsonb_array_elements(p_lines)
  loop
    v_purchase_line_id := nullif(btrim(coalesce(v_item->>'purchase_line_id', '')), '')::uuid;
    v_qty := nullif(v_item->>'quantity', '')::numeric;
    if v_purchase_line_id is null then raise exception 'اختر بند الشراء اللي هيرجع'; end if;
    if v_qty is null or v_qty <= 0 then raise exception 'الكمية الراجعة لازم تكون أكبر من صفر'; end if;

    select pi.supplier_id, pi.factory_id, pl.material_id, pl.quantity, pl.unit_price
      into v_supplier_id, v_factory_id, v_material_id, v_purchase_qty, v_original_price
    from public.purchase_lines pl
    join public.purchase_invoices pi on pi.id = pl.purchase_invoice_id
    where pl.id = v_purchase_line_id
    for update of pl, pi;

    if not found then raise exception 'بند الشراء غير موجود'; end if;
    if v_supplier_id <> p_supplier_id then raise exception 'بند الشراء تابع لمورد تاني'; end if;

    select coalesce(sum(srl.quantity), 0) into v_existing_returned
    from public.supplier_return_lines srl
    join public.supplier_returns sr on sr.id = srl.supplier_return_id
    where srl.purchase_line_id = v_purchase_line_id and sr.supplier_id = p_supplier_id;

    if v_qty > (v_purchase_qty - v_existing_returned) then
      raise exception 'الكمية الراجعة % أكبر من الباقي من بند الشراء: متشترى % ورجع %', v_qty, v_purchase_qty, v_existing_returned;
    end if;

    select coalesce(sum(il.remaining_quantity), 0) into v_available
    from public.inventory_layers il
    where il.source_purchase_line_id = v_purchase_line_id and il.factory_id = v_factory_id;

    if v_qty > v_available then
      raise exception 'الكمية الراجعة % أكبر من المتاح فعليًا من بند الشراء ده (% في المخزن)', v_qty, v_available;
    end if;

    insert into public.supplier_return_lines(
      supplier_return_id, purchase_line_id, quantity, original_unit_price, approved_unit_price, factory_id
    ) values (
      v_return_id, v_purchase_line_id, v_qty, v_original_price, v_original_price, v_factory_id
    ) returning id into v_line_id;

    v_remaining := v_qty;
    v_cost_total := 0;

    for v_layer in
      select id, remaining_quantity, unit_cost
      from public.inventory_layers
      where source_purchase_line_id = v_purchase_line_id
        and factory_id = v_factory_id
        and remaining_quantity > 0
      order by received_at, id
      for update
    loop
      exit when v_remaining <= 0;
      v_take := least(v_remaining, v_layer.remaining_quantity);
      update public.inventory_layers
      set remaining_quantity = remaining_quantity - v_take
      where id = v_layer.id;
      v_cost_total := v_cost_total + (v_take * coalesce(v_layer.unit_cost, 0));
      v_remaining := v_remaining - v_take;
    end loop;

    if v_remaining > 0 then raise exception 'المخزون اتغير أثناء التسجيل، جرّب تاني'; end if;

    v_weighted := round(v_cost_total / nullif(v_qty, 0), 4);

    insert into public.inventory_movements(
      movement_kind, material_id, quantity, unit_cost, purchase_line_id, reference, reason, supplier_return_line_id, factory_id
    ) values (
      'supplier_return_out', v_material_id, v_qty, v_weighted, v_purchase_line_id, btrim(p_document_number), v_reason, v_line_id, v_factory_id
    );

    v_total := v_total + round(v_qty * v_original_price, 2);

    v_lines_out := v_lines_out || jsonb_build_object(
      'supplier_return_line_id', v_line_id,
      'purchase_line_id', v_purchase_line_id,
      'quantity', v_qty,
      'unit_price', v_original_price,
      'unit_cost', v_weighted
    );
  end loop;

  update public.supplier_returns set approved_total = v_total where id = v_return_id;

  return jsonb_build_object(
    'supplier_return_id', v_return_id,
    'document_number', btrim(p_document_number),
    'total', v_total,
    'lines', v_lines_out
  );
exception
  when unique_violation then
    raise exception 'رقم المستند % مستخدم قبل كده', p_document_number;
end;
$function$
;
CREATE OR REPLACE FUNCTION public.post_ready_transfer(p_from_model_id uuid, p_to_model_id uuid, p_pieces integer, p_document_number text, p_reason text, p_transfer_date date DEFAULT NULL::date)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
declare
  v_fid uuid; v_from_fid uuid; v_to_fid uuid;
  v_needed integer; v_take integer; v_lot record;
  v_total_cost numeric := 0; v_total_pieces integer := 0; v_unit_cost numeric(14,4);
  v_new_lot uuid; v_doc text; v_reason text; v_id uuid; v_date date;
begin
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
$function$
;
CREATE OR REPLACE FUNCTION public.post_return(p_return_number text, p_sale_id uuid, p_return_date date, p_lines jsonb, p_notes text DEFAULT NULL::text)
 RETURNS uuid
 LANGUAGE plpgsql
 SET search_path TO 'public'
AS $function$
declare
  v_return_id uuid;
  v_return_line_id uuid;
  v_sale_line_id uuid;
  v_model_id uuid;
  v_qty integer;
  v_outcome public.return_line_outcome;
  v_item jsonb;
  v_sold integer;
  v_already_returned integer;
  v_unit_price numeric(14,2);
  v_credit numeric(16,2);
  v_remaining integer;
  v_alloc_remaining integer;
  v_weighted_cost numeric(14,4) := 0;
  v_cost_qty integer := 0;
  v_alloc record;
  v_used integer;
begin
  if nullif(trim(p_return_number),'') is null then raise exception 'return number is required'; end if;
  if p_sale_id is null then raise exception 'sale is required'; end if;
  if p_return_date is null then raise exception 'return date is required'; end if;
  if p_lines is null or jsonb_array_length(p_lines) = 0 then raise exception 'return must contain at least one line'; end if;
  if not exists (select 1 from public.sales where id = p_sale_id) then raise exception 'sale not found'; end if;

  perform 1 from public.sales where id = p_sale_id for update;

  insert into public.returns(return_number, sale_id, return_date, notes)
  values (trim(p_return_number), p_sale_id, p_return_date, p_notes)
  returning id into v_return_id;

  for v_item in select value from jsonb_array_elements(p_lines)
  loop
    v_sale_line_id := (v_item->>'sale_line_id')::uuid;
    v_qty := (v_item->>'quantity')::integer;
    v_outcome := (v_item->>'outcome')::public.return_line_outcome;

    if v_sale_line_id is null or v_qty is null or v_qty <= 0 or v_outcome is null then
      raise exception 'each return line needs sale_line_id, positive quantity and outcome';
    end if;

    select sl.quantity, sl.model_id, sl.unit_price
    into v_sold, v_model_id, v_unit_price
    from public.sale_lines sl
    where sl.id = v_sale_line_id and sl.sale_id = p_sale_id
    for update;

    if not found then raise exception 'sale line not found in sale'; end if;

    select coalesce(sum(rl.quantity),0)
    into v_already_returned
    from public.return_lines rl
    join public.returns r on r.id = rl.return_id
    where rl.sale_line_id = v_sale_line_id;

    if v_qty + v_already_returned > v_sold then
      raise exception 'cannot return % pieces; sale line has % sold and % already returned',
        v_qty, v_sold, v_already_returned;
    end if;

    v_credit := round((v_qty::numeric * v_unit_price)::numeric,2);

    insert into public.return_lines(
      return_id, sale_line_id, quantity, outcome, notes, financial_credit_amount
    )
    values (
      v_return_id, v_sale_line_id, v_qty, v_outcome,
      nullif(v_item->>'notes',''), v_credit
    )
    returning id into v_return_line_id;

    v_remaining := v_qty;
    v_weighted_cost := 0;
    v_cost_qty := 0;

    for v_alloc in
      select id, quantity, unit_cost_snapshot
      from public.sale_ready_allocations
      where sale_line_id = v_sale_line_id
      order by created_at, id
      for update
    loop
      exit when v_remaining <= 0;

      select coalesce(sum(quantity),0)
      into v_used
      from public.return_line_sale_ready_allocations
      where sale_ready_allocation_id = v_alloc.id;

      v_alloc_remaining := v_alloc.quantity - v_used;
      if v_alloc_remaining <= 0 then continue; end if;

      v_used := least(v_remaining, v_alloc_remaining);

      insert into public.return_line_sale_ready_allocations(
        return_line_id, sale_ready_allocation_id, quantity, unit_cost_snapshot
      )
      values (v_return_line_id, v_alloc.id, v_used, v_alloc.unit_cost_snapshot);

      v_weighted_cost := v_weighted_cost + (v_used * v_alloc.unit_cost_snapshot);
      v_cost_qty := v_cost_qty + v_used;
      v_remaining := v_remaining - v_used;
    end loop;

    if v_remaining > 0 then
      raise exception 'return cost lineage could not cover % pieces for sale line %',
        v_remaining, v_sale_line_id;
    end if;

    if v_outcome = 'good_ready' then
      insert into public.ready_lots(
        source_return_line_id, model_id, original_pieces, remaining_pieces, unit_cost_snapshot
      )
      values (
        v_return_line_id, v_model_id, v_qty, v_qty,
        round(v_weighted_cost / nullif(v_cost_qty,0),4)
      );
    else
      insert into public.return_damage_lots(
        return_line_id, model_id, original_pieces, remaining_pieces, status, unit_cost_snapshot
      )
      values (
        v_return_line_id, v_model_id, v_qty, v_qty, 'damaged',
        round(v_weighted_cost / nullif(v_cost_qty,0),4)
      );
    end if;
  end loop;

  return v_return_id;
exception
  when unique_violation then raise exception 'return number already exists: %', p_return_number;
end;
$function$
;
CREATE OR REPLACE FUNCTION public.post_return_redelivery(p_invoice_number text, p_sale_date date, p_return_line_id uuid, p_quantity integer, p_unit_price numeric DEFAULT NULL::numeric, p_notes text DEFAULT NULL::text)
 RETURNS jsonb
 LANGUAGE plpgsql
 SET search_path TO 'public'
AS $function$
declare
  v_sale_id uuid;
  v_invoice_id uuid;
  v_line_id uuid;
  v_return record;
  v_sale_line record;
  v_original_price numeric(14,2);
  v_price numeric(14,2);
  v_already_redelivered integer;
  v_remaining integer;
  v_take integer;
  v_ready record;
begin
  if nullif(trim(p_invoice_number),'') is null then raise exception 'invoice number is required'; end if;
  if p_sale_date is null then raise exception 'sale date is required'; end if;
  if p_return_line_id is null then raise exception 'return line is required'; end if;
  if p_quantity is null or p_quantity <= 0 then raise exception 're-delivery quantity must be greater than zero'; end if;

  select rl.id, rl.quantity, rl.outcome, r.sale_id, s.customer_id
  into v_return
  from public.return_lines rl
  join public.returns r on r.id = rl.return_id
  join public.sales s on s.id = r.sale_id
  where rl.id = p_return_line_id
  for update;

  if not found then raise exception 'return line not found'; end if;
  if v_return.customer_id is null then raise exception 'original return has no customer; re-delivery requires a customer'; end if;
  if v_return.outcome not in ('good_ready','repair') then raise exception 'return line is not eligible for direct re-delivery'; end if;

  select sl.id, sl.model_id, sl.unit_price
  into v_sale_line
  from public.sale_lines sl
  join public.return_lines rl on rl.sale_line_id = sl.id
  where rl.id = p_return_line_id
  for update;

  v_original_price := v_sale_line.unit_price;
  v_price := coalesce(p_unit_price, v_original_price);

  if v_price < 0 then raise exception 're-delivery unit price cannot be negative'; end if;

  select coalesce(sum(sl.quantity),0)
  into v_already_redelivered
  from public.sale_lines sl
  where sl.source_return_line_id = p_return_line_id;

  if p_quantity + v_already_redelivered > v_return.quantity then
    raise exception 'cannot re-deliver % pieces; return line has % pieces and % already re-delivered',
      p_quantity, v_return.quantity, v_already_redelivered;
  end if;

  if exists (select 1 from public.invoices where invoice_number = trim(p_invoice_number)) then
    raise exception 'invoice number already exists: %', p_invoice_number;
  end if;

  insert into public.sales(customer_id, sale_date, sale_kind, notes)
  values (v_return.customer_id, p_sale_date, 'return_redelivery', p_notes)
  returning id into v_sale_id;

  insert into public.sale_lines(
    sale_id, model_id, quantity, unit_price, source_return_line_id
  )
  values (
    v_sale_id, v_sale_line.model_id, p_quantity, v_price, p_return_line_id
  )
  returning id into v_line_id;

  v_remaining := p_quantity;

  for v_ready in
    select id, remaining_pieces, unit_cost_snapshot
    from public.ready_lots
    where source_return_line_id = p_return_line_id
      and remaining_pieces > 0
    order by created_at, id
    for update
  loop
    exit when v_remaining <= 0;
    v_take := least(v_remaining, v_ready.remaining_pieces);

    update public.ready_lots
    set remaining_pieces = remaining_pieces - v_take
    where id = v_ready.id;

    insert into public.sale_ready_allocations(
      sale_line_id, ready_lot_id, quantity, unit_cost_snapshot
    )
    values (v_line_id, v_ready.id, v_take, v_ready.unit_cost_snapshot);

    v_remaining := v_remaining - v_take;
  end loop;

  if v_remaining > 0 then raise exception 'insufficient repaired/returned READY stock for re-delivery'; end if;

  insert into public.invoices(sale_id, invoice_number, invoice_date)
  values (v_sale_id, trim(p_invoice_number), p_sale_date)
  returning id into v_invoice_id;

  insert into public.invoice_lines(invoice_id, model_id, quantity, unit_price)
  values (v_invoice_id, v_sale_line.model_id, p_quantity, v_price);

  return jsonb_build_object(
    'sale_id', v_sale_id,
    'invoice_id', v_invoice_id,
    'sale_kind', 'return_redelivery',
    'source_return_line_id', p_return_line_id
  );
exception
  when unique_violation then
    raise exception 'invoice number already exists: %', p_invoice_number;
end;
$function$
;
CREATE OR REPLACE FUNCTION public.post_return_repair_to_ready(p_return_line_id uuid, p_pieces integer)
 RETURNS uuid
 LANGUAGE plpgsql
 SET search_path TO 'public'
AS $function$
declare
  v_lot record;
  v_ready_id uuid;
begin
  if p_pieces is null or p_pieces <= 0 then raise exception 'repair quantity must be greater than zero'; end if;

  select id, model_id, remaining_pieces, unit_cost_snapshot
  into v_lot
  from public.return_damage_lots
  where return_line_id = p_return_line_id
    and status = 'damaged'
  for update;

  if not found then raise exception 'damaged return lot not found'; end if;
  if p_pieces > v_lot.remaining_pieces then
    raise exception 'cannot repair % pieces; damaged lot has only % remaining', p_pieces, v_lot.remaining_pieces;
  end if;
  if v_lot.unit_cost_snapshot is null then
    raise exception 'historical cost snapshot is unavailable for this return';
  end if;

  update public.return_damage_lots
  set remaining_pieces = remaining_pieces - p_pieces,
      status = case when remaining_pieces - p_pieces = 0 then 'closed' else status end
  where id = v_lot.id;

  insert into public.ready_lots(
    source_return_line_id, model_id, original_pieces, remaining_pieces, unit_cost_snapshot
  )
  values (
    p_return_line_id, v_lot.model_id, p_pieces, p_pieces, v_lot.unit_cost_snapshot
  )
  returning id into v_ready_id;

  return v_ready_id;
end;
$function$
;
CREATE OR REPLACE FUNCTION public.post_sale_and_invoice_v2(p_invoice_number text, p_sale_date date, p_items jsonb, p_customer_id uuid DEFAULT NULL::uuid, p_external_customer_name text DEFAULT NULL::text, p_notes text DEFAULT NULL::text)
 RETURNS jsonb
 LANGUAGE plpgsql
 SET search_path TO 'public'
AS $function$
declare
  v_result jsonb;
  v_sale_id uuid;
  v_external_name text;
begin
  v_external_name := nullif(trim(p_external_customer_name), '');
  if p_customer_id is not null and v_external_name is not null then
    raise exception 'choose a registered customer or an external customer, not both';
  end if;
  if p_customer_id is null and v_external_name is null then
    -- anonymous/external sale is still allowed without a saved account name
    null;
  end if;
  v_result := private.sale_and_invoice_core(p_invoice_number, p_sale_date, p_items, p_customer_id, p_notes);
  v_sale_id := (v_result->>'sale_id')::uuid;
  if v_external_name is not null then
    perform set_config('masna3i.doc_write', 'on', true);
    update public.sales set external_customer_name = v_external_name where id = v_sale_id;
    perform set_config('masna3i.doc_write', 'off', true);
  end if;
  return v_result;
end;
$function$
;
CREATE OR REPLACE FUNCTION public.post_sale_discount(p_sale_id uuid, p_document_number text, p_amount numeric, p_reason text, p_discount_date date DEFAULT NULL::date)
 RETURNS uuid
 LANGUAGE plpgsql
 SET search_path TO 'public'
AS $function$
declare
  v_reason text;
  v_number text;
  v_date date;
  v_sale record;
  v_invoice_total numeric;
  v_already_discounted numeric;
  v_already_returned numeric;
  v_id uuid;
begin
  v_reason := nullif(btrim(coalesce(p_reason, '')), '');
  if v_reason is null or length(v_reason) < 3 then
    raise exception 'سبب الخصم مطلوب (٣ حروف على الأقل)';
  end if;
  v_number := nullif(btrim(coalesce(p_document_number, '')), '');
  if v_number is null then
    raise exception 'رقم مستند الخصم مطلوب';
  end if;
  if p_sale_id is null then raise exception 'الفاتورة مطلوبة'; end if;
  if p_amount is null or p_amount <= 0 then
    raise exception 'مبلغ الخصم لازم يكون أكبر من صفر';
  end if;
  if exists (select 1 from public.sale_discounts where document_number = v_number) then
    raise exception 'رقم مستند الخصم مستخدم قبل كده: %', v_number using errcode = '23505';
  end if;

  select s.id, s.factory_id into v_sale from public.sales s where s.id = p_sale_id for update;
  if not found then raise exception 'الفاتورة غير موجودة'; end if;

  v_date := coalesce(p_discount_date, current_date);

  select coalesce(sum(sl.quantity * sl.unit_price), 0) into v_invoice_total
  from public.sale_lines sl where sl.sale_id = p_sale_id;

  select coalesce(sum(rl.financial_credit_amount), 0) into v_already_returned
  from public.return_lines rl
  join public.returns r on r.id = rl.return_id
  where r.sale_id = p_sale_id;

  select coalesce(sum(amount), 0) into v_already_discounted
  from public.sale_discounts where sale_id = p_sale_id;

  if v_already_returned + v_already_discounted + p_amount > v_invoice_total then
    raise exception 'الخصم أكبر من الباقي على الفاتورة: إجمالي % ورجع % واتخصم % قبل كده',
      v_invoice_total, v_already_returned, v_already_discounted;
  end if;

  insert into public.sale_discounts(document_number, sale_id, discount_date, amount, reason)
  values (v_number, p_sale_id, v_date, p_amount, v_reason)
  returning id into v_id;

  return v_id;
end;
$function$
;
CREATE OR REPLACE FUNCTION public.post_sale_discount_return(p_document_number text, p_sale_id uuid, p_return_date date, p_lines jsonb, p_reason text)
 RETURNS jsonb
 LANGUAGE plpgsql
 SET search_path TO 'public'
AS $function$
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

    if v_condition = 'good_ready' then
      insert into public.ready_lots(
        source_return_line_id, model_id, original_pieces, remaining_pieces, unit_cost_snapshot, factory_id, document_number
      ) values (
        v_line_id, v_model_id, v_qty, v_qty, v_unit_cost, v_factory_id, btrim(p_document_number)
      );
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
$function$
;
CREATE OR REPLACE FUNCTION public.post_sale_discount_reversal(p_discount_id uuid, p_document_number text, p_reason text, p_reversal_date date DEFAULT NULL::date)
 RETURNS uuid
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
declare
  v_number text;
  v_reason text;
  v_discount record;
  v_id uuid;
  v_date date;
begin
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
$function$
;
CREATE OR REPLACE FUNCTION public.post_sale_return_reversal(p_return_id uuid, p_document_number text, p_reason text, p_reversal_date date DEFAULT NULL::date)
 RETURNS uuid
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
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
$function$
;
CREATE OR REPLACE FUNCTION public.post_stocktake(p_material_id uuid, p_actual_quantity numeric, p_effective_date date, p_notes text DEFAULT NULL::text)
 RETURNS uuid
 LANGUAGE plpgsql
 SET search_path TO 'public'
AS $function$
declare v_system_quantity numeric; v_difference numeric; v_movement_id uuid; v_remaining numeric; v_take numeric; v_layer record; v_weighted_cost numeric;
begin
  if p_material_id is null then raise exception 'material is required'; end if;
  if p_actual_quantity is null or p_actual_quantity < 0 then raise exception 'actual quantity must be zero or greater'; end if;
  if p_effective_date is null then raise exception 'effective date is required'; end if;
  if not exists(select 1 from public.materials where id=p_material_id) then raise exception 'material not found'; end if;
  select coalesce(sum(case when movement_kind in ('purchase_in','opening_in','adjustment_in') then quantity else -quantity end),0) into v_system_quantity from public.inventory_movements where material_id=p_material_id;
  v_difference:=p_actual_quantity-v_system_quantity;
  if v_difference=0 then return null; end if;
  if v_difference>0 then
    select coalesce(sum(il.remaining_quantity*il.unit_cost)/nullif(sum(il.remaining_quantity),0),0) into v_weighted_cost from public.inventory_layers il where il.material_id=p_material_id and il.remaining_quantity>0;
    insert into public.inventory_movements(movement_kind,material_id,quantity,unit_cost,reference,reason) values('adjustment_in',p_material_id,v_difference,v_weighted_cost,'STOCKTAKE','جرد مخزن') returning id into v_movement_id;
    insert into public.inventory_layers(material_id,source_movement_id,received_at,original_quantity,remaining_quantity,unit_cost) values(p_material_id,v_movement_id,p_effective_date,v_difference,v_difference,v_weighted_cost);
  else
    v_remaining:=abs(v_difference);
    for v_layer in select id,remaining_quantity from public.inventory_layers where material_id=p_material_id and remaining_quantity>0 order by received_at,id for update loop
      exit when v_remaining<=0; v_take:=least(v_remaining,v_layer.remaining_quantity);
      update public.inventory_layers set remaining_quantity=remaining_quantity-v_take where id=v_layer.id; v_remaining:=v_remaining-v_take;
    end loop;
    if v_remaining>0 then raise exception 'stocktake quantity cannot reduce inventory below zero'; end if;
    insert into public.inventory_movements(movement_kind,material_id,quantity,unit_cost,reference,reason) values('adjustment_out',p_material_id,abs(v_difference),null,'STOCKTAKE','جرد مخزن') returning id into v_movement_id;
  end if;
  return v_movement_id;
end; $function$
;
CREATE OR REPLACE FUNCTION public.post_supplier_payment(p_supplier_id uuid, p_payment_date date, p_account_id uuid, p_allocations jsonb, p_reference text DEFAULT NULL::text, p_notes text DEFAULT NULL::text)
 RETURNS uuid
 LANGUAGE plpgsql
 SET search_path TO 'public'
AS $function$
declare
  v_payment_id uuid;
  v_item jsonb;
  v_invoice_id uuid;
  v_amount numeric(16,2);
  v_alloc_total numeric(16,2) := 0;
  v_invoice_supplier uuid;
  v_remaining numeric(16,2);
  v_account_active boolean;
begin
  if p_supplier_id is null then raise exception 'supplier is required'; end if;
  if p_payment_date is null then raise exception 'payment date is required'; end if;
  if p_account_id is null then raise exception 'money account is required'; end if;
  if p_allocations is null or jsonb_array_length(p_allocations)=0 then raise exception 'payment must contain at least one allocation'; end if;

  if not exists (select 1 from public.suppliers where id=p_supplier_id) then
    raise exception 'supplier not found';
  end if;

  select active into v_account_active
  from public.money_accounts
  where id=p_account_id
  for update;
  if not found or not v_account_active then raise exception 'money account not found or inactive'; end if;

  for v_item in select value from jsonb_array_elements(p_allocations)
  loop
    v_invoice_id := (v_item->>'purchase_invoice_id')::uuid;
    v_amount := (v_item->>'amount')::numeric;
    if v_invoice_id is null or v_amount is null or v_amount <= 0 then
      raise exception 'each supplier payment allocation needs purchase_invoice_id and positive amount';
    end if;

    select supplier_id into v_invoice_supplier
    from public.purchase_invoices
    where id=v_invoice_id
    for update;
    if not found then raise exception 'purchase invoice not found'; end if;
    if v_invoice_supplier <> p_supplier_id then raise exception 'purchase invoice belongs to another supplier'; end if;

    select remaining_amount into v_remaining
    from public.v_purchase_balances
    where purchase_invoice_id=v_invoice_id;
    if v_amount > coalesce(v_remaining,0) then
      raise exception 'payment exceeds remaining supplier balance';
    end if;

    v_alloc_total := v_alloc_total + v_amount;
  end loop;

  if v_alloc_total <= 0 then raise exception 'payment amount must be greater than zero'; end if;

  insert into public.supplier_payments(supplier_id,payment_date,account_id,amount,reference,notes)
  values (p_supplier_id,p_payment_date,p_account_id,v_alloc_total,p_reference,p_notes)
  returning id into v_payment_id;

  for v_item in select value from jsonb_array_elements(p_allocations)
  loop
    insert into public.supplier_payment_allocations(
      supplier_payment_id,purchase_invoice_id,amount
    ) values (
      v_payment_id,
      (v_item->>'purchase_invoice_id')::uuid,
      (v_item->>'amount')::numeric
    );
  end loop;

  insert into public.money_movements(
    account_id,direction,amount,source_type,source_id,movement_date,reference,notes
  ) values (
    p_account_id,'out',v_alloc_total,'supplier_payment',v_payment_id,p_payment_date,p_reference,p_notes
  );

  return v_payment_id;
end;
$function$
;
CREATE OR REPLACE FUNCTION public.post_supplier_payment_account(p_supplier_id uuid, p_amount numeric, p_payment_date date, p_account_id uuid, p_reference text DEFAULT NULL::text, p_notes text DEFAULT NULL::text)
 RETURNS uuid
 LANGUAGE plpgsql
 SET search_path TO 'public'
AS $function$
declare
  v_factory_id uuid;
  v_payment_id uuid;
  v_balance numeric(16,2);
begin
  v_factory_id := private.current_factory_id();
  if v_factory_id is null then
    raise exception 'active factory is required';
  end if;

  if p_supplier_id is null then raise exception 'supplier is required'; end if;
  if p_amount is null or p_amount <= 0 then raise exception 'payment amount must be greater than zero'; end if;
  if p_payment_date is null then raise exception 'payment date is required'; end if;
  if p_account_id is null then raise exception 'money account is required'; end if;

  perform 1
  from public.suppliers
  where id = p_supplier_id and factory_id = v_factory_id
  for update;
  if not found then raise exception 'supplier not found in current factory'; end if;

  if not exists (
    select 1 from public.money_accounts
    where id = p_account_id and factory_id = v_factory_id and active = true
  ) then
    raise exception 'active cash/bank account is required';
  end if;

  select coalesce(payable_balance,0)
    into v_balance
  from public.v_supplier_account_balances
  where supplier_id = p_supplier_id;

  v_balance := coalesce(v_balance,0);
  if p_amount > v_balance then
    raise exception 'payment exceeds supplier account balance; balance is %', v_balance;
  end if;

  insert into public.supplier_payments(
    supplier_id, payment_date, account_id, amount, reference, notes, factory_id
  )
  values(
    p_supplier_id, p_payment_date, p_account_id, round(p_amount,2),
    nullif(trim(p_reference), ''), nullif(trim(p_notes), ''), v_factory_id
  )
  returning id into v_payment_id;

  insert into public.money_movements(
    account_id, direction, amount, source_type, source_id,
    movement_date, reference, notes, factory_id
  )
  values(
    p_account_id, 'out', round(p_amount,2), 'supplier_payment',
    v_payment_id, p_payment_date, nullif(trim(p_reference), ''), nullif(trim(p_notes), ''), v_factory_id
  );

  return v_payment_id;
end;
$function$
;
CREATE OR REPLACE FUNCTION public.post_supplier_payment_reversal(p_supplier_payment_id uuid, p_document_number text, p_reason text, p_reversal_date date DEFAULT NULL::date)
 RETURNS uuid
 LANGUAGE plpgsql
 SET search_path TO 'public'
AS $function$
declare
  v_pay record;
  v_mov record;
  v_id uuid;
  v_reason text;
  v_date date;
begin
  v_reason := nullif(btrim(coalesce(p_reason, '')), '');
  if v_reason is null or length(v_reason) < 3 then
    raise exception 'سبب الإلغاء مطلوب (٣ حروف على الأقل)';
  end if;
  if nullif(btrim(coalesce(p_document_number, '')), '') is null then
    raise exception 'رقم مستند الإلغاء مطلوب';
  end if;
  v_date := coalesce(p_reversal_date, current_date);

  select * into v_pay from public.supplier_payments where id = p_supplier_payment_id for update;
  if not found then raise exception 'دفعة المورد غير موجودة'; end if;
  if v_pay.reversal_of_id is not null then
    raise exception 'ده مستند إلغاء، مينفعش يتلغي';
  end if;
  if exists (select 1 from public.supplier_payments where reversal_of_id = p_supplier_payment_id) then
    raise exception 'الدفعة دي اتلغت قبل كده';
  end if;

  insert into public.supplier_payments(
    account_id, supplier_id, payment_date, amount, reference, notes, reversal_of_id
  ) values (
    v_pay.account_id, v_pay.supplier_id, v_date, -v_pay.amount, btrim(p_document_number), v_reason, p_supplier_payment_id
  ) returning id into v_id;

  insert into public.supplier_payment_allocations(supplier_payment_id, purchase_invoice_id, amount)
  select v_id, purchase_invoice_id, -amount
  from public.supplier_payment_allocations
  where supplier_payment_id = p_supplier_payment_id;

  select * into v_mov from public.money_movements
  where source_type = 'supplier_payment' and source_id = p_supplier_payment_id
  order by created_at limit 1;

  if v_mov.id is not null then
    if v_mov.direction::text = 'in' then
      insert into public.money_movements(account_id, direction, amount, source_type, source_id, movement_date, reference, notes)
      values (v_mov.account_id, 'out', v_mov.amount, 'supplier_payment', v_id, v_date, btrim(p_document_number), v_reason);
    else
      insert into public.money_movements(account_id, direction, amount, source_type, source_id, movement_date, reference, notes)
      values (v_mov.account_id, 'in', v_mov.amount, 'supplier_payment', v_id, v_date, btrim(p_document_number), v_reason);
    end if;
  end if;

  return v_id;
end;
$function$
;
CREATE OR REPLACE FUNCTION public.post_supplier_return(p_return_number text, p_supplier_id uuid, p_return_date date, p_lines jsonb, p_notes text DEFAULT NULL::text)
 RETURNS uuid
 LANGUAGE plpgsql
 SET search_path TO 'public'
AS $function$
declare
  v_return_id uuid;
  v_factory_id uuid;
  v_supplier_factory_id uuid;
  v_item jsonb;
  v_purchase_line_id uuid;
  v_qty numeric(14,3);
  v_approved_price numeric(14,4);
  v_supplier_id uuid;
  v_material_id uuid;
  v_purchase_qty numeric(14,3);
  v_original_price numeric(14,4);
  v_existing_returned numeric(14,3);
  v_available numeric(14,3);
  v_remaining numeric(14,3);
  v_take numeric(14,3);
  v_cost_total numeric(18,6);
  v_weighted_unit_cost numeric(14,4);
  v_line_id uuid;
  v_total numeric(16,2) := 0;
  v_layer record;
begin
  if nullif(trim(coalesce(p_return_number,'')),'') is null then raise exception 'return number is required'; end if;
  if p_supplier_id is null then raise exception 'supplier is required'; end if;
  if p_return_date is null then raise exception 'return date is required'; end if;
  if p_lines is null or jsonb_array_length(p_lines)=0 then raise exception 'supplier return must contain at least one line'; end if;

  select s.factory_id into v_supplier_factory_id
  from public.suppliers s
  where s.id = p_supplier_id
  for update;
  if not found then raise exception 'supplier not found'; end if;

  if exists (select 1 from public.supplier_returns where return_number = trim(p_return_number)) then
    raise exception 'supplier return number already exists';
  end if;

  insert into public.supplier_returns(
    return_number, supplier_id, return_date, approved_total, notes, factory_id
  ) values (
    trim(p_return_number), p_supplier_id, p_return_date, 0, p_notes, v_supplier_factory_id
  )
  returning id into v_return_id;

  for v_item in select value from jsonb_array_elements(p_lines)
  loop
    v_purchase_line_id := nullif(trim(v_item->>'purchase_line_id'),'')::uuid;
    v_qty := (v_item->>'quantity')::numeric;
    if v_purchase_line_id is null or v_qty is null or v_qty <= 0 then
      raise exception 'each supplier return line needs purchase_line_id and positive quantity';
    end if;

    select pi.supplier_id, pi.factory_id, pl.material_id, pl.quantity, pl.unit_price
      into v_supplier_id, v_factory_id, v_material_id, v_purchase_qty, v_original_price
    from public.purchase_lines pl
    join public.purchase_invoices pi on pi.id = pl.purchase_invoice_id
    where pl.id = v_purchase_line_id
    for update of pl, pi;

    if not found then raise exception 'purchase line not found'; end if;
    if v_supplier_id <> p_supplier_id then raise exception 'purchase line belongs to another supplier'; end if;
    if v_factory_id is distinct from v_supplier_factory_id then raise exception 'purchase line belongs to another factory'; end if;

    select coalesce(sum(srl.quantity),0) into v_existing_returned
    from public.supplier_return_lines srl
    join public.supplier_returns sr on sr.id = srl.supplier_return_id
    where srl.purchase_line_id = v_purchase_line_id
      and sr.supplier_id = p_supplier_id;

    if v_qty > (v_purchase_qty - v_existing_returned) then
      raise exception 'return quantity exceeds remaining quantity from purchase invoice line';
    end if;

    select coalesce(sum(il.remaining_quantity),0) into v_available
    from public.inventory_layers il
    where il.source_purchase_line_id = v_purchase_line_id
      and il.factory_id = v_factory_id;

    if v_qty > v_available then
      raise exception 'return quantity exceeds currently available inventory from this purchase line';
    end if;

    v_approved_price := coalesce((v_item->>'approved_unit_price')::numeric, v_original_price);
    if v_approved_price < 0 then raise exception 'approved return price cannot be negative'; end if;

    insert into public.supplier_return_lines(
      supplier_return_id, purchase_line_id, quantity,
      original_unit_price, approved_unit_price, factory_id
    ) values (
      v_return_id, v_purchase_line_id, v_qty,
      v_original_price, v_approved_price, v_factory_id
    )
    returning id into v_line_id;

    v_remaining := v_qty;
    v_cost_total := 0;

    for v_layer in
      select id, remaining_quantity, unit_cost
      from public.inventory_layers
      where source_purchase_line_id = v_purchase_line_id
        and factory_id = v_factory_id
        and remaining_quantity > 0
      order by received_at, id
      for update
    loop
      exit when v_remaining <= 0;
      v_take := least(v_remaining, v_layer.remaining_quantity);
      update public.inventory_layers
      set remaining_quantity = remaining_quantity - v_take
      where id = v_layer.id;
      v_cost_total := v_cost_total + (v_take * v_layer.unit_cost);
      v_remaining := v_remaining - v_take;
    end loop;

    if v_remaining > 0 then raise exception 'inventory changed while processing supplier return'; end if;

    v_weighted_unit_cost := case when v_qty = 0 then 0 else v_cost_total / v_qty end;

    insert into public.inventory_movements(
      movement_kind, material_id, quantity, unit_cost,
      purchase_line_id, reference, reason, supplier_return_line_id, factory_id
    ) values (
      'supplier_return_out', v_material_id, v_qty, v_weighted_unit_cost,
      v_purchase_line_id, trim(p_return_number), 'مرتجع مورد', v_line_id, v_factory_id
    );

    v_total := v_total + round(v_qty * v_approved_price, 2);
  end loop;

  update public.supplier_returns set approved_total = v_total where id = v_return_id;
  return v_return_id;
end;
$function$
;
CREATE OR REPLACE FUNCTION public.post_wip_to_ready(p_wip_lot_id uuid, p_pieces integer, p_document_number text DEFAULT (gen_random_uuid())::text)
 RETURNS uuid
 LANGUAGE plpgsql
 SET search_path TO 'public'
AS $function$
declare
  v_wip record;
  v_ready_id uuid;
  v_unit_cost numeric(14,4);
  v_document_number text;
  v_existing_id uuid;
begin
  v_document_number := nullif(trim(p_document_number), '');
  if v_document_number is null then
    raise exception 'READY document number is required';
  end if;
  select id into v_existing_id from public.ready_lots where document_number = v_document_number;
  if v_existing_id is not null then
    raise exception 'READY document number already exists: %', v_document_number using errcode = '23505';
  end if;
  if p_pieces is null or p_pieces <= 0 then
    raise exception 'READY quantity must be greater than zero';
  end if;

  select id, model_id, cutting_operation_id, remaining_pieces, unit_cost_snapshot
  into v_wip
  from public.wip_lots
  where id = p_wip_lot_id
  for update;

  if not found then raise exception 'WIP lot not found'; end if;
  if p_pieces > v_wip.remaining_pieces then
    raise exception 'cannot move % pieces to READY; WIP has only % remaining',
      p_pieces, v_wip.remaining_pieces;
  end if;

  if v_wip.cutting_operation_id is null then
    -- opening-balance WIP: cost comes from the opening balance itself
    v_unit_cost := round(v_wip.unit_cost_snapshot::numeric, 4);
  else
    select round((
      coalesce((
        select sum(cia.quantity * cia.unit_cost) / nullif(co.actual_pieces,0)
        from public.cutting_inputs ci
        join public.cutting_input_allocations cia
          on cia.cutting_input_id = ci.id
        where ci.cutting_operation_id = v_wip.cutting_operation_id
      ),0)
      + coalesce((
        select sum(im.quantity * im.unit_cost) / nullif(co.actual_pieces,0)
        from public.inventory_movements im
        join public.materials m on m.id = im.material_id
        where im.cutting_operation_id = v_wip.cutting_operation_id
          and im.movement_kind = 'cutting_out'
          and m.kind = 'accessory'
      ),0)
      + coalesce(co.variable_cost_per_piece_snapshot,0)
    )::numeric,4)
    into v_unit_cost
    from public.cutting_operations co
    where co.id = v_wip.cutting_operation_id;
  end if;

  if v_unit_cost is null then
    raise exception 'historical cost snapshot is unavailable for this WIP lot';
  end if;

  update public.wip_lots
  set remaining_pieces = remaining_pieces - p_pieces
  where id = p_wip_lot_id;

  insert into public.ready_lots(
    document_number, source_wip_lot_id, model_id, original_pieces, remaining_pieces, unit_cost_snapshot
  ) values (
    v_document_number, p_wip_lot_id, v_wip.model_id, p_pieces, p_pieces, v_unit_cost
  ) returning id into v_ready_id;

  return v_ready_id;
exception when unique_violation then
  raise exception 'READY document number already exists: %', v_document_number using errcode = '23505';
end;
$function$
;
CREATE OR REPLACE FUNCTION public.reallocate_collection(p_collection_id uuid, p_allocations jsonb, p_reason text DEFAULT NULL::text)
 RETURNS void
 LANGUAGE plpgsql
 SET search_path TO 'public'
AS $function$
declare
  v_col record;
  v_item jsonb;
  v_total numeric(16,2) := 0;
  v_before jsonb;
  v_inv uuid;
  v_amt numeric(16,2);
  v_reason text;
begin
  v_reason := nullif(btrim(coalesce(p_reason, '')), '');

  select * into v_col from public.collections where id = p_collection_id for update;
  if not found then raise exception 'التحصيل غير موجود'; end if;
  if v_col.reversal_of_id is not null then
    raise exception 'ده مستند إلغاء، مينفعش يتوزع';
  end if;
  if p_allocations is null then raise exception 'التوزيع مطلوب'; end if;

  for v_item in select value from jsonb_array_elements(p_allocations) loop
    v_inv := nullif(btrim(coalesce(v_item->>'invoice_id','')), '')::uuid;
    v_amt := nullif(v_item->>'amount','')::numeric(16,2);
    if v_inv is null then raise exception 'كل سطر لازم يكون له فاتورة'; end if;
    if v_amt is null or v_amt <= 0 then raise exception 'كل مبلغ في التوزيع لازم يكون أكبر من صفر'; end if;
    if not exists (
      select 1 from public.invoices i join public.sales s on s.id = i.sale_id
      where i.id = v_inv and s.customer_id = v_col.customer_id
    ) then
      raise exception 'الفاتورة مش تابعة للعميل صاحب التحصيل';
    end if;
    v_total := v_total + v_amt;
  end loop;

  if v_total <> v_col.amount then
    raise exception 'مجموع التوزيع (%) لازم يساوي إجمالي التحصيل (%) بالظبط', v_total, v_col.amount;
  end if;

  select coalesce(jsonb_agg(jsonb_build_object('invoice_id', invoice_id, 'amount', amount)), '[]'::jsonb)
  into v_before
  from public.collection_allocations where collection_id = p_collection_id;

  perform set_config('masna3i.doc_write', 'on', true);
  delete from public.collection_allocations where collection_id = p_collection_id;
  for v_item in select value from jsonb_array_elements(p_allocations) loop
    insert into public.collection_allocations(collection_id, invoice_id, amount, factory_id)
    values (
      p_collection_id,
      (v_item->>'invoice_id')::uuid,
      (v_item->>'amount')::numeric(16,2),
      v_col.factory_id
    );
  end loop;
  perform set_config('masna3i.doc_write', 'off', true);

  insert into public.collection_allocation_changes(
    collection_id, changed_by, before_allocations, after_allocations, reason
  ) values (
    p_collection_id, auth.uid(), v_before, p_allocations, v_reason
  );
end;
$function$
;
CREATE OR REPLACE FUNCTION private.sale_and_invoice_core(p_invoice_number text, p_sale_date date, p_items jsonb, p_customer_id uuid DEFAULT NULL::uuid, p_notes text DEFAULT NULL::text)
 RETURNS jsonb
 LANGUAGE plpgsql
 SET search_path TO 'public'
AS $function$
declare
  v_sale_id uuid;
  v_invoice_id uuid;
  v_line_id uuid;
  v_item jsonb;
  v_model_id uuid;
  v_qty integer;
  v_unit_price numeric(14,2);
  v_remaining integer;
  v_take integer;
  v_ready record;
begin
  if nullif(trim(p_invoice_number), '') is null then raise exception 'invoice number is required'; end if;
  if p_sale_date is null then raise exception 'sale date is required'; end if;
  if p_items is null or jsonb_array_length(p_items) = 0 then raise exception 'sale must contain at least one line'; end if;
  if exists (select 1 from public.invoices where invoice_number = trim(p_invoice_number)) then
    raise exception 'invoice number already exists: %', p_invoice_number;
  end if;
  if p_customer_id is not null and not exists (select 1 from public.customers where id = p_customer_id) then
    raise exception 'customer not found'; end if;

  insert into public.sales(customer_id, sale_date, sale_kind, notes)
  values (p_customer_id, p_sale_date, 'normal_sale', p_notes)
  returning id into v_sale_id;

  for v_item in select value from jsonb_array_elements(p_items)
  loop
    v_model_id := (v_item->>'model_id')::uuid;
    v_qty := (v_item->>'quantity')::integer;
    v_unit_price := coalesce(
      (v_item->>'unit_price')::numeric,
      (select selling_price from public.models where id = v_model_id)
    );

    if v_model_id is null or not exists (select 1 from public.models where id = v_model_id) then
      raise exception 'sale line model not found'; end if;
    if v_qty is null or v_qty <= 0 then raise exception 'sale line quantity must be greater than zero'; end if;
    if v_unit_price is null or v_unit_price < 0 then raise exception 'sale line unit price must be zero or greater'; end if;

    select coalesce(sum(remaining_pieces),0)::integer into v_remaining
    from public.ready_lots
    where model_id = v_model_id and remaining_pieces > 0;

    if v_remaining < v_qty then
      raise exception 'insufficient READY stock for model %, requested %, available %', v_model_id, v_qty, v_remaining;
    end if;

    insert into public.sale_lines(
      sale_id, model_id, quantity, unit_price, source_return_line_id
    )
    values (v_sale_id, v_model_id, v_qty, v_unit_price, null)
    returning id into v_line_id;

    v_remaining := v_qty;
    for v_ready in
      select id, remaining_pieces, unit_cost_snapshot
      from public.ready_lots
      where model_id = v_model_id and remaining_pieces > 0
      order by created_at, id
      for update
    loop
      exit when v_remaining <= 0;
      v_take := least(v_remaining, v_ready.remaining_pieces);

      update public.ready_lots
      set remaining_pieces = remaining_pieces - v_take
      where id = v_ready.id;

      insert into public.sale_ready_allocations(
        sale_line_id, ready_lot_id, quantity, unit_cost_snapshot
      )
      values (v_line_id, v_ready.id, v_take, v_ready.unit_cost_snapshot);

      v_remaining := v_remaining - v_take;
    end loop;

    if v_remaining > 0 then
      raise exception 'READY allocation failed for model %',v_model_id;
    end if;
  end loop;

  insert into public.invoices(sale_id, invoice_number, invoice_date)
  values (v_sale_id, trim(p_invoice_number), p_sale_date)
  returning id into v_invoice_id;

  insert into public.invoice_lines(invoice_id, model_id, quantity, unit_price)
  select v_invoice_id, model_id, quantity, unit_price
  from public.sale_lines
  where sale_id = v_sale_id;

  return jsonb_build_object('sale_id', v_sale_id, 'invoice_id', v_invoice_id, 'sale_kind', 'normal_sale');
exception
  when unique_violation then
    raise exception 'invoice number already exists: %', p_invoice_number;
end;
$function$
;
CREATE OR REPLACE FUNCTION private.set_factory_scope()
 RETURNS trigger
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
begin
  if new.factory_id is null then
    new.factory_id := private.current_factory_id();
  end if;
  if new.factory_id is null then
    raise exception 'factory context is required';
  end if;
  if not private.is_factory_member(new.factory_id) then
    raise exception 'user is not an active member of this factory';
  end if;
  return new;
end;
$function$
;
CREATE OR REPLACE FUNCTION public.set_master_active(p_kind text, p_id uuid, p_active boolean)
 RETURNS jsonb
 LANGUAGE plpgsql
 SET search_path TO 'public'
AS $function$
declare
  v_fid uuid := private.current_factory_id();
  v_rows int := 0;
  v_stock numeric := 0;
  v_due numeric := 0;
begin
  if v_fid is null then raise exception 'المستخدم مش عضو في أي مصنع'; end if;

  if not p_active then
    if p_kind = 'material' then
      select coalesce(sum(quantity), 0) into v_stock from public.inventory_movements where material_id = p_id;
      if v_stock <> 0 then
        raise exception 'مش ممكن نعطّل الخامة: عندها رصيد مخزون % — لازم يتصفّر الأول', round(v_stock, 3);
      end if;
    elsif p_kind = 'model' then
      select coalesce(sum(remaining_pieces), 0) into v_stock from public.ready_lots where model_id = p_id;
      if v_stock <> 0 then
        raise exception 'مش ممكن نعطّل الموديل: عندك % قطعة جاهزة منه في المخزن', v_stock;
      end if;
    elsif p_kind = 'customer' then
      select coalesce(max(amount_due), 0) into v_due from public.v_customer_account_balances where customer_id = p_id;
      if v_due <> 0 then
        raise exception 'مش ممكن نعطّل العميل: عليه مديونية % — لازم تتحصّل الأول', round(v_due, 2);
      end if;
    elsif p_kind = 'supplier' then
      select coalesce(max(payable_balance), 0) into v_due from public.v_supplier_account_balances where supplier_id = p_id;
      if v_due <> 0 then
        raise exception 'مش ممكن نعطّل المورد: عليه مستحق % — لازم يتسدد الأول', round(v_due, 2);
      end if;
    else
      raise exception 'نوع غير معروف: %', p_kind;
    end if;
  end if;

  if p_kind = 'material' then
    update public.materials set active = p_active where id = p_id and factory_id = v_fid;
  elsif p_kind = 'customer' then
    update public.customers set active = p_active where id = p_id and factory_id = v_fid;
  elsif p_kind = 'supplier' then
    update public.suppliers set active = p_active where id = p_id and factory_id = v_fid;
  elsif p_kind = 'model' then
    update public.models set active = p_active where id = p_id and factory_id = v_fid;
  end if;
  get diagnostics v_rows = row_count;

  if v_rows = 0 then raise exception 'العنصر غير موجود'; end if;
  return jsonb_build_object('ok', true, 'active', p_active);
end;
$function$
;
CREATE OR REPLACE FUNCTION public.update_opening_balance(p_opening_balance_id uuid, p_kind opening_balance_kind, p_effective_date date, p_account_id uuid DEFAULT NULL::uuid, p_customer_id uuid DEFAULT NULL::uuid, p_supplier_id uuid DEFAULT NULL::uuid, p_material_id uuid DEFAULT NULL::uuid, p_quantity numeric DEFAULT NULL::numeric, p_unit_cost numeric DEFAULT NULL::numeric, p_amount numeric DEFAULT NULL::numeric, p_notes text DEFAULT NULL::text, p_model_id uuid DEFAULT NULL::uuid)
 RETURNS uuid
 LANGUAGE plpgsql
 SET search_path TO 'public'
AS $function$
declare
  v_new_id uuid;
begin
  if not exists (select 1 from public.opening_balances where id = p_opening_balance_id) then
    raise exception 'opening balance not found';
  end if;
  perform public.delete_opening_balance(p_opening_balance_id);
  v_new_id := public.post_opening_balance(
    p_kind, p_effective_date, p_account_id, p_customer_id, p_supplier_id,
    p_material_id, p_quantity, p_unit_cost, p_amount, p_notes, p_model_id
  );
  return v_new_id;
end;
$function$
;
create or replace view public.v_customer_account_balances as
 WITH opening AS (
         SELECT ob.customer_id,
            COALESCE(sum(ob.amount), 0::numeric)::numeric(16,2) AS opening_receivable
           FROM opening_balances ob
          WHERE ob.kind = 'customer_receivable'::opening_balance_kind AND ob.customer_id IS NOT NULL
          GROUP BY ob.customer_id
        ), sales AS (
         SELECT vsr.customer_id,
            COALESCE(sum(vsr.sales_amount), 0::numeric)::numeric(16,2) AS billed_sales
           FROM v_sales_report vsr
          WHERE vsr.customer_id IS NOT NULL
          GROUP BY vsr.customer_id
        ), direct_collections AS (
         SELECT c_1.customer_id,
            COALESCE(sum(c_1.amount), 0::numeric)::numeric(16,2) AS collected
           FROM collections c_1
          WHERE c_1.customer_id IS NOT NULL
          GROUP BY c_1.customer_id
        ), legacy_collections AS (
         SELECT s_1.customer_id,
            COALESCE(sum(ca.amount), 0::numeric)::numeric(16,2) AS collected
           FROM collection_allocations ca
             JOIN collections c_1 ON c_1.id = ca.collection_id
             JOIN invoices i ON i.id = ca.invoice_id
             JOIN public.sales s_1 ON s_1.id = i.sale_id
          WHERE c_1.customer_id IS NULL AND s_1.customer_id IS NOT NULL
          GROUP BY s_1.customer_id
        ), returns AS (
         SELECT s_1.customer_id,
            COALESCE(sum(rl.financial_credit_amount), 0::numeric)::numeric(16,2) AS return_credits
           FROM return_lines rl
             JOIN public.returns r_1 ON r_1.id = rl.return_id
             JOIN public.sales s_1 ON s_1.id = r_1.sale_id
          WHERE s_1.customer_id IS NOT NULL
          GROUP BY s_1.customer_id
        ), return_reversals AS (
         SELECT s_1.customer_id,
            COALESCE(sum(rr.amount), 0::numeric)::numeric(16,2) AS reversed_credits
           FROM sale_return_reversals rr
             JOIN public.returns r_1 ON r_1.id = rr.return_id
             JOIN public.sales s_1 ON s_1.id = r_1.sale_id
          WHERE s_1.customer_id IS NOT NULL
          GROUP BY s_1.customer_id
        ), discounts AS (
         SELECT s_1.customer_id,
            COALESCE(sum(sd.amount), 0::numeric)::numeric(16,2) AS discount_total
           FROM sale_discounts sd
             JOIN public.sales s_1 ON s_1.id = sd.sale_id
          WHERE s_1.customer_id IS NOT NULL
          GROUP BY s_1.customer_id
        ), discount_reversals AS (
         SELECT s_1.customer_id,
            COALESCE(sum(dr.amount), 0::numeric)::numeric(16,2) AS reversed_discounts
           FROM sale_discount_reversals dr
             JOIN sale_discounts d_1 ON d_1.id = dr.discount_id
             JOIN public.sales s_1 ON s_1.id = d_1.sale_id
          WHERE s_1.customer_id IS NOT NULL
          GROUP BY s_1.customer_id
        )
 SELECT c.id AS customer_id,
    c.code,
    c.name,
    COALESCE(o.opening_receivable, 0::numeric)::numeric(16,2) AS opening_receivable,
    COALESCE(s.billed_sales, 0::numeric)::numeric(16,2) AS billed_sales,
    (COALESCE(dc.collected, 0::numeric) + COALESCE(lc.collected, 0::numeric))::numeric(16,2) AS collected,
    COALESCE(r.return_credits, 0::numeric)::numeric(16,2) AS return_credits,
    (COALESCE(o.opening_receivable, 0::numeric) + COALESCE(s.billed_sales, 0::numeric) - COALESCE(dc.collected, 0::numeric) - COALESCE(lc.collected, 0::numeric) - (COALESCE(r.return_credits, 0::numeric) - COALESCE(rv.reversed_credits, 0::numeric)) - (COALESCE(ds.discount_total, 0::numeric) - COALESCE(drv.reversed_discounts, 0::numeric)))::numeric(16,2) AS net_balance,
    GREATEST(COALESCE(o.opening_receivable, 0::numeric) + COALESCE(s.billed_sales, 0::numeric) - COALESCE(dc.collected, 0::numeric) - COALESCE(lc.collected, 0::numeric) - (COALESCE(r.return_credits, 0::numeric) - COALESCE(rv.reversed_credits, 0::numeric)) - (COALESCE(ds.discount_total, 0::numeric) - COALESCE(drv.reversed_discounts, 0::numeric)), 0::numeric)::numeric(16,2) AS amount_due,
    GREATEST(- (COALESCE(o.opening_receivable, 0::numeric) + COALESCE(s.billed_sales, 0::numeric) - COALESCE(dc.collected, 0::numeric) - COALESCE(lc.collected, 0::numeric) - (COALESCE(r.return_credits, 0::numeric) - COALESCE(rv.reversed_credits, 0::numeric)) - (COALESCE(ds.discount_total, 0::numeric) - COALESCE(drv.reversed_discounts, 0::numeric))), 0::numeric)::numeric(16,2) AS customer_credit
   FROM customers c
     LEFT JOIN opening o ON o.customer_id = c.id
     LEFT JOIN sales s ON s.customer_id = c.id
     LEFT JOIN direct_collections dc ON dc.customer_id = c.id
     LEFT JOIN legacy_collections lc ON lc.customer_id = c.id
     LEFT JOIN returns r ON r.customer_id = c.id
     LEFT JOIN return_reversals rv ON rv.customer_id = c.id
     LEFT JOIN discounts ds ON ds.customer_id = c.id
     LEFT JOIN discount_reversals drv ON drv.customer_id = c.id;;
create or replace view public.v_customer_account_statement as
 WITH events AS (
         SELECT ob.customer_id,
            ob.effective_date AS event_date,
            10 AS event_rank,
            ob.created_at AS source_created_at,
            ob.id AS source_id,
            'opening_balance'::text AS event_type,
            'رصيد افتتاحي'::text AS event_label,
            'OPENING'::text AS reference,
            ob.notes,
            ob.amount AS debit_amount,
            0::numeric(16,2) AS credit_amount
           FROM opening_balances ob
          WHERE ob.kind = 'customer_receivable'::opening_balance_kind AND ob.customer_id IS NOT NULL
        UNION ALL
         SELECT s.customer_id,
            i.invoice_date,
            20,
            i.created_at,
            i.id,
                CASE
                    WHEN s.sale_kind = 'return_redelivery'::text THEN 'return_redelivery'::text
                    WHEN s.sale_kind = 'clearance_sale'::text THEN 'clearance_sale'::text
                    ELSE 'sale'::text
                END AS event_type,
                CASE
                    WHEN s.sale_kind = 'return_redelivery'::text THEN 'إعادة تسليم مرتجع'::text
                    WHEN s.sale_kind = 'clearance_sale'::text THEN 'بيع تصفية'::text
                    ELSE 'بيع'::text
                END AS event_label,
            i.invoice_number AS reference,
            s.notes,
            COALESCE(sum(COALESCE(il.agreed_line_total, il.line_total)), 0::numeric)::numeric(16,2) AS debit_amount,
            0::numeric(16,2) AS credit_amount
           FROM invoices i
             JOIN sales s ON s.id = i.sale_id
             LEFT JOIN invoice_lines il ON il.invoice_id = i.id
          WHERE s.customer_id IS NOT NULL
          GROUP BY s.customer_id, i.invoice_date, i.created_at, i.id, s.sale_kind, i.invoice_number, s.notes
        UNION ALL
         SELECT c.customer_id,
            c.collection_date,
            30,
            c.created_at,
            c.id,
            'collection'::text AS text,
            'تحصيل'::text AS text,
            COALESCE(NULLIF(TRIM(BOTH FROM c.reference), ''::text), c.id::text) AS "coalesce",
            c.notes,
            0::numeric(16,2) AS "numeric",
            c.amount
           FROM collections c
          WHERE c.customer_id IS NOT NULL
        UNION ALL
         SELECT s.customer_id,
            c.collection_date,
            31,
            c.created_at,
            ca.id,
            'collection'::text AS text,
            'تحصيل'::text AS text,
            COALESCE(i.invoice_number, c.id::text) AS "coalesce",
            COALESCE(NULLIF(TRIM(BOTH FROM c.reference), ''::text), c.notes) AS "coalesce",
            0::numeric(16,2) AS "numeric",
            ca.amount
           FROM collection_allocations ca
             JOIN collections c ON c.id = ca.collection_id
             JOIN invoices i ON i.id = ca.invoice_id
             JOIN sales s ON s.id = i.sale_id
          WHERE c.customer_id IS NULL AND s.customer_id IS NOT NULL
        UNION ALL
         SELECT s.customer_id,
            r.return_date,
            40,
            r.created_at,
            rl.id,
            'return'::text AS text,
            ('مرتجع عميل ('::text || rl.quantity) || ' قطعة)'::text,
            r.return_number,
            rl.notes,
            0::numeric(16,2) AS "numeric",
            COALESCE(rl.financial_credit_amount, 0::numeric)::numeric(16,2) AS "coalesce"
           FROM return_lines rl
             JOIN returns r ON r.id = rl.return_id
             JOIN sales s ON s.id = r.sale_id
          WHERE s.customer_id IS NOT NULL
        UNION ALL
         SELECT s.customer_id,
            d.discount_date,
            41,
            d.created_at,
            d.id,
            'discount'::text AS text,
            'خصم على الفاتورة'::text AS text,
            d.document_number,
            d.reason,
            0::numeric(16,2) AS "numeric",
            d.amount
           FROM sale_discounts d
             JOIN sales s ON s.id = d.sale_id
          WHERE s.customer_id IS NOT NULL
        UNION ALL
         SELECT s.customer_id,
            dr.reversal_date,
            42,
            dr.created_at,
            dr.id,
            'discount_reversal'::text AS text,
            'عكس خصم'::text AS text,
            dr.document_number,
            dr.reason,
            dr.amount,
            0::numeric(16,2) AS "numeric"
           FROM sale_discount_reversals dr
             JOIN sale_discounts d ON d.id = dr.discount_id
             JOIN sales s ON s.id = d.sale_id
          WHERE s.customer_id IS NOT NULL
        UNION ALL
         SELECT s.customer_id,
            rr.reversal_date,
            43,
            rr.created_at,
            rr.id,
            'return_reversal'::text AS text,
            'عكس مرتجع'::text AS text,
            rr.document_number,
            rr.reason,
            rr.amount,
            0::numeric(16,2) AS "numeric"
           FROM sale_return_reversals rr
             JOIN returns r ON r.id = rr.return_id
             JOIN sales s ON s.id = r.sale_id
          WHERE s.customer_id IS NOT NULL
        )
 SELECT customer_id,
    event_date,
    event_rank,
    source_created_at,
    source_id,
    event_type,
    event_label,
    reference,
    notes,
    debit_amount,
    credit_amount,
    sum(debit_amount - credit_amount) OVER (PARTITION BY customer_id ORDER BY event_date, event_rank, source_created_at, source_id ROWS BETWEEN UNBOUNDED PRECEDING AND CURRENT ROW)::numeric(16,2) AS running_balance
   FROM events;;
create or replace view public.v_expense_report with (security_invoker = true) as
 SELECT expense_date,
    id AS expense_id,
    expense_number,
    category_id,
    cost_type,
    amount,
    account_id,
    description,
    notes
   FROM expenses;;
create or replace view public.v_fixed_costs with (security_invoker = true) as
 SELECT expense_date AS cost_date,
    id AS expense_id,
    category_id,
    amount AS fixed_cost_total,
    description,
    notes
   FROM expenses e
  WHERE cost_type = 'fixed'::expense_cost_type;;
create or replace view public.v_historical_cogs with (security_invoker = true) as
 SELECT sra.id AS sale_ready_allocation_id,
    sl.id AS sale_line_id,
    s.id AS sale_id,
    i.id AS invoice_id,
    i.invoice_number,
    s.sale_date,
    s.sale_kind,
    s.customer_id,
    sl.model_id,
    sra.ready_lot_id,
    sra.quantity,
    sra.unit_cost_snapshot,
    (sra.quantity::numeric * sra.unit_cost_snapshot)::numeric(16,2) AS cogs_amount,
    sra.unit_cost_snapshot IS NOT NULL AS cost_complete
   FROM sale_ready_allocations sra
     JOIN sale_lines sl ON sl.id = sra.sale_line_id
     JOIN sales s ON s.id = sl.sale_id
     JOIN invoices i ON i.sale_id = s.id;;
create or replace view public.v_inventory_balances with (security_invoker = true) as
 SELECT m.id AS material_id,
    m.code,
    m.name,
    m.kind,
    m.unit,
    COALESCE(sum(l.remaining_quantity), 0::numeric)::numeric(14,3) AS current_quantity,
    m.minimum_stock
   FROM materials m
     LEFT JOIN inventory_layers l ON l.material_id = m.id
  GROUP BY m.id, m.code, m.name, m.kind, m.unit, m.minimum_stock;;
create or replace view public.v_inventory_valuation with (security_invoker = true) as
 SELECT m.id AS material_id,
    m.code,
    m.name,
    m.kind,
    m.unit,
    COALESCE(sum(
        CASE
            WHEN l.remaining_quantity > 0::numeric THEN l.remaining_quantity
            ELSE 0::numeric
        END), 0::numeric)::numeric(14,3) AS current_quantity,
    m.minimum_stock,
    COALESCE(sum(
        CASE
            WHEN l.remaining_quantity > 0::numeric THEN l.remaining_quantity * l.unit_cost
            ELSE 0::numeric
        END), 0::numeric)::numeric(16,2) AS inventory_value
   FROM materials m
     LEFT JOIN inventory_layers l ON l.material_id = m.id
  GROUP BY m.id, m.code, m.name, m.kind, m.unit, m.minimum_stock;;
create or replace view public.v_invoice_balances as
 SELECT i.id AS invoice_id,
    i.invoice_number,
    i.invoice_date,
    s.customer_id,
    COALESCE(sum(COALESCE(il.agreed_line_total, il.line_total)), 0::numeric)::numeric(16,2) AS invoice_total,
    COALESCE(( SELECT sum(ca.amount) AS sum
           FROM collection_allocations ca
          WHERE ca.invoice_id = i.id), 0::numeric)::numeric(16,2) AS collected_total,
    GREATEST(COALESCE(sum(COALESCE(il.agreed_line_total, il.line_total)), 0::numeric) - COALESCE(( SELECT sum(ca.amount) AS sum
           FROM collection_allocations ca
          WHERE ca.invoice_id = i.id), 0::numeric) - (COALESCE(( SELECT sum(rl.financial_credit_amount) AS sum
           FROM return_lines rl
             JOIN returns r ON r.id = rl.return_id
          WHERE r.sale_id = i.sale_id), 0::numeric) - COALESCE(( SELECT sum(rr.amount) AS sum
           FROM sale_return_reversals rr
             JOIN returns r2 ON r2.id = rr.return_id
          WHERE r2.sale_id = i.sale_id), 0::numeric)) - (COALESCE(( SELECT sum(sd.amount) AS sum
           FROM sale_discounts sd
          WHERE sd.sale_id = i.sale_id), 0::numeric) - COALESCE(( SELECT sum(dr.amount) AS sum
           FROM sale_discount_reversals dr
             JOIN sale_discounts sd2 ON sd2.id = dr.discount_id
          WHERE sd2.sale_id = i.sale_id), 0::numeric)), 0::numeric)::numeric(16,2) AS outstanding_total,
    s.sale_kind,
    COALESCE(( SELECT sum(rl.financial_credit_amount) AS sum
           FROM return_lines rl
             JOIN returns r ON r.id = rl.return_id
          WHERE r.sale_id = i.sale_id), 0::numeric)::numeric(16,2) AS returned_credit_total
   FROM invoices i
     JOIN sales s ON s.id = i.sale_id
     LEFT JOIN invoice_lines il ON il.invoice_id = i.id
  GROUP BY i.id, i.invoice_number, i.invoice_date, s.customer_id, s.sale_kind, i.sale_id;;
create or replace view public.v_invoice_totals with (security_invoker = true) as
 SELECT i.id AS invoice_id,
    i.invoice_number,
    i.sale_id,
    i.invoice_date,
    s.customer_id,
    COALESCE(sum(COALESCE(il.agreed_line_total, il.line_total)), 0::numeric)::numeric(16,2) AS invoice_total
   FROM invoices i
     JOIN sales s ON s.id = i.sale_id
     LEFT JOIN invoice_lines il ON il.invoice_id = i.id
  GROUP BY i.id, i.invoice_number, i.sale_id, i.invoice_date, s.customer_id;;
create or replace view public.v_model_current_costs with (security_invoker = true) as
 WITH latest_cut AS (
         SELECT DISTINCT ON (co.factory_id, co.model_id) co.factory_id,
            co.model_id,
            co.id AS cutting_operation_id,
            co.cutting_date,
            co.actual_pieces
           FROM cutting_operations co
          WHERE co.status = 'posted'::cutting_status AND co.actual_pieces > 0
          ORDER BY co.factory_id, co.model_id, co.cutting_date DESC, co.created_at DESC
        ), latest_purchase_price AS (
         SELECT DISTINCT ON (pi.factory_id, pl.material_id) pi.factory_id,
            pl.material_id,
            pl.unit_price
           FROM purchase_invoices pi
             JOIN purchase_lines pl ON pl.purchase_invoice_id = pi.id
          ORDER BY pi.factory_id, pl.material_id, pi.purchase_date DESC, pi.created_at DESC
        ), latest_inventory_cost AS (
         SELECT DISTINCT ON (im.factory_id, im.material_id) im.factory_id,
            im.material_id,
            im.unit_cost
           FROM inventory_movements im
          WHERE im.quantity > 0::numeric AND im.unit_cost IS NOT NULL AND (im.movement_kind = ANY (ARRAY['purchase_in'::inventory_movement_kind, 'opening_in'::inventory_movement_kind, 'adjustment_in'::inventory_movement_kind]))
          ORDER BY im.factory_id, im.material_id, im.created_at DESC, im.id DESC
        ), fabric_cost AS (
         SELECT lc.factory_id,
            lc.model_id,
            lc.cutting_operation_id,
            lc.actual_pieces,
            COALESCE(sum(ci.actual_quantity * COALESCE(mm.unit_cost_override, lpp.unit_price, lic.unit_cost, 0::numeric)), 0::numeric) AS fabric_cost,
            COALESCE(sum(ci.actual_quantity), 0::numeric) AS consumed_quantity
           FROM latest_cut lc
             JOIN cutting_inputs ci ON ci.cutting_operation_id = lc.cutting_operation_id
             LEFT JOIN model_materials mm ON mm.model_id = lc.model_id AND mm.material_id = ci.material_id
             LEFT JOIN latest_purchase_price lpp ON lpp.factory_id = lc.factory_id AND lpp.material_id = ci.material_id
             LEFT JOIN latest_inventory_cost lic ON lic.factory_id = lc.factory_id AND lic.material_id = ci.material_id
          GROUP BY lc.factory_id, lc.model_id, lc.cutting_operation_id, lc.actual_pieces
        ), accessory_cost AS (
         SELECT lc.factory_id,
            lc.model_id,
            lc.cutting_operation_id,
            lc.actual_pieces,
            COALESCE(sum(
                CASE
                    WHEN mm.quantity_per_piece IS NOT NULL AND mm.quantity_per_piece > 0::numeric THEN mm.quantity_per_piece * COALESCE(mm.unit_cost_override, lpp.unit_price, lic.unit_cost, 0::numeric)
                    ELSE 0::numeric
                END), 0::numeric) AS accessory_cost_per_piece
           FROM latest_cut lc
             JOIN model_materials mm ON mm.model_id = lc.model_id
             JOIN materials m ON m.id = mm.material_id AND m.kind = 'accessory'::material_kind
             LEFT JOIN latest_purchase_price lpp ON lpp.factory_id = lc.factory_id AND lpp.material_id = mm.material_id
             LEFT JOIN latest_inventory_cost lic ON lic.factory_id = lc.factory_id AND lic.material_id = mm.material_id
          GROUP BY lc.factory_id, lc.model_id, lc.cutting_operation_id, lc.actual_pieces
        ), variable_costs AS (
         SELECT mvc.factory_id,
            mvc.model_id,
            COALESCE(sum(mvc.amount_per_piece), 0::numeric) AS variable_cost_per_piece
           FROM model_variable_costs mvc
          GROUP BY mvc.factory_id, mvc.model_id
        )
 SELECT fc.factory_id,
    fc.model_id,
    fc.cutting_operation_id,
    fc.actual_pieces,
    fc.consumed_quantity,
        CASE
            WHEN fc.actual_pieces > 0 THEN fc.consumed_quantity / fc.actual_pieces::numeric
            ELSE 0::numeric
        END AS consumption_per_piece,
        CASE
            WHEN fc.actual_pieces > 0 THEN fc.fabric_cost / fc.actual_pieces::numeric
            ELSE 0::numeric
        END AS fabric_cost_per_piece,
    COALESCE(ac.accessory_cost_per_piece, 0::numeric) AS accessory_cost_per_piece,
    COALESCE(vc.variable_cost_per_piece, 0::numeric) AS variable_cost_per_piece,
        CASE
            WHEN fc.actual_pieces > 0 THEN fc.fabric_cost / fc.actual_pieces::numeric
            ELSE 0::numeric
        END + COALESCE(ac.accessory_cost_per_piece, 0::numeric) + COALESCE(vc.variable_cost_per_piece, 0::numeric) AS current_cost_per_piece
   FROM fabric_cost fc
     LEFT JOIN accessory_cost ac ON ac.factory_id = fc.factory_id AND ac.model_id = fc.model_id AND ac.cutting_operation_id = fc.cutting_operation_id
     LEFT JOIN variable_costs vc ON vc.factory_id = fc.factory_id AND vc.model_id = fc.model_id;;
create or replace view public.v_model_material_costs with (security_invoker = true) as
 WITH latest_purchase_price AS (
         SELECT DISTINCT ON (pi.factory_id, pl.material_id) pi.factory_id,
            pl.material_id,
            pl.unit_price
           FROM purchase_invoices pi
             JOIN purchase_lines pl ON pl.purchase_invoice_id = pi.id
          ORDER BY pi.factory_id, pl.material_id, pi.purchase_date DESC, pi.created_at DESC
        ), latest_inventory_cost AS (
         SELECT DISTINCT ON (im.factory_id, im.material_id) im.factory_id,
            im.material_id,
            im.unit_cost
           FROM inventory_movements im
          WHERE im.quantity > 0::numeric AND im.unit_cost IS NOT NULL AND (im.movement_kind = ANY (ARRAY['purchase_in'::inventory_movement_kind, 'opening_in'::inventory_movement_kind, 'adjustment_in'::inventory_movement_kind]))
          ORDER BY im.factory_id, im.material_id, im.created_at DESC, im.id DESC
        )
 SELECT mm.factory_id,
    mm.model_id,
    mm.id AS model_material_id,
    mm.material_id,
    m.code AS material_code,
    m.name AS material_name,
    m.kind AS material_kind,
    m.unit,
    mm.quantity_per_piece,
    COALESCE(lpp.unit_price, lic.unit_cost) AS source_unit_price,
    mm.unit_cost_override,
    COALESCE(mm.unit_cost_override, lpp.unit_price, lic.unit_cost) AS effective_unit_price,
        CASE
            WHEN mm.unit_cost_override IS NOT NULL THEN 'owner_override'::text
            WHEN lpp.unit_price IS NOT NULL THEN 'latest_purchase'::text
            WHEN lic.unit_cost IS NOT NULL THEN 'warehouse'::text
            ELSE 'unavailable'::text
        END AS price_source,
        CASE
            WHEN mm.quantity_per_piece IS NOT NULL AND COALESCE(mm.unit_cost_override, lpp.unit_price, lic.unit_cost) IS NOT NULL THEN (mm.quantity_per_piece * COALESCE(mm.unit_cost_override, lpp.unit_price, lic.unit_cost))::numeric(16,4)
            ELSE NULL::numeric
        END AS recipe_cost_per_piece
   FROM model_materials mm
     JOIN materials m ON m.id = mm.material_id
     LEFT JOIN latest_purchase_price lpp ON lpp.factory_id = mm.factory_id AND lpp.material_id = mm.material_id
     LEFT JOIN latest_inventory_cost lic ON lic.factory_id = mm.factory_id AND lic.material_id = mm.material_id;;
create or replace view public.v_model_sales_performance with (security_invoker = true) as
 SELECT s.factory_id,
    s.sale_date AS report_date,
    s.id AS sale_id,
    s.sale_kind,
    sl.id AS sale_line_id,
    sl.model_id,
    m.code AS model_code,
    m.name AS model_name,
    sl.quantity AS pieces,
    sl.unit_price,
    sl.line_total AS sales_amount,
    COALESCE(sum(sra.quantity::numeric * sra.unit_cost_snapshot), 0::numeric)::numeric(16,2) AS historical_cogs
   FROM sales s
     JOIN sale_lines sl ON sl.sale_id = s.id
     JOIN models m ON m.id = sl.model_id
     LEFT JOIN sale_ready_allocations sra ON sra.sale_line_id = sl.id
  WHERE s.sale_kind = ANY (ARRAY['normal_sale'::text, 'clearance_sale'::text])
  GROUP BY s.factory_id, s.sale_date, s.id, s.sale_kind, sl.id, sl.model_id, m.code, m.name, sl.quantity, sl.unit_price, sl.line_total;;
create or replace view public.v_money_balances with (security_invoker = true) as
 SELECT ma.id AS account_id,
    ma.name,
    ma.kind,
    ma.active,
    COALESCE(sum(
        CASE
            WHEN mm.direction = 'in'::money_movement_direction THEN mm.amount
            ELSE - mm.amount
        END), 0::numeric)::numeric(16,2) AS balance
   FROM money_accounts ma
     LEFT JOIN money_movements mm ON mm.account_id = ma.id
  GROUP BY ma.id, ma.name, ma.kind, ma.active;;
create or replace view public.v_purchase_balances with (security_invoker = true) as
 WITH returned AS (
         SELECT srl.purchase_line_id,
            sum(srl.line_total)::numeric(16,2) AS returned_line_total
           FROM supplier_return_lines srl
          GROUP BY srl.purchase_line_id
        ), returns_by_invoice AS (
         SELECT pl.purchase_invoice_id,
            sum(COALESCE(r.returned_line_total, 0::numeric))::numeric(16,2) AS returned_amount
           FROM purchase_lines pl
             LEFT JOIN returned r ON r.purchase_line_id = pl.id
          GROUP BY pl.purchase_invoice_id
        )
 SELECT pt.purchase_invoice_id,
    pt.supplier_id,
    pt.total_amount,
    COALESCE(sum(spa.amount), 0::numeric)::numeric(16,2) AS paid_amount,
    (pt.total_amount - COALESCE(sum(spa.amount), 0::numeric) - COALESCE(rbi.returned_amount, 0::numeric))::numeric(16,2) AS remaining_amount,
    COALESCE(rbi.returned_amount, 0::numeric)::numeric(16,2) AS returned_amount
   FROM v_purchase_totals pt
     LEFT JOIN supplier_payment_allocations spa ON spa.purchase_invoice_id = pt.purchase_invoice_id
     LEFT JOIN returns_by_invoice rbi ON rbi.purchase_invoice_id = pt.purchase_invoice_id
  GROUP BY pt.purchase_invoice_id, pt.supplier_id, pt.total_amount, rbi.returned_amount;;
create or replace view public.v_purchase_totals with (security_invoker = true) as
 SELECT pi.id AS purchase_invoice_id,
    pi.supplier_id,
    COALESCE(sum(pl.line_total), 0::numeric)::numeric(16,2) AS total_amount
   FROM purchase_invoices pi
     LEFT JOIN purchase_lines pl ON pl.purchase_invoice_id = pi.id
  GROUP BY pi.id, pi.supplier_id;;
create or replace view public.v_ready_balances with (security_invoker = true) as
 SELECT r.model_id,
    m.code AS model_code,
    m.name AS model_name,
    COALESCE(sum(r.remaining_pieces), 0::bigint) AS ready_pieces
   FROM ready_lots r
     JOIN models m ON m.id = r.model_id
  GROUP BY r.model_id, m.code, m.name;;
create or replace view public.v_reporting_daily_clearance with (security_invoker = true) as
 WITH sales AS (
         SELECT i.factory_id,
            i.invoice_date AS report_date,
            COALESCE(sum(sr.sales_amount), 0::numeric)::numeric(16,2) AS clearance_sales
           FROM v_sales_report sr
             JOIN invoices i ON i.id = sr.invoice_id
          WHERE sr.sale_kind = 'clearance_sale'::text
          GROUP BY i.factory_id, i.invoice_date
        ), cogs AS (
         SELECT i.factory_id,
            hc.sale_date AS report_date,
            COALESCE(sum(hc.cogs_amount), 0::numeric)::numeric(16,2) AS clearance_cogs
           FROM v_historical_cogs hc
             JOIN invoices i ON i.id = hc.invoice_id
          WHERE hc.sale_kind = 'clearance_sale'::text
          GROUP BY i.factory_id, hc.sale_date
        ), dates AS (
         SELECT sales.factory_id,
            sales.report_date
           FROM sales
        UNION
         SELECT cogs.factory_id,
            cogs.report_date
           FROM cogs
        )
 SELECT d.factory_id,
    d.report_date,
    COALESCE(s.clearance_sales, 0::numeric)::numeric(16,2) AS clearance_sales,
    COALESCE(c.clearance_cogs, 0::numeric)::numeric(16,2) AS clearance_cogs,
    (COALESCE(s.clearance_sales, 0::numeric) - COALESCE(c.clearance_cogs, 0::numeric))::numeric(16,2) AS clearance_result
   FROM dates d
     LEFT JOIN sales s USING (factory_id, report_date)
     LEFT JOIN cogs c USING (factory_id, report_date);;
create or replace view public.v_reporting_daily_financials with (security_invoker = true) as
 WITH sales_day AS (
         SELECT i.factory_id,
            i.invoice_date AS report_date,
            COALESCE(sum(
                CASE
                    WHEN sr.sale_kind = 'normal_sale'::text THEN sr.sales_amount
                    ELSE 0::numeric
                END), 0::numeric)::numeric(16,2) AS normal_sales,
            COALESCE(sum(
                CASE
                    WHEN sr.sale_kind = 'clearance_sale'::text THEN sr.sales_amount
                    ELSE 0::numeric
                END), 0::numeric)::numeric(16,2) AS clearance_sales,
            COALESCE(sum(
                CASE
                    WHEN sr.sale_kind = 'return_redelivery'::text THEN sr.sales_amount
                    ELSE 0::numeric
                END), 0::numeric)::numeric(16,2) AS return_redelivery_sales,
            (COALESCE(sum(
                CASE
                    WHEN sr.sale_kind = 'normal_sale'::text THEN sr.sales_amount
                    ELSE 0::numeric
                END), 0::numeric) + COALESCE(sum(
                CASE
                    WHEN sr.sale_kind = 'clearance_sale'::text THEN sr.sales_amount
                    ELSE 0::numeric
                END), 0::numeric))::numeric(16,2) AS gross_sales
           FROM v_sales_report sr
             JOIN invoices i ON i.id = sr.invoice_id
          GROUP BY i.factory_id, i.invoice_date
        ), cogs_day AS (
         SELECT i.factory_id,
            hc.sale_date AS report_date,
            COALESCE(sum(hc.cogs_amount), 0::numeric)::numeric(16,2) AS historical_cogs
           FROM v_historical_cogs hc
             JOIN invoices i ON i.id = hc.invoice_id
             JOIN sales s_1 ON s_1.id = i.sale_id
          WHERE s_1.sale_kind = ANY (ARRAY['normal_sale'::text, 'clearance_sale'::text])
          GROUP BY i.factory_id, hc.sale_date
        ), returns_day AS (
         SELECT r_1.factory_id,
            rr.return_date AS report_date,
            COALESCE(sum(rr.financial_credit_amount), 0::numeric)::numeric(16,2) AS return_credits
           FROM v_returns_report rr
             JOIN returns r_1 ON r_1.id = rr.return_id
          GROUP BY r_1.factory_id, rr.return_date
        ), return_cogs_day AS (
         SELECT r_1.factory_id,
            rc_1.return_date AS report_date,
            COALESCE(sum(rc_1.returned_cogs), 0::numeric)::numeric(16,2) AS returned_cogs
           FROM v_return_cogs rc_1
             JOIN returns r_1 ON r_1.id = rc_1.return_id
          GROUP BY r_1.factory_id, rc_1.return_date
        ), collections_day AS (
         SELECT c_1.factory_id,
            c_1.collection_date AS report_date,
            COALESCE(sum(c_1.amount), 0::numeric)::numeric(16,2) AS collections
           FROM collections c_1
          GROUP BY c_1.factory_id, c_1.collection_date
        ), expenses_day AS (
         SELECT e_1.factory_id,
            e_1.expense_date AS report_date,
            COALESCE(sum(
                CASE
                    WHEN e_1.cost_type = 'fixed'::expense_cost_type THEN e_1.amount
                    ELSE 0::numeric
                END), 0::numeric)::numeric(16,2) AS fixed_expenses,
            COALESCE(sum(
                CASE
                    WHEN e_1.cost_type = 'variable'::expense_cost_type THEN e_1.amount
                    ELSE 0::numeric
                END), 0::numeric)::numeric(16,2) AS variable_expenses,
            COALESCE(sum(e_1.amount), 0::numeric)::numeric(16,2) AS operating_expenses
           FROM expenses e_1
          GROUP BY e_1.factory_id, e_1.expense_date
        ), dates AS (
         SELECT sales_day.factory_id,
            sales_day.report_date
           FROM sales_day
        UNION
         SELECT cogs_day.factory_id,
            cogs_day.report_date
           FROM cogs_day
        UNION
         SELECT returns_day.factory_id,
            returns_day.report_date
           FROM returns_day
        UNION
         SELECT return_cogs_day.factory_id,
            return_cogs_day.report_date
           FROM return_cogs_day
        UNION
         SELECT collections_day.factory_id,
            collections_day.report_date
           FROM collections_day
        UNION
         SELECT expenses_day.factory_id,
            expenses_day.report_date
           FROM expenses_day
        )
 SELECT d.factory_id,
    d.report_date,
    COALESCE(s.normal_sales, 0::numeric)::numeric(16,2) AS normal_sales,
    COALESCE(s.clearance_sales, 0::numeric)::numeric(16,2) AS clearance_sales,
    COALESCE(s.return_redelivery_sales, 0::numeric)::numeric(16,2) AS return_redelivery_sales,
    COALESCE(s.gross_sales, 0::numeric)::numeric(16,2) AS gross_sales,
    COALESCE(r.return_credits, 0::numeric)::numeric(16,2) AS return_credits,
    (COALESCE(s.gross_sales, 0::numeric) - COALESCE(r.return_credits, 0::numeric))::numeric(16,2) AS net_sales,
    COALESCE(c.historical_cogs, 0::numeric)::numeric(16,2) AS historical_cogs,
    COALESCE(rc.returned_cogs, 0::numeric)::numeric(16,2) AS returned_cogs,
    (COALESCE(c.historical_cogs, 0::numeric) - COALESCE(rc.returned_cogs, 0::numeric))::numeric(16,2) AS net_cogs,
    (COALESCE(s.gross_sales, 0::numeric) - COALESCE(r.return_credits, 0::numeric) - COALESCE(c.historical_cogs, 0::numeric) + COALESCE(rc.returned_cogs, 0::numeric))::numeric(16,2) AS gross_margin,
    COALESCE(col.collections, 0::numeric)::numeric(16,2) AS collections,
    COALESCE(e.fixed_expenses, 0::numeric)::numeric(16,2) AS fixed_expenses,
    COALESCE(e.variable_expenses, 0::numeric)::numeric(16,2) AS variable_expenses,
    COALESCE(e.operating_expenses, 0::numeric)::numeric(16,2) AS operating_expenses
   FROM dates d
     LEFT JOIN sales_day s USING (factory_id, report_date)
     LEFT JOIN cogs_day c USING (factory_id, report_date)
     LEFT JOIN returns_day r USING (factory_id, report_date)
     LEFT JOIN return_cogs_day rc USING (factory_id, report_date)
     LEFT JOIN collections_day col USING (factory_id, report_date)
     LEFT JOIN expenses_day e USING (factory_id, report_date);;
create or replace view public.v_reporting_data_quality with (security_invoker = true) as
 SELECT 'sale_cost_snapshot_missing'::text AS issue_code,
    count(*) AS issue_count
   FROM sale_ready_allocations
  WHERE sale_ready_allocations.unit_cost_snapshot IS NULL
UNION ALL
 SELECT 'sale_cost_snapshot_zero'::text AS issue_code,
    count(*) AS issue_count
   FROM sale_ready_allocations
  WHERE sale_ready_allocations.unit_cost_snapshot = 0::numeric
UNION ALL
 SELECT 'cut_variable_cost_snapshot_missing'::text AS issue_code,
    count(*) AS issue_count
   FROM cutting_operations
  WHERE cutting_operations.status = 'posted'::cutting_status AND cutting_operations.variable_cost_per_piece_snapshot IS NULL
UNION ALL
 SELECT 'return_financial_credit_missing'::text AS issue_code,
    count(*) AS issue_count
   FROM return_lines
  WHERE return_lines.financial_credit_amount IS NULL
UNION ALL
 SELECT 'return_cost_lineage_missing'::text AS issue_code,
    count(*) AS issue_count
   FROM return_lines rl
  WHERE NOT (EXISTS ( SELECT 1
           FROM return_line_sale_ready_allocations x
          WHERE x.return_line_id = rl.id));;
create or replace view public.v_return_cogs with (security_invoker = true) as
 SELECT r.id AS return_id,
    r.return_number,
    r.return_date,
    r.sale_id,
    rl.id AS return_line_id,
    sum(rsa.quantity)::integer AS pieces,
    COALESCE(sum(rsa.quantity::numeric * rsa.unit_cost_snapshot), 0::numeric)::numeric(16,2) AS returned_cogs
   FROM returns r
     JOIN return_lines rl ON rl.return_id = r.id
     JOIN return_line_sale_ready_allocations rsa ON rsa.return_line_id = rl.id
  GROUP BY r.id, r.return_number, r.return_date, r.sale_id, rl.id;;
create or replace view public.v_return_damage_balances with (security_invoker = true) as
 SELECT id AS return_damage_lot_id,
    return_line_id,
    model_id,
    original_pieces,
    remaining_pieces,
    status
   FROM return_damage_lots rdl
  WHERE remaining_pieces > 0;;
create or replace view public.v_returns_report with (security_invoker = true) as
 SELECT r.id AS return_id,
    r.return_number,
    r.return_date,
    r.sale_id,
    s.customer_id,
    rl.id AS return_line_id,
    rl.sale_line_id,
    sl.model_id,
    rl.quantity,
    rl.outcome,
    COALESCE(rl.financial_credit_amount, 0::numeric)::numeric(16,2) AS financial_credit_amount
   FROM returns r
     JOIN sales s ON s.id = r.sale_id
     JOIN return_lines rl ON rl.return_id = r.id
     JOIN sale_lines sl ON sl.id = rl.sale_line_id;;
create or replace view public.v_reversal_documents as
 SELECT 'expense'::text AS document_type,
    e.id AS reversal_id,
    e.expense_number AS document_number,
    e.expense_date AS document_date,
    e.amount AS signed_amount,
    e.reversal_of_id AS original_id,
    o.expense_number AS original_number,
    e.notes AS reason,
    e.factory_id
   FROM expenses e
     JOIN expenses o ON o.id = e.reversal_of_id
  WHERE e.reversal_of_id IS NOT NULL
UNION ALL
 SELECT 'collection'::text AS document_type,
    c.id AS reversal_id,
    c.reference AS document_number,
    c.collection_date AS document_date,
    c.amount AS signed_amount,
    c.reversal_of_id AS original_id,
    oc.reference AS original_number,
    c.notes AS reason,
    c.factory_id
   FROM collections c
     JOIN collections oc ON oc.id = c.reversal_of_id
  WHERE c.reversal_of_id IS NOT NULL
UNION ALL
 SELECT 'supplier_payment'::text AS document_type,
    s.id AS reversal_id,
    s.reference AS document_number,
    s.payment_date AS document_date,
    s.amount AS signed_amount,
    s.reversal_of_id AS original_id,
    os.reference AS original_number,
    s.notes AS reason,
    s.factory_id
   FROM supplier_payments s
     JOIN supplier_payments os ON os.id = s.reversal_of_id
  WHERE s.reversal_of_id IS NOT NULL;;
create or replace view public.v_sale_discounts as
 SELECT d.id,
    d.factory_id,
    d.document_number,
    d.discount_date,
    d.amount,
    d.reason,
    d.sale_id,
    i.id AS invoice_id,
    i.invoice_number
   FROM sale_discounts d
     JOIN sales s ON s.id = d.sale_id
     LEFT JOIN invoices i ON i.sale_id = d.sale_id;;
create or replace view public.v_sales_report with (security_invoker = true) as
 SELECT i.id AS invoice_id,
    i.invoice_number,
    i.invoice_date,
    s.id AS sale_id,
    s.customer_id,
    s.sale_kind,
    COALESCE(sum(il.quantity), 0::bigint)::integer AS pieces,
    COALESCE(sum(COALESCE(il.agreed_line_total, il.line_total)), 0::numeric)::numeric(16,2) AS sales_amount
   FROM invoices i
     JOIN sales s ON s.id = i.sale_id
     LEFT JOIN invoice_lines il ON il.invoice_id = i.id
  GROUP BY i.id, i.invoice_number, i.invoice_date, s.id, s.customer_id, s.sale_kind;;
create or replace view public.v_schema_ddl with (security_invoker = true) as
 SELECT export_schema_ddl() AS ddl;;
create or replace view public.v_supplier_account_balances with (security_invoker = true) as
 WITH opening AS (
         SELECT opening_balances.supplier_id,
            COALESCE(sum(opening_balances.amount), 0::numeric)::numeric(16,2) AS opening_payable
           FROM opening_balances
          WHERE opening_balances.kind = 'supplier_payable'::opening_balance_kind
          GROUP BY opening_balances.supplier_id
        ), purchases AS (
         SELECT v_purchase_totals.supplier_id,
            COALESCE(sum(v_purchase_totals.total_amount), 0::numeric)::numeric(16,2) AS purchases
           FROM v_purchase_totals
          GROUP BY v_purchase_totals.supplier_id
        ), payments AS (
         SELECT supplier_payments.supplier_id,
            COALESCE(sum(supplier_payments.amount), 0::numeric)::numeric(16,2) AS payments
           FROM supplier_payments
          GROUP BY supplier_payments.supplier_id
        ), returns AS (
         SELECT supplier_returns.supplier_id,
            COALESCE(sum(supplier_returns.approved_total), 0::numeric)::numeric(16,2) AS returns_total
           FROM supplier_returns
          GROUP BY supplier_returns.supplier_id
        )
 SELECT s.id AS supplier_id,
    s.name,
    COALESCE(o.opening_payable, 0::numeric)::numeric(16,2) AS opening_payable,
    COALESCE(p.purchases, 0::numeric)::numeric(16,2) AS purchases,
    COALESCE(pay.payments, 0::numeric)::numeric(16,2) AS payments,
    (COALESCE(o.opening_payable, 0::numeric) + COALESCE(p.purchases, 0::numeric) - COALESCE(pay.payments, 0::numeric) - COALESCE(r.returns_total, 0::numeric))::numeric(16,2) AS payable_balance,
    COALESCE(r.returns_total, 0::numeric)::numeric(16,2) AS returns_total
   FROM suppliers s
     LEFT JOIN opening o ON o.supplier_id = s.id
     LEFT JOIN purchases p ON p.supplier_id = s.id
     LEFT JOIN payments pay ON pay.supplier_id = s.id
     LEFT JOIN returns r ON r.supplier_id = s.id;;
create or replace view public.v_supplier_account_statement with (security_invoker = true) as
 WITH events AS (
         SELECT ob.supplier_id,
            ob.effective_date AS event_date,
            10 AS event_rank,
            ob.created_at AS source_created_at,
            ob.id AS source_id,
            'opening_balance'::text AS event_type,
            'رصيد افتتاحي'::text AS event_label,
            'OPENING'::text AS reference,
            ob.notes,
            ob.amount AS debit_amount,
            0::numeric(16,2) AS credit_amount
           FROM opening_balances ob
          WHERE ob.kind = 'supplier_payable'::opening_balance_kind AND ob.supplier_id IS NOT NULL
        UNION ALL
         SELECT pi.supplier_id,
            pi.purchase_date,
            20,
            pi.created_at,
            pi.id,
            'purchase'::text AS text,
            'شراء'::text AS text,
            pi.invoice_number,
            pi.notes,
            COALESCE(sum(pl.line_total), 0::numeric)::numeric(16,2) AS "coalesce",
            0::numeric(16,2) AS "numeric"
           FROM purchase_invoices pi
             LEFT JOIN purchase_lines pl ON pl.purchase_invoice_id = pi.id
          GROUP BY pi.supplier_id, pi.purchase_date, pi.created_at, pi.id, pi.invoice_number, pi.notes
        UNION ALL
         SELECT sp.supplier_id,
            sp.payment_date,
            30,
            sp.created_at,
            sp.id,
            'supplier_payment'::text AS text,
            'دفعة للمورد'::text AS text,
            COALESCE(NULLIF(TRIM(BOTH FROM sp.reference), ''::text), sp.id::text) AS "coalesce",
            sp.notes,
            0::numeric(16,2) AS "numeric",
            sp.amount
           FROM supplier_payments sp
        UNION ALL
         SELECT sr.supplier_id,
            sr.return_date,
            40,
            sr.created_at,
            sr.id,
            'supplier_return'::text AS text,
            'مرتجع شراء'::text AS text,
            sr.return_number,
            sr.notes,
            0::numeric(16,2) AS "numeric",
            sr.approved_total
           FROM supplier_returns sr
        )
 SELECT supplier_id,
    event_date,
    event_rank,
    source_created_at,
    source_id,
    event_type,
    event_label,
    reference,
    notes,
    debit_amount,
    credit_amount,
    sum(debit_amount - credit_amount) OVER (PARTITION BY supplier_id ORDER BY event_date, event_rank, source_created_at, source_id ROWS BETWEEN UNBOUNDED PRECEDING AND CURRENT ROW)::numeric(16,2) AS running_balance
   FROM events;;
create or replace view public.v_supplier_returns_report with (security_invoker = true) as
 SELECT sr.id,
    sr.return_number,
    sr.supplier_id,
    s.name AS supplier_name,
    sr.return_date,
    sr.approved_total,
    sr.notes,
    count(srl.id)::integer AS line_count
   FROM supplier_returns sr
     JOIN suppliers s ON s.id = sr.supplier_id
     LEFT JOIN supplier_return_lines srl ON srl.supplier_return_id = sr.id
  GROUP BY sr.id, sr.return_number, sr.supplier_id, s.name, sr.return_date, sr.approved_total, sr.notes;;
create or replace view public.v_variable_cutting_costs with (security_invoker = true) as
 SELECT ci.cutting_operation_id,
    co.model_id,
    co.cutting_date,
    sum(cia.quantity * cia.unit_cost)::numeric(16,2) AS variable_fabric_cost,
    co.actual_pieces,
    round(sum(cia.quantity * cia.unit_cost) / NULLIF(co.actual_pieces, 0)::numeric, 4) AS variable_cost_per_piece,
    co.variable_cost_per_piece_snapshot
   FROM cutting_inputs ci
     JOIN cutting_input_allocations cia ON cia.cutting_input_id = ci.id
     JOIN cutting_operations co ON co.id = ci.cutting_operation_id
  WHERE co.status = 'posted'::cutting_status
  GROUP BY ci.cutting_operation_id, co.model_id, co.cutting_date, co.actual_pieces, co.variable_cost_per_piece_snapshot;;
create or replace view public.v_wip_balances with (security_invoker = true) as
 SELECT w.model_id,
    mo.code AS model_code,
    mo.name AS model_name,
    COALESCE(sum(w.remaining_pieces), 0::bigint) AS wip_pieces
   FROM wip_lots w
     JOIN models mo ON mo.id = w.model_id
  GROUP BY w.model_id, mo.code, mo.name;;
CREATE TRIGGER lock_document_mutation BEFORE DELETE OR UPDATE ON public.purchase_invoices FOR EACH ROW EXECUTE FUNCTION private.block_committed_document_change();
CREATE TRIGGER lock_document_mutation BEFORE DELETE OR UPDATE ON public.supplier_payments FOR EACH ROW EXECUTE FUNCTION private.block_committed_document_change();
CREATE TRIGGER lock_document_mutation BEFORE DELETE OR UPDATE ON public.purchase_lines FOR EACH ROW EXECUTE FUNCTION private.block_committed_document_change();
CREATE TRIGGER lock_document_mutation BEFORE DELETE OR UPDATE ON public.returns FOR EACH ROW EXECUTE FUNCTION private.block_committed_document_change();
CREATE TRIGGER lock_document_mutation BEFORE DELETE OR UPDATE ON public.invoices FOR EACH ROW EXECUTE FUNCTION private.block_committed_document_change();
CREATE TRIGGER lock_document_mutation BEFORE DELETE OR UPDATE ON public.return_lines FOR EACH ROW EXECUTE FUNCTION private.block_committed_document_change();
CREATE TRIGGER lock_document_mutation BEFORE DELETE OR UPDATE ON public.sale_lines FOR EACH ROW EXECUTE FUNCTION private.block_committed_document_change();
CREATE TRIGGER lock_document_mutation BEFORE DELETE OR UPDATE ON public.invoice_lines FOR EACH ROW EXECUTE FUNCTION private.block_committed_document_change();
CREATE TRIGGER lock_document_mutation BEFORE DELETE OR UPDATE ON public.supplier_payment_allocations FOR EACH ROW EXECUTE FUNCTION private.block_committed_document_change();
CREATE TRIGGER lock_document_mutation BEFORE DELETE OR UPDATE ON public.sale_ready_allocations FOR EACH ROW EXECUTE FUNCTION private.block_committed_document_change();
CREATE TRIGGER lock_document_mutation BEFORE DELETE OR UPDATE ON public.expenses FOR EACH ROW EXECUTE FUNCTION private.block_committed_document_change();
CREATE TRIGGER lock_document_mutation BEFORE DELETE OR UPDATE ON public.sales FOR EACH ROW EXECUTE FUNCTION private.block_committed_document_change();
CREATE TRIGGER lock_document_mutation BEFORE DELETE OR UPDATE ON public.sale_discounts FOR EACH ROW EXECUTE FUNCTION private.block_committed_document_change();
CREATE TRIGGER lock_document_mutation BEFORE DELETE OR UPDATE ON public.sale_return_reversals FOR EACH ROW EXECUTE FUNCTION private.block_committed_document_change();
CREATE TRIGGER lock_document_mutation BEFORE DELETE OR UPDATE ON public.collections FOR EACH ROW EXECUTE FUNCTION private.block_committed_document_change();
CREATE TRIGGER lock_document_mutation BEFORE DELETE OR UPDATE ON public.collection_allocations FOR EACH ROW EXECUTE FUNCTION private.block_committed_document_change();
CREATE TRIGGER lock_document_mutation BEFORE DELETE OR UPDATE ON public.sale_discount_reversals FOR EACH ROW EXECUTE FUNCTION private.block_committed_document_change();
CREATE TRIGGER lock_document_mutation BEFORE DELETE OR UPDATE ON public.return_line_sale_ready_allocations FOR EACH ROW EXECUTE FUNCTION private.block_committed_document_change();
CREATE TRIGGER set_factory_scope BEFORE INSERT ON public.cutting_inputs FOR EACH ROW EXECUTE FUNCTION private.set_factory_scope();
CREATE TRIGGER set_factory_scope BEFORE INSERT ON public.model_fixed_cost_allocations FOR EACH ROW EXECUTE FUNCTION private.set_factory_scope();
CREATE TRIGGER set_factory_scope BEFORE INSERT ON public.return_lines FOR EACH ROW EXECUTE FUNCTION private.set_factory_scope();
CREATE TRIGGER set_factory_scope BEFORE INSERT ON public.cutting_operations FOR EACH ROW EXECUTE FUNCTION private.set_factory_scope();
CREATE TRIGGER set_factory_scope BEFORE INSERT ON public.ready_lots FOR EACH ROW EXECUTE FUNCTION private.set_factory_scope();
CREATE TRIGGER set_factory_scope BEFORE INSERT ON public.wip_lots FOR EACH ROW EXECUTE FUNCTION private.set_factory_scope();
CREATE TRIGGER set_factory_scope BEFORE INSERT ON public.inventory_layers FOR EACH ROW EXECUTE FUNCTION private.set_factory_scope();
CREATE TRIGGER set_factory_scope BEFORE INSERT ON public.money_accounts FOR EACH ROW EXECUTE FUNCTION private.set_factory_scope();
CREATE TRIGGER set_factory_scope BEFORE INSERT ON public.money_movements FOR EACH ROW EXECUTE FUNCTION private.set_factory_scope();
CREATE TRIGGER set_factory_scope BEFORE INSERT ON public.purchase_invoices FOR EACH ROW EXECUTE FUNCTION private.set_factory_scope();
CREATE TRIGGER set_factory_scope BEFORE INSERT ON public.purchase_lines FOR EACH ROW EXECUTE FUNCTION private.set_factory_scope();
CREATE TRIGGER set_factory_scope BEFORE INSERT ON public.invoices FOR EACH ROW EXECUTE FUNCTION private.set_factory_scope();
CREATE TRIGGER set_factory_scope BEFORE INSERT ON public.inventory_movements FOR EACH ROW EXECUTE FUNCTION private.set_factory_scope();
CREATE TRIGGER set_factory_scope BEFORE INSERT ON public.invoice_lines FOR EACH ROW EXECUTE FUNCTION private.set_factory_scope();
CREATE TRIGGER set_factory_scope BEFORE INSERT ON public.sale_ready_allocations FOR EACH ROW EXECUTE FUNCTION private.set_factory_scope();
CREATE TRIGGER set_factory_scope BEFORE INSERT ON public.sales FOR EACH ROW EXECUTE FUNCTION private.set_factory_scope();
CREATE TRIGGER set_factory_scope BEFORE INSERT ON public.sale_return_reversals FOR EACH ROW EXECUTE FUNCTION private.set_factory_scope();
CREATE TRIGGER set_factory_scope BEFORE INSERT ON public.collection_allocation_changes FOR EACH ROW EXECUTE FUNCTION private.set_factory_scope();
CREATE TRIGGER set_factory_scope BEFORE INSERT ON public.model_variable_costs FOR EACH ROW EXECUTE FUNCTION private.set_factory_scope();
CREATE TRIGGER set_factory_scope BEFORE INSERT ON public.sale_discount_reversals FOR EACH ROW EXECUTE FUNCTION private.set_factory_scope();
CREATE TRIGGER set_factory_scope BEFORE INSERT ON public.return_line_sale_ready_allocations FOR EACH ROW EXECUTE FUNCTION private.set_factory_scope();
CREATE TRIGGER set_factory_scope BEFORE INSERT ON public.sale_discounts FOR EACH ROW EXECUTE FUNCTION private.set_factory_scope();
CREATE TRIGGER set_factory_scope BEFORE INSERT ON public.materials FOR EACH ROW EXECUTE FUNCTION private.set_factory_scope();
CREATE TRIGGER set_factory_scope BEFORE INSERT ON public.suppliers FOR EACH ROW EXECUTE FUNCTION private.set_factory_scope();
CREATE TRIGGER set_factory_scope BEFORE INSERT ON public.models FOR EACH ROW EXECUTE FUNCTION private.set_factory_scope();
CREATE TRIGGER set_factory_scope BEFORE INSERT ON public.model_materials FOR EACH ROW EXECUTE FUNCTION private.set_factory_scope();
CREATE TRIGGER set_factory_scope BEFORE INSERT ON public.sale_lines FOR EACH ROW EXECUTE FUNCTION private.set_factory_scope();
CREATE TRIGGER set_factory_scope BEFORE INSERT ON public.expense_categories FOR EACH ROW EXECUTE FUNCTION private.set_factory_scope();
CREATE TRIGGER set_factory_scope BEFORE INSERT ON public.returns FOR EACH ROW EXECUTE FUNCTION private.set_factory_scope();
CREATE TRIGGER set_factory_scope BEFORE INSERT ON public.expenses FOR EACH ROW EXECUTE FUNCTION private.set_factory_scope();
CREATE TRIGGER set_factory_scope BEFORE INSERT ON public.collection_allocations FOR EACH ROW EXECUTE FUNCTION private.set_factory_scope();
CREATE TRIGGER set_factory_scope BEFORE INSERT ON public.supplier_payments FOR EACH ROW EXECUTE FUNCTION private.set_factory_scope();
CREATE TRIGGER set_factory_scope BEFORE INSERT ON public.opening_balances FOR EACH ROW EXECUTE FUNCTION private.set_factory_scope();
CREATE TRIGGER set_factory_scope BEFORE INSERT ON public.supplier_payment_allocations FOR EACH ROW EXECUTE FUNCTION private.set_factory_scope();
CREATE TRIGGER set_factory_scope BEFORE INSERT ON public.customers FOR EACH ROW EXECUTE FUNCTION private.set_factory_scope();
CREATE TRIGGER set_factory_scope BEFORE INSERT ON public.collections FOR EACH ROW EXECUTE FUNCTION private.set_factory_scope();
CREATE TRIGGER set_factory_scope BEFORE INSERT ON public.cutting_input_allocations FOR EACH ROW EXECUTE FUNCTION private.set_factory_scope();
alter table public.collection_allocation_changes enable row level security;
alter table public.collection_allocations enable row level security;
alter table public.collections enable row level security;
alter table public.customers enable row level security;
alter table public.cutting_input_allocations enable row level security;
alter table public.cutting_inputs enable row level security;
alter table public.cutting_operations enable row level security;
alter table public.expense_categories enable row level security;
alter table public.expenses enable row level security;
alter table public.factories enable row level security;
alter table public.factory_memberships enable row level security;
alter table public.inventory_layers enable row level security;
alter table public.inventory_movements enable row level security;
alter table public.invoice_edits enable row level security;
alter table public.invoice_lines enable row level security;
alter table public.invoices enable row level security;
alter table public.materials enable row level security;
alter table public.model_fixed_cost_allocations enable row level security;
alter table public.model_materials enable row level security;
alter table public.model_variable_costs enable row level security;
alter table public.models enable row level security;
alter table public.money_accounts enable row level security;
alter table public.money_movements enable row level security;
alter table public.opening_balances enable row level security;
alter table public.profiles enable row level security;
alter table public.purchase_invoices enable row level security;
alter table public.purchase_lines enable row level security;
alter table public.ready_lots enable row level security;
alter table public.ready_transfers enable row level security;
alter table public.return_damage_lots enable row level security;
alter table public.return_line_sale_ready_allocations enable row level security;
alter table public.return_lines enable row level security;
alter table public.returns enable row level security;
alter table public.sale_discount_reversals enable row level security;
alter table public.sale_discounts enable row level security;
alter table public.sale_lines enable row level security;
alter table public.sale_ready_allocations enable row level security;
alter table public.sale_return_reversals enable row level security;
alter table public.sales enable row level security;
alter table public.supplier_payment_allocations enable row level security;
alter table public.supplier_payments enable row level security;
alter table public.supplier_return_lines enable row level security;
alter table public.supplier_returns enable row level security;
alter table public.suppliers enable row level security;
alter table public.wip_lots enable row level security;
create policy factory_scope_insert on public.collection_allocation_changes as permissive for insert to public with check ((factory_id = private.current_factory_id()));
create policy factory_scope_select on public.collection_allocation_changes as permissive for select to public using ((factory_id = private.current_factory_id()));
create policy factory_scope_delete on public.collection_allocations as permissive for delete to authenticated using ((factory_id = ( SELECT private.current_factory_id() AS current_factory_id)));
create policy factory_scope_insert on public.collection_allocations as permissive for insert to authenticated with check ((factory_id = ( SELECT private.current_factory_id() AS current_factory_id)));
create policy factory_scope_select on public.collection_allocations as permissive for select to authenticated using ((factory_id = ( SELECT private.current_factory_id() AS current_factory_id)));
create policy factory_scope_update on public.collection_allocations as permissive for update to authenticated using ((factory_id = ( SELECT private.current_factory_id() AS current_factory_id))) with check ((factory_id = ( SELECT private.current_factory_id() AS current_factory_id)));
create policy factory_scope_delete on public.collections as permissive for delete to authenticated using ((factory_id = ( SELECT private.current_factory_id() AS current_factory_id)));
create policy factory_scope_insert on public.collections as permissive for insert to authenticated with check ((factory_id = ( SELECT private.current_factory_id() AS current_factory_id)));
create policy factory_scope_select on public.collections as permissive for select to authenticated using ((factory_id = ( SELECT private.current_factory_id() AS current_factory_id)));
create policy factory_scope_update on public.collections as permissive for update to authenticated using ((factory_id = ( SELECT private.current_factory_id() AS current_factory_id))) with check ((factory_id = ( SELECT private.current_factory_id() AS current_factory_id)));
create policy factory_scope_delete on public.customers as permissive for delete to authenticated using ((factory_id = ( SELECT private.current_factory_id() AS current_factory_id)));
create policy factory_scope_insert on public.customers as permissive for insert to authenticated with check ((factory_id = ( SELECT private.current_factory_id() AS current_factory_id)));
create policy factory_scope_select on public.customers as permissive for select to authenticated using ((factory_id = ( SELECT private.current_factory_id() AS current_factory_id)));
create policy factory_scope_update on public.customers as permissive for update to authenticated using ((factory_id = ( SELECT private.current_factory_id() AS current_factory_id))) with check ((factory_id = ( SELECT private.current_factory_id() AS current_factory_id)));
create policy factory_scope_delete on public.cutting_input_allocations as permissive for delete to authenticated using ((factory_id = ( SELECT private.current_factory_id() AS current_factory_id)));
create policy factory_scope_insert on public.cutting_input_allocations as permissive for insert to authenticated with check ((factory_id = ( SELECT private.current_factory_id() AS current_factory_id)));
create policy factory_scope_select on public.cutting_input_allocations as permissive for select to authenticated using ((factory_id = ( SELECT private.current_factory_id() AS current_factory_id)));
create policy factory_scope_update on public.cutting_input_allocations as permissive for update to authenticated using ((factory_id = ( SELECT private.current_factory_id() AS current_factory_id))) with check ((factory_id = ( SELECT private.current_factory_id() AS current_factory_id)));
create policy factory_scope_delete on public.cutting_inputs as permissive for delete to authenticated using ((factory_id = ( SELECT private.current_factory_id() AS current_factory_id)));
create policy factory_scope_insert on public.cutting_inputs as permissive for insert to authenticated with check ((factory_id = ( SELECT private.current_factory_id() AS current_factory_id)));
create policy factory_scope_select on public.cutting_inputs as permissive for select to authenticated using ((factory_id = ( SELECT private.current_factory_id() AS current_factory_id)));
create policy factory_scope_update on public.cutting_inputs as permissive for update to authenticated using ((factory_id = ( SELECT private.current_factory_id() AS current_factory_id))) with check ((factory_id = ( SELECT private.current_factory_id() AS current_factory_id)));
create policy factory_scope_delete on public.cutting_operations as permissive for delete to authenticated using ((factory_id = ( SELECT private.current_factory_id() AS current_factory_id)));
create policy factory_scope_insert on public.cutting_operations as permissive for insert to authenticated with check ((factory_id = ( SELECT private.current_factory_id() AS current_factory_id)));
create policy factory_scope_select on public.cutting_operations as permissive for select to authenticated using ((factory_id = ( SELECT private.current_factory_id() AS current_factory_id)));
create policy factory_scope_update on public.cutting_operations as permissive for update to authenticated using ((factory_id = ( SELECT private.current_factory_id() AS current_factory_id))) with check ((factory_id = ( SELECT private.current_factory_id() AS current_factory_id)));
create policy factory_scope_delete on public.expense_categories as permissive for delete to authenticated using ((factory_id = ( SELECT private.current_factory_id() AS current_factory_id)));
create policy factory_scope_insert on public.expense_categories as permissive for insert to authenticated with check ((factory_id = ( SELECT private.current_factory_id() AS current_factory_id)));
create policy factory_scope_select on public.expense_categories as permissive for select to authenticated using ((factory_id = ( SELECT private.current_factory_id() AS current_factory_id)));
create policy factory_scope_update on public.expense_categories as permissive for update to authenticated using ((factory_id = ( SELECT private.current_factory_id() AS current_factory_id))) with check ((factory_id = ( SELECT private.current_factory_id() AS current_factory_id)));
create policy factory_scope_delete on public.expenses as permissive for delete to authenticated using ((factory_id = ( SELECT private.current_factory_id() AS current_factory_id)));
create policy factory_scope_insert on public.expenses as permissive for insert to authenticated with check ((factory_id = ( SELECT private.current_factory_id() AS current_factory_id)));
create policy factory_scope_select on public.expenses as permissive for select to authenticated using ((factory_id = ( SELECT private.current_factory_id() AS current_factory_id)));
create policy factory_scope_update on public.expenses as permissive for update to authenticated using ((factory_id = ( SELECT private.current_factory_id() AS current_factory_id))) with check ((factory_id = ( SELECT private.current_factory_id() AS current_factory_id)));
create policy factories_select_member on public.factories as permissive for select to authenticated using (( SELECT private.is_factory_member(factories.id) AS is_factory_member));
create policy memberships_owner_manager_select on public.factory_memberships as permissive for select to authenticated using (( SELECT private.is_factory_role(factory_memberships.factory_id, ARRAY['owner'::app_role, 'manager'::app_role]) AS is_factory_role));
create policy memberships_self_select on public.factory_memberships as permissive for select to authenticated using ((user_id = ( SELECT auth.uid() AS uid)));
create policy factory_scope_delete on public.inventory_layers as permissive for delete to authenticated using ((factory_id = ( SELECT private.current_factory_id() AS current_factory_id)));
create policy factory_scope_insert on public.inventory_layers as permissive for insert to authenticated with check ((factory_id = ( SELECT private.current_factory_id() AS current_factory_id)));
create policy factory_scope_select on public.inventory_layers as permissive for select to authenticated using ((factory_id = ( SELECT private.current_factory_id() AS current_factory_id)));
create policy factory_scope_update on public.inventory_layers as permissive for update to authenticated using ((factory_id = ( SELECT private.current_factory_id() AS current_factory_id))) with check ((factory_id = ( SELECT private.current_factory_id() AS current_factory_id)));
create policy factory_scope_delete on public.inventory_movements as permissive for delete to authenticated using ((factory_id = ( SELECT private.current_factory_id() AS current_factory_id)));
create policy factory_scope_insert on public.inventory_movements as permissive for insert to authenticated with check ((factory_id = ( SELECT private.current_factory_id() AS current_factory_id)));
create policy factory_scope_select on public.inventory_movements as permissive for select to authenticated using ((factory_id = ( SELECT private.current_factory_id() AS current_factory_id)));
create policy factory_scope_update on public.inventory_movements as permissive for update to authenticated using ((factory_id = ( SELECT private.current_factory_id() AS current_factory_id))) with check ((factory_id = ( SELECT private.current_factory_id() AS current_factory_id)));
create policy invoice_edits_insert on public.invoice_edits as permissive for insert to public with check ((factory_id = private.current_factory_id()));
create policy invoice_edits_select on public.invoice_edits as permissive for select to public using ((factory_id = private.current_factory_id()));
create policy factory_scope_delete on public.invoice_lines as permissive for delete to authenticated using ((factory_id = ( SELECT private.current_factory_id() AS current_factory_id)));
create policy factory_scope_insert on public.invoice_lines as permissive for insert to authenticated with check ((factory_id = ( SELECT private.current_factory_id() AS current_factory_id)));
create policy factory_scope_select on public.invoice_lines as permissive for select to authenticated using ((factory_id = ( SELECT private.current_factory_id() AS current_factory_id)));
create policy factory_scope_update on public.invoice_lines as permissive for update to authenticated using ((factory_id = ( SELECT private.current_factory_id() AS current_factory_id))) with check ((factory_id = ( SELECT private.current_factory_id() AS current_factory_id)));
create policy factory_scope_delete on public.invoices as permissive for delete to authenticated using ((factory_id = ( SELECT private.current_factory_id() AS current_factory_id)));
create policy factory_scope_insert on public.invoices as permissive for insert to authenticated with check ((factory_id = ( SELECT private.current_factory_id() AS current_factory_id)));
create policy factory_scope_select on public.invoices as permissive for select to authenticated using ((factory_id = ( SELECT private.current_factory_id() AS current_factory_id)));
create policy factory_scope_update on public.invoices as permissive for update to authenticated using ((factory_id = ( SELECT private.current_factory_id() AS current_factory_id))) with check ((factory_id = ( SELECT private.current_factory_id() AS current_factory_id)));
create policy factory_scope_delete on public.materials as permissive for delete to authenticated using ((factory_id = ( SELECT private.current_factory_id() AS current_factory_id)));
create policy factory_scope_insert on public.materials as permissive for insert to authenticated with check ((factory_id = ( SELECT private.current_factory_id() AS current_factory_id)));
create policy factory_scope_select on public.materials as permissive for select to authenticated using ((factory_id = ( SELECT private.current_factory_id() AS current_factory_id)));
create policy factory_scope_update on public.materials as permissive for update to authenticated using ((factory_id = ( SELECT private.current_factory_id() AS current_factory_id))) with check ((factory_id = ( SELECT private.current_factory_id() AS current_factory_id)));
create policy factory_scope_delete on public.model_fixed_cost_allocations as permissive for delete to authenticated using ((factory_id = ( SELECT private.current_factory_id() AS current_factory_id)));
create policy factory_scope_insert on public.model_fixed_cost_allocations as permissive for insert to authenticated with check ((factory_id = ( SELECT private.current_factory_id() AS current_factory_id)));
create policy factory_scope_select on public.model_fixed_cost_allocations as permissive for select to authenticated using ((factory_id = ( SELECT private.current_factory_id() AS current_factory_id)));
create policy factory_scope_update on public.model_fixed_cost_allocations as permissive for update to authenticated using ((factory_id = ( SELECT private.current_factory_id() AS current_factory_id))) with check ((factory_id = ( SELECT private.current_factory_id() AS current_factory_id)));
create policy factory_scope_delete on public.model_materials as permissive for delete to authenticated using ((factory_id = ( SELECT private.current_factory_id() AS current_factory_id)));
create policy factory_scope_insert on public.model_materials as permissive for insert to authenticated with check ((factory_id = ( SELECT private.current_factory_id() AS current_factory_id)));
create policy factory_scope_select on public.model_materials as permissive for select to authenticated using ((factory_id = ( SELECT private.current_factory_id() AS current_factory_id)));
create policy factory_scope_update on public.model_materials as permissive for update to authenticated using ((factory_id = ( SELECT private.current_factory_id() AS current_factory_id))) with check ((factory_id = ( SELECT private.current_factory_id() AS current_factory_id)));
create policy factory_scope_delete on public.model_variable_costs as permissive for delete to authenticated using ((factory_id = ( SELECT private.current_factory_id() AS current_factory_id)));
create policy factory_scope_insert on public.model_variable_costs as permissive for insert to authenticated with check ((factory_id = ( SELECT private.current_factory_id() AS current_factory_id)));
create policy factory_scope_select on public.model_variable_costs as permissive for select to authenticated using ((factory_id = ( SELECT private.current_factory_id() AS current_factory_id)));
create policy factory_scope_update on public.model_variable_costs as permissive for update to authenticated using ((factory_id = ( SELECT private.current_factory_id() AS current_factory_id))) with check ((factory_id = ( SELECT private.current_factory_id() AS current_factory_id)));
create policy factory_scope_delete on public.models as permissive for delete to authenticated using ((factory_id = ( SELECT private.current_factory_id() AS current_factory_id)));
create policy factory_scope_insert on public.models as permissive for insert to authenticated with check ((factory_id = ( SELECT private.current_factory_id() AS current_factory_id)));
create policy factory_scope_select on public.models as permissive for select to authenticated using ((factory_id = ( SELECT private.current_factory_id() AS current_factory_id)));
create policy factory_scope_update on public.models as permissive for update to authenticated using ((factory_id = ( SELECT private.current_factory_id() AS current_factory_id))) with check ((factory_id = ( SELECT private.current_factory_id() AS current_factory_id)));
create policy factory_scope_delete on public.money_accounts as permissive for delete to authenticated using ((factory_id = ( SELECT private.current_factory_id() AS current_factory_id)));
create policy factory_scope_insert on public.money_accounts as permissive for insert to authenticated with check ((factory_id = ( SELECT private.current_factory_id() AS current_factory_id)));
create policy factory_scope_select on public.money_accounts as permissive for select to authenticated using ((factory_id = ( SELECT private.current_factory_id() AS current_factory_id)));
create policy factory_scope_update on public.money_accounts as permissive for update to authenticated using ((factory_id = ( SELECT private.current_factory_id() AS current_factory_id))) with check ((factory_id = ( SELECT private.current_factory_id() AS current_factory_id)));
create policy factory_scope_delete on public.money_movements as permissive for delete to authenticated using ((factory_id = ( SELECT private.current_factory_id() AS current_factory_id)));
create policy factory_scope_insert on public.money_movements as permissive for insert to authenticated with check ((factory_id = ( SELECT private.current_factory_id() AS current_factory_id)));
create policy factory_scope_select on public.money_movements as permissive for select to authenticated using ((factory_id = ( SELECT private.current_factory_id() AS current_factory_id)));
create policy factory_scope_update on public.money_movements as permissive for update to authenticated using ((factory_id = ( SELECT private.current_factory_id() AS current_factory_id))) with check ((factory_id = ( SELECT private.current_factory_id() AS current_factory_id)));
create policy factory_scope_delete on public.opening_balances as permissive for delete to authenticated using ((factory_id = ( SELECT private.current_factory_id() AS current_factory_id)));
create policy factory_scope_insert on public.opening_balances as permissive for insert to authenticated with check ((factory_id = ( SELECT private.current_factory_id() AS current_factory_id)));
create policy factory_scope_select on public.opening_balances as permissive for select to authenticated using ((factory_id = ( SELECT private.current_factory_id() AS current_factory_id)));
create policy factory_scope_update on public.opening_balances as permissive for update to authenticated using ((factory_id = ( SELECT private.current_factory_id() AS current_factory_id))) with check ((factory_id = ( SELECT private.current_factory_id() AS current_factory_id)));
create policy profiles_self_insert on public.profiles as permissive for insert to authenticated with check ((id = ( SELECT auth.uid() AS uid)));
create policy profiles_self_select on public.profiles as permissive for select to authenticated using ((id = ( SELECT auth.uid() AS uid)));
create policy profiles_self_update on public.profiles as permissive for update to authenticated using ((id = ( SELECT auth.uid() AS uid))) with check ((id = ( SELECT auth.uid() AS uid)));
create policy factory_scope_delete on public.purchase_invoices as permissive for delete to authenticated using ((factory_id = ( SELECT private.current_factory_id() AS current_factory_id)));
create policy factory_scope_insert on public.purchase_invoices as permissive for insert to authenticated with check ((factory_id = ( SELECT private.current_factory_id() AS current_factory_id)));
create policy factory_scope_select on public.purchase_invoices as permissive for select to authenticated using ((factory_id = ( SELECT private.current_factory_id() AS current_factory_id)));
create policy factory_scope_update on public.purchase_invoices as permissive for update to authenticated using ((factory_id = ( SELECT private.current_factory_id() AS current_factory_id))) with check ((factory_id = ( SELECT private.current_factory_id() AS current_factory_id)));
create policy factory_scope_delete on public.purchase_lines as permissive for delete to authenticated using ((factory_id = ( SELECT private.current_factory_id() AS current_factory_id)));
create policy factory_scope_insert on public.purchase_lines as permissive for insert to authenticated with check ((factory_id = ( SELECT private.current_factory_id() AS current_factory_id)));
create policy factory_scope_select on public.purchase_lines as permissive for select to authenticated using ((factory_id = ( SELECT private.current_factory_id() AS current_factory_id)));
create policy factory_scope_update on public.purchase_lines as permissive for update to authenticated using ((factory_id = ( SELECT private.current_factory_id() AS current_factory_id))) with check ((factory_id = ( SELECT private.current_factory_id() AS current_factory_id)));
create policy factory_scope_delete on public.ready_lots as permissive for delete to authenticated using ((factory_id = ( SELECT private.current_factory_id() AS current_factory_id)));
create policy factory_scope_insert on public.ready_lots as permissive for insert to authenticated with check ((factory_id = ( SELECT private.current_factory_id() AS current_factory_id)));
create policy factory_scope_select on public.ready_lots as permissive for select to authenticated using ((factory_id = ( SELECT private.current_factory_id() AS current_factory_id)));
create policy factory_scope_update on public.ready_lots as permissive for update to authenticated using ((factory_id = ( SELECT private.current_factory_id() AS current_factory_id))) with check ((factory_id = ( SELECT private.current_factory_id() AS current_factory_id)));
create policy ready_transfers_insert on public.ready_transfers as permissive for insert to public with check ((factory_id = private.current_factory_id()));
create policy ready_transfers_select on public.ready_transfers as permissive for select to public using ((factory_id = private.current_factory_id()));
create policy return_damage_lots_delete on public.return_damage_lots as permissive for delete to authenticated using ((factory_id = private.current_factory_id()));
create policy return_damage_lots_insert on public.return_damage_lots as permissive for insert to authenticated with check ((factory_id = private.current_factory_id()));
create policy return_damage_lots_select on public.return_damage_lots as permissive for select to authenticated using ((factory_id = private.current_factory_id()));
create policy return_damage_lots_update on public.return_damage_lots as permissive for update to authenticated using ((factory_id = private.current_factory_id())) with check ((factory_id = private.current_factory_id()));
create policy factory_scope_delete on public.return_line_sale_ready_allocations as permissive for delete to public using ((factory_id = ( SELECT private.current_factory_id() AS current_factory_id)));
create policy factory_scope_insert on public.return_line_sale_ready_allocations as permissive for insert to public with check ((factory_id = ( SELECT private.current_factory_id() AS current_factory_id)));
create policy factory_scope_select on public.return_line_sale_ready_allocations as permissive for select to public using ((factory_id = ( SELECT private.current_factory_id() AS current_factory_id)));
create policy factory_scope_update on public.return_line_sale_ready_allocations as permissive for update to public using ((factory_id = ( SELECT private.current_factory_id() AS current_factory_id))) with check ((factory_id = ( SELECT private.current_factory_id() AS current_factory_id)));
create policy factory_scope_delete on public.return_lines as permissive for delete to authenticated using ((factory_id = ( SELECT private.current_factory_id() AS current_factory_id)));
create policy factory_scope_insert on public.return_lines as permissive for insert to authenticated with check ((factory_id = ( SELECT private.current_factory_id() AS current_factory_id)));
create policy factory_scope_select on public.return_lines as permissive for select to authenticated using ((factory_id = ( SELECT private.current_factory_id() AS current_factory_id)));
create policy factory_scope_update on public.return_lines as permissive for update to authenticated using ((factory_id = ( SELECT private.current_factory_id() AS current_factory_id))) with check ((factory_id = ( SELECT private.current_factory_id() AS current_factory_id)));
create policy factory_scope_delete on public.returns as permissive for delete to authenticated using ((factory_id = ( SELECT private.current_factory_id() AS current_factory_id)));
create policy factory_scope_insert on public.returns as permissive for insert to authenticated with check ((factory_id = ( SELECT private.current_factory_id() AS current_factory_id)));
create policy factory_scope_select on public.returns as permissive for select to authenticated using ((factory_id = ( SELECT private.current_factory_id() AS current_factory_id)));
create policy factory_scope_update on public.returns as permissive for update to authenticated using ((factory_id = ( SELECT private.current_factory_id() AS current_factory_id))) with check ((factory_id = ( SELECT private.current_factory_id() AS current_factory_id)));
create policy sale_discount_reversals_read on public.sale_discount_reversals as permissive for select to authenticated using (private.is_factory_member(factory_id));
create policy factory_scope_delete on public.sale_discounts as permissive for delete to public using ((factory_id = private.current_factory_id()));
create policy factory_scope_insert on public.sale_discounts as permissive for insert to public with check ((factory_id = private.current_factory_id()));
create policy factory_scope_select on public.sale_discounts as permissive for select to public using ((factory_id = private.current_factory_id()));
create policy factory_scope_update on public.sale_discounts as permissive for update to public using ((factory_id = private.current_factory_id())) with check ((factory_id = private.current_factory_id()));
create policy factory_scope_delete on public.sale_lines as permissive for delete to authenticated using ((factory_id = ( SELECT private.current_factory_id() AS current_factory_id)));
create policy factory_scope_insert on public.sale_lines as permissive for insert to authenticated with check ((factory_id = ( SELECT private.current_factory_id() AS current_factory_id)));
create policy factory_scope_select on public.sale_lines as permissive for select to authenticated using ((factory_id = ( SELECT private.current_factory_id() AS current_factory_id)));
create policy factory_scope_update on public.sale_lines as permissive for update to authenticated using ((factory_id = ( SELECT private.current_factory_id() AS current_factory_id))) with check ((factory_id = ( SELECT private.current_factory_id() AS current_factory_id)));
create policy factory_scope_delete on public.sale_ready_allocations as permissive for delete to authenticated using ((factory_id = ( SELECT private.current_factory_id() AS current_factory_id)));
create policy factory_scope_insert on public.sale_ready_allocations as permissive for insert to authenticated with check ((factory_id = ( SELECT private.current_factory_id() AS current_factory_id)));
create policy factory_scope_select on public.sale_ready_allocations as permissive for select to authenticated using ((factory_id = ( SELECT private.current_factory_id() AS current_factory_id)));
create policy factory_scope_update on public.sale_ready_allocations as permissive for update to authenticated using ((factory_id = ( SELECT private.current_factory_id() AS current_factory_id))) with check ((factory_id = ( SELECT private.current_factory_id() AS current_factory_id)));
create policy sale_return_reversals_read on public.sale_return_reversals as permissive for select to authenticated using (private.is_factory_member(factory_id));
create policy factory_scope_delete on public.sales as permissive for delete to authenticated using ((factory_id = ( SELECT private.current_factory_id() AS current_factory_id)));
create policy factory_scope_insert on public.sales as permissive for insert to authenticated with check ((factory_id = ( SELECT private.current_factory_id() AS current_factory_id)));
create policy factory_scope_select on public.sales as permissive for select to authenticated using ((factory_id = ( SELECT private.current_factory_id() AS current_factory_id)));
create policy factory_scope_update on public.sales as permissive for update to authenticated using ((factory_id = ( SELECT private.current_factory_id() AS current_factory_id))) with check ((factory_id = ( SELECT private.current_factory_id() AS current_factory_id)));
create policy factory_scope_delete on public.supplier_payment_allocations as permissive for delete to authenticated using ((factory_id = ( SELECT private.current_factory_id() AS current_factory_id)));
create policy factory_scope_insert on public.supplier_payment_allocations as permissive for insert to authenticated with check ((factory_id = ( SELECT private.current_factory_id() AS current_factory_id)));
create policy factory_scope_select on public.supplier_payment_allocations as permissive for select to authenticated using ((factory_id = ( SELECT private.current_factory_id() AS current_factory_id)));
create policy factory_scope_update on public.supplier_payment_allocations as permissive for update to authenticated using ((factory_id = ( SELECT private.current_factory_id() AS current_factory_id))) with check ((factory_id = ( SELECT private.current_factory_id() AS current_factory_id)));
create policy factory_scope_delete on public.supplier_payments as permissive for delete to authenticated using ((factory_id = ( SELECT private.current_factory_id() AS current_factory_id)));
create policy factory_scope_insert on public.supplier_payments as permissive for insert to authenticated with check ((factory_id = ( SELECT private.current_factory_id() AS current_factory_id)));
create policy factory_scope_select on public.supplier_payments as permissive for select to authenticated using ((factory_id = ( SELECT private.current_factory_id() AS current_factory_id)));
create policy factory_scope_update on public.supplier_payments as permissive for update to authenticated using ((factory_id = ( SELECT private.current_factory_id() AS current_factory_id))) with check ((factory_id = ( SELECT private.current_factory_id() AS current_factory_id)));
create policy supplier_return_lines_delete on public.supplier_return_lines as permissive for delete to authenticated using ((factory_id = private.current_factory_id()));
create policy supplier_return_lines_insert on public.supplier_return_lines as permissive for insert to authenticated with check ((factory_id = private.current_factory_id()));
create policy supplier_return_lines_select on public.supplier_return_lines as permissive for select to authenticated using ((factory_id = private.current_factory_id()));
create policy supplier_return_lines_update on public.supplier_return_lines as permissive for update to authenticated using ((factory_id = private.current_factory_id())) with check ((factory_id = private.current_factory_id()));
create policy supplier_returns_delete on public.supplier_returns as permissive for delete to authenticated using ((factory_id = private.current_factory_id()));
create policy supplier_returns_insert on public.supplier_returns as permissive for insert to authenticated with check ((factory_id = private.current_factory_id()));
create policy supplier_returns_select on public.supplier_returns as permissive for select to authenticated using ((factory_id = private.current_factory_id()));
create policy supplier_returns_update on public.supplier_returns as permissive for update to authenticated using ((factory_id = private.current_factory_id())) with check ((factory_id = private.current_factory_id()));
create policy factory_scope_delete on public.suppliers as permissive for delete to authenticated using ((factory_id = ( SELECT private.current_factory_id() AS current_factory_id)));
create policy factory_scope_insert on public.suppliers as permissive for insert to authenticated with check ((factory_id = ( SELECT private.current_factory_id() AS current_factory_id)));
create policy factory_scope_select on public.suppliers as permissive for select to authenticated using ((factory_id = ( SELECT private.current_factory_id() AS current_factory_id)));
create policy factory_scope_update on public.suppliers as permissive for update to authenticated using ((factory_id = ( SELECT private.current_factory_id() AS current_factory_id))) with check ((factory_id = ( SELECT private.current_factory_id() AS current_factory_id)));
create policy factory_scope_delete on public.wip_lots as permissive for delete to authenticated using ((factory_id = ( SELECT private.current_factory_id() AS current_factory_id)));
create policy factory_scope_insert on public.wip_lots as permissive for insert to authenticated with check ((factory_id = ( SELECT private.current_factory_id() AS current_factory_id)));
create policy factory_scope_select on public.wip_lots as permissive for select to authenticated using ((factory_id = ( SELECT private.current_factory_id() AS current_factory_id)));
create policy factory_scope_update on public.wip_lots as permissive for update to authenticated using ((factory_id = ( SELECT private.current_factory_id() AS current_factory_id))) with check ((factory_id = ( SELECT private.current_factory_id() AS current_factory_id)));
