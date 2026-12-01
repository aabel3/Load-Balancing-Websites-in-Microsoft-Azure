# Troubleshooting

## VM deployment fails with `RequestDisallowedByPolicy`

**Cause:** the subscription policy used for this lab blocks Premium SSD disks.

**Fix:** set **OS disk type** to **Standard HDD (Standard_LRS)** on the Disks tab.

## VM is slow or IIS is unresponsive

**Cause:** `Standard_B1s` (1 vCPU, 1 GB RAM) is too small for Windows Server 2019 with IIS.

**Fix:** stop the VM, open **Size**, choose `Standard_B2s` (2 vCPUs, 4 GB RAM) and select **Resize**.

## Peering fails: "Address space overlaps with already peered virtual network"

**Cause:** the two VNets share part of an address range.

**Fix:** give each VNet its own half of the /24.
- `MST300-vnet1`: `x.x.x.0/25`
- `MST300-vnet2`: `x.x.x.128/25`

## Bastion deployment rejects the subnet size

**Cause:** Microsoft requires `AzureBastionSubnet` to be /26 or larger for Bastion hosts deployed after 2 November 2021.

**Fix:** use `x.x.x.64/26` instead of `/27`. It still fits in the first /25 and does not overlap `vnet1-subnet1`.

## `ZonalAllocationFailed`: no capacity in the availability zone

**Fix, in order:**
1. Start the VM again, because zone capacity frees up regularly.
2. If it must be recreated, delete the VM but **keep the disk**, recreate the VM from that disk and re-add its NIC to the backend pool.
3. Try another VM size (D-series often has better zone availability).

## Load balancer only shows one server

**Cause:** a recreated VM is missing from the backend pool.

**Fix:** open `MST300-lb` → **Backend pools** → `MST300-BackendPool`, select **+ Add**, choose the missing VM's NIC and **Save**.

## Website is not reachable from `client-vm`

Work through this list in order:

- [ ] Peering shows **Connected** on both VNets
- [ ] The Private DNS zone is linked to both VNets
- [ ] The `www` A record points to the correct frontend IP
- [ ] Both web servers are running and in the backend pool
- [ ] The health probe reports both VMs healthy
- [ ] You are using an InPrivate window (or have cleared the cache)
- [ ] The URL matches the DNS zone name exactly
