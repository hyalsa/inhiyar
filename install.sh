#!/usr/bin/env bash
# يشغّل لعبة "انهيار" على السيرفر في حاوية Docker مستقلة.
# ما يلمس أي خدمة ثانية: مجلد جديد /opt/inhiyar، حاوية جديدة اسمها inhiyar، ومنفذ فاضي.
# إعادة تشغيل نفس الأمر = تحديث اللعبة لآخر نسخة.
# الحذف الكامل:  docker rm -f inhiyar && rm -rf /opt/inhiyar
set -euo pipefail

DIR="${INHIYAR_DIR:-/opt/inhiyar}"
NAME=inhiyar
RAW=https://raw.githubusercontent.com/hyalsa/inhiyar/main/index.html

command -v docker >/dev/null 2>&1 || { echo "❌ Docker غير موجود على هذا السيرفر"; exit 1; }

# 1) تنزيل اللعبة
mkdir -p "$DIR"
curl -fsSL "$RAW" -o "$DIR/index.html.new"
grep -q 'inhiyar' "$DIR/index.html.new" || { echo "❌ فشل تنزيل اللعبة"; rm -f "$DIR/index.html.new"; exit 1; }
mv "$DIR/index.html.new" "$DIR/index.html"
chmod 755 "$DIR"; chmod 644 "$DIR/index.html"

port_busy() { command -v ss >/dev/null 2>&1 && ss -ltnH 2>/dev/null | awk '{print $4}' | grep -qE "[:.]$1\$"; }

# 2) تشغيل الحاوية (أو تحديثها لو موجودة)
if docker ps -a --format '{{.Names}}' | grep -qx "$NAME"; then
  docker start "$NAME" >/dev/null
  PORT=$(docker port "$NAME" 80/tcp | head -1 | sed 's/.*://')
  echo "✅ تم تحديث اللعبة"
else
  PORT=""
  for P in $(seq 8090 8110); do
    port_busy "$P" && continue
    if docker run -d --name "$NAME" --restart unless-stopped -p "$P:80" \
         -v "$DIR:/usr/share/nginx/html:ro" nginx:alpine >/dev/null 2>&1; then PORT=$P; break; fi
    docker rm -f "$NAME" >/dev/null 2>&1 || true
  done
  [ -n "$PORT" ] || { echo "❌ ما لقيت منفذ فاضي بين 8090 و8110"; exit 1; }
  echo "✅ تم تشغيل اللعبة"
fi

IP=$(curl -4 -fsS --max-time 5 https://api.ipify.org 2>/dev/null || hostname -I 2>/dev/null | awk '{print $1}')
echo
echo "🎮 رابط اللعبة:  http://$IP:$PORT/"
echo
echo "──────── انسخ من هنا وأرسله لـ Claude (معلومات للقراءة فقط) ────────"
echo "game_port=$PORT"
echo "[ports 80/443]"
(ss -ltnpH 2>/dev/null | grep -E '[:.](80|443)[[:space:]]' | awk '{print $4, $NF}') || echo "none"
echo "[containers]"
docker ps --format '{{.Names}} | {{.Image}} | {{.Ports}}'
echo "[host nginx]"
(command -v nginx >/dev/null 2>&1 && nginx -v 2>&1) || echo "none"
echo "────────────────────────────────────────────────────────────────────"
