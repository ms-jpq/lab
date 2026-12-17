.PHONY: nginx
all: nginx

define NGINX_TEMPLATE
nginx: /var/lib/local/nginx/$2.htpasswd
/var/lib/local/nginx/$2.htpasswd: | pkg._
	if [[ -f /.dockerenv ]]; then exit; fi

	tr --delete -- '\n' < '$1' | xargs --no-run-if-empty --max-args 2 -- sudo -- htpasswd -c -b -- '$$@'
endef

$(foreach realm,$(shell printf -- '%s ' /etc/local/nginx/htpasswd/*.env),$(eval $(call NGINX_TEMPLATE,$(realm),$(subst .env,,$(notdir $(realm))))))
