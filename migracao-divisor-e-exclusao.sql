-- Execute uma única vez no SQL Editor do Supabase.
-- Mantém 30 como padrão para todos os orçamentos já existentes.
alter table public.monthly_budgets
  add column if not exists daily_divisor integer not null default 30;

alter table public.monthly_budgets
  add column if not exists start_day integer not null default 1;

alter table public.monthly_budgets
  drop constraint if exists monthly_budgets_daily_divisor_check;

alter table public.monthly_budgets
  drop constraint if exists monthly_budgets_start_day_check;
alter table public.monthly_budgets
  add constraint monthly_budgets_start_day_check check (start_day between 1 and 31);

alter table public.monthly_budgets
  add constraint monthly_budgets_daily_divisor_check
  check (daily_divisor between 1 and 31);

-- Permite que os dois membros do controle excluam despesas lançadas por engano.
drop policy if exists "members delete expenses" on public.expenses;
create policy "members delete expenses"
  on public.expenses
  for delete
  using (public.is_wallet_member(wallet_id));

grant delete on table public.expenses to authenticated;
