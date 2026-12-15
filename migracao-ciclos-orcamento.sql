-- Permite registrar mais de um orçamento no mesmo mês.
-- Cada lançamento mantém seu próprio ciclo de créditos diários.
alter table public.monthly_budgets
  drop constraint if exists monthly_budgets_wallet_id_month_key;
