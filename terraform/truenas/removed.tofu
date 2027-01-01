# One-apply leftovers; delete once an apply with them has gone through.
#
# The network is set up by hand now, see `docs/network-setup.md`. `destroy = false` only drops these from the state:
# destroying bond0 would take all storage offline.
removed {
  from = truenas_network_interface.bond0

  lifecycle {
    destroy = false
  }
}

removed {
  from = truenas_network_config.this

  lifecycle {
    destroy = false
  }
}
