$baseUrl = "http://localhost:8080"
$username = "diaguser_$(Get-Random)"
$password = "diagpass123"

# 1. Register
$registerBody = @{ username = $username; password = $password } | ConvertTo-Json
$registerResponse = Invoke-RestMethod -Uri "$baseUrl/api/register" -Method Post -Body $registerBody -ContentType "application/json"
Write-Host "Register Response:"
Write-Host ($registerResponse | ConvertTo-Json)

# Parse register response
$token = $registerResponse.token
$refreshToken = $registerResponse.refresh_token

# 2. Login
$loginBody = @{ username = $username; password = $password } | ConvertTo-Json
$loginResponse = Invoke-RestMethod -Uri "$baseUrl/api/login" -Method Post -Body $loginBody -ContentType "application/json"
Write-Host "Login Response:"
Write-Host ($loginResponse | ConvertTo-Json)

# Use new tokens from login
$token = $loginResponse.token
$refreshToken = $loginResponse.refresh_token

# 3. Refresh
$refreshBody = @{ refresh_token = $refreshToken } | ConvertTo-Json
try {
    $refreshResponse = Invoke-RestMethod -Uri "$baseUrl/api/refresh_token" -Method Post -Body $refreshBody -ContentType "application/json" -ErrorAction Stop
    Write-Host "Refresh Response:"
    Write-Host ($refreshResponse | ConvertTo-Json)
} catch {
    # Retrieve actual JSON body on error
    $stream = $_.Exception.Response.GetResponseStream()
    $reader = New-Object System.IO.StreamReader($stream)
    $body = $reader.ReadToEnd()
    Write-Host "Refresh Error Response body: $body"
}
