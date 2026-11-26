terraform {
  # Write-only arguments (provider_secrets_wo, encryption_password, encryption_salt) need OpenTofu >= 1.11.
  required_version = ">= 1.11"

  required_providers {
    truenas = {
      source  = "truenas/truenas"
      version = "1.9.3"
    }

    # One-cycle leftovers, see removed.tofu: the state still holds objects created by the old provider
    # (deevus/truenas over SSH) and the random provider. OpenTofu has to configure the provider recorded in
    # state to plan even a `removed { destroy = false }` for those objects (it refreshes them first), so
    # both stay declared until one apply has forgotten them. The local name `truenas-legacy` keeps the
    # `truenas_*` resource types bound to the official provider; the state's provider address
    # (provider["registry.terraform.io/deevus/truenas"]) still resolves to the block below.
    truenas-legacy = {
      source  = "registry.terraform.io/deevus/truenas"
      version = "0.16.0"
    }
    random = {
      source  = "hashicorp/random"
      version = "3.9.1"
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

# The old SSH-based provider, configured only so the removed.tofu blocks can forget what it created. It opens
# an SSH session to the NAS when configured, so the one apply that carries this block has to run from a machine
# that can still SSH into the NAS. Delete it (and the ssh_* variables) right after that apply.
provider "truenas-legacy" {
  host        = var.truenas_host
  auth_method = "ssh"

  ssh {
    port                 = var.ssh_port
    user                 = var.ssh_user
    private_key          = var.ssh_private_key
    host_key_fingerprint = var.ssh_host_key_fingerprint
  }
}
