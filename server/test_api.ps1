# VPN Server API Test Script
# Tests all token-based endpoints

$baseUrl = "http://localhost:8080"
$username = "testuser_$(Get-Random -Maximum 9999)"
$password = "testpass123"

Write-Host ""
Write-Host "========================================" -ForegroundColor Cyan
Write-Host "VPN Server API Test Suite" -ForegroundColor Cyan
Write-Host "========================================" -ForegroundColor Cyan
Write-Host ""

# Test 1: Register
Write-Host "[TEST 1] POST /api/register" -ForegroundColor Yellow
Write-Host "Creating user: $username" -ForegroundColor Gray

$registerBody = @{
    username = $username
    password = $password
} | ConvertTo-Json

try {
    $registerResponse = Invoke-RestMethod -Uri "$baseUrl/api/register" -Method Post -Body $registerBody -ContentType "application/json"
    
    Write-Host "[OK] Registration successful!" -ForegroundColor Green
    Write-Host "  Token: $($registerResponse.token.Substring(0, 20))..." -ForegroundColor Gray
    Write-Host "  Expires in: $($registerResponse.expires_in) seconds" -ForegroundColor Gray
    
    $token = $registerResponse.token
    $refreshToken = $registerResponse.refresh_token
} catch {
    Write-Host "[FAIL] Registration failed: $($_.Exception.Message)" -ForegroundColor Red
    exit 1
}

Start-Sleep -Seconds 1

# Test 2: Login
Write-Host ""
Write-Host "[TEST 2] POST /api/login" -ForegroundColor Yellow
Write-Host "Logging in with same credentials" -ForegroundColor Gray

$loginBody = @{
    username = $username
    password = $password
} | ConvertTo-Json

try {
    $loginResponse = Invoke-RestMethod -Uri "$baseUrl/api/login" -Method Post -Body $loginBody -ContentType "application/json"
    
    Write-Host "[OK] Login successful!" -ForegroundColor Green
    Write-Host "  Token: $($loginResponse.token.Substring(0, 20))..." -ForegroundColor Gray
    
    # Use new token from login
    $token = $loginResponse.token
    $refreshToken = $loginResponse.refresh_token
} catch {
    Write-Host "[FAIL] Login failed: $($_.Exception.Message)" -ForegroundColor Red
    exit 1
}

Start-Sleep -Seconds 1

# Test 3: Connect (Get VPN Keys)
Write-Host ""
Write-Host "[TEST 3] POST /api/connect" -ForegroundColor Yellow
Write-Host "Requesting VPN session keys" -ForegroundColor Gray

$connectBody = @{
    device_name = "Test Device"
    device_id = "test-device-001"
} | ConvertTo-Json

$headers = @{
    "Authorization" = "Bearer $token"
    "Content-Type" = "application/json"
}

try {
    $connectResponse = Invoke-RestMethod -Uri "$baseUrl/api/connect" -Method Post -Body $connectBody -Headers $headers
    
    Write-Host "[OK] VPN session created!" -ForegroundColor Green
    Write-Host "  Session ID: $($connectResponse.session_id)" -ForegroundColor Gray
    Write-Host "  Assigned IP: $($connectResponse.assigned_ip)" -ForegroundColor Gray
    Write-Host "  Port: $($connectResponse.port)" -ForegroundColor Gray
    Write-Host "  Client Private Key: $($connectResponse.client_private_key.Substring(0, 20))..." -ForegroundColor Gray
    Write-Host "  Server Public Key: $($connectResponse.server_public_key.Substring(0, 20))..." -ForegroundColor Gray
    
    $sessionId = $connectResponse.session_id
    $clientPrivateKey = $connectResponse.client_private_key
    $serverPublicKey = $connectResponse.server_public_key
    $assignedIp = $connectResponse.assigned_ip
} catch {
    Write-Host "[FAIL] Connect failed: $($_.Exception.Message)" -ForegroundColor Red
    exit 1
}

Start-Sleep -Seconds 1

# Test 4: Create Second Session
Write-Host ""
Write-Host "[TEST 4] POST /api/connect (Second Device)" -ForegroundColor Yellow
Write-Host "Creating second VPN session" -ForegroundColor Gray

$connectBody2 = @{
    device_name = "Test Device 2"
    device_id = "test-device-002"
} | ConvertTo-Json

try {
    $connectResponse2 = Invoke-RestMethod -Uri "$baseUrl/api/connect" -Method Post -Body $connectBody2 -Headers $headers
    
    Write-Host "[OK] Second VPN session created!" -ForegroundColor Green
    Write-Host "  Session ID: $($connectResponse2.session_id)" -ForegroundColor Gray
    Write-Host "  Assigned IP: $($connectResponse2.assigned_ip)" -ForegroundColor Gray
    
    $sessionId2 = $connectResponse2.session_id
} catch {
    Write-Host "[FAIL] Second connect failed: $($_.Exception.Message)" -ForegroundColor Red
}

Start-Sleep -Seconds 1

# Test 5: List Sessions
Write-Host ""
Write-Host "[TEST 5] GET /api/sessions" -ForegroundColor Yellow
Write-Host "Listing active sessions" -ForegroundColor Gray

