-- =====================================================================
-- Movvi+ — SÓ LEITURA: mostra as regras que estão valendo no banco agora.
-- Cole no Supabase › SQL Editor › Run. Não muda nada e não mostra nome,
-- telefone, endereço, senha nem chave: só regras e quantidades.
-- Rode antes da 016 (para comparar) e depois (para confirmar).
-- =====================================================================
with regras as (
  select schemaname || '.' || tablename as tabela, policyname, cmd, roles::text as para,
         coalesce(qual, '') as leitura, coalesce(with_check, '') as gravacao
  from pg_policies
  where (schemaname = 'public' and tablename in ('docs', 'clientes', 'entregas', 'perfis'))
     or (schemaname = 'storage' and tablename = 'objects')
),
conhecidas(tabela, policyname) as (values
  ('public.docs','docs_central'),('public.docs','docs_aprovado_ler'),('public.docs','docs_aprovado_inserir'),
  ('public.docs','docs_aprovado_mudar'),('public.docs','docs_aprovado_apagar'),('public.docs','docs_proprios_ler'),
  ('public.docs','docs_proprios_escrever'),('public.docs','docs_proprios_mudar'),('public.docs','docs_proprios_apagar'),
  ('public.docs','docs_config'),('public.docs','docs_chat_par_ler'),('public.docs','docs_sem_copia_base'),('public.docs','docs_chat_par_inserir'),('public.docs','docs_chat_par_mudar'),
  ('public.clientes','central_tudo'),('public.clientes','clientes_uso'),('public.clientes','clientes_cadastrar'),
  ('public.perfis','central_tudo'),('public.perfis','perfil_proprio'),
  ('public.entregas','central_tudo'),('public.entregas','entregas_entregador_ver'),('public.entregas','entregas_entregador_mudar'),
  ('public.entregas','entregas_entregador_lancar'),('public.entregas','entregas_comercio_ver'),('public.entregas','entregas_comercio_lancar'),
  ('public.entregas','entregas_comercio_cancelar'),
  ('storage.objects','fotos_enviar'),('storage.objects','fotos_listar'),('storage.objects','fotos_apagar'),
  ('storage.objects','comprovante_enviar'),('storage.objects','comprovante_ver'),('storage.objects','comprovante_apagar'))
select * from (
  select 1 as ordem, 'resumo' as assunto, 'Versão das regras' as item,
         case when exists (select 1 from pg_proc where proname = 'telefone_buscar' and pronamespace = 'public'::regnamespace)
              then '016 aplicada' else '016 ainda não aplicada' end as situacao, '' as detalhe
  union all
  select 1, 'resumo', 'Área das fotos',
         case when public then 'PÚBLICA: quem tem o link abre' else 'privada' end, id from storage.buckets where id = 'fotos'
  union all
  select 1, 'resumo', 'Segurança por linha: ' || n.nspname || '.' || c.relname,
         case when c.relrowsecurity then 'ligada' else 'ATENÇÃO: desligada' end, ''
  from pg_class c join pg_namespace n on n.oid = c.relnamespace
  where n.nspname = 'public' and c.relkind = 'r'
  union all
  select 2, 'regra', r.tabela || ' → ' || r.policyname || ' (' || r.cmd || ')',
         case when k.policyname is null then 'ATENÇÃO: não está nos arquivos' else 'conhecida' end,
         'para ' || r.para || ' | leitura: ' || r.leitura || ' | gravação: ' || r.gravacao
  from regras r left join conhecidas k using (tabela, policyname)
  union all
  select 3, 'função', p.proname || '(' || pg_get_function_identity_arguments(p.oid) || ')', '',
         regexp_replace(p.prosrc, '\s+', ' ', 'g')
  from pg_proc p
  where p.pronamespace = 'public'::regnamespace
    and p.proname in ('doc_sensivel','doc_restrito','doc_aprovado','acesso_central','eh_comercio','entrega_de_outro',
                      'cliente_de_outro','so_central_altera','pedido_do_meu_comercio','foto_visivel')
  union all
  select 4, 'quantidade', split_part(path, '/', 1), count(*)::text || ' registros', '' from public.docs group by split_part(path, '/', 1)
) t
order by ordem, item;
