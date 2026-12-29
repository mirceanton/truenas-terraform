# Retire a protected object

How to delete a dataset, zvol, user or group that this repository manages and protects with `prevent_destroy`.

`prevent_destroy` applies to a whole resource block, so it covers every key of its `for_each`. Removing one key makes the plan fail:

```text
Error: Resource instance cannot be destroyed
```

The way around it is to move that one instance to a temporary address without the protection, and delete it there. Everything else stays protected. Never remove `prevent_destroy` from the shared resource.

| Object                  | PRs | Point of no return       |
| ----------------------- | --- | ------------------------ |
| Dataset or zvol         | 2   | Merging the second PR    |
| User, group             | 2   | Merging the **first** PR |
| Already deleted by hand | 1   | Already passed           |

## Rules

- **Wait for each apply to succeed** before you plan or merge the next PR. A merged PR is not enough.
- **Compare the full plan with the one described here**, resource by resource. Counts alone don't show which object is destroyed. If anything else is destroyed or replaced, stop.
- **Agents: get the owner's explicit approval before merging a PR that deletes something.** Say in the PR what is lost, and list what you could not check.
- **Don't undo a half-finished dataset or zvol deletion with `git revert`.** That destroys the data. See [Changing your mind](#changing-your-mind).
- **Don't delete a whole resource block to retire its last instance.** `prevent_destroy` disappears together with the block, so the plan destroys the object without any error. Follow the steps below for that instance too.

## Datasets and zvols

### Check first

- [ ] **Data:** nothing needs it any more, or it was copied elsewhere and the copy was tested.
- [ ] **Snapshots:** they are deleted too. Snapshots of the parent dataset don't help, because ZFS keeps a dataset's snapshots with that dataset.
- [ ] **Offsite backup:** the cloud sync tasks mirror their source (`PUSH` with `SYNC`). If a task covers a parent folder, its next run also removes the deleted files from the bucket, so save a copy first if you want to keep one. Tasks don't cover zvols.
- [ ] **Children:** list the datasets and zvols below it, on the NAS as well as in the code. `force_destroy` on a dataset deletes all of them, **even those with `prevent_destroy`**, which only guards their own address.
- [ ] **References in the code:** search for the dataset name and its `/mnt/...` path. Look at SMB and NFS shares, snapshot tasks, cloud sync tasks, user home directories and iSCSI extents.
- [ ] **Users outside the code:** open SMB or NFS clients, iSCSI sessions, apps, and shares or tasks that exist only on the NAS. For a volume used by Kubernetes, stop the workload and remove its PersistentVolume first.

### PR 1: prepare

This PR deletes no data. In one change:

1. Remove the instance's key from its `locals` map.
2. Add a `moved` block and an unprotected resource with the same settings and `force_destroy = true`.
3. Remove what uses the object: shares, snapshot and cloud sync tasks, and for a zvol its iSCSI target, extent and target-extent link.

For a dataset, in `terraform/truenas/storage.tofu`:

```hcl
# About to be deleted. It is moved out of `truenas_dataset.this` because `prevent_destroy` covers every instance there.
# `force_destroy` only works once it has been applied, so the delete itself is a separate change.
moved {
  from = truenas_dataset.this["pool/Example"]
  to   = truenas_dataset.retired
}

resource "truenas_dataset" "retired" {
  name          = "pool/Example"
  aclmode       = "PASSTHROUGH" # copy every setting from the `locals` entry
  acltype       = "nfsv4"
  force_destroy = true
}
```

For a zvol, in `terraform/truenas/iscsi.tofu`. The targets, extents and links loop over the same map as the zvols, so removing the key removes them as well:

```hcl
moved {
  from = truenas_zvol.garage["example"]
  to   = truenas_zvol.retired
}

resource "truenas_zvol" "retired" {
  name          = "pool/Example/volume"
  volsize       = 16 * 1024 * 1024 * 1024
  sparse        = true
  comments      = "Example volume" # must match the current value
  force_destroy = true
}
```

When you retire a dataset together with managed children, move each child to its own temporary address in this PR. Build the child's name from the parent, as in `"${truenas_dataset.retired.name}/volume"`, so that the children are destroyed first.

**Expected plan:**

- One move and one in-place update per dataset or zvol. The only changed attribute is `force_destroy = false -> true`, which is stored in the state and changes nothing on the NAS.
- A destroy for each share, task or iSCSI object you removed.
- No destroy or replace of a dataset or zvol. A replace means a setting such as `acltype` doesn't match.

For example, one dataset with two zvols, their iSCSI objects and one snapshot task gave 0 to add, 3 to change, 7 to destroy.

### PR 2: delete

**Merging this PR can't be undone.** Go through the checks above again, then remove the temporary resource and its `moved` block together. If the instance was the last one of a resource you no longer need, its empty block can go too.

**Expected plan:** 0 to add, 0 to change, and one destroy per dataset or zvol, all at the temporary addresses. Each shows `force_destroy = true -> null`. If it says `false -> null`, PR 1 has not been applied.

Nothing is left to clean up afterwards.

### Why two applies are needed

The provider reads `force_destroy` from the state, not from the code, so it has to be applied before the delete. Without it, the provider refuses to delete:

- a dataset with files, snapshots or children
- a zvol with data or snapshots

The plan doesn't warn about this; only the apply fails. That happened in d784681: two datasets were deleted in a single PR without `force_destroy`, and one old snapshot in each made the apply fail after the merge.

