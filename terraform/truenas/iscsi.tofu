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

resource "truenas_iscsi_target" "garage" {
  for_each = local.garage_volumes

  name = each.key
  mode = "ISCSI"

  # There is no CHAP, so access is limited to the admin cluster's node.
  auth_networks = ["10.0.20.10/32"]
  groups = [{
    portal     = truenas_iscsi_portal.storage.id
    authmethod = "NONE"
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

# The previous Garage volumes, about to be deleted. They are moved out of the resources above because
# `prevent_destroy` covers every instance there. `force_destroy` lets the delete include their snapshots, and only
# works once it has been applied, so the delete itself is a separate change.
moved {
  from = truenas_dataset.this["tank/Garage-iscsi"]
  to   = truenas_dataset.old_garage_iscsi
}

moved {
  from = truenas_zvol.garage["metadata"]
  to   = truenas_zvol.old_garage["metadata"]
}

moved {
  from = truenas_zvol.garage["data"]
  to   = truenas_zvol.old_garage["data"]
}

resource "truenas_dataset" "old_garage_iscsi" {
  name          = "tank/Garage-iscsi"
  force_destroy = true
}

resource "truenas_zvol" "old_garage" {
  for_each = { metadata = 16, data = 500 }

  name          = "${truenas_dataset.old_garage_iscsi.name}/${each.key}"
  volsize       = each.value * 1024 * 1024 * 1024
  sparse        = true
  comments      = "Admin cluster Garage ${each.key}"
  force_destroy = true
}
