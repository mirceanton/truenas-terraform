locals {
  b2_backup_bucket = "mirceanton-truenas-backup"

  b2_backup_schedule = {
    minute = "0"
    hour   = "0"
    dom    = "*"
    month  = "*"
    dow    = "*"
  }

  # Keyed by description, which is the task's label (cloud sync tasks have no
  # name field).
  cloud_sync_tasks = {
    "B2 - Users - Mircea"         = { path = "/mnt/tank/Users/mircea", folder = "/Users/mircea" }
    "B2 - Users - Bianca"         = { path = "/mnt/tank/Users/bianca", folder = "/Users/bianca" }
    "B2 - Projects - mirceanton"  = { path = "/mnt/tank/Projects/mirceanton", folder = "/Projects/mirceanton" }
    "B2 - Projects - bomkii"      = { path = "/mnt/tank/Projects/bomkii", folder = "/Projects/bomkii" }
    "B2 - Projects - BehindGates" = { path = "/mnt/tank/Projects/BehindGates", folder = "/Projects/BehindGates" }
    "B2 - Projects - Drums"       = { path = "/mnt/tank/Projects/Drums", folder = "/Projects/Drums" }
    "B2 - Media - Documents"      = { path = "/mnt/tank/Media/Documents", folder = "/Media/Documents" }
    "B2 - Media - Photos"         = { path = "/mnt/tank/Media/Photos", folder = "/Media/Photos" }
    "B2 - Apps" = {
      path     = "/mnt/tank/Apps"
      folder   = "/Apps"
      snapshot = false
      exclude  = [] # leaving it out would keep the old value on the NAS
    }
  }
}

# Compared with the old deevus/truenas resources: the B2 bucket/folder live in
# the `attributes` JSON document instead of a `b2 {}` block, `direction` and
# `transfer_mode` are upper case, `credentials` is already a number, and the
# client-side encryption settings are a flat boolean plus write-only
# `encryption_password` / `encryption_salt`.
resource "truenas_cloudsync_task" "b2" {
  for_each = local.cloud_sync_tasks

  description   = each.key
  path          = each.value.path
  credentials   = truenas_cloudsync_credentials.b2.id
  direction     = "PUSH"
  transfer_mode = "SYNC"
  transfers     = 16
  snapshot      = try(each.value.snapshot, true)
  exclude       = try(each.value.exclude, null)

  # TrueNAS stores the B2 backend's own defaults next to bucket/folder
  # (chunk_size 96 MiB, fast_list off). They are declared at those live values
  # so the document here is the whole document the NAS holds.
  attributes = jsonencode({
    bucket     = local.b2_backup_bucket
    chunk_size = 96
    fast_list  = false
    folder     = each.value.folder
  })

  # The password and salt are write-only: sent when a task is created (or when
  # `encryption` is switched on), never stored in state and never re-sent on an
  # ordinary update. `encryption_wo_version` is deliberately left unset, so
  # adopting the existing tasks does not re-send them: the tasks keep exactly
  # the keys their existing B2 data was encrypted with. Set it (and bump it)
  # only to deliberately push new values.
  encryption          = true
  encryption_password = var.b2_backup_encryption_password
  encryption_salt     = var.b2_backup_encryption_salt

  schedule = local.b2_backup_schedule
}
