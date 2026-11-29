# iSCSI: the global config, the storage portal and the Talos initiator group.
# No targets or extents exist on the NAS at the moment. Portals are keyed by
# their comment, which is also how imports.tofu looks them up.
locals {
  iscsi_portals = {
    "STORAGE" = { ip = "10.255.255.245" }
  }
}

resource "truenas_iscsi_global" "this" {
  basename    = "iqn.2005-10.org.freenas.ctl"
  listen_port = 3260
}

resource "truenas_iscsi_portal" "this" {
  for_each = local.iscsi_portals

  comment = each.key

  # TrueNAS rejects a listen address that is not statically configured on the
  # box (a DHCP-held address cannot be used here). The port is read-only on a
  # portal since provider 1.6.0; it follows `listen_port` on truenas_iscsi_global.
  listen = [{ ip = each.value.ip }]
}

resource "truenas_iscsi_initiator" "talos" {
  comment    = "Talos"
  initiators = ["iqn.2017-11.dev.talos:cfac9bff83c2df697e95c5d4ad3e8392"]
}
