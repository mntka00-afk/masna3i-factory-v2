-- حالات البضاعة عند إلغاء الفاتورة:
--   good_ready / never_left  = قابلة للبيع → ترجع للجاهز (READY)
--   repair / scrap / discounted_sale = مش للبيع → لوط تالف
--   lost                     = مفقودة/تالفة نهائيًا → مفيش قطع ترجع
-- 1) قيم جديدة في الـ enum (لازم تتنفذ لوحدها خارج أي معاملة)
alter type public.return_line_outcome add value if not exists 'never_left';
alter type public.return_line_outcome add value if not exists 'lost';

-- 2) توسيع قيد return_lines اللي كان بيسمح بـ good_ready و repair بس
alter table public.return_lines drop constraint if exists return_lines_v1_outcome_check;
alter table public.return_lines add constraint return_lines_v1_outcome_check
  check (outcome::text = any (array['good_ready','repair','scrap','never_left','lost']));
