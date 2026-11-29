terraform {
  # Write-only arguments (provider_secrets_wo, encryption_password, encryption_salt) need OpenTofu >= 1.11.
  required_version = ">= 1.11"

  required_providers {
    truenas = {
      source  = "truenas/truenas"
      version = "1.9.3"
    }

  }
}

# Official first-party provider: a WebSocket JSON-RPC session against the middleware at /api/current,
# authenticated with an API key. No SSH transport. Requires TrueNAS 25.04 or later.
provider "truenas" {
  endpoint = var.truenas_endpoint
  api_key  = var.truenas_api_key

  # The NAS serves its own UI certificate, which is not in the client's trust store. Switch to
  # `truenas_insecure_tls = false` (plus `ca_cert`, or a publicly trusted certificate on the NAS) to verify it.
  insecure = var.truenas_insecure_tls
}
