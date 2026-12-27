-- =====================================================================
-- Movvi+ — DESFAZ a 016 e a 017: volta as regras de antes (008 + 014) e o
-- link público das fotos. Nenhum dado é apagado. O app novo continua
-- funcionando: as funções de consulta ficam no banco.
-- Atenção: isto reabre os dados de clientes para todos os liberados.
-- =====================================================================
begin;

update storage.buckets set public = true where id = 'fotos';

create or replace function public.doc_sensivel(p text) returns boolean
language sql immutable as $$
  select p like 'clientes/%'
      or p like 'senhas/%'
      or p like 'acessos/%'
      or p like 'pixClientes/%'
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

drop policy if exists docs_chat_par_ler on public.docs;
drop policy if exists docs_chat_par_inserir on public.docs;
drop policy if exists docs_chat_par_mudar on public.docs;

drop policy if exists fotos_listar on storage.objects;
create policy fotos_listar on storage.objects for select to authenticated
  using (bucket_id = 'fotos' and public.doc_aprovado());

drop policy if exists clientes_uso on public.clientes;
create policy clientes_uso on public.clientes for select to authenticated using (public.meu_papel() in ('entregador','comercio'));

commit;

select 'Regras anteriores restauradas.' as resultado;
