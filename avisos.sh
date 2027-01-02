#!/usr/bin/env bash
# Um aviso por dia no ntfy, sempre em HORA_AVISO. push: agenda o do dia | manual: reenvia o do dia (ou manda um teste, se não há kit de hoje)
# O nome do canal fica só no segredo CANAL_AVISO do GitHub (este repositório é público).
set -euo pipefail
export TZ="America/Sao_Paulo"
HORA_AVISO="08:00"
TITULO="O kit de hoje está pronto"
TITULO_AGORA="O kit de amanhã já está pronto"
TEXTO="Stories, carrossel e Reels já estão no site. Toque para abrir, salvar e postar."
BASE="${NTFY:-https://ntfy.sh}"; HOJE=$(date +%F); AGORA=$(date +%s)
[ -n "${CANAL_AVISO:-}" ] || { echo "segredo CANAL_AVISO ainda não configurado: nenhum aviso enviado"; exit 0; }
enviar(){ # titulo texto [momento]
  jq -n --arg t "$CANAL_AVISO" --arg ti "$1" --arg m "$2" --arg c "$SITE" --arg d "${3:-}" \
   '{topic:$t,title:$ti,message:$m,click:$c,priority:4,actions:[{action:"view",label:"Abrir o kit",url:$c}]} + (if $d=="" then {} else {delay:$d} end)' |
  curl -fsS -m 25 --retry 3 --retry-all-errors -H 'Content-Type: application/json' -d @- "$BASE/" >/dev/null; }
if [ "$EVENTO" != push ] && [ -d "kits/$HOJE" ] && git log -1 --format=%s | grep -q "^Entrega $HOJE .*sem aviso"; then # kit corrigido depois do aviso
  enviar "O kit de hoje foi atualizado" "Há uma versão nova no site. Toque para abrir e salvar as artes de novo."; echo "aviso de kit atualizado enviado"; exit 0; fi
if [ "$EVENTO" != push ] && [ -d "kits/$HOJE" ]; then enviar "$TITULO" "$TEXTO"; echo "aviso do kit de hoje reenviado"; exit 0; fi
if [ "$EVENTO" != push ]; then enviar "Teste do aviso do kit" "Se você recebeu este aviso, está tudo certo. Toque para abrir o site."; echo "teste enviado"; exit 0; fi
if git log -1 --format=%B | grep -qF "[sem aviso]"; then echo "atualização sem aviso: nada enviado"; exit 0; fi
if git log -1 --format=%B | grep -qF "[avisar agora]"; then
  for i in $(seq 20); do curl -fsS -m 15 "${SITE}versao.txt?v=$RANDOM" 2>/dev/null | cmp -s - versao.txt && break; sleep "${ESPERA:-8}"; done # só avisa com a página nova no ar
  enviar "$TITULO_AGORA" "$TEXTO"; echo "kit antecipado: aviso enviado agora"; exit 0; fi
if grep -qxF "$HOJE" avisado.txt 2>/dev/null; then echo "o kit de hoje já foi avisado antes: nada enviado"; exit 0; fi
ULTIMO=$(ls kits | sort | tail -1)
[ "$ULTIMO" = "$HOJE" ] || { echo "o kit mais recente ($ULTIMO) não é de hoje: nenhum aviso"; exit 0; }
[ "$(date +%H)" -lt 20 ] || { echo "depois das 20h não avisa"; exit 0; }
JA=$(curl -fsS -m 25 --retry 3 --retry-all-errors "$BASE/$CANAL_AVISO/json?poll=1&scheduled=1&since=all" | jq -rs --arg t "$TITULO" --argjson i "$(date -d "$HOJE 00:00" +%s)" '[.[]|select(.title==$t and .time>=$i)]|length')
[ "$JA" = 0 ] || { echo "o aviso de hoje já existe"; exit 0; }
ALVO=$(date -d "$HOJE $HORA_AVISO" +%s)
if [ $((ALVO-AGORA)) -gt 30 ]; then enviar "$TITULO" "$TEXTO" "$ALVO"; echo "aviso agendado para $HORA_AVISO"; else enviar "$TITULO" "$TEXTO"; echo "kit atrasado: aviso enviado agora"; fi
