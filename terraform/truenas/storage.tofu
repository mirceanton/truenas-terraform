# Storage: pools and datasets.
#
# Pools already exist (they were created in the UI) and are read-only inputs
# here, so they are data sources: this configuration only needs their numeric
# ids (scrub tasks are per pool and take that id).
data "truenas_pool" "this" {
  for_each = toset(["tank", "scratch", "rusty", "torrent"])
  name     = each.key
}

# Datasets that already exist on the box. Each is adopted with an
# import block in imports.tofu: no data is created, moved or deleted.
#
# Only properties that are set *locally* on the dataset are declared below.
# The provider reports an inherited/default ZFS property as unset, so
# declaring an inherited value would make the first apply convert that
# inherited property into a local one on every dataset (a real change to how
# the pool inherits properties) for no benefit. Everything not declared here
# follows its parent / the ZFS default and is left unmanaged. The values were
# read off the live box (November 2026).
locals {
  datasets = {
    "rusty"                     = { aclmode = "DISCARD", acltype = "posix", atime = "OFF", compression = "lz4" }
    "rusty/Backups"             = {}
    "rusty/Backups/TimeMachine" = {}
    "rusty/Media"               = { atime = "OFF", recordsize = "1M" }
    "rusty/Media/Movies"        = { aclmode = "RESTRICTED", acltype = "nfsv4", recordsize = "1M" }
    "rusty/Media/TV_Shows"      = { aclmode = "RESTRICTED", acltype = "nfsv4", recordsize = "1M" }
    "scratch"                   = { aclmode = "DISCARD", acltype = "posix", atime = "OFF", compression = "lz4" }
    "scratch/Nexus_Data"        = { aclmode = "PASSTHROUGH", acltype = "nfsv4", atime = "OFF", copies = 1 }
    "scratch/Torrent_Downloads" = { aclmode = "PASSTHROUGH", acltype = "nfsv4", atime = "OFF", copies = 1 }
    "tank"                      = { aclmode = "DISCARD", acltype = "posix", atime = "OFF", compression = "lz4" }
    "tank/Apps"                 = { aclmode = "PASSTHROUGH", acltype = "nfsv4", atime = "OFF", copies = 1 }
    "tank/Apps/Garage"          = { aclmode = "PASSTHROUGH", acltype = "nfsv4", atime = "OFF", copies = 1 }
    "tank/Apps/Immich"          = { aclmode = "PASSTHROUGH", acltype = "nfsv4", atime = "OFF", compression = "lz4" }
    "tank/Media"                = { aclmode = "RESTRICTED", acltype = "nfsv4", copies = 1 }
    "tank/Media/3D_Models"      = { aclmode = "PASSTHROUGH", acltype = "nfsv4", atime = "OFF", copies = 1 }
    "tank/Media/Books"          = { aclmode = "PASSTHROUGH", acltype = "nfsv4", atime = "OFF", copies = 1 }
    "tank/Media/Documents"      = { copies = 1 }
    "tank/Media/Music"          = { copies = 1 }
    "tank/Media/Photos"         = { aclmode = "PASSTHROUGH", acltype = "nfsv4", atime = "OFF", copies = 1 }
    "tank/Projects"             = {}
    "tank/Projects/BehindGates" = {}
    "tank/Projects/Drums"       = { aclmode = "RESTRICTED", acltype = "nfsv4", copies = 1 }
    "tank/Projects/bomkii"      = { aclmode = "RESTRICTED", acltype = "nfsv4", copies = 1 }
    "tank/Projects/mirceanton"  = { aclmode = "RESTRICTED", acltype = "nfsv4", copies = 1 }
    "tank/Users"                = {}
    "tank/Users/bianca"         = { copies = 1 }
    "tank/Users/hermes"         = { aclmode = "PASSTHROUGH", acltype = "nfsv4", atime = "OFF", copies = 1 }
    "tank/Users/mircea"         = { copies = 1 }
    "tank/Users/terraform"      = { copies = 1 }
    "torrent"                   = { aclmode = "DISCARD", acltype = "posix", atime = "OFF", compression = "lz4" }
    "torrent/Nexus_Data"        = {}
    "torrent/Torrent_Downloads" = {}
  }
}

resource "truenas_dataset" "this" {
  for_each = local.datasets

  name        = each.key
  aclmode     = try(each.value.aclmode, null)
  acltype     = try(each.value.acltype, null)
  atime       = try(each.value.atime, null)
  comments    = try(each.value.comments, null)
  compression = try(each.value.compression, null)
  copies      = try(each.value.copies, null)
  recordsize  = try(each.value.recordsize, null)
  snapdir     = try(each.value.snapdir, null)

  # `acltype` and `type` are create-only on TrueNAS: a change is planned as a
  # replace, i.e. destroying and recreating the dataset. The provider itself
  # refuses to delete a non-empty dataset without `force_destroy` (left unset
  # here, and import sets it to false); this guard additionally fails the
  # plan before any such replacement is even proposed.
  lifecycle {
    prevent_destroy = true
  }
}
