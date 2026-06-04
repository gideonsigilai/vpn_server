package server

import (
	"fmt"
	"log"
	"net"
	"os/exec"
	"runtime"

	"golang.zx2c4.com/wireguard/tun"
)

// CreateTUN creates and configures a TUN device
func CreateTUN(serverIP, netmask string, mtu int) (tun.Device, error) {
	tunDev, err := tun.CreateTUN("wg0", mtu)
	if err != nil {
		return nil, fmt.Errorf("failed to create TUN device: %v", err)
	}

	tunName, err := tunDev.Name()
	if err != nil {
		tunDev.Close()
		return nil, fmt.Errorf("failed to get TUN name: %v", err)
	}

	log.Printf("Created TUN device: %s\n", tunName)

	// Configure IP address
	if err := configureTUNAddress(tunName, serverIP, netmask); err != nil {
		tunDev.Close()
		return nil, err
	}

	// Bring interface up
	if err := bringInterfaceUp(tunName); err != nil {
		tunDev.Close()
		return nil, err
	}

	log.Printf("TUN device %s configured: %s/%s\n", tunName, serverIP, netmask)
	return tunDev, nil
}

// configureTUNAddress sets the IP address on the TUN interface
func configureTUNAddress(ifname, ip, netmask string) error {
	if runtime.GOOS == "windows" {
		// Windows: Use netsh
		cmd := exec.Command("netsh", "interface", "ip", "set", "address",
			"name="+ifname, "static", ip, netmask)
		if err := cmd.Run(); err != nil {
			return fmt.Errorf("failed to set IP address (Windows): %v", err)
		}
		return nil
	}

	// Linux: Use ip command
	cidr := ipAndMaskToCIDR(ip, netmask)
	cmd := exec.Command("ip", "addr", "add", cidr, "dev", ifname)
	if err := cmd.Run(); err != nil {
		return fmt.Errorf("failed to set IP address (Linux): %v", err)
	}
	return nil
}

// bringInterfaceUp brings the network interface up
func bringInterfaceUp(ifname string) error {
	if runtime.GOOS == "windows" {
		// Windows interfaces are automatically up
		return nil
	}

	// Linux: Use ip link set up
	cmd := exec.Command("ip", "link", "set", "dev", ifname, "up")
	if err := cmd.Run(); err != nil {
		return fmt.Errorf("failed to bring interface up: %v", err)
	}
	return nil
}

// ipAndMaskToCIDR converts IP and netmask to CIDR notation
func ipAndMaskToCIDR(ip, netmask string) string {
	mask := net.IPMask(net.ParseIP(netmask).To4())
	ones, _ := mask.Size()
	return fmt.Sprintf("%s/%d", ip, ones)
}
