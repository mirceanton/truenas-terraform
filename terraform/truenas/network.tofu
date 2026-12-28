# The storage network interface and the global network settings. eno1 (Management VLAN) stays unmanaged until the UI
# has moved off it.
#
# TrueNAS rejects two interfaces in the same subnet, so storage and the UI share bond0 and are told apart by address.
resource "truenas_network_config" "this" {
  ipv4gateway = "10.255.255.1"
  nameserver1 = "10.0.0.1" # the router; moves to its Storage address together with the UI
}

resource "truenas_network_interface" "bond0" {
  name = "bond0"
  type = "LINK_AGGREGATION"

  # Active-backup: the 10G NIC, with an onboard 1G port as the backup. The first port is the primary.
  lag_protocol = "FAILOVER"
  lag_ports    = ["enp2s0", "eno2"]

  ipv4_dhcp = false
  ipv6_auto = false

  # Order matters: the first address is the source of outbound traffic, and the router only lets .245 out.
  aliases = [
    { address = "10.255.255.245", netmask = 24, type = "INET" }, # SMB, NFS, iSCSI and the exporters
    { address = "10.255.255.244", netmask = 24, type = "INET" }, # UI and API
  ]

  # Without DHCP the gateway and DNS server have to be set already.
  depends_on = [truenas_network_config.this]

  # Destroying this would take all storage offline.
  lifecycle {
    prevent_destroy = true
  }
}
