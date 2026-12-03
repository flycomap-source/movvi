-- =====================================================================
-- Movvi+ — o comércio só vê (e atualiza) as entregas da própria loja
-- Mesma regra do app (ehDoMeuComercio): nome da coleta = nome do comércio
-- (sem acento, maiúsculas, espaços e zeros à esquerda); transferência: as
-- duas lojas ("Loja 41" = Farmácia Canaã 41); ou pedido feito pela loja.
-- =====================================================================
create or replace function public.chave_nome_com(x text) returns text
language sql immutable as $$
  select regexp_replace(
           regexp_replace(lower(translate(coalesce(x,''),
             'ÁÀÂÃÄáàâãäÉÈÊËéèêëÍÌÎÏíìîïÓÒÔÕÖóòôõöÚÙÛÜúùûüÇçÑñ',
             'AAAAAaaaaaEEEEeeeeIIIIiiiiOOOOOoooooUUUUuuuuCcNn')), '[^a-z0-9]', '', 'g'),
           '(^|[a-z])0+([0-9])', '\1\2', 'g')
$$;

create or replace function public.meu_nome_comercio() returns text
language sql stable security definer set search_path = public as $$
  select data->>'nome' from public.docs
  where path = 'vinculos/' || auth.uid()::text
    and coalesce(data->>'ativo','true') <> 'false' and data->>'tipo' = 'comercio'
$$;
revoke all on function public.meu_nome_comercio() from public, anon;
grant execute on function public.meu_nome_comercio() to authenticated;

create or replace function public.loja_sou_eu(x text, meu text) returns boolean
language sql immutable as $$
  select coalesce(trim(x),'') <> '' and coalesce(meu,'') <> '' and (
    public.chave_nome_com(x) = public.chave_nome_com(meu)
    or ( substring(x from '[0-9]+') is not null and substring(meu from '[0-9]+') is not null
         and substring(x from '[0-9]+')::numeric = substring(meu from '[0-9]+')::numeric
         and public.chave_nome_com(meu) like '%canaa%'
         and (x ~* '^\s*loja\M' or public.chave_nome_com(x) like '%canaa%') ))
$$;

create or replace function public.pedido_do_meu_comercio(d jsonb) returns boolean
language sql stable set search_path = public as $$
  select coalesce(d->'origem'->>'lojaUid','') = coalesce(auth.uid()::text,'-')
      or public.loja_sou_eu(d->>'coletaEmpresa', public.meu_nome_comercio())
      or (d->>'tipoServico' = 'transferencia' and (
            public.loja_sou_eu(d->>'transfDe', public.meu_nome_comercio())
         or public.loja_sou_eu(d->>'transfPara', public.meu_nome_comercio())
         or public.loja_sou_eu(d->>'cliente', public.meu_nome_comercio())
         or public.loja_sou_eu(d->>'endereco', public.meu_nome_comercio())))
$$;

-- regras: troca "comércio vê entregas/*/pedidos" por "comércio vê os pedidos da loja dele"
drop policy if exists docs_aprovado_ler on public.docs;
create policy docs_aprovado_ler on public.docs for select to authenticated
  using (public.doc_aprovado() and not public.doc_privado_de_outro(path)
         and (public.acesso_central() or (
              not public.doc_sensivel(path) and not public.cliente_de_outro(path)
              and (not public.entrega_de_outro(path)
                   or (path like 'entregas/%/pedidos/%' and public.eh_comercio() and public.pedido_do_meu_comercio(data))))));

drop policy if exists docs_aprovado_mudar on public.docs;
create policy docs_aprovado_mudar on public.docs for update to authenticated
  using (public.doc_aprovado() and not public.doc_privado_de_outro(path) and path not like 'vinculos/%'
         and (public.acesso_central() or (
              not public.doc_sensivel(path) and not public.cliente_de_outro(path) and not public.so_central_altera(path)
              and (not public.entrega_de_outro(path)
                   or (path like 'entregas/%/pedidos/%' and public.eh_comercio() and public.pedido_do_meu_comercio(data))))))
  with check (public.doc_aprovado() and not public.doc_privado_de_outro(path) and path not like 'vinculos/%'
         and (public.acesso_central() or (
              not public.doc_sensivel(path) and not public.cliente_de_outro(path) and not public.so_central_altera(path)
              and (not public.entrega_de_outro(path)
                   or (path like 'entregas/%/pedidos/%' and public.eh_comercio() and public.pedido_do_meu_comercio(data))))));
