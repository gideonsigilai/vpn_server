package server

import (
	"encoding/base64"
	"fmt"

	"golang.zx2c4.com/wireguard/wgctrl/wgtypes"
)

// ParseClientKeys parses a list of base64-encoded WireGuard public keys
func ParseClientKeys(keys []string) ([]wgtypes.Key, error) {
	var parsed []wgtypes.Key
	for i, keyStr := range keys {
		key, err := wgtypes.ParseKey(keyStr)
		if err != nil {
			return nil, fmt.Errorf("invalid client key %d: %v", i+1, err)
		}
		parsed = append(parsed, key)
	}
	return parsed, nil
}

// KeyToBase64 converts a WireGuard key to base64 string
func KeyToBase64(key wgtypes.Key) string {
	return base64.StdEncoding.EncodeToString(key[:])
}

// KeyFromBase64 parses a base64-encoded WireGuard key
func KeyFromBase64(s string) (wgtypes.Key, error) {
	return wgtypes.ParseKey(s)
}
