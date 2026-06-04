package server

import (
	"fmt"
	"log"
	"os/exec"
	"runtime"
)

// EnableIPForwarding enables IP forwarding on the system
func EnableIPForwarding() error {
	if runtime.GOOS == "windows" {
		// Windows: Enable IP forwarding via registry
		cmd := exec.Command("powershell", "-Command",
			"Set-ItemProperty -Path HKLM:\\SYSTEM\\CurrentControlSet\\Services\\Tcpip\\Parameters -Name IPEnableRouter -Value 1")
		if err := cmd.Run(); err != nil {
			return fmt.Errorf("failed to enable IP forwarding: %v", err)
		}
		log.Println("IP forwarding enabled (Windows)")
		return nil
	}

	// Linux: Enable IP forwarding
	cmd := exec.Command("sysctl", "-w", "net.ipv4.ip_forward=1")
	if err := cmd.Run(); err != nil {
		return fmt.Errorf("failed to enable IP forwarding: %v", err)
	}
	log.Println("IP forwarding enabled (Linux)")
	return nil
}

// SetupNAT configures NAT/masquerading for the VPN
func SetupNAT(outboundIface, vpnSubnet, netmask string) error {
	cidr := ipAndMaskToCIDR(vpnSubnet, netmask)

	if runtime.GOOS == "windows" {
		// Remove any existing WireGuard NAT rule first
		removeCmd := exec.Command("powershell", "-Command",
			"Remove-NetNat -Name WireGuardNAT -Confirm:$false -ErrorAction SilentlyContinue")
		_ = removeCmd.Run()

		// Create NAT rule for VPN subnet
		natCmd := exec.Command("powershell", "-Command",
			fmt.Sprintf("New-NetNat -Name WireGuardNAT -InternalIPInterfaceAddressPrefix %s", cidr))
		output, err := natCmd.CombinedOutput()
		if err != nil {
			log.Printf("New-NetNat failed (may already exist): %s - %v\n", string(output), err)
			// Try to enable IP forwarding on the wg0 interface as fallback
			fwdCmd := exec.Command("powershell", "-Command",
				"Set-NetIPInterface -InterfaceAlias wg0 -Forwarding Enabled -ErrorAction SilentlyContinue")
			_ = fwdCmd.Run()

			fwdCmd2 := exec.Command("powershell", "-Command",
				fmt.Sprintf("Set-NetIPInterface -InterfaceAlias '%s' -Forwarding Enabled -ErrorAction SilentlyContinue", outboundIface))
			_ = fwdCmd2.Run()

			log.Printf("NAT fallback: Enabled forwarding on wg0 and %s\n", outboundIface)
			return nil
		}

		// Enable forwarding on both interfaces
		fwdCmd := exec.Command("powershell", "-Command",
			"Set-NetIPInterface -InterfaceAlias wg0 -Forwarding Enabled -ErrorAction SilentlyContinue")
		_ = fwdCmd.Run()

		fwdCmd2 := exec.Command("powershell", "-Command",
			fmt.Sprintf("Set-NetIPInterface -InterfaceAlias '%s' -Forwarding Enabled -ErrorAction SilentlyContinue", outboundIface))
		_ = fwdCmd2.Run()

		log.Printf("NAT configured (Windows): %s via %s\n", cidr, outboundIface)
		return nil
	}

	// Linux: Use iptables
	cmd := exec.Command("iptables", "-t", "nat", "-A", "POSTROUTING", "-s", cidr, "-o", outboundIface, "-j", "MASQUERADE")
	if err := cmd.Run(); err != nil {
		return fmt.Errorf("failed to setup NAT: %v", err)
	}

	log.Printf("NAT configured: %s -> %s\n", cidr, outboundIface)
	return nil
}

// TeardownNAT removes NAT rules
func TeardownNAT(outboundIface string) {
	if runtime.GOOS == "windows" {
		cmd := exec.Command("powershell", "-Command",
			"Remove-NetNat -Name WireGuardNAT -Confirm:$false -ErrorAction SilentlyContinue")
		_ = cmd.Run()
		log.Println("Windows NAT rules cleaned up")
		return
	}

	// Linux: Remove iptables rule
	cmd := exec.Command("iptables", "-t", "nat", "-D", "POSTROUTING", "-o", outboundIface, "-j", "MASQUERADE")
	_ = cmd.Run() // Best effort cleanup
	log.Println("NAT rules cleaned up")
}
