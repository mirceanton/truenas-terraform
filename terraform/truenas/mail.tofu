# Outgoing mail through Migadu. Migadu only accepts the authenticated mailbox as the sender.
#
# The provider cannot clear a GMail OAuth setup: while one exists TrueNAS sends through it and ignores these
# SMTP settings. Remove it once in the UI (System > General Settings > Email, send mail method "SMTP").
resource "truenas_mail" "this" {
  fromemail      = var.smtp_username
  fromname       = "TrueNAS"
  outgoingserver = "smtp.migadu.com"
  port           = 465
  security       = "SSL"
  smtp           = true
  user           = var.smtp_username

  # Write-only, so it is only sent when the version changes. cloud-terraform rotates the password, so the version is
  # derived from it: the first 32 bits of its hash.
  pass            = var.smtp_password
  pass_wo_version = parseint(substr(sha256(var.smtp_password), 0, 8), 16)
}

# The "E-Mail" alert service. Alerts go to the address of the `mirk` NAS user, so it is not written here.
resource "truenas_alert_service" "email" {
  name       = "E-Mail"
  level      = "WARNING"
  enabled    = true
  attributes = jsonencode({ type = "Mail", email = data.truenas_user.current["mirk"].email })
}
