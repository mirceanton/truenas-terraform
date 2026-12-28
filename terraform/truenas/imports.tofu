# Adoption of objects that already exist on the NAS. Safe to delete once an apply with it has gone through.

import {
  to = truenas_network_config.this
  id = "network_config"
}

import {
  to = truenas_network_interface.bond0
  id = "bond0"
}
