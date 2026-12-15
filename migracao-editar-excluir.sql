-- Permite editar despesas e excluir orçamentos mantendo RLS habilitado.
drop policy if exists "members update expenses" on public.expenses;
create policy "members update expenses" on public.expenses
for update using (public.is_wallet_member(wallet_id))
with check (public.is_wallet_member(wallet_id));

drop policy if exists "members delete budgets" on public.monthly_budgets;
create policy "members delete budgets" on public.monthly_budgets
for delete using (public.is_wallet_member(wallet_id));

grant update on table public.expenses to authenticated;
grant delete on table public.monthly_budgets to authenticated;
