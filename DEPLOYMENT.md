# Deployment

Step-by-step guide to deploying a new Brew Competition Online Entry (bcoe&m)
instance with this stack, plus how to import an existing competition database.

## What you get

- One app container: Apache + PHP 8.3 + MySQL 8.3 running bcoe&m 3.2.1
- Traefik as reverse proxy handling Let's Encrypt SSL automatically
- All persistent data (site files, database, logs) under `appdata/app/` —
  the container itself is disposable and can be rebuilt at any time

## Prerequisites

- A Linux host (or any Docker environment) with `docker`, `docker compose`
  (v2) and `git` installed.
  - **Note:** macOS/Windows Docker Desktop is not recommended — its
    case-insensitive `/data` bind mount is rejected by MySQL 8.0
    (`lower_case_table_names` mismatch). Use a Linux host or a
    case-sensitive volume.
- Ports **80 and 443** free on the host and open in your firewall.
  Only these two ports are supported.
- A (sub)domain you control, e.g. `brew.example.com`.
- An SMTP account for sending email (a free tier like Mailgun works).
  You do **not** need it at deploy time — it is configured in the app's
  web admin after first login.

## 1. Clone and prepare

```bash
git clone https://github.com/quimnut/brewcompetition-docker.git
cd brewcompetition-docker
mkdir -p appdata && touch appdata/acme.json && chmod 600 appdata/acme.json
```

`acme.json` is Traefik's Let's Encrypt key storage; it must exist and be
mode 600 before first start.

## 2. Configure

Edit `docker-compose.yml`:

| Setting | What to put |
|---|---|
| `ADMIN_EMAIL` | Admin login email (also becomes the contact email) |
| `ADMIN_PASS` | Admin password — **only applied when the baseline database is created on a fresh install** |
| `TZ` | Your timezone, e.g. `Australia/Brisbane` |
| `Host(...)` in the two `traefik.http.routers.*.rule` labels | Your domain — **both** the `web` and `websecure` router labels must be updated |

Edit `traefik.yml` and set the Let's Encrypt account email:

```yaml
certificatesResolvers:
  tlsChallenge_letsencrypt:
    acme:
      email: you@example.com   # <- change this
```

## 3. DNS and firewall

- Point an A (and/or AAAA) record for your hostname at the server's IP.
- Verify it resolves before building: `dig +short brew.example.com`
- Allow inbound TCP 80 and 443.

## 4. Build and start

```bash
docker compose build
docker compose up -d
```

On first boot the container:

1. Creates `appdata/app/{bcoem,database,logs}` from the image skeleton
2. Generates a random DB password (`appdata/app/database/rando`)
3. Creates `config.php` from the app's `config.sample.php`
4. Creates the `beercomp` database and loads the **baseline** schema,
   setting the admin user from `ADMIN_EMAIL` / `ADMIN_PASS`

Wait 1–2 minutes for the SSL certificate, then check:

```bash
docker compose logs -f brewcompetitiononlineentry
```

## 5. First login and email setup

1. Browse to `https://your.domain` (allow a minute or two for the cert;
   ignore SSL errors until then).
2. Log in with `ADMIN_EMAIL` / `ADMIN_PASS`.
3. Go to **Admin → Site Preferences → Email Sending** and enter your SMTP
   details. They are stored in the database — no env vars or file edits.

## 6. Verify

```bash
./tests/smoke.sh
```

Checks MySQL is up, the app responds, no https redirect loop behind the
proxy, `config.php` is wired correctly, the baseline loaded, the admin user
has a valid password hash, and `base_url` resolves to https behind Traefik.

---

## Optional: import your old database

The stack can load an existing bcoe&m dump with **any table prefix**.

1. Stop the stack:

   ```bash
   docker compose down
   ```

2. Remove the current database (this wipes the MySQL data directory and
   forces a fresh initialisation):

   ```bash
   rm -rf appdata/app/database
   ```

3. Copy your export to `appdata/app/loadme.sql`:

   ```bash
   cp /path/to/your-export.sql appdata/app/loadme.sql
   ```

4. Start the stack:

   ```bash
   docker compose up -d
   ```

   On boot the init script detects `loadme.sql`, derives the table prefix
   from the first `CREATE TABLE ...contest_info` statement in the dump,
   loads it into the `beercomp` database, rewrites `config.php`
   (prefix/user/password) to match, and renames the file to `loaded.sql`
   so it is not loaded twice.

**Caveats:**

- The dump must contain a `*contest_info` table — that is how the prefix is
  detected. Standard bcoe&m exports qualify.
- The dump must be importable by MySQL 8.0.
- `ADMIN_EMAIL` / `ADMIN_PASS` are **ignored** when importing — you log in
  with the admin credentials from your old database.
- To re-import later: `docker compose down`, `rm -rf appdata/app/database`,
  put the dump back as `appdata/app/loadme.sql`, `docker compose up -d`.

## Optional: persistent customisations

The PHP application code lives inside the image, not on the volume. For
changes that must survive rebuilds (e.g. overriding the club list), edit
`appdata/app/custom.sh` — it is copied from the image on first boot and
runs on **every** container start. See the commented `$club_array` example
inside the file.

## Updating later

```bash
git pull
docker compose build
docker compose up -d
```

New application files land in the image skeleton; on start the init script
updates `bootstrap.php`, `MysqliDb.php` and `dbObject.php` in your data
directory when the image versions are newer (keeping `.bak` copies). Your
`config.php` and database are never touched by a rebuild.

## Troubleshooting

| Symptom | Fix |
|---|---|
| SSL errors on first visit | Wait 1–2 min; confirm DNS resolves and ports 80/443 are open; `acme.json` must be mode 600 |
| MySQL never starts (Docker Desktop) | Case-insensitive bind mount — run on a Linux host or case-sensitive volume |
| Redirect loop | The app container's `.htaccess` https redirect is stripped at build time; if you changed the Dockerfile, re-run `./tests/smoke.sh` to check |
| General | `docker compose logs brewcompetitiononlineentry`, or `appdata/app/logs/` |

## Known limitations

- Only ports 80 and 443 are supported (Traefik entrypoints are fixed).
- One hostname per stack (the router labels match a single `Host()`).
