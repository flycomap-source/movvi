-- =====================================================================
-- Movvi+ — OPCIONAL, só se o Anderson decidir: o entregador deixa de receber
-- a cópia da base inteira de clientes.
-- Hoje a central copia todos os clientes para a área de cada entregador, e o
-- app usa essa cópia para completar a comanda. Com esta regra ele continua
-- vendo os clientes das entregas dele, mas a comanda não se completa sozinha
-- pelo endereço. As cópias ficam no banco, só invisíveis para ele.
-- PARA DESFAZER: drop policy if exists docs_sem_copia_base on public.docs;
-- =====================================================================
-- "restrictive": vale junto com todas as outras regras de leitura, em vez de somar mais uma permissão
drop policy if exists docs_sem_copia_base on public.docs;
create policy docs_sem_copia_base on public.docs as restrictive for select to authenticated
  using (not (path like 'entregas/%/clientes/%' and coalesce(data->>'daBase', '') = 'true')
         or (select public.acesso_central()));

select 'Pronto: entregador sem a cópia da base.' as resultado;
