-- حالة البضاعة عند إلغاء الفاتورة: «ما خرجتش» + «تالفة».
-- 1) قيمة جديدة في الـ enum (لازم تتنفذ لوحدها خارج أي معاملة)
-- 2) توسيع قيد return_lines اللي كان بيسمح بـ good_ready و repair بس
alter type public.return_line_outcome add value if not exists 'never_left';

alter table public.return_lines drop constraint if exists return_lines_v1_outcome_check;
alter table public.return_lines add constraint return_lines_v1_outcome_check
  check (outcome::text = any (array['good_ready','repair','scrap','never_left']));
