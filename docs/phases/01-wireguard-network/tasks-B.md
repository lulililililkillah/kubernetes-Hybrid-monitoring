# Windows lead — Windows-site peer

WireGuard runs inside the dedicated **Ubuntu gateway VM on the Windows host**. The physical Windows host and the future domain controller keep their own roles.

1. Build the [Windows-site Ubuntu gateway](../02-infrastructure-as-code/tasks-B.md) and verify its uplink and private adapter by MAC address. The permanent lab LAN is the VMware segment `hybrid-lab-windows`. The gateway LAN IP is `10.20.0.1/24`.
2. In the **Ubuntu gateway console**, sign in as the **local lab administrator**. Install the controller dependencies inside this VM and copy the reviewed repo to the VM using the project's approved Git access. Run the following from the repo root inside the VM.

   ```bash
   sudo apt-get update
   sudo apt-get install -y python3-venv git
   python3 -m venv .venv
   . .venv/bin/activate
   python3 -m pip install -r automation/requirements.txt
   mkdir -p lab.local
   ```

3. Create `lab.local/windows-inventory.yml` inside the checkout. Local connection uses the Ubuntu console session and does not require opening an SSH port at home.

   ```yaml
   all:
     children:
       wireguard_lab:
         hosts:
           windows-gateway:
             ansible_connection: local
             ansible_python_interpreter: /usr/bin/python3
             lab_site: windows
             lab_lan_interface: lablan0
             lab_wan_interface: labwan0
   ```

4. Record the current forwarding value with `sysctl -n net.ipv4.ip_forward`. Run the key playbook from the **Ubuntu gateway console**. Add its displayed public key to the approved peer inventory. The Linux lead enrolls it on the hub.

   ```bash
   ansible-playbook -i lab.local/windows-inventory.yml automation/network/keys.yml --ask-become-pass
   ```

5. Put the enrolled public keys and AWS endpoint in `lab.local/peers.yml` using the example maintained in the repo. Once the hub has the Windows public key, apply the gateway configuration.

   ```bash
   ansible-playbook -i lab.local/windows-inventory.yml -e @lab.local/peers.yml automation/network/configure.yml --ask-become-pass
   ansible-playbook -i lab.local/windows-inventory.yml automation/network/verify.yml --ask-become-pass
   ```

6. Connect a disposable test VM to the permanent LAN segment. Give it an unused address in `10.20.0.0/24`, gateway `10.20.0.1`, and DNS `10.20.0.1`. Later domain members use DC01 for DNS. Use the [acceptance checks](verify.md) before moving permanent VMs onto the LAN.
