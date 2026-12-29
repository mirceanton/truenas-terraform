# One Backblaze B2 credential for all six cloud sync tasks.
#
# `provider_config` is the API's `provider` field (renamed because `provider` is
# reserved in the Terraform language): a JSON document that must carry the
# `type` discriminator. The application key is kept out of it and out of state:
# it goes through the write-only `provider_secrets_wo` overlay, which is merged
# into the document when it is sent. The overlay is sent on create and whenever
# `provider_secrets_wo_version` changes. cloud-terraform rotates the key, so the
# version is derived from it: the first 32 bits of its hash.
resource "truenas_cloudsync_credentials" "b2" {
  name = "Backblaze B2"

  provider_config = jsonencode({
    type    = "B2"
    account = var.b2_backup_account
  })

  provider_secrets_wo         = jsonencode({ key = var.b2_backup_key })
  provider_secrets_wo_version = parseint(substr(sha256(var.b2_backup_key), 0, 8), 16)
}
