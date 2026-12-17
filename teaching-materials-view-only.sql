-- Run once in Supabase SQL Editor.
-- Adds the 'student_view' (學生僅能檢視，不可下載) audience option to teaching_materials.

do $$
declare
  c record;
begin
  for c in
    select conname
    from pg_constraint
    where conrelid = 'public.teaching_materials'::regclass
      and contype = 'c'
      and (
        pg_get_constraintdef(oid) ilike '%audience%'
        or pg_get_constraintdef(oid) ilike '%storage_bucket%'
      )
  loop
    execute format('alter table public.teaching_materials drop constraint if exists %I', c.conname);
  end loop;
end $$;

alter table public.teaching_materials
  add constraint teaching_materials_audience_check
    check (audience in ('student', 'student_view', 'teacher')),
  add constraint teaching_materials_storage_bucket_check
    check (storage_bucket in ('learning-materials', 'teacher-materials')),
  add constraint teaching_materials_bucket_match_check
    check (
      (audience in ('student', 'student_view') and is_published = true and storage_bucket = 'learning-materials')
      or (storage_bucket = 'teacher-materials' and (audience = 'teacher' or is_published = false))
    );

drop index if exists public.teaching_materials_student_browse;
create index if not exists teaching_materials_student_browse
  on public.teaching_materials (grade, subject, title)
  where audience in ('student', 'student_view') and is_published = true;

drop policy if exists teaching_materials_student_read on public.teaching_materials;
create policy teaching_materials_student_read
  on public.teaching_materials for select to anon, authenticated
  using (audience in ('student', 'student_view') and is_published = true);
