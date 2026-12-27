# iSCSI volumes for the Garage object store on the admin cluster. The cluster mounts them as static
# PersistentVolumes, so they outlive its PVCs.
#
# Sizes are limits, not reservations: the zvols are sparse.
locals {
  garage_volumes = {
    metadata = 16 * 1024 * 1024 * 1024
    data     = 500 * 1024 * 1024 * 1024
  }
}

resource "truenas_zvol" "garage" {
  for_each = local.garage_volumes

  name     = "${truenas_dataset.this["tank/Garage-iscsi"].name}/${each.key}"
  volsize  = each.value
  sparse   = true
  comments = "Admin cluster Garage ${each.key}"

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

  name = "admin-garage-${each.key}"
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

  name    = "admin-garage-${each.key}"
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
