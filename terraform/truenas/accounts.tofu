# Local users and groups.
#
# This repository is public, and so are its CI logs, plan comments and drift issues. Full names, e-mail addresses
# and SSH keys are therefore not written here: they are read back from the NAS and marked sensitive, which keeps
# the NAS's values and masks them in plan output. Passwords and sudo rules are not managed.
locals {
  # gid per group
  groups = {
    "Home"        = { gid = 3002, smb = true }
    "Homelab"     = { gid = 3005, smb = true }
    "BehindGates" = { gid = 3001, smb = true }
    "terraform"   = { gid = 3000, smb = false }
    "vlad"        = { gid = 3003, smb = false }
    "truenas_mcp" = { gid = 3004, smb = false }
  }

  # `group` is the primary group, `groups` the additional ones. Membership of `builtin_users` is added by TrueNAS
  # for SMB users and is not listed.
  users = {
    "mirk"        = { uid = 3000, group = "Home", groups = ["Homelab", "BehindGates"] }
    "bomkii"      = { uid = 3001, group = "Home", groups = [] }
    "svc-proxmox" = { uid = 3002, group = "Homelab", groups = [] }
    "vlad"        = { uid = 3004, group = "vlad", groups = ["BehindGates"] }
    "terraform" = {
      uid    = 3003
      group  = "terraform"
      groups = ["Home"]
      smb    = false
      shell  = "/usr/bin/bash"
      home   = "/mnt/tank/Users/terraform"
    }
    "truenas_mcp" = { uid = 3005, group = "truenas_mcp", builtin = ["builtin_administrators"] }
  }
}

data "truenas_group" "builtin" {
  for_each = toset(["builtin_administrators"])
  name     = each.key
}

data "truenas_user" "current" {
  for_each = local.users
  username = each.key
}

resource "truenas_group" "this" {
  for_each = local.groups

  name = each.key
  gid  = each.value.gid
  smb  = each.value.smb

  # `name` and `gid` are create-only: a change would delete and recreate the group.
  lifecycle {
    prevent_destroy = true
  }
}

resource "truenas_user" "this" {
  for_each = local.users

  username = each.key
  uid      = each.value.uid
  group    = truenas_group.this[each.value.group].id
  groups = concat(
    [for g in try(each.value.groups, []) : truenas_group.this[g].id],
    [for g in try(each.value.builtin, []) : data.truenas_group.builtin[g].id],
  )
  smb   = try(each.value.smb, true)
  shell = try(each.value.shell, "/usr/sbin/nologin")
  home  = try(each.value.home, "/var/empty")

  # See the note at the top.
  full_name = sensitive(data.truenas_user.current[each.key].full_name)
  email     = sensitive(data.truenas_user.current[each.key].email)
  sshpubkey = sensitive(data.truenas_user.current[each.key].sshpubkey)

  lifecycle {
    prevent_destroy = true
  }
}
