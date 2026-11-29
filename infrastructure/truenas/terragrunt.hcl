include "root" {
  path = find_in_parent_folders("root.hcl")
}

terraform {
  source = "../../terraform/truenas"
}

inputs = {
  # Storage VLAN address: the MikroTik firewall lets the self-hosted runners (PN64) reach the NAS on 443 there,
  # but not on the management VLAN (nas.mgmt). TLS verification is off, so the hostname mismatch is fine.
  truenas_endpoint = "wss://nas.stor.h.mirceanton.com/api/current"
  truenas_api_key  = get_env("TF_VAR_truenas_api_key")

  b2_backup_account             = get_env("TF_VAR_b2_backup_account")
  b2_backup_key                 = get_env("TF_VAR_b2_backup_key")
  b2_backup_encryption_password = get_env("TF_VAR_b2_backup_encryption_password")
  b2_backup_encryption_salt     = get_env("TF_VAR_b2_backup_encryption_salt")
}
