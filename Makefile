.PHONY: up down restart ps logs fix-colima check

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

# Vérifications locales : config Compose, syntaxe du script, secrets dans l'historique Git
check:
	docker compose config --quiet
	bash -n scripts/fix-colima-dns.sh
	@command -v gitleaks >/dev/null 2>&1 && gitleaks git . --no-banner --redact || echo "gitleaks non installé (ignoré)"
	@echo "OK"
