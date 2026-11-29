# SMART self-tests. TrueNAS 25.10 runs these as cron jobs. `*` covers every disk, including ones added later.
locals {
  smart_tests = {
    SHORT = { hour = "4", dom = "1,8,15,22,29" }
    LONG  = { hour = "0", dom = "2" }
  }
}

resource "truenas_cronjob" "smart_test" {
  for_each = local.smart_tests

  description = "S.M.A.R.T. Test"
  user        = "root"
  command     = "midclt call disk.smart_test ${each.key} '[\"*\"]'"
  enabled     = true
  stdout      = true
  stderr      = true

  schedule = {
    minute = "00"
    hour   = each.value.hour
    dom    = each.value.dom
    month  = "*"
    dow    = "*"
  }
}
