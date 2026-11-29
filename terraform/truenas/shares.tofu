# SMB and NFS shares, plus the two service singletons.
#
# SMB shares are keyed by share name, NFS exports by path. The `id` on each NFS
# export is the live TrueNAS share id: the provider can only import an export
# by that id and there is no lookup by path, so imports.tofu uses it (and
# checks that it really points at this path before importing). The resources
# themselves never use it.
locals {
  smb_shares = {
    "Backups - TimeMachine" = { path = "/mnt/rusty/Backups/TimeMachine", purpose = "TIMEMACHINE_SHARE" }
    "Media - 3D Models"     = { path = "/mnt/tank/Media/3D_Models", purpose = "DEFAULT_SHARE" }
    "Media - Books"         = { path = "/mnt/tank/Media/Books", purpose = "DEFAULT_SHARE" }
    "Media - Documents"     = { path = "/mnt/tank/Media/Documents", purpose = "DEFAULT_SHARE" }
    "Media - Movies"        = { path = "/mnt/rusty/Media/Movies", purpose = "DEFAULT_SHARE" }
    "Media - Music"         = { path = "/mnt/tank/Media/Music", purpose = "DEFAULT_SHARE" }
    "Media - Photos"        = { path = "/mnt/tank/Media/Photos", purpose = "DEFAULT_SHARE" }
    "Media - TV Shows"      = { path = "/mnt/rusty/Media/TV_Shows", purpose = "DEFAULT_SHARE" }
    "Projects"              = { path = "/mnt/tank/Projects", purpose = "DEFAULT_SHARE" }
    "Users"                 = { path = "/mnt/tank/Users", purpose = "DEFAULT_SHARE" }
    "torrent_downloads"     = { path = "/mnt/scratch/Torrent_Downloads", purpose = "DEFAULT_SHARE" }
  }

  nfs_shares = {
    "/mnt/tank/Media/Music"          = { id = 18, mapall_user = "apps", mapall_group = "apps" }
    "/mnt/tank/Media/Documents"      = { id = 35, mapall_user = "apps", mapall_group = "apps" }
    "/mnt/tank/Media/Books"          = { id = 39, mapall_user = "apps", mapall_group = "apps" }
    "/mnt/tank/Media/Photos"         = { id = 54, mapall_user = "apps", mapall_group = "apps" }
    "/mnt/scratch/Torrent_Downloads" = { id = 48 }
    "/mnt/tank/Users/hermes"         = { id = 66 }
    "/mnt/tank/Media/3D_Models" = {
      id            = 62
      comment       = "ModelHub Library"
      maproot_user  = "apps"
      maproot_group = "apps"
    }
    "/mnt/tank/Apps/Immich" = {
      id            = 64
      comment       = "Immich library"
      hosts         = ["10.255.255.15", "10.0.10.10"]
      maproot_user  = "apps"
      maproot_group = "apps"
    }
    "/mnt/tank/Projects/mirceanton" = {
      id           = 65
      comment      = "Projects - Mirceanton"
      mapall_user  = "mirk"
      mapall_group = "Home"
    }
    "/mnt/rusty/Media/Movies" = {
      id           = 67
      comment      = "tank->rusty migration (#1425): mirrors tank export 19; cutover via home-ops #1428"
      mapall_user  = "apps"
      mapall_group = "apps"
    }
    "/mnt/rusty/Media/TV_Shows" = {
      id           = 68
      comment      = "tank->rusty migration (#1425): mirrors tank export 21; cutover via home-ops #1428"
      mapall_user  = "apps"
      mapall_group = "apps"
    }
  }
}

resource "truenas_smb_share" "this" {
  for_each = local.smb_shares

  name      = each.key
  path      = each.value.path
  purpose   = each.value.purpose
  enabled   = true
  browsable = true
}

resource "truenas_nfs_share" "this" {
  for_each = local.nfs_shares

  path          = each.key
  enabled       = true
  comment       = try(each.value.comment, null)
  hosts         = try(each.value.hosts, null)
  mapall_user   = try(each.value.mapall_user, null)
  mapall_group  = try(each.value.mapall_group, null)
  maproot_user  = try(each.value.maproot_user, null)
  maproot_group = try(each.value.maproot_group, null)
}

# SMB/NFS service singletons. TrueNAS has exactly one of each: "create" is an
# update of the existing configuration and "destroy" only forgets it. Only the
# settings that are deliberately configured here are declared; the rest keep
# whatever the server has.
resource "truenas_smb_config" "this" {
  netbiosname     = "TRUENAS"
  workgroup       = "WORKGROUP"
  description     = "TrueNAS Server"
  localmaster     = true
  multichannel    = true
  aapl_extensions = true
  encryption      = "DEFAULT"
  guest           = "nobody"
  unixcharset     = "UTF-8"
  bindip          = ["10.255.255.245"]
}

resource "truenas_nfs_config" "this" {
  # `servers` is left unset: the NAS manages the nfsd thread count itself.
  protocols = ["NFSV3", "NFSV4"]
  bindip    = ["10.255.255.245"]
}
