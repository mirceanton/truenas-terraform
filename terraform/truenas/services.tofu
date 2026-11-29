# Services. A share does not enable the service that serves it, so the sharing
# services are managed explicitly. iSCSI and SSH are managed to keep them off.
locals {
  services = {
    cifs = true # backs the SMB shares
    nfs  = true # backs the NFS exports

    # Unused since the Steam library target was retired.
    iscsitarget = false

    # Nothing uses SSH: this repo, the MCP servers and democratic-csi all talk to the API.
    ssh = false
  }
}

resource "truenas_service" "this" {
  for_each = local.services

  name    = each.key
  enabled = each.value
  running = each.value
}
