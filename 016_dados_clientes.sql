-- =====================================================================
-- Movvi+ — cada perfil só acessa os dados de cliente de que precisa
--
-- ANTES DE RODAR: 1) publique o app desta mesma versão e espere todos
-- abrirem de novo; 2) rode conferencia/016_conferir.sql (só leitura).
-- PARA DESFAZER: conferencia/016_desfazer.sql
--
--   central     tudo, como antes
--   comércio    os pedidos da loja dele, os clientes dele, e a base só por
--               consulta de UM telefone completo por vez
--   entregador  as entregas dele, a posição dele, as conversas dele, e o ponto
--               no mapa só dos clientes que ele está atendendo
--   cliente     (Busca aí) só o que é dele, como antes
--
-- Tudo roda numa transação: se algo falhar, nada muda. Se existir no banco
-- alguma regra que não está nestes arquivos, o script para e mostra o nome.
-- Nenhum dado é apagado ou alterado.
-- =====================================================================
begin;

-- ---------- 0) regra desconhecida? para aqui ----------
-- As regras se somam: uma regra extra liberando tudo anularia esta proteção.
do $$
declare v text;
begin
  select string_agg(tablename || ' → ' || policyname, '; ' order by tablename, policyname) into v
  from pg_policies
  where (schemaname = 'public' and tablename = 'docs' and policyname not in (
           'docs_central','docs_aprovado_ler','docs_aprovado_inserir','docs_aprovado_mudar','docs_aprovado_apagar',
           'docs_proprios_ler','docs_proprios_escrever','docs_proprios_mudar','docs_proprios_apagar','docs_config',
           'docs_chat_par_ler','docs_sem_copia_base','docs_chat_par_inserir','docs_chat_par_mudar'))
     or (schemaname = 'public' and tablename = 'clientes' and policyname not in ('central_tudo','clientes_uso','clientes_cadastrar'))
     or (schemaname = 'storage' and tablename = 'objects'
         and policyname not in ('fotos_enviar','fotos_listar','fotos_apagar','comprovante_enviar','comprovante_ver','comprovante_apagar')
         and (coalesce(qual,'') || coalesce(with_check,'')) !~ 'bucket_id = ''(?!fotos'')');
  if v is not null then
    raise exception 'Nada foi alterado. Há regras no banco que não estão nos arquivos: %. Mande este texto para o Claude.', v;
  end if;
  if not (select relrowsecurity from pg_class where oid = 'public.docs'::regclass) then
    raise exception 'Nada foi alterado. A segurança por linha da tabela docs está desligada. Mande este texto para o Claude.';
  end if;
end $$;

-- ---------- 1) de quem é cada caminho ----------
-- Só a central lê e altera por inteiro. O dono continua com o que é dele
-- (posicoes/<id>, chats/<id>, lojas/<id>/...) pelas regras docs_proprios_*.
create or replace function public.doc_sensivel(p text) returns boolean
language sql immutable as $$
  select split_part(p, '/', 1) in (
    'clientes', 'telefones', 'locCli', 'geo', 'codigos', 'pixClientes',   -- base de clientes e onde moram
    'lojas', 'buscaPerfil', 'buscaPix', 'solicitacoes',                   -- pedidos e cadastros de outras pessoas
    'posicoes', 'chats', 'chat',                                          -- posição dos entregadores e conversas
    'senhas', 'acessos')
$$;

-- caminhos em que o acesso depende do conteúdo do documento
create or replace function public.doc_restrito(p text) returns boolean
language sql immutable as $$
  select split_part(p, '/', 1) in ('pedidos', 'abertos', 'recados', 'vinculos')
$$;

create or replace function public.doc_de_pedido(p text) returns boolean
language sql immutable as $$
  select p like 'entregas/%/pedidos/%' or p like 'pedidos/%' or p like 'abertos/%'
$$;

-- recado que eu mandei ou que é para mim
create or replace function public.recado_meu(d jsonb) returns boolean
language sql stable set search_path = public as $$
  select coalesce(auth.uid()::text in (d->>'para', d->>'deUid'), false)
$$;

-- conversa entre dois entregadores: chats/dd_<A>_<B> e chat/dd_<A>_<B>/msgs/...
create or replace function public.chat_par_meu(p text) returns boolean
language sql stable set search_path = public as $$
  select (p like 'chats/dd\_%' or p like 'chat/dd\_%/msgs/%')
     and coalesce(auth.uid()::text in (split_part(split_part(p, '/', 2), '_', 2), split_part(split_part(p, '/', 2), '_', 3)), false)
$$;

