# Azure Internal Load Balancing with Private DNS

A hands-on **Microsoft Azure** project that builds a highly available web tier behind an **internal Standard Load Balancer**. Two **Windows Server 2019 / IIS** web servers run in separate **availability zones**, a client VM in a second virtual network reaches them through **VNet peering**, and a **Private DNS zone** gives the site a friendly name. All VMs are private; administration goes through **Azure Bastion**.

![Platform](https://img.shields.io/badge/Platform-Microsoft%20Azure-0078D4)
![Compute](https://img.shields.io/badge/Compute-Windows%20Server%202019%20%7C%20IIS-5C2D91)
![Networking](https://img.shields.io/badge/Networking-Internal%20LB%20%7C%20VNet%20Peering%20%7C%20Private%20DNS-2E7D32)

**Last updated:** November 30, 2026

---

## 📚 Project Objectives

- Design and deploy a multi-VNet Azure architecture with non-overlapping address spaces
- Reach private VMs securely with Azure Bastion (no public IPs on any VM)
- Deploy an internal Standard Load Balancer with a backend pool, health probe and load-balancing rule
- Run two IIS web servers in separate availability zones
- Connect a client VM in a second VNet with VNet peering
- Publish the site internally with an Azure Private DNS zone and an A record
- Verify load balancing from the client using a fully qualified domain name (FQDN)

---

## 🗺️ Network Topology

[![Network topology](docs/images/topology.svg)](docs/images/topology.svg)

---

## 📂 Repository Layout

```
Load-Balancing-Websites-in-Microsoft-Azure/
├── README.md
├── .gitignore
├── configs/
│   └── iis/
│       ├── webserver1-iisstart.htm   # green page for webserver1-vm
│       └── webserver2-iisstart.htm   # yellow page for webserver2-vm
├── demo/
│   └── azure-internal-lb-demo.mp4    # walkthrough recording
├── docs/
│   ├── images/topology.svg
│   ├── topology.md                   # resources, subnets, LB, DNS, peering tables
│   ├── setup.md                      # full portal walkthrough (Parts 1-9)
│   ├── verification.md               # tests and final checklist
│   └── troubleshooting.md
└── scripts/
    └── verify-load-balancing.ps1     # client-side check, run on client-vm
```

---

## 🧰 Requirements

- An Azure subscription with permission to create networking and compute resources
- A /24 address block to split into two /25 VNets (the docs use `131.131.131.0/24` as an example)
- Quota for two `Standard_B2s` VMs, one `Standard_B1s` VM and one Azure Bastion host
- A browser for the Azure Portal; no local tooling is required
- A client-side PowerShell session on `client-vm` for the optional verification script

---

## ⚙️ Setup

The full click-by-click walkthrough is in [docs/setup.md](https://github.com/aabel3/Load-Balancing-Websites-in-Microsoft-Azure/blob/main/docs/setup.md). The build order is:

1. **Resource group:** create `MST300-project2-rg` in East US.
2. **Virtual networks:** create `MST300-vnet1` (web tier + Bastion) and `MST300-vnet2` (client) with non-overlapping /25 ranges.
3. **Azure Bastion:** deploy `MST300-BastionHost` into `AzureBastionSubnet` first, because it takes 10-15 minutes.
4. **Internal load balancer:** create `MST300-lb` with a frontend IP, backend pool, health probe and rule.
5. **Web servers:** create `webserver1-vm` (Zone 1) and `webserver2-vm` (Zone 2) and attach both to the backend pool.
6. **IIS:** install the Web Server role on both VMs:

   ```
   PS> Install-WindowsFeature -Name Web-Server -IncludeManagementTools
   ```

   Then replace `C:\inetpub\wwwroot\iisstart.htm` with the matching page from [configs/iis/](https://github.com/aabel3/Load-Balancing-Websites-in-Microsoft-Azure/tree/main/configs/iis).
7. **Client VM:** create `client-vm` (Windows 10) in `MST300-vnet2` with no public IP.
8. **VNet peering:** peer `MST300-vnet1` and `MST300-vnet2` in both directions.
9. **Private DNS:** create `<student-id>.mst300.com`, link it to both VNets and add an `A` record `www` that points to the load balancer frontend IP.

---

## 🖥️ Configuration

Key settings (the complete tables are in [docs/topology.md](https://github.com/aabel3/Load-Balancing-Websites-in-Microsoft-Azure/blob/main/docs/topology.md)):

| Component | Name | Setting |
|---|---|---|
| Load balancer | `MST300-lb` | Internal, Standard SKU, regional |
| Frontend IP | `LoadBalancerFrontEnd` | Dynamic, `vnet1-subnet1`, zone-redundant |
| Backend pool | `MST300-BackendPool` | `webserver1-vm` + `webserver2-vm` |
| Health probe | `MST300-HealthProbe` | HTTP, port 80, interval 15 s, unhealthy threshold 3 |
| Rule | `MST300-HTTPRule` | TCP 80 → 80, session persistence None, idle timeout 15 min |
| Peering | `vnet1-to-vnet2` / `vnet2-to-vnet1` | Both directions, status Connected |
| DNS record | `www.<student-id>.mst300.com` | A record → load balancer frontend IP |

The web servers identify themselves with a one-line IIS page (full file: [webserver1-iisstart.htm](https://github.com/aabel3/Load-Balancing-Websites-in-Microsoft-Azure/blob/main/configs/iis/webserver1-iisstart.htm)):

```
<body style="background-color: green;">
    <p>This webpage is hosted on webserver1-vm</p>
</body>
```

---

## ✅ Usage & Verification

**On `client-vm` (connect through Azure Bastion):**

```
PS> nslookup www.<student-id>.mst300.com
Name:    www.<student-id>.mst300.com
Address:  <load-balancer-frontend-ip>

PS> Test-NetConnection -ComputerName www.<student-id>.mst300.com -Port 80
TcpTestSucceeded : True
```

Open `http://www.<student-id>.mst300.com` in an **InPrivate** window and refresh several times. The page should alternate between a green page (`webserver1-vm`) and a yellow page (`webserver2-vm`).

Or run the scripted check, which sends repeated requests and counts which server answered:

```
PS> .\verify-load-balancing.ps1 www.<student-id>.mst300.com 20
Result: 5 passed, 0 failed
```

**In the Azure Portal:** confirm the peering status is **Connected** on both VNets and that both VMs are healthy in the load balancer metrics. The full checklist is in [docs/verification.md](https://github.com/aabel3/Load-Balancing-Websites-in-Microsoft-Azure/blob/main/docs/verification.md).

---

## 🔍 How It Works

1. **Name resolution** – `client-vm` asks Azure-provided DNS for `www.<student-id>.mst300.com`. The Private DNS zone is linked to `MST300-vnet2`, so it answers with the load balancer's private frontend IP.
2. **Peering** – the request crosses from `MST300-vnet2` to `MST300-vnet1` over VNet peering, with no public internet hop.
3. **Load balancing** – the Standard Load Balancer hashes each new connection (source IP and port, destination IP and port, protocol) to a backend. With session persistence set to **None**, consecutive connections can land on different servers.
4. **Health probe** – the load balancer checks HTTP port 80 every 15 seconds and removes a server from rotation after 3 failed probes.
5. **Availability zones** – the web servers sit in Zone 1 and Zone 2 and the frontend is zone-redundant, so the loss of one zone does not take the site down.
6. **Secure access** – no VM has a public IP. Administrators connect through Azure Bastion over TLS, and Bastion reaches `client-vm` through the same peering.

---

## 🎬 Demo

A recorded walkthrough of the finished environment is in [demo/azure-internal-lb-demo.mp4](https://github.com/aabel3/Load-Balancing-Websites-in-Microsoft-Azure/blob/main/demo/azure-internal-lb-demo.mp4).

---

## 💰 Cost & Cleanup

- **Azure Bastion cannot be stopped** and bills continuously. Delete it as soon as a session ends.
- Deleting the resource group `MST300-project2-rg` removes every resource in this project in one step.
- Stop (deallocate) the VMs between sessions.

---

## 📖 References

- [Azure Bastion documentation](https://learn.microsoft.com/en-us/azure/bastion/)
- [Azure Virtual Network documentation](https://learn.microsoft.com/en-us/azure/virtual-network/)
- [Virtual network peering](https://learn.microsoft.com/en-us/azure/virtual-network/virtual-network-peering-overview)
- [Azure Load Balancer documentation](https://learn.microsoft.com/en-us/azure/load-balancer/)
- [Create an internal load balancer](https://learn.microsoft.com/en-us/azure/load-balancer/quickstart-load-balancer-standard-internal-portal)
- [Azure Private DNS overview](https://learn.microsoft.com/en-us/azure/dns/private-dns-overview)
- [Create a Private DNS zone](https://learn.microsoft.com/en-us/azure/dns/private-dns-getstarted-portal)
- [Azure Virtual Machines](https://learn.microsoft.com/en-us/azure/virtual-machines/)
