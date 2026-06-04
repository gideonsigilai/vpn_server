package server

import (
	"encoding/hex"
	"fmt"
	"log"
	"net/http"
	"strings"
	"time"

	"golang.zx2c4.com/wireguard/conn"
	"golang.zx2c4.com/wireguard/device"
)

// RunV2 launches the secure V2 WireGuard VPN Server with token-based Auth
func RunV2(config *Config, keys *ServerKeys) error {
	log.Printf("Initializing SQLite Database: %s...\n", config.UsersDBFile)
	authStore, err := NewAuthStoreV2(config.UsersDBFile, config.JWTSecret)
	if err != nil {
		return fmt.Errorf("failed to initialize auth database: %w", err)
	}

	log.Printf("Creating user-space TUN device: wg0 (IP: %s, Netmask: %s, MTU: %d)...\n",
		config.ServerVPNIP, config.Netmask, config.MTU)
	tunDev, err := CreateTUN(config.ServerVPNIP, config.Netmask, config.MTU)
	if err != nil {
		return fmt.Errorf("failed to create TUN device: %w", err)
	}

	loggingTun := NewLoggingTUN(tunDev)

	log.Println("Initializing WireGuard user-space engine...")
	wgDev := device.NewDevice(
		loggingTun,
		NewSafeBind(conn.NewDefaultBind()),
		device.NewLogger(device.LogLevelVerbose, "wg: "),
	)

	log.Println("Applying Server WireGuard key and port parameters via UAPI...")
	uapiConfig := fmt.Sprintf("private_key=%s\nlisten_port=%d\n",
		hex.EncodeToString(keys.PrivateKey[:]), config.Port)
	if err := wgDev.IpcSet(uapiConfig); err != nil {
		wgDev.Close()
		return fmt.Errorf("failed to set UAPI configuration: %w", err)
	}

	log.Println("Bringing WireGuard device UP...")
	if err := wgDev.Up(); err != nil {
		wgDev.Close()
		return fmt.Errorf("failed to bring WireGuard device up: %w", err)
	}

	// Restore database active sessions as WireGuard peers
	log.Println("Restoring active user sessions on startup...")
	sessions, err := authStore.GetAllActiveSessions()
	if err != nil {
		log.Printf("Warning: failed to fetch active sessions for restore: %v\n", err)
	} else {
		uapiBuilder := strings.Builder{}
		uapiBuilder.WriteString("replace_peers=true\n")
		restoredCount := 0
		for _, s := range sessions {
			peerHex, err := base64ToHex(s.ClientPublicKey)
			if err != nil {
				continue
			}
			uapiBuilder.WriteString(fmt.Sprintf("public_key=%s\nallowed_ip=%s/32\n", peerHex, s.AssignedIP))
			restoredCount++
		}
		if err := wgDev.IpcSet(uapiBuilder.String()); err != nil {
			log.Printf("Warning: failed to restore active peers: %v\n", err)
		} else {
			log.Printf("Successfully restored %d active VPN sessions inside WireGuard.\n", restoredCount)
		}
	}

	// Start background pruning worker
	log.Println("Starting background session pruner worker...")
	startBackgroundPruner(authStore, wgDev)

	// Create and register V2 REST endpoints / admin dashboard
	log.Printf("Starting V2 Web Dashboard and REST API on http://localhost:%d/dashboard...\n", config.DashboardPort)
	dashboard := NewDashboardV2(authStore, wgDev, config)

	mux := http.NewServeMux()
	dashboard.RegisterV2Handlers(mux)

	// Redirect / to /dashboard
	mux.HandleFunc("/", func(w http.ResponseWriter, r *http.Request) {
		if r.URL.Path == "/" {
			http.Redirect(w, r, "/dashboard", http.StatusTemporaryRedirect)
			return
		}
		http.NotFound(w, r)
	})

	serverAddr := fmt.Sprintf("0.0.0.0:%d", config.DashboardPort)

	// Start HTTP Server with CORS wrapper and logging middleware
	srv := &http.Server{
		Addr:    serverAddr,
		Handler: CORSHandler(dashboard.loggingMiddleware(mux)),
	}

	return srv.ListenAndServe()
}

// startBackgroundPruner spawns a daemon that cleans up expired database records and removes them from WireGuard
func startBackgroundPruner(authStore *AuthStoreV2, wgDev *device.Device) {
	ticker := time.NewTicker(30 * time.Second)
	go func() {
		for range ticker.C {
			expiredKeys, err := authStore.CleanupExpiredSessions()
			if err != nil {
				log.Printf("Background pruner error (database cleanup): %v\n", err)
				continue
			}

			if len(expiredKeys) == 0 {
				continue
			}

			log.Printf("Background pruner: cleaning up %d expired sessions...\n", len(expiredKeys))
			for _, pubKey := range expiredKeys {
				peerHex, err := base64ToHex(pubKey)
				if err != nil {
					log.Printf("Background pruner error (key decode %s): %v\n", pubKey, err)
					continue
				}

				uapiConf := fmt.Sprintf("public_key=%s\nremove=true\n", peerHex)
				if err := wgDev.IpcSet(uapiConf); err != nil {
					log.Printf("Background pruner error (UAPI remove %s): %v\n", pubKey, err)
				} else {
					log.Printf("Background pruner: successfully removed expired peer from WireGuard: %s\n", pubKey)
				}
			}
		}
	}()
}
