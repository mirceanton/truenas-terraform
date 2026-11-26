# One-cycle migration file: forget objects without touching them.
#
# 1. The TrueNAS apps (traefik, dozzle, exporters, garage, keycloak + lldap, nexus, zot) move to the
#    Kubernetes "utils" cluster and are no longer managed from this repo. Deleting their resource blocks alone
#    would make OpenTofu *destroy* them on the next apply (`app.delete` on the NAS). These `removed` blocks with
#    `destroy = false` drop them from state only: the apps keep running on the NAS, untouched, until they are
#    decommissioned by hand once the utils cluster has taken over. The generated app credentials
#    (random_password / random_id) are forgotten the same way; their values live on in the running apps and in
#    the 1Password items the (now deleted) infrastructure/1password/* units wrote.
#
# 2. The B2 cloud sync credential and tasks were created by the old deevus/truenas provider. Their state
#    entries cannot be carried over to the official provider, so they are forgotten here and adopted again
#    under new addresses (truenas_cloudsync_credentials.b2, truenas_cloudsync_task.b2[...]) by imports.tofu.
#
# OpenTofu refreshes a forgotten object before dropping it, through the provider recorded in state, so the
# old provider stays configured for this one apply (`truenas-legacy` in provider.tofu, which needs SSH access
# to the NAS). Delete this file, that provider block and the ssh_* variables once an apply with them has gone
# through: a `removed` block for an address that is no longer in state is a no-op.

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

removed {
  from = truenas_cloudsync_credentials.backblaze_b2
  lifecycle { destroy = false }
}

removed {
  from = truenas_cloudsync_task.users_mircea
  lifecycle { destroy = false }
}

removed {
  from = truenas_cloudsync_task.users_bianca
  lifecycle { destroy = false }
}

removed {
  from = truenas_cloudsync_task.projects_mirceanton
  lifecycle { destroy = false }
}

removed {
  from = truenas_cloudsync_task.projects_bomkii
  lifecycle { destroy = false }
}

removed {
  from = truenas_cloudsync_task.projects_behindgates
  lifecycle { destroy = false }
}

removed {
  from = truenas_cloudsync_task.apps
  lifecycle { destroy = false }
}
