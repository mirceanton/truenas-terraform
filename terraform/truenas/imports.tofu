# One-cycle migration file: adopt the objects that already exist on the NAS.
#
# Moving from deevus/truenas to the official provider cannot reuse state (different provider, incompatible
# schemas), so every object this configuration manages is brought under OpenTofu with an `import` block
# instead of being created. Imports are planned like any other change: the first `plan` reads each live object
# and compares it with the configuration, and the apply only writes it into state. Nothing is created.
#
# Most of these objects are imported by a numeric TrueNAS id. Rather than hard-coding those ids, they are
# looked up by a natural key (share name, task description, portal comment, ...) with the provider's data
# sources, so an import can only ever pick the object this configuration describes. Two kinds of object have
# no lookup other than by id - NFS exports and the iSCSI target/extent association - so their ids are pinned
# (in shares.tofu and below) and checked against the live object by a postcondition before anything is
# imported: a stale id fails the plan instead of adopting the wrong object.
#
# Import ids, from the provider's ImportState implementations (v1.9.3):
#   dataset / zvol                            dataset path
#   service                                   service name
#   smb_config / nfs_config / iscsi_global    any string (singletons)
#   everything else used here                 numeric id
#
# Delete this file once an apply with it has gone through: an import block whose object is already in state
# is a no-op, and the lookups below would otherwise keep running on every plan for nothing.

# -------------------------------------------------------------------------------------------------
# Lookups
# -------------------------------------------------------------------------------------------------
data "truenas_smb_share" "adopt" {
  for_each = local.smb_shares
  name     = each.key
}

data "truenas_nfs_share" "adopt" {
  for_each = local.nfs_shares
  id       = tostring(each.value.id)

  lifecycle {
    postcondition {
      condition     = self.path == each.key
      error_message = "NFS share id ${each.value.id} exports ${self.path}, not ${each.key}: update its id in shares.tofu before importing."
    }
  }
}

data "truenas_periodic_snapshot_task" "adopt" {
  for_each      = local.periodic_snapshots
  dataset       = each.key
  naming_schema = "auto-%Y-%m-%d_%H-%M"
}

data "truenas_scrub_task" "adopt" {
  for_each = local.scrub_schedules
  pool     = each.value.pool
}

data "truenas_iscsi_portal" "adopt" {
  for_each = local.iscsi_portals
  comment  = each.key
}

data "truenas_iscsi_target" "adopt" {
  name = "mircea-steamlib"
}

data "truenas_iscsi_extent" "adopt" {
  name = "mircea-steamlib"
}

data "truenas_iscsi_targetextent" "adopt" {
  # Live id of the LUN 0 mapping between the target and the extent above.
  id = 11

  lifecycle {
    postcondition {
      condition     = self.target == data.truenas_iscsi_target.adopt.id && self.extent == data.truenas_iscsi_extent.adopt.id
      error_message = "iSCSI target/extent association 11 does not map target mircea-steamlib to extent mircea-steamlib: update its id in imports.tofu before importing."
    }
  }
}

data "truenas_cloudsync_credentials" "adopt" {
  name = "Backblaze B2"
}

data "truenas_cloudsync_task" "adopt" {
  for_each    = local.cloud_sync_tasks
  description = each.key
}

# -------------------------------------------------------------------------------------------------
# Storage
# -------------------------------------------------------------------------------------------------
import {
  for_each = local.datasets
  to       = truenas_dataset.this[each.key]
  id       = each.key
}

import {
  to = truenas_zvol.steamlib
  id = "tank/ZVOLs/mircea-steamlib"
}

import {
  for_each = local.periodic_snapshots
  to       = truenas_periodic_snapshot_task.this[each.key]
  id       = tostring(data.truenas_periodic_snapshot_task.adopt[each.key].id)
}

import {
  for_each = local.scrub_schedules
  to       = truenas_scrub_task.this[each.key]
  id       = tostring(data.truenas_scrub_task.adopt[each.key].id)
}

# -------------------------------------------------------------------------------------------------
# Shares and services
# -------------------------------------------------------------------------------------------------
import {
  for_each = local.smb_shares
  to       = truenas_smb_share.this[each.key]
  id       = tostring(data.truenas_smb_share.adopt[each.key].id)
}

import {
  for_each = local.nfs_shares
  to       = truenas_nfs_share.this[each.key]
  id       = data.truenas_nfs_share.adopt[each.key].id
}

import {
  to = truenas_smb_config.this
  id = "smb_config"
}

import {
  to = truenas_nfs_config.this
  id = "nfs_config"
}

import {
  for_each = local.services
  to       = truenas_service.this[each.key]
  id       = each.key
}

# -------------------------------------------------------------------------------------------------
# iSCSI
# -------------------------------------------------------------------------------------------------
import {
  to = truenas_iscsi_global.this
  id = "iscsi_global"
}

import {
  for_each = local.iscsi_portals
  to       = truenas_iscsi_portal.this[each.key]
  id       = tostring(data.truenas_iscsi_portal.adopt[each.key].id)
}

import {
  # The target's only group names the Talos initiator group.
  to = truenas_iscsi_initiator.talos
  id = tostring(one(data.truenas_iscsi_target.adopt.groups).initiator)
}

import {
  to = truenas_iscsi_target.steamlib
  id = tostring(data.truenas_iscsi_target.adopt.id)
}

import {
  to = truenas_iscsi_extent.steamlib
  id = tostring(data.truenas_iscsi_extent.adopt.id)
}

import {
  to = truenas_iscsi_targetextent.steamlib
  id = tostring(data.truenas_iscsi_targetextent.adopt.id)
}

# -------------------------------------------------------------------------------------------------
# Cloud sync
# -------------------------------------------------------------------------------------------------
import {
  to = truenas_cloudsync_credentials.b2
  id = tostring(data.truenas_cloudsync_credentials.adopt.id)
}

import {
  for_each = local.cloud_sync_tasks
  to       = truenas_cloudsync_task.b2[each.key]
  id       = tostring(data.truenas_cloudsync_task.adopt[each.key].id)
}
