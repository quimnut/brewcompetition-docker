#!/usr/bin/env bash
# Post-deploy smoke test for the brewcompetition-docker stack.
# Run after `docker compose up -d` and give the container a minute or two to
# initialise the database on first boot. Checks the app container directly,
# so it works without a public DNS name or a valid SSL cert.
set -euo pipefail
cd "$(dirname "$0")/.."

APP=brewcompetitiononlineentry

fail() { echo "FAIL: $1" >&2; exit 1; }
ok()   { echo "ok: $1"; }
exec_in() { docker compose exec -T "$APP" sh -c "$1"; }

echo "== waiting for mysql to come up =="
for i in $(seq 1 60); do
  if exec_in 'mysql -u root -e "select 1;" >/dev/null 2>&1'; then break; fi
  [ "$i" -eq 60 ] && fail "mysql never started. On macOS/Windows Docker Desktop the /data bind mount is case-insensitive, which MySQL 8.0 rejects (lower_case_table_names mismatch); run on a case-sensitive volume or a Linux host."
  sleep 5
done
ok "mysql is up"

echo "== waiting for the app to come up =="
for i in $(seq 1 60); do
  if exec_in 'curl -fsS -o /dev/null http://localhost/ 2>/dev/null'; then break; fi
  [ "$i" -eq 60 ] && fail "app never responded on http://localhost/"
  sleep 5
done
ok "app responds on http://localhost/"

echo "== apache is not force-redirecting to https (traefik owns ssl) =="
code=$(exec_in 'curl -s -o /dev/null -w "%{http_code}" http://localhost/')
[ "$code" = "200" ] || fail "expected 200 from http://localhost/ but got $code (a 301 means the .htaccess https redirect was not stripped)"
ok "plain http returns 200 (no redirect loop)"

echo "== config.php was created and wired to the database =="
exec_in 'test -f /data/bcoem/site/config.php' || fail "config.php missing (bcoe&m >= 3.1 ships config.sample.php; the init script must create config.php)"
exec_in 'grep -q "^\$prefix = \"baseline_\";" /data/bcoem/site/config.php' || fail "prefix not set to baseline_"
exec_in 'grep -q "^\$username = \"beercomp\";" /data/bcoem/site/config.php' || fail "db username not set"
exec_in 'grep -q "^\$password = \"..\{2,\}\";" /data/bcoem/site/config.php' || fail "db password not set"
ok "config.php present with baseline_ prefix and db credentials"

echo "== baseline database was loaded =="
rows=$(exec_in 'mysql -u root beercomp -sse "select count(*) from baseline_contest_info;"')
[ "$rows" -gt 0 ] || fail "baseline_contest_info is empty"
ok "baseline tables populated ($rows contest rows)"

echo "== admin user was created with a phpass hash =="
exec_in 'mysql -u root beercomp -sse "select password from baseline_users limit 1;"' | grep -q '^\$2a\$' || fail "admin password is not a \$2a\$ phpass hash"
ok "admin user has a valid password hash"

echo "== base_url resolves to https behind the proxy (X-Forwarded-Proto honoured) =="
# paths.php require_once's config.php, so set the proxy headers before requiring it.
base=$(exec_in 'php -r "\$_SERVER[\"HTTP_X_FORWARDED_PROTO\"]=\"https\"; \$_SERVER[\"SERVER_NAME\"]=\"localhost\"; require \"/var/www/html/paths.php\"; echo \$base_url;" 2>/dev/null')
case "$base" in
  https://*) ok "base_url = $base" ;;
  *) fail "base_url did not become https under X-Forwarded-Proto (got: $base)" ;;
esac

echo
echo "all smoke checks passed"