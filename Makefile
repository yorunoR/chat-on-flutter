# compose.yaml の user: "${HOST_UID}:${HOST_GID}" に現在のユーザーの UID/GID を渡す
export HOST_UID := $(shell id -u)
export HOST_GID := $(shell id -g)

.PHONY: up b oc stop down build

up:
	docker compose up

b:
	docker compose exec ai bash

oc:
	docker compose exec ai opencode

stop:
	docker compose stop

down:
	docker compose down

build:
	docker build -t chat-on-hono-flutter:local -f containers/flutter/local/Dockerfile .
	docker compose build
