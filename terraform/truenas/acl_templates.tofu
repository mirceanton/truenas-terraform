# Custom ACL template for the shared homelab datasets.
locals {
  acl_rwx = { READ = true, WRITE = true, EXECUTE = true }
}

resource "truenas_acl_template" "homelab" {
  name    = "CUSTOM_HOMELAB"
  acltype = "POSIX1E"

  acl = jsonencode(concat(
    [
      for tag in ["USER_OBJ", "GROUP_OBJ", "MASK"] : { tag = tag, default = true, perms = local.acl_rwx }
    ],
    [{ tag = "OTHER", default = true, perms = { READ = false, WRITE = false, EXECUTE = false } }],
    [
      for tag in ["USER_OBJ", "GROUP_OBJ", "MASK"] : { tag = tag, default = false, perms = local.acl_rwx }
    ],
    [
      { tag = "OTHER", default = false, perms = { READ = true, WRITE = false, EXECUTE = true } },
      { tag = "GROUP", default = false, perms = local.acl_rwx, id = truenas_group.this["Homelab"].gid },
    ],
  ))
}
