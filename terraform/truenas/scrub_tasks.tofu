# Scrub schedules. TrueNAS keeps exactly one scrub schedule *per pool* (not
# per dataset), so the pool id from the data source is the reference to use,
# and also how imports.tofu looks the live schedule up.
locals {
  scrub_schedules = {
    tank    = { pool = data.truenas_pool.this["tank"].id }
    scratch = { pool = data.truenas_pool.this["scratch"].id }
    rusty   = { pool = data.truenas_pool.this["rusty"].id }
    torrent = { pool = data.truenas_pool.this["torrent"].id }
  }
}

resource "truenas_scrub_task" "this" {
  for_each = local.scrub_schedules

  pool      = each.value.pool
  threshold = 35
  enabled   = true

  schedule = {
    minute = "00"
    hour   = "00"
    dom    = "*"
    month  = "*"
    dow    = "7" # Sunday
  }
}
