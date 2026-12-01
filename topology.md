# Network Topology

Reference tables for every resource in the project. The diagram is in [images/topology.svg](images/topology.svg).

## Resource Hierarchy

```
MST300-project2-rg
├── MST300-vnet1 (web tier + Bastion)
│   ├── vnet1-subnet1        webserver1-vm, webserver2-vm, MST300-lb
│   └── AzureBastionSubnet   MST300-BastionHost
└── MST300-vnet2 (client)
    └── vnet2-subnet1        client-vm
```

VNet peering connects `MST300-vnet1` and `MST300-vnet2` in both directions.

## Virtual Machines

| VM | OS | Purpose | VNet | Zone | Size |
|---|---|---|---|---|---|
| `webserver1-vm` | Windows Server 2019 Datacenter | IIS web server (load balanced) | `MST300-vnet1` | 1 | Standard_B2s |
| `webserver2-vm` | Windows Server 2019 Datacenter | IIS web server (load balanced) | `MST300-vnet1` | 2 | Standard_B2s |
| `client-vm` | Windows 10 Pro | Test client | `MST300-vnet2` | None | Standard_B1s |

None of the VMs has a public IP address. The Bastion host is the only resource with one.

## Load Balancer

| Component | Name | Setting |
|---|---|---|
| Load balancer | `MST300-lb` | Internal, Standard SKU, regional tier |
| Frontend IP | `LoadBalancerFrontEnd` | Dynamic, `vnet1-subnet1`, zone-redundant |
| Backend pool | `MST300-BackendPool` | `webserver1-vm` + `webserver2-vm` |
| Health probe | `MST300-HealthProbe` | HTTP, port 80, interval 15 s, unhealthy threshold 3 |
| Load-balancing rule | `MST300-HTTPRule` | TCP, port 80 → 80, session persistence None, idle timeout 15 min, TCP reset enabled, floating IP disabled |

## Private DNS

| Item | Value |
|---|---|
| Zone | `<student-id>.mst300.com` |
| Record | `www` (A) → load balancer frontend IP, TTL 1 hour |
| Virtual network links | `vnet1-link` → `MST300-vnet1`, `vnet2-link` → `MST300-vnet2` (auto-registration enabled) |
| Test URL | `http://www.<student-id>.mst300.com` |

## Subnet Plan

`MST300-vnet1` uses the first /25 of the assigned /24 and `MST300-vnet2` uses the second /25. The address spaces must not overlap, or peering fails.

| Subnet | Network | Usable range | Broadcast | CIDR | Hosts |
|---|---|---|---|---|---|
| `vnet1-subnet1` | x.x.x.0 | x.x.x.1 – x.x.x.30 | x.x.x.31 | /27 | 30 |
| `AzureBastionSubnet` | x.x.x.64 | x.x.x.65 – x.x.x.94 | x.x.x.95 | /27 | 30 |
| `vnet2-subnet1` | x.x.x.128 | x.x.x.129 – x.x.x.190 | x.x.x.191 | /26 | 62 |

> **Note:** Microsoft's current documentation requires `AzureBastionSubnet` to be **/26 or larger** for Bastion hosts deployed on or after 2 November 2021. If a /27 is rejected, use `x.x.x.64/26`, which still fits inside the first /25.

### Worked Example (`131.131.131.0/24`)

| Purpose | Subnet | Range | VNet |
|---|---|---|---|
| Web servers + load balancer | `131.131.131.0/27` | 131.131.131.1 – 131.131.131.30 | `MST300-vnet1` |
| Azure Bastion | `131.131.131.64/27` | 131.131.131.65 – 131.131.131.94 | `MST300-vnet1` |
| Client VM | `131.131.131.128/26` | 131.131.131.129 – 131.131.131.190 | `MST300-vnet2` |

## VNet Peering

| Peering link | From | To | Status |
|---|---|---|---|
| `vnet1-to-vnet2` | `MST300-vnet1` | `MST300-vnet2` | Connected |
| `vnet2-to-vnet1` | `MST300-vnet2` | `MST300-vnet1` | Connected |
