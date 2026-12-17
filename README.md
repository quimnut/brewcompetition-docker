# brewcompetition-docker
Docker compose for [https://github.com/geoffhumphrey/brewcompetitiononlineentry/](https://github.com/geoffhumphrey/brewcompetitiononlineentry/) using traefik for SSL automation.

As of bcoe&m 3.2.1 email/SMTP is configured through the app's own web admin
(Admin -> Site Preferences -> Email Sending) and stored in the database, so no
SMTP details need to be injected via environment variables.

This docker stack will deploy a baseline_ database on apache2 using the ADMIN_ credentials for the admin user.

It is a work in progress and any contributions are welcome.

This project aims to help home brew clubs quickly deploy a competition website.

## Requirements
A docker environment ($5/m VPS, home NAS, aws/oci/gcs/m$ cloud free tier).

A (sub)domain name to use (possibly free also).

A SMTP email account for sending email (possibly free like mailgun).

## Usage
- Ensure docker, docker compose (v2) and git are installed.
- Clone the configuration with git `git clone https://github.com/quimnut/brewcompetition-docker.git`
- `mkdir -p appdata && touch appdata/acme.json && chmod 600 appdata/acme.json`
- Edit all of the environment variables in docker-compose.yml ensuring you do not miss the the 2 traefik labels containing the DNS hostname of your web site 
- Edit traefik.yml and update the email for your LetsEncrypt SSL cert.
- Make sure your DNS works and your firewall is configured to allow ports 80 and 443.
- `docker compose build`
- `docker compose up -d`
- The first time you run this, if you are a new install appdata/app/ will be populated where the persistent data will be stored
- Now you can stop the container and edit custom.sh, I do this to overwrite the clubs list, as the php code is inside the container image and not persistent.
- to load a database export with any prefix, remove the appdata/app/database directory and copy the dump to appdata/app/loadme.sql, and start the container.

The ADMIN credentials are only applied when a baseline database is used to create a new install.

Email/SMTP is configured after first login under Admin -> Site Preferences -> Email Sending; the baseline database ships with those preference fields ready to fill in.

Wait a minute or 2 for the SSL cert to be installed if you see SSL errors. 

Check the logs via docker, or in the appdata folder.

## Tests
The image build runs self-tests (php syntax + a live hash run, shell syntax, and
assertions that the bcoe&m files we patch still have the shape we expect), so an
upstream release that changes those files fails the build instead of breaking a
deployment. After `docker compose up -d`, run `./tests/smoke.sh` to verify a
fresh install end to end (config wired to the database, baseline loaded, admin
user created, https base_url behind the proxy).

## Known Issues
Does not support non-typical ports (80 and 443 only).
