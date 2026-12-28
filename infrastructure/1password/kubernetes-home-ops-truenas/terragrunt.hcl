include "root" { path = find_in_parent_folders("root.hcl") }

terraform {
  source = "git::https://github.com/mirceanton/terraform-modules-1password.git//modules/1password-item?ref=v0.1.1"
}

inputs = {
  vault_name = basename(get_terragrunt_dir())
  notes      = "Managed by Terraform in mirceanton/truenas-terraform."
  #? The home cluster reads nothing from this vault at the moment.
  secrets = {}
}
