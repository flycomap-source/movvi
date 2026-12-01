-- =====================================================================
-- Movvi+ — rua → bairro, versão 2
-- 1) "Rua das Hortências" = "Rua Hortências" (tira da/das/do/dos/de do começo)
-- 2) "CENTRO", "Centro" e "centro" contam como o mesmo bairro
-- =====================================================================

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
  s := regexp_replace(s,'^(da|das|do|dos|de) ','');
  return case when length(s) >= 4 then s end;
end $$;

-- refaz as chaves com a regra nova, somando as contagens (mantém as correções manuais)
create temp table rb_tmp as
  select public.norm_rua(rua) rua, bairro, sum(n)::int n, max(ult) ult
  from public.ruas_bairros where public.norm_rua(rua) is not null group by 1, 2;
delete from public.ruas_bairros;
insert into public.ruas_bairros(rua, bairro, n, ult) select rua, bairro, n, ult from rb_tmp;
drop table rb_tmp;

-- bairro mais usado para a rua, sem diferenciar maiúsculas; devolve a grafia mais usada
create or replace function public.bairro_da_rua(p_end text) returns text
language sql stable security definer set search_path = public as $$
  select case when public.doc_aprovado() then (
    select (array_agg(bairro order by n desc, ult desc))[1]
    from public.ruas_bairros where rua = public.norm_rua(p_end)
    group by lower(translate(bairro,'áàâãäéèêëíìîïóòôõöúùûüç','aaaaaeeeeiiiiooooouuuuc'))
    order by sum(n) desc, max(ult) desc limit 1) end
$$;
revoke all on function public.bairro_da_rua(text) from public, anon;
grant execute on function public.bairro_da_rua(text) to authenticated;

-- conferência
select rua, string_agg(bairro||':'||n, ', ' order by n desc) from public.ruas_bairros
where rua in ('hortencias','camelias','jose marciano pinto','sao jose') group by rua;
