#!/usr/bin/env bash
# Prepara uma versão nova sem esquecer nada.
#   ./publicar.sh 0.20.3 "título curto" "texto da seção do README"            (só prepara)
#   ./publicar.sh 0.20.3 "título curto" "texto da seção do README" --enviar   (prepara, faz commit e envia)
#
# O que faz, nesta ordem:
#   1. roda todos os testes (se algum falhar, para antes de mudar qualquer arquivo);
#   2. troca a versão em app.js e o nome do cache em sw.js (notas-vNN, sempre +1), juntos;
#   3. acrescenta a seção no README.md;
#   4. confere que nenhum arquivo ficou vazio ou sem a mudança (o sw.js já foi esvaziado uma vez por engano);
#   5. com --enviar: commit "vX: título", git pull --rebase e git push.
# Só use depois do "pode publicar" da pessoa responsável. Variável opcional RODAPE_COMMIT: linhas
# extras no fim da mensagem do commit.
set -euo pipefail
cd "$(dirname "$0")"

fail() { echo "ERRO: $*" >&2; exit 1; }

[ $# -ge 3 ] || fail "uso: ./publicar.sh VERSAO \"título curto\" \"texto do README\" [--enviar]"
V="$1"; TITULO="$2"; TEXTO="$3"; ENVIAR="${4:-}"
[[ "$V" =~ ^[0-9]+\.[0-9]+\.[0-9]+$ ]] || fail "versão deve ter o formato 0.20.3"
[ -z "$ENVIAR" ] || [ "$ENVIAR" = "--enviar" ] || fail "o quarto argumento só pode ser --enviar"
[ -n "$TITULO" ] && [ -n "$TEXTO" ] || fail "título e texto do README não podem ser vazios"
for f in app.js sw.js README.md; do [ -s "$f" ] || fail "$f está vazio ou não existe"; done

ATUAL="$(sed -n "s/.*const VERSION = '\([^']*\)'.*/\1/p" app.js | head -1)"
[ -n "$ATUAL" ] || fail "não achei VERSION em app.js"
[ "$ATUAL" != "$V" ] || fail "a versão $V já é a atual"
N="$(sed -n "s/.*const CACHE = 'notas-v\([0-9][0-9]*\)'.*/\1/p" sw.js | head -1)"
[ -n "$N" ] || fail "não achei o nome do cache (notas-vNN) em sw.js"
NOVO_N=$((N + 1))

echo "== testes"
./rodar-testes.sh > /dev/null || fail "algum teste falhou. Nada foi alterado. Rode ./rodar-testes.sh para ver qual."

echo "== versão $ATUAL -> $V, cache notas-v$N -> notas-v$NOVO_N"
# Escreve em arquivo temporário e só troca se o resultado não for vazio.
sed "s/const VERSION = '[^']*'/const VERSION = '$V'/" app.js > app.js.novo
[ -s app.js.novo ] || { rm -f app.js.novo; fail "app.js ficaria vazio"; }
mv app.js.novo app.js
sed "s/const CACHE = 'notas-v[0-9]*'/const CACHE = 'notas-v$NOVO_N'/" sw.js > sw.js.novo
[ -s sw.js.novo ] || { rm -f sw.js.novo; fail "sw.js ficaria vazio"; }
mv sw.js.novo sw.js
printf '\n## v%s — %s\n%s\n' "$V" "$TITULO" "$TEXTO" >> README.md

echo "== conferência"
grep -q "const VERSION = '$V'" app.js || fail "app.js sem a versão nova"
[ "$(grep -c "const VERSION = " app.js)" = "1" ] || fail "app.js com mais de uma linha VERSION"
grep -q "const CACHE = 'notas-v$NOVO_N'" sw.js || fail "sw.js sem o cache novo"
[ "$(wc -c < sw.js)" -gt 500 ] || fail "sw.js ficou pequeno demais"
grep -q "addEventListener('fetch'" sw.js || fail "sw.js sem o tratamento de fetch"
tail -4 README.md | grep -q "^## v$V — " || fail "README sem a seção nova"
for f in app.js core.js parser.js sw.js index.html; do [ -s "$f" ] || fail "$f ficou vazio"; done

if [ "$ENVIAR" = "--enviar" ]; then
  echo "== enviando"
  git add -A
  git commit -q -m "v$V: $TITULO${RODAPE_COMMIT:+

$RODAPE_COMMIT}"
  git pull -q --rebase
  git push -q
  echo "Enviado: v$V. O GitHub Pages leva de 1 a 2 minutos; o celular pode precisar de duas aberturas do app."
else
  echo "Pronto, sem enviar. Confira com: git diff --stat"
  echo "Para enviar: git add -A && git commit -m \"v$V: $TITULO\" && git pull --rebase && git push"
fi
