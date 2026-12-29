# iSCSI volumes for the Garage object store on the admin cluster. The cluster mounts them as static
# PersistentVolumes, so they outlive its PVCs.
#
# Sizes are limits, not reservations: the zvols are sparse.
locals {
  garage_volumes = {
    garage-metadata = { zvol = "${truenas_dataset.this["tank/Apps/Garage"].name}/metadata", gib = 16 }
    garage-data     = { zvol = "${truenas_dataset.this["tank/Apps/Garage"].name}/data", gib = 500 }
  }
}

resource "truenas_zvol" "garage" {
  for_each = local.garage_volumes

  name     = each.value.zvol
  volsize  = each.value.gib * 1024 * 1024 * 1024
  sparse   = true
  comments = "Admin cluster Garage ${trimprefix(each.key, "garage-")}"

  lifecycle {
    prevent_destroy = true
  }
}

resource "truenas_iscsi_portal" "storage" {
  comment = "STORAGE"
  listen  = [{ ip = "10.255.255.245" }]
}

# CHAP login for the Garage volumes. The cluster reads it from 1Password, where
# `infrastructure/1password/kubernetes-utils-truenas` puts it. It isn't rotated: a volume only picks up a new secret
# when it is mounted again, so until then a dropped connection couldn't log back in.
resource "random_password" "garage_chap" {
  length  = 16 # the longest TrueNAS accepts
  special = false
}

resource "truenas_iscsi_auth" "garage" {
  tag    = 1
  user   = "garage"
  secret = random_password.garage_chap.result

  secret_wo_version = parseint(substr(sha256(random_password.garage_chap.result), 0, 8), 16)
}

output "garage_chap" {
  description = "CHAP login of the Garage iSCSI volumes"
  value = {
    username = truenas_iscsi_auth.garage.user
    password = random_password.garage_chap.result
  }
  sensitive = true
}

resource "truenas_iscsi_target" "garage" {
  for_each = local.garage_volumes

  name = each.key
  mode = "ISCSI"

  # Only the admin cluster's node may connect, and it has to log in.
  auth_networks = ["10.0.20.10/32"]
  groups = [{
    portal     = truenas_iscsi_portal.storage.id
    authmethod = "CHAP"
    auth       = truenas_iscsi_auth.garage.tag
  }]
}

resource "truenas_iscsi_extent" "garage" {
  for_each = local.garage_volumes

  name    = each.key
  type    = "DISK"
  disk    = "zvol/${truenas_zvol.garage[each.key].name}"
  enabled = true
}

resource "truenas_iscsi_targetextent" "garage" {
  for_each = local.garage_volumes

  target = truenas_iscsi_target.garage[each.key].id
  extent = truenas_iscsi_extent.garage[each.key].id
  lunid  = 0
}
