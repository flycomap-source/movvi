-- =====================================================================
-- Movvi+ — cada entregador só mexe no que é dele
--  * entregas/<uid>/... de OUTRA pessoa: só a central (ou acesso à central).
--    O comércio liberado pode ver e atualizar entregas/*/pedidos (acompanha
--    as entregas da loja, marca nota/receita/troco), mas não criar nem apagar.
--  * cadastros e dinheiro da central (equipe, comércios, configurações,
--    vales, acertos, faturas): todos liberados leem, só a central altera.
-- =====================================================================
create or replace function public.eh_comercio() returns boolean
language sql stable security definer set search_path = public as $$
  select exists (select 1 from public.docs
    where path = 'vinculos/' || auth.uid()::text
      and coalesce(data->>'ativo','true') <> 'false' and data->>'tipo' = 'comercio')
$$;
revoke all on function public.eh_comercio() from public, anon;
grant execute on function public.eh_comercio() to authenticated;

create or replace function public.entrega_de_outro(p text) returns boolean
language sql stable set search_path = public as $$
  select p like 'entregas/%' and split_part(p, '/', 2) <> coalesce(auth.uid()::text, '')
$$;

create or replace function public.so_central_altera(p text) returns boolean
language sql immutable as $$
  select p like 'equipe/%' or p like 'comercios/%' or p like 'config/%' or p like 'vales/%'
      or p like 'acertos/%' or p like 'faturasDecisoes/%'
$$;

-- leitura: igual antes, menos as entregas de outra pessoa (comércio vê os pedidos)
drop policy if exists docs_aprovado_ler on public.docs;
create policy docs_aprovado_ler on public.docs for select to authenticated
  using (public.doc_aprovado() and not public.doc_privado_de_outro(path)
         and (public.acesso_central() or (
              not public.doc_sensivel(path) and not public.cliente_de_outro(path)
              and (not public.entrega_de_outro(path) or (path like 'entregas/%/pedidos/%' and public.eh_comercio())))));

drop policy if exists docs_aprovado_inserir on public.docs;
create policy docs_aprovado_inserir on public.docs for insert to authenticated
  with check (public.doc_aprovado() and not public.doc_privado_de_outro(path) and path not like 'vinculos/%'
              and (public.acesso_central() or (
                   not public.doc_sensivel(path) and not public.cliente_de_outro(path)
                   and not public.entrega_de_outro(path) and not public.so_central_altera(path))));

drop policy if exists docs_aprovado_mudar on public.docs;
create policy docs_aprovado_mudar on public.docs for update to authenticated
  using (public.doc_aprovado() and not public.doc_privado_de_outro(path) and path not like 'vinculos/%'
         and (public.acesso_central() or (
              not public.doc_sensivel(path) and not public.cliente_de_outro(path) and not public.so_central_altera(path)
              and (not public.entrega_de_outro(path) or (path like 'entregas/%/pedidos/%' and public.eh_comercio())))))
  with check (public.doc_aprovado() and not public.doc_privado_de_outro(path) and path not like 'vinculos/%'
         and (public.acesso_central() or (
              not public.doc_sensivel(path) and not public.cliente_de_outro(path) and not public.so_central_altera(path)
              and (not public.entrega_de_outro(path) or (path like 'entregas/%/pedidos/%' and public.eh_comercio())))));

drop policy if exists docs_aprovado_apagar on public.docs;
create policy docs_aprovado_apagar on public.docs for delete to authenticated
  using (public.doc_aprovado() and not public.doc_privado_de_outro(path) and path not like 'vinculos/%'
         and (public.acesso_central() or (
              not public.doc_sensivel(path) and not public.cliente_de_outro(path)
              and not public.entrega_de_outro(path) and not public.so_central_altera(path))));
