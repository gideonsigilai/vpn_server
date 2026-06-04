package server

import (
	"flag"
	"os"
	"runtime"
	"strconv"
	"strings"
)

// Config holds all server configuration
type Config struct {
	// Server keys
	PrivateKey       string // Deprecated: use ServerPrivateKey
	ServerPrivateKey string
	ServerPublicKey  string
	ServerKeysFile   string

	// Database
	UsersDBFile string

	// JWT authentication
	JWTSecret string

	// Admin UI Dashboard Auth
	AdminUsername string
	AdminPassword string

	// Network configuration
	Port              uint16
	ServerVPNIP       string
	Netmask           string
	MTU               int
	OutboundInterface string
	ClientKeys        []string
	Keepalive         uint16
	DashboardPort     uint16
}

// getEnvString returns environment variable or fallback
func getEnvString(key, fallback string) string {
	if value, exists := os.LookupEnv(key); exists {
		return value
	}
	return fallback
}

// getEnvInt returns environment variable as int or fallback
func getEnvInt(key string, fallback int) int {
	if value, exists := os.LookupEnv(key); exists {
		if parsed, err := strconv.Atoi(value); err == nil {
			return parsed
		}
	}
	return fallback
}

// ParseConfig parses command line arguments and environment variables
func ParseConfig(args []string) *Config {
	cfg := &Config{}

	var port int
	var keepalive int
	var dashboardPort int
	var clientKeysStr string

	fs := flag.NewFlagSet("vpnserver", flag.ContinueOnError)

	// Server keys
	fs.StringVar(&cfg.ServerPrivateKey, "server-private-key", getEnvString("VPN_SERVER_PRIVATE_KEY", ""), "Server's private key (base64)")
	fs.StringVar(&cfg.ServerPublicKey, "server-public-key", getEnvString("VPN_SERVER_PUBLIC_KEY", ""), "Server's public key (base64, optional)")
	fs.StringVar(&cfg.PrivateKey, "private-key", getEnvString("VPN_PRIVATE_KEY", ""), "Server's private key [deprecated]")
	fs.StringVar(&cfg.ServerKeysFile, "server-keys-file", getEnvString("VPN_SERVER_KEYS_FILE", "server/server_keys.json"), "Path to server keys file")

	// Database
	fs.StringVar(&cfg.UsersDBFile, "users-db-file", getEnvString("VPN_USERS_DB_FILE", "server/users.db"), "Path to users database")

	// JWT
	fs.StringVar(&cfg.JWTSecret, "jwt-secret", getEnvString("VPN_JWT_SECRET", ""), "JWT secret for token signing")

	// Admin UI Auth
	fs.StringVar(&cfg.AdminUsername, "admin-username", getEnvString("VPN_ADMIN_USERNAME", "admin"), "Admin dashboard username")
	fs.StringVar(&cfg.AdminPassword, "admin-password", getEnvString("VPN_ADMIN_PASSWORD", "admin123"), "Admin dashboard password")

	// Network
	fs.IntVar(&port, "port", getEnvInt("VPN_PORT", 51820), "UDP port for VPN")
	fs.StringVar(&cfg.ServerVPNIP, "server-vpn-ip", getEnvString("VPN_SERVER_IP", "10.0.0.1"), "Server VPN IP address")
	fs.StringVar(&cfg.Netmask, "netmask", getEnvString("VPN_NETMASK", "255.255.0.0"), "Subnet mask")
	fs.IntVar(&cfg.MTU, "mtu", getEnvInt("VPN_MTU", 1420), "MTU for TUN device")

	defaultIface := "eth0"
	if runtime.GOOS == "windows" {
		defaultIface = "Wi-Fi"
	}
	fs.StringVar(&cfg.OutboundInterface, "outbound-interface", getEnvString("VPN_OUTBOUND_IFACE", defaultIface), "Network interface for forwarding")
	fs.StringVar(&clientKeysStr, "client-keys", getEnvString("VPN_CLIENT_KEYS", ""), "Client public keys (comma-separated)")
	fs.IntVar(&keepalive, "keepalive", getEnvInt("VPN_KEEPALIVE", 25), "Keepalive interval (seconds)")
	fs.IntVar(&dashboardPort, "dashboard-port", getEnvInt("VPN_DASHBOARD_PORT", 8080), "HTTP dashboard port")

	_ = fs.Parse(args)

	// Use ServerPrivateKey if set, otherwise fall back to PrivateKey
	if strings.TrimSpace(cfg.ServerPrivateKey) == "" {
		cfg.ServerPrivateKey = cfg.PrivateKey
	}

	cfg.Port = uint16(port)
	cfg.Keepalive = uint16(keepalive)
	cfg.DashboardPort = uint16(dashboardPort)

	// Parse client keys
	if clientKeysStr != "" {
		keys := strings.Split(clientKeysStr, ",")
		for _, key := range keys {
			key = strings.TrimSpace(key)
			if key != "" {
				cfg.ClientKeys = append(cfg.ClientKeys, key)
			}
		}
	}

	return cfg
}