-- ---------- 2) regras dos liberados ----------
drop policy if exists docs_aprovado_ler on public.docs;
create policy docs_aprovado_ler on public.docs for select to authenticated
  using ((select public.doc_aprovado()) and not public.doc_privado_de_outro(path)
         and ((select public.acesso_central())
              or (not public.doc_sensivel(path) and not public.doc_restrito(path) and not public.entrega_de_outro(path))
              -- comércio: só os pedidos da loja dele
              or (public.doc_de_pedido(path) and (select public.eh_comercio())
                  and public.pedido_do_meu_comercio(data, (select public.meu_nome_comercio())))
              or (path like 'recados/%' and public.recado_meu(data))
              -- achar o login de um colega entregador (nunca o cadastro de clientes do Busca aí)
              or (path like 'vinculos/%' and coalesce(data->>'equipeId', '') <> '')));

drop policy if exists docs_aprovado_inserir on public.docs;
create policy docs_aprovado_inserir on public.docs for insert to authenticated
  with check ((select public.doc_aprovado()) and not public.doc_privado_de_outro(path) and path not like 'vinculos/%'
              and ((select public.acesso_central())
                   or (not public.doc_sensivel(path) and not public.doc_restrito(path)
                       and not public.entrega_de_outro(path) and not public.so_central_altera(path))
                   -- recado: só em nome próprio
                   or (path like 'recados/%' and data->>'deUid' = (select auth.uid())::text)));

drop policy if exists docs_aprovado_mudar on public.docs;
create policy docs_aprovado_mudar on public.docs for update to authenticated
  using ((select public.doc_aprovado()) and not public.doc_privado_de_outro(path) and path not like 'vinculos/%'
         and ((select public.acesso_central())
              or (not public.doc_sensivel(path) and not public.doc_restrito(path)
                  and not public.entrega_de_outro(path) and not public.so_central_altera(path))
              or (public.doc_de_pedido(path) and (select public.eh_comercio())
                  and public.pedido_do_meu_comercio(data, (select public.meu_nome_comercio())))
              or (path like 'recados/%' and public.recado_meu(data))))
  with check ((select public.doc_aprovado()) and not public.doc_privado_de_outro(path) and path not like 'vinculos/%'
         and ((select public.acesso_central())
              or (not public.doc_sensivel(path) and not public.doc_restrito(path)
                  and not public.entrega_de_outro(path) and not public.so_central_altera(path))
              or (public.doc_de_pedido(path) and (select public.eh_comercio())
                  and public.pedido_do_meu_comercio(data, (select public.meu_nome_comercio())))
              or (path like 'recados/%' and public.recado_meu(data))));

drop policy if exists docs_aprovado_apagar on public.docs;
create policy docs_aprovado_apagar on public.docs for delete to authenticated
  using ((select public.doc_aprovado()) and not public.doc_privado_de_outro(path) and path not like 'vinculos/%'
         and ((select public.acesso_central())
              or (not public.doc_sensivel(path) and not public.doc_restrito(path)
                  and not public.entrega_de_outro(path) and not public.so_central_altera(path))));

-- conversa entre colegas: só os dois (a central já lê pela regra de cima)
drop policy if exists docs_chat_par_ler on public.docs;
create policy docs_chat_par_ler on public.docs for select to authenticated
  using ((select public.doc_aprovado()) and public.chat_par_meu(path));
drop policy if exists docs_chat_par_inserir on public.docs;
create policy docs_chat_par_inserir on public.docs for insert to authenticated
  with check ((select public.doc_aprovado()) and public.chat_par_meu(path));
drop policy if exists docs_chat_par_mudar on public.docs;
create policy docs_chat_par_mudar on public.docs for update to authenticated
  using ((select public.doc_aprovado()) and public.chat_par_meu(path))
  with check ((select public.doc_aprovado()) and public.chat_par_meu(path));

-- ---------- 3) base de clientes: um telefone por vez ----------
-- conta as consultas do dia, para ninguém copiar a base testando telefones
create table if not exists public.consultas_clientes (
  uid  uuid not null,
  dia  date not null,
  n    int  not null default 1,
  primary key (uid, dia)
);
alter table public.consultas_clientes enable row level security;   -- só pelas funções abaixo
revoke all on public.consultas_clientes from anon, authenticated;

create or replace function public.contar_consulta_cliente() returns void
language plpgsql security definer set search_path = public as $$
declare v_n int;
begin
  if public.acesso_central() then return; end if;
  insert into public.consultas_clientes as c (uid, dia)
  values (auth.uid(), (now() at time zone 'America/Sao_Paulo')::date)
  on conflict (uid, dia) do update set n = c.n + 1
  returning n into v_n;
  if v_n > 300 then raise exception 'limite de consultas de clientes por dia' using errcode = '42501'; end if;