If you know that a dataset is completely empty, a single PR like the one for users works. If you are wrong, the apply fails and `main` stays broken until it is fixed, so prefer two PRs.

### Changing your mind

After PR 1 is applied, the object exists only at the temporary address, with `force_destroy` on. A plain revert removes that address, so the plan destroys the real data and creates a new, empty object.

Move it back instead. Restore the key in `locals`, remove the temporary resource and the old `moved` block, and add the reverse move:

```hcl
moved {
  from = truenas_dataset.retired
  to   = truenas_dataset.this["pool/Example"]
}
```

**Expected plan:** one move, one in-place update (`force_destroy = true -> false`), nothing destroyed, plus the shares and tasks you restore. Remove the `moved` block after the apply.

Until then the object has no protection, so don't leave a retirement half finished.

## Users and groups

Accounts have no `force_destroy`, so the first PR already deletes them. The second one only cleans up.

### Check first

- [ ] **References in the code:** NFS `mapall` and `maproot` settings, the SMB guest account, ACL templates, cron jobs and API keys. For a group, also the `group` and `groups` of every user.
- [ ] **Use on the NAS:** active SMB sessions, API keys and tasks that are not in the code.
- [ ] **Files and ACL entries:** files owned by the account stay, and show a numeric owner afterwards. Change the owner first if that matters.
- [ ] **Home directory:** TrueNAS deletes the `.ssh` folder in it. The rest of the home directory and its dataset stay.
- [ ] **Primary group:** decide what happens to it, as described below.

TrueNAS deletes a user's primary group together with the user, unless another user has it as a primary or additional group. So the group needs one of these:

| Primary group                                 | What to do                                                                                     |
| --------------------------------------------- | ---------------------------------------------------------------------------------------------- |
| Other users are in it                         | Nothing, it stays                                                                              |
| Nobody else is in it, and it can go           | Drop it from the state in the same PR, as in the example                                       |
| Nobody else is in it, but you want to keep it | Add another user to it in an earlier PR, or TrueNAS deletes it and the next apply recreates it |

### PR 1: delete

**Merging this PR can't be undone.** A new account with the same name and UID would still lack the password, which is not managed here.

Remove the user, and its private group if it has one, from the `locals` in `terraform/truenas/accounts.tofu`. Then create `terraform/truenas/removed.tofu`:

```hcl
# One-apply leftovers; delete once an apply with them has gone through.

# Moved off the `prevent_destroy` resource so that it can be deleted.
moved {
  from = truenas_user.this["example"]
  to   = truenas_user.retired
}

removed {
  from = truenas_user.retired

  lifecycle {
    destroy = true
  }
}

# Only for a private group. TrueNAS deletes it together with the user, so it is only dropped from the state.
moved {
  from = truenas_group.this["example"]
  to   = truenas_group.retired
}

removed {
  from = truenas_group.retired

  lifecycle {
    destroy = false
  }
}
```

**Expected plan:** 0 to add, 0 to change, 1 to destroy: `truenas_user.retired`. With a private group there is also `1 to forget`, and a warning that `truenas_group.retired` will be removed from the state but not destroyed.

To delete a group on its own, use the group's `moved` block with `destroy = true`. This has not been done here yet. Make sure that it is nobody's primary group first, because TrueNAS moves such users to `nogroup`.

### PR 2: clean up

After the apply, delete `removed.tofu`, or only the blocks that were applied if it holds others. **Expected plan:** no changes.

Leftover blocks do nothing by themselves, but adding the same key again later fails with `Moved object still exists`.

## Objects that were deleted by hand

The next plan notices that the object is gone. `prevent_destroy` doesn't object, because nothing is destroyed. What happens then depends on the object:

| Object        | What the plan does while it is still in the code                                       |
| ------------- | -------------------------------------------------------------------------------------- |
| Dataset, zvol | Plans to **create it again, empty**                                                    |
| Group         | Plans to create it again                                                               |
| User          | Fails with `User not found`, because `accounts.tofu` also reads each user from the NAS |
| Pool          | Fails, because the pools are read from the NAS                                         |

Fix it with one PR, before another merge or a scheduled apply recreates the object:

1. Remove its key from `locals`, and everything that refers to it. For a pool, that includes its scrub task and all its datasets.
2. Remove any `moved`, `removed` or temporary resource blocks that were meant to delete it.

Don't add new `moved` or `removed` blocks: there is nothing left to delete. **Expected plan:** nothing to create or destroy for the object itself. Shares and tasks that were still in the code may show as destroyed if they still exist on the NAS.

## Where this comes from

| Commits          | What they show                                                                     |
| ---------------- | ---------------------------------------------------------------------------------- |
| bf2d31b, e1d4794 | A dataset with data, in two PRs                                                    |
| 4a9656c, 0a60482 | A dataset with two zvols, their iSCSI objects and snapshot task, in two PRs        |
| dd0dbaa          | A user with a private group                                                        |
| adfbe74, 5d76c75 | A user whose primary group stays, and the cleanup                                  |
| d784681, d8eef2e | A delete that failed on leftover snapshots, and the cleanup after deleting by hand |
| b4bbd5d          | A dataset that was deleted by hand                                                 |

The rest comes from the source of version 1.12.0 of the TrueNAS provider and of TrueNAS 25.10, and from local tests of the `moved` and `removed` blocks. The certificate and the `bond0` interface are protected as well, but have never been retired, so they are not covered here.
