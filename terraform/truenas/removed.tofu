# One-apply leftovers; delete once an apply with them has gone through.

# The `terraform` user was only used for SSH. It is moved off the `prevent_destroy` resource so it can be deleted.
# Deleting it also removes its private group and ~/.ssh; the tank/Users/terraform dataset stays.
moved {
  from = truenas_user.this["terraform"]
  to   = truenas_user.retired
}

removed {
  from = truenas_user.retired

  lifecycle {
    destroy = true
  }
}

# TrueNAS deletes the group together with the user, so it is only dropped from state.
moved {
  from = truenas_group.this["terraform"]
  to   = truenas_group.retired
}

removed {
  from = truenas_group.retired

  lifecycle {
    destroy = false
  }
}

# The global iSCSI settings are a singleton and stay on the NAS.
removed {
  from = truenas_iscsi_global.this

  lifecycle {
    destroy = false
  }
}
