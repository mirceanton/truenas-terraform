# The ACME (Let's Encrypt) certificate serving the web UI and API, and the Cloudflare DNS-01 authenticator it
# renews with. The NAS renews the certificate itself; it was issued in the UI and is only adopted here.
resource "truenas_acme_dns_authenticator" "cloudflare" {
  name       = "CloudFlare"
  attributes = jsonencode({ authenticator = "cloudflare" })

  # The token is write-only, so it is only sent when the version changes. The version is derived from the token, so that
  # a new one is sent by itself: the first 32 bits of its hash.
  attributes_secrets_wo         = jsonencode({ api_token = var.cloudflare_api_token })
  attributes_secrets_wo_version = parseint(substr(sha256(var.cloudflare_api_token), 0, 8), 16)

  # TrueNAS returns the token inside `attributes`, which would otherwise show as a change on every plan.
  lifecycle {
    ignore_changes = [attributes]
  }
}

resource "truenas_certificate" "ui" {
  name        = "cf_cert"
  create_type = "CERTIFICATE_CREATE_ACME"
  renew_days  = 10

  # Replacing this would break the UI and the API this provider talks to.
  lifecycle {
    prevent_destroy = true
  }
}
