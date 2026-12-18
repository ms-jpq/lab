.PHONY: psql
all: psql

PSQL_CLUSTERS := /etc/local/postgresql/clusters.conf
PSQL_DATABASES := $(shell sed -E '/^[[:space:]]*(\#|$$)/d' -- $(PSQL_CLUSTERS))

define PSQL_TEMPLATE
psql: /var/lib/local/postgresql/$1/PG_VERSION
/var/lib/local/postgresql/$1/PG_VERSION: | pkg._
	sudo -- /etc/local/postgresql/libexec/init-db.sh '$1' '$$(@D)'
endef

$(foreach cluster,$(PSQL_DATABASES),$(eval $(call PSQL_TEMPLATE,$(cluster))))

psql: /usr/local/opt/postgresql/pgbouncer.database.ini
/usr/local/opt/postgresql/pgbouncer.database.ini: /usr/local/opt/postgresql/libexec/init-bouncer.sh /usr/local/opt/postgresql/pgbouncer.ini $(PSQL_CLUSTERS)
	sudo -- '$<' '$@' $(PSQL_DATABASES)
