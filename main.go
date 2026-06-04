package main

import (
	"fmt"
	"log"
	"os"
	"os/signal"
	"syscall"

	"github.com/joho/godotenv"
	"vpnserver_in_golang/server"
)

func main() {
	// Load .env file from root directory, fallback to server directory if not found
	if err := godotenv.Load(".env"); err != nil {
		if err2 := godotenv.Load("server/.env"); err2 != nil {
			log.Printf("Warning: No .env file found: %v (also tried server/.env: %v)", err, err2)
		}
	}

	// Helper sub-command: ./vpnserver pubkey <base64_private_key>
	// Prints the WireGuard public key that corresponds to a given private key.
	if len(os.Args) == 3 && os.Args[1] == "pubkey" {
		keys, err := server.LoadOrGenerate(os.Args[2])
		if err != nil {
			fmt.Fprintf(os.Stderr, "Error: %v\n", err)
			os.Exit(1)
		}
		fmt.Println(server.KeyToBase64(keys.PublicKey))
		os.Exit(0)
	}

	// Helper sub-command: ./vpnserver genkey
	// Generates a fresh WireGuard key pair (private + public).
	// Use this to create a key pair for each VPN client.
	if len(os.Args) == 2 && os.Args[1] == "genkey" {
		keys, err := server.LoadOrGenerate("")
		if err != nil {
			fmt.Fprintf(os.Stderr, "Error generating keys: %v\n", err)
			os.Exit(1)
		}
		fmt.Printf("PrivateKey = %s\n", server.KeyToBase64(keys.PrivateKey))
		fmt.Printf("PublicKey  = %s\n", server.KeyToBase64(keys.PublicKey))
		os.Exit(0)
	}

	// Helper sub-command: ./vpnserver setup [serverIP]
	// Generates TWO separate key pairs (one for the server, one for the client)
	// and prints the exact server command and phone fields needed to connect.
	if len(os.Args) >= 2 && os.Args[1] == "setup" {
		serverIP := "YOUR_SERVER_LAN_IP"
		if len(os.Args) == 3 {
			serverIP = os.Args[2]
		}

		serverKeys, err := server.LoadOrGenerate("")
		if err != nil {
			fmt.Fprintf(os.Stderr, "Error generating server keys: %v\n", err)
			os.Exit(1)
		}
		clientKeys, err := server.LoadOrGenerate("")
		if err != nil {
			fmt.Fprintf(os.Stderr, "Error generating client keys: %v\n", err)
			os.Exit(1)
		}

		sPub := server.KeyToBase64(serverKeys.PublicKey)
		sPriv := server.KeyToBase64(serverKeys.PrivateKey)
		cPub := server.KeyToBase64(clientKeys.PublicKey)
		cPriv := server.KeyToBase64(clientKeys.PrivateKey)

		fmt.Println("\n╔══════════════════════════════════════════════════════════════╗")
		fmt.Println("║                  VPN SETUP — COPY THESE VALUES              ║")
		fmt.Println("╠══════════════════════════════════════════════════════════════╣")
		fmt.Println("║  STEP 1 — Run this command to start the server:             ║")
		fmt.Println("╚══════════════════════════════════════════════════════════════╝")
		fmt.Printf("\n  .\\vpnserver.exe --private-key %s \\\n", sPriv)
		fmt.Printf("                 --client-keys %s \\\n", cPub)
		fmt.Printf("                 --port 51820\n")

		fmt.Println("\n╔══════════════════════════════════════════════════════════════╗")
		fmt.Println("║  STEP 2 — Fill in these fields in the phone app:            ║")
		fmt.Println("╠══════════════════════════════════════════════════════════════╣")
		fmt.Printf("║  Server Address   : %-41s║\n", serverIP)
		fmt.Printf("║  Port             : %-41s║\n", "51820")
		fmt.Printf("║  Server Public Key: %-41s║\n", sPub)
		fmt.Printf("║  Client Private Key: %-40s║\n", cPriv)
		fmt.Printf("║  Client IP        : %-41s║\n", "10.0.0.2")
		fmt.Println("╚══════════════════════════════════════════════════════════════╝")
		fmt.Println("\n  ⚠️  Save these values — generate them only once!")
		fmt.Println("     Server private key (keep secret):", sPriv)
		fmt.Println("     Client private key (keep secret):", cPriv)
		fmt.Println()
		os.Exit(0)
	}

	// Parse CLI args
	config := server.ParseConfig(os.Args[1:])

	// Load or generate server keys.
	keys, generated, err := server.LoadServerKeys(config.ServerPrivateKey, config.ServerPublicKey, config.ServerKeysFile)
	if err != nil {
		log.Fatalf("Failed to initialize keys: %v\n", err)
	}

	pubKeyB64 := server.KeyToBase64(keys.PublicKey)
	privKeyB64 := server.KeyToBase64(keys.PrivateKey)

	// Print startup info
	fmt.Println("\n╔══════════════════════════════════════════════════════╗")
	fmt.Println("║            🔒  VPN Server Starting                  ║")
	fmt.Println("╠══════════════════════════════════════════════════════╣")

	if generated {
		fmt.Println("║  ⚠️  NEW SERVER KEYS GENERATED — save them!          ║")
		fmt.Printf("║  Server keys file: %-34s║\n", config.ServerKeysFile)
		fmt.Println("║                                                      ║")
		fmt.Println("║  Private Key (keep secret, use next time):          ║")
		fmt.Printf("║  %-50s  ║\n", privKeyB64)
		fmt.Println("║                                                      ║")
	}

	fmt.Println("║  Public Key (share with clients):                    ║")
	fmt.Printf("║  %-50s  ║\n", pubKeyB64)
	fmt.Println("╠══════════════════════════════════════════════════════╣")
	fmt.Printf("║  Port        : %-37d ║\n", config.Port)
	fmt.Printf("║  Server VPN IP : %-35s ║\n", config.ServerVPNIP)
	fmt.Printf("║  Interface   : %-36s ║\n", config.OutboundInterface)
	fmt.Println("║  Auth Mode   : Token-Based (JWT)                     ║")
	fmt.Println("║  API         : POST /api/register | /api/login        ║")
	fmt.Println("║               POST /api/connect (requires token)      ║")
	fmt.Println("╚══════════════════════════════════════════════════════╝")

	// Set up kernel networking
	log.Println("Enabling IP forwarding...")
	if err := server.EnableIPForwarding(); err != nil {
		log.Printf("Warning: %v\n", err)
	}

	log.Println("Setting up NAT rules...")
	if err := server.SetupNAT(config.OutboundInterface, config.ServerVPNIP, config.Netmask); err != nil {
		log.Printf("Warning: %v\n", err)
	}

	// Clean up NAT when main exits
	defer server.TeardownNAT(config.OutboundInterface)

	// Clean up on Ctrl+C
	c := make(chan os.Signal, 1)
	signal.Notify(c, os.Interrupt, syscall.SIGTERM)
	go func() {
		<-c
		fmt.Println("\nShutting down...")
		server.TeardownNAT(config.OutboundInterface)
		os.Exit(0)
	}()

	// Start the server (V2 with token-based auth)
	if err := server.RunV2(config, keys); err != nil {
		log.Fatalf("Server error: %v\n", err)
	}
}
