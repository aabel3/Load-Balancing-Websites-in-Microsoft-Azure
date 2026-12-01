# Verification

Run these checks after the build is complete. The scripted version of tests 2 and 3 is [`scripts/verify-load-balancing.ps1`](../scripts/verify-load-balancing.ps1).

## Test 1: Connect to `client-vm` through Bastion

1. In the Azure Portal, open `client-vm` and select **Connect → Bastion**.
2. Sign in with the local administrator account (`azureuser`) and the VM password.
3. The Windows 10 desktop should open. This also proves Bastion can reach `MST300-vnet2` through the peering.

## Test 2: Load balancing through the FQDN

1. On `client-vm`, open Edge in an **InPrivate** window.
2. Browse to `http://www.<student-id>.mst300.com`.
3. Press `F5` repeatedly without closing the window. The page should alternate between:
   - **Green** background: `This webpage is hosted on webserver1-vm`
   - **Yellow** background: `This webpage is hosted on webserver2-vm`

If the page never switches, clear the browser cache, retry in a new InPrivate window and confirm session persistence is **None** on `MST300-HTTPRule`.

## Test 3: DNS resolution and connectivity

On `client-vm`, in PowerShell:

```
PS> nslookup www.<student-id>.mst300.com
Name:    www.<student-id>.mst300.com
Address:  <load-balancer-frontend-ip>

PS> Test-NetConnection -ComputerName www.<student-id>.mst300.com -Port 80
TcpTestSucceeded : True
```

## Test 4: Backend pool health

1. Open `MST300-lb` and select **Backend pools → MST300-BackendPool**. Both VMs must be listed.
2. Open **Insights** or **Metrics** and confirm both backends report healthy.

## Final Checklist

### Azure resources
- [ ] Resource group `MST300-project2-rg` exists
- [ ] `MST300-vnet1` has `vnet1-subnet1` and `AzureBastionSubnet`
- [ ] `MST300-vnet2` has `vnet2-subnet1`
- [ ] The two address spaces do not overlap
- [ ] Azure Bastion is deployed and running
- [ ] No VM has a public IP (only Bastion does)

### Load balancer
- [ ] `MST300-lb` is type **Internal**
- [ ] `MST300-BackendPool` contains both web servers
- [ ] `MST300-HealthProbe`: HTTP, port 80, interval 15
- [ ] `MST300-HTTPRule`: TCP, port 80, idle timeout 15, session persistence None

### Web servers
- [ ] `webserver1-vm` is in Zone 1 and `webserver2-vm` is in Zone 2
- [ ] IIS is installed on both
- [ ] `webserver1-vm` serves the green page and `webserver2-vm` serves the yellow page
- [ ] Both respond locally at `http://localhost`

### Client, peering and DNS
- [ ] `client-vm` is in `MST300-vnet2` / `vnet2-subnet1` with no public IP
- [ ] Peering shows **Connected** on both VNets
- [ ] The DNS zone is linked to both VNets
- [ ] The `www` A record points to the load balancer frontend IP
- [ ] The site loads at `http://www.<student-id>.mst300.com` and alternates between green and yellow
