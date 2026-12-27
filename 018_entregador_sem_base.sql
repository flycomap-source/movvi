-- =====================================================================
-- Movvi+ — OPCIONAL, só se o Anderson decidir: o entregador deixa de receber
-- a cópia da base inteira de clientes.
-- Hoje a central copia todos os clientes para a área de cada entregador, e o
-- app usa essa cópia para completar a comanda. Com esta regra ele continua
-- vendo os clientes das entregas dele, mas a comanda não se completa sozinha
-- pelo endereço. As cópias ficam no banco, só invisíveis para ele.
-- PARA DESFAZER: rode de novo só o trecho docs_proprios_ler do arquivo 004.
-- =====================================================================
drop policy if exists docs_proprios_ler on public.docs;
create policy docs_proprios_ler on public.docs for select to authenticated
  using (auth.uid() is not null
         and (path like '%/' || auth.uid()::text or path like '%/' || auth.uid()::text || '/%')
         and not (path like 'entregas/%/clientes/%' and coalesce(data->>'daBase', '') = 'true'));

select 'Pronto: entregador sem a cópia da base.' as resultado;
