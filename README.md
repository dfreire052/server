# davidfreire.dev.br — production platform

This repository is what runs on the AWS EC2 instance behind `davidfreire.dev.br`:
the reverse-proxy config and the top-level `docker-compose` that tie the services
together. Each service itself lives in its own repo and is pulled from GHCR as an
image.

The host is a free-tier `t3.micro` (1 GB RAM). It serves HTTP on port 80 only — TLS
is handled at the edge by Cloudflare — and keeps its state off-host in Neon
(Postgres) and Cloudflare R2, so the instance itself only runs application containers.

## Architecture

```
Cloudflare (DNS, TLS offload)
   │  HTTP :80
   ▼
EC2 t3.micro (Ubuntu + Docker)
   │
   Caddy ── davidfreire.dev.br        ─► portfolio  (nginx)
        └─ scraper.davidfreire.dev.br ─► doc-miner  (FastAPI, :8000)

state lives off the box: Neon (Postgres) · Cloudflare R2 (blobs)
```

## Services hosted

Two services sit behind the proxy. Both are built in their own repository and
served as images from GHCR.

- **portfolio** — static personal site served by nginx.
  `ghcr.io/dfreire052/portfolio` · [repo](https://github.com/dfreire052/portfolio)
- **doc-miner** — a scraping pipeline (HTML, PDF, Word) that stores documents in
  Postgres + R2 and exposes them through a small REST API and dashboard.
  `ghcr.io/dfreire052/doc-miner` · [repo](https://github.com/dfreire052/doc-miner)

## Networking & security

- Only ports 22 (SSH) and 80 (HTTP) are open in the EC2 Security Group. There's no
  443 on the origin because Cloudflare handles TLS.
- Caddy is the only container published to the host; portfolio and doc-miner sit on
  an internal Docker bridge network and aren't reachable directly.

## Cost & capacity

- It's all free-tier: the `t3.micro`, Neon, and R2. A 2 GB swap file on the instance
  gives some headroom for the 1 GB of RAM.
- Keeping the database and object storage off the host is what makes that feasible —
  the box would struggle to also run Postgres.

## Operations

- Images are built on push to `main` via GitHub Actions and pushed to GHCR. The host
  just pulls and restarts them with `docker compose`.
- Common actions are wrapped in the `Makefile`: `make pull`, `make cutover`,
  `make rollback`, `make logs`.

## Design decisions & constraints

The host is a 1 GB free-tier instance, so most of the design follows from that.

- Postgres and the raw document blobs run **off-host** (Neon and R2). The instance
  only runs app containers, which keeps memory usage predictable.
- TLS is terminated at Cloudflare rather than on the origin — one less thing to manage
  on the box, and the origin only needs to speak HTTP on port 80.
- Composition is plain `docker compose`, not Kubernetes. For two small services on a
  single host that's the proportional choice; k3s would only make sense if the number
  of services grew.
- The infra is managed by hand for now. Once the topology settles it'll move into
  Terraform, importing the existing EC2 rather than recreating it.

## Repository layout

- `Caddyfile` — reverse-proxy routing rules (by hostname)
- `docker-compose.ec2.yml` — caddy + portfolio + doc-miner on a shared Docker network
- `prod.env.example` — template for the doc-miner production env (Neon + R2) → copy to `.env`
- `Makefile` — common operations (pull / cutover / rollback / logs)
