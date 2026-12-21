.PHONY: up down restart ps logs fix-colima

up:
	docker compose up -d

down:
	docker compose down

restart:
	docker compose restart

ps:
	docker compose ps

logs:
	docker compose logs -f --tail=50

fix-colima:
	./scripts/fix-colima-dns.sh
