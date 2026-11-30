-- =====================================================================
-- Movvi+ — rua → bairro aprendido do histórico de entregas
-- Ex.: "José Marciano Pinto 218" → "Loteamento Setúbal"
-- =====================================================================

-- nome da rua sem tipo (Rua/Av...), sem número e sem acento: "Rua José Marciano Pinto, 218" → "jose marciano pinto"
create or replace function public.norm_rua(e text) returns text
language plpgsql immutable as $$
declare s text;
begin
  s := lower(coalesce(e,''));
  s := translate(s,'áàâãäéèêëíìîïóòôõöúùûüç','aaaaaeeeeiiiiooooouuuuc');
  s := regexp_replace(s,'^\s*(rua|r|av|avenida|travessa|trav|tv|alameda|al|praca|pc|rodovia|rod|estrada|beco)\s*[\.:]?\s+','');
  s := regexp_replace(s,'(,|\s(n|no|nº|n°|num|numero)\s*\.?\s*\d|\d).*$','');
  s := regexp_replace(s,'[^a-z ]',' ','g');
  s := regexp_replace(btrim(s),'\s+',' ','g');
  return case when length(s) >= 4 then s end;
end $$;

create table if not exists public.ruas_bairros (
  rua    text not null,
  bairro text not null,
  n      int  not null default 1,
  ult    timestamptz not null default now(),   -- última vez: em empate vale a correção mais recente
  primary key (rua, bairro)
);
alter table public.ruas_bairros enable row level security;   -- só pelas funções abaixo

-- aprende com cada entrega lançada (ou quando muda o endereço/bairro)
create or replace function public.aprender_rua_bairro() returns trigger
language plpgsql security definer set search_path = public as $$
declare r text; b text;
begin
  if not (new.path like 'entregas/%/pedidos/%' or new.path like 'pedidos/%' or new.path like 'lojas/%/pedidos/%') then return new; end if;
  r := public.norm_rua(new.data->>'endereco');
  b := btrim(coalesce(new.data->>'bairro',''));
  if r is null or b = '' then return new; end if;
  if tg_op = 'UPDATE' and old.data->>'endereco' is not distinct from new.data->>'endereco'
     and old.data->>'bairro' is not distinct from new.data->>'bairro' then return new; end if;
  insert into public.ruas_bairros(rua, bairro, n, ult) values (r, b, 1, now())
  on conflict (rua, bairro) do update set n = public.ruas_bairros.n + 1, ult = now();
  return new;
end $$;

drop trigger if exists docs_aprender_rua_bairro on public.docs;
create trigger docs_aprender_rua_bairro after insert or update on public.docs
  for each row execute function public.aprender_rua_bairro();

-- bairro mais usado para a rua do endereço digitado
create or replace function public.bairro_da_rua(p_end text) returns text
language sql stable security definer set search_path = public as $$
  select case when public.doc_aprovado() then
    (select bairro from public.ruas_bairros where rua = public.norm_rua(p_end) order by n desc, ult desc limit 1) end
$$;
revoke all on function public.bairro_da_rua(text) from public, anon;
grant execute on function public.bairro_da_rua(text) to authenticated;

-- varredura de todo o histórico (roda uma vez)
insert into public.ruas_bairros(rua, bairro, n)
select public.norm_rua(data->>'endereco'), btrim(data->>'bairro'), count(*)
from public.docs
where (path like 'entregas/%/pedidos/%' or path like 'pedidos/%' or path like 'lojas/%/pedidos/%')
  and public.norm_rua(data->>'endereco') is not null and btrim(coalesce(data->>'bairro','')) <> ''
group by 1, 2
on conflict (rua, bairro) do update set n = excluded.n;
