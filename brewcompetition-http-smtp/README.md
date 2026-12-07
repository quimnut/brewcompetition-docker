# brewcompetition-http-smtp

http image for use behind an edge router like traefik.

https://hub.docker.com/repository/docker/quimnut/brewcompetition-http-smtp

To import a previos comps db;
After running once to initialise, remove database directory and leave a file called loadme.sql in appdata/app/

To customise bcoe&m source (like clubs list) so it's persistant across restarts
edit custom.sh in appdata/app/

Email/SMTP (bcoe&m >= 3.1.0) is configured in the app's web admin under
Site Preferences -> Email Sending and stored in the database; no env vars needed.

```
docker run -d \
  -p 80:80 \
  -v /your/brewcompdata:/data \
  -e ADMIN_EMAIL=your@email.yay \
  -e ADMIN_PASS=paStrYSt00ts \
  -e TZ=Australia/Brisbane \
  <image>:<tag>
```
