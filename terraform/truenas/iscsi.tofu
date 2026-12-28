# iSCSI volumes for the Garage object store on the admin cluster. The cluster mounts them as static
# PersistentVolumes, so they outlive its PVCs.
#
# Sizes are limits, not reservations: the zvols are sparse.
#
# "metadata" and "data" are the first set, in tank/Garage-iscsi. Garage is moving to the "garage-*" ones, in
# tank/Apps/Garage.
locals {
  garage_volumes = {
    metadata        = { zvol = "${truenas_dataset.this["tank/Garage-iscsi"].name}/metadata", target = "admin-garage-metadata", gib = 16 }
    data            = { zvol = "${truenas_dataset.this["tank/Garage-iscsi"].name}/data", target = "admin-garage-data", gib = 500 }
    garage-metadata = { zvol = "${truenas_dataset.this["tank/Apps/Garage"].name}/metadata", target = "garage-metadata", gib = 16 }
    garage-data     = { zvol = "${truenas_dataset.this["tank/Apps/Garage"].name}/data", target = "garage-data", gib = 500 }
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

  name = each.value.target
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

  name    = each.value.target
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
