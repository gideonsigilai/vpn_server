package server

import (
	"crypto/rand"
	"encoding/json"
	"fmt"
	"os"
	"strings"

	"golang.zx2c4.com/wireguard/wgctrl/wgtypes"
)

// ServerKeys holds the server's WireGuard key pair
type ServerKeys struct {
	PrivateKey wgtypes.Key
	PublicKey  wgtypes.Key
}

// serverKeysJSON is the JSON representation for persistence
type serverKeysJSON struct {
	PrivateKey string `json:"private_key"`
	PublicKey  string `json:"public_key"`
}

// LoadOrGenerate loads a key pair from base64 string or generates a new one
func LoadOrGenerate(privateKeyB64 string) (*ServerKeys, error) {
	privateKeyB64 = strings.TrimSpace(privateKeyB64)

	var privKey wgtypes.Key
	var err error

	if privateKeyB64 == "" {
		// Generate new key
		privKey, err = wgtypes.GeneratePrivateKey()
		if err != nil {
			return nil, fmt.Errorf("failed to generate private key: %v", err)
		}
	} else {
		// Parse provided key
		privKey, err = KeyFromBase64(privateKeyB64)
		if err != nil {
			return nil, fmt.Errorf("invalid private key: %v", err)
		}
	}

	pubKey := privKey.PublicKey()

	return &ServerKeys{
		PrivateKey: privKey,
		PublicKey:  pubKey,
	}, nil
}

// LoadServerKeys loads or generates server keys with persistence
func LoadServerKeys(privateKeyB64, publicKeyB64, keysFile string) (*ServerKeys, bool, error) {
	privateKeyB64 = strings.TrimSpace(privateKeyB64)
	publicKeyB64 = strings.TrimSpace(publicKeyB64)

	// If private key provided via env/flag, use it
	if privateKeyB64 != "" {
		keys, err := LoadOrGenerate(privateKeyB64)
		if err != nil {
			return nil, false, err
		}

		// Validate public key if provided
		if publicKeyB64 != "" {
			expectedPub := KeyToBase64(keys.PublicKey)
			if publicKeyB64 != expectedPub {
				return nil, false, fmt.Errorf("public key mismatch: expected %s, got %s", expectedPub, publicKeyB64)
			}
		}

		return keys, false, nil
	}

	// Try to load from file
	if keysFile != "" {
		if keys, err := loadKeysFromFile(keysFile); err == nil {
			return keys, false, nil
		}
	}

	// Generate new keys
	keys, err := LoadOrGenerate("")
	if err != nil {
		return nil, false, err
	}

	// Save to file
	if keysFile != "" {
		if err := saveKeysToFile(keys, keysFile); err != nil {
			return nil, false, fmt.Errorf("failed to save keys: %v", err)
		}
	}

	return keys, true, nil
}

// loadKeysFromFile loads keys from JSON file
func loadKeysFromFile(path string) (*ServerKeys, error) {
	data, err := os.ReadFile(path)
	if err != nil {
		return nil, err
	}

	var keysJSON serverKeysJSON
	if err := json.Unmarshal(data, &keysJSON); err != nil {
		return nil, err
	}

	privKey, err := KeyFromBase64(keysJSON.PrivateKey)
	if err != nil {
		return nil, fmt.Errorf("invalid private key in file: %v", err)
	}

	pubKey, err := KeyFromBase64(keysJSON.PublicKey)
	if err != nil {
		return nil, fmt.Errorf("invalid public key in file: %v", err)
	}

	return &ServerKeys{
		PrivateKey: privKey,
		PublicKey:  pubKey,
	}, nil
}

// saveKeysToFile saves keys to JSON file
func saveKeysToFile(keys *ServerKeys, path string) error {
	keysJSON := serverKeysJSON{
		PrivateKey: KeyToBase64(keys.PrivateKey),
		PublicKey:  KeyToBase64(keys.PublicKey),
	}

	data, err := json.MarshalIndent(keysJSON, "", "  ")
	if err != nil {
		return err
	}

	return os.WriteFile(path, data, 0600)
}

// GenerateRandomBytes generates cryptographically secure random bytes
func GenerateRandomBytes(n int) ([]byte, error) {
	b := make([]byte, n)
	_, err := rand.Read(b)
	if err != nil {
		return nil, err
	}
	return b, nil
}
