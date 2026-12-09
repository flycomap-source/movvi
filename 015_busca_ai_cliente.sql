-- =====================================================================
-- Movvi+ — Busca aí: cliente liberado (vínculo tipo "cliente") NÃO é
-- "aprovado" para o resto do sistema. Ele só usa o que é dele
-- (lojas/<uid>/pedidos, buscaPerfil/<uid>, vinculos/<uid>) e o config/*
-- (regras docs_proprios_* e docs_config, que já existem).
-- A confirmação do Pix (buscaPix/*) só a central grava.
-- =====================================================================
create or replace function public.doc_aprovado() returns boolean
language sql stable security definer set search_path = public as $$
  select public.sou_central() or exists (
    select 1 from public.docs
    where path = 'vinculos/' || auth.uid()::text
      and coalesce(data->>'ativo', 'true') <> 'false'
      and coalesce(data->>'tipo', '') <> 'cliente')
$$;

create or replace function public.so_central_altera(p text) returns boolean
language sql immutable as $$
  select p like 'equipe/%' or p like 'comercios/%' or p like 'config/%' or p like 'vales/%'
      or p like 'acertos/%' or p like 'faturasDecisoes/%' or p like 'buscaPix/%'
$$;
