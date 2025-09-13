SHELL := /bin/sh
DC := docker compose
DB_URL := postgres://postgres:postgres@localhost:5432/vision_dev

.PHONY: up down restart logs psql smoke cli-info cli-ingest cli-search cli-pg-ingest cli-pg-prune

up:
	$(DC) up -d

down:
	$(DC) down -v

restart: down up

logs:
	$(DC) logs -f

psql:
	docker exec -it vision-pgvector psql -U postgres -d vision_dev

smoke:
	@echo "Running pg smoke against $(DB_URL)"
	@export DATABASE_URL=$(DB_URL); \
	bundle install >/dev/null; \
	ruby pg_smoke.rb

# Optional CLI helpers (memory store)
cli-info:
	bundle exec exe/vision info

cli-ingest:
	bundle exec exe/vision ingest --path tmp/cli

cli-search:
	bundle exec exe/vision search --query "ruby vectors" --k 3

cli-pg-ingest:
	@mkdir -p tmp/cli && printf "CLI PG ingest sample about database and vectors\n" > tmp/cli/sample.txt
	@export DATABASE_URL=$(DB_URL); \
	bundle install >/dev/null; \
	bundle exec exe/vision ingest --folder tmp/cli --use_pg --database_url $$DATABASE_URL --dims 64

cli-pg-prune:
	@export DATABASE_URL=$(DB_URL); \
	bundle exec exe/vision prune --folder tmp/cli --database_url $$DATABASE_URL || true
