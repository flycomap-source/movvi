-- Testa os perfis depois da 016. Qualquer falha interrompe com "FALHOU: ...".
\set ON_ERROR_STOP on
create or replace function public.quem(p text) returns void language sql as $$
  select set_config('request.jwt.claim.sub', case when p = '' then '' else '00000000-0000-0000-0000-0000000000' || p end, false) $$;
-- resultado de um comando no papel atual: 'ok:<linhas>' ou 'negado'
create or replace function public.tenta(q text) returns text language plpgsql as $$
declare n int; begin execute q; get diagnostics n = row_count; return 'ok:' || n;
exception when insufficient_privilege then return 'negado'; end $$;
create or replace function public.confere(nome text, veio text, esperado text) returns void language plpgsql as $$
begin if veio is distinct from esperado then raise exception 'FALHOU: % (veio %, esperado %)', nome, veio, esperado; end if;
  raise notice 'ok  %', nome; end $$;
create or replace function public.ve(filtro text) returns text language plpgsql as $$
declare r text; begin execute 'select coalesce(string_agg(p, '','' order by p collate "C"), ''-'') from (select replace(path, ''00000000-0000-0000-0000-0000000000'', '''') p from public.docs where path like $1) t' into r using filtro; return r; end $$;
create or replace function public.fotos() returns text language sql as $$ select coalesce(string_agg(left(name, 14), ',' order by name collate "C"), '-') from storage.objects where bucket_id = 'fotos' $$;
create or replace function public.grava(p text, j text) returns text language sql as $$
  select public.tenta(format('insert into public.docs(path,col,id,data) values (%L,%L,%L,%L) on conflict (path) do update set data = excluded.data',
    p, regexp_replace(p, '/[^/]+$', ''), regexp_replace(p, '^.*/', ''), j)) $$;

set role authenticated;

-- ===== ENTREGADOR 1 =====
select quem('e1');
select confere('entregador: base por telefone fechada', ve('telefones/%'), '-');
select confere('entregador: locais de clientes fechados', ve('locCli/%') || ve('geo/%'), '--');
select confere('entregador: só a própria posição', ve('posicoes/%'), 'posicoes/e1');
select confere('entregador: só as próprias conversas', ve('chat%'), 'chat/e1/msgs/m1,chats/e1');
select confere('entregador: só as próprias entregas', ve('entregas/%/pedidos/%'), 'entregas/e1/pedidos/p1,entregas/e1/pedidos/p3');
select confere('entregador: pedidos sem dono e dos comércios fechados', ve('pedidos/%') || ve('abertos/%') || ve('lojas/%'), '---');
select confere('entregador: só os próprios recados', ve('recados/%'), 'recados/r1');
select confere('entregador: não vê cadastro do Busca aí', ve('vinculos/%') || ve('buscaPerfil/%') || ve('solicitacoes/%'), 'vinculos/e1,vinculos/e2--');
select confere('entregador: continua vendo equipe, comércios e config', ve('equipe/%') || ve('comercios/%'), 'equipe/eq1,equipe/eq2comercios/ca,comercios/cb');
select confere('entregador: envia a própria posição', grava('posicoes/00000000-0000-0000-0000-0000000000e1','{"lat":1}'), 'ok:1');
select confere('entregador: não mexe na posição de outro', grava('posicoes/00000000-0000-0000-0000-0000000000e2','{"lat":1}'), 'negado');
select confere('entregador: finaliza a própria entrega', tenta($$select doc_update('entregas/00000000-0000-0000-0000-0000000000e1/pedidos/p1','{"x":1}')$$), 'ok:1');
select confere('entregador: aceita entrega (aceites)', grava('aceites/x1','{"aceitoPor":"e1"}'), 'ok:1');
select confere('entregador: fala com a central', grava('chat/00000000-0000-0000-0000-0000000000e1/msgs/m2','{"texto":"a"}'), 'ok:1');
select confere('entregador: abre conversa com colega', grava('chats/dd_00000000-0000-0000-0000-0000000000e1_00000000-0000-0000-0000-0000000000e2','{"tipo":"par"}'), 'ok:1');
select confere('entregador: escreve ao colega', grava('chat/dd_00000000-0000-0000-0000-0000000000e1_00000000-0000-0000-0000-0000000000e2/msgs/m1','{"texto":"b","audioId":"audiodopar00000000.webm"}'), 'ok:1');
select confere('entregador: não entra em conversa alheia', grava('chats/dd_00000000-0000-0000-0000-0000000000e2_00000000-0000-0000-0000-0000000000a1','{}'), 'negado');
select confere('entregador: avisa a central (recado)', grava('recados/r3','{"para":"00000000-0000-0000-0000-0000000000c0","deUid":"00000000-0000-0000-0000-0000000000e1"}'), 'ok:1');
select confere('entregador: não manda recado em nome de outro', grava('recados/r4','{"para":"x","deUid":"00000000-0000-0000-0000-0000000000c0"}'), 'negado');
select confere('entregador: ponto do cliente que atende (telefone)', local_cliente_buscar('t38999990001')->>'lat', '-16.35');
select confere('entregador: ponto do cliente que atende (endereço)', local_cliente_buscar('erua-sao-joao-10')->>'lat', '-16.37');
select confere('entregador: ponto de cliente de outro', local_cliente_buscar('t38999990002')::text, null);
select confere('entregador: aprende o ponto ao finalizar', local_cliente_salvar('t38999990001','{"lat":-16.351,"lng":-46.9,"endereco":"Rua Um, 1"}')::text, 'true');
select confere('entregador: não grava ponto de outro', local_cliente_salvar('t38999990002','{"lat":1,"lng":1}')::text, 'false');
select confere('entregador: consulta um telefone', telefone_buscar('38999990002')->>'nome', 'Beto');
select confere('entregador: não cadastra cliente', tenta($$select telefone_salvar('38999990003','{}')$$), 'negado');
select confere('entregador: só as próprias fotos e áudios', fotos(), 'audiodoent1000,fotodopedidop1,qrdocentral000');
select confere('entregador: contador de consultas fechado', tenta('select * from public.consultas_clientes'), 'negado');

-- ===== ENTREGADOR 2 (o colega) =====
select quem('e2');
select confere('colega: lê a conversa dos dois, não a do outro com a central', ve('chat/%'), 'chat/dd_e1_e2/msgs/m1,chat/e2/msgs/m1');

-- ===== COMÉRCIO A =====
select quem('a1');
select confere('comércio: base, locais, posições e conversas fechados', ve('telefones/%') || ve('locCli/%') || ve('geo/%') || ve('posicoes/%') || ve('chat%'), '-----');
select confere('comércio: só os pedidos da própria loja', ve('%pedidos/%') || ' ' || ve('abertos/%'), 'entregas/e1/pedidos/p1,entregas/e1/pedidos/p3,lojas/a1/pedidos/la,pedidos/pa abertos/aa');
select confere('comércio: recados que mandou', ve('recados/%'), 'recados/r1');
select confere('comércio: não vê cadastro do Busca aí', ve('vinculos/%'), 'vinculos/a1,vinculos/e1,vinculos/e2');
select confere('comércio: acha cliente pelo telefone completo', telefone_buscar('38999990001')->'enderecos'->0->>'endereco', 'Rua Um, 1');
select confere('comércio: telefone incompleto não acha', telefone_buscar('3899999')::text, null);
select confere('comércio: cadastra cliente novo', telefone_salvar('38999990077','{"codigo":"CL00077","nome":"Novo","telefone":"(38) 99999-0077","enderecos":[{"endereco":"Rua Sete, 7"}]}')::text, 'true');
select confere('comércio: acha o cliente que cadastrou', telefone_buscar('38999990077')->>'codigo', 'CL00077');
select confere('comércio: soma endereço sem trocar o nome', telefone_salvar('38999990001','{"nome":"Trocado","codigo":"X","enderecos":[{"endereco":"RUA UM 1"},{"endereco":"Rua Nova, 5"}]}')::text, 'true');
select confere('comércio: nome, código e endereços certos', (select concat_ws('|', j->>'nome', j->>'codigo', jsonb_array_length(j->'enderecos')) from telefone_buscar('38999990001') j), 'Ana|CL00001|2');
select confere('comércio: grava na própria lista de clientes', grava('lojas/00000000-0000-0000-0000-0000000000a1/clientes/t1','{"nome":"x"}'), 'ok:1');
select confere('comércio: faz pedido', grava('lojas/00000000-0000-0000-0000-0000000000a1/pedidos/novo','{"status":"solicitado"}'), 'ok:1');
select confere('comércio: não faz pedido por outra loja', grava('lojas/00000000-0000-0000-0000-0000000000b1/pedidos/novo','{}'), 'negado');
select confere('comércio: confirma dinheiro no pedido dele', tenta($$update docs set data = data || '{"comercioConfirmouEm":"x"}' where path in ('pedidos/pa','entregas/00000000-0000-0000-0000-0000000000e1/pedidos/p1')$$), 'ok:2');
select confere('comércio: não altera pedido de outra loja', tenta($$update docs set data = data || '{"x":1}' where path in ('pedidos/pb','abertos/ab','entregas/00000000-0000-0000-0000-0000000000e2/pedidos/p2')$$), 'ok:0');
select confere('comércio: manda recado ao entregador', grava('recados/r5','{"para":"00000000-0000-0000-0000-0000000000e1","deUid":"00000000-0000-0000-0000-0000000000a1"}'), 'ok:1');
select confere('comércio: não consulta ponto do cliente', local_cliente_buscar('t38999990001')::text, null);
select confere('comércio: só as fotos dos pedidos dele', fotos(), 'fotodopedidop1,qrdocentral000');
select confere('comércio: para no limite do dia', tenta($$select telefone_buscar('38988880000') from generate_series(1, 301)$$), 'negado');

-- ===== CLIENTE (Busca aí) =====
select quem('d1');
select confere('cliente: só o que é dele e a config', ve('%'), 'buscaPerfil/d1,config/avisoCentral,config/bairrosTaxa,config/buscaAi,config/central,lojas/d1/pedidos/ld,vinculos/d1');
select confere('cliente: faz pedido', grava('lojas/00000000-0000-0000-0000-0000000000d1/pedidos/n','{"status":"solicitado"}'), 'ok:1');
select confere('cliente: não consulta a base', tenta($$select telefone_buscar('38999990001')$$), 'negado');
select confere('cliente: vê o QR do Pix e mais nada', fotos(), 'qrdocentral000');

-- ===== CONTA PENDENTE e SEM LOGIN =====
select quem('f1');
select confere('pendente: só a própria solicitação', ve('%'), 'config/avisoCentral,config/bairrosTaxa,config/buscaAi,config/central,solicitacoes/f1');
select confere('pendente: não consulta a base', tenta($$select telefone_buscar('38999990001')$$), 'negado');
reset role; set role anon; select quem('');
select confere('sem login: nada', ve('%') || fotos(), '--');
select confere('sem login: não consulta a base', tenta($$select telefone_buscar('38999990001')$$), 'negado');
reset role; set role authenticated;

-- ===== CENTRAL =====
select quem('c0');
select confere('central: vê tudo', (select (count(*) = (select sum(n) from (select count(*) n from public.docs) t) and count(*) > 45)::text from public.docs), 'true');
select confere('central: vê todas as posições e conversas', ve('posicoes/%') || ' ' || ve('chats/%'), 'posicoes/e1,posicoes/e2 chats/dd_e1_e2,chats/e1,chats/e2');
select confere('central: corrige ponto e cliente', grava('locCli/t38999990002','{"lat":1}') || grava('telefones/38999990002','{"nome":"Beto"}'), 'ok:1ok:1');
select confere('central: escreve em conversa e pedido', grava('chats/00000000-0000-0000-0000-0000000000e2','{}') || grava('abertos/novo','{"status":"solicitado"}') || grava('entregas/00000000-0000-0000-0000-0000000000e2/ofertas/novo','{}'), 'ok:1ok:1ok:1');
select confere('central: vê todas as fotos', fotos(), 'audiodoent1000,fotodopedidop1,fotodopedidop2,qrdocentral000');
select confere('central: consulta sem limite', tenta($$select telefone_buscar('38988880000') from generate_series(1, 400)$$), 'ok:400');

-- ===== TABELA ANTIGA =====
select quem('e9');
select confere('app antigo: lista de clientes fechada', (select count(*)::text from public.clientes), '0');
select confere('app antigo: acha um cliente por telefone', cliente_por_telefone('38999990001')->>'nome', 'Ana Antiga');
reset role;
\echo TODOS OS TESTES PASSARAM
