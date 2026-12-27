-- Dados inventados: 1 central, 2 comércios (A e B), 2 entregadores (1 e 2), 1 cliente do Busca aí, 1 conta pendente.
insert into auth.users (id, email) values
 ('00000000-0000-0000-0000-0000000000c0','central@t'),('00000000-0000-0000-0000-0000000000a1','lojaa@t'),('00000000-0000-0000-0000-0000000000b1','lojab@t'),
 ('00000000-0000-0000-0000-0000000000e1','ent1@t'),('00000000-0000-0000-0000-0000000000e2','ent2@t'),('00000000-0000-0000-0000-0000000000d1','cli@t'),('00000000-0000-0000-0000-0000000000f1','pend@t');
update public.perfis set papel = 'central' where id = '00000000-0000-0000-0000-0000000000c0';
create function public.d(p text, j jsonb) returns void language sql as $$
  insert into public.docs(path, col, id, data) values (p, regexp_replace(p, '/[^/]+$', ''), regexp_replace(p, '^.*/', ''), j) $$;
select public.d(p, j::jsonb || jsonb_build_object('data', to_char((now() at time zone 'America/Sao_Paulo')::date, 'YYYY-MM-DD'))) from (values
 ('vinculos/00000000-0000-0000-0000-0000000000a1','{"tipo":"comercio","comercioId":"ca","nome":"Loja Azul","ativo":true}'),
 ('vinculos/00000000-0000-0000-0000-0000000000b1','{"tipo":"comercio","comercioId":"cb","nome":"Loja Verde","ativo":true}'),
 ('vinculos/00000000-0000-0000-0000-0000000000e1','{"equipeId":"eq1","nome":"Ent Um","ativo":true}'),
 ('vinculos/00000000-0000-0000-0000-0000000000e2','{"equipeId":"eq2","nome":"Ent Dois","ativo":true}'),
 ('vinculos/00000000-0000-0000-0000-0000000000d1','{"tipo":"cliente","nome":"Cliente Busca","telefone":"38999990009","endereco":"Rua Z, 9","ativo":true}'),
 ('equipe/eq1','{"nome":"Ent Um","uid":"00000000-0000-0000-0000-0000000000e1"}'),('equipe/eq2','{"nome":"Ent Dois","uid":"00000000-0000-0000-0000-0000000000e2"}'),
 ('comercios/ca','{"nome":"Loja Azul","uid":"00000000-0000-0000-0000-0000000000a1"}'),('comercios/cb','{"nome":"Loja Verde","uid":"00000000-0000-0000-0000-0000000000b1"}'),
 ('config/central','{"nome":"Central"}'),('config/buscaAi','{"qrUrl":"https://x/storage/v1/object/public/fotos/qrdocentral0001.png"}'),('config/bairrosTaxa','{"lista":[]}'),
 ('config/avisoCentral','{"uids":["00000000-0000-0000-0000-0000000000c0"]}'),
 ('clientes/t38999990001','{"nome":"Ana","telefone":"38999990001","endereco":"Rua Um, 1"}'),
 ('telefones/38999990001','{"clienteId":"t38999990001","codigo":"CL00001","nome":"Ana","telefone":"38999990001","enderecos":[{"endereco":"Rua Um, 1","localizacao":""}]}'),
 ('telefones/38999990002','{"clienteId":"t38999990002","codigo":"CL00002","nome":"Beto","telefone":"38999990002","enderecos":[{"endereco":"Rua Dois, 2","localizacao":""}]}'),
 ('locCli/t38999990001','{"lat":-16.35,"lng":-46.90,"endereco":"Rua Um, 1","cliente":"Ana"}'),
 ('locCli/t38999990002','{"lat":-16.36,"lng":-46.91,"endereco":"Rua Dois, 2","cliente":"Beto"}'),
 ('locCli/erua-sao-joao-10','{"lat":-16.37,"lng":-46.92,"endereco":"Rua São João, 10","cliente":"Caio"}'),
 ('geo/cli-rua-um-1','{"lat":-16.35,"lng":-46.90,"nome":"Ana"}'),
 ('posicoes/00000000-0000-0000-0000-0000000000e1','{"lat":-16.35,"lng":-46.90,"nome":"Ent Um"}'),
 ('posicoes/00000000-0000-0000-0000-0000000000e2','{"lat":-16.36,"lng":-46.90,"nome":"Ent Dois"}'),
 ('chats/00000000-0000-0000-0000-0000000000e1','{"nome":"Ent Um","aberto":true,"ultima":"oi"}'),
 ('chat/00000000-0000-0000-0000-0000000000e1/msgs/m1','{"texto":"segredo 1","audioId":"audiodoent10000000.webm","em":"2026-01-01"}'),
 ('chats/00000000-0000-0000-0000-0000000000e2','{"nome":"Ent Dois","aberto":true,"ultima":"oi"}'),
 ('chat/00000000-0000-0000-0000-0000000000e2/msgs/m1','{"texto":"segredo 2","em":"2026-01-01"}'),
 ('entregas/00000000-0000-0000-0000-0000000000e1/pedidos/p1','{"status":"pendente","numero":"000001","coletaEmpresa":"Loja Azul","cliente":"Ana","telefone":"(38) 99999-0001","endereco":"Rua Um, 1","entregadorId":"eq1","aceitoEm":"2026-01-01T00:00:00Z","fotoId":"fotodopedidop1000000.jpg"}'),
 ('entregas/00000000-0000-0000-0000-0000000000e1/pedidos/p3','{"status":"pendente","numero":"000003","coletaEmpresa":"Loja Azul","cliente":"Caio","telefone":"","endereco":"Rua São João, 10","entregadorId":"eq1","aceitoEm":"2026-01-01T00:00:00Z"}'),
 ('entregas/00000000-0000-0000-0000-0000000000e2/pedidos/p2','{"status":"entregue","numero":"000002","coletaEmpresa":"Loja Verde","cliente":"Beto","telefone":"38999990002","endereco":"Rua Dois, 2","entregadorId":"eq2","fotoId":"fotodopedidop2000000.jpg"}'),
 ('entregas/00000000-0000-0000-0000-0000000000e1/clientes/t38999990001','{"nome":"Ana","telefone":"38999990001","daBase":true}'),
 ('pedidos/pa','{"status":"pendente","coletaEmpresa":"Loja Azul","cliente":"Dora"}'),('pedidos/pb','{"status":"pendente","coletaEmpresa":"Loja Verde","cliente":"Eva"}'),
 ('abertos/aa','{"status":"solicitado","coletaEmpresa":"Loja Azul","cliente":"Fabi"}'),('abertos/ab','{"status":"solicitado","coletaEmpresa":"Loja Verde","cliente":"Gil"}'),
 ('lojas/00000000-0000-0000-0000-0000000000a1/pedidos/la','{"status":"solicitado","cliente":"Hugo","coletaEmpresa":"Loja Azul"}'),
 ('lojas/00000000-0000-0000-0000-0000000000b1/pedidos/lb','{"status":"solicitado","cliente":"Iara","coletaEmpresa":"Loja Verde"}'),
 ('lojas/00000000-0000-0000-0000-0000000000d1/pedidos/ld','{"status":"solicitado","busca":true,"cliente":"Cliente Busca","criadoEm":"2026-01-01"}'),
 ('buscaPerfil/00000000-0000-0000-0000-0000000000d1','{"endereco":"Rua Z, 9"}'),
 ('recados/r1','{"para":"00000000-0000-0000-0000-0000000000e1","deUid":"00000000-0000-0000-0000-0000000000a1","de":"Loja Azul","texto":"ligue para Ana","criadoEm":"2026-01-01T00:00:00Z","lidoEm":"x"}'),
 ('recados/r2','{"para":"00000000-0000-0000-0000-0000000000e2","deUid":"00000000-0000-0000-0000-0000000000b1","de":"Loja Verde","texto":"ligue para Beto","criadoEm":"2026-01-01T00:00:00Z","lidoEm":"x"}'),
 ('solicitacoes/00000000-0000-0000-0000-0000000000f1','{"nome":"Pendente","telefone":"38999990008"}')
) v(p, j);
insert into storage.objects (bucket_id, name) values ('fotos','fotodopedidop1000000.jpg'),('fotos','fotodopedidop2000000.jpg'),('fotos','audiodoent10000000.webm'),('fotos','qrdocentral0001.png');
insert into public.clientes (nome, telefone, endereco) values ('Ana Antiga', '38999990001', 'Rua Um, 1');
insert into auth.users (id) values ('00000000-0000-0000-0000-0000000000e9');
insert into public.entregadores (id, nome) values ('00000000-0000-0000-0000-000000000e99','Antigo');
update public.perfis set papel = 'entregador', entregador_id = '00000000-0000-0000-0000-000000000e99' where id = '00000000-0000-0000-0000-0000000000e9';
