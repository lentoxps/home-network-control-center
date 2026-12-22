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

# Vérifications locales : config Compose, syntaxe du script, secrets dans l'historique Git.
# Si gitleaks est installé et détecte un secret, la cible échoue (pas de "OK").
# S'il n'est pas installé, le scan est ignoré avec un message explicite.
check:
	docker compose config --quiet
	bash -n scripts/fix-colima-dns.sh
	@if command -v gitleaks >/dev/null 2>&1; then \
		gitleaks git . --no-banner --redact; \
	else \
		echo "gitleaks non installé (scan ignoré)"; \
	fi
	@echo "OK"
