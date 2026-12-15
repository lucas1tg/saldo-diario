-- Execute este arquivo no SQL Editor do seu projeto Supabase.
create extension if not exists pgcrypto;

create table if not exists public.wallets (
 id uuid primary key default gen_random_uuid(),
 name text not null,
 invite_code text not null unique default upper(substr(encode(gen_random_bytes(8),'hex'),1,10)),
 created_by uuid not null references auth.users(id),
 created_at timestamptz not null default now()
);
create table if not exists public.wallet_members (
 wallet_id uuid not null references public.wallets(id) on delete cascade,
 user_id uuid not null references auth.users(id) on delete cascade,
 joined_at timestamptz not null default now(),
 primary key(wallet_id,user_id),
 unique(user_id)
);
create table if not exists public.monthly_budgets (
 id uuid primary key default gen_random_uuid(),
 wallet_id uuid not null references public.wallets(id) on delete cascade,
 month text not null check(month ~ '^\\d{4}-\\d{2}$'),
 total_amount numeric(12,2) not null check(total_amount>0),
 created_by uuid not null references auth.users(id),
 daily_divisor integer not null default 30 check(daily_divisor between 1 and 31),
 start_day integer not null default 1 check(start_day between 1 and 31),
 created_at timestamptz not null default now(),

);
create table if not exists public.expenses (
 id uuid primary key default gen_random_uuid(),
 wallet_id uuid not null references public.wallets(id) on delete cascade,
 spent_on date not null,
 amount numeric(12,2) not null check(amount>0),
 created_by uuid not null references auth.users(id),
 created_by_email text,
 created_at timestamptz not null default now()
);

alter table public.wallets enable row level security;
alter table public.wallet_members enable row level security;
alter table public.monthly_budgets enable row level security;
alter table public.expenses enable row level security;

create or replace function public.is_wallet_member(wid uuid)
returns boolean language sql stable security definer set search_path=public
as $$ select exists(select 1 from public.wallet_members where wallet_id=wid and user_id=auth.uid()); $$;

create policy "members read wallets" on public.wallets for select using(public.is_wallet_member(id));
create policy "members read membership" on public.wallet_members for select using(user_id=auth.uid() or public.is_wallet_member(wallet_id));
create policy "members read budgets" on public.monthly_budgets for select using(public.is_wallet_member(wallet_id));
create policy "members insert budgets" on public.monthly_budgets for insert with check(public.is_wallet_member(wallet_id) and created_by=auth.uid());
create policy "members update budgets" on public.monthly_budgets for update using(public.is_wallet_member(wallet_id)) with check(public.is_wallet_member(wallet_id));
create policy "members read expenses" on public.expenses for select using(public.is_wallet_member(wallet_id));
create policy "members insert expenses" on public.expenses for insert with check(public.is_wallet_member(wallet_id) and created_by=auth.uid());
create policy "members delete expenses" on public.expenses for delete using(public.is_wallet_member(wallet_id));
create policy "members update expenses" on public.expenses for update using(public.is_wallet_member(wallet_id)) with check(public.is_wallet_member(wallet_id));
create policy "members delete budgets" on public.monthly_budgets for delete using(public.is_wallet_member(wallet_id));

create or replace function public.create_wallet(p_name text)
returns jsonb language plpgsql security definer set search_path=public
as $$
declare w public.wallets;
begin
 if auth.uid() is null then raise exception 'Faça login primeiro.'; end if;
 if exists(select 1 from public.wallet_members where user_id=auth.uid()) then raise exception 'Esta conta já está vinculada a um controle.'; end if;
 insert into public.wallets(name,created_by) values(coalesce(nullif(trim(p_name),''),'Meu controle'),auth.uid()) returning * into w;
 insert into public.wallet_members(wallet_id,user_id) values(w.id,auth.uid());
 return jsonb_build_object('id',w.id,'name',w.name,'invite_code',w.invite_code);
end; $$;

create or replace function public.join_wallet(p_code text)
returns jsonb language plpgsql security definer set search_path=public
as $$
declare w public.wallets;
begin
 if auth.uid() is null then raise exception 'Faça login primeiro.'; end if;
 if exists(select 1 from public.wallet_members where user_id=auth.uid()) then raise exception 'Esta conta já está vinculada a um controle.'; end if;
 select * into w from public.wallets where invite_code=upper(trim(p_code));
 if w.id is null then raise exception 'Código de convite inválido.'; end if;
 if (select count(*) from public.wallet_members where wallet_id=w.id)>=2 then raise exception 'Este controle já possui dois usuários.'; end if;
 insert into public.wallet_members(wallet_id,user_id) values(w.id,auth.uid());
 return jsonb_build_object('id',w.id,'name',w.name,'invite_code',w.invite_code);
end; $$;

grant execute on function public.create_wallet(text) to authenticated;
grant execute on function public.join_wallet(text) to authenticated;

-- Permissões SQL necessárias; as políticas RLS continuam limitando quais linhas cada usuário pode acessar.
grant select on table public.wallet_members, public.wallets to authenticated;
grant select, insert, update, delete on table public.monthly_budgets to authenticated;
grant select, insert, update, delete on table public.expenses to authenticated;

-- Realtime: habilite as tabelas monthly_budgets e expenses em Database > Publications.