end $$;
revoke all on function public.contar_consulta_cliente() from public, anon, authenticated;

create or replace function public.telefone_buscar(p_tel text) returns jsonb
language plpgsql security definer set search_path = public as $$
begin
  if not public.doc_aprovado() then raise exception 'sem acesso' using errcode = '42501'; end if;
  if coalesce(p_tel, '') !~ '^[0-9]{10,13}$' then return null; end if;
  perform public.contar_consulta_cliente();
  return (select jsonb_build_object('clienteId', data->'clienteId', 'codigo', data->'codigo', 'nome', data->'nome',
                                    'telefone', data->'telefone', 'enderecos', coalesce(data->'enderecos', '[]'::jsonb))
          from public.docs where path = 'telefones/' || p_tel);
end $$;
revoke all on function public.telefone_buscar(text) from public, anon;
grant execute on function public.telefone_buscar(text) to authenticated;

-- grava sem poder ler: completa o que falta e soma endereços novos; nunca troca nem apaga o que já existe
create or replace function public.telefone_salvar(p_tel text, p_dados jsonb) returns boolean
language plpgsql security definer set search_path = public as $$
declare v_atual jsonb; v_ends jsonb; e jsonb; v_chave text;
begin
  if not public.doc_aprovado() or not (public.acesso_central() or public.eh_comercio()) then
    raise exception 'sem acesso' using errcode = '42501';
  end if;
  if coalesce(p_tel, '') !~ '^[0-9]{10,13}$' then return false; end if;
  insert into public.docs (path, col, id, data)
  values ('telefones/' || p_tel, 'telefones', p_tel, jsonb_build_object('clienteId', 't' || p_tel))
  on conflict (path) do nothing;
  select data into v_atual from public.docs where path = 'telefones/' || p_tel for update;
  v_ends := case when jsonb_typeof(v_atual->'enderecos') = 'array' then v_atual->'enderecos' else '[]'::jsonb end;
  if jsonb_typeof(p_dados->'enderecos') = 'array' then
    for e in select x from jsonb_array_elements(p_dados->'enderecos') with ordinality t(x, i) order by i limit 20 loop
      v_chave := btrim(public.norm_txt(e->>'endereco'));
      continue when v_chave = '' or jsonb_array_length(v_ends) >= 20
        or exists (select 1 from jsonb_array_elements(v_ends) y where btrim(public.norm_txt(y->>'endereco')) = v_chave);
      v_ends := v_ends || jsonb_build_array(jsonb_build_object(
        'endereco', left(e->>'endereco', 200), 'localizacao', left(coalesce(e->>'localizacao', ''), 300)));
    end loop;
  end if;
  update public.docs set data = v_atual || jsonb_build_object(
      'codigo',   coalesce(nullif(v_atual->>'codigo', ''),   left(p_dados->>'codigo', 20), ''),
      'nome',     coalesce(nullif(v_atual->>'nome', ''),     left(p_dados->>'nome', 120), ''),
      'telefone', coalesce(nullif(v_atual->>'telefone', ''), left(p_dados->>'telefone', 30), p_tel),
      'enderecos', v_ends)
  where path = 'telefones/' || p_tel;
  return true;
end $$;
revoke all on function public.telefone_salvar(text, jsonb) from public, anon;
grant execute on function public.telefone_salvar(text, jsonb) to authenticated;

-- ---------- 4) ponto do cliente no mapa: só de quem o entregador está atendendo ----------
-- p_chave é a mesma do app: "t<telefone>" ou "e<endereço>"
create or replace function public.atendo_cliente(p_chave text) returns boolean
language sql stable security definer set search_path = public as $$
  select public.acesso_central() or (public.doc_aprovado() and exists (
    select 1 from public.docs d
    where d.col in ('entregas/' || auth.uid()::text || '/pedidos', 'entregas/' || auth.uid()::text || '/ofertas')
      and (d.data->>'status' = 'pendente'
           or d.data->>'data' >= to_char((now() at time zone 'America/Sao_Paulo')::date - 7, 'YYYY-MM-DD'))
      and case left(p_chave, 1)
            when 't' then right(regexp_replace(coalesce(d.data->>'telefone', ''), '\D', '', 'g'), 8) = right(p_chave, 8)
            when 'e' then left(replace(btrim(public.norm_txt(d.data->>'endereco')), ' ', '-'), 80) = substr(p_chave, 2)
            else false end))
$$;
revoke all on function public.atendo_cliente(text) from public, anon, authenticated;

