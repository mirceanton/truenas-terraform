# One-apply leftovers; delete once an apply with them has gone through.

# The `svc-proxmox` user belonged to the retired Proxmox nodes. It is moved off the `prevent_destroy` resource so it
# can be deleted. Its primary group, `Homelab`, stays.
moved {
  from = truenas_user.this["svc-proxmox"]
  to   = truenas_user.retired
}

removed {
  from = truenas_user.retired

  lifecycle {
    destroy = true
  }
}
