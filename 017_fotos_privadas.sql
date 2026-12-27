-- =====================================================================
-- Movvi+ — fecha o link público das fotos e dos áudios
-- Rode SÓ depois da 016 e de todos estarem com o app novo (ele pede um link
-- temporário para cada foto). Celular com o app antigo deixa de ver as fotos.
-- Links antigos copiados para fora do app param de abrir.
-- PARA DESFAZER:  update storage.buckets set public = true where id = 'fotos';
-- =====================================================================
do $$ begin
  if to_regprocedure('public.foto_visivel(text)') is null then
    raise exception 'Nada foi alterado. Rode antes o arquivo 016_dados_clientes.sql.';
  end if;
end $$;

update storage.buckets set public = false where id = 'fotos';

select id as area, case when public then 'PÚBLICA' else 'privada' end as situacao from storage.buckets where id = 'fotos';
