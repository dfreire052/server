# Common operations for the davidfreire.dev.br platform (run on the EC2).
COMPOSE := docker compose -f docker-compose.ec2.yml
PORTFOLIO := ghcr.io/dfreire052/portfolio:latest

.PHONY: pull up down cutover rollback logs

# Pull every image used by the stack (no downtime).
pull:
	$(COMPOSE) pull

# Start the whole stack (caddy + portfolio + doc-miner).
up:
	$(COMPOSE) up -d

# Stop the whole stack.
down:
	$(COMPOSE) down

# Switch the box from the standalone portfolio to the Caddy + portfolio + doc-miner
# stack. Brief downtime while port 80 moves from the old portfolio container to Caddy.
cutover: pull
	-docker stop portfolio
	-docker rm portfolio
	$(MAKE) up

# Undo the cutover: stop the stack and restore the standalone portfolio on host:80.
rollback: down
	docker run -d --name portfolio --restart unless-stopped -p 80:80 $(PORTFOLIO)

# Tail the stack logs (Caddy is usually the useful one).
logs:
	$(COMPOSE) logs -f
