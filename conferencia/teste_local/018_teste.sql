-- Testa a 018 (opcional), depois da 016.
\set ON_ERROR_STOP on
set role authenticated;
select quem('e1');
select confere('018 entregador: não recebe a cópia da base', ve('entregas/%/clientes/%'), '-');
select confere('018 entregador: grava cliente próprio', grava('entregas/00000000-0000-0000-0000-0000000000e1/clientes/meu','{"nome":"Meu"}'), 'ok:1');
select confere('018 entregador: vê o cliente que ele cadastrou', ve('entregas/%/clientes/%'), 'entregas/e1/clientes/meu');
select confere('018 entregador: continua vendo as entregas', (ve('entregas/%/pedidos/%') like '%e1/pedidos/p1%')::text, 'true');
select quem('c0');
select confere('018 central: continua vendo tudo', (ve('entregas/%/clientes/%') like '%e1/clientes/t38999990001%')::text, 'true');
reset role;
\echo 'NOTICE:  018 PASSOU'
