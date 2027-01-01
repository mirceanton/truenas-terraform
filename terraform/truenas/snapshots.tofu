# Periodic snapshot tasks. Retention and the naming schema come from the live
# tasks; the dataset reference (rather than a literal path) keeps the dependency
# edge and picks up the dataset's own path.
locals {
  # Keyed by dataset; each dataset has exactly one task.
  periodic_snapshots = {
    "tank/Users"           = { lifetime_value = 2, lifetime_unit = "WEEK" }
    "tank/Projects"        = { lifetime_value = 2, lifetime_unit = "WEEK" }
    "tank/Media/Documents" = { lifetime_value = 2, lifetime_unit = "WEEK" }
    "tank/Media/Photos"    = { lifetime_value = 2, lifetime_unit = "WEEK" }
    "tank/Apps"            = { lifetime_value = 2, lifetime_unit = "WEEK" }
    "rusty/Backups"        = { lifetime_value = 7, lifetime_unit = "DAY" }
  }
}

resource "truenas_periodic_snapshot_task" "this" {
  for_each = local.periodic_snapshots

  dataset        = truenas_dataset.this[each.key].name
  recursive      = true
  allow_empty    = true
  enabled        = true
  lifetime_value = each.value.lifetime_value
  lifetime_unit  = each.value.lifetime_unit
  naming_schema  = "auto-%Y-%m-%d_%H-%M"

  schedule = {
    minute = "0"
    hour   = "0"
    dom    = "*"
    month  = "*"
    dow    = "*"
  }
}