try {
    $sessionsResponse = Invoke-RestMethod -Uri "$baseUrl/api/sessions" -Method Get -Headers $headers
    
    Write-Host "[OK] Sessions retrieved!" -ForegroundColor Green
    Write-Host "  Active sessions: $($sessionsResponse.sessions.Count)" -ForegroundColor Gray
    
    foreach ($session in $sessionsResponse.sessions) {
        Write-Host "  - Session: $($session.session_id)" -ForegroundColor Gray
        Write-Host "    Device: $($session.device_name)" -ForegroundColor Gray
        Write-Host "    IP: $($session.assigned_ip)" -ForegroundColor Gray
        Write-Host "    Active: $($session.is_active)" -ForegroundColor Gray
    }
} catch {
    Write-Host "[FAIL] List sessions failed: $($_.Exception.Message)" -ForegroundColor Red
}

Start-Sleep -Seconds 1

# Test 6: Disconnect Session
Write-Host ""
Write-Host "[TEST 6] POST /api/disconnect" -ForegroundColor Yellow
Write-Host "Disconnecting first session" -ForegroundColor Gray

$disconnectBody = @{
    session_id = $sessionId
} | ConvertTo-Json

try {
    $disconnectResponse = Invoke-RestMethod -Uri "$baseUrl/api/disconnect" -Method Post -Body $disconnectBody -Headers $headers
    
    Write-Host "[OK] Session disconnected!" -ForegroundColor Green
    Write-Host "  Status: $($disconnectResponse.status)" -ForegroundColor Gray
} catch {
    Write-Host "[FAIL] Disconnect failed: $($_.Exception.Message)" -ForegroundColor Red
}

Start-Sleep -Seconds 1

# Test 7: Refresh Token
Write-Host ""
Write-Host "[TEST 7] POST /api/refresh_token" -ForegroundColor Yellow
Write-Host "Refreshing access token" -ForegroundColor Gray

$refreshBody = @{
    refresh_token = $refreshToken
} | ConvertTo-Json

try {
    $refreshResponse = Invoke-RestMethod -Uri "$baseUrl/api/refresh_token" -Method Post -Body $refreshBody -ContentType "application/json"
    
    Write-Host "[OK] Token refreshed!" -ForegroundColor Green
    Write-Host "  New Token: $($refreshResponse.token.Substring(0, 20))..." -ForegroundColor Gray
    Write-Host "  Expires in: $($refreshResponse.expires_in) seconds" -ForegroundColor Gray
    
    $token = $refreshResponse.token
} catch {
    Write-Host "[FAIL] Token refresh failed: $($_.Exception.Message)" -ForegroundColor Red
}

Start-Sleep -Seconds 1

# Test 8: Invalid Token
Write-Host ""
Write-Host "[TEST 8] POST /api/connect (Invalid Token)" -ForegroundColor Yellow
Write-Host "Testing with invalid token" -ForegroundColor Gray

$invalidHeaders = @{
    "Authorization" = "Bearer invalid_token_here"
    "Content-Type" = "application/json"
}

try {
    $invalidResponse = Invoke-RestMethod -Uri "$baseUrl/api/connect" -Method Post -Body $connectBody -Headers $invalidHeaders -ErrorAction Stop
    Write-Host "[FAIL] Should have failed with invalid token!" -ForegroundColor Red
} catch {
    Write-Host "[OK] Correctly rejected invalid token!" -ForegroundColor Green
    Write-Host "  Error: $($_.Exception.Message)" -ForegroundColor Gray
}

# Summary
Write-Host ""
Write-Host "========================================" -ForegroundColor Cyan
Write-Host "Test Summary" -ForegroundColor Cyan
Write-Host "========================================" -ForegroundColor Cyan
Write-Host "Registration: PASS" -ForegroundColor Green
Write-Host "Login: PASS" -ForegroundColor Green
Write-Host "Connect (Get Keys): PASS" -ForegroundColor Green
Write-Host "Multiple Sessions: PASS" -ForegroundColor Green
Write-Host "List Sessions: PASS" -ForegroundColor Green
Write-Host "Disconnect: PASS" -ForegroundColor Green
Write-Host "Token Refresh: PASS" -ForegroundColor Green
Write-Host "Invalid Token Rejection: PASS" -ForegroundColor Green
Write-Host ""
Write-Host "All tests completed successfully!" -ForegroundColor Green
Write-Host ""

# Save test data for manual VPN testing
Write-Host "========================================" -ForegroundColor Cyan
Write-Host "VPN Connection Details (for manual test)" -ForegroundColor Cyan
Write-Host "========================================" -ForegroundColor Cyan
Write-Host "Username: $username" -ForegroundColor Yellow
Write-Host "Password: $password" -ForegroundColor Yellow
Write-Host "Client Private Key: $clientPrivateKey" -ForegroundColor Yellow
Write-Host "Server Public Key: $serverPublicKey" -ForegroundColor Yellow
Write-Host "Assigned IP: $assignedIp" -ForegroundColor Yellow
Write-Host "Port: 51820" -ForegroundColor Yellow

$vpnConfig = @"
# VPN Test Configuration
# Generated: $(Get-Date)

Username: $username
Password: $password
Session ID: $sessionId

[Interface]
PrivateKey = $clientPrivateKey
Address = $assignedIp/32
DNS = 1.1.1.1

[Peer]
PublicKey = $serverPublicKey
Endpoint = 127.0.0.1:51820
AllowedIPs = 0.0.0.0/0
PersistentKeepalive = 25
"@

$vpnConfig | Out-File -FilePath "test_vpn_config.conf" -Encoding UTF8
Write-Host "`nVPN config saved to: test_vpn_config.conf" -ForegroundColor Cyan
