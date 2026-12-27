#!/bin/bash
# Cria um Postgres descartável, aplica todas as migrações e testa os perfis. Não toca no Supabase.
# Uso: bash conferencia/teste_local/rodar.sh   (precisa do Postgres 15 ou mais novo instalado)
set -euo pipefail
RAIZ=$(cd "$(dirname "$0")/../.." && pwd); T="$RAIZ/conferencia/teste_local"; DB=${DB:-movvi_teste}
P=(psql -X -q -v ON_ERROR_STOP=1)
"${P[@]}" -d postgres -c "drop database if exists $DB" -c "create database $DB"
"${P[@]}" -d postgres -c "drop role if exists anon" -c "drop role if exists authenticated" -c "drop role if exists service_role"
"${P[@]}" -d "$DB" -f "$T/base_supabase.sql"
for f in "$RAIZ"/0{01,02,03,04,05,06,07,08,09,10,11,12,13,14,15}_*.sql; do
  sed 's/^create extension if not exists pg_net;//' "$f" | "${P[@]}" -d "$DB" >/dev/null 2>&1 || { echo "erro em $f"; exit 1; }
done
"${P[@]}" -d "$DB" -f "$T/dados.sql" >/dev/null
[ "${SO_BASE:-}" = 1 ] && exit 0
"${P[@]}" -d "$DB" -f "$RAIZ/016_dados_clientes.sql" >/dev/null
"${P[@]}" -d "$DB" -f "$RAIZ/017_fotos_privadas.sql" >/dev/null
"${P[@]}" -t -d "$DB" -f "$T/016_teste.sql" 2>&1 | sed -n 's/^.*NOTICE:  //p; /FALHOU\|ERROR\|TODOS/p'
"${P[@]}" -d "$DB" -f "$RAIZ/018_entregador_sem_base.sql" >/dev/null 2>&1
"${P[@]}" -t -d "$DB" -f "$T/018_teste.sql" 2>&1 | sed -n 's/^.*NOTICE:  //p; /FALHOU\|ERROR/p'
