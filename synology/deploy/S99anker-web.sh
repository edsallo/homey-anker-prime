#!/bin/sh
set -eu

case "${1:-}" in
  start)
    config=/volume1/docker/anker-web/deploy/http.anker.conf
    destination=/etc/nginx/conf.d/http.anker.conf
    if ! cmp -s "$config" "$destination"; then
      cp "$config" "$destination"
      nginx -t
      nginx -s reload
    fi
    ;;
esac
