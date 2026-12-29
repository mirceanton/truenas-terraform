# Operating procedures

Changes to this repository that take more than one pull request, or that can destroy data if done in the wrong order. They are written for both people and AI agents.

Every merge to `main` is applied to the NAS automatically, so in these documents one PR means one apply.

| Procedure                                                | Use it to                                                                  |
| -------------------------------------------------------- | -------------------------------------------------------------------------- |
| [Retire a protected object](retire-protected-objects.md) | Delete a dataset, zvol, user or group that is covered by `prevent_destroy` |
| [Set up the network](network-setup.md)                   | Configure the interfaces and addresses, which are not managed here         |
