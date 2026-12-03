-- =====================================================================
-- Movvi+ — mesmas regras de 011/012/013, mais rápidas: as funções sem
-- parâmetro (quem sou eu) são calculadas uma vez por consulta, não por linha.
-- =====================================================================
create or replace function public.pedido_do_meu_comercio(d jsonb, meu text) returns boolean
language sql stable set search_path = public as $$
  select coalesce(d->'origem'->>'lojaUid','') = coalesce(auth.uid()::text,'-')
      or public.loja_sou_eu(d->>'coletaEmpresa', meu)
      or (d->>'tipoServico' = 'transferencia' and (
            public.loja_sou_eu(d->>'transfDe', meu) or public.loja_sou_eu(d->>'transfPara', meu)
         or public.loja_sou_eu(d->>'cliente', meu)  or public.loja_sou_eu(d->>'endereco', meu)))
$$;

drop policy if exists docs_aprovado_ler on public.docs;
create policy docs_aprovado_ler on public.docs for select to authenticated
  using ((select public.doc_aprovado()) and not public.doc_privado_de_outro(path)
         and ((select public.acesso_central()) or (
              not public.doc_sensivel(path) and not public.cliente_de_outro(path)
              and (not public.entrega_de_outro(path)
                   or (path like 'entregas/%/pedidos/%' and (select public.eh_comercio())
                       and public.pedido_do_meu_comercio(data, (select public.meu_nome_comercio())))))));

drop policy if exists docs_aprovado_inserir on public.docs;
create policy docs_aprovado_inserir on public.docs for insert to authenticated
  with check ((select public.doc_aprovado()) and not public.doc_privado_de_outro(path) and path not like 'vinculos/%'
              and ((select public.acesso_central()) or (
                   not public.doc_sensivel(path) and not public.cliente_de_outro(path)
                   and not public.entrega_de_outro(path) and not public.so_central_altera(path))));

drop policy if exists docs_aprovado_mudar on public.docs;
create policy docs_aprovado_mudar on public.docs for update to authenticated
  using ((select public.doc_aprovado()) and not public.doc_privado_de_outro(path) and path not like 'vinculos/%'
         and ((select public.acesso_central()) or (
              not public.doc_sensivel(path) and not public.cliente_de_outro(path) and not public.so_central_altera(path)
              and (not public.entrega_de_outro(path)
                   or (path like 'entregas/%/pedidos/%' and (select public.eh_comercio())
                       and public.pedido_do_meu_comercio(data, (select public.meu_nome_comercio())))))))
  with check ((select public.doc_aprovado()) and not public.doc_privado_de_outro(path) and path not like 'vinculos/%'
         and ((select public.acesso_central()) or (
              not public.doc_sensivel(path) and not public.cliente_de_outro(path) and not public.so_central_altera(path)
              and (not public.entrega_de_outro(path)
                   or (path like 'entregas/%/pedidos/%' and (select public.eh_comercio())
                       and public.pedido_do_meu_comercio(data, (select public.meu_nome_comercio())))))));

drop policy if exists docs_aprovado_apagar on public.docs;
create policy docs_aprovado_apagar on public.docs for delete to authenticated
  using ((select public.doc_aprovado()) and not public.doc_privado_de_outro(path) and path not like 'vinculos/%'
         and ((select public.acesso_central()) or (
              not public.doc_sensivel(path) and not public.cliente_de_outro(path)
              and not public.entrega_de_outro(path) and not public.so_central_altera(path))));
