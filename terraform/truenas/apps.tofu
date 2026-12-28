# Retired apps, replaced by the Kubernetes clusters. They are adopted only to stop and then delete them. The
# `exporters` app stays on the NAS and is not managed here. "registry" is Nexus, and "keycloak" includes LLDAP.
locals {
  retired_apps = toset(["dozzle", "garage", "keycloak", "registry", "traefik", "zot"])
}

import {
  for_each = local.retired_apps
  to       = truenas_app.retired[each.key]
  id       = each.key
}

resource "truenas_app" "retired" {
  for_each = local.retired_apps

  name       = each.key
  custom_app = true
  running    = false

  lifecycle {
    ignore_changes = [custom_compose_config_string]
  }
}
