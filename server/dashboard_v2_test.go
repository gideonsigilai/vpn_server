package server

import (
	"bytes"
	"encoding/json"
	"io"
	"net/http"
	"net/http/httptest"
	"os"
	"testing"
)

func TestDashboardV2NewEndpoints(t *testing.T) {
	jwtSecret := "eHT8eSHqXEijx4zTNmULATsx8XXe36mwnjl6peaFlR0="

	// Initialize sqlite in-memory database
	authStore, err := NewAuthStoreV2(":memory:", jwtSecret)
	if err != nil {
		t.Fatalf("Failed to create in-memory auth store: %v", err)
	}

	config := &Config{
		DashboardPort: 8080,
		JWTSecret:     jwtSecret,
		ServerVPNIP:   "10.0.0.1",
		Port:          51820,
	}

	// wgDev is nil for these handler checks
	dashboard := NewDashboardV2(authStore, nil, config)

	// Set up ServeMux and register routes
	mux := http.NewServeMux()
	dashboard.RegisterV2Handlers(mux)

	// Test 1: GET /api/servers (Public)
	t.Run("GET /api/servers - mock env populated", func(t *testing.T) {
		// Populate some mock server env vars
		os.Setenv("MOCK_SERVER_1_ID", "us-ny-test")
		os.Setenv("MOCK_SERVER_1_COUNTRY", "United States")
		os.Setenv("MOCK_SERVER_1_CITY", "New York")
		os.Setenv("MOCK_SERVER_1_FLAG", "🇺🇸")
		os.Setenv("MOCK_SERVER_1_HOST", "192.168.1.100")
		os.Setenv("MOCK_SERVER_1_PORT", "51820")
		os.Setenv("MOCK_SERVER_1_PING", "12")
		os.Setenv("MOCK_SERVER_1_LOAD", "25")
		os.Setenv("MOCK_SERVER_1_RECOMMENDED", "true")
		defer func() {
			os.Unsetenv("MOCK_SERVER_1_ID")
			os.Unsetenv("MOCK_SERVER_1_COUNTRY")
			os.Unsetenv("MOCK_SERVER_1_CITY")
			os.Unsetenv("MOCK_SERVER_1_FLAG")
			os.Unsetenv("MOCK_SERVER_1_HOST")
			os.Unsetenv("MOCK_SERVER_1_PORT")
			os.Unsetenv("MOCK_SERVER_1_PING")
			os.Unsetenv("MOCK_SERVER_1_LOAD")
			os.Unsetenv("MOCK_SERVER_1_RECOMMENDED")
		}()

		req := httptest.NewRequest("GET", "/api/servers", nil)
		w := httptest.NewRecorder()
		mux.ServeHTTP(w, req)

		if w.Code != http.StatusOK {
			t.Errorf("Expected status 200, got %d", w.Code)
		}

		var resp map[string]interface{}
		if err := json.Unmarshal(w.Body.Bytes(), &resp); err != nil {
			t.Fatalf("Failed to unmarshal servers response: %v", err)
		}

		serversList, exists := resp["servers"]
		if !exists {
			t.Fatalf("Response missing 'servers' key")
		}

		serversSlice, ok := serversList.([]interface{})
		if !ok || len(serversSlice) == 0 {
			t.Fatalf("Expected non-empty servers list, got %v", serversList)
		}

		s0 := serversSlice[0].(map[string]interface{})
		if s0["id"] != "us-ny-test" || s0["host"] != "192.168.1.100" || s0["ping"].(float64) != 12 {
			t.Errorf("Unexpected server properties: %v", s0)
		}
	})

	// Generate access token for authenticated checks
	tokenPair, err := GenerateTokenPair(42, "tester", jwtSecret)
	if err != nil {
		t.Fatalf("Failed to generate test token pair: %v", err)
	}
	bearerHeader := "Bearer " + tokenPair.AccessToken

	// Test 2: GET /api/client/settings (Auth required, default check)
	t.Run("GET /api/client/settings - returns default settings", func(t *testing.T) {
		req := httptest.NewRequest("GET", "/api/client/settings", nil)
		req.Header.Set("Authorization", bearerHeader)
		w := httptest.NewRecorder()
		mux.ServeHTTP(w, req)

		if w.Code != http.StatusOK {
			t.Errorf("Expected status 200, got %d", w.Code)
		}

		var settings ClientSettings
		if err := json.Unmarshal(w.Body.Bytes(), &settings); err != nil {
			t.Fatalf("Failed to parse settings: %v", err)
		}

		if settings.UserID != 42 {
			t.Errorf("Expected user ID 42, got %d", settings.UserID)
		}
		if !settings.ThreatProtection || !settings.AdBlock || !settings.MalwareBlock || !settings.TrackerBlock {
			t.Errorf("Expected protection settings default to true, got: %+v", settings)
		}
	})

	// Test 3: POST /api/client/settings (Auth required, updates toggles)
	t.Run("POST /api/client/settings - saves updated protection toggles", func(t *testing.T) {
		body := ClientSettings{
			ThreatProtection: false,
			AdBlock:          true,
			MalwareBlock:     false,
			TrackerBlock:     true,
		}
		jsonBytes, _ := json.Marshal(body)

		req := httptest.NewRequest("POST", "/api/client/settings", bytes.NewBuffer(jsonBytes))
		req.Header.Set("Authorization", bearerHeader)
		req.Header.Set("Content-Type", "application/json")
		w := httptest.NewRecorder()
		mux.ServeHTTP(w, req)

		if w.Code != http.StatusOK {
			t.Errorf("Expected status 200, got %d", w.Code)
		}

		// Double check values are correctly saved by requesting via GET
		reqGet := httptest.NewRequest("GET", "/api/client/settings", nil)
		reqGet.Header.Set("Authorization", bearerHeader)
		wGet := httptest.NewRecorder()
		mux.ServeHTTP(wGet, reqGet)

		var saved ClientSettings
		_ = json.Unmarshal(wGet.Body.Bytes(), &saved)

		if saved.ThreatProtection != false || saved.AdBlock != true || saved.MalwareBlock != false || saved.TrackerBlock != true {
			t.Errorf("Settings were not saved correctly: %+v", saved)
		}
	})

	// Test 4: GET /api/speedtest/download (Auth required, streaming check)
	t.Run("GET /api/speedtest/download - streams correct size", func(t *testing.T) {
		req := httptest.NewRequest("GET", "/api/speedtest/download?size=1", nil)
		req.Header.Set("Authorization", bearerHeader)
		w := httptest.NewRecorder()
		mux.ServeHTTP(w, req)

		if w.Code != http.StatusOK {
			t.Errorf("Expected status 200, got %d", w.Code)
		}

		if w.Header().Get("Content-Type") != "application/octet-stream" {
			t.Errorf("Expected Content-Type application/octet-stream, got %s", w.Header().Get("Content-Type"))
		}

		bytesStreamed, err := io.ReadAll(w.Body)
		if err != nil {
			t.Fatalf("Failed to read body: %v", err)
		}

		expectedLen := 1 * 1024 * 1024
		if len(bytesStreamed) != expectedLen {
			t.Errorf("Expected streamed data length %d, got %d", expectedLen, len(bytesStreamed))
		}
	})

	// Test 5: POST /api/speedtest/upload (Auth required, size verification)
	t.Run("POST /api/speedtest/upload - measures upload throughput metrics", func(t *testing.T) {
		payloadSize := 1024 * 512 // 512 KiB
		payload := make([]byte, payloadSize)

		req := httptest.NewRequest("POST", "/api/speedtest/upload", bytes.NewBuffer(payload))
		req.Header.Set("Authorization", bearerHeader)
		req.Header.Set("Content-Type", "application/octet-stream")
		w := httptest.NewRecorder()
		mux.ServeHTTP(w, req)

		if w.Code != http.StatusOK {
			t.Errorf("Expected status 200, got %d", w.Code)
		}

		var resp map[string]interface{}
		if err := json.Unmarshal(w.Body.Bytes(), &resp); err != nil {
			t.Fatalf("Failed to unmarshal upload response: %v", err)
		}

		bytesReceived, exists := resp["bytes_received"]
		if !exists {
			t.Fatalf("Response missing 'bytes_received' key")
		}

		if int(bytesReceived.(float64)) != payloadSize {
			t.Errorf("Expected server to discard and count %d bytes, got %f", payloadSize, bytesReceived)
		}

		_, elapsedExists := resp["elapsed_seconds"]
		if !elapsedExists {
			t.Errorf("Response missing 'elapsed_seconds' timing")
		}
	})
}
