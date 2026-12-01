# Setup Guide

Full Azure Portal walkthrough, in build order. Replace `<student-id>` with your own identifier, and use your own address space wherever the examples show `131.131.131.0/24`. Every VM uses the local administrator account `azureuser`; choose a strong password and keep it somewhere safe.

| Part | Topic |
|---|---|
| 1 | [Resource group](#part-1-resource-group) |
| 2 | [Virtual networks](#part-2-virtual-networks) |
| 3 | [Azure Bastion](#part-3-azure-bastion) |
| 4 | [Internal load balancer](#part-4-internal-load-balancer) |
| 5 | [Web server VMs](#part-5-web-server-vms) |
| 6 | [IIS configuration](#part-6-iis-configuration) |
| 7 | [Client VM](#part-7-client-vm) |
| 8 | [VNet peering](#part-8-vnet-peering) |
| 9 | [Private DNS zone](#part-9-private-dns-zone) |

After Part 9, continue with [verification.md](verification.md).

---

## Part 1: Resource Group

1. Sign in to the [Azure Portal](https://portal.azure.com).
2. Open **Resource groups** and select **+ Create**.
3. Enter the settings below, then select **Review + create → Create**.

| Setting | Value |
|---|---|
| Subscription | Azure for Students |
| Resource group | `MST300-project2-rg` |
| Region | (US) East US |

---

## Part 2: Virtual Networks

Plan two non-overlapping /25 ranges from your /24: the first for `MST300-vnet1` (web tier and Bastion) and the second for `MST300-vnet2` (client).

| Component | Address | CIDR | Notes |
|---|---|---|---|
| `MST300-vnet1` | x.x.x.0 | /25 | hosts 0-127 |
| `vnet1-subnet1` | x.x.x.0 | /27 | web servers + load balancer |
| `AzureBastionSubnet` | x.x.x.64 | /27 | Bastion only (see note in Part 3) |
| `MST300-vnet2` | x.x.x.128 | /25 | hosts 128-255 |
| `vnet2-subnet1` | x.x.x.128 | /26 | client VM |

### 2.1 `MST300-vnet1`

1. Search for **Virtual Networks** and select **+ Create**.
2. On **Basics**: resource group `MST300-project2-rg`, name `MST300-vnet1`, region East US.
3. On **IP Addresses**: set the IPv4 address space to your first /25 (example `131.131.131.0/25`) and **delete the default subnet**.
4. Add two subnets:

| Subnet name | Range (example) |
|---|---|
| `vnet1-subnet1` | `131.131.131.0/27` |
| `AzureBastionSubnet` | `131.131.131.64/27` |

   > The Bastion subnet name must be exactly `AzureBastionSubnet`, with that capitalisation and no spaces.

5. Select **Review + create → Create**.

### 2.2 `MST300-vnet2`

1. Select **+ Create** again: name `MST300-vnet2`, region East US.
2. Set the IPv4 address space to your second /25 (example `131.131.131.128/25`) and delete the default subnet.
3. Add subnet `vnet2-subnet1` with range `131.131.131.128/26`.
4. Select **Review + create → Create**.

Expected layout:

```
MST300-vnet1 (131.131.131.0/25)
├── vnet1-subnet1       (131.131.131.0/27)    web servers + load balancer
└── AzureBastionSubnet  (131.131.131.64/27)   Bastion

MST300-vnet2 (131.131.131.128/25)
└── vnet2-subnet1       (131.131.131.128/26)  client VM
```

---

## Part 3: Azure Bastion

Azure Bastion gives RDP access over TLS without exposing VMs to the internet.

> **Start this early:** deployment takes 10-15 minutes.
> **Cost:** Bastion cannot be stopped and bills continuously. Delete it when you finish.
> **Subnet size:** Microsoft requires `AzureBastionSubnet` to be /26 or larger for Bastion hosts deployed after 2 November 2021. If a /27 is rejected, use `131.131.131.64/26` instead; it still fits in the first /25.

1. Search for **Bastions** and select **+ Create**.
2. Enter the settings below, then select **Review + create → Create**.

| Setting | Value |
|---|---|
| Resource group | `MST300-project2-rg` |
| Name | `MST300-BastionHost` |
| Region | East US (must match the VNet) |
| Tier | Basic |
| Virtual network | `MST300-vnet1` |
| Subnet | `AzureBastionSubnet` |
| Public IP | Create new: `MST300-BastionIP`, Standard SKU, Static |

---

## Part 4: Internal Load Balancer

### 4.1 Create the load balancer

1. Search for **Load balancers** and select **+ Create**.
2. On **Basics**:

| Setting | Value |
|---|---|
| Resource group | `MST300-project2-rg` |
| Name | `MST300-lb` |
| Region | East US |
| SKU | Standard |
| Type | Internal |
| Tier | Regional |

3. On **Frontend IP configuration**, select **+ Add a frontend IP configuration**:

| Setting | Value |
|---|---|
| Name | `LoadBalancerFrontEnd` |
| Virtual network / subnet | `MST300-vnet1` / `vnet1-subnet1` |
| Assignment | Dynamic |
| Availability zone | Zone-redundant |

4. Select **Review + create → Create**.

### 4.2 Backend pool

1. Open `MST300-lb` → **Backend pools** → **+ Add**.
2. Name it `MST300-BackendPool`, choose `MST300-vnet1` and **Save**. The VMs join the pool when you create them in Part 5.

### 4.3 Health probe

Open **Health probes** → **+ Add**:

| Setting | Value |
|---|---|
| Name | `MST300-HealthProbe` |
| Protocol / port | HTTP / 80 |
| Interval | 15 |
| Unhealthy threshold | 3 |

### 4.4 Load-balancing rule

Open **Load balancing rules** → **+ Add**:

| Setting | Value |
|---|---|
| Name | `MST300-HTTPRule` |
| IP version | IPv4 |
| Frontend IP | `LoadBalancerFrontEnd` |
| Protocol / port / backend port | TCP / 80 / 80 |
| Backend pool | `MST300-BackendPool` |
| Health probe | `MST300-HealthProbe` (HTTP:80) |
| Session persistence | None |
| Idle timeout (minutes) | 15 |
| TCP reset | Enabled |
| Floating IP | Disabled |

---

## Part 5: Web Server VMs

Create two Windows Server 2019 VMs in different availability zones and register both in the backend pool.

> The subscription policy used for this lab rejects Premium SSD disks. Set the OS disk type to **Standard HDD (Standard_LRS)** or deployment fails.

1. Search for **Virtual machines** and select **+ Create → Azure virtual machine**.
2. **Basics:**

| Setting | `webserver1-vm` | `webserver2-vm` |
|---|---|---|
| Resource group | `MST300-project2-rg` | `MST300-project2-rg` |
| Region | East US | East US |
| Availability options | Availability zone | Availability zone |
| Availability zone | **Zone 1** | **Zone 2** |
| Security type | Standard | Standard |
| Image | Windows Server 2019 Datacenter - Gen2 (Gen1 if unavailable) | same |
| Size | Standard_B2s | Standard_B2s |
| Username | `azureuser` | `azureuser` |
| Public inbound ports | None | None |

3. **Disks:** OS disk type **Standard HDD (Standard_LRS)**.
4. **Networking:**

| Setting | Value |
|---|---|
| Virtual network / subnet | `MST300-vnet1` / `vnet1-subnet1` |
| Public IP | None |
| NIC network security group | Basic |
| Load balancing options | Azure load balancer |
| Load balancer / backend pool | `MST300-lb` / `MST300-BackendPool` |

5. Select **Review + create → Create** and wait 3-5 minutes. Repeat for `webserver2-vm` with Zone 2.

> `Standard_B1s` is too small for Windows Server with IIS; use `Standard_B2s`.

---

## Part 6: IIS Configuration

Install IIS on both web servers, then give each a different page so you can see which one answers.

### 6.1 Install the Web Server role

Connect to each VM with **Connect → Bastion** (`azureuser` and your password), then run in an elevated PowerShell window:

```
PS> Install-WindowsFeature -Name Web-Server -IncludeManagementTools
Success Restart Needed Exit Code      Feature Result
------- -------------- ---------      --------------
True    No             Success        {Web Server (IIS), ...}
```

To use the GUI instead: **Server Manager → Add roles and features → Role-based installation**, select **Web Server (IIS)**, accept the default features and **Install** (3-5 minutes).

### 6.2 Customise the default page

1. Open `C:\inetpub\wwwroot` on the VM.
2. Replace the contents of `iisstart.htm` with the matching file from [`configs/iis/`](../configs/iis/) and set the title to your own identifier.

| VM | Source file | Title | Background | Body text |
|---|---|---|---|---|
| `webserver1-vm` | `webserver1-iisstart.htm` | `<student-id>'s Windows Server` | green | `This webpage is hosted on webserver1-vm` |
| `webserver2-vm` | `webserver2-iisstart.htm` | `<student-id>'s WebPage` | yellow | `This webpage is hosted on webserver2-vm` |

3. Browse to `http://localhost` on each VM and confirm the correct colour and text.

---

## Part 7: Client VM

The client sits in a different VNet, so it exercises peering and DNS the way a real consumer would.

1. Select **Virtual machines → + Create**.
2. Enter the settings below. On **Disks**, choose **Standard HDD (Standard_LRS)**.

| Setting | Value |
|---|---|
| Name | `client-vm` |
| Resource group / region | `MST300-project2-rg` / East US |
| Availability options | No infrastructure redundancy required |
| Image | Windows 10 Pro, 20H2 - Gen2 (any available version) |
| Size | Standard_B1s |
| Username | `azureuser` |
| Licensing | Tick the Windows client licence box |
| Public inbound ports | None |
| Virtual network / subnet | `MST300-vnet2` / `vnet2-subnet1` |
| Public IP | None |

3. Select **Review + create → Create**.

---

## Part 8: VNet Peering

Peering lets the client reach the load balancer and lets Bastion (in `vnet1`) reach the client (in `vnet2`).

1. Open `MST300-vnet1` → **Peerings** → **+ Add**.
2. Enter the settings below and select **Add**.

| Setting | Value |
|---|---|
| This network, peering link name | `vnet1-to-vnet2` |
| Remote network, peering link name | `vnet2-to-vnet1` |
| Remote virtual network | `MST300-vnet2` |
| Traffic to remote virtual network | Allow |
| Traffic forwarded from remote virtual network | Allow |
| Virtual network gateway or Route Server | None |

3. Wait until the status is **Connected** on both `MST300-vnet1` and `MST300-vnet2`.

---

## Part 9: Private DNS Zone

### 9.1 Create the zone

1. Search for **Private DNS zones** and select **+ Create**.
2. Resource group `MST300-project2-rg`, name `<student-id>.mst300.com`, then **Review + create → Create**.

### 9.2 Link the zone to both VNets

Open the zone → **Virtual network links** → **+ Add**, twice:

| Link name | Virtual network | Auto-registration |
|---|---|---|
| `vnet1-link` | `MST300-vnet1` | Enabled |
| `vnet2-link` | `MST300-vnet2` | Enabled |

### 9.3 Add the A record

1. Open `MST300-lb` → **Overview** and note the private frontend IP address.
2. In the DNS zone, open **Recordsets** → **+ Add**:

| Setting | Value |
|---|---|
| Name | `www` |
| Type | A |
| TTL | 1 hour |
| IP address | the load balancer frontend IP |

This publishes `www.<student-id>.mst300.com` and points it at the load balancer.
