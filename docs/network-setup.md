# Set up the network

The network is configured by hand in the TrueNAS UI, not by this repository. It is set once, and a mistake can cut the connection that OpenTofu needs to fix it.

The SMB, NFS and iSCSI listen addresses are still managed here, which keeps storage off the Management VLAN. TrueNAS rejects an address it doesn't have, so on a new installation **set up the network before the first apply**.

## Settings

| Setting               | Value                                                                         |
| --------------------- | ----------------------------------------------------------------------------- |
| `eno1`                | `10.0.0.245` on the Management VLAN: UI and API                               |
| `bond0` type          | Link aggregation, `FAILOVER`                                                  |
| `bond0` ports         | `enp2s0` (10G, primary), then `eno2` (onboard 1G, backup)                     |
| `bond0` first address | `10.255.255.245/24` on the Storage VLAN: SMB, NFS, iSCSI and the exporters    |
| `bond0` other address | `10.255.255.244/24` on the Storage VLAN: UI and API                           |
| DHCP and IPv6 autoconfiguration on `bond0` | Off                                                      |
| Default gateway       | `10.255.255.1`                                                                |
| DNS server            | `10.0.0.1`                                                                    |
| UI addresses          | `10.0.0.245` and `10.255.255.244`                                             |

Storage and the UI share `bond0` because TrueNAS rejects two interfaces in the same subnet.

The UI and API are moving from `eno1` to `10.255.255.244`. Until that is done, OpenTofu connects through `eno1`.

## Before you change an address

- **Never remove an address that a service still uses.** TrueNAS makes SMB, NFS or iSCSI listen on all addresses when theirs disappears, including the Management VLAN. The UI addresses are not adjusted at all.
- **To replace a storage address:** add the new one, change it in `shares.tofu` and `iscsi.tofu`, wait for the apply, move the clients, and only then remove the old one.
- **Outbound traffic:** the router only lets `10.255.255.245` out. It is listed first so that it becomes the source address, but TrueNAS 25.10 doesn't keep that order across reboots. If outbound connections fail after a reboot, run `ip -4 addr show dev bond0`: the address without `secondary` is the one in use.
