# Assignment Submission Portal - Containerised CI with Jenkins and Docker (CSC418 Lab Final)

The midterm Flask portal, packaged with Docker, run with Docker Compose, and tested and deployed
by a Jenkins pipeline on every push.

```
git push -> GitHub webhook -> tunnel -> Jenkins (localhost:8080)
  -> Build image -> Test with docker run -> Test with Compose -> Deploy (Compose)
  -> Health check -> (bonus) push to Docker Hub
```

## Configuration

| Variable | Meaning | Default (local) | In the container |
|---|---|---|---|
| `DATA_DIR` | Directory holding `submissions.json` | `./data` | `/data` (named volume) |
| `PORT` | Listening port | `5000` | `5000` |
| `HOST` | Listening address | `0.0.0.0` | `0.0.0.0` |
| `HOST_PORT` | Port published by Compose on your computer | `5000` | - |

Run without Docker: `pip install -r requirements.txt`, `python run.py`, `python -m pytest -v`.

## Method 1: Dockerfile

```bash
docker build -t csc418-portal:local .
docker run -d --name portal-run -p 5000:5000 -v portal-run-data:/data csc418-portal:local
# open http://localhost:5000 and save a submission

# persistence proof: remove the container, start a new one with the same volume
docker rm -f portal-run
docker run -d --name portal-run -p 5000:5000 -v portal-run-data:/data csc418-portal:local

# tests (temporary storage, no volume)
docker run --rm csc418-portal:local python -m pytest -v

docker rm -f portal-run      # frees port 5000 before using Method 2
```

## Method 2: Docker Compose

```bash
docker compose up -d --build          # build and start
docker compose run --rm test          # run the tests in the test service
docker compose down                   # remove containers and network; the volume is KEPT
docker compose up -d                  # submissions are still listed
docker volume ls
docker volume inspect csc418-portal-data
```

`docker compose down -v` also **deletes the named volume**, so every saved submission is lost.

The two methods use different volumes (`portal-run-data` and `csc418-portal-data`), so their
saved lists are separate. If port 5000 is busy (macOS AirPlay uses it), set `HOST_PORT=5050`
for Compose or use `-p 5050:5000` with `docker run`.

## Jenkins

### 1. Start Jenkins (skip if the department server already has Docker and the plugins)

```bash
docker compose -f jenkins/compose.yaml up -d --build
docker compose -f jenkins/compose.yaml exec jenkins cat /var/jenkins_home/secrets/initialAdminPassword
```

Open http://localhost:8080, paste the password, choose **Install suggested plugins**, create a user.
On Linux, first set the socket group: `export DOCKER_GID=$(getent group docker | cut -d: -f3)`.

Mounting the Docker socket gives Jenkins full control of the host's Docker. That is acceptable for
a lab machine, not for a shared production server.

### 2. Create the job
New Item > `csc418-portal` > **Pipeline**.
- Triggers: tick **GitHub hook trigger for GITScm polling**.
- Definition: **Pipeline script from SCM** > Git > repository URL > branch `*/main` > script path `Jenkinsfile`.
- Private repository only: add a GitHub token in **Manage Jenkins > Credentials** and select it here.

### 3. Webhook
```bash
ngrok http 8080
```
GitHub > repository > Settings > Webhooks > Add webhook:
- Payload URL: `https://<tunnel-host>/github-webhook/` (keep the final slash)
- Content type: `application/json`; event: **Just the push event**
- Secret (recommended, the tunnel makes Jenkins public): use a long random string, and store the same
  value as a *Secret text* credential selected under **Manage Jenkins > System > GitHub > Advanced**.

Keep the tunnel running during the demonstration.

### 4. Pipeline stages

| Stage | What it does |
|---|---|
| Docker versions | `docker version`, `docker compose version` |
| Build | Builds the image, tagged with the commit SHA and `build-<number>` |
| Test with Docker | `docker run` of pytest in a container from that image |
| Test with Compose | Same tests through the `test` service |
| Deploy | `docker compose up -d --no-build portal`; only reached if both test stages pass |
| Health check | Waits for `healthy`, then sends an HTTP request; fails the build otherwise |
| post: always | Publishes JUnit results, removes temporary test containers |
| post: success | Pushes the image to Docker Hub (bonus) |

### 5. Docker Hub (bonus)
1. Create a Docker Hub access token (read and write).
2. Jenkins > Manage Jenkins > Credentials > add **Username with password**, ID `dockerhub-creds`.
3. In `Jenkinsfile` set `DOCKERHUB_REPO = '<user>/csc418-portal'`, commit and push.

Image URL: `https://hub.docker.com/r/<user>/csc418-portal/tags`

## Demonstration (pass, fail, fix)

```bash
git commit --allow-empty -m "Passing build" && git push
# save a submission at http://localhost:5000

python scripts/demo_defect.py on
git commit -am "Introduce defect: skip URL validation" && git push   # fails, Deploy skipped

python scripts/demo_defect.py off
git commit -am "Fix: restore URL validation" && git push             # passes, data still there
```

---

## Midterm material (not assessed in the final)

The GitHub Actions workflow, report receiver and Pages demo are unchanged and still in the repository:
`.github/workflows/ci.yml`, `receiver/`, `docs/`, `scripts/`. See the Git history for the midterm README.
