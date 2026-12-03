-- =====================================================================
-- Movvi+ — cópias da base de clientes de cada entregador/comércio
-- (entregas/<uid>/clientes e lojas/<uid>/clientes): só o dono e a central
-- (ou quem tem acesso à central) podem ler/alterar.
-- =====================================================================
create or replace function public.cliente_de_outro(p text) returns boolean
language sql stable set search_path = public as $$
  select (p like 'entregas/%/clientes/%' or p like 'lojas/%/clientes/%')
     and split_part(p, '/', 2) <> coalesce(auth.uid()::text, '')
$$;

drop policy if exists docs_aprovado_ler on public.docs;
create policy docs_aprovado_ler on public.docs for select to authenticated
  using (public.doc_aprovado() and not public.doc_privado_de_outro(path)
         and (not (public.doc_sensivel(path) or public.cliente_de_outro(path)) or public.acesso_central()));
drop policy if exists docs_aprovado_inserir on public.docs;
create policy docs_aprovado_inserir on public.docs for insert to authenticated
  with check (public.doc_aprovado() and not public.doc_privado_de_outro(path) and path not like 'vinculos/%'
              and (not (public.doc_sensivel(path) or public.cliente_de_outro(path)) or public.acesso_central()));
drop policy if exists docs_aprovado_mudar on public.docs;
create policy docs_aprovado_mudar on public.docs for update to authenticated
  using (public.doc_aprovado() and not public.doc_privado_de_outro(path) and path not like 'vinculos/%'
         and (not (public.doc_sensivel(path) or public.cliente_de_outro(path)) or public.acesso_central()))
  with check (public.doc_aprovado() and not public.doc_privado_de_outro(path) and path not like 'vinculos/%'
         and (not (public.doc_sensivel(path) or public.cliente_de_outro(path)) or public.acesso_central()));
drop policy if exists docs_aprovado_apagar on public.docs;
create policy docs_aprovado_apagar on public.docs for delete to authenticated
  using (public.doc_aprovado() and not public.doc_privado_de_outro(path) and path not like 'vinculos/%'
         and (not (public.doc_sensivel(path) or public.cliente_de_outro(path)) or public.acesso_central()));