create or replace function public.local_cliente_buscar(p_chave text) returns jsonb
language sql stable security definer set search_path = public as $$
  select case when p_chave ~ '^(t[0-9]{10,11}|e[a-z0-9-]{1,80})$' and public.atendo_cliente(p_chave)
    then (select jsonb_build_object('lat', data->'lat', 'lng', data->'lng', 'prec', data->'prec',
                                    'manual', data->'manual', 'endereco', data->'endereco')
          from public.docs where path = 'locCli/' || p_chave) end
$$;
revoke all on function public.local_cliente_buscar(text) from public, anon;
grant execute on function public.local_cliente_buscar(text) to authenticated;

create or replace function public.local_cliente_salvar(p_chave text, p_dados jsonb) returns boolean
language plpgsql security definer set search_path = public as $$
begin
  if coalesce(p_chave, '') !~ '^(t[0-9]{10,11}|e[a-z0-9-]{1,80})$' or not public.atendo_cliente(p_chave)
     or jsonb_typeof(p_dados->'lat') is distinct from 'number' or jsonb_typeof(p_dados->'lng') is distinct from 'number' then
    return false;
  end if;
  insert into public.docs (path, col, id, data)
  values ('locCli/' || p_chave, 'locCli', p_chave, jsonb_build_object(
    'lat', p_dados->'lat', 'lng', p_dados->'lng', 'prec', coalesce(p_dados->'prec', '0'::jsonb),
    'endereco', left(coalesce(p_dados->>'endereco', ''), 200), 'cliente', left(coalesce(p_dados->>'cliente', ''), 120), 'em', now()))
  on conflict (path) do update set data = excluded.data;
  return true;
end $$;
revoke all on function public.local_cliente_salvar(text, jsonb) from public, anon;
grant execute on function public.local_cliente_salvar(text, jsonb) to authenticated;

-- ---------- 5) fotos e áudios: ninguém mais lista todos ----------
-- Quem vê o pedido (ou a conversa) vê a foto dele. Fechar o link público é o passo 017.
create index if not exists docs_foto_idx  on public.docs ((data->>'fotoId'))  where data->>'fotoId'  is not null;
create index if not exists docs_audio_idx on public.docs ((data->>'audioId')) where data->>'audioId' is not null;

create or replace function public.foto_visivel(p_nome text) returns boolean
language sql stable security definer set search_path = public as $$
  select auth.uid() is not null and (
    public.acesso_central()
    or exists (select 1 from public.docs d where d.data->>'fotoId' = p_nome and (
         d.path like 'entregas/' || auth.uid()::text || '/%' or d.path like 'lojas/' || auth.uid()::text || '/%'
         or (public.doc_de_pedido(d.path) and public.eh_comercio()
             and public.pedido_do_meu_comercio(d.data, public.meu_nome_comercio()))))
    or exists (select 1 from public.docs d where d.data->>'audioId' = p_nome and (
         d.path like 'chat/' || auth.uid()::text || '/msgs/%' or public.chat_par_meu(d.path)))
    -- QR code do Pix da central, que o cliente do Busca aí precisa ver
    or exists (select 1 from public.docs d where d.path = 'config/buscaAi'
         and length(p_nome) > 10 and right(d.data->>'qrUrl', length(p_nome) + 1) = '/' || p_nome))
$$;
revoke all on function public.foto_visivel(text) from public, anon;
grant execute on function public.foto_visivel(text) to authenticated;

drop policy if exists fotos_listar on storage.objects;
create policy fotos_listar on storage.objects for select to authenticated
  using (bucket_id = 'fotos' and ((select public.acesso_central()) or public.foto_visivel(name)));

-- ---------- 6) tabela antiga "clientes" (simples.html): também um telefone por vez ----------
drop policy if exists clientes_uso on public.clientes;
create or replace function public.cliente_por_telefone(p_tel text) returns jsonb
language plpgsql security definer set search_path = public as $$
begin
  if coalesce(public.meu_papel(), 'pendente') = 'pendente' then raise exception 'sem acesso' using errcode = '42501'; end if;
  if coalesce(p_tel, '') !~ '^[0-9]{8,11}$' then return null; end if;
  perform public.contar_consulta_cliente();
  return (select jsonb_build_object('nome', nome, 'endereco', endereco, 'bairro', bairro)
          from public.clientes where tel_digitos = p_tel limit 1);
end $$;
revoke all on function public.cliente_por_telefone(text) from public, anon;
grant execute on function public.cliente_por_telefone(text) to authenticated;

commit;

-- faz o servidor enxergar as funções novas na hora
notify pgrst, 'reload schema';

select 'Pronto: regras 016 aplicadas.' as resultado;
