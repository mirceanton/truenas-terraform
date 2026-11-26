# One-cycle migration file: forget the TrueNAS apps without touching them.
#
# The apps (traefik, dozzle, exporters, garage, keycloak + lldap, nexus, zot) move to the Kubernetes "utils"
# cluster and are no longer managed from this repo. Deleting their resource blocks alone would make OpenTofu
# *destroy* them on the next apply (i.e. `app.delete` on the NAS). These `removed` blocks with
# `destroy = false` instead drop them from state only: the apps keep running on the NAS, untouched, until
# they are decommissioned by hand once the utils cluster has taken over.
#
# The generated app credentials (random_password / random_id) are forgotten the same way. Their values live
# on in the running apps and in the 1Password items the (now deleted) infrastructure/1password/* units wrote.
#
# Delete this file once an apply with it has gone through (the state then no longer has these addresses, and
# a `removed` block for an address that is not in state is a no-op).

removed {
  from = truenas_app.traefik
  lifecycle { destroy = false }
}

removed {
  from = truenas_app.dozzle
  lifecycle { destroy = false }
}

removed {
  from = truenas_app.exporters
  lifecycle { destroy = false }
}

removed {
  from = truenas_app.garage
  lifecycle { destroy = false }
}

removed {
  from = truenas_app.keycloak
  lifecycle { destroy = false }
}

removed {
  from = truenas_app.nexus
  lifecycle { destroy = false }
}

removed {
  from = truenas_app.zot
  lifecycle { destroy = false }
}

removed {
  from = random_password.traefik_dashboard_admin
  lifecycle { destroy = false }
}

removed {
  from = random_password.dozzle_admin
  lifecycle { destroy = false }
}

removed {
  from = random_id.garage_rpc_secret
  lifecycle { destroy = false }
}

removed {
  from = random_password.garage_admin_token
  lifecycle { destroy = false }
}

removed {
  from = random_password.garage_webui_admin
  lifecycle { destroy = false }
}

removed {
  from = random_password.keycloak_admin
  lifecycle { destroy = false }
}

removed {
  from = random_password.keycloak_db
  lifecycle { destroy = false }
}

removed {
  from = random_password.lldap_jwt_secret
  lifecycle { destroy = false }
}

removed {
  from = random_password.lldap_admin
  lifecycle { destroy = false }
}

removed {
  from = random_password.zot_admin
  lifecycle { destroy = false }
}
